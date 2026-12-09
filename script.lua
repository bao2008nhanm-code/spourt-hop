local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

local function getChar()
    local char = LocalPlayer.Character
    if not char or not char.Parent then return nil, nil, nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return nil, nil, nil end
    return char, hrp, hum
end

local function matchesLocalPlayer(val)
    if val == nil then return false end
    if val == LocalPlayer then return true end
    local s = tostring(val)
    if s == "" or s == "None" or s == "nil" or s == "0" or s == "Empty" then
        return false
    end
    return s == LocalPlayer.Name
        or s == tostring(LocalPlayer.UserId)
        or string.find(string.lower(s), string.lower(LocalPlayer.Name), 1, true) ~= nil
end

local function hasValidSpawnValue()
    for _, child in ipairs(LocalPlayer:GetChildren()) do
        if child:IsA("ValueBase") and (string.find(string.lower(child.Name), "spawn") or string.find(string.lower(child.Name), "hive")) then
            local v = child.Value
            if typeof(v) == "CFrame" and v.Position.Magnitude > 5 then
                return true
            elseif typeof(v) == "Vector3" and v.Magnitude > 5 then
                return true
            elseif typeof(v) == "Instance" then
                return true
            end
        end
    end

    local attrSpawn = LocalPlayer:GetAttribute("SpawnPos") or LocalPlayer:GetAttribute("HivePos")
    if typeof(attrSpawn) == "CFrame" and attrSpawn.Position.Magnitude > 5 then
        return true
    elseif typeof(attrSpawn) == "Vector3" and attrSpawn.Magnitude > 5 then
        return true
    end

    return false
end

local function isHiveOwnedByMe(hive)
    if not hive then return false end

    for _, desc in ipairs(hive:GetDescendants()) do
        if desc:IsA("ValueBase") then
            local n = string.lower(desc.Name)
            if string.find(n, "owner") or string.find(n, "player") or string.find(n, "claim") then
                if matchesLocalPlayer(desc.Value) then
                    return true
                end
            end
        end
    end

    local attrOwner = hive:GetAttribute("Owner") or hive:GetAttribute("HiveOwner") or hive:GetAttribute("ClaimedBy")
    if matchesLocalPlayer(attrOwner) then
        return true
    end

    return false
end

local function hasClaimedHive()
    if hasValidSpawnValue() then
        return true
    end

    local honeycombs = workspace:FindFirstChild("Honeycombs")
    if honeycombs then
        for _, hive in ipairs(honeycombs:GetChildren()) do
            if isHiveOwnedByMe(hive) then
                return true
            end
        end
    end

    return false
end

local function isHiveOccupied(hive)
    if isHiveOwnedByMe(hive) then
        return false
    end

    for _, desc in ipairs(hive:GetDescendants()) do
        if desc:IsA("ValueBase") then
            local n = string.lower(desc.Name)
            if string.find(n, "owner") or string.find(n, "claim") then
                local v = desc.Value
                if v ~= nil and not matchesLocalPlayer(v) then
                    local s = tostring(v)
                    if s ~= "" and s ~= "None" and s ~= "nil" and s ~= "0" and s ~= "Empty" then
                        return true
                    end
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

local function scorePadPart(part, pivotPos)
    local score = 0
    local n = string.lower(part.Name)
    local hasTouch = part:FindFirstChildOfClass("TouchTransmitter") ~= nil
    local hasPrompt = part:FindFirstChildOfClass("ProximityPrompt") ~= nil
    local hasClick = part:FindFirstChildOfClass("ClickDetector") ~= nil
    local isCylinder = part:IsA("Part") and part.Shape == Enum.PartType.Cylinder

    if hasTouch then score += 120 end
    if hasPrompt or hasClick then score += 100 end
    if isCylinder then score += 70 end
    if string.find(n, "claim", 1, true) then score += 60 end
    if string.find(n, "pad", 1, true) or string.find(n, "circle", 1, true) or string.find(n, "plate", 1, true) then
        score += 45
    end
    if string.find(n, "hive", 1, true) then score += 20 end

    if math.max(part.Size.X, part.Size.Z) > 35 then
        score -= 80
    end

    local dist = (part.Position - pivotPos).Magnitude
    score -= math.clamp(dist * 0.5, 0, 25)
    return score
end

local function collectHiveClaimTargets(hive)
    local scored = {}
    local prompts = {}
    local clickDetectors = {}
    local pivotPos = hive:GetPivot().Position

    for _, desc in ipairs(hive:GetDescendants()) do
        if desc:IsA("ProximityPrompt") then
            table.insert(prompts, desc)
            if desc.Parent and desc.Parent:IsA("BasePart") then
                table.insert(scored, { part = desc.Parent, score = scorePadPart(desc.Parent, pivotPos) + 50 })
            end
        elseif desc:IsA("ClickDetector") then
            table.insert(clickDetectors, desc)
            if desc.Parent and desc.Parent:IsA("BasePart") then
                table.insert(scored, { part = desc.Parent, score = scorePadPart(desc.Parent, pivotPos) + 50 })
            end
        elseif desc:IsA("BasePart") then
            local sc = scorePadPart(desc, pivotPos)
            if sc > 0 then
                table.insert(scored, { part = desc, score = sc })
            end
        end
    end

    table.sort(scored, function(a, b)
        return a.score > b.score
    end)

    local parts = {}
    local seen = {}
    for _, entry in ipairs(scored) do
        if not seen[entry.part] then
            seen[entry.part] = true
            table.insert(parts, entry.part)
        end
    end

    return parts, prompts, clickDetectors
end

local function moveToPad(hrp, hum, pad)
    if not hrp or not pad then return end
    local yTop = pad.Position.Y + (pad.Size.Y * 0.5) + 3.0
    local targetCf = CFrame.new(pad.Position.X, yTop, pad.Position.Z)
    local dist = (hrp.Position - targetCf.Position).Magnitude

    if hum then
        pcall(function() hum:MoveTo(hrp.Position) end)
    end

    if dist <= 3.0 then
        hrp.CFrame = targetCf
        hrp.AssemblyLinearVelocity = Vector3.zero
        return
    end

    local duration = math.clamp(dist / 50, 0.25, 3.5)
    if hum then
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.Physics) end)
    end
    hrp.Anchored = false
    hrp.AssemblyLinearVelocity = Vector3.zero

    local tween = TweenService:Create(
        hrp,
        TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
        { CFrame = targetCf }
    )
    tween:Play()
    tween.Completed:Wait()

    hrp.CFrame = targetCf
    hrp.AssemblyLinearVelocity = Vector3.zero
    if hum then
        pcall(function()
            hum:ChangeState(Enum.HumanoidStateType.Running)
            hum:MoveTo(targetCf.Position)
        end)
    end
end

local function triggerClaimActions(hive, parts, prompts, clickDetectors)
    local char, hrp = getChar()
    local limbs = { hrp }
    if char then
        for _, name in ipairs({ "Right Leg", "Left Leg", "Head", "Torso", "UpperTorso" }) do
            local limb = char:FindFirstChild(name)
            if limb and limb:IsA("BasePart") then
                table.insert(limbs, limb)
            end
        end
    end

    if type(firetouchinterest) == "function" then
        for _, part in ipairs(parts) do
            if part and part.Parent then
                for _, limb in ipairs(limbs) do
                    if limb and limb.Parent then
                        pcall(function()
                            firetouchinterest(limb, part, 0)
                            task.wait(0.025)
                            firetouchinterest(limb, part, 1)
                        end)
                    end
                end
            end
        end
    end

    for _, prompt in ipairs(prompts) do
        if prompt and prompt.Parent and type(fireproximityprompt) == "function" then
            pcall(function()
                prompt.Enabled = true
                fireproximityprompt(prompt)
            end)
        end
    end

    for _, cd in ipairs(clickDetectors) do
        if cd and cd.Parent and type(fireclickdetector) == "function" then
            pcall(function()
                fireclickdetector(cd)
            end)
        end
    end

    local hiveNum = tonumber(string.match(tostring(hive.Name), "%d+"))
    local events = ReplicatedStorage:FindFirstChild("Events")
    if events then
        local claimRemote = events:FindFirstChild("ClaimHive")
        if claimRemote and claimRemote:IsA("RemoteEvent") then
            pcall(function() claimRemote:FireServer(hiveNum or hive) end)
            pcall(function() claimRemote:FireServer(hive.Name) end)
        elseif claimRemote and claimRemote:IsA("RemoteFunction") then
            pcall(function() claimRemote:InvokeServer(hiveNum or hive) end)
        end

        local hiveCmd = events:FindFirstChild("PlayerHiveCommand")
        if hiveCmd and hiveCmd:IsA("RemoteEvent") then
            pcall(function() hiveCmd:FireServer("ClaimHive", hiveNum or hive) end)
            pcall(function() hiveCmd:FireServer("ClaimHive", hive) end)
        end
    end
end

local function claimHiveOnly()
    if not game:IsLoaded() then
        pcall(function() game.Loaded:Wait() end)
    end

    local deadline = os.clock() + 5.0
    while os.clock() < deadline and not select(2, getChar()) do
        task.wait(0.15)
    end

    if hasClaimedHive() then
        print("[ClaimHive] Đã có tổ sẵn.")
        return true
    end

    local honeycombs = workspace:FindFirstChild("Honeycombs")
    if not honeycombs then
        warn("[ClaimHive] Không tìm thấy workspace.Honeycombs.")
        return false
    end

    for _, hive in ipairs(getSortedHoneycombs()) do
        if not isHiveOccupied(hive) then
            local parts, prompts, clickDetectors = collectHiveClaimTargets(hive)
            local pad = parts[1]
            if pad then
                local _, hrp, hum = getChar()
                moveToPad(hrp, hum, pad)
                triggerClaimActions(hive, parts, prompts, clickDetectors)
                task.wait(0.45)

                if hasClaimedHive() then
                    print("[ClaimHive] Đã nhận tổ thành công:", tostring(hive.Name))
                    return true
                end
            end
        end
    end

    warn("[ClaimHive] Đã quét các tổ trống nhưng chưa xác nhận nhận được tổ.")
    return false
end

task.spawn(claimHiveOnly)
