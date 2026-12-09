local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

local function getChar()
	local char = LocalPlayer.Character
	if not char or not char.Parent then
		return nil, nil, nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return nil, nil, nil
	end
	return char, hrp, hum
end

local function hasClaimedHive()
	local spawnVal = LocalPlayer:FindFirstChild("SpawnPos")
	if spawnVal and spawnVal:IsA("ValueBase") then
		local v = spawnVal.Value
		if typeof(v) == "CFrame" and v.Position.Magnitude > 5 then
			return true
		end
		if typeof(v) == "Vector3" and v.Magnitude > 5 then
			return true
		end
	end

	local attrSpawn = LocalPlayer:GetAttribute("SpawnPos") or LocalPlayer:GetAttribute("HivePos")
	if typeof(attrSpawn) == "CFrame" and attrSpawn.Position.Magnitude > 5 then
		return true
	end
	if typeof(attrSpawn) == "Vector3" and attrSpawn.Magnitude > 5 then
		return true
	end

	local honeycombs = workspace:FindFirstChild("Honeycombs")
	if honeycombs then
		for _, hive in ipairs(honeycombs:GetChildren()) do
			for _, desc in ipairs(hive:GetDescendants()) do
				if desc:IsA("ValueBase") then
					local n = string.lower(desc.Name)
					if string.find(n, "owner", 1, true) or string.find(n, "claim", 1, true) then
						local valStr = tostring(desc.Value)
						if desc.Value == LocalPlayer or valStr == LocalPlayer.Name or valStr == tostring(LocalPlayer.UserId) then
							return true
						end
					end
				end
			end
		end
	end

	return false
end

local function getHoneycombs()
	local hc = workspace:FindFirstChild("Honeycombs")
	if hc then
		local list = hc:GetChildren()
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
	return {}
end

local function isHiveTaken(hive)
	for _, desc in ipairs(hive:GetDescendants()) do
		if desc:IsA("ValueBase") then
			local n = string.lower(desc.Name)
			if string.find(n, "owner", 1, true) or string.find(n, "claim", 1, true) then
				local v = desc.Value
				local s = tostring(v)
				if v ~= nil and s ~= "" and s ~= "None" and s ~= "nil" and s ~= "0" and s ~= "Empty" then
					if v ~= LocalPlayer and s ~= LocalPlayer.Name and s ~= tostring(LocalPlayer.UserId) then
						return true
					end
				end
			end
		end
	end
	return false
end

local function findClaimPad(hive)
	local bestPart = nil
	local bestScore = -1e9
	local pivot = hive:GetPivot().Position

	for _, d in ipairs(hive:GetDescendants()) do
		if d:IsA("BasePart") then
			local score = 0
			local n = string.lower(d.Name)
			local maxXZ = math.max(d.Size.X, d.Size.Z)

			if d:IsA("Part") and d.Shape == Enum.PartType.Cylinder then
				score += 130
			end
			if d:FindFirstChildOfClass("ProximityPrompt") then
				score += 120
			end
			if d:FindFirstChildOfClass("TouchTransmitter") then
				score += 100
			end
			if d:FindFirstChildOfClass("ClickDetector") then
				score += 85
			end
			if string.find(n, "claim", 1, true) or string.find(n, "circle", 1, true) or string.find(n, "pad", 1, true) then
				score += 75
			end
			if maxXZ > 30 then
				score -= 130
			elseif maxXZ >= 2 and maxXZ <= 18 then
				score += 25
			end
			if (d.Position - pivot).Magnitude > 40 then
				score -= 50
			end

			if score > bestScore then
				bestScore = score
				bestPart = d
			end
		end
	end

	return bestPart
end

local function pressKeyE()
	pcall(function()
		VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
		task.wait(0.08)
		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
	end)
end

local function walkAndClaimOnPad(hive, pad)
	local char, hrp, hum = getChar()
	if not char or not hrp or not hum or not pad then
		return false
	end

	local padTopPos = Vector3.new(pad.Position.X, pad.Position.Y + (pad.Size.Y * 0.5) + 3.0, pad.Position.Z)

	-- Di chuyển tới gần tâm vòng claim bằng Humanoid:MoveTo trước
	hum.WalkSpeed = math.max(hum.WalkSpeed, 45)
	local walkStart = os.clock()
	while (os.clock() - walkStart) < 4.0 do
		if hasClaimedHive() then
			return true
		end
		local _, curHrp, curHum = getChar()
		if not curHrp or not curHum then
			return false
		end
		local dist = (curHrp.Position - padTopPos).Magnitude
		if dist <= 3.5 then
			break
		end
		pcall(function()
			curHum:MoveTo(padTopPos)
		end)
		if dist > 45 and (os.clock() - walkStart) > 1.2 then
			curHrp.CFrame = CFrame.new(padTopPos + Vector3.new(0, 1, 0))
		end
		task.wait(0.12)
	end

	-- Giữ vị trí trên vòng và kích hoạt các cơ chế nhận tổ
	for _ = 1, 5 do
		if hasClaimedHive() then
			return true
		end
		local curChar, curHrp, curHum = getChar()
		if not curChar or not curHrp or not curHum then
			break
		end

		curHrp.CFrame = CFrame.new(padTopPos)
		curHrp.AssemblyLinearVelocity = Vector3.zero
		pcall(function()
			curHum:MoveTo(padTopPos)
		end)

		for _, desc in ipairs(hive:GetDescendants()) do
			if desc:IsA("ProximityPrompt") then
				pcall(function()
					desc.Enabled = true
					desc.MaxActivationDistance = math.max(desc.MaxActivationDistance, 25)
					if type(fireproximityprompt) == "function" then
						fireproximityprompt(desc)
					end
				end)
			elseif desc:IsA("ClickDetector") and type(fireclickdetector) == "function" then
				pcall(function()
					fireclickdetector(desc)
				end)
			end
		end

		pressKeyE()

		if type(firetouchinterest) == "function" then
			for _, limbName in ipairs({ "HumanoidRootPart", "Right Leg", "Left Leg", "Torso", "UpperTorso" }) do
				local limb = curChar:FindFirstChild(limbName)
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
			local num = tonumber(string.match(tostring(hive.Name), "%d+"))
			local claimRem = events:FindFirstChild("ClaimHive")
			if claimRem and claimRem:IsA("RemoteEvent") then
				pcall(function() claimRem:FireServer(num or hive) end)
				pcall(function() claimRem:FireServer(hive.Name) end)
				pcall(function() claimRem:FireServer() end)
			elseif claimRem and claimRem:IsA("RemoteFunction") then
				pcall(function() claimRem:InvokeServer(num or hive) end)
			end

			local hiveCmd = events:FindFirstChild("PlayerHiveCommand")
			if hiveCmd and hiveCmd:IsA("RemoteEvent") then
				pcall(function() hiveCmd:FireServer("ClaimHive", num or hive) end)
				pcall(function() hiveCmd:FireServer("ClaimHive", hive) end)
			end
		end

		task.wait(0.3)
	end

	return hasClaimedHive()
end

task.spawn(function()
	if not game:IsLoaded() then
		pcall(function()
			game.Loaded:Wait()
		end)
	end

	local t0 = os.clock()
	while (os.clock() - t0) < 6.0 and not select(2, getChar()) do
		task.wait(0.15)
	end

	if hasClaimedHive() then
		print("[ClaimHive] Đã có tổ sẵn.")
		return
	end

	local hives = getHoneycombs()
	print("[ClaimHive] Số tổ tìm thấy trong workspace.Honeycombs:", #hives)

	for _, hive in ipairs(hives) do
		if not isHiveTaken(hive) then
			local pad = findClaimPad(hive)
			print("[ClaimHive] Thử tổ:", hive.Name, "| Pad:", pad and pad.Name or "nil")
			if pad and walkAndClaimOnPad(hive, pad) then
				print("[ClaimHive] Nhận tổ thành công tại:", hive.Name)
				return
			end
		end
	end

	warn("[ClaimHive] Chưa nhận được tổ. Hãy mở F9 gửi giúp dòng warn/print cuối cùng hoặc tên part vòng claim.")
end)
