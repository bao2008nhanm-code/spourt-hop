local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

local function getCharacterParts()
	local character = LocalPlayer.Character
	if not character or not character.Parent then
		return nil, nil, nil
	end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid or humanoid.Health <= 0 then
		return nil, nil, nil
	end

	return character, hrp, humanoid
end

local function matchesLocalPlayer(value)
	if value == nil then
		return false
	end
	if value == LocalPlayer then
		return true
	end

	local text = tostring(value)
	if text == "" or text == "None" or text == "nil" or text == "0" or text == "Empty" then
		return false
	end

	return text == LocalPlayer.Name
		or text == tostring(LocalPlayer.UserId)
		or string.find(string.lower(text), string.lower(LocalPlayer.Name), 1, true) ~= nil
end

local function hasValidSpawnValue()
	for _, child in ipairs(LocalPlayer:GetChildren()) do
		if child:IsA("ValueBase") then
			local lowerName = string.lower(child.Name)
			if string.find(lowerName, "spawn", 1, true) or string.find(lowerName, "hive", 1, true) then
				local val = child.Value
				if typeof(val) == "CFrame" and val.Position.Magnitude > 5 then
					return true
				elseif typeof(val) == "Vector3" and val.Magnitude > 5 then
					return true
				elseif typeof(val) == "Instance" then
					return true
				end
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

local function isHiveOwnedByLocalPlayer(hive)
	if not hive then
		return false
	end

	for _, desc in ipairs(hive:GetDescendants()) do
		if desc:IsA("ValueBase") then
			local lowerName = string.lower(desc.Name)
			if string.find(lowerName, "owner", 1, true)
				or string.find(lowerName, "player", 1, true)
				or string.find(lowerName, "claim", 1, true)
			then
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
			if isHiveOwnedByLocalPlayer(hive) then
				return true
			end
		end
	end

	return false
end

local function isHiveOccupied(hive)
	if isHiveOwnedByLocalPlayer(hive) then
		return false
	end

	for _, desc in ipairs(hive:GetDescendants()) do
		if desc:IsA("ValueBase") then
			local lowerName = string.lower(desc.Name)
			if string.find(lowerName, "owner", 1, true) or string.find(lowerName, "claim", 1, true) then
				local val = desc.Value
				if val ~= nil and not matchesLocalPlayer(val) then
					local text = tostring(val)
					if text ~= "" and text ~= "None" and text ~= "nil" and text ~= "0" and text ~= "Empty" then
						return true
					end
				end
			end
		end
	end

	local pivotPos = hive:GetPivot().Position
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local spawnVal = player:FindFirstChild("SpawnPos")
			if spawnVal and spawnVal:IsA("ValueBase") then
				local val = spawnVal.Value
				local pos = (typeof(val) == "CFrame" and val.Position) or (typeof(val) == "Vector3" and val) or nil
				if pos and (pos - pivotPos).Magnitude <= 14 then
					return true
				end
			end
		end
	end

	return false
end

local function getSortedHoneycombs()
	local honeycombs = workspace:FindFirstChild("Honeycombs")
	if not honeycombs then
		return {}
	end

	local list = honeycombs:GetChildren()
	table.sort(list, function(a, b)
		local numA = tonumber(string.match(tostring(a.Name), "%d+")) or 9999
		local numB = tonumber(string.match(tostring(b.Name), "%d+")) or 9999
		if numA ~= numB then
			return numA < numB
		end
		return tostring(a.Name) < tostring(b.Name)
	end)

	return list
end

local function scoreClaimCircle(part, pivotPos)
	local score = 0
	local lowerName = string.lower(part.Name)
	local isCylinder = part:IsA("Part") and part.Shape == Enum.PartType.Cylinder
	local hasTouch = part:FindFirstChildOfClass("TouchTransmitter") ~= nil
	local hasPrompt = part:FindFirstChildOfClass("ProximityPrompt") ~= nil
	local hasClick = part:FindFirstChildOfClass("ClickDetector") ~= nil

	if isCylinder then
		score += 120
	end
	if hasTouch then
		score += 95
	end
	if hasPrompt or hasClick then
		score += 90
	end
	if string.find(lowerName, "claim", 1, true)
		or string.find(lowerName, "circle", 1, true)
		or string.find(lowerName, "pad", 1, true)
	then
		score += 65
	end
	if string.find(lowerName, "plate", 1, true) or string.find(lowerName, "hive", 1, true) then
		score += 25
	end

	local maxXZ = math.max(part.Size.X, part.Size.Z)
	if maxXZ > 28 then
		score -= 100
	elseif maxXZ >= 3 and maxXZ <= 18 then
		score += 25
	end

	if (part.Position - pivotPos).Magnitude > 35 then
		score -= 40
	end

	return score
end

local function collectClaimTargets(hive)
	local scored = {}
	local prompts = {}
	local clickDetectors = {}
	local pivotPos = hive:GetPivot().Position

	for _, desc in ipairs(hive:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			table.insert(prompts, desc)
			if desc.Parent and desc.Parent:IsA("BasePart") then
				table.insert(scored, { part = desc.Parent, score = scoreClaimCircle(desc.Parent, pivotPos) + 45 })
			end
		elseif desc:IsA("ClickDetector") then
			table.insert(clickDetectors, desc)
			if desc.Parent and desc.Parent:IsA("BasePart") then
				table.insert(scored, { part = desc.Parent, score = scoreClaimCircle(desc.Parent, pivotPos) + 45 })
			end
		elseif desc:IsA("BasePart") then
			local score = scoreClaimCircle(desc, pivotPos)
			if score > 0 then
				table.insert(scored, { part = desc, score = score })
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

local function moveToCircle(hrp, humanoid, circlePart)
	if not hrp or not circlePart then
		return
	end

	local topY = circlePart.Position.Y + (circlePart.Size.Y * 0.5) + 3.0
	local targetCFrame = CFrame.new(circlePart.Position.X, topY, circlePart.Position.Z)
	local distance = (hrp.Position - targetCFrame.Position).Magnitude

	if humanoid then
		pcall(function()
			humanoid:MoveTo(hrp.Position)
		end)
	end

	if distance <= 2.5 then
		hrp.CFrame = targetCFrame
		hrp.AssemblyLinearVelocity = Vector3.zero
		return
	end

	local duration = math.clamp(distance / 52, 0.25, 3.2)
	if humanoid then
		pcall(function()
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		end)
	end

	hrp.Anchored = false
	hrp.AssemblyLinearVelocity = Vector3.zero

	local tween = TweenService:Create(
		hrp,
		TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ CFrame = targetCFrame }
	)
	tween:Play()
	tween.Completed:Wait()

	hrp.CFrame = targetCFrame
	hrp.AssemblyLinearVelocity = Vector3.zero

	if humanoid then
		pcall(function()
			humanoid:ChangeState(Enum.HumanoidStateType.Running)
			humanoid:MoveTo(targetCFrame.Position)
		end)
	end
end

local function triggerClaimActions(hive, parts, prompts, clickDetectors)
	local character, hrp = getCharacterParts()
	local limbs = { hrp }
	if character then
		for _, limbName in ipairs({ "Right Leg", "Left Leg", "Head", "Torso", "UpperTorso" }) do
			local limb = character:FindFirstChild(limbName)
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
				prompt.MaxActivationDistance = math.max(prompt.MaxActivationDistance, 25)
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

	local hiveNumber = tonumber(string.match(tostring(hive.Name), "%d+"))
	local events = ReplicatedStorage:FindFirstChild("Events")
	if events then
		local claimRemote = events:FindFirstChild("ClaimHive")
		if claimRemote and claimRemote:IsA("RemoteEvent") then
			pcall(function() claimRemote:FireServer(hiveNumber or hive) end)
			pcall(function() claimRemote:FireServer(hive.Name) end)
		elseif claimRemote and claimRemote:IsA("RemoteFunction") then
			pcall(function() claimRemote:InvokeServer(hiveNumber or hive) end)
		end

		local hiveCommand = events:FindFirstChild("PlayerHiveCommand")
		if hiveCommand and hiveCommand:IsA("RemoteEvent") then
			pcall(function() hiveCommand:FireServer("ClaimHive", hiveNumber or hive) end)
			pcall(function() hiveCommand:FireServer("ClaimHive", hive) end)
		end
	end
end

local function claimHiveOnly()
	if not game:IsLoaded() then
		pcall(function()
			game.Loaded:Wait()
		end)
	end

	local deadline = os.clock() + 5.0
	while os.clock() < deadline and not select(2, getCharacterParts()) do
		task.wait(0.15)
	end

	if hasClaimedHive() then
		print("[ClaimHive] A hive is already claimed.")
		return true
	end

	local honeycombs = workspace:FindFirstChild("Honeycombs")
	if not honeycombs then
		warn("[ClaimHive] workspace.Honeycombs was not found.")
		return false
	end

	for _, hive in ipairs(getSortedHoneycombs()) do
		if not isHiveOccupied(hive) then
			local parts, prompts, clickDetectors = collectClaimTargets(hive)
			local circle = parts[1]
			if circle then
				local _, hrp, humanoid = getCharacterParts()
				moveToCircle(hrp, humanoid, circle)
				task.wait(0.2)
				triggerClaimActions(hive, parts, prompts, clickDetectors)
				task.wait(0.65)

				if hasClaimedHive() or isHiveOwnedByLocalPlayer(hive) then
					print("[ClaimHive] Successfully claimed hive:", tostring(hive.Name))
					return true
				end
			end
		end
	end

	warn("[ClaimHive] Checked available hives, but hive ownership could not be confirmed.")
	return false
end

task.spawn(claimHiveOnly)
