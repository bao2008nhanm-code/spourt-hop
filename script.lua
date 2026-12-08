local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer
local PlaceId = game.PlaceId
local JobId = game.JobId

local SCRIPT_URL = "https://raw.githubusercontent.com/bao2008nhanm-code/spourt-hop/refs/heads/main/script.lua"
local SIGNAL_FILE = "bss_sprout_signal.json"
local VISITED_FILE = "bss_visited_servers.json"
local SIGNAL_MAX_AGE = 45
local VISITED_TTL = 720

local env = (type(getgenv) == "function" and getgenv()) or _G

local sessionId = tostring(os.clock()) .. "_" .. tostring(math.random(10000, 99999))
env.__BSS_ACTIVE_SESSION = sessionId

local function isActive()
    return env.__BSS_ACTIVE_SESSION == sessionId
end

if env.Role == nil then env.Role = "MAIN_1" end
if env.AutoJoinFound == nil then env.AutoJoinFound = (env.Role == "MAIN_1") end
if env.KeepSearching == nil then env.KeepSearching = (env.Role == "MAIN_2") end

if env.AutoDig == nil then env.AutoDig = true end
if env.AutoSprinkler == nil then env.AutoSprinkler = true end
if env.AutoCollectTokens == nil then env.AutoCollectTokens = true end
if env.UseTokenFilter == nil then env.UseTokenFilter = true end
if env.AutoConvert == nil then env.AutoConvert = true end
if env.AutoSproutHop == nil then env.AutoSproutHop = true end
if type(env.WalkSpeed) ~= "number" then env.WalkSpeed = 75 end

env.FPSBoost = true
env.__BSS_SPROUT_MODE = false
env.__BSS_CONVERTING = false
env.__BSS_HOPPING = false
env.__BSS_CLAIMING = false
env.__BSS_PLACING_SPRINKLER = false
env.__BSS_LAST_SPRINKLER_TIME = env.__BSS_LAST_SPRINKLER_TIME or 0
env.__BSS_SPROUT_SPOTTED = false
env.__BSS_CLAIM_TRIED_IN_SERVER = false
env.__BSS_NO_HONEYCOMB_WARNED = false
env.__BSS_CLAIMED_HIVE_CF = env.__BSS_CLAIMED_HIVE_CF or nil
env.__BSS_VISITED_SERVERS = env.__BSS_VISITED_SERVERS or {}
env.__BSS_USED_SIGNALS = env.__BSS_USED_SIGNALS or {}
env.__BSS_HOP_DIRECTION = env.__BSS_HOP_DIRECTION or "Desc"

local function canFileSync()
    return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
end

local function loadVisitedFromDisk()
    if not canFileSync() then return end
    local okExists, exists = pcall(isfile, VISITED_FILE)
    if not okExists or not exists then return end

    local okRead, raw = pcall(readfile, VISITED_FILE)
    if not okRead or type(raw) ~= "string" or raw == "" then return end

    local okDecode, decoded = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if okDecode and type(decoded) == "table" then
        local now = os.time()
        for jid, ts in pairs(decoded) do
            local numTs = tonumber(ts)
            if type(jid) == "string" and numTs and (now - numTs) <= VISITED_TTL then
                env.__BSS_VISITED_SERVERS[jid] = math.max(tonumber(env.__BSS_VISITED_SERVERS[jid]) or 0, numTs)
            end
        end
    end
end

local function saveVisitedToDisk()
    if not canFileSync() then return end
    local now = os.time()
    local trimmed = {}
    for jid, ts in pairs(env.__BSS_VISITED_SERVERS) do
        local numTs = tonumber(ts)
        if type(jid) == "string" and numTs and (now - numTs) <= VISITED_TTL then
            trimmed[jid] = numTs
        end
    end
    pcall(function()
        writefile(VISITED_FILE, HttpService:JSONEncode(trimmed))
    end)
end

local function markServerVisited(jid)
    if type(jid) ~= "string" or jid == "" then return end
    env.__BSS_VISITED_SERVERS[jid] = os.time()
    saveVisitedToDisk()
end

local function isServerVisited(jid)
    if type(jid) ~= "string" or jid == "" then return false end
    if jid == JobId then return true end
    local ts = tonumber(env.__BSS_VISITED_SERVERS[jid])
    if not ts then return false end
    if (os.time() - ts) > VISITED_TTL then
        env.__BSS_VISITED_SERVERS[jid] = nil
        return false
    end
    return true
end

loadVisitedFromDisk()
if JobId and JobId ~= "" then
    markServerVisited(JobId)
end

local TargetTokens = {
    ["1629547638"] = "Token Link",
    ["2028574353"] = "Treat",
    ["1471882621"] = "Royal Jelly",
    ["2504978518"] = "Glue",
    ["2542899798"] = "Glitter",
    ["2584584968"] = "Enzymes",
    ["2545746569"] = "Oil",
    ["1838129169"] = "Strawberry",
    ["1838129274"] = "Blueberry",
    ["1838129400"] = "Sunflower Seed",
    ["1838129517"] = "Pineapple",
    ["2319943273"] = "Star Jelly",
    ["3030569073"] = "Cloud Vial",
    ["3835877932"] = "Tropical Drink",
    ["1952682401"] = "Ticket"
}

local function publishSproutSignal(sproutPos)
    if not canFileSync() then return end
    local data = {
        placeId = PlaceId,
        jobId = JobId,
        finder = tostring(env.Role or "UNKNOWN"),
        ts = os.time(),
        pos = sproutPos and { sproutPos.X, sproutPos.Y, sproutPos.Z } or nil
    }
    pcall(function()
        writefile(SIGNAL_FILE, HttpService:JSONEncode(data))
    end)
end

local function readLatestSproutSignal()
    if not canFileSync() then return nil end
    local okExists, exists = pcall(isfile, SIGNAL_FILE)
    if not okExists or not exists then return nil end

    local okRead, raw = pcall(readfile, SIGNAL_FILE)
    if not okRead or type(raw) ~= "string" or raw == "" then return nil end

    local okDecode, data = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if not okDecode or type(data) ~= "table" then return nil end

    local targetPlaceId = tonumber(data.placeId)
    local targetJobId = tostring(data.jobId or "")
    local ts = tonumber(data.ts) or 0

    if not targetPlaceId or targetJobId == "" then return nil end
    if (os.time() - ts) > SIGNAL_MAX_AGE then return nil end
    if targetJobId == JobId then return nil end
    if isServerVisited(targetJobId) then return nil end

    local sigKey = targetJobId .. "_" .. tostring(ts)
    if env.__BSS_USED_SIGNALS[sigKey] then return nil end

    return {
        key = sigKey,
        placeId = targetPlaceId,
        jobId = targetJobId,
        finder = tostring(data.finder or "PEER")
    }
end

local function isCollectibleDescendant(obj)
    local collectibles = workspace:FindFirstChild("Collectibles")
    return collectibles ~= nil and obj:IsDescendantOf(collectibles)
end

local function optimizeSingleInstance(obj)
    if not isActive() then return end
    pcall(function()
        if isCollectibleDescendant(obj) then
            if obj:IsA("BasePart") then
                obj.CastShadow = false
                obj.Material = Enum.Material.SmoothPlastic
            end
            return
        end

        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
            obj.Enabled = false
        elseif obj:IsA("Highlight") then
            obj.Enabled = false
        elseif obj:IsA("SurfaceAppearance") then
            obj:Destroy()
        elseif obj:IsA("BasePart") then
            obj.Material = Enum.Material.SmoothPlastic
            obj.Reflectance = 0
            obj.CastShadow = false
            if obj:IsA("MeshPart") then
                obj.TextureID = ""
            end
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency = 1
        end
    end)
end

local function applyUltraFPSBoost()
    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)
    pcall(function()
        local terrain = workspace:FindFirstChildOfClass("Terrain")
        if terrain then
            terrain.Decoration = false
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 1
        end
    end)
    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        Lighting.Brightness = 1
        Lighting.EnvironmentDiffuseScale = 0
        Lighting.EnvironmentSpecularScale = 0
        for _, obj in ipairs(Lighting:GetChildren()) do
            if obj:IsA("PostEffect") or obj:IsA("Atmosphere") then
                obj.Enabled = false
            end
        end
    end)

    local descendants = workspace:GetDescendants()
    for i, obj in ipairs(descendants) do
        if not isActive() then return end
        optimizeSingleInstance(obj)
        if i % 500 == 0 then
            task.wait()
        end
    end
end

task.spawn(applyUltraFPSBoost)

workspace.DescendantAdded:Connect(function(obj)
    if not isActive() then return end
    if isCollectibleDescendant(obj) then return end
    task.delay(0.15, function()
        if isActive() then
            optimizeSingleInstance(obj)
        end
    end)
end)

pcall(function()
    LocalPlayer.Idled:Connect(function()
        if not isActive() then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end)
end)

local function getChar()
    local char = LocalPlayer.Character
    if not char or not char.Parent then return nil, nil, nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return nil, nil, nil end
    return char, hrp, hum
end

local function applyWalkSpeedToHum(hum)
    if hum and hum.Parent then
        local desiredSpeed = math.clamp(tonumber(env.WalkSpeed) or 75, 16, 150)
        pcall(function()
            if hum.WalkSpeed ~= desiredSpeed then
                hum.WalkSpeed = desiredSpeed
            end
        end)
    end
end

local function stopWalk(hum, hrp)
    if hum and hrp then
        pcall(function()
            hum:MoveTo(hrp.Position)
        end)
    end
end

local function tweenToCFrame(hrp, hum, targetCFrame, speed, cancelCheck)
    if not hrp or not targetCFrame then return false end
    stopWalk(hum, hrp)
    applyWalkSpeedToHum(hum)

    local dist = (hrp.Position - targetCFrame.Position).Magnitude
    if dist <= 3.0 then
        hrp.CFrame = targetCFrame
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        if hum then
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
        end
        return true
    end

    local baseSpeed = math.clamp(tonumber(speed) or 48, 20, 120)
    local effectiveSpeed = math.min(baseSpeed, math.max(24, (tonumber(env.WalkSpeed) or 75) * 0.72))
    local duration = math.clamp(dist / effectiveSpeed, 0.35, 5.5)
    local oldAnchored = hrp.Anchored

    if hum then
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.Physics) end)
    end
    hrp.Anchored = false
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero

    local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
    local tween = TweenService:Create(hrp, tweenInfo, { CFrame = targetCFrame })
    local completed = false
    local cancelled = false

    tween.Completed:Connect(function()
        completed = true
    end)

    tween:Play()
    local startClock = os.clock()
    while not completed and (os.clock() - startClock) < (duration + 0.35) do
        if not isActive() or (type(cancelCheck) == "function" and cancelCheck()) then
            cancelled = true
            pcall(function() tween:Cancel() end)
            break
        end
        task.wait(0.06)
    end

    local _, curHrp, curHum = getChar()
    if curHrp then
        if completed and not cancelled then
            curHrp.CFrame = targetCFrame
        end
        curHrp.Anchored = oldAnchored
        curHrp.AssemblyLinearVelocity = Vector3.zero
        curHrp.AssemblyAngularVelocity = Vector3.zero
    end
    if curHum then
        pcall(function() curHum:ChangeState(Enum.HumanoidStateType.Running) end)
        applyWalkSpeedToHum(curHum)
        stopWalk(curHum, curHrp)
    end

    local finalHrp = select(2, getChar())
    if finalHrp and (finalHrp.Position - targetCFrame.Position).Magnitude <= 6.0 then
        return true
    end
    return completed
end

local function runToPos(hrp, hum, targetPos, timeoutSec, cancelCheck)
    if not hrp or not hum or not targetPos then return false end
    applyWalkSpeedToHum(hum)

    local maxTime = timeoutSec or 1.8
    local startClock = os.clock()
    local lastJumpClock = 0

    while (os.clock() - startClock) < maxTime do
        if not isActive() or (type(cancelCheck) == "function" and cancelCheck()) then
            pcall(function() hum:MoveTo(hrp.Position) end)
            return false
        end

        local _, curHrp, curHum = getChar()
        if not curHrp or not curHum then
            return false
        end
        applyWalkSpeedToHum(curHum)

        local flatDist = (Vector3.new(targetPos.X, 0, targetPos.Z) - Vector3.new(curHrp.Position.X, 0, curHrp.Position.Z)).Magnitude
        if flatDist <= 3.8 then
            return true
        end

        pcall(function()
            curHum:MoveTo(targetPos)
        end)

        if curHrp.AssemblyLinearVelocity.Magnitude < 5 and (os.clock() - startClock) > 0.65 and (os.clock() - lastJumpClock) > 1.1 then
            lastJumpClock = os.clock()
            pcall(function()
                curHum.Jump = true
            end)
        end

        task.wait(0.14)
    end

    return false
end

-- =========================================================
-- AUTO SPRINKLER (ĐẶT VÒI NGAY KHI TỚI SPROUT)
-- =========================================================
local function isSprinklerTool(item)
    if not item or not item:IsA("Tool") then return false end
    return string.find(string.lower(item.Name), "sprinkler") ~= nil
end

local function findSprinklerTool(char)
    if char then
        for _, item in ipairs(char:GetChildren()) do
            if isSprinklerTool(item) then
                return item
            end
        end
    end

    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if isSprinklerTool(item) then
                return item
            end
        end
    end

    return nil
end

local function placeSprinklerAtSprout(targetPos)
    if env.AutoSprinkler == false then return false end
    if env.__BSS_PLACING_SPRINKLER then return false end
    if (os.clock() - (env.__BSS_LAST_SPRINKLER_TIME or 0)) < 12 then
        return false
    end

    local char, hrp, hum = getChar()
    if not char or not hrp or not hum then return false end

    local sprinkler = findSprinklerTool(char)
    if not sprinkler then return false end

    env.__BSS_PLACING_SPRINKLER = true
    stopWalk(hum, hrp)

    if targetPos then
        tweenToCFrame(hrp, hum, CFrame.new(targetPos.X, hrp.Position.Y, targetPos.Z), 48)
    end

    pcall(function()
        if sprinkler.Parent ~= char then
            hum:EquipTool(sprinkler)
            if sprinkler.Parent ~= char then
                sprinkler.Parent = char
            end
        end
    end)

    task.wait(0.15)

    pcall(function() sprinkler:Activate() end)
    pcall(function()
        for _, desc in ipairs(sprinkler:GetDescendants()) do
            if desc:IsA("RemoteEvent") then
                desc:FireServer()
            end
        end
    end)
    pcall(function()
        if type(mouse1click) == "function" then
            mouse1click()
        else
            VirtualUser:ClickButton1(Vector2.new(600, 350))
        end
    end)

    env.__BSS_LAST_SPRINKLER_TIME = os.clock()
    task.wait(0.25)

    pcall(function()
        local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
        if sprinkler.Parent == char and backpack then
            hum:UnequipTools()
        end
    end)

    env.__BSS_PLACING_SPRINKLER = false
    return true
end

-- =========================================================
-- CLAIM HIVE + SCANNER DỰ PHÒNG
-- =========================================================
local function matchesLocalPlayerValue(val)
    if val == nil then return false end
    if val == LocalPlayer then return true end
    local s = tostring(val)
    if s == "" or s == "None" or s == "nil" or s == "0" then return false end
    return s == LocalPlayer.Name
        or s == tostring(LocalPlayer.UserId)
        or string.find(string.lower(s), string.lower(LocalPlayer.Name), 1, true) ~= nil
end

local function getSpawnCFrameOrPos()
    for _, child in ipairs(LocalPlayer:GetChildren()) do
        if child:IsA("ValueBase") and (string.find(string.lower(child.Name), "spawn") or string.find(string.lower(child.Name), "hive")) then
            local v = child.Value
            if typeof(v) == "CFrame" and v.Position.Magnitude > 5 then
                return v
            elseif typeof(v) == "Vector3" and v.Magnitude > 5 then
                return CFrame.new(v)
            elseif typeof(v) == "Instance" then
                if v:IsA("BasePart") then
                    return v.CFrame * CFrame.new(0, 3, 0)
                elseif v:IsA("Model") then
                    return v:GetPivot() * CFrame.new(0, 3, 0)
                end
            end
        end
    end

    local attrSpawn = LocalPlayer:GetAttribute("SpawnPos") or LocalPlayer:GetAttribute("HivePos")
    if typeof(attrSpawn) == "CFrame" and attrSpawn.Position.Magnitude > 5 then
        return attrSpawn
    elseif typeof(attrSpawn) == "Vector3" and attrSpawn.Magnitude > 5 then
        return CFrame.new(attrSpawn)
    end

    if typeof(env.__BSS_CLAIMED_HIVE_CF) == "CFrame" then
        return env.__BSS_CLAIMED_HIVE_CF
    end

    return nil
end

local function isHiveOwnedByLocalPlayer(hive)
    if not hive then return false end

    for _, desc in ipairs(hive:GetDescendants()) do
        if desc:IsA("ValueBase") then
            local n = string.lower(desc.Name)
            if string.find(n, "owner") or string.find(n, "player") or string.find(n, "claim") then
                if matchesLocalPlayerValue(desc.Value) then
                    return true
                end
            end
        end
    end

    local attrOwner = hive:GetAttribute("Owner") or hive:GetAttribute("HiveOwner") or hive:GetAttribute("ClaimedBy")
    if matchesLocalPlayerValue(attrOwner) then
        return true
    end

    return false
end

local function hasClaimedHive()
    for _, child in ipairs(LocalPlayer:GetChildren()) do
        if child:IsA("ValueBase") and (string.find(string.lower(child.Name), "spawn") or string.find(string.lower(child.Name), "hive")) then
            local v = child.Value
            if (typeof(v) == "CFrame" and v.Position.Magnitude > 5)
                or (typeof(v) == "Vector3" and v.Magnitude > 5)
                or (typeof(v) == "Instance") then
                return true
            end
        end
    end

    local attrSpawn = LocalPlayer:GetAttribute("SpawnPos") or LocalPlayer:GetAttribute("HivePos")
    if (typeof(attrSpawn) == "CFrame" and attrSpawn.Position.Magnitude > 5)
        or (typeof(attrSpawn) == "Vector3" and attrSpawn.Magnitude > 5) then
        return true
    end

    local honeycombs = workspace:FindFirstChild("Honeycombs")
    if honeycombs then
        for _, hive in ipairs(honeycombs:GetChildren()) do
            if isHiveOwnedByLocalPlayer(hive) then
                return true
            end
        end
    end

    return typeof(env.__BSS_CLAIMED_HIVE_CF) == "CFrame"
end

local function isHiveOccupied(hive)
    if isHiveOwnedByLocalPlayer(hive) then
        return false
    end

    for _, desc in ipairs(hive:GetDescendants()) do
        if desc:IsA("ValueBase") then
            local n = string.lower(desc.Name)
            if string.find(n, "owner") or string.find(n, "claim") then
                local v = desc.Value
                if v ~= nil and not matchesLocalPlayerValue(v) then
                    local str = tostring(v)
                    if str ~= "" and str ~= "None" and str ~= "nil" and str ~= "0" and str ~= "Empty" then
                        return true
                    end
                end
            end
        end
    end

    local pivotPos = hive:GetPivot().Position
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local pSpawn = plr:FindFirstChild("SpawnPos")
            if pSpawn then
                local pos = nil
                if typeof(pSpawn.Value) == "CFrame" and pSpawn.Value.Position.Magnitude > 5 then
                    pos = pSpawn.Value.Position
                elseif typeof(pSpawn.Value) == "Vector3" and pSpawn.Value.Magnitude > 5 then
                    pos = pSpawn.Value
                end
                if pos and (pos - pivotPos).Magnitude <= 10 then
                    return true
                end
            end
        end
    end

    return false
end

local function getSortedHoneycombs()
    local honeycombs = workspace:FindFirstChild("Honeycombs")
    if not honeycombs then return {} end

    local list = honeycombs:GetChildren()
    table.sort(list, function(a, b)
        local na = tonumber(string.match(tostring(a.Name), "%d+")) or 9999
        local nb = tonumber(string.match(tostring(b.Name), "%d+")) or 9999
        if na ~= nb then
            return na < nb
        end
        return tostring(a.Name) < tostring(b.Name)
    end)
    return list
end

local function scanHiveAndRemotesOnce(sampleHive)
    print("========== [BSS SCAN] HIVE & REMOTES ==========")
    if sampleHive then
        print("Hive mẫu:", sampleHive:GetFullName())
        for _, desc in ipairs(sampleHive:GetDescendants()) do
            if desc:IsA("BasePart") then
                local hasTouch = desc:FindFirstChildOfClass("TouchTransmitter") ~= nil
                local n = string.lower(desc.Name)
                if hasTouch or string.find(n, "pad") or string.find(n, "claim") or string.find(n, "circle") or string.find(n, "plate") or string.find(n, "hive") then
                    print("  Part:", desc:GetFullName(), "| Touch:", tostring(hasTouch), "| Pos:", tostring(desc.Position))
                end
            elseif desc:IsA("ProximityPrompt") or desc:IsA("ClickDetector") then
                print("  Interact:", desc.ClassName, desc:GetFullName())
            end
        end
    end

    local events = ReplicatedStorage:FindFirstChild("Events")
    if events then
        for _, obj in ipairs(events:GetDescendants()) do
            if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
                local n = string.lower(obj.Name)
                if string.find(n, "hive") or string.find(n, "claim") or string.find(n, "spawn") or string.find(n, "player") then
                    print("  Remote:", obj.ClassName, obj:GetFullName())
                end
            end
        end
    end
end

local function collectHiveTargets(hive)
    local parts = {}
    local prompts = {}
    local clickDetectors = {}

    for _, desc in ipairs(hive:GetDescendants()) do
        if desc:IsA("ProximityPrompt") then
            table.insert(prompts, desc)
            if desc.Parent and desc.Parent:IsA("BasePart") then
                table.insert(parts, 1, desc.Parent)
            end
        elseif desc:IsA("ClickDetector") then
            table.insert(clickDetectors, desc)
            if desc.Parent and desc.Parent:IsA("BasePart") then
                table.insert(parts, 1, desc.Parent)
            end
        elseif desc:IsA("BasePart") then
            local n = string.lower(desc.Name)
            local hasTouch = desc:FindFirstChildOfClass("TouchTransmitter") ~= nil
            local isCylinder = desc:IsA("Part") and desc.Shape == Enum.PartType.Cylinder
            if hasTouch
                or isCylinder
                or string.find(n, "pad")
                or string.find(n, "claim")
                or string.find(n, "circle")
                or string.find(n, "plate")
                or string.find(n, "hive")
            then
                table.insert(parts, desc)
            end
        end
    end

    return parts, prompts, clickDetectors
end

local function getHiveStandCFrame(hive, parts)
    local pad = parts and parts[1]
    if pad and pad:IsA("BasePart") then
        local yTop = pad.Position.Y + (pad.Size.Y * 0.5) + 3.0
        return CFrame.new(pad.Position.X, yTop, pad.Position.Z)
    end
    local pivot = hive:GetPivot()
    return pivot * CFrame.new(0, 3, 9)
end

local function fireHiveClaimBundle(hive, parts, prompts, clickDetectors)
    local char, hrp = getChar()
    local touchLimbs = { hrp }
    if char then
        for _, limbName in ipairs({ "Right Leg", "Left Leg", "Head", "Torso", "UpperTorso" }) do
            local limb = char:FindFirstChild(limbName)
            if limb and limb:IsA("BasePart") then
                table.insert(touchLimbs, limb)
            end
        end
    end

    if type(firetouchinterest) == "function" then
        for _, part in ipairs(parts or {}) do
            if part and part.Parent and part:IsA("BasePart") then
                for _, limb in ipairs(touchLimbs) do
                    if limb and limb.Parent then
                        pcall(function()
                            firetouchinterest(limb, part, 0)
                            task.wait(0.03)
                            firetouchinterest(limb, part, 1)
                        end)
                    end
                end
            end
        end
    end

    for _, prompt in ipairs(prompts or {}) do
        if prompt and prompt.Parent and type(fireproximityprompt) == "function" then
            pcall(function()
                prompt.Enabled = true
                fireproximityprompt(prompt)
            end)
        end
    end

    for _, cd in ipairs(clickDetectors or {}) do
        if cd and cd.Parent and type(fireclickdetector) == "function" then
            pcall(function()
                fireclickdetector(cd)
            end)
        end
    end

    local hiveNum = tonumber(string.match(tostring(hive.Name), "%d+"))
    local searchRoots = {}
    local events = ReplicatedStorage:FindFirstChild("Events")
    if events then
        table.insert(searchRoots, events)
    end
    table.insert(searchRoots, ReplicatedStorage)

    local firedRemotes = {}
    for _, root in ipairs(searchRoots) do
        for _, obj in ipairs(root:GetDescendants()) do
            if not firedRemotes[obj] and (obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction")) then
                local n = string.lower(obj.Name)
                if string.find(n, "hive") or string.find(n, "claim") then
                    firedRemotes[obj] = true
                    if obj:IsA("RemoteEvent") then
                        pcall(function() obj:FireServer(hiveNum or hive) end)
                        pcall(function() obj:FireServer(hive.Name) end)
                        pcall(function() obj:FireServer("ClaimHive", hiveNum or hive) end)
                    elseif obj:IsA("RemoteFunction") then
                        pcall(function() obj:InvokeServer(hiveNum or hive) end)
                        pcall(function() obj:InvokeServer("ClaimHive", hiveNum or hive) end)
                    end
                end
            end
        end
    end
end

local function claimFirstAvailableHive()
    if hasClaimedHive() then
        return true
    end

    local honeycombs = workspace:FindFirstChild("Honeycombs")
    if not honeycombs then
        if not env.__BSS_NO_HONEYCOMB_WARNED then
            env.__BSS_NO_HONEYCOMB_WARNED = true
            warn("[BSS] Chưa thấy workspace.Honeycombs")
        end
        return false
    end

    env.__BSS_CLAIMING = true
    local okClaim = pcall(function()
        local hives = getSortedHoneycombs()
        local firstFreeHive = nil
        local stepOffsets = {
            Vector3.new(0, 0, 0),
            Vector3.new(1.2, 0, 0),
            Vector3.new(-1.2, 0, 0)
        }

        for _, hive in ipairs(hives) do
            if not isActive() then break end
            if hasClaimedHive() then
                return
            end

            if not isHiveOccupied(hive) then
                firstFreeHive = firstFreeHive or hive
                local parts, prompts, clickDetectors = collectHiveTargets(hive)
                local standCf = getHiveStandCFrame(hive, parts)

                local _, hrp, hum = getChar()
                if hrp and hum then
                    tweenToCFrame(hrp, hum, standCf, 48)
                end

                for _, off in ipairs(stepOffsets) do
                    if not isActive() or hasClaimedHive() then
                        return
                    end
                    local _, curHrp, curHum = getChar()
                    if curHrp then
                        curHrp.Anchored = false
                        curHrp.CFrame = CFrame.new(standCf.Position + off)
                        curHrp.AssemblyLinearVelocity = Vector3.zero
                    end
                    if curHum then
                        pcall(function()
                            curHum:ChangeState(Enum.HumanoidStateType.Running)
                            curHum:MoveTo(standCf.Position + off)
                        end)
                    end

                    fireHiveClaimBundle(hive, parts, prompts, clickDetectors)
                    task.wait(0.32)

                    if hasClaimedHive() then
                        print("[BSS] Claim thành công tại:", tostring(hive.Name))
                        return
                    end
                end

                local afterHrp = select(2, getChar())
                if afterHrp and (afterHrp.Position - standCf.Position).Magnitude <= 8.0 and not isHiveOccupied(hive) then
                    env.__BSS_CLAIMED_HIVE_CF = standCf
                    print("[BSS] Đã gắn điểm nhận tổ dự phòng tại:", tostring(hive.Name))
                    return
                end
            end
        end

        if not env.__BSS_CLAIM_TRIED_IN_SERVER and not hasClaimedHive() then
            env.__BSS_CLAIM_TRIED_IN_SERVER = true
            pcall(scanHiveAndRemotesOnce, firstFreeHive or hives[1])
        end
    end)

    env.__BSS_CLAIMING = false
    if not okClaim then
        warn("[BSS] Lỗi trong quá trình claim hive")
    end
    return hasClaimedHive()
end

local function claimHiveFirstOnSproutFound()
    if hasClaimedHive() then
        return true
    end

    local deadline = os.clock() + 4.0
    while os.clock() < deadline and not workspace:FindFirstChild("Honeycombs") do
        if not isActive() then return false end
        task.wait(0.2)
    end

    return claimFirstAvailableHive()
end

local function getQueueTeleportFn()
    local candidates = {
        queue_on_teleport,
        queueonteleport,
        type(getgenv) == "function" and getgenv().queue_on_teleport or nil,
        type(getgenv) == "function" and getgenv().queueonteleport or nil,
        type(syn) == "table" and syn.queue_on_teleport or nil,
        type(fluxus) == "table" and fluxus.queue_on_teleport or nil,
        type(krnl) == "table" and krnl.queue_on_teleport or nil
    }
    for _, fn in ipairs(candidates) do
        if type(fn) == "function" then
            return fn
        end
    end
    return nil
end

local function queueNextServerRun()
    saveVisitedToDisk()
    local queueFn = getQueueTeleportFn()
    if not queueFn then
        return false
    end

    local visitedEncoded = "{}"
    pcall(function()
        visitedEncoded = HttpService:JSONEncode(env.__BSS_VISITED_SERVERS or {})
    end)

    local bustUrl = SCRIPT_URL .. "?t=" .. tostring(os.time())
    local payload = string.format([[
        task.spawn(function()
            if not game:IsLoaded() then
                game.Loaded:Wait()
            end
            local Players = game:GetService("Players")
            local HttpService = game:GetService("HttpService")
            while not Players.LocalPlayer do
                task.wait(0.15)
            end
            while not Players.LocalPlayer.Character do
                task.wait(0.15)
            end
            task.wait(0.8)

            local g = (type(getgenv) == "function" and getgenv()) or _G
            g.__BSS_VISITED_SERVERS = g.__BSS_VISITED_SERVERS or {}
            local okDec, pastVisited = pcall(function()
                return HttpService:JSONDecode(%q)
            end)
            if okDec and type(pastVisited) == "table" then
                for k, v in pairs(pastVisited) do
                    g.__BSS_VISITED_SERVERS[k] = math.max(tonumber(g.__BSS_VISITED_SERVERS[k]) or 0, tonumber(v) or os.time())
                end
            end
            if game.JobId and game.JobId ~= "" then
                g.__BSS_VISITED_SERVERS[game.JobId] = os.time()
            end

            g.Role = %q
            g.AutoJoinFound = %s
            g.KeepSearching = %s
            g.AutoDig = %s
            g.AutoSprinkler = %s
            g.AutoCollectTokens = %s
            g.UseTokenFilter = %s
            g.AutoConvert = %s
            g.AutoSproutHop = %s
            g.WalkSpeed = %s
            g.__BSS_HOPPING = false
            g.__BSS_CLAIM_TRIED_IN_SERVER = false
            g.__BSS_CLAIMED_HIVE_CF = nil

            local ok, err = pcall(function()
                loadstring(game:HttpGet(%q))()
            end)
            if not ok then
                warn("[BSS] Lỗi khi tự chạy lại ở server mới:", err)
            end
        end)
    ]],
        visitedEncoded,
        tostring(env.Role or "MAIN_1"),
        tostring(env.AutoJoinFound == true),
        tostring(env.KeepSearching == true),
        tostring(env.AutoDig == true),
        tostring(env.AutoSprinkler == true),
        tostring(env.AutoCollectTokens == true),
        tostring(env.UseTokenFilter == true),
        tostring(env.AutoConvert == true),
        tostring(env.AutoSproutHop == true),
        tostring(tonumber(env.WalkSpeed) or 75),
        bustUrl
    )

    return pcall(queueFn, payload)
end

local function getGuiParent()
    if type(gethui) == "function" then
        local ok, ui = pcall(gethui)
        if ok and ui then
            return ui
        end
    end
    local okCore, coreGui = pcall(function()
        return game:GetService("CoreGui")
    end)
    if okCore and coreGui then
        return coreGui
    end
    return LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui")
end

local function createMenu()
    local parent = getGuiParent()
    local oldGui = parent:FindFirstChild("BSS_Helper_Menu")
    if oldGui then
        oldGui:Destroy()
    end

    local fullHeight = 297

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "BSS_Helper_Menu"
    screenGui.ResetOnSpawn = false
    screenGui.DisplayOrder = 999
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = parent

    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainFrame"
    mainFrame.Size = UDim2.new(0, 230, 0, fullHeight)
    mainFrame.Position = UDim2.new(0, 20, 0.3, 0)
    mainFrame.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
    mainFrame.BorderSizePixel = 0
    mainFrame.Active = true
    mainFrame.Draggable = true
    mainFrame.Parent = screenGui

    local mainCorner = Instance.new("UICorner")
    mainCorner.CornerRadius = UDim.new(0, 10)
    mainCorner.Parent = mainFrame

    local titleBar = Instance.new("Frame")
    titleBar.Size = UDim2.new(1, 0, 0, 36)
    titleBar.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
    titleBar.BorderSizePixel = 0
    titleBar.Parent = mainFrame

    local titleCorner = Instance.new("UICorner")
    titleCorner.CornerRadius = UDim.new(0, 10)
    titleCorner.Parent = titleBar

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -40, 1, 0)
    titleLabel.Position = UDim2.new(0, 10, 0, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text = "BSS Menu [" .. tostring(env.Role or "MAIN_1") .. "]"
    titleLabel.TextColor3 = Color3.fromRGB(255, 215, 64)
    titleLabel.TextSize = 13
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.Parent = titleBar

    local toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(0, 28, 0, 28)
    toggleBtn.Position = UDim2.new(1, -32, 0, 4)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(60, 65, 82)
    toggleBtn.Text = "-"
    toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    toggleBtn.TextSize = 16
    toggleBtn.Font = Enum.Font.GothamBold
    toggleBtn.Parent = titleBar

    local toggleCorner = Instance.new("UICorner")
    toggleCorner.CornerRadius = UDim.new(0, 6)
    toggleCorner.Parent = toggleBtn

    local listContainer = Instance.new("Frame")
    listContainer.Name = "ListContainer"
    listContainer.Size = UDim2.new(1, -16, 1, -46)
    listContainer.Position = UDim2.new(0, 8, 0, 42)
    listContainer.BackgroundTransparency = 1
    listContainer.Parent = mainFrame

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 5)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = listContainer

    local minimized = false
    toggleBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        listContainer.Visible = not minimized
        mainFrame.Size = minimized and UDim2.new(0, 230, 0, 36) or UDim2.new(0, 230, 0, fullHeight)
        toggleBtn.Text = minimized and "+" or "-"
    end)

    local function addFeatureToggle(text, key, order)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 0, 27)
        btn.LayoutOrder = order
        btn.BorderSizePixel = 0
        btn.TextSize = 12
        btn.Font = Enum.Font.GothamSemibold
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Parent = listContainer

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 6)
        corner.Parent = btn

        local function refreshVisual()
            local enabled = env[key] == true
            btn.Text = text .. ": " .. (enabled and "ON" or "OFF")
            btn.BackgroundColor3 = enabled and Color3.fromRGB(46, 139, 87) or Color3.fromRGB(130, 48, 56)
        end

        refreshVisual()

        btn.MouseButton1Click:Connect(function()
            env[key] = not (env[key] == true)
            refreshVisual()
        end)
    end

    addFeatureToggle("Auto Dig", "AutoDig", 1)
    addFeatureToggle("Auto Sprinkler", "AutoSprinkler", 2)
    addFeatureToggle("Auto Tokens", "AutoCollectTokens", 3)
    addFeatureToggle("Token Filter", "UseTokenFilter", 4)
    addFeatureToggle("Auto Convert", "AutoConvert", 5)
    addFeatureToggle("Sprout Hop", "AutoSproutHop", 6)

    local speedRow = Instance.new("Frame")
    speedRow.Size = UDim2.new(1, 0, 0, 27)
    speedRow.LayoutOrder = 7
    speedRow.BackgroundColor3 = Color3.fromRGB(45, 49, 64)
    speedRow.BorderSizePixel = 0
    speedRow.Parent = listContainer

    local speedCorner = Instance.new("UICorner")
    speedCorner.CornerRadius = UDim.new(0, 6)
    speedCorner.Parent = speedRow

    local minusBtn = Instance.new("TextButton")
    minusBtn.Size = UDim2.new(0, 34, 1, 0)
    minusBtn.Position = UDim2.new(0, 0, 0, 0)
    minusBtn.BackgroundColor3 = Color3.fromRGB(130, 48, 56)
    minusBtn.Text = "-"
    minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    minusBtn.TextSize = 15
    minusBtn.Font = Enum.Font.GothamBold
    minusBtn.Parent = speedRow

    local minusCorner = Instance.new("UICorner")
    minusCorner.CornerRadius = UDim.new(0, 6)
    minusCorner.Parent = minusBtn

    local speedLabel = Instance.new("TextLabel")
    speedLabel.Size = UDim2.new(1, -68, 1, 0)
    speedLabel.Position = UDim2.new(0, 34, 0, 0)
    speedLabel.BackgroundTransparency = 1
    speedLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    speedLabel.TextSize = 12
    speedLabel.Font = Enum.Font.GothamSemibold
    speedLabel.Parent = speedRow

    local plusBtn = Instance.new("TextButton")
    plusBtn.Size = UDim2.new(0, 34, 1, 0)
    plusBtn.Position = UDim2.new(1, -34, 0, 0)
    plusBtn.BackgroundColor3 = Color3.fromRGB(46, 139, 87)
    plusBtn.Text = "+"
    plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    plusBtn.TextSize = 15
    plusBtn.Font = Enum.Font.GothamBold
    plusBtn.Parent = speedRow

    local plusCorner = Instance.new("UICorner")
    plusCorner.CornerRadius = UDim.new(0, 6)
    plusCorner.Parent = plusBtn

    local function refreshSpeed()
        env.WalkSpeed = math.clamp(tonumber(env.WalkSpeed) or 75, 16, 150)
        speedLabel.Text = "Walk Speed: " .. tostring(env.WalkSpeed)
        local _, _, hum = getChar()
        applyWalkSpeedToHum(hum)
    end

    refreshSpeed()

    minusBtn.MouseButton1Click:Connect(function()
        env.WalkSpeed = (tonumber(env.WalkSpeed) or 75) - 5
        refreshSpeed()
    end)

    plusBtn.MouseButton1Click:Connect(function()
        env.WalkSpeed = (tonumber(env.WalkSpeed) or 75) + 5
        refreshSpeed()
    end)
end

pcall(createMenu)

local function isTargetToken(tokenPart)
    if not tokenPart or not tokenPart.Parent then
        return false
    end
    if env.UseTokenFilter == false then
        return true
    end
    for _, child in ipairs(tokenPart:GetChildren()) do
        if child:IsA("Decal") and child.Texture ~= "" then
            local assetId = string.match(child.Texture, "%d+")
            if assetId and TargetTokens[assetId] then
                return true
            end
        end
    end
    return false
end

local function isValidSproutInstance(sprout)
    if not sprout or not sprout.Parent then return false end
    if sprout:IsA("Model") or sprout:IsA("BasePart") then
        local ok, pos = pcall(function()
            return sprout:GetPivot().Position
        end)
        return ok and typeof(pos) == "Vector3" and pos.Magnitude > 5
    end
    return false
end

local function findActiveSprout()
    local sproutsFolder = workspace:FindFirstChild("Sprouts")
    if sproutsFolder then
        for _, sprout in ipairs(sproutsFolder:GetChildren()) do
            if isValidSproutInstance(sprout) then
                return sprout
            end
        end
    end

    for _, obj in ipairs(workspace:GetChildren()) do
        if string.find(string.lower(obj.Name), "sprout") and isValidSproutInstance(obj) then
            return obj
        end
    end

    return nil
end

local function findNearestSproutToken(sproutCenterPos, maxRadius, skipSet)
    local collectibles = workspace:FindFirstChild("Collectibles")
    if not collectibles or not sproutCenterPos then return nil end

    local bestToken = nil
    local bestDist = maxRadius or 55

    for _, token in ipairs(collectibles:GetChildren()) do
        if token:IsA("BasePart") and token.Transparency < 0.85 and not (skipSet and skipSet[token]) and isTargetToken(token) then
            local flatDist = (Vector3.new(token.Position.X, 0, token.Position.Z) - Vector3.new(sproutCenterPos.X, 0, sproutCenterPos.Z)).Magnitude
            local heightDiff = math.abs(token.Position.Y - sproutCenterPos.Y)
            if flatDist <= bestDist and heightDiff <= 25 then
                bestDist = flatDist
                bestToken = token
            end
        end
    end

    return bestToken
end

local teleportFailedFlag = false
local lastAttemptedJobId = nil

TeleportService.TeleportInitFailed:Connect(function(player, teleportResult, message)
    if player == LocalPlayer then
        teleportFailedFlag = true
        env.__BSS_HOPPING = false
        if lastAttemptedJobId then
            markServerVisited(lastAttemptedJobId)
        end
        warn("[BSS] Teleport thất bại:", tostring(teleportResult), tostring(message))
    end
end)

local function shuffleList(list)
    for i = #list, 2, -1 do
        local j = math.random(1, i)
        list[i], list[j] = list[j], list[i]
    end
end

local function joinSpecificServer(targetPlaceId, targetJobId, sigKey)
    if not targetPlaceId or not targetJobId or targetJobId == "" or isServerVisited(targetJobId) then
        return false
    end
    if env.__BSS_HOPPING then return false end

    env.__BSS_HOPPING = true
    env.__BSS_SPROUT_MODE = false
    if sigKey then
        env.__BSS_USED_SIGNALS[sigKey] = true
    end

    markServerVisited(targetJobId)
    lastAttemptedJobId = targetJobId
    queueNextServerRun()
    teleportFailedFlag = false
    print("[BSS] Hop tới server tín hiệu:", string.sub(tostring(targetJobId), 1, 8))

    pcall(function()
        TeleportService:TeleportToPlaceInstance(targetPlaceId, targetJobId, LocalPlayer)
    end)

    local waited = 0
    while waited < 1.8 do
        if teleportFailedFlag then
            env.__BSS_HOPPING = false
            return false
        end
        task.wait(0.15)
        waited += 0.15
    end

    task.wait(1.0)
    env.__BSS_HOPPING = false
    return true
end

local function fetchServersByOrder(sortDir, maxPages, seenIds)
    local activeMidServers = {}
    local otherServers = {}
    local cursor = ""

    for _ = 1, maxPages do
        local url = string.format(
            "https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=%s&limit=100&excludeFullGames=true%s",
            tostring(PlaceId),
            sortDir,
            cursor ~= "" and ("&cursor=" .. HttpService:UrlEncode(cursor)) or ""
        )
        local ok, res = pcall(function()
            return game:HttpGet(url)
        end)
        if not ok or not res then break end

        local parseOk, decoded = pcall(function()
            return HttpService:JSONDecode(res)
        end)
        if not parseOk or not decoded or type(decoded.data) ~= "table" then break end

        for _, srv in ipairs(decoded.data) do
            local playing = tonumber(srv.playing)
            local maxPlayers = tonumber(srv.maxPlayers)
            if srv.id
                and not seenIds[srv.id]
                and not isServerVisited(srv.id)
                and playing
                and maxPlayers
                and playing < maxPlayers
            then
                seenIds[srv.id] = true
                if playing >= 2 and playing < maxPlayers then
                    table.insert(activeMidServers, srv)
                else
                    table.insert(otherServers, srv)
                end
            end
        end

        if decoded.nextPageCursor and decoded.nextPageCursor ~= "" then
            cursor = decoded.nextPageCursor
        else
            break
        end
    end

    shuffleList(activeMidServers)
    shuffleList(otherServers)

    local merged = {}
    for _, srv in ipairs(activeMidServers) do
        table.insert(merged, srv)
    end
    for _, srv in ipairs(otherServers) do
        table.insert(merged, srv)
    end
    return merged
end

local function fetchCandidateServers()
    loadVisitedFromDisk()
    local seenIds = {}
    local primaryDir = (env.__BSS_HOP_DIRECTION == "Asc") and "Asc" or "Desc"
    local secondaryDir = (primaryDir == "Desc") and "Asc" or "Desc"
    env.__BSS_HOP_DIRECTION = secondaryDir

    local servers = fetchServersByOrder(primaryDir, 5, seenIds)
    if #servers < 5 then
        local extra = fetchServersByOrder(secondaryDir, 5, seenIds)
        for _, srv in ipairs(extra) do
            table.insert(servers, srv)
        end
    end

    return servers
end

local function serverHop(forceSearch)
    if env.__BSS_HOPPING or env.__BSS_CLAIMING or env.__BSS_PLACING_SPRINKLER then return end
    if not forceSearch and (env.__BSS_SPROUT_SPOTTED or findActiveSprout()) then
        return
    end

    env.__BSS_HOPPING = true
    env.__BSS_SPROUT_MODE = false

    local candidates = fetchCandidateServers()
    if #candidates == 0 then
        env.__BSS_VISITED_SERVERS = {}
        if JobId and JobId ~= "" then
            env.__BSS_VISITED_SERVERS[JobId] = os.time()
        end
        saveVisitedToDisk()
        candidates = fetchCandidateServers()
    end

    if #candidates > 0 then
        for _, srv in ipairs(candidates) do
            if not isActive() or not env.AutoSproutHop then
                env.__BSS_HOPPING = false
                return
            end

            if isServerVisited(srv.id) then
                continue
            end

            if env.AutoJoinFound and not env.__BSS_SPROUT_SPOTTED then
                local sig = readLatestSproutSignal()
                if sig then
                    env.__BSS_HOPPING = false
                    joinSpecificServer(sig.placeId, sig.jobId, sig.key)
                    return
                end
            end

            if not forceSearch and (env.__BSS_SPROUT_SPOTTED or findActiveSprout()) then
                env.__BSS_HOPPING = false
                return
            end

            markServerVisited(srv.id)
            lastAttemptedJobId = srv.id
            teleportFailedFlag = false
            queueNextServerRun()
            print("[BSS] Hop tới server:", string.sub(tostring(srv.id), 1, 8), "| Người chơi:", tostring(srv.playing))

            pcall(function()
                TeleportService:TeleportToPlaceInstance(PlaceId, srv.id, LocalPlayer)
            end)

            local waited = 0
            while waited < 1.5 do
                if teleportFailedFlag then
                    break
                end
                if env.AutoJoinFound and not env.__BSS_SPROUT_SPOTTED then
                    local sig = readLatestSproutSignal()
                    if sig then
                        env.__BSS_HOPPING = false
                        joinSpecificServer(sig.placeId, sig.jobId, sig.key)
                        return
                    end
                end
                if not forceSearch and (env.__BSS_SPROUT_SPOTTED or findActiveSprout()) then
                    env.__BSS_HOPPING = false
                    return
                end
                task.wait(0.15)
                waited += 0.15
            end

            if not teleportFailedFlag then
                task.wait(1.0)
                env.__BSS_HOPPING = false
                return
            end
        end
    end

    queueNextServerRun()
    print("[BSS] Đang chuyển server qua Teleport dự phòng...")
    pcall(function()
        TeleportService:Teleport(PlaceId, LocalPlayer)
    end)
    task.wait(1.5)
    env.__BSS_HOPPING = false
end

local function onSproutDetected(sprout)
    env.__BSS_SPROUT_SPOTTED = true
    local pos = nil
    if sprout then
        pcall(function()
            pos = sprout:GetPivot().Position
        end)
    end
    publishSproutSignal(pos)

    if env.KeepSearching and not env.__BSS_SPROUT_MODE then
        env.__BSS_HOPPING = false
        serverHop(true)
        return true
    end

    env.__BSS_HOPPING = false
    return false
end

local function bindSproutListener()
    local sproutsFolder = workspace:FindFirstChild("Sprouts")
    if sproutsFolder then
        local existing = findActiveSprout()
        if existing then
            onSproutDetected(existing)
        end
        sproutsFolder.ChildAdded:Connect(function(child)
            if not isActive() then return end
            task.delay(0.1, function()
                if isActive() and isValidSproutInstance(child) then
                    onSproutDetected(child)
                end
            end)
        end)
    end
end

bindSproutListener()
workspace.ChildAdded:Connect(function(child)
    if not isActive() then return end
    if child.Name == "Sprouts" then
        bindSproutListener()
    elseif string.find(string.lower(child.Name), "sprout") and isValidSproutInstance(child) then
        task.delay(0.1, function()
            if isActive() and isValidSproutInstance(child) then
                onSproutDetected(child)
            end
        end)
    end
end)

task.spawn(function()
    while task.wait(0.5) do
        if not isActive() then break end
        local _, _, hum = getChar()
        applyWalkSpeedToHum(hum)
    end
end)

local function getOrEquipCollectorTool(char, hum)
    if not char or not hum then return nil end

    local equipped = char:FindFirstChildOfClass("Tool")
    if equipped and not isSprinklerTool(equipped) then
        return equipped
    end

    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if item:IsA("Tool") and not isSprinklerTool(item) then
                pcall(function()
                    hum:EquipTool(item)
                end)
                if item.Parent ~= char then
                    pcall(function()
                        item.Parent = char
                    end)
                end
                return item
            end
        end
    end

    return nil
end

local function performAutoDig()
    if env.__BSS_HOPPING or env.__BSS_CONVERTING or env.__BSS_CLAIMING or env.__BSS_PLACING_SPRINKLER then
        return
    end

    local char, _, hum = getChar()
    if not char or not hum then return end

    local tool = getOrEquipCollectorTool(char, hum)
    if tool then
        pcall(function()
            tool:Activate()
        end)

        for _, desc in ipairs(tool:GetDescendants()) do
            if desc:IsA("RemoteEvent") and desc.Name == "ClickEvent" then
                pcall(function()
                    desc:FireServer()
                end)
            end
        end
    end

    local events = ReplicatedStorage:FindFirstChild("Events")
    if events then
        local toolCollect = events:FindFirstChild("ToolCollect")
        if toolCollect and toolCollect:IsA("RemoteEvent") then
            pcall(function()
                toolCollect:FireServer()
            end)
        end
    end

    pcall(function()
        if type(mouse1click) == "function" then
            mouse1click()
        else
            VirtualUser:ClickButton1(Vector2.new(600, 350))
        end
    end)
end

task.spawn(function()
    while task.wait(0.22) do
        if not isActive() then break end
        if env.AutoDig then
            pcall(performAutoDig)
        end
    end
end)

task.spawn(function()
    while task.wait(1.5) do
        if not isActive() then break end
        if env.AutoConvert and not env.__BSS_HOPPING and not env.__BSS_CLAIMING and not env.__BSS_PLACING_SPRINKLER then
            pcall(function()
                local coreStats = LocalPlayer:FindFirstChild("CoreStats")
                local pollen = coreStats and coreStats:FindFirstChild("Pollen")
                local capacity = coreStats and coreStats:FindFirstChild("Capacity")
                if pollen and capacity and capacity.Value > 0 and pollen.Value >= capacity.Value then
                    env.__BSS_CONVERTING = true
                    local ok = pcall(function()
                        claimHiveFirstOnSproutFound()
                        local _, hrp, hum = getChar()
                        local spawnCf = getSpawnCFrameOrPos()
                        if hrp and hum and spawnCf then
                            tweenToCFrame(hrp, hum, spawnCf * CFrame.new(0, 3, 0), 48)
                            task.wait(0.7)
                            local events = ReplicatedStorage:FindFirstChild("Events")
                            local cmd = events and events:FindFirstChild("PlayerHiveCommand")
                            if cmd and cmd:IsA("RemoteEvent") then
                                cmd:FireServer("ToggleHoneyMaking")
                            end
                            local threshold = math.max(1, math.floor(capacity.Value * 0.03))
                            local elapsed = 0
                            repeat
                                task.wait(1)
                                elapsed += 1
                                local curChar = getChar()
                                if not curChar then break end
                            until pollen.Value <= threshold or not env.AutoConvert or not isActive() or elapsed >= 45
                            task.wait(0.8)
                        end
                    end)
                    if not ok then
                        warn("[BSS] Lỗi trong luồng Auto Convert")
                    end
                    env.__BSS_CONVERTING = false
                end
            end)
        end
    end
end)

task.spawn(function()
    if not game:IsLoaded() then
        pcall(function() game.Loaded:Wait() end)
    end
    task.wait(0.6)

    local farmOffsets = {
        Vector3.new(6, 0, 6),
        Vector3.new(-6, 0, 6),
        Vector3.new(-6, 0, -6),
        Vector3.new(6, 0, -6)
    }

    while true do
        if not isActive() then break end

        if env.AutoSproutHop and not env.__BSS_CONVERTING then
            local sprout = findActiveSprout()
            if not sprout then
                local waitDeadline = os.clock() + 1.2
                while os.clock() < waitDeadline do
                    if not isActive() or not env.AutoSproutHop then break end

                    if env.AutoJoinFound and not env.__BSS_HOPPING then
                        local sig = readLatestSproutSignal()
                        if sig then
                            joinSpecificServer(sig.placeId, sig.jobId, sig.key)
                            break
                        end
                    end

                    sprout = findActiveSprout()
                    if sprout then break end
                    task.wait(0.15)
                end
            end

            if not sprout then
                env.__BSS_SPROUT_SPOTTED = false
                if not env.__BSS_HOPPING then
                    serverHop(false)
                end
                task.wait(0.35)
                continue
            end

            env.__BSS_SPROUT_SPOTTED = true
            publishSproutSignal(sprout:GetPivot().Position)

            if env.KeepSearching and not env.__BSS_SPROUT_MODE then
                serverHop(true)
                task.wait(0.35)
                continue
            end

            claimHiveFirstOnSproutFound()

            env.__BSS_SPROUT_MODE = true
            local sproutPos = sprout:GetPivot().Position
            local _, hrp, hum = getChar()

            if hrp and hum then
                tweenToCFrame(hrp, hum, CFrame.new(sproutPos + Vector3.new(0, 3, 4)), 48, function()
                    return (not env.AutoSproutHop) or env.__BSS_CONVERTING
                end)

                placeSprinklerAtSprout(sproutPos)

                local noTokenSince = os.clock()
                local farmStep = 1
                local lootedCount = 0
                local skippedTokens = setmetatable({}, { __mode = "k" })

                while isActive() and env.AutoSproutHop and not env.__BSS_CONVERTING do
                    local _, curHrp, curHum = getChar()
                    if not curHrp or not curHum then break end

                    local currentSproutPos = sprout.Parent and sprout:GetPivot().Position or sproutPos
                    local token = (env.AutoCollectTokens ~= false) and findNearestSproutToken(currentSproutPos, 55, skippedTokens) or nil

                    if token then
                        noTokenSince = os.clock()
                        local reached = runToPos(curHrp, curHum, token.Position, 1.8, function()
                            return (not env.AutoSproutHop) or env.__BSS_CONVERTING or (not token.Parent) or token.Transparency >= 0.85
                        end)
                        if not reached then
                            skippedTokens[token] = true
                        end
                        lootedCount += 1
                        if lootedCount % 6 == 0 then
                            task.wait(0.22)
                        else
                            task.wait(0.14)
                        end
                    elseif sprout.Parent then
                        local offset = farmOffsets[farmStep]
                        farmStep = (farmStep % #farmOffsets) + 1
                        runToPos(curHrp, curHum, currentSproutPos + offset, 1.8, function()
                            return (not env.AutoSproutHop) or env.__BSS_CONVERTING
                        end)
                        task.wait(0.28)
                    else
                        stopWalk(curHum, curHrp)
                        if os.clock() - noTokenSince >= 4 then
                            env.__BSS_SPROUT_MODE = false
                            env.__BSS_SPROUT_SPOTTED = false
                            serverHop(false)
                            break
                        end
                        task.wait(0.35)
                    end
                end
            end

            env.__BSS_SPROUT_MODE = false
        end

        task.wait(0.35)
    end
end)
