--==================================================
-- AUTOSPROUT MOBILE V3.1
--==================================================

-- CẤU HÌNH
local AUTO_START = true
local AUTO_NEXT = false
local USE_FRIENDS = true

local EXTRA = {}

local EMPTY_WAIT = 12
local FULL_WAIT = 2
local FULL_SKIP = 120

local FARM_DELAY = 0.5
local SPRAY_WAIT = 1
local DROP_WINDOW = 3
local LOOT_LIMIT = 20

-- SERVICES
local TS = game:GetService("TeleportService")
local me = game:GetService("Players").LocalPlayer
local rs = game:GetService("ReplicatedStorage")
local input = game:GetService("UserInputService")
local paths = game:GetService("PathfindingService")

if not me then
    warn("[AutoSprout] Không tìm thấy LocalPlayer")
    return
end

local pg = me:WaitForChild("PlayerGui")

local old = pg:FindFirstChild("AutoSproutMobile")

if old and old:IsA("ScreenGui") then
    old:Destroy()
    task.wait()
end

--==================================================
-- GUI MOBILE
--==================================================

local rgb = Color3.fromRGB
local box = UDim2.fromOffset

local gold = rgb(255,205,81)
local ink = rgb(20,30,47)
local paper = rgb(249,251,255)
local muted = rgb(177,201,220)
local slate = rgb(44,61,82)
local mint = rgb(111,235,188)

local function new(class,parent,properties)
    local o = Instance.new(class)

    for k,v in pairs(properties) do
        o[k] = v
    end

    o.Parent = parent

    return o
end

local function round(o,r)
    new("UICorner",o,{
        CornerRadius = UDim.new(0,r)
    })
end

local gui = new("ScreenGui",pg,{
    Name = "AutoSproutMobile",
    ResetOnSpawn = false,
    DisplayOrder = 120,
    ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
})

local area = new("Frame",gui,{
    BackgroundTransparency = 1,
    Active = false,
    Size = UDim2.fromScale(1,1)
})

local card = new("Frame",area,{
    Name = "Panel",
    BackgroundColor3 = ink,
    BorderSizePixel = 0,
    Active = true
})

round(card,17)

new("UIStroke",card,{
    Color = slate,
    Thickness = 1.5
})

local scale = new("UIScale",card,{
    Scale = 1
})

local body = new("Frame",card,{
    Name = "Body",
    BackgroundTransparency = 1,
    Position = box(0,52),
    Size = box(306,176)
})

local function text(parent,name,x,y,w,h,str,sz,color,bg)

    local o = new(
        bg and "TextButton" or "TextLabel",
        parent,
        {
            Name = name,
            Position = box(x,y),
            Size = box(w,h),
            Text = str,
            BackgroundTransparency = bg and 0 or 1,
            BackgroundColor3 = bg or ink,
            Font = Enum.Font.GothamBold,
            TextSize = sz,
            TextColor3 = color,
            TextWrapped = true,
            BorderSizePixel = 0,

            TextXAlignment = bg
                and Enum.TextXAlignment.Center
                or Enum.TextXAlignment.Left
        }
    )

    if bg then
        round(o,12)
    end

    return o
end

local bar = text(
    card,"Drag",
    12,1,236,50,
    "     AutoSprout V3.1",
    16,gold
)

for i=0,5 do

    round(new("Frame",bar,{
        Size = box(3,3),

        Position = box(
            3+(i%2)*6,
            17+math.floor(i/2)*6
        ),

        BorderSizePixel = 0,
        BackgroundColor3 = gold,
        Active = false
    }),2)
end

bar.Active = true

local fold = text(
    card,"Fold",
    256,4,44,44,
    "−",25,paper,slate
)

local info = text(
    body,"Info",
    15,0,276,25,
    "Đang kết nối…",
    13,muted
)

local taskLine = text(
    body,"Task",
    15,25,276,48,
    "Đang tải client…",
    17,paper
)

local hiveLine = text(
    body,"Hive",
    15,74,276,37,
    "Đang tìm tổ…",
    14,mint
)

local pause = text(
    body,"Pause",
    12,119,136,46,
    "Tạm dừng",
    15,ink,gold
)

local hopBtn = text(
    body,"Hop",
    156,119,138,46,
    "Chờ server",
    13,paper,slate
)

--==================================================
-- KÉO THẢ GUI
--==================================================

local x,y,mini = 12,12,false

local finger,origin,x0,y0

local function layout()

    local a = area.AbsoluteSize

    if a.X<1 or a.Y<1 then
        return
    end

    local w = mini and 202 or 306
    local h = mini and 52 or 228

    local k = math.max(
        0.01,
        math.min(
            1,
            (a.X-12)/w,
            (a.Y-12)/h
        )
    )

    scale.Scale = k

    card.Size = box(w,h)

    x = math.clamp(
        x,
        6,
        math.max(6,a.X-w*k-6)
    )

    y = math.clamp(
        y,
        6,
        math.max(6,a.Y-h*k-6)
    )

    card.Position = box(x,y)
    bar.Size = box(w-66,50)

    fold.Position = box(w-50,4)
    fold.Text = mini and "+" or "−"

    body.Visible = not mini
end

local T = Enum.UserInputType

bar.InputBegan:Connect(function(i)

    if finger then
        return
    end

    if i.UserInputType==T.Touch
        or i.UserInputType==T.MouseButton1 then

        finger = i
        origin = i.Position

        x0 = x
        y0 = y
    end
end)

local changed = input.InputChanged:Connect(function(i)

    if not finger then
        return
    end

    local mouse =
        finger.UserInputType==T.MouseButton1

    if i==finger
        or (
            mouse and
            i.UserInputType==T.MouseMovement
        ) then

        x = x0+i.Position.X-origin.X
        y = y0+i.Position.Y-origin.Y

        layout()
    end
end)

local ended = input.InputEnded:Connect(function(i)

    if i==finger
        or i.UserInputType==T.MouseButton1 then

        finger = nil
    end
end)

local blur =
    input.WindowFocusReleased:Connect(function()
        finger = nil
    end)

area:GetPropertyChangedSignal(
    "AbsoluteSize"
):Connect(function()

    finger = nil
    layout()
end)

fold.Activated:Connect(function()

    finger = nil

    mini = not mini

    layout()
end)

layout()

print("[AutoSprout] Đã tạo GUI")

--==================================================
-- TỰ ĐỘNG KHỞI ĐỘNG
--==================================================

local running = AUTO_START
local owns = false

local s,watered,lastHum

local since,version = nil,0

local function stop()

    if s
        and (s.points or s.token)
        and s.hum.Parent then

        s.hum:Move(Vector3.zero)
    end

    if s then
        s.points = nil
        s.token = nil
    end
end

local function showRun()

    pause.Text = running
        and "Tạm dừng"
        or "Tiếp tục"

    pause.BackgroundColor3 = running
        and gold
        or mint

    bar.TextColor3 = running
        and gold
        or muted

    if not running then
        taskLine.Text = "Đã tạm dừng"
    end
end

pause.Activated:Connect(function()

    running = not running

    stop()

    since = nil
    version = version+1

    if s then
        s.tries = 0
    end

    showRun()
end)

showRun()

local alive = true
local inbox

gui.Destroying:Connect(function()

    alive = false

    stop()

    changed:Disconnect()
    ended:Disconnect()
    blur:Disconnect()

    if inbox then
        inbox:Disconnect()
    end

    if owns then
        me:SetAttribute(
            "AutoSproutV2Running",
            nil
        )
    end
end)

if script then

    script.Destroying:Connect(function()

        if gui.Parent then
            gui:Destroy()
        end
    end)
end

-- Chờ map tải khi vừa join
if not game:IsLoaded() then

    taskLine.Text = "Đang tải map…"

    game.Loaded:Wait()
end

--==================================================
-- SERVER V2 NẾU ĐÃ CÀI
--==================================================

local bus = rs:WaitForChild("AutoSproutV2",4)

if not alive or not gui.Parent then
    return
end

local function fail(msg)

    info.Text = "AutoSprout • Đã dừng"
    taskLine.Text = msg
    hiveLine.Text = "Kiểm tra Output / Client"

    pause.Visible = false
    hopBtn.Visible = false

    warn("[AutoSprout] "..msg)
end

if bus then

    if not bus:IsA("RemoteEvent") then
        return fail("AutoSproutV2 sai loại")
    end

    local deadline = os.clock()+10

    while me:GetAttribute("AutoSproutEnabled")==nil
        and os.clock()<deadline do

        task.wait(0.2)
    end

    if me:GetAttribute("AutoSproutEnabled")~=true then

        return fail(
            "Server V2 chưa cấp quyền test"
        )
    end
end

if not alive or not gui.Parent then
    return
end

if me:GetAttribute("AutoSproutV2Running") then

    return fail(
        "Đang chạy bản AutoSprout khác"
    )
end

me:SetAttribute("AutoSproutV2Running",true)

owns = true

--==================================================
-- REMOTE EVENTS
--==================================================

local function event(name)

    local f = rs:FindFirstChild("Events")

    local r = f and f:FindFirstChild(name)

    if r and r:IsA("RemoteEvent") then
        return r
    end
end

local function read(o,k)

    local v = o:GetAttribute(k)

    if v~=nil then
        return v,true
    end

    local obj = o:FindFirstChild(k,true)

    if obj and obj:IsA("ValueBase") then
        return obj.Value,true
    end

    return nil,false
end

--==================================================
-- AUTO CLAIM HIVE
--==================================================

local keys = {
    "Owner",
    "OwnerId",
    "OwnerUserId",
    "ClaimedBy",
    "Claimed",
    "IsClaimed"
}

local blank = {
    [""] = true,
    ["0"] = true,
    ["nil"] = true,
    none = true,
    empty = true
}

local function state(h)

    local known,busy,other = false,false,false

    for _,key in ipairs(keys) do

        local v,ok = read(h,key)

        if ok then

            known = true

            if v==me
                or v==me.Name
                or tostring(v)==tostring(me.UserId) then

                return "mine"
            end

            if v==true then

                busy = true

            elseif v~=false
                and not blank[tostring(v):lower()] then

                other = true
            end
        end
    end

    return other and "other"
        or busy and "busy"
        or known and "free"
        or "unknown"
end

local tried = {}
local pending = nil
local sent = 0
local nextHive = 0

local function hive(now)

    if now<nextHive then
        return
    end

    nextHive = now+0.5

    local f = workspace:FindFirstChild(
        "Honeycombs"
    )

    if not f then

        hiveLine.Text = "Thiếu Honeycombs"

        return
    end

    local best,id

    for _,h in ipairs(f:GetChildren()) do

        local st = state(h)

        if st=="mine" then

            hiveLine.Text = "Tổ • "..h.Name

            pending = nil

            nextHive = now+3

            return

        elseif st=="free" then

            local n = tonumber(
                read(h,"HiveId")
                or h.Name:match("%d+")
            )

            if n and n>0
                and n%1==0
                and not tried[n]
                and (not id or n<id) then

                best = h
                id = n
            end
        end
    end

    if pending
        and (
            not pending.Parent
            or state(pending)=="other"
            or now-sent>=6
        ) then

        pending = nil
    end

    local r = event("ClaimHive")

    if pending then

        if now-sent>=5 then

            hiveLine.Text =
                "Chưa xác nhận tổ "..pending.Name
        end

    elseif not r then

        hiveLine.Text = "Thiếu ClaimHive"

    elseif best then

        pending = best
        tried[id] = true
        sent = now

        hiveLine.Text = "Đã yêu cầu tổ "..id

        r:FireServer(id)

    else

        hiveLine.Text = "Chưa thấy tổ trống có ID"
    end
end

--==================================================
-- TÌM SPROUT VÀ FIELD
--==================================================

local function pos(o)

    if o:IsA("BasePart") then
        return o.Position
    end

    if o:IsA("Model") then
        return o:GetPivot().Position
    end
end

local function inside(f,p)

    if not p then
        return false
    end

    local v = f.cf:PointToObjectSpace(p)

    return math.abs(v.X)<=f.size.X/2
        and math.abs(v.Z)<=f.size.Z/2
        and math.abs(v.Y)<=f.size.Y/2+12
end

local function scan()

    local zones =
        workspace:FindFirstChild("FlowerZones")
        or workspace:FindFirstChild("Fields")

    local h =
        workspace:FindFirstChild("Happenings")

    local plants =
        workspace:FindFirstChild("Sprouts")
        or (h and h:FindFirstChild("Sprouts"))

    if not zones or not plants then

        return nil,"Thiếu field hoặc Sprouts"
    end

    local fields = {}
    local items = {}
    local complete = true

    for _,z in ipairs(zones:GetChildren()) do

        local cf,size

        if z:IsA("BasePart") then

            cf = z.CFrame
            size = z.Size

        elseif z:IsA("Model") then

            cf,size = z:GetBoundingBox()
        end

        if cf then

            table.insert(fields,{
                name = z.Name,
                cf = cf,
                size = size
            })
        end
    end

    if #fields==0 then
        return nil,"Chưa tải được field"
    end

    for _,o in ipairs(plants:GetChildren()) do

        local hp = tonumber(
            read(o,"Health")
            or read(o,"HP")
        )

        if read(o,"Popped")~=true
            and (not hp or hp>0) then

            local p = pos(o)
            local found = false

            for _,f in ipairs(fields) do

                if inside(f,p) then

                    table.insert(items,{
                        uid = o,
                        pos = p,
                        field = f,
                        source = read(o,"SproutId")
                    })

                    found = true

                    break
                end
            end

            if not found then
                complete = false
            end
        end
    end

    return {
        items = items,
        complete = complete
    }
end

--==================================================
-- AUTO HOP V3.1
--==================================================

local map = nil
local serverEmpty = false
local stamp = -math.huge

local waiting = 0
local retry = 0
local target = nil

local here = game.JobId:lower()

local seen = {}
local failed = {}

local ready = true

-- Lưu server đã ghé
if not bus then

    local key =
        "SproutVisited_"..tostring(game.PlaceId)

    ready = here~="" and pcall(function()

        seen = TS:GetTeleportSetting(key) or {}

        seen[here] = true

        TS:SetTeleportSetting(key,seen)
    end)
end

local enabled = ready

local function label(str)

    hopBtn.Text = str

    hopBtn.TextColor3 = enabled
        and mint
        or muted
end

label(
    ready
    and "Tìm Sprout"
    or "Thiếu ID / lịch sử"
)

hopBtn.Activated:Connect(function()

    if not ready or waiting>0 then
        return
    end

    enabled = not enabled

    since = nil
    version = version+1

    label(
        enabled
        and "Tìm Sprout"
        or "Hop tắt"
    )
end)

-- Khi tìm thấy Sprout
local function foundSprout()

    since = nil

    if enabled then

        enabled = AUTO_NEXT

        label("Đã thấy Sprout")
    end
end

--==================================================
-- NHẬN DIỆN SERVER FULL
--==================================================

local function isFull(result,msg)

    if result==Enum.TeleportResult.GameFull then
        return true
    end

    if result
        and result~=Enum.TeleportResult.Failure then

        return false
    end

    local t = tostring(msg):lower()

    return t:find("gamefull",1,true)
        or t:find("server is full",1,true)
        or t:find("server full",1,true)
        or t:find("game is full",1,true)
        or t:find("game full",1,true)
        or t:find("experience is full",1,true)
        or t:find("máy chủ đã đầy",1,true)
        or t:find("server đầy",1,true)
end

-- Xử lý lỗi chuyển server
local function failHop(msg,result)

    local now = os.clock()

    local full = target and isFull(result,msg)

    if target then

        failed[target] =
            now+(full and FULL_SKIP or 90)
    end

    target = nil
    waiting = 0

    retry =
        now+(full and FULL_WAIT or 30)

    if full then

        label("Đầy • Đổi server")

    else

        label("Hop lỗi • 30s")

        warn("[Hop]",result,msg)
    end
end

--==================================================
-- THEO DÕI TELEPORT
--==================================================

if bus then

    inbox = bus.OnClientEvent:Connect(
        function(kind,a,b)

            if kind=="map" then

                map = a

                serverEmpty = b

                stamp = os.clock()

                if map and #map.items>0 then

                    foundSprout()
                end

            elseif kind=="leaving" then

                waiting = os.clock()+40

            elseif kind=="result" then

                waiting = 0

                retry = os.clock()+(b or 15)

                local status = {
                    none = "Chưa có đích",
                    failed = "Thử server khác",
                    cooldown = "Đang chờ",
                    full = "Đầy • Đổi server"
                }

                if enabled then

                    label(
                        status[a] or tostring(a)
                    )
                end
            end
        end
    )

else

    inbox = TS.TeleportInitFailed:Connect(
        function(p,result,msg,place,opts)

            if p~=me
                or place~=game.PlaceId
                or not target
                or waiting==0 then

                return
            end

            local id =
                opts and opts.ServerInstanceId

            -- Bỏ qua thông báo lỗi từ lần Hop cũ
            if id
                and id~=""
                and id:lower()~=target then

                return
            end

            failHop(msg,result)
        end
    )
end

--==================================================
-- KIỂM TRA SERVER HỢP LỆ
--==================================================

local function usable(id)

    if type(id)~="string" or id=="" then
        return
    end

    id = id:lower()

    if id~=here
        and not seen[id]
        and (failed[id] or 0)<=os.clock() then

        return id
    end
end

local candidates = {}
local refreshAt = 0

--==================================================
-- TÌM SERVER TIẾP THEO
--==================================================

local function choose()

    for _,id in ipairs(EXTRA) do

        local dest = usable(id)

        if dest then
            return dest
        end
    end

    if not USE_FRIENDS then
        return
    end

    -- Cập nhật danh sách mỗi 30 giây
    if os.clock()>=refreshAt then

        candidates =
            me:GetFriendsInUniverseAsync()

        refreshAt = os.clock()+30
    end

    for _,row in ipairs(candidates) do

        if tonumber(row.PlaceId)==game.PlaceId then

            local dest = usable(row.GameId)

            if dest then
                return dest
            end
        end
    end
end

--==================================================
-- THỰC HIỆN HOP
--==================================================

local function tryHop(now)

    if not enabled
        or s
        or not map.complete
        or #map.items>0 then

        since = nil

        return
    end

    since = since or now

    -- Chờ map và Sprout tải
    if now-since<EMPTY_WAIT then

        label(
            "Chờ "
            ..math.ceil(EMPTY_WAIT-now+since)
            .."s"
        )

        return
    end

    if now<retry or waiting>0 then
        return
    end

    -- Chế độ Server V2
    if bus then

        if not serverEmpty then

            label("Chờ Server V2")

            return
        end

        waiting = now+45

        label("Tìm server…")

        bus:FireServer("empty")

        return
    end

    -- Chế độ Local
    local v = version

    label("Tìm server…")

    local ok,dest = pcall(choose)

    if not alive
        or not running
        or not enabled
        or v~=version then

        return
    end

    -- Kiểm tra lại Sprout trước khi chuyển
    local fresh = scan()

    if fresh and #fresh.items>0 then

        return foundSprout()
    end

    if not fresh
        or not fresh.complete
        or s then

        since = nil

        return
    end

    if not ok then

        return failHop(dest)
    end

    -- Nếu hết server phù hợp
    if not dest then

        retry = os.clock()+30

        label("Chưa có đích")

        return
    end

    if not me.Character
        or lastHum.Parent~=me.Character
        or lastHum.Health<=0 then

        return
    end

    target = dest

    waiting = os.clock()+40

    label("Đang chuyển…")

    local sent,err = pcall(function()

        TS:TeleportToPlaceInstance(
            game.PlaceId,
            dest,
            me
        )
    end)

    -- Nếu server full sẽ tự bỏ qua
    if not sent and target==dest then

        failHop(err)
    end
end

--==================================================
-- AUTO DI CHUYỂN ĐẾN FIELD
--==================================================

local blocked = {}

local function travel(root,now)

    if s.points and now>=s.deadline then

        stop()
    end

    if not s.points then

        if s.tries>=3 then

            blocked[s.item.uid] = now+15

            s = nil

            taskLine.Text =
                "Không tìm được đường"

            return
        end

        s.tries = s.tries+1

        local goal = s.item.field.cf.Position

        if workspace.StreamingEnabled
            and s.tries==1 then

            pcall(function()

                me:RequestStreamAroundAsync(
                    goal,
                    2
                )
            end)

            if not alive or not running then
                return
            end
        end

        local path = paths:CreatePath({
            AgentCanJump = true,
            AgentCanClimb = true
        })

        local ok = pcall(function()

            path:ComputeAsync(
                root.Position,
                goal
            )
        end)

        local points = ok
            and path.Status==Enum.PathStatus.Success
            and path:GetWaypoints()

        path:Destroy()

        if not running or not alive then
            return
        end

        s.points = points
            and #points>0
            and points
            or {{Position=goal}}

        s.index = 1

        s.sent = nil

        s.deadline = os.clock()+4

        return
    end

    local p = s.points[s.index]

    while p do

        local d = p.Position-root.Position

        if d.X*d.X+d.Z*d.Z>4
            or math.abs(d.Y)>6 then

            break
        end

        s.index = s.index+1

        p = s.points[s.index]
    end

    if not p then

        return stop()
    end

    if s.sent~=s.index
        or now>=s.refresh then

        if s.sent~=s.index then

            s.deadline = now+4
        end

        if p.Action==Enum.PathWaypointAction.Jump then

            s.hum.Jump = true
        end

        s.hum:MoveTo(p.Position)

        s.sent = s.index

        s.refresh = now+1
    end
end

--==================================================
-- AUTO LOOT TOKEN
--==================================================

local function tokens()

    local f =
        workspace:FindFirstChild("Collectibles")
        or workspace:FindFirstChild("Tokens")

    return f and f:GetChildren() or {},f
end

local function loot(root,now)

    local list,folder = tokens()

    taskLine.Text = folder
        and "Sprout đã vỡ • Nhặt token"
        or "Thiếu thư mục token"

    local best,goal,dist

    for _,t in ipairs(list) do

        s.seen[t] = s.seen[t] or now

        local dt = s.seen[t]-s.popped

        local p = pos(t)

        if not s.skip[t]
            and dt>=-0.5
            and dt<=DROP_WINDOW
            and inside(s.item.field,p) then

            local id =
                read(t,"SourceSproutId")
                or read(t,"SproutId")

            if id==nil
                or s.item.source==nil
                or tostring(id)==tostring(s.item.source) then

                local d =
                    (root.Position-p).Magnitude

                if not dist or d<dist then

                    best = t
                    goal = p
                    dist = d
                end
            end
        end
    end

    local elapsed = now-s.popped

    if elapsed>=LOOT_LIMIT
        or (
            not best
            and elapsed>=DROP_WINDOW
        ) then

        stop()

        s = nil

    elseif not best then

        stop()

    elseif s.token~=best then

        s.token = best

        s.started = now

        s.hum:MoveTo(goal)

    elseif now-s.started>=3 then

        s.skip[best] = true

        stop()
    end
end

--==================================================
-- VÒNG ĐIỀU KHIỂN CHÍNH
--==================================================

local function tickClient()

    local now = os.clock()

    local char = me.Character

    local root = char
        and char:FindFirstChild("HumanoidRootPart")

    local hum = char
        and char:FindFirstChildOfClass("Humanoid")

    -- Tự động xử lý hồi sinh
    if not root
        or not hum
        or hum.Health<=0
        or hum~=lastHum then

        stop()

        lastHum = hum

        s = nil
        watered = nil
        since = nil

        if not root
            or not hum
            or hum.Health<=0 then

            taskLine.Text = "Chờ hồi sinh…"

            return
        end
    end

    if waiting>now then

        taskLine.Text =
            "Đang chuyển server…"

        return
    end

    if waiting>0 then

        failHop("Quá thời gian chờ")
    end

    -- Tự động nhận tổ khi join
    hive(now)

    local issue

    -- Tìm Sprout ngay khi join
    if not bus then

        map,issue = scan()

        stamp = now
    end

    if not map or now-stamp>3 then

        since = nil

        info.Text = bus
            and "Server V2"
            or "Local"

        taskLine.Text = issue
            or "Chờ dữ liệu từ V2"

        return stop()
    end

    info.Text =
        (bus and "Server V2" or "Local")
        .."   •   "
        ..#map.items
        .." Sprout"

    -- Thấy Sprout thì dừng Hop
    if #map.items>0 then

        foundSprout()
    end

    -- Kiểm tra sprinkler
    if watered
        and not inside(watered,root.Position) then

        watered = nil
    end

    -- Ưu tiên loot
    if s and s.popped then

        if inside(s.item.field,root.Position) then

            return loot(root,now)
        end

        stop()

        s = nil
    end

    -- Chọn Sprout gần nhất
    local best,score,found

    for _,item in ipairs(map.items) do

        if s and s.item.uid==item.uid then

            found = item
        end

        if (blocked[item.uid] or 0)<=now then

            local d =
                inside(item.field,root.Position)
                and 0
                or (item.pos-root.Position).Magnitude

            if not score or d<score then

                best = item

                score = d
            end
        end
    end

    -- Kiểm tra Sprout đã vỡ
    if s and not found then

        stop()

        if not map.complete then

            taskLine.Text =
                "Chưa rõ vị trí Sprout"

            return
        end

        if s.seen
            and inside(
                s.item.field,
                root.Position
            ) then

            s.popped = now

            return loot(root,now)
        end

        s = nil
    end

    -- Không có Sprout thì tìm server khác
    if not s then

        if not best then

            taskLine.Text = map.complete
                and "Đang chờ Sprout"
                or "Sprout ngoài vùng field"

            tryHop(now)

            return
        end

        s = {
            item = best,
            hum = hum,
            tries = 0
        }

    elseif found then

        s.item = found
    end

    local f = s.item.field

    -- Tự đi đến field
    if not inside(f,root.Position) then

        taskLine.Text =
            "Đang đi • "..f.name

        return travel(root,now)
    end

    stop()

    s.tries = 0

    --==================================================
    -- AUTO SPRINKLER
    --==================================================

    if not watered or watered.name~=f.name then

        local r = event(
            "PlayerActivesCommand"
        )

        if not r then

            taskLine.Text =
                "Thiếu PlayerActivesCommand"

            return
        end

        taskLine.Text =
            "Đặt vòi • "..f.name

        r:FireServer({
            Name = "Sprinkler Builder"
        })

        watered = f

        s.ready = now+SPRAY_WAIT
    end

    -- Ghi lại token đã tồn tại
    if not s.seen then

        s.seen = {}
        s.skip = {}

        s.nextFarm = now

        for _,t in ipairs(tokens()) do

            s.seen[t] = -math.huge
        end
    end

    for _,t in ipairs(tokens()) do

        s.seen[t] = s.seen[t] or now
    end

    --==================================================
    -- AUTO FARM TOOLCOLLECT
    --==================================================

    if now>=(s.ready or 0)
        and now>=s.nextFarm then

        local r = event("ToolCollect")

        if not r then

            taskLine.Text = "Thiếu ToolCollect"

            return
        end

        taskLine.Text =
            "Farm • "..f.name

        r:FireServer()

        s.nextFarm = now+FARM_DELAY
    end
end

--==================================================
-- KHỞI CHẠY AUTOSPROUT MOBILE V3.1
--==================================================

while alive and gui.Parent do

    if running then

        local ok,err = pcall(tickClient)

        if not ok then

            stop()

            running = false

            showRun()

            taskLine.Text =
                "Lỗi • "..tostring(err)

            warn("[AutoSprout]",err)
        end
    end

    task.wait(0.15)
end
