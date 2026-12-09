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

local function isAlreadyClaimed()
    local spawnVal = LocalPlayer:FindFirstChild("SpawnPos")
    if spawnVal and spawnVal:IsA("ValueBase") then
        local v = spawnVal.Value
        if typeof(v) == "CFrame" and v.Position.Magnitude > 5 then return true end
        if typeof(v) == "Vector3" and v.Magnitude > 5 then return true end
    end

    local attrSpawn = LocalPlayer:GetAttribute("SpawnPos") or LocalPlayer:GetAttribute("HivePos")
    if typeof(attrSpawn) == "CFrame" and attrSpawn.Position.Magnitude > 5 then return true end
    if typeof(attrSpawn) == "Vector3" and attrSpawn.Magnitude > 5 then return true end

    return false
end

local function findClaimCandidates()
    local candidates = {}
    local seen = {}

    local function addPart(part, prompt, cd, bonus)
        if not part or not part:IsA("BasePart") or seen[part] then return end
        seen[part] = true

        local score = bonus or 0
        local n = string.lower(part.Name)
        local pName = part.Parent and string.lower(part.Parent.Name) or ""
        local maxXZ = math.max(part.Size.X, part.Size.Z)

        if prompt then score += 150 end
        if cd then score += 120 end
        if part:FindFirstChildOfClass("TouchTransmitter") then score += 100 end
        if part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then score += 90 end
        if string.find(n, "claim") or string.find(n, "circle") or string.find(n, "pad") then score += 80 end
        if string.find(pName, "claim") or string.find(pName, "hive") or string.find(pName, "honey") then score += 40 end

        if maxXZ > 30 then
            score -= 130
        elseif maxXZ >= 3 and maxXZ <= 18 then
            score += 25
        end

        if score > 40 then
            table.insert(candidates, {
                part = part,
                prompt = prompt,
                cd = cd,
                score = score
            })
        end
    end

    for _, desc in ipairs(workspace:GetDescendants()) do
        if desc:IsA("ProximityPrompt") then
            local low = string.lower(desc.Name .. " " .. desc.ActionText .. " " .. desc.ObjectText)
            local bonus = (string.find(low, "claim") or string.find(low, "hive")) and 120 or 20
            local targetPart = desc.Parent and (desc.Parent:IsA("BasePart") and desc.Parent or desc.Parent:FindFirstChildWhichIsA("BasePart", true))
            addPart(targetPart, desc, nil, bonus)
        elseif desc:IsA("ClickDetector") then
            local targetPart = desc.Parent and (desc.Parent:IsA("BasePart") and desc.Parent or desc.Parent:FindFirstChildWhichIsA("BasePart", true))
            addPart(targetPart, nil, desc, 60)
        elseif desc:IsA("BasePart") then
            local n = string.lower(desc.Name)
            if string.find(n, "claim") or string.find(n, "circle") or string.find(n, "pad") then
                local pr = desc:FindFirstChildWhichIsA("ProximityPrompt", true)
                local cd = desc:FindFirstChildWhichIsA("ClickDetector", true)
                addPart(desc, pr, cd, 50)
            end
        end
    end

    table.sort(candidates, function(a, b)
        return a.score > b.score
    end)

    return candidates
end

local function standOnPadAndTrigger(entry)
    local _, hrp, hum = getChar()
    if not hrp or not hum or not entry or not entry.part then return false end

    local pad = entry.part
    local targetPos = Vector3.new(pad.Position.X, pad.Position.Y + (pad.Size.Y * 0.5) + 3.0, pad.Position.Z)
    local targetCf = CFrame.new(targetPos)

    local dist = (hrp.Position - targetPos).Magnitude
    if dist > 2.5 then
        local dur = math.clamp(dist / 50, 0.2, 3.0)
        hrp.Anchored = false
        local tw = TweenService:Create(
            hrp,
            TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
            { CFrame = targetCf }
        )
        tw:Play()
        tw.Completed:Wait()
    end

    for _ = 1, 6 do
        if isAlreadyClaimed() then return true end
        local char, curHrp, curHum = getChar()
        if not curHrp or not curHum then break end

        curHrp.CFrame = targetCf
        curHrp.AssemblyLinearVelocity = Vector3.zero
        pcall(function() curHum:MoveTo(targetPos) end)

        if entry.prompt and entry.prompt.Parent and type(fireproximityprompt) == "function" then
            pcall(function()
                entry.prompt.Enabled = true
                entry.prompt.MaxActivationDistance = math.max(entry.prompt.MaxActivationDistance, 25)
                fireproximityprompt(entry.prompt)
            end)
        end

        for _, desc in ipairs(pad:GetDescendants()) do
            if desc:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
                pcall(function()
                    desc.Enabled = true
                    desc.MaxActivationDistance = math.max(desc.MaxActivationDistance, 25)
                    fireproximityprompt(desc)
                end)
            end
        end

        if entry.cd and entry.cd.Parent and type(fireclickdetector) == "function" then
            pcall(function() fireclickdetector(entry.cd) end)
        end

        if type(firetouchinterest) == "function" then
            for _, limbName in ipairs({ "HumanoidRootPart", "Right Leg", "Left Leg", "Torso", "UpperTorso" }) do
                local limb = char:FindFirstChild(limbName)
                if limb and limb:IsA("BasePart") then
                    pcall(function()
                        firetouchinterest(limb, pad, 0)
                        task.wait(0.02)
                        firetouchinterest(limb, pad, 1)
                    end)
                end
            end
        end

        local events = ReplicatedStorage:FindFirstChild("Events")
        if events then
            local claimRem = events:FindFirstChild("ClaimHive")
            if claimRem and claimRem:IsA("RemoteEvent") then
                pcall(function() claimRem:FireServer() end)
            end
        end

        task.wait(0.25)
    end

    return isAlreadyClaimed()
end

task.spawn(function()
    if not game:IsLoaded() then pcall(function() game.Loaded:Wait() end) end
    local t0 = os.clock()
    while os.clock() - t0 < 5 and not select(2, getChar()) do
        task.wait(0.15)
    end

    if isAlreadyClaimed() then
        print("[ClaimHive] Đã nhận tổ sẵn.")
        return
    end

    local candidates = findClaimCandidates()
    print("[ClaimHive] Tìm thấy số pad/prompt ứng viên:", #candidates)

    for _, entry in ipairs(candidates) do
        if isAlreadyClaimed() then
            print("[ClaimHive] Đã nhận tổ thành công.")
            return
        end
        print("[ClaimHive] Thử pad:", entry.part:GetFullName(), "| Score:", entry.score)
        if standOnPadAndTrigger(entry) then
            print("[ClaimHive] Nhận tổ thành công tại:", entry.part.Name)
            return
        end
    end

    warn("[ClaimHive] Vẫn chưa nhận được tổ.")
end)
