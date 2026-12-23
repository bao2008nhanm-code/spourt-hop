-- Bản chẩn đoán dành cho LocalScript trong StarterPlayerScripts.
-- Khi test game của bạn, đặt Attribute số TesterUserId cho LocalScript trong Studio
-- trước khi publish. Nếu có V2, quyền được kiểm tra ở server.

local HOP_EMPTY, HOP_LOOT = true, true
local FARM_DELAY, SPRAY_WAIT = 0.5, 1
local DROP_WINDOW, LOOT_LIMIT = 3, 20

local me = game:GetService("Players").LocalPlayer
local rs = game:GetService("ReplicatedStorage")
local paths = game:GetService("PathfindingService")
local studio = game:GetService("RunService"):IsStudio()

print(
    "[AutoSprout] START 1.1",
    "Place",
    game.PlaceId,
    "Version",
    game.PlaceVersion
)

if not script or not script:IsA("LocalScript") then
    return warn(
        "[AutoSprout] Cần đặt mã trong LocalScript ở StarterPlayerScripts của game trong Studio."
    )
end

if not me then
    return warn(
        "[AutoSprout] Cần LocalScript trong StarterPlayerScripts."
    )
end

-- THÔNG BÁO LỖI

local function message(code, text)
    warn("[AutoSprout] " .. code .. " | " .. text)
end

-- KIỂM TRA TÀI KHOẢN TEST

local tester = tonumber(
    script:GetAttribute("TesterUserId")
) or 0

local configured = tester > 0 and tester == me.UserId

local ownerMatch =
    game.CreatorType == Enum.CreatorType.User
    and game.CreatorId == me.UserId

if not game:IsLoaded() then
    game.Loaded:Wait()
end

-- KIỂM TRA SERVER V2

local bus = rs:WaitForChild("AutoSproutV2", 4)

if bus and not bus:IsA("RemoteEvent") then
    return message(
        "V2_TYPE",
        "ReplicatedStorage.AutoSproutV2 phải là RemoteEvent."
    )
end

if bus then
    local untilTime = os.clock() + 10

    while me:GetAttribute("AutoSproutEnabled") == nil
        and os.clock() < untilTime do

        task.wait(0.2)
    end

    if me:GetAttribute("AutoSproutEnabled") ~= true then
        return message(
            "V2_ACCESS",
            "Chưa được Server V2 cấp quyền. Kiểm tra TESTERS trong ServerScriptService. UserId "
                .. me.UserId
        )
    end

elseif not (studio or ownerMatch or configured) then

    return message(
        "LOCAL_ACCESS",
        "Tài khoản test chưa được cấu hình trong Studio. UserId "
            .. me.UserId
    )
end

-- CHỐNG CHẠY TRÙNG

if me:GetAttribute("AutoSproutV2Running") then
    return message(
        "DUPLICATE",
        "Có LocalScript AutoSprout đang chạy. Kiểm tra bản V2 và StarterPlayerScripts."
    )
end

-- GUI HIỂN THỊ TRẠNG THÁI

local gui, label

local reports = {}

local function status(group, text)
    if reports[group] == text then
        return
    end

    reports[group] = text

    print(
        "[AutoSprout] "
        .. group
        .. " | "
        .. text
    )

    if label then
        label.Text =
            "AutoSprout  •  "
            .. (bus and "V2" or "Local")
            .. "\n"
            .. table.concat({
                reports.Setup or "",
                reports.Hive or "",
                reports.Task or "",
                reports.Hop or ""
            }, "\n")
    end
end

local pg = me:WaitForChild("PlayerGui", 5)

if pg then
    gui = Instance.new("ScreenGui")
    gui.Name = "AutoSproutDiagnostics"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 80

    label = Instance.new("TextLabel")
    label.Name = "TrangThai"

    label.Position = UDim2.new(0, 10, 0, 12)
    label.Size = UDim2.new(0.93, -10, 0, 152)

    local bounds = Instance.new("UISizeConstraint")
    bounds.MaxSize = Vector2.new(415, 152)
    bounds.Parent = label

    label.BackgroundColor3 = Color3.fromRGB(19, 37, 51)
    label.BackgroundTransparency = 0.1

    label.TextColor3 = Color3.fromRGB(255, 234, 161)
    label.TextSize = 14
    label.Font = Enum.Font.GothamBold
    label.TextWrapped = true

    label.Parent = gui
    gui.Parent = pg
end

me:SetAttribute("AutoSproutV2Running", true)

local function release()
    me:SetAttribute("AutoSproutV2Running", nil)
end

script.Destroying:Connect(function()
    release()

    if gui then
        gui:Destroy()
    end
end)

-- KIỂM TRA REMOTE EVENT

status(
    "Setup",
    "Đang kiểm tra ReplicatedStorage.Events"
)

status(
    "Hop",
    bus and (
        studio
        and "Studio • Mô phỏng chuyển server"
        or "Chuyển server qua V2"
    )
    or "Local • Không chuyển server"
)

local claim, spray, farm

local function refreshEvents()
    local events = rs:FindFirstChild("Events")

    if not events then
        claim, spray, farm = nil, nil, nil

        status(
            "Setup",
            "NO_EVENTS • Thiếu ReplicatedStorage.Events"
        )

        return
    end

    local missing = {}

    local function get(name)
        local obj = events:FindFirstChild(name)

        if obj and obj:IsA("RemoteEvent") then
            return obj
        end

        table.insert(
            missing,
            name .. (obj and " sai loại" or "")
        )

        return nil
    end

    claim = get("ClaimHive")
    spray = get("PlayerActivesCommand")
    farm = get("ToolCollect")

    status(
        "Setup",
        #missing == 0
        and "Đã thấy 3 RemoteEvent"
        or "Kiểm tra Events / "
            .. table.concat(missing, ", ")
    )
end

refreshEvents()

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
    local pending, sent, tried = nil, 0, {}
    local deadline = os.clock() + 15

    while true do
        local folder = workspace:FindFirstChild(
            "Honeycombs"
        )

        if not folder then
            status(
                "Hive",
                "Thiếu Workspace.Honeycombs"
            )

            deadline = os.clock() + 15
        else
            local best, id, known = nil, nil, false

            for _, hive in ipairs(folder:GetChildren()) do

                local state = owner(hive)

                if state == "mine" then
                    status(
                        "Hive",
                        "Tổ đã nhận • " .. hive.Name
                    )

                    return
                end

                if state ~= "unknown" then
                    known = true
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

                status(
                    "Hive",
                    "Chưa xác nhận tổ "
                    .. pending.Name
                    .. " • Kiểm tra Owner và server"
                )

            elseif not pending then

                if not claim then

                    status(
                        "Hive",
                        "Đang chờ ClaimHive"
                    )

                    deadline = os.clock() + 15

                elseif best and os.clock() < deadline then

                    pending = best
                    tried[id] = true
                    sent = os.clock()

                    status(
                        "Hive",
                        "Đã yêu cầu tổ số " .. id
                    )

                    -- AUTO CLAIM THEO ID TỔ TRỐNG

                    claim:FireServer(id)

                elseif not known then

                    status(
                        "Hive",
                        "Không đọc được Owner/Claimed của tổ"
                    )

                    deadline = os.clock() + 15

                else

                    status(
                        "Hive",
                        "Không có tổ trống có ID hợp lệ trong lượt dò"
                    )
                end
            end
        end

        task.wait(
            os.clock() - sent < 5 and 0.25 or 1
        )
    end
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

-- KIỂM TRA FIELD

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

    if not zones then
        return nil,
            "Thiếu Workspace.FlowerZones hoặc Fields"
    end

    if not plants then
        return nil,
            "Thiếu Workspace.Sprouts hoặc Happenings.Sprouts"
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
        return nil,
            "Chưa có field dạng Part hoặc Model"
    end

    local unmatched = false

    for _, obj in ipairs(plants:GetChildren()) do

        local hp = tonumber(
            read(obj, "HP")
            or read(obj, "Health")
        )

        if read(obj, "Popped") ~= true
            and (not hp or hp > 0) then

            local p = pos(obj)
            local found = false

            for _, f in ipairs(fields) do

                if inside(f, p) then

                    found = true

                    table.insert(items, {
                        uid = obj,
                        field = f,
                        pos = p,
                        source = read(obj, "SproutId")
                    })

                    break
                end
            end

            if not found then
                unmatched = true
            end
        end
    end

    return {
        items = items,
        complete = not unmatched,
        fields = #fields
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

            status(
                "Hop",
                "V2 • " .. tostring(a)
            )
        end
    end)
end

local function hop(reason, uid)

    if not bus or os.clock() < retry then
        return
    end

    waiting = os.clock() + 45

    status(
        "Hop",
        "Đang yêu cầu chuyển server • " .. reason
    )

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

            status(
                "Task",
                "Không tìm được đường tới "
                .. s.item.field.name
            )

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

    local drops = workspace:FindFirstChild("Collectibles")
        or workspace:FindFirstChild("Tokens")

    status(
        "Task",
        drops
        and "Sprout đã vỡ • Đang tìm token"
        or "Thiếu Workspace.Collectibles hoặc Tokens"
    )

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

        if drops and bus and HOP_LOOT then

            queued = s.item.uid
        end

        s = nil

    elseif not best then

        stop()

    elseif s.token ~= best then

        s.token = best
        s.started = now

        s.hum:MoveTo(goal)

    elseif now - s.started >= 3 then

        s.skip[best] = true

        stop()
    end
end

-- MAIN AUTO FARM

local nextEventsCheck = 0

local function tickClient()

    local now = os.clock()

    -- TỰ KIỂM TRA REMOTE EVENT

    if now >= nextEventsCheck then

        refreshEvents()

        nextEventsCheck = now + 1
    end

    local char = me.Character

    local root = char
        and char:FindFirstChild("HumanoidRootPart")

    local hum = char
        and char:FindFirstChildOfClass("Humanoid")

    -- KIỂM TRA NHÂN VẬT VÀ HỒI SINH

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

            status(
                "Task",
                "Chờ nhân vật, Humanoid và HumanoidRootPart"
            )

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

    -- QUÉT BẢN ĐỒ

    local issue

    if not bus then

        map, issue = scan()

        updated = now
    end

    if not map or now - updated > 3 then

        status(
            "Task",
            issue
            or "V2 • Chờ dữ liệu field và Sprout từ server"
        )

        return stop()
    end

    if queued then
        return hop("loot", queued)
    end

    if watered and not inside(watered, root.Position) then

        watered = nil
    end

    -- LOOT SAU KHI SPROUT VỠ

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

    -- KIỂM TRA SPROUT ĐÃ VỠ CHƯA

    if s and not found then

        stop()

        if not map.complete then

            status(
                "Task",
                "Có Sprout chưa xác định được field"
            )

            return
        end

        if s.seen and inside(s.item.field, root.Position) then

            s.popped = now

            return loot(root, now)
        end

        s = nil
    end

    -- TÌM FIELD MỚI

    if not s then

        if not best then

            if not map.complete then

                status(
                    "Task",
                    "Có Sprout nằm ngoài vùng field đã nhận diện"
                )

            elseif #map.items == 0 then

                status(
                    "Task",
                    "Đang chờ Sprout"
                    .. (
                        map.fields
                        and (" • " .. map.fields .. " field")
                        or " • V2"
                    )
                )

            else

                status(
                    "Task",
                    "Đang chờ thử lại đường đi"
                )
            end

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

    local field = s.item.field

    -- TỰ DI CHUYỂN ĐẾN FIELD

    if not inside(field, root.Position) then

        status(
            "Task",
            "Đang đi đến " .. field.name
        )

        return travel(root, now)
    end

    stop()

    s.tries = 0

    -- AUTO SPRINKLER

    if not watered or watered.name ~= field.name then

        if not spray then

            status(
                "Task",
                "Đã tới "
                .. field.name
                .. " • Chờ PlayerActivesCommand"
            )

            return
        end

        status(
            "Task",
            "Yêu cầu đặt vòi • " .. field.name
        )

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

        if not farm then

            status(
                "Task",
                "Chưa có ToolCollect"
            )

            return
        end

        status(
            "Task",
            "Gửi ToolCollect • " .. field.name
        )

        farm:FireServer()

        s.nextFarm = now + FARM_DELAY
    end
end

-- DEBUG VÀ KHỞI ĐỘNG CLIENT

local function trace(err)

    return debug.traceback(
        tostring(err),
        2
    )
end

task.spawn(function()

    local ok, err = xpcall(autoClaim, trace)

    if not ok then

        status(
            "Hive",
            "Lỗi nhận tổ • Xem log Client"
        )

        message("HIVE_ERROR", err)
    end
end)

while true do

    local ok, err = xpcall(tickClient, trace)

    if not ok then

        pcall(stop)

        status(
            "Task",
            "Lỗi client • "
            .. tostring(err):match("[^\n]+")
        )

        message("CLIENT_ERROR", err)

        release()

        break
    end

    task.wait(0.15)
end
