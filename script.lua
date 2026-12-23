--==================================================
-- AUTOSPROUT MOBILE V3.4 (NO HONEY TOKEN / TREAT)
--==================================================

-- CẤU HÌNH
local AUTO_START = true
local AUTO_NEXT = false
local USE_FRIENDS = true
local EXTRA = {}

local SKIP_HONEY_TOKEN = true
local SKIP_TREAT = true
local DEBUG_LOG_TOKENS = false

local EMPTY_WAIT = 1
local FULL_WAIT = 0.5
local FULL_SKIP = 120
local FARM_DELAY = 0.5
local SPRAY_WAIT = 1
local DROP_WINDOW = 10
local LOOT_LIMIT = 40

local TWEEN_SPEED = 60 -- studs/giây khi bay tới Sprout
local FLY_HEIGHT = 25  -- độ cao bay phía trên field
local LOOT_SPEED = 60  -- WalkSpeed khi nhặt token
local FARM_SPEED = 30  -- WalkSpeed khi đi vòng farm
local FARM_RADIUS = 9  -- bán kính đi vòng quanh Sprout
local STAND_DIST = 6   -- đứng cách tâm Sprout bao nhiêu studs
local REACH = 12       -- trong khoảng này coi như đã tới nơi

-- BỘ LỌC TOKEN BỎ QUA
local HONEY_TOKEN_IDS = {
    ["1472135114"] = true,
    ["1472135114"] = true,
}

local TREAT_TOKEN_IDS = {
    ["2028574353"] = true,
}

local IGNORED_NAME_KEYWORDS = {
    honey = "honey",
    treat = "treat",
}

-- SERVICES
local TS = game:GetService("TeleportService")
local me = game:GetService("Players").LocalPlayer
local rs = game:GetService("ReplicatedStorage")
local input = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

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
    new("UICorner",o,{ CornerRadius = UDim.new(0,r) })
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
new("UIStroke",card,{ Color = slate, Thickness = 1.5 })
local scale = new("UIScale",card,{ Scale = 1 })

local body = new("Frame",card,{
    Name = "Body",
    BackgroundTransparency = 1,
    Position = box(0,52),
    Size = box(306,176)
})

local function text(parent,name,x,y,w,h,str,sz,color,bg)
    local o = new(bg and "TextButton" or "TextLabel",parent,{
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
    })
    if bg then
        round(o,12)
    end
    return o
end

local bar = text(card,"Drag",12,1,236,50,"     AutoSprout V3.4",16,gold)

for i=0,5 do
    round(new("Frame",bar,{
        Size = box(3,3),
        Position = box(3+(i%2)*6, 17+math.floor(i/2)*6),
        BorderSizePixel = 0,
        BackgroundColor3 = gold,
        Active = false
    }),2)
end
bar.Active = true

local fold = text(card,"Fold",256,4,44,44,"−",25,paper,slate)
local info = text(body,"Info",15,0,276,25,"Đang kết nối…",13,muted)
local taskLine = text(body,"Task",15,25,276,48,"Đang tải client…",17,paper)
local hiveLine = text(body,"Hive",15,74,276,37,"Đang tìm tổ…",14,mint)
local pause = text(body,"Pause",12,119,136,46,"Tạm dừng",15,ink,gold)
local hopBtn = text(body,"Hop",156,119,138,46,"Chờ server",13,paper,slate)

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
    local k = math.max(0.01, math.min(1, (a.X-12)/w, (a.Y-12)/h))

    scale.Scale = k
    card.Size = box(w,h)
    x = math.clamp(x, 6, math.max(6,a.X-w*k-6))
    y = math.clamp(y, 6, math.max(6,a.Y-h*k-6))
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
    if i.UserInputType==T.Touch or i.UserInputType==T.MouseButton1 then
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
    local mouse = finger.UserInputType==T.MouseButton1
    if i==finger or (mouse and i.UserInputType==T.MouseMovement) then
        x = x0+i.Position.X-origin.X
        y = y0+i.Position.Y-origin.Y
        layout()
    end
end)

local ended = input.InputEnded:Connect(function(i)
    if i==finger or i.UserInputType==T.MouseButton1 then
        finger = nil
    end
end)

local blur = input.WindowFocusReleased:Connect(function()
    finger = nil
end)

area:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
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
-- DI CHUYỂN (TWEEN + ĐI BỘ)
--==================================================
local running = AUTO_START
local owns = false
local s,watered,lastHum
local since,version = nil,0

local tween,tweenRoot
local walker,oldSpeed

local function cancelTween()
    if tween then
        tween:Cancel()
        tween = nil
    end
    if tweenRoot then
        tweenRoot.AssemblyLinearVelocity = Vector3.zero
        tweenRoot = nil
    end
end

local function tweenTo(root,goal)
    cancelTween()
    local duration = (goal-root.Position).Magnitude/TWEEN_SPEED
    tweenRoot = root
    tween = TweenService:Create(
        root,
        TweenInfo.new(duration,Enum.EasingStyle.Linear),
        { CFrame = CFrame.new(goal)*root.CFrame.Rotation }
    )
    tween:Play()
end

local function stop()
    cancelTween()
    if walker then
        if walker.Parent then
            walker:Move(Vector3.zero)
            walker.WalkSpeed = oldSpeed
        end
        walker = nil
    end
    if s then
        s.token = nil
    end
end

local function walk(hum,goal,speed)
    if walker~=hum then
        walker = hum
        oldSpeed = hum.WalkSpeed
    end
    hum.WalkSpeed = speed or LOOT_SPEED
    hum:MoveTo(goal)
end

--==================================================
-- TỰ ĐỘNG KHỞI ĐỘNG
--==================================================
local function showRun()
    pause.Text = running and "Tạm dừng" or "Tiếp tục"
    pause.BackgroundColor3 = running and gold or mint
    bar.TextColor3 = running and gold or muted
    if not running then
        taskLine.Text = "Đã tạm dừng"
    end
end

pause.Activated:Connect(function()
    running = not running
    stop()
    since = nil
    version = version+1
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
        me:SetAttribute("AutoSproutV2Running",nil)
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
    while me:GetAttribute("AutoSproutEnabled")==nil and os.clock()<deadline do
        task.wait(0.2)
    end
    if me:GetAttribute("AutoSproutEnabled")~=true then
        return fail("Server V2 chưa cấp quyền test")
    end
end

if not alive or not gui.Parent then
    return
end

if me:GetAttribute("AutoSproutV2Running") then
    return fail("Đang chạy bản AutoSprout khác")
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
-- LỌC TOKEN (BỎ QUA HONEY TOKEN & TREAT)
--==================================================
local loggedTokens = setmetatable({}, { __mode = "k" })

local function extractAssetId(tex)
    if type(tex) ~= "string" then
        return nil
    end
    return tex:match("%d+")
end

local function getTokenTexture(token)
    local front = token:FindFirstChild("FrontDecal")
    if front and front:IsA("Decal") and front.Texture ~= "" then
        return front.Texture
    end

    local back = token:FindFirstChild("BackDecal")
    if back and back:IsA("Decal") and back.Texture ~= "" then
        return back.Texture
    end

    for _, desc in ipairs(token:GetDescendants()) do
        if desc:IsA("Decal") and desc.Texture ~= "" then
            return desc.Texture
        elseif desc:IsA("Texture") and desc.Texture ~= "" then
            return desc.Texture
        elseif desc:IsA("ImageLabel") or desc:IsA("ImageButton") then
            if desc.Image ~= "" then
                return desc.Image
            end
        end
    end
    return nil
end

local function isIgnoredToken(token)
    if not token or not token.Parent then
        return true
    end

    local tex = getTokenTexture(token)
    local assetId = extractAssetId(tex)

    local attrName = tostring(
        read(token, "TokenName")
        or read(token, "Name")
        or read(token, "Type")
        or ""
    ):lower()

    local fullName = (token.Name .. " " .. attrName):lower()

    if DEBUG_LOG_TOKENS and not loggedTokens[token] then
        loggedTokens[token] = true
        print(string.format(
            "[TokenDebug] Name=%s | Attr=%s | AssetId=%s | Tex=%s",
            token.Name,
            attrName,
            tostring(assetId),
            tostring(tex)
        ))
    end

    if SKIP_HONEY_TOKEN then
        if assetId and HONEY_TOKEN_IDS[assetId] then
            return true
        end
        if fullName:find("honey", 1, true) and not fullName:find("honeysuckle", 1, true) then
            return true
        end
    end

    if SKIP_TREAT then
        if assetId and TREAT_TOKEN_IDS[assetId] then
            return true
        end
        if fullName:find("treat", 1, true) and not fullName:find("startreat", 1, true) then
            return true
        end
    end

    return false
end

--==================================================
-- AUTO CLAIM HIVE
--==================================================
local keys = {"Owner","OwnerId","OwnerUserId","ClaimedBy","Claimed","IsClaimed"}
local blank = { [""]=true, ["0"]=true, ["nil"]=true, none=true, empty=true }

local function state(h)
    local known,busy,other = false,false,false
    for _,key in ipairs(keys) do
        local v,ok = read(h,key)
        if ok then
            known = true
            if v==me or v==me.Name or tostring(v)==tostring(me.UserId) then
                return "mine"
            end
            if v==true then
                busy = true
            elseif v~=false and not blank[tostring(v):lower()] then
                other = true
            end
        end
    end
    return other and "other" or busy and "busy" or known and "free" or "unknown"
end

local tried = {}
local pending = nil
local sentAt = 0
local nextHive = 0

local function hive(now)
    if now<nextHive then
        return
    end
    nextHive = now+0.5

    local f = workspace:FindFirstChild("Honeycombs")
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
            local n = tonumber(read(h,"HiveId") or h.Name:match("%d+"))
            if n and n>0 and n%1==0 and not tried[n] and (not id or n<id) then
                best = h
                id = n
            end
        end
    end

    if pending and (not pending.Parent or state(pending)=="other" or now-sentAt>=6) then
        pending = nil
    end

    local r = event("ClaimHive")

    if pending then
        if now-sentAt>=5 then
            hiveLine.Text = "Chưa xác nhận tổ "..pending.Name
        end
    elseif not r then
        hiveLine.Text = "Thiếu ClaimHive"
    elseif best then
        pending = best
        tried[id] = true
        sentAt = now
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
    local zones = workspace:FindFirstChild("FlowerZones")
        or workspace:FindFirstChild("Fields")
    local h = workspace:FindFirstChild("Happenings")
    local plants = workspace:FindFirstChild("Sprouts")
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
            table.insert(fields,{ name = z.Name, cf = cf, size = size })
        end
    end

    if #fields==0 then
        return nil,"Chưa tải được field"
    end

    for _,o in ipairs(plants:GetChildren()) do
        local hp = tonumber(read(o,"Health") or read(o,"HP"))
        if read(o,"Popped")~=true and (not hp or hp>0) then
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

    return { items = items, complete = complete }
end

--==================================================
-- AUTO HOP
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
    local key = "SproutVisited_"..tostring(game.PlaceId)
    ready = here~="" and pcall(function()
        seen = TS:GetTeleportSetting(key) or {}
        seen[here] = true
        TS:SetTeleportSetting(key,seen)
    end)
end

local enabled = ready

local function label(str)
    hopBtn.Text = str
    hopBtn.TextColor3 = enabled and mint or muted
end

label(ready and "Tìm Sprout" or "Thiếu ID / lịch sử")

hopBtn.Activated:Connect(function()
    if not ready or waiting>0 then
        return
    end
    enabled = not enabled
    since = nil
    version = version+1
    label(enabled and "Tìm Sprout" or "Hop tắt")
end)

local function foundSprout()
    since = nil
    if enabled then
        enabled = AUTO_NEXT
        label("Đã thấy Sprout")
    end
end

local function isFull(result,msg)
    if result==Enum.TeleportResult.GameFull then
        return true
    end
    if result and result~=Enum.TeleportResult.Failure then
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

local function failHop(msg,result)
    local now = os.clock()
    local full = target and isFull(result,msg)

    if target then
        failed[target] = now+(full and FULL_SKIP or 90)
    end

    target = nil
    waiting = 0
    retry = now+(full and FULL_WAIT or 5)

    if full then
        label("Đầy • Đổi server")
    else
        label("Hop lỗi • 5s")
        warn("[Hop]",result,msg)
    end
end

if bus then
    inbox = bus.OnClientEvent:Connect(function(kind,a,b)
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
            retry = os.clock()+(b or 3)
            local status = {
                none = "Chưa có đích",
                failed = "Thử server khác",
                cooldown = "Đang chờ",
                full = "Đầy • Đổi server"
            }
            if enabled then
                label(status[a] or tostring(a))
            end
        end
    end)
else
    inbox = TS.TeleportInitFailed:Connect(function(p,result,msg,place,opts)
        if p~=me or place~=game.PlaceId or not target or waiting==0 then
            return
        end
        local id = opts and opts.ServerInstanceId
        if id and id~="" and id:lower()~=target then
            return
        end
        failHop(msg,result)
    end)
end

local function usable(id)
    if type(id)~="string" or id=="" then
        return
    end
    id = id:lower()
    if id~=here and not seen[id] and (failed[id] or 0)<=os.clock() then
        return id
    end
end

local candidates = {}
local refreshAt = 0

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

    if os.clock()>=refreshAt then
        candidates = me:GetFriendsInUniverseAsync()
        refreshAt = os.clock()+10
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

local function tryHop(now)
    if not enabled or s or not map.complete or #map.items>0 then
        since = nil
        return
    end

    since = since or now

    if now-since<EMPTY_WAIT then
        label("Chờ "..math.ceil(EMPTY_WAIT-now+since).."s")
        return
    end

    if now<retry or waiting>0 then
        return
    end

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

    local v = version
    label("Tìm server…")

    local ok,dest = pcall(choose)

    if not alive or not running or not enabled or v~=version then
        return
    end

    local fresh = scan()

    if fresh and #fresh.items>0 then
        return foundSprout()
    end

    if not fresh or not fresh.complete or s then
        since = nil
        return
    end

    if not ok then
        return failHop(dest)
    end

    if not dest then
        retry = os.clock()+3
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
        TS:TeleportToPlaceInstance(game.PlaceId,dest,me)
    end)

    if not sent and target==dest then
        failHop(err)
    end
end

--==================================================
-- TWEEN ĐẾN SPROUT: bay lên → bay ngang → hạ xuống
--==================================================
local function nearSprout(root,item)
    local d = item.pos-root.Position
    return inside(item.field,root.Position)
        and Vector3.new(d.X,0,d.Z).Magnitude<=REACH
end

local function travel(root)
    if tween and tween.PlaybackState==Enum.PlaybackState.Playing then
        return
    end

    local f = s.item.field
    local c = f.cf.Position
    local sp = s.item.pos
    local p = root.Position

    -- đứng lệch về phía tâm field để không kẹt vào Sprout hay ra ngoài field
    local dir = Vector3.new(c.X-sp.X,0,c.Z-sp.Z)
    dir = dir.Magnitude>0.1 and dir.Unit or Vector3.xAxis
    local stand = Vector3.new(sp.X,c.Y+4,sp.Z)+dir*STAND_DIST

    local top = c.Y+f.size.Y/2+FLY_HEIGHT
    local flat = Vector3.new(stand.X-p.X,0,stand.Z-p.Z).Magnitude

    local goal
    if flat<=3 then
        goal = stand
    elseif p.Y<top-2 then
        goal = Vector3.new(p.X,top,p.Z)
    else
        goal = Vector3.new(stand.X,p.Y,stand.Z)
    end

    tweenTo(root,goal)
end

--==================================================
-- AUTO LOOT TOKEN (ĐI BỘ NHANH)
--==================================================
local function tokens()
    local f = workspace:FindFirstChild("Collectibles")
        or workspace:FindFirstChild("Tokens")
    return f and f:GetChildren() or {},f
end

local function loot(root,now)
    local list,folder = tokens()

    taskLine.Text = folder
        and "Sprout đã vỡ • Nhặt token"
        or "Thiếu thư mục token"

    local best,goal,dist
    local lockedGoal

    for _,t in ipairs(list) do
        if isIgnoredToken(t) then
            s.skip[t] = true
            continue
        end

        s.seen[t] = s.seen[t] or now
        local dt = s.seen[t]-s.popped
        local p = pos(t)

        if not s.skip[t]
            and dt>=-0.5
            and dt<=DROP_WINDOW
            and inside(s.item.field,p) then

            local id = read(t,"SourceSproutId") or read(t,"SproutId")

            if id==nil
                or s.item.source==nil
                or tostring(id)==tostring(s.item.source) then

                local flat = Vector3.new(p.X-root.Position.X,0,p.Z-root.Position.Z).Magnitude
                if flat<=2 and math.abs(p.Y-root.Position.Y)<=6 then
                    s.skip[t] = true -- đã chạm, sang token kế ngay
                    continue
                end

                if t==s.token then
                    lockedGoal = p
                end

                local d = (root.Position-p).Magnitude
                if not dist or d<dist then
                    best = t
                    goal = p
                    dist = d
                end
            end
        end
    end

    local elapsed = now-s.popped

    -- Giữ mục tiêu đang đi, không đổi qua lại giữa các token
    if lockedGoal then
        best,goal = s.token,lockedGoal
    end

    if elapsed>=LOOT_LIMIT or (not best and elapsed>=DROP_WINDOW) then
        stop()
        s = nil
    elseif best then
        if s.token~=best then
            cancelTween()
            s.token = best
            s.started = now
        elseif now-s.started>=3 then
            s.skip[best] = true
            s.token = nil
            return
        end
        walk(s.hum,goal)
    end
    -- Chưa có token: giữ nguyên tốc độ, không dừng giữa chừng
end

--==================================================
-- FARM DI CHUYỂN: nhặt token, hết token thì đi vòng
--==================================================
local function circle(root,now)
    local f = s.item.field
    local sp = s.item.pos

    if not s.angle then
        s.angle = math.atan2(root.Position.Z-sp.Z, root.Position.X-sp.X)
        s.stepAt = 0
    end

    local reached = s.goal and Vector3.new(
        s.goal.X-root.Position.X, 0, s.goal.Z-root.Position.Z
    ).Magnitude<=3

    -- tới điểm hoặc kẹt quá 1.5s thì sang điểm kế
    if not s.goal or reached or now-s.stepAt>=1.5 then
        s.angle += math.pi/4
        local p = Vector3.new(
            sp.X+math.cos(s.angle)*FARM_RADIUS,
            root.Position.Y,
            sp.Z+math.sin(s.angle)*FARM_RADIUS
        )
        -- không cho đi ra ngoài field
        local v = f.cf:PointToObjectSpace(p)
        local mx = math.max(0,f.size.X/2-2)
        local mz = math.max(0,f.size.Z/2-2)
        s.goal = f.cf:PointToWorldSpace(Vector3.new(
            math.clamp(v.X,-mx,mx), v.Y, math.clamp(v.Z,-mz,mz)
        ))
        s.stepAt = now
    end

    walk(s.hum,s.goal,FARM_SPEED)
end

local function farmMove(root,now)
    local f = s.item.field

    local function ok(t)
        if not t or not t.Parent or s.skip[t] or isIgnoredToken(t) then
            if t and isIgnoredToken(t) then
                s.skip[t] = true
            end
            return
        end
        local p = pos(t)
        if inside(f,p) then
            return p
        end
    end

    -- giữ token đang đi tới, tránh đổi qua đổi lại
    local goal = ok(s.farmToken)

    if goal then
        local flat = Vector3.new(goal.X-root.Position.X,0,goal.Z-root.Position.Z).Magnitude
        if flat<=2 or now-s.tokenAt>=3 then -- đã nhặt hoặc bị kẹt
            s.skip[s.farmToken] = true
            goal = nil
        end
    end

    if not goal then
        s.farmToken = nil
        local dist
        for _,t in ipairs(tokens()) do
            local p = ok(t)
            if p then
                local d = (p-root.Position).Magnitude
                if not dist or d<dist then
                    s.farmToken,goal,dist = t,p,d
                end
            end
        end
        s.tokenAt = now
    end

    if goal then
        s.goal = nil
        walk(s.hum,goal,LOOT_SPEED)
    else
        circle(root,now)
    end
end

--==================================================
-- VÒNG ĐIỀU KHIỂN CHÍNH
--==================================================
local function tickClient()
    local now = os.clock()
    local char = me.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    if not root or not hum or hum.Health<=0 or hum~=lastHum then
        stop()
        lastHum = hum
        s = nil
        watered = nil
        since = nil

        if not root or not hum or hum.Health<=0 then
            taskLine.Text = "Chờ hồi sinh…"
            return
        end
    end

    if waiting>now then
        stop()
        taskLine.Text = "Đang chuyển server…"
        return
    end

    if waiting>0 then
        failHop("Quá thời gian chờ")
    end

    hive(now)

    local issue

    if not bus then
        map,issue = scan()
        stamp = now
    end

    if not map or now-stamp>3 then
        since = nil
        info.Text = bus and "Server V2" or "Local"
        taskLine.Text = issue or "Chờ dữ liệu từ V2"
        return stop()
    end

    info.Text = (bus and "Server V2" or "Local")
        .."   •   "..#map.items.." Sprout"

    if #map.items>0 then
        foundSprout()
    end

    if watered and not inside(watered.field,root.Position) then
        watered = nil
    end

    if s and s.popped then
        if inside(s.item.field,root.Position) then
            return loot(root,now)
        end
        stop()
        s = nil
    end

    local best,score,found

    for _,item in ipairs(map.items) do
        if s and s.item.uid==item.uid then
            found = item
        end

        local d = inside(item.field,root.Position)
            and 0
            or (item.pos-root.Position).Magnitude

        if not score or d<score then
            best = item
            score = d
        end
    end

    if s and not found then
        stop()

        if not map.complete then
            taskLine.Text = "Chưa rõ vị trí Sprout"
            return
        end

        if s.seen and inside(s.item.field,root.Position) then
            s.popped = now
            return loot(root,now)
        end

        s = nil
    end

    if not s then
        if not best then
            taskLine.Text = map.complete
                and "Đang chờ Sprout"
                or "Sprout ngoài vùng field"
            tryHop(now)
            return
        end
        s = { item = best, hum = hum }
    elseif found then
        s.item = found
    end

    local f = s.item.field

    -- đang farm thì được đi khắp field để nhặt token
    local close = nearSprout(root,s.item)
        or (s.farming and inside(f,root.Position))

    if not close then
        if walker then
            stop()
        end
        s.farming = false
        s.angle,s.goal = nil,nil
        taskLine.Text = "Đang bay • "..f.name
        return travel(root)
    end

    s.farming = true
    cancelTween()

    -- AUTO SPRINKLER (đặt lại cho mỗi Sprout)
    if not watered or watered.uid~=s.item.uid then
        local r = event("PlayerActivesCommand")
        if not r then
            taskLine.Text = "Thiếu PlayerActivesCommand"
            return
        end
        taskLine.Text = "Đặt vòi • "..f.name
        r:FireServer({ Name = "Sprinkler Builder" })
        watered = { uid = s.item.uid, field = f }
        s.ready = now+SPRAY_WAIT
    end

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

    -- AUTO FARM
    if now>=(s.ready or 0) and now>=s.nextFarm then
        local r = event("ToolCollect")
        if not r then
            taskLine.Text = "Thiếu ToolCollect"
            return
        end
        taskLine.Text = "Farm • "..f.name
        r:FireServer()
        s.nextFarm = now+FARM_DELAY
    end

    -- DI CHUYỂN KHI FARM
    if now>=(s.ready or 0) then
        farmMove(root,now)
    end
end

--==================================================
-- KHỞI CHẠY
--==================================================
while alive and gui.Parent do
    if running then
        local ok,err = pcall(tickClient)
        if not ok then
            stop()
            running = false
            showRun()
            taskLine.Text = "Lỗi • "..tostring(err)
            warn("[AutoSprout]",err)
        end
    end
    -- Khi loot hoặc đang farm thì cập nhật nhanh hơn
    if s and s.popped then
        task.wait()
    elseif s and s.farming then
        task.wait(0.05)
    else
        task.wait(0.15)
    end
end
