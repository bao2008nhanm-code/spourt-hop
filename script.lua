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

local function getHiveContainer()
    if workspace:FindFirstChild("Honeycombs") then
        return workspace.Honeycombs
    end
    for _, obj in ipairs(workspace:GetChildren()) do
        local low = string.lower(obj.Name)
        if string.find(low, "hive") or string.find(low, "honeycomb") then
            return obj
        end
    end
    return nil
end

local function isOwned(obj)
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("ObjectValue") or d:IsA("StringValue") or d:IsA("IntValue") or d:IsA("NumberValue") then
            local n = string.lower(d.Name)
            if string.find(n, "owner") or string.find(n, "player") or string.find(n, "claim") then
                local v = d.Value
                if v == LocalPlayer or tostring(v) == LocalPlayer.Name or tostring(v) == tostring(LocalPlayer.UserId) then
                    return true
                end
            end
        end
    end
    local attr = obj:GetAttribute("Owner") or obj:GetAttribute("HiveOwner") or obj:GetAttribute("ClaimedBy")
    return attr == LocalPlayer or tostring(attr) == LocalPlayer.Name
end

local function isOccupiedByOther(obj)
    if isOwned(obj) then return false end
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("ObjectValue") or d:IsA("StringValue") then
            local n = string.lower(d.Name)
            if string.find(n, "owner") or string.find(n, "claim") then
                local v = d.Value
                if v ~= nil and tostring(v) ~= "" and tostring(v) ~= "None" and tostring(v) ~= "nil" then
                    if v ~= LocalPlayer and tostring(v) ~= LocalPlayer.Name then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function findBestPad(hive)
    local bestPart = nil
    local bestScore = -9999
    local pivot = hive:GetPivot().Position

    for _, d in ipairs(hive:GetDescendants()) do
        if d:IsA("BasePart") then
            local score = 0
            local n = string.lower(d.Name)
            local maxXZ = math.max(d.Size.X, d.Size.Z)

            if d:IsA("Part") and d.Shape == Enum.PartType.Cylinder then score += 120 end
            if d:FindFirstChildOfClass("TouchTransmitter") then score += 100 end
            if d:FindFirstChildOfClass("ProximityPrompt") then score += 110 end
            if d:FindFirstChildOfClass("ClickDetector") then score += 90 end
            if string.find(n, "claim") or string.find(n, "circle") or string.find(n, "pad") then score += 70 end
            if maxXZ > 30 then score -= 120 end
            if (d.Position - pivot).Magnitude > 40 then score -= 50 end

            if score > bestScore then
                bestScore = score
                bestPart = d
            end
        end
    end

    if bestPart then
        return bestPart
    end

    if hive:IsA("BasePart") then
        return hive
    end
    return nil
end

local function goToAndTryClaim(hive, pad)
    local _, hrp, hum = getChar()
    if not hrp or not hum or not pad then return false end

    local targetPos = Vector3.new(pad.Position.X, pad.Position.Y + (pad.Size.Y * 0.5) + 3, pad.Position.Z)
    local targetCf = CFrame.new(targetPos)

    local dist = (hrp.Position - targetPos).Magnitude
    if dist > 2.5 then
        local dur = math.clamp(dist / 50, 0.2, 3.0)
        hrp.Anchored = false
        local tw = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = targetCf })
        tw:Play()
        tw.Completed:Wait()
    end

    for _ = 1, 5 do
        local char, curHrp, curHum = getChar()
        if not curHrp or not curHum then break end
        curHrp.CFrame = targetCf
        curHrp.AssemblyLinearVelocity = Vector3.zero
        pcall(function() curHum:MoveTo(targetPos) end)

        if type(firetouchinterest) == "function" and pad:IsA("BasePart") then
            for _, partName in ipairs({ "HumanoidRootPart", "Right Leg", "Left Leg", "Torso", "UpperTorso" }) do
                local limb = char:FindFirstChild(partName)
                if limb and limb:IsA("BasePart") then
                    pcall(function()
                        firetouchinterest(limb, pad, 0)
                        task.wait(0.02)
                        firetouchinterest(limb, pad, 1)
                    end)
                end
            end
        end

        for _, desc in ipairs(hive:GetDescendants()) do
            if desc:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
                pcall(function()
                    desc.Enabled = true
                    fireproximityprompt(desc)
                end)
            elseif desc:IsA("ClickDetector") and type(fireclickdetector) == "function" then
                pcall(function()
                    fireclickdetector(desc)
                end)
            end
        end

        local events = ReplicatedStorage:FindFirstChild("Events")
        if events then
            local num = tonumber(string.match(tostring(hive.Name), "%d+"))
            for _, rName in ipairs({ "ClaimHive", "PlayerHiveCommand" }) do
                local rem = events:FindFirstChild(rName)
                if rem and rem:IsA("RemoteEvent") then
                    if rName == "ClaimHive" then
                        pcall(function() rem:FireServer(num or hive) end)
                    else
                        pcall(function() rem:FireServer("ClaimHive", num or hive) end)
                    end
                end
            end
        end

        if isOwned(hive) then
            return true
        end
        task.wait(0.18)
    end

    return isOwned(hive)
end

task.spawn(function()
    if not game:IsLoaded() then pcall(function() game.Loaded:Wait() end) end
    local t0 = os.clock()
    while os.clock() - t0 < 5 and not select(2, getChar()) do
        task.wait(0.15)
    end

    local container = getHiveContainer()
    if not container then
        warn("[ClaimHive] Không tìm thấy folder chứa Hive.")
        return
    end

    for _, hive in ipairs(container:GetChildren()) do
        if isOwned(hive) then
            print("[ClaimHive] Đã có tổ:", hive.Name)
            return
        end
        if not isOccupiedByOther(hive) then
            local pad = findBestPad(hive)
            if pad then
                print("[ClaimHive] Thử nhận tổ:", hive.Name, "| Pad:", pad.Name)
                if goToAndTryClaim(hive, pad) then
                    print("[ClaimHive] Thành công tại:", hive.Name)
                    return
                end
            end
        end
    end

    warn("[ClaimHive] Hết danh sách tổ trống. Hãy gửi log Bước 1 để mình chỉnh đúng cấu trúc game.")
end)
