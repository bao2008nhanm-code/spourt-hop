-- AutoSprout Client (Đã gỡ gate Studio/V2, an toàn cho test)

local HOP_EMPTY, HOP_LOOT = true, false
local FARM_DELAY, SPRAY_WAIT = 0.5, 1.2
local SPRAY_COOLDOWN = 6
local DROP_WINDOW, LOOT_LIMIT = 3.5, 20

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")

local me = Players.LocalPlayer
if not me then return end

if not game:IsLoaded() then
	pcall(function() game.Loaded:Wait() end)
end

local env = (type(getgenv) == "function" and getgenv()) or _G
local runToken = tostring(os.clock()) .. "_" .. tostring(math.random(1000, 9999))
env.__AUTOSPROUT_RUN_TOKEN = runToken

local function isActive()
	return env.__AUTOSPROUT_RUN_TOKEN == runToken
end

local function message(code, text)
	warn("[AutoSprout] " .. code .. " | " .. tostring(text))
end

-- GUI TRẠNG THÁI GỌN
local gui, label
local reports = {}

local function status(group, text)
	if reports[group] == text then return end
	reports[group] = text
	print("[AutoSprout] " .. group .. " | " .. text)
	if label and label.Parent then
		label.Text = "AutoSprout • Test\n" .. table.concat({
			reports.Setup or "",
			reports.Hive or "",
			reports.Task or "",
			reports.Hop or ""
		}, "\n")
	end
end

local function setupGui()
	local pg = me:FindFirstChildOfClass("PlayerGui") or me:WaitForChild("PlayerGui", 5)
	if not pg then return end

	local old = pg:FindFirstChild("AutoSproutDiagnostics")
	if old then old:Destroy() end

	gui = Instance.new("ScreenGui")
	gui.Name = "AutoSproutDiagnostics"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 80
	gui.Parent = pg

	label = Instance.new("TextLabel")
	label.Name = "TrangThai"
	label.Position = UDim2.new(0, 10, 0, 12)
	label.Size = UDim2.new(0, 410, 0, 130)
	label.BackgroundColor3 = Color3.fromRGB(19, 37, 51)
	label.BackgroundTransparency = 0.12
	label.TextColor3 = Color3.fromRGB(255, 234, 161)
	label.TextSize = 13
	label.Font = Enum.Font.GothamBold
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Parent = gui
end

pcall(setupGui)

local function release()
	if env.__AUTOSPROUT_RUN_TOKEN == runToken then
		env.__AUTOSPROUT_RUN_TOKEN = nil
	end
	if gui and gui.Parent then
		pcall(function() gui:Destroy() end)
	end
end

-- REMOTE EVENTS (KHÔNG DÙNG ASSERT ĐỂ TRÁNH CRASH)
local claim, spray, farm
local bus = ReplicatedStorage:FindFirstChild("AutoSproutV2")

local function refreshEvents()
	local events = ReplicatedStorage:FindFirstChild("Events")
	if not events then
		claim, spray, farm = nil, nil, nil
		status("Setup", "NO_EVENTS • Thiếu ReplicatedStorage.Events")
		return
	end

	local function get(name)
		local obj = events:FindFirstChild(name)
		return (obj and obj:IsA("RemoteEvent")) and obj or nil
	end

	claim = get("ClaimHive")
	spray = get("PlayerActivesCommand")
	farm = get("ToolCollect")

	local found = {}
	if claim then table.insert(found, "ClaimHive") end
	if spray then table.insert(found, "PlayerActivesCommand") end
	if farm then table.insert(found, "ToolCollect") end

	status("Setup", #found > 0 and ("Remote: " .. table.concat(found, ", ")) or "Không thấy remote chuẩn")
end

refreshEvents()
status("Hop", (bus and bus:IsA("RemoteEvent")) and "V2 Bus sẵn sàng" or "Local • Không dùng V2 hop")

local function safeFire(remote, ...)
	if not remote then return false end
	local args = { ... }
	return pcall(function()
		remote:FireServer(unpack(args))
	end)
end

local function read(obj, key)
	if not obj then return nil, false end
	local ok, attr = pcall(function() return obj:GetAttribute(key) end)
	if ok and attr ~= nil then return attr, true end
	local v = obj:FindFirstChild(key, true)
	if v and v:IsA("ValueBase") then return v.Value, true end
	return nil, false
end

local ownerKeys = { "Owner", "OwnerId", "OwnerUserId", "ClaimedBy", "Claimed", "IsClaimed" }
local emptyVals = { [""] = true, ["0"] = true, ["nil"] = true, none = true, empty = true }

local function owner(hive)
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
	local tried = {}
	local deadline = os.clock() + 15

	while isActive() and os.clock() < deadline do
		local folder = workspace:FindFirstChild("Honeycombs")
		if not folder then
			status("Hive", "Thiếu Workspace.Honeycombs")
			task.wait(1)
			continue
		end

		local best, id, known = nil, nil, false
		for _, hive in ipairs(folder:GetChildren()) do
			local st = owner(hive)
			if st == "mine" then
				status("Hive", "Tổ đã nhận • " .. hive.Name)
				return
			end
			if st ~= "unknown" then known = true end
			if st == "free" then
				local n = tonumber(read(hive, "HiveId") or tostring(hive.Name):match("%d+"))
				if n and n > 0 and n % 1 == 0 and not tried[n] and (not id or n < id) then
					best, id = hive, n
				end
			end
		end

		if best and claim then
			tried[id] = true
			status("Hive", "Thử ClaimHive tổ " .. tostring(id))
			safeFire(claim, id)
		elseif not known then
			status("Hive", "Không đọc được Owner của tổ")
		else
			status("Hive", "Không có tổ trống hợp lệ")
		end

		task.wait(0.8)
	end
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

local function inside(f, p)
	if not f or not p then return false end
	local v = f.cf:PointToObjectSpace(p)
	return math.abs(v.X) <= f.size.X * 0.5 + 2
		and math.abs(v.Z) <= f.size.Z * 0.5 + 2
		and math.abs(v.Y) <= f.size.Y * 0.5 + 14
end

local function scan()
	local zones = workspace:FindFirstChild("FlowerZones") or workspace:FindFirstChild("Fields")
	local h = workspace:FindFirstChild("Happenings")
	local plants = workspace:FindFirstChild("Sprouts") or (h and h:FindFirstChild("Sprouts"))
	if not zones then return nil, "Thiếu FlowerZones/Fields" end
	if not plants then return nil, "Thiếu Sprouts" end

	local fields, items = {}, {}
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
	if #fields == 0 then return nil, "Chưa có field hợp lệ" end

	local unmatched = false
	for _, obj in ipairs(plants:GetChildren()) do
		local hp = tonumber(read(obj, "HP") or read(obj, "Health"))
		if read(obj, "Popped") ~= true and (not hp or hp > 0) then
			local p = pos(obj)
			local matched = false
			if p then
				for _, f in ipairs(fields) do
					if inside(f, p) then
						matched = true
						table.insert(items, { uid = obj, field = f, pos = p, source = read(obj, "SproutId") })
						break
					end
				end
			end
			if not matched then unmatched = true end
		end
	end

	return { items = items, complete = not unmatched, fields = #fields }
end

local map, canHop, updated = nil, false, -math.huge
local retry, waiting, queued = 0, 0, nil

if bus and bus:IsA("RemoteEvent") then
	bus.OnClientEvent:Connect(function(kind, a, b)
		if kind == "map" then
			map, canHop, updated = a, (b == true), os.clock()
		elseif kind == "leaving" then
			waiting = os.clock() + 40
		elseif kind == "result" then
			waiting = 0
			retry = os.clock() + (tonumber(b) or 15)
			if a ~= "cooldown" then queued = nil end
			status("Hop", "V2 • " .. tostring(a))
		end
	end)
end

local function hop(reason, uid)
	if not bus or not bus:IsA("RemoteEvent") or os.clock() < retry then return end
	waiting = os.clock() + 45
	status("Hop", "Yêu cầu hop • " .. tostring(reason))
	safeFire(bus, reason, uid)
end

local function tokens()
	local f = workspace:FindFirstChild("Collectibles") or workspace:FindFirstChild("Tokens")
	return f and f:GetChildren() or {}
end

local s, watered, lastSprayTime, previous = nil, nil, 0, nil
local blocked = {}

local function stop()
	if s and s.hum and s.hum.Parent then
		pcall(function() s.hum:Move(Vector3.zero) end)
	end
	if s then
		s.steps = nil
		s.token = nil
	end
end

local function travel(root, now)
	if s.steps and now >= s.deadline then stop() end

	if not s.steps then
		if s.tries >= 3 then
			status("Task", "Không đi được tới " .. s.item.field.name)
			blocked[s.item.uid] = now + 15
			s = nil
			return
		end
		s.tries += 1

		local goal = s.item.field.cf.Position
		local path = PathfindingService:CreatePath({ AgentCanJump = true, AgentCanClimb = true })
		local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
		local steps = ok and path.Status == Enum.PathStatus.Success and path:GetWaypoints()
		path:Destroy()

		s.steps = (steps and #steps > 0) and steps or { { Position = goal } }
		s.index, s.sent, s.deadline = 1, nil, now + 4
		return
	end

	local point = s.steps[s.index]
	while point do
		local d = point.Position - root.Position
		if (d.X * d.X + d.Z * d.Z) > 4 or math.abs(d.Y) > 6 then break end
		s.index += 1
		point = s.steps[s.index]
	end
	if not point then return stop() end

	if s.sent ~= s.index or now >= s.refresh then
		if s.sent ~= s.index then s.deadline = now + 4 end
		if point.Action == Enum.PathWaypointAction.Jump then s.hum.Jump = true end
		s.hum:MoveTo(point.Position)
		s.sent = s.index
		s.refresh = now + 1
	end
end

local function loot(root, now)
	status("Task", "Sprout đã vỡ • Tìm token")
	local best, goal, distance
	for _, t in ipairs(tokens()) do
		local p = pos(t)
		if p and inside(s.item.field, p) then
			s.seen[t] = s.seen[t] or now
			local dt = s.seen[t] - s.popped
			if not s.skip[t] and dt >= -0.5 and dt <= DROP_WINDOW then
				local id = read(t, "SourceSproutId") or read(t, "SproutId")
				if id == nil or s.item.source == nil or tostring(id) == tostring(s.item.source) then
					local d = (root.Position - p).Magnitude
					if not distance or d < distance then
						best, goal, distance = t, p, d
					end
				end
			end
		end
	end

	local elapsed = now - s.popped
	if elapsed >= LOOT_LIMIT or (not best and elapsed >= DROP_WINDOW) then
		stop()
		if bus and HOP_LOOT then queued = s.item.uid end
		s = nil
	elseif not best then
		stop()
	elseif s.token ~= best then
		s.token, s.started = best, now
		s.hum:MoveTo(goal)
	elseif now - s.started >= 3 then
		s.skip[best] = true
		stop()
	end
end

local nextEventsCheck = 0

local function tickClient()
	local now = os.clock()
	if now >= nextEventsCheck then
		refreshEvents()
		nextEventsCheck = now + 1
	end

	local char = me.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if not root or not hum or hum.Health <= 0 or previous ~= hum then
		stop()
		previous = hum
		s, watered, queued = nil, nil, nil
		if not root or not hum or hum.Health <= 0 then
			status("Task", "Chờ nhân vật")
			return
		end
	end

	if waiting > now then return end
	if waiting > 0 then waiting, queued, retry = 0, nil, now + 15 end

	local issue
	if not (bus and bus:IsA("RemoteEvent")) then
		map, issue = scan()
		updated = now
	end
	if not map or now - updated > 3 then
		status("Task", issue or "Chờ dữ liệu map")
		return stop()
	end

	if queued then return hop("loot", queued) end
	if watered and not inside(watered, root.Position) then watered = nil end

	if s and s.popped then
		if inside(s.item.field, root.Position) then return loot(root, now) end
		stop()
		s = nil
	end

	local best, score, found
	for _, item in ipairs(map.items) do
		if s and item.uid == s.item.uid then found = item end
		if (blocked[item.uid] or 0) <= now then
			local d = inside(item.field, root.Position) and 0 or (root.Position - item.pos).Magnitude
			if not score or d < score then best, score = item, d end
		end
	end

	if s and not found then
		stop()
		if not map.complete then
			status("Task", "Có Sprout chưa xác định được field")
			return
		end
		if s.seen and inside(s.item.field, root.Position) then
			s.popped = now
			return loot(root, now)
		end
		s = nil
	end

	if not s then
		if not best then
			status("Task", #map.items == 0 and ("Đang chờ Sprout • " .. tostring(map.fields or 0) .. " field") or "Đang thử lại đường")
			if HOP_EMPTY and canHop and #map.items == 0 then hop("empty") end
			return
		end
		s = { item = best, hum = hum, tries = 0 }
	elseif found then
		s.item = found
	end

	local field = s.item.field
	if not inside(field, root.Position) then
		status("Task", "Đang đi đến " .. field.name)
		return travel(root, now)
	end

	stop()
	s.tries = 0

	if spray and (not watered or watered.name ~= field.name) and (now - lastSprayTime) >= SPRAY_COOLDOWN then
		status("Task", "Đặt vòi • " .. field.name)
		safeFire(spray, { Name = "Sprinkler Builder" })
		watered = field
		lastSprayTime = now
		s.ready = now + SPRAY_WAIT
	end

	if not s.seen then
		s.seen, s.skip, s.nextFarm = {}, {}, now
		for _, t in ipairs(tokens()) do s.seen[t] = -math.huge end
	end
	for _, t in ipairs(tokens()) do s.seen[t] = s.seen[t] or now end

	if farm and now >= (s.ready or 0) and now >= s.nextFarm then
		safeFire(farm)
		s.nextFarm = now + FARM_DELAY
	end
end

task.spawn(function()
	local ok, err = pcall(autoClaim)
	if not ok then message("HIVE_ERROR", err) end
end)

while isActive() do
	local ok, err = pcall(tickClient)
	if not ok then
		message("CLIENT_ERROR", err)
		break
	end
	task.wait(0.15)
end

release()
