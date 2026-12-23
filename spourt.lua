-- AutoSprout BSS Runner (Executor / Client)

local HOP_ON_EMPTY = false
local FARM_DELAY = 0.45
local SPRAY_COOLDOWN = 6
local LOOT_RADIUS = 60
local CLAIM_TIMEOUT = 14

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")

local me = Players.LocalPlayer
if not me then return end

if not game:IsLoaded() then
	pcall(function() game.Loaded:Wait() end)
end

local env = (type(getgenv) == "function" and getgenv()) or _G
local sessionId = tostring(os.clock()) .. "_" .. tostring(math.random(10000, 99999))
env.__BSS_AUTOSPROUT_SESSION = sessionId

local function active()
	return env.__BSS_AUTOSPROUT_SESSION == sessionId
end

local function log(msg)
	print("[BSS-Sprout] " .. tostring(msg))
end

local function charParts()
	local c = me.Character
	if not c or not c.Parent then return nil, nil, nil end
	local hrp = c:FindFirstChild("HumanoidRootPart")
	local hum = c:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then return nil, nil, nil end
	return c, hrp, hum
end

local function getPos(obj)
	if not obj or not obj.Parent then return nil end
	if obj:IsA("BasePart") then return obj.Position end
	if obj:IsA("Model") then
		local ok, cf = pcall(function() return obj:GetPivot() end)
		return ok and cf and cf.Position or nil
	end
	return nil
end

local function moveToCFrame(hrp, hum, targetCf, speed)
	if not hrp or not targetCf then return false end
	local dist = (hrp.Position - targetCf.Position).Magnitude
	if dist <= 3.5 then
		hrp.CFrame = targetCf
		return true
	end

	local dur = math.clamp(dist / (speed or 55), 0.25, 4.5)
	local done = false
	local tween = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = targetCf })
	tween.Completed:Connect(function() done = true end)
	tween:Play()

	local t0 = os.clock()
	while not done and (os.clock() - t0) < dur + 0.3 do
		if not active() then
			pcall(function() tween:Cancel() end)
			return false
		end
		task.wait(0.05)
	end
	return true
end

local function getEvents()
	return ReplicatedStorage:FindFirstChild("Events")
end

local function fireRemote(name, ...)
	local ev = getEvents()
	local r = ev and ev:FindFirstChild(name)
	if not r then return false end
	local args = { ... }
	local ok = pcall(function()
		if r:IsA("RemoteEvent") then
			r:FireServer(unpack(args))
		elseif r:IsA("RemoteFunction") then
			r:InvokeServer(unpack(args))
		end
	end)
	return ok
end

-- =========================================================
-- CLAIM HIVE (PAD + TOUCH/PROMPT + REMOTE FALLBACK)
-- =========================================================
local function isMyHive(hive)
	local spawnPos = me:FindFirstChild("SpawnPos")
	if spawnPos and spawnPos:IsA("Vector3Value") then
		local p = getPos(hive)
		if p and (p - spawnPos.Value).Magnitude < 16 then
			return true
		end
	end
	for _, d in ipairs(hive:GetDescendants()) do
		if d:IsA("ValueBase") and tostring(d.Value) == me.Name then
			return true
		end
	end
	return false
end

local function isOccupied(hive)
	if isMyHive(hive) then return false end
	local pivot = getPos(hive)
	if not pivot then return true end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= me then
			local sp = plr:FindFirstChild("SpawnPos")
			if sp and sp:IsA("Vector3Value") and (sp.Value - pivot).Magnitude < 14 then
				return true
			end
		end
	end
	return false
end

local function findClaimPad(hive)
	local best, bestScore = nil, -1
	for _, d in ipairs(hive:GetDescendants()) do
		if d:IsA("BasePart") then
			local score = 0
			local n = string.lower(d.Name)
			if d:FindFirstChildOfClass("TouchTransmitter") then score += 50 end
			if d:FindFirstChildOfClass("ProximityPrompt") then score += 40 end
			if d.Shape == Enum.PartType.Cylinder then score += 30 end
			if string.find(n, "claim", 1, true) or string.find(n, "pad", 1, true) or string.find(n, "circle", 1, true) then score += 25 end
			if score > bestScore then
				bestScore = score
				best = d
			end
		end
	end
	return best
end

local function claimHive()
	local folder = workspace:FindFirstChild("Honeycombs")
	if not folder then
		log("Không thấy workspace.Honeycombs")
		return false
	end

	local deadline = os.clock() + CLAIM_TIMEOUT
	while active() and os.clock() < deadline do
		for _, hive in ipairs(folder:GetChildren()) do
			if isMyHive(hive) then
				log("Đã có tổ: " .. hive.Name)
				return true
			end
		end

		for _, hive in ipairs(folder:GetChildren()) do
			if not isOccupied(hive) then
				local pad = findClaimPad(hive)
				local _, hrp, hum = charParts()
				if pad and hrp then
					moveToCFrame(hrp, hum, pad.CFrame * CFrame.new(0, 3.2, 0), 58)
					if type(firetouchinterest) == "function" then
						pcall(function()
							firetouchinterest(hrp, pad, 0)
							task.wait(0.05)
							firetouchinterest(hrp, pad, 1)
						end)
					end
				end

				for _, prompt in ipairs(hive:GetDescendants()) do
					if prompt:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
						pcall(function() fireproximityprompt(prompt) end)
					end
				end

				local id = tonumber(tostring(hive.Name):match("%d+"))
				if id then
					fireRemote("ClaimHive", id)
					fireRemote("PlayerHiveCommand", "ClaimHive", id)
				end

				task.wait(1.0)
				if isMyHive(hive) then
					log("Claim thành công tổ: " .. hive.Name)
					return true
				end
			end
		end

		task.wait(0.8)
	end

	log("Chưa xác nhận được tổ (có thể game chặn remote claim)")
	return false
end

-- =========================================================
-- SPROUT & FIELD SCAN
-- =========================================================
local function getFields()
	local zones = workspace:FindFirstChild("FlowerZones") or workspace:FindFirstChild("Fields")
	if not zones then return {} end
	local list = {}
	for _, z in ipairs(zones:GetChildren()) do
		if z:IsA("BasePart") then
			table.insert(list, { name = z.Name, cf = z.CFrame, size = z.Size })
		elseif z:IsA("Model") then
			local ok, cf, size = pcall(function() return z:GetBoundingBox() end)
			if ok then table.insert(list, { name = z.Name, cf = cf, size = size }) end
		end
	end
	return list
end

local function inField(f, p)
	if not f or not p then return false end
	local v = f.cf:PointToObjectSpace(p)
	return math.abs(v.X) <= f.size.X * 0.5 + 8
		and math.abs(v.Z) <= f.size.Z * 0.5 + 8
		and math.abs(v.Y) <= f.size.Y * 0.5 + 20
end

local function findSproutTarget(fields)
	local folder = workspace:FindFirstChild("Sprouts")
	if not folder then return nil end

	for _, sp in ipairs(folder:GetChildren()) do
		local p = getPos(sp)
		if p then
			for _, f in ipairs(fields) do
				if inField(f, p) then
					return { inst = sp, pos = p, field = f }
				end
			end
			if fields[1] then
				local nearest, bestD = fields[1], math.huge
				for _, f in ipairs(fields) do
					local d = (f.cf.Position - p).Magnitude
					if d < bestD then bestD, nearest = d, f end
				end
				return { inst = sp, pos = p, field = nearest }
			end
		end
	end
	return nil
end

-- =========================================================
-- SPRINKLER & COLLECT
-- =========================================================
local lastSpray = 0
local lastFarm = 0

local function doSprinkler(fieldName)
	if (os.clock() - lastSpray) < SPRAY_COOLDOWN then return end
	local ok = fireRemote("PlayerActivesCommand", { Name = "Sprinkler Builder" })
	if ok then
		lastSpray = os.clock()
		log("Đặt Sprinkler tại " .. tostring(fieldName))
	end
end

local function doCollect()
	if (os.clock() - lastFarm) < FARM_DELAY then return end
	lastFarm = os.clock()
	fireRemote("ToolCollect")

	local c, _, hum = charParts()
	if c and hum then
		local tool = c:FindFirstChildOfClass("Tool")
		if not tool then
			local bp = me:FindFirstChildOfClass("Backpack")
			if bp then
				for _, item in ipairs(bp:GetChildren()) do
					if item:IsA("Tool") and not string.find(string.lower(item.Name), "sprinkler", 1, true) then
						pcall(function() hum:EquipTool(item) end)
						break
					end
				end
			end
		end
		if tool then
			pcall(function() tool:Activate() end)
		end
	end
end

local function lootNearbyTokens(centerPos)
	local col = workspace:FindFirstChild("Collectibles")
	if not col then return end
	local _, hrp, hum = charParts()
	if not hrp or not hum then return end

	for _, t in ipairs(col:GetChildren()) do
		if not active() then return end
		local p = getPos(t)
		if p and (p - centerPos).Magnitude <= LOOT_RADIUS and (t:IsA("BasePart") and t.Transparency < 0.85 or not t:IsA("BasePart")) then
			pcall(function() hum:MoveTo(p) end)
			task.wait(0.18)
			doCollect()
		end
	end
end

local function hopPublicServer()
	log("Đang tìm server công khai để hop...")
	local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100&excludeFullGames=true", game.PlaceId)
	local ok, raw = pcall(function() return game:HttpGet(url) end)
	if ok and raw then
		local decOk, data = pcall(function() return HttpService:JSONDecode(raw) end)
		if decOk and data and type(data.data) == "table" then
			for _, srv in ipairs(data.data) do
				if srv.id and srv.id ~= game.JobId and tonumber(srv.playing) and tonumber(srv.maxPlayers) and srv.playing < srv.maxPlayers then
					pcall(function()
						TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, me)
					end)
					task.wait(4)
					return
				end
			end
		end
	end
	pcall(function() TeleportService:Teleport(game.PlaceId, me) end)
end

-- Anti-AFK
pcall(function()
	me.Idled:Connect(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end)

-- =========================================================
-- MAIN LOOP
-- =========================================================
task.spawn(claimHive)

while active() do
	local _, hrp, hum = charParts()
	if hrp and hum then
		local fields = getFields()
		local target = findSproutTarget(fields)

		if target then
			moveToCFrame(hrp, hum, CFrame.new(target.pos + Vector3.new(0, 3, 5)), 56)
			doSprinkler(target.field.name)
			doCollect()
			lootNearbyTokens(target.pos)
		elseif HOP_ON_EMPTY then
			hopPublicServer()
			task.wait(5)
		end
	end
	task.wait(0.35)
end
