-- AutoSprout One (Cleaned & Safe)

local HOP_EMPTY, HOP_LOOT = true, false
local FARM_DELAY, SPRAY_WAIT = 0.5, 1.2
local SPRAY_COOLDOWN = 6
local DROP_WINDOW, LOOT_LIMIT = 3.5, 20

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")

local me = Players.LocalPlayer
if not me then return end

if not game:IsLoaded() then
	pcall(function() game.Loaded:Wait() end)
end

-- KIỂM TRA SERVER V2 (KHÔNG CHẶN CỨNG KHI CHẠY EXECUTOR)
local bus = ReplicatedStorage:FindFirstChild("AutoSproutV2")
local env = (type(getgenv) == "function" and getgenv()) or _G

if bus then
	local untilTime = os.clock() + 6
	while me:GetAttribute("AutoSproutEnabled") == nil and os.clock() < untilTime do
		task.wait(0.2)
	end
end

-- CHỐNG CHẠY TRÙNG (CÓ TIMEOUT HẾT HẠN ĐỂ KHÔNG BỊ KẸT)
local runToken = tostring(os.clock()) .. "_" .. tostring(math.random(1000, 9999))
env.__AUTOSPROUT_TOKEN = runToken

if script and script.Destroying then
	pcall(function()
		script.Destroying:Connect(function()
			if env.__AUTOSPROUT_TOKEN == runToken then
				env.__AUTOSPROUT_TOKEN = nil
			end
		end)
	end)
end

local function isActive()
	return env.__AUTOSPROUT_TOKEN == runToken
end

-- REMOTE EVENTS (AN TOÀN, KHÔNG CRASH)
local events = ReplicatedStorage:FindFirstChild("Events")

local function getRemote(name)
	if not events then return nil end
	local r = events:FindFirstChild(name)
	if r and (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) then
		return r
	end
	return nil
end

local claimRemote = getRemote("ClaimHive")
local sprayRemote = getRemote("PlayerActivesCommand")
local farmRemote = getRemote("ToolCollect")

local function safeFire(remote, ...)
	if not remote then return false end
	local args = { ... }
	local ok = pcall(function()
		if remote:IsA("RemoteEvent") then
			remote:FireServer(unpack(args))
		elseif remote:IsA("RemoteFunction") then
			remote:InvokeServer(unpack(args))
		end
	end)
	return ok
end

-- ĐỌC ATTRIBUTE / VALUE
local function read(obj, key)
	if not obj then return nil, false end
	local okAttr, attr = pcall(function() return obj:GetAttribute(key) end)
	if okAttr and attr ~= nil then
		return attr, true
	end
	local v = obj:FindFirstChild(key, true)
	if v and v:IsA("ValueBase") then
		return v.Value, true
	end
	return nil, false
end

local function pos(obj)
	if not obj or not obj.Parent then return nil end
	if obj:IsA("BasePart") then return obj.Position end
	if obj:IsA("Model") then
		local ok, cf = pcall(function() return obj:GetPivot() end)
		return ok and cf and cf.Position or nil
	end
	return nil
end

-- CHỦ TỔ ONG
local ownerKeys = { "Owner", "OwnerId", "OwnerUserId", "ClaimedBy", "Claimed", "IsClaimed" }
local emptyVals = { [""] = true, ["0"] = true, ["nil"] = true, none = true, empty = true }

local function ownerState(hive)
	local state = "unknown"
	for _, key in ipairs(ownerKeys) do
		local v, exists = read(hive, key)
		if exists then
			if v == me or v == me.Name or tostring(v) == tostring(me.UserId) then
				return "mine"
			elseif v == true then
				if state ~= "other" then state = "busy" end
			elseif v ~= false and not emptyVals[tostring(v):lower()] then
				state = "other"
			elseif state == "unknown" then
				state = "free"
			end
		end
	end
	return state
end

local function autoClaim()
	local folder = workspace:FindFirstChild("Honeycombs")
	if not folder then return end

	local tried = {}
	local deadline = os.clock() + 12

	while isActive() and os.clock() < deadline do
		local best, bestId = nil, nil
		for _, hive in ipairs(folder:GetChildren()) do
			local st = ownerState(hive)
			if st == "mine" then return end
			if st == "free" then
				local id = tonumber(read(hive, "HiveId") or tostring(hive.Name):match("%d+"))
				if id and id > 0 and id % 1 == 0 and not tried[id] and (not bestId or id < bestId) then
					best, bestId = hive, id
				end
			end
		end

		if not best then break end
		tried[bestId] = true

		if claimRemote then
			safeFire(claimRemote, bestId)
		end

		local pad = best:FindFirstChildWhichIsA("BasePart", true)
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if pad and root and (root.Position - pad.Position).Magnitude > 14 then
			pcall(function()
				root.CFrame = pad.CFrame * CFrame.new(0, 3.2, 0)
			end)
		end

		task.wait(0.6)
	end
end

-- KIỂM TRA TRONG FIELD
local function inside(field, p)
	if not field or not p then return false end
	local v = field.cf:PointToObjectSpace(p)
	return math.abs(v.X) <= field.size.X * 0.5 + 2
		and math.abs(v.Z) <= field.size.Z * 0.5 + 2
		and math.abs(v.Y) <= field.size.Y * 0.5 + 14
end

-- QUÉT SPROUT
local function scan()
	local zones = workspace:FindFirstChild("FlowerZones") or workspace:FindFirstChild("Fields")
	local happenings = workspace:FindFirstChild("Happenings")
	local plants = workspace:FindFirstChild("Sprouts") or (happenings and happenings:FindFirstChild("Sprouts"))
	if not zones or not plants then return nil end

	local fields = {}
	for _, z in ipairs(zones:GetChildren()) do
		local cf, size
		if z:IsA("BasePart") then
			cf, size = z.CFrame, z.Size
		elseif z:IsA("Model") then
			local ok, bCf, bSize = pcall(function() return z:GetBoundingBox() end)
			if ok then cf, size = bCf, bSize end
		end
		if cf and size then
			table.insert(fields, { name = z.Name, cf = cf, size = size })
		end
	end
	if #fields == 0 then return nil end

	local items = {}
	for _, obj in ipairs(plants:GetChildren()) do
		local hp = tonumber(read(obj, "HP") or read(obj, "Health"))
		if read(obj, "Popped") ~= true and (not hp or hp > 0) then
			local p = pos(obj)
			if p then
				for _, f in ipairs(fields) do
					if inside(f, p) then
						table.insert(items, {
							uid = obj,
							field = f,
							pos = p,
							source = read(obj, "SproutId")
						})
						break
					end
				end
			end
		end
	end

	return { items = items, complete = true }
end

-- SERVER HOP (CHỈ KHI CÓ BUS V2)
local map, canHop, updated = nil, false, -math.huge
local retry, waiting, queued = 0, 0, nil

if bus and bus:IsA("RemoteEvent") then
	bus.OnClientEvent:Connect(function(kind, a, b)
		if kind == "map" then
			map, canHop, updated = a, (b == true), os.clock()
		elseif kind == "leaving" then
			waiting = os.clock() + 35
		elseif kind == "result" then
			waiting = 0
			retry = os.clock() + (tonumber(b) or 15)
			if a ~= "cooldown" then queued = nil end
		end
	end)
end

local function hop(reason, uid)
	if not bus or not bus:IsA("RemoteEvent") or os.clock() < retry then return end
	waiting = os.clock() + 40
	safeFire(bus, reason, uid)
end

local function tokens()
	local f = workspace:FindFirstChild("Collectibles") or workspace:FindFirstChild("Tokens")
	return f and f:GetChildren() or {}
end

local state, watered, lastSprayTime, prevHum = nil, nil, 0, nil
local blocked = {}

local function stopMove()
	if state and state.hum and state.hum.Parent then
		pcall(function() state.hum:Move(Vector3.zero) end)
	end
	if state then
		state.steps = nil
		state.token = nil
	end
end

local function travel(root, now)
	if state.steps and now >= state.deadline then
		stopMove()
	end

	if not state.steps then
		if state.tries >= 3 then
			blocked[state.item.uid] = now + 15
			state = nil
			return
		end
		state.tries += 1

		local goal = state.item.field.cf.Position
		local path = PathfindingService:CreatePath({ AgentCanJump = true, AgentCanClimb = true })
		local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
		local waypoints = ok and path.Status == Enum.PathStatus.Success and path:GetWaypoints()
		path:Destroy()

		state.steps = (waypoints and #waypoints > 0) and waypoints or { { Position = goal } }
		state.index = 1
		state.sent = nil
		state.deadline = now + 4.5
		return
	end

	local pt = state.steps[state.index]
	while pt do
		local d = pt.Position - root.Position
		if (d.X * d.X + d.Z * d.Z) > 5 or math.abs(d.Y) > 6 then break end
		state.index += 1
		pt = state.steps[state.index]
	end

	if not pt then return stopMove() end

	if state.sent ~= state.index or now >= state.refresh then
		if state.sent ~= state.index then state.deadline = now + 4.5 end
		if pt.Action == Enum.PathWaypointAction.Jump then
			state.hum.Jump = true
		end
		state.hum:MoveTo(pt.Position)
		state.sent = state.index
		state.refresh = now + 0.9
	end
end

local function loot(root, now)
	local best, goal, bestDist
	for _, t in ipairs(tokens()) do
		local p = pos(t)
		if p and inside(state.item.field, p) then
			state.seen[t] = state.seen[t] or now
			local dt = state.seen[t] - state.popped
			if not state.skip[t] and dt >= -0.5 and dt <= DROP_WINDOW then
				local src = read(t, "SourceSproutId") or read(t, "SproutId")
				if src == nil or state.item.source == nil or tostring(src) == tostring(state.item.source) then
					local d = (root.Position - p).Magnitude
					if not bestDist or d < bestDist then
						best, goal, bestDist = t, p, d
					end
				end
			end
		end
	end

	local elapsed = now - state.popped
	if elapsed >= LOOT_LIMIT or (not best and elapsed >= DROP_WINDOW) then
		stopMove()
		if bus and HOP_LOOT then queued = state.item.uid end
		state = nil
	elseif not best then
		stopMove()
	elseif state.token ~= best then
		state.token = best
		state.started = now
		state.hum:MoveTo(goal)
	elseif now - state.started >= 2.5 then
		state.skip[best] = true
		stopMove()
	end
end

local function tick()
	local now = os.clock()
	local char = me.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if not root or not hum or hum.Health <= 0 or prevHum ~= hum then
		stopMove()
		prevHum = hum
		state, watered, queued = nil, nil, nil
		return
	end

	if waiting > now then return end
	if waiting > 0 then
		waiting, queued, retry = 0, nil, now + 15
	end

	if not bus then
		map = scan()
		updated = now
	end
	if not map or (now - updated) > 3 then
		return stopMove()
	end

	if queued then
		return hop("loot", queued)
	end

	if watered and not inside(watered, root.Position) then
		watered = nil
	end

	if state and state.popped then
		if inside(state.item.field, root.Position) then
			return loot(root, now)
		end
		stopMove()
		state = nil
	end

	local best, bestScore, found = nil, nil, nil
	for _, item in ipairs(map.items) do
		if state and item.uid == state.item.uid then found = item end
		if (blocked[item.uid] or 0) <= now then
			local score = inside(item.field, root.Position) and 0 or (root.Position - item.pos).Magnitude
			if not bestScore or score < bestScore then
				best, bestScore = item, score
			end
		end
	end

	if state and not found then
		stopMove()
		if not map.complete then return end
		if state.seen and inside(state.item.field, root.Position) then
			state.popped = now
			return loot(root, now)
		end
		state = nil
	end

	if not state then
		if not best then
			if HOP_EMPTY and canHop and #map.items == 0 then
				hop("empty")
			end
			return
		end
		state = { item = best, hum = hum, tries = 0 }
	elseif found then
		state.item = found
	end

	local field = state.item.field
	if not inside(field, root.Position) then
		return travel(root, now)
	end

	stopMove()
	state.tries = 0

	if sprayRemote and (not watered or watered.name ~= field.name) and (now - lastSprayTime) >= SPRAY_COOLDOWN then
		safeFire(sprayRemote, { Name = "Sprinkler Builder" })
		watered = field
		lastSprayTime = now
		state.ready = now + SPRAY_WAIT
	end

	if not state.seen then
		state.seen, state.skip, state.nextFarm = {}, {}, now
		for _, t in ipairs(tokens()) do
			state.seen[t] = -math.huge
		end
	end
	for _, t in ipairs(tokens()) do
		state.seen[t] = state.seen[t] or now
	end

	if farmRemote and now >= (state.ready or 0) and now >= state.nextFarm then
		safeFire(farmRemote)
		state.nextFarm = now + FARM_DELAY
	end
end

task.spawn(autoClaim)

while isActive() do
	pcall(tick)
	task.wait(0.15)
end
