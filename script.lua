-- AutoSprout One | LocalScript

local HOP_EMPTY, HOP_LOOT = true, true
local FARM_DELAY, SPRAY_WAIT = 0.5, 1
local DROP_WINDOW, LOOT_LIMIT = 3, 20

local me = game:GetService("Players").LocalPlayer
local rs = game:GetService("ReplicatedStorage")
local paths = game:GetService("PathfindingService")

if not game:IsLoaded() then
    game.Loaded:Wait()
end

-- KIỂM TRA SERVER V2

local bus = rs:WaitForChild("AutoSproutV2", 4)

if bus then
    local untilTime = os.clock() + 10

    while me:GetAttribute("AutoSproutEnabled") == nil
        and os.clock() < untilTime do
        task.wait(0.2)
    end

    if me:GetAttribute("AutoSproutEnabled") ~= true then
        return
    end

elseif not game:GetService("RunService"):IsStudio()
    and not (
        game.CreatorType == Enum.CreatorType.User
        and game.CreatorId == me.UserId
    ) then

    return
end

-- REMOTE EVENTS

local events = rs:WaitForChild("Events", 15)

local function remote(name)
    local r = events and events:WaitForChild(name, 10)

    assert(
        r and r:IsA("RemoteEvent"),
        "Thiếu Events." .. name
    )

    return r
end

local claim = remote("ClaimHive")
local spray = remote("PlayerActivesCommand")
local farm = remote("ToolCollect")

-- CHỐNG CHẠY TRÙNG SCRIPT

if me:GetAttribute("AutoSproutV2Running") then
    return
end

me:SetAttribute("AutoSproutV2Running", true)

script.Destroying:Connect(function()
    me:SetAttribute("AutoSproutV2Running", nil)
end)

-- ĐỌC ATTRIBUTE VÀ VALUE

local function read(obj, key)
    local a = obj:GetAttribute(key)

    if a ~= nil then
        return a, true
    end

    local v = obj:FindFirstChild(key, true)

    if v and v:IsA("ValueBase") then
        return v.Value, true
    end

    return nil, false
end

-- KIỂM TRA CHỦ TỔ ONG

local keys = {
    "Owner",
    "OwnerId",
    "OwnerUserId",
    "ClaimedBy",
    "Claimed",
    "IsClaimed"
}

local empty = {
    [""] = true,
    ["0"] = true,
    ["nil"] = true,
    none = true,
    empty = true
}

local function owner(hive)
    local state = "unknown"

    for _, key in ipairs(keys) do
        local v, exists = read(hive, key)

        if exists then
            if v == me
                or v == me.Name
                or tostring(v) == tostring(me.UserId) then

                return "mine"

            elseif v == true then

                if state ~= "other" then
                    state = "busy"
                end

            elseif v ~= false
                and not empty[tostring(v):lower()] then

                state = "other"

            elseif state == "unknown" then

                state = "free"
            end
        end
    end

    return state
end

-- AUTO CLAIM HIVE

local function autoClaim()
    local folder = workspace:WaitForChild(
        "Honeycombs",
        15
    )

    if not folder then
        return warn("Thiếu Honeycombs")
    end

    local tried, pending, sent = {}, nil, 0
    local deadline = os.clock() + 15

    while os.clock() < deadline do
        local best, id

        for _, hive in ipairs(folder:GetChildren()) do
            local state = owner(hive)

            if state == "mine" then
                return
            end

            if state == "free" then
                local n = tonumber(
                    read(hive, "HiveId")
                    or hive.Name:match("%d+")
                )

                if n
                    and n > 0
                    and n % 1 == 0
                    and not tried[n]
                    and (not id or n < id) then

                    best, id = hive, n
                end
            end
        end

        if pending and owner(pending) == "other" then
            pending = nil
        end

        if pending and os.clock() - sent >= 5 then
            break
        end

        if best and not pending then
            pending = best
            tried[id] = true
            sent = os.clock()

            -- Tự động điền ID tổ trống
            claim:FireServer(id)
        end

        task.wait(0.25)
    end

    warn("[Hive] Chưa xác nhận được tổ.")
end

-- LẤY VỊ TRÍ

local function pos(obj)
    if obj:IsA("BasePart") then
        return obj.Position
    end

    if obj:IsA("Model") then
        return obj:GetPivot().Position
    end
end

-- KIỂM TRA VỊ TRÍ TRONG FIELD

local function inside(f, p)
    if not p then
        return false
    end

    local v = f.cf:PointToObjectSpace(p)

    return math.abs(v.X) <= f.size.X / 2
        and math.abs(v.Z) <= f.size.Z / 2
        and math.abs(v.Y) <= f.size.Y / 2 + 12
end

-- AUTO DETECT SPROUT

local function scan()
    local zones = workspace:FindFirstChild("FlowerZones")
        or workspace:FindFirstChild("Fields")

    local h = workspace:FindFirstChild("Happenings")

    local plants = workspace:FindFirstChild("Sprouts")
        or (h and h:FindFirstChild("Sprouts"))

    if not zones or not plants then
        return nil
    end

    local fields, items = {}, {}

    for _, z in ipairs(zones:GetChildren()) do
        local cf, size

        if z:IsA("BasePart") then
            cf, size = z.CFrame, z.Size

        elseif z:IsA("Model") then
            cf, size = z:GetBoundingBox()
        end

        if cf then
            table.insert(fields, {
                name = z.Name,
                cf = cf,
                size = size
            })
        end
    end

    if #fields == 0 then
        return nil
    end

    for _, obj in ipairs(plants:GetChildren()) do
        local hp = tonumber(
            read(obj, "HP")
            or read(obj, "Health")
        )

        if read(obj, "Popped") ~= true
            and (not hp or hp > 0) then

            local p = pos(obj)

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

    return {
        items = items,
        complete = true
    }
end

-- SERVER HOP

local map, canHop, updated
local retry, waiting, queued

retry = 0
waiting = 0
updated = -math.huge

if bus then
    bus.OnClientEvent:Connect(function(kind, a, b)

        if kind == "map" then

            map = a
            canHop = b
            updated = os.clock()

        elseif kind == "leaving" then

            waiting = os.clock() + 40

        elseif kind == "result" then

            waiting = 0
            retry = os.clock() + (b or 15)

            if a ~= "cooldown" then
                queued = nil
            end

            print("[Hop]", a)
        end
    end)
else
    warn(
        "[AutoSprout] Chạy cục bộ. Server Hop cần Server V2."
    )
end

local function hop(reason, uid)
    if not bus or os.clock() < retry then
        return
    end

    waiting = os.clock() + 45

    bus:FireServer(reason, uid)
end

-- LẤY DANH SÁCH TOKEN

local function tokens()
    local f = workspace:FindFirstChild("Collectibles")
        or workspace:FindFirstChild("Tokens")

    return f and f:GetChildren() or {}
end

local s, watered, previous
local blocked = {}

-- DỪNG DI CHUYỂN

local function stop()
    if s
        and (s.steps or s.token)
        and s.hum.Parent then

        s.hum:Move(Vector3.zero)
    end

    if s then
        s.steps = nil
        s.token = nil
    end
end

-- AUTO MOVE TO FIELD

local function travel(root, now)
    if s.steps and now >= s.deadline then
        stop()
    end

    if not s.steps then

        if s.tries >= 3 then
            blocked[s.item.uid] = now + 15
            s = nil
            return
        end

        s.tries = s.tries + 1

        local goal = s.item.field.cf.Position

        if workspace.StreamingEnabled
            and s.tries == 1 then

            pcall(function()
                me:RequestStreamAroundAsync(goal, 2)
            end)
        end

        local path = paths:CreatePath({
            AgentCanJump = true,
            AgentCanClimb = true
        })

        local ok = pcall(function()
            path:ComputeAsync(root.Position, goal)
        end)

        local steps = ok
            and path.Status == Enum.PathStatus.Success
            and path:GetWaypoints()

        path:Destroy()

        s.steps = steps
            and #steps > 0
            and steps
            or {
                {Position = goal}
            }

        s.index = 1
        s.sent = nil
        s.deadline = os.clock() + 4

        return
    end

    local point = s.steps[s.index]

    while point do
        local d = point.Position - root.Position

        if d.X * d.X + d.Z * d.Z > 4
            or math.abs(d.Y) > 6 then

            break
        end

        s.index = s.index + 1
        point = s.steps[s.index]
    end

    if not point then
        return stop()
    end

    if s.sent ~= s.index or now >= s.refresh then

        if s.sent ~= s.index then
            s.deadline = now + 4
        end

        if point.Action == Enum.PathWaypointAction.Jump then
            s.hum.Jump = true
        end

        s.hum:MoveTo(point.Position)

        s.sent = s.index
        s.refresh = now + 1
    end
end

-- AUTO LOOT TOKEN

local function loot(root, now)
    local best, goal, distance

    for _, t in ipairs(tokens()) do

        s.seen[t] = s.seen[t] or now

        local dt = s.seen[t] - s.popped
        local p = pos(t)

        if not s.skip[t]
            and dt >= -0.5
            and dt <= DROP_WINDOW
            and inside(s.item.field, p) then

            local id = read(t, "SourceSproutId")
                or read(t, "SproutId")

            if id == nil
                or s.item.source == nil
                or tostring(id) == tostring(s.item.source) then

                local d = (root.Position - p).Magnitude

                if not distance or d < distance then
                    best = t
                    goal = p
                    distance = d
                end
            end
        end
    end

    local elapsed = now - s.popped

    -- LOOT XONG

    if elapsed >= LOOT_LIMIT
        or (not best and elapsed >= DROP_WINDOW) then

        stop()

        if bus and HOP_LOOT then
            queued = s.item.uid
        end

        s = nil

    elseif not best then

        stop()

    elseif s.token ~= best then

        -- Nhặt token gần nhất

        s.token = best
        s.started = now

        s.hum:MoveTo(goal)

    elseif now - s.started >= 3 then

        -- Bỏ qua token bị kẹt

        s.skip[best] = true
        stop()
    end
end

-- MAIN AUTO FARM

local function tickClient()
    local now = os.clock()

    local char = me.Character

    local root = char
        and char:FindFirstChild("HumanoidRootPart")

    local hum = char
        and char:FindFirstChildOfClass("Humanoid")

    -- RESET KHI HỒI SINH

    if not root
        or not hum
        or hum.Health <= 0
        or previous ~= hum then

        stop()

        previous = hum
        s = nil
        watered = nil
        queued = nil

        if not root or not hum or hum.Health <= 0 then
            return
        end
    end

    -- KIỂM TRA SERVER HOP

    if waiting > now then
        return
    end

    if waiting > 0 then
        waiting = 0
        queued = nil
        retry = now + 15
    end

    -- QUÉT FIELD

    if not bus then
        map = scan()
        updated = now
    end

    if not map or now - updated > 3 then
        return stop()
    end

    if queued then
        return hop("loot", queued)
    end

    if watered and not inside(watered, root.Position) then
        watered = nil
    end

    -- NHẶT TOKEN SAU KHI SPROUT VỠ

    if s and s.popped then

        if inside(s.item.field, root.Position) then
            return loot(root, now)
        end

        stop()
        s = nil
    end

    -- TÌM SPROUT GẦN NHẤT

    local best, score, found

    for _, item in ipairs(map.items) do

        if s and item.uid == s.item.uid then
            found = item
        end

        if (blocked[item.uid] or 0) <= now then

            local d = inside(item.field, root.Position)
                and 0
                or (root.Position - item.pos).Magnitude

            if not score or d < score then
                best = item
                score = d
            end
        end
    end

    -- KIỂM TRA SPROUT ĐÃ VỠ

    if s and not found then

        stop()

        if not map.complete then
            return
        end

        if s.seen and inside(s.item.field, root.Position) then

            s.popped = now

            return loot(root, now)
        end

        s = nil
    end

    -- CHỌN FIELD MỚI

    if not s then

        if not best then

            if HOP_EMPTY
                and canHop
                and #map.items == 0 then

                hop("empty")
            end

            return
        end

        s = {
            item = best,
            hum = hum,
            tries = 0
        }

        print("[Sprout]", best.field.name)

    elseif found then

        s.item = found
    end

    -- DI CHUYỂN ĐẾN FIELD

    local field = s.item.field

    if not inside(field, root.Position) then
        return travel(root, now)
    end

    stop()
    s.tries = 0

    -- AUTO SPRINKLER

    if not watered or watered.name ~= field.name then

        spray:FireServer({
            Name = "Sprinkler Builder"
        })

        watered = field

        s.ready = now + SPRAY_WAIT
    end

    -- GHI NHỚ TOKEN CŨ

    if not s.seen then

        s.seen = {}
        s.skip = {}
        s.nextFarm = now

        for _, t in ipairs(tokens()) do
            s.seen[t] = -math.huge
        end
    end

    for _, t in ipairs(tokens()) do
        s.seen[t] = s.seen[t] or now
    end

    -- AUTO TOOL COLLECT

    if now >= (s.ready or 0)
        and now >= s.nextFarm then

        farm:FireServer()

        s.nextFarm = now + FARM_DELAY
    end
end

-- KHỞI ĐỘNG SCRIPT

local character = me.Character
    or me.CharacterAdded:Wait()

character:WaitForChild("HumanoidRootPart")

task.spawn(autoClaim)

while true do
    tickClient()
    task.wait(0.15)
end
