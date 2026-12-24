--==================================================
-- AUTOSPROUT MOBILE V3.5.3 | Lọc token, theo dõi mức tăng trong kho
-- LocalScript trong StarterPlayer > StarterPlayerScripts của place thử nghiệm.
-- Chỉ cài một bản. Không đặt thêm trong StarterCharacterScripts.
-- Người vào bản thử nghiệm sẽ chạy client, trừ khi Server V2 từ chối quyền test.
-- Cần Server V2 hoặc nguồn danh sách server sẵn có để Hop.
-- Tạm dừng có hiệu lực qua các lần chuyển server trong cùng phiên.
--==================================================

-- CẤU HÌNH
local AUTO_START = true
local AUTO_NEXT = false
local HOP_AFTER_POP = true
local USE_FRIENDS = false          -- luôn false để không ưu tiên server bạn bè
local BLOCK_FRIEND_SERVERS = true  -- chặn JobId đang có bạn bè
local TARGET_PLACE_ID = 1537690962
local SERVER_CACHE_TTL = 90
local HTTP_GAP = 15  -- giây tối thiểu giữa hai yêu cầu lấy danh sách
local AUTO_RUN_ON_HOP = true
local EXTRA = {}

local SKIP_HONEY_TOKEN = true
local SKIP_TREAT = true
local DEBUG_LOG_TOKENS = false

-- Nhấn Token để đổi chế độ. Hiếm và bốn loại quả/hạt được ưu tiên mặc định.
-- Tên vật phẩm hoặc thuộc tính TokenName, ItemName, Type giúp phân loại.
-- Nếu game chỉ có ảnh, thêm ID ảnh dạng chuỗi làm khóa trong TOKEN_TEXTURES.
-- Ví dụ cú pháp cho ảnh dâu của bạn là ["ID_ANH_DAU"] = "Straw".
-- Các giá trị hợp lệ là "Straw", "Blue", "Pine", "Sun", "Rare" và "Other".
local TOKEN_TEXTURES = {}
local RARE_ITEMS = {"Star Jelly","Star Treat","Magic Bean","Glitter","Mythic Egg",
    "Diamond Egg","Star Egg","Gifted Diamond Egg","Super Smoothie","Turpentine"}
-- Số đếm là tổng các lần tăng trong khi chạy, kể cả quà nhận ngoài Sprout.
-- Đọc IntValue / NumberValue hoặc thuộc tính số theo tên đầy đủ của vật phẩm
-- trên LocalPlayer.Inventory hoặc LocalPlayer. Không thấy dữ liệu thì hiển thị —.

local EMPTY_WAIT = 1.5
local FULL_WAIT = 0.5
local FULL_SKIP = 120
local HOP_COOLDOWN = 12
local TELEPORT_773_SKIP = 300
local RECOVER_773_BASE = 16
local RECOVER_773_MAX = 40
local FARM_DELAY = 0.5
local SPRAY_WAIT = 1
local DROP_WINDOW = 10
local LOOT_LIMIT = 40

local TWEEN_SPEED = 60
local MAX_TWEEN_DIST = 450
local FLY_HEIGHT = 25
local LOOT_SPEED = 60
local MAX_LOOT_DIST = 80
local FARM_SPEED = 30
local FARM_RADIUS = 9
local FIELD_MARGIN = 3
local STAND_DIST = 6
local REACH = 12

-- BỘ LỌC TOKEN BỎ QUA
local HONEY_TOKEN_IDS = { ["1472135114"] = true }
local TREAT_TOKEN_IDS = { ["2028574353"] = true }

-- SERVICES
local TS = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local me = game:GetService("Players").LocalPlayer
local rs = game:GetService("ReplicatedStorage")
local input = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

if not me then
    warn("[AutoSprout] Không tìm thấy LocalPlayer")
    return
end

-- Mỗi PlayerGui chỉ có một phiên. Kiểm tra và gắn GUI trước mọi lần chờ
-- tải map / RemoteEvent. Nếu bản cũ còn chạy thì giữ nguyên cả nút tạm dừng.
local pg = me:WaitForChild("PlayerGui")
local GUI_NAME = "AutoSproutMobile"
local OWNER_NAME = "AutoSproutClientOwner"
local previous = pg:FindFirstChild(GUI_NAME)
if previous then
    local owner = previous:FindFirstChild(OWNER_NAME)
    if not previous:IsA("ScreenGui") then return end
    local stopped = owner and owner:IsA("ObjectValue") and (
        not owner.Value or (owner.Value:IsA("LocalScript") and
        (not owner.Value.Parent or not owner.Value.Enabled))
    )
    if not stopped and previous:GetAttribute("AutoSproutStopped")~=true then return end
    -- LocalScript cũ đã bị xóa hoặc vô hiệu hóa trước khi kịp dọn giao diện.
    previous:Destroy()
    if pg:FindFirstChild(GUI_NAME) then return end
end

local gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.DisplayOrder = 120
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
if script and script:IsA("LocalScript") then
    local marker = Instance.new("ObjectValue")
    marker.Name = OWNER_NAME
    marker.Value = script
    marker.Parent = gui
end
gui.Parent = pg

local alive = true
local links = {}
local releaseWork, releaseMovement
local function isCurrent()
    return alive and gui.Parent == pg and pg:FindFirstChild(GUI_NAME) == gui
end

local function connect(signal,callback)
    local link = signal:Connect(function(...)
        if isCurrent() then callback(...) end
    end)
    table.insert(links,link)
end

local function shutdown(destroyGui)
    if not alive then return end
    alive = false
    -- Không để sự kiện Destroying đến trễ làm dừng phiên thay thế.
    local active = pg:FindFirstChild(GUI_NAME)
    for _,link in ipairs(links) do link:Disconnect() end
    if releaseWork then pcall(releaseWork) end
    if not active or active == gui then
        if releaseMovement then pcall(releaseMovement) end
        me:SetAttribute("AutoSproutV2Running", nil)
    end
    if destroyGui and gui.Parent then gui:Destroy() end
end

table.insert(links,gui.Destroying:Connect(function() shutdown(false) end))
table.insert(links,gui.AncestryChanged:Connect(function()
    if gui.Parent ~= pg then shutdown(true) end
end))
if script then
    table.insert(links,script.Destroying:Connect(function() shutdown(true) end))
end

-- StarterPlayerScripts cung cấp chính bản đã publish ở server mới.
-- Chỉ lưu lựa chọn của người chơi. Không tải mã từ xa hay tạo hàng đợi sau Hop.
local function runClient()
    if not isCurrent() then return end
    me:SetAttribute("AutoSproutV2Running",true)
    local resumeKey = "AutoSprout_Run_"..tostring(game.PlaceId).."_"..tostring(me.UserId)
    local running = AUTO_START
    local ok,old = pcall(function() return TS:GetTeleportSetting(resumeKey) end)
    if ok and type(old)=="table" and type(old.running)=="boolean" then
        running = old.running and (old.job==game.JobId or AUTO_RUN_ON_HOP)
    end

    local function rememberRun()
        if not isCurrent() then return end
        local saved,err = pcall(function()
            TS:SetTeleportSetting(resumeKey,{job=game.JobId,running=running})
        end)
        if not saved then warn("[AutoSprout] Không lưu được trạng thái chạy",err) end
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
        for k,v in pairs(properties) do o[k] = v end
        o.Parent = parent
        return o
    end

    local function round(o,r)
        new("UICorner",o,{ CornerRadius = UDim.new(0,r) })
    end

    local area = new("Frame",gui,{ BackgroundTransparency = 1, Active = false, Size = UDim2.fromScale(1,1) })
    local card = new("Frame",area,{ Name = "Panel", BackgroundColor3 = ink, BorderSizePixel = 0, Active = true })
    round(card,17)
    new("UIStroke",card,{ Color = slate, Thickness = 1.5 })
    local scale = new("UIScale",card,{ Scale = 1 })
    local body = new("Frame",card,{ Name = "Body", BackgroundTransparency = 1, Position = box(0,52), Size = box(306,176) })

    local function text(parent,name,x,y,w,h,str,sz,color,bg)
        local o = new(bg and "TextButton" or "TextLabel",parent,{
            Name = name, Position = box(x,y), Size = box(w,h), Text = str,
            BackgroundTransparency = bg and 0 or 1, BackgroundColor3 = bg or ink,
            Font = Enum.Font.GothamBold, TextSize = sz, TextColor3 = color,
            TextWrapped = true, BorderSizePixel = 0,
            TextXAlignment = bg and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
        })
        if bg then round(o,12) end
        return o
    end

    local bar = text(card,"Drag",12,1,236,50,"     NovaSprout Hop",16,gold)
    for i=0,5 do
        round(new("Frame",bar,{
            Size = box(3,3), Position = box(3+(i%2)*6, 17+math.floor(i/2)*6),
            BorderSizePixel = 0, BackgroundColor3 = gold, Active = false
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
    local showingTokens,updatePage=false,nil

    local function layout()
        local a = area.AbsoluteSize
        if a.X<1 or a.Y<1 then return end
        local w = mini and 202 or 306
        local h = mini and 52 or (showingTokens and 276 or 228)
        local k = math.max(0.01, math.min(1, (a.X-12)/w, (a.Y-12)/h))
        scale.Scale = k
        card.Size = box(w,h)
        x = math.clamp(x, 6, math.max(6,a.X-w*k-6))
        y = math.clamp(y, 6, math.max(6,a.Y-h*k-6))
        card.Position = box(x,y)
        bar.Size = box((not mini and updatePage) and 166 or w-66,50)
        fold.Position = box(w-50,4)
        fold.Text = mini and "+" or "−"
        if updatePage then updatePage() else body.Visible = not mini end
    end

    local T = Enum.UserInputType
    connect(bar.InputBegan,function(i)
        if finger then return end
        if i.UserInputType==T.Touch or i.UserInputType==T.MouseButton1 then
            finger, origin, x0, y0 = i, i.Position, x, y
        end
    end)
    connect(input.InputChanged,function(i)
        if not finger then return end
        local mouse = finger.UserInputType==T.MouseButton1
        if i==finger or (mouse and i.UserInputType==T.MouseMovement) then
            x, y = x0+i.Position.X-origin.X, y0+i.Position.Y-origin.Y
            layout()
        end
    end)
    connect(input.InputEnded,function(i)
        if i==finger or i.UserInputType==T.MouseButton1 then finger = nil end
    end)
    connect(input.WindowFocusReleased,function() finger = nil end)
    connect(area:GetPropertyChangedSignal("AbsoluteSize"),function() finger = nil; layout() end)
    connect(fold.Activated,function() finger = nil; mini = not mini; layout() end)
    layout()

    --==================================================
    -- DI CHUYỂN
    --==================================================
    local s,watered,lastHum
    local since,version = nil,0
    local tween,tweenRoot,walker,oldSpeed

    local function cancelTween()
        if tween then tween:Cancel(); tween = nil end
        if tweenRoot then tweenRoot.AssemblyLinearVelocity = Vector3.zero; tweenRoot = nil end
    end

    local function clampToField(f,p,extraY)
        local v = f.cf:PointToObjectSpace(p)
        local mx = math.max(0, f.size.X/2 - FIELD_MARGIN)
        local mz = math.max(0, f.size.Z/2 - FIELD_MARGIN)
        return f.cf:PointToWorldSpace(Vector3.new(
            math.clamp(v.X, -mx, mx),
            math.clamp(v.Y, -f.size.Y/2 + 2, f.size.Y/2 + (extraY or 6)),
            math.clamp(v.Z, -mz, mz)
        ))
    end

    local function tweenTo(root,goal)
        cancelTween()
        local delta = goal - root.Position
        local dist = delta.Magnitude
        if dist < 0.5 then return end
        if dist > MAX_TWEEN_DIST then goal = root.Position + delta.Unit * MAX_TWEEN_DIST; dist = MAX_TWEEN_DIST end
        tweenRoot = root
        tween = TweenService:Create(root, TweenInfo.new(math.max(0.05, dist/TWEEN_SPEED), Enum.EasingStyle.Linear), { CFrame = CFrame.new(goal) * root.CFrame.Rotation })
        tween:Play()
    end

    local function stop()
        cancelTween()
        if walker then
            if walker.Parent then walker:Move(Vector3.zero); walker.WalkSpeed = oldSpeed end
            walker = nil
        end
        if s then s.token = nil end
    end

    releaseMovement = stop

    local function walk(hum,goal,speed)
        if walker~=hum then walker, oldSpeed = hum, hum.WalkSpeed end
        hum.WalkSpeed = speed or LOOT_SPEED
        hum:MoveTo(goal)
    end

    --==================================================
    -- KHỞI ĐỘNG & DỌN DẸP
    --==================================================
    local function showRun()
        pause.Text = running and "Tạm dừng" or "Tiếp tục"
        pause.BackgroundColor3 = running and gold or mint
        bar.TextColor3 = running and gold or muted
        if not running then taskLine.Text = "Đã tạm dừng" end
    end

    connect(pause.Activated,function()
        running = not running
        rememberRun()
        stop()
        since = nil
        version += 1
        showRun()
    end)
    showRun()

    if not game:IsLoaded() then
        taskLine.Text = "Đang tải map…"
        game.Loaded:Wait()
        if not isCurrent() then return end
    end

    local bus = rs:WaitForChild("AutoSproutV2", 4)
    if not isCurrent() then return end

    local function fail(msg)
        info.Text = "AutoSprout • Đã dừng"
        taskLine.Text = msg
        hiveLine.Text = "Kiểm tra Output / Client"
        pause.Visible = false; hopBtn.Visible = false
        warn("[AutoSprout] "..msg)
        -- Giữ thông báo để đọc, nhả phiên để có thể khởi động lại sau khi sửa lỗi.
        gui:SetAttribute("AutoSproutStopped", true)
        shutdown(false)
    end

    if bus then
        if not bus:IsA("RemoteEvent") then return fail("AutoSproutV2 sai loại") end
        local deadline = os.clock()+10
        while isCurrent() and me:GetAttribute("AutoSproutEnabled")==nil and os.clock()<deadline do task.wait(0.2) end
        if not isCurrent() then return end
        if me:GetAttribute("AutoSproutEnabled")~=true then return fail("Server V2 chưa cấp quyền test") end
    end

    if not isCurrent() then return end
    rememberRun()

    --==================================================
    -- REMOTE & LỌC TOKEN
    --==================================================
    local function event(name)
        local f = rs:FindFirstChild("Events")
        local r = f and f:FindFirstChild(name)
        if r and r:IsA("RemoteEvent") then return r end
    end

    local function read(o,k)
        local v = o:GetAttribute(k)
        if v~=nil then return v,true end
        local obj = o:FindFirstChild(k,true)
        if obj and obj:IsA("ValueBase") then return obj.Value,true end
        return nil,false
    end

    -- Bộ lọc và thống kê dùng chung GUI, vòng điều khiển và hàm dọn sự kiện.
    local fruit = (function()
        local F = {}
        local names = {"Straw","Blue","Pine","Sun"}
        local itemNames = {
            Straw = {"Strawberry","Strawberries","Straw"},
            Blue = {"Blueberry","Blueberries","Blue"},
            Pine = {"Pineapple","Pineapples","Pine"},
            Sun = {"Sunflower Seed","SunflowerSeed","Sunflower Seeds","SunflowerSeeds","Sun"},
        }
        local function norm(name)
            if type(name)~="string" then return "" end
            return (name:lower():gsub("[%s_%-]+",""):gsub("^token",""):gsub("token$",""))
        end
        local labels = {}
        for key,list in pairs(itemNames) do
            for _,name in ipairs(list) do labels[norm(name)] = key end
        end
        for _,item in ipairs(RARE_ITEMS) do labels[norm(item)]="Rare" end

        local mode = {Straw=2,Blue=2,Pine=2,Sun=2,Rare=2,Other=1}
        local gains = {Straw=0,Blue=0,Pine=0,Sun=0}
        local last,source,available = {},{},{}
        local saveKey = "AutoSprout_Fruits_1_"..tostring(game.PlaceId).."_"..tostring(me.UserId)
        local readOK,state=pcall(function() return TS:GetTeleportSetting(saveKey) end)
        local saved=readOK
        if readOK and type(state)=="table" then
            for k in pairs(mode) do
                local m=state["mode"..k]
                if m==0 or m==1 or m==2 then mode[k]=m end
            end
            for k in pairs(gains) do
                local n=state["amount"..k]
                if type(n)=="number" and n>=0 and n<math.huge then gains[k]=math.floor(n) end
            end
        end
        local function save()
            if not readOK or not isCurrent() then return end
            local data={}
            for k,v in pairs(mode) do data["mode"..k]=v end
            for k,v in pairs(gains) do data["amount"..k]=v end
            saved=pcall(function() TS:SetTeleportSetting(saveKey,data) end)
        end

        local tab=text(card,"Tokens",182,4,66,44,"Token",13,paper,slate)
        local page=new("Frame",card,{Name="TokenPage",Position=box(0,52),Size=box(306,218),BackgroundTransparency=1,Visible=false})
        local note=text(page,"InventoryNote",13,0,282,26,"Đang đọc kho…",12,muted)
        local buttons,counts={},{}
        local colors={rgb(255,153,162),rgb(139,195,255),gold,rgb(255,220,156)}
        local titles={[0]="Bỏ qua",[1]="Thường",[2]="Ưu tiên"}
        local function fmt(n)
            if n<1000000 then return tostring(n) end
            if n<1000000000 then return string.format("%.1fM",n/1000000) end
            return string.format("%.1fB",n/1000000000)
        end
        local function render()
            local missing=0
            for _,k in ipairs(names) do
                if not available[k] then missing=missing+1 end
                counts[k].Text = (available[k] or gains[k]>0) and ("+"..fmt(gains[k])..(available[k] and "" or "*")) or "—"
            end
            if not saved then note.Text="Không lưu được số liệu qua Hop"
            elseif missing>0 then note.Text="Kho tăng  •  — thiếu dữ liệu   * số đã lưu"
            else note.Text="Kho tăng trong lúc chạy  •  Cộng qua Hop" end
            for k,b in pairs(buttons) do
                local m=mode[k]
                local group=k=="Rare" and "Hiếm" or k=="Other" and "Khác" or nil
                b.mode.Text=group and (group.." · "..titles[m]) or titles[m]
                b.mode.TextColor3=m==2 and mint or m==1 and paper or muted
                b.tile.BackgroundColor3=m==2 and rgb(33,67,72) or m==1 and slate or rgb(33,42,57)
            end
        end
        local function tile(k,title,x,y,index)
            local h=index and 56 or 44
            local b=text(page,"Filter"..k,x,y,137,h,"",13,paper,slate)
            local label
            if index then
                text(b,"Name",10,3,62,26,title,15,colors[index])
                counts[k]=text(b,"Gained",68,3,61,26,"—",13,paper)
                counts[k].TextXAlignment=Enum.TextXAlignment.Right
                label=text(b,"Mode",10,28,117,23,"",12,mint)
            else
                label=text(b,"Mode",2,0,133,h,"",13,paper)
                label.TextXAlignment=Enum.TextXAlignment.Center
            end
            buttons[k]={tile=b,mode=label}
            connect(b.Activated,function()
                mode[k]=(mode[k]+1)%3
                if s then
                    if s.farmToken or s.token then stop() end
                    s.farmToken=nil
                end
                save()
                render()
            end)
        end
        for i,k in ipairs(names) do
            tile(k,k,12+145*((i-1)%2),29+62*math.floor((i-1)/2),i)
        end
        tile("Rare","Hiếm",12,153)
        tile("Other","Khác",157,153)
        local hint=text(page,"Action",10,198,286,20,"Chạm từng ô để đổi chế độ nhặt",12,muted)
        hint.TextXAlignment=Enum.TextXAlignment.Center
        local function switch()
            body.Visible=not mini and not showingTokens
            page.Visible=not mini and showingTokens
            tab.Visible=not mini
            tab.Text=showingTokens and "Về" or "Token"
            tab.TextColor3=showingTokens and ink or paper
            tab.BackgroundColor3=showingTokens and mint or slate
        end
        updatePage=switch
        connect(tab.Activated,function() showingTokens=not showingTokens; layout() end)
        switch()
        render()

        -- Chỉ dùng lượng tăng thực tế của số đếm mà game đồng bộ cho người chơi.
        -- Không suy diễn từ token biến mất, đi ngang qua, hoặc chi tiêu trong kho.
        local function readCount(container,k)
            if not container then return end
            for _,name in ipairs(itemNames[k]) do
                if name~=k then
                    local n=container:GetAttribute(name)
                    if type(n)=="number" then return n,container end
                    local entry=container:FindFirstChild(name)
                    if entry and (entry:IsA("IntValue") or entry:IsA("NumberValue")) then
                        return entry.Value,entry
                    end
                end
            end
        end
        local nextSample=0
        local wasRunning,offline=false,false
        local function updateInventory()
            local inv=me:FindFirstChild("Inventory")
            local dirty,refresh=false,offline
            for _,k in ipairs(names) do
                local n,origin=readCount(inv,k)
                if n==nil then n,origin=readCount(me,k) end
                local valid=type(n)=="number" and n>=0 and n<math.huge and n%1==0
                if valid and wasRunning and running and source[k]==origin and last[k]~=nil and n>last[k] then
                    gains[k]=gains[k]+n-last[k]
                    dirty=true
                end
                if available[k]~=valid then refresh=true end
                available[k]=valid
                last[k]=valid and n or nil
                source[k]=valid and origin or nil
            end
            wasRunning,offline=running,false
            if dirty then save() end
            if dirty or refresh then render() end
        end

        function F.sample(force)
            local now=os.clock()
            if not force and now<nextSample then return end
            nextSample=now+0.25
            local pass,why=pcall(updateInventory)
            if not pass then
                wasRunning,offline=false,true
                nextSample=now+5
                note.Text="Chưa đọc được kho • Sẽ thử lại"
                warn("[AutoSprout] Không đọc được kho",why)
            end
        end

        -- Tên phải khớp trọn vẹn. Blue Boost và Blue Extract không phải Blueberry.
        local learnt,ambiguous={},{}
        function F.identify(t,asset)
            local k=labels[norm(t:GetAttribute("TokenName"))] or labels[norm(t:GetAttribute("ItemName"))]
                or labels[norm(t.Name)] or labels[norm(t:GetAttribute("Type"))] or labels[norm(t:GetAttribute("Name"))]
            if not k then
                for _,field in ipairs({"TokenName","ItemName","Type","Name"}) do
                    local v=t:FindFirstChild(field)
                    if v and v:IsA("StringValue") then
                        k=labels[norm(v.Value)]
                        if k then break end
                    end
                end
            end
            if asset and k and not ambiguous[asset] then
                if learnt[asset] and learnt[asset]~=k then
                    learnt[asset]=nil
                    ambiguous[asset]=true
                else learnt[asset]=k end
            end
            if not k and asset then k=TOKEN_TEXTURES[asset] or learnt[asset] end
            if not k and t:GetAttribute("IsRare")==true then k="Rare" end
            return mode[k]~=nil and k or "Other"
        end
        function F.rank(k)
            local m=mode[k]
            if m==0 then return nil end
            if m==1 then return 1 end
            return k=="Rare" and 3 or 2
        end
        F.sample(true)
        connect(pause.Activated,function() F.sample(true) end)
        return F
    end)()
    layout()

    local loggedTokens = setmetatable({}, { __mode = "k" })
    local function getTokenTexture(token)
        local front = token:FindFirstChild("FrontDecal")
        if front and front:IsA("Decal") and front.Texture ~= "" then return front.Texture end
        local back = token:FindFirstChild("BackDecal")
        if back and back:IsA("Decal") and back.Texture ~= "" then return back.Texture end
        for _, desc in ipairs(token:GetDescendants()) do
            if (desc:IsA("Decal") or desc:IsA("Texture")) and desc.Texture ~= "" then return desc.Texture
            elseif (desc:IsA("ImageLabel") or desc:IsA("ImageButton")) and desc.Image ~= "" then return desc.Image end
        end
    end

    local function tokenPriority(t)
        if not t or not t.Parent then return end
        local tex=getTokenTexture(t)
        local asset=type(tex)=="string" and (tex:match("[?&]id=(%d+)") or tex:match("%d+")) or nil
        local key=fruit.identify(t,asset)
        if DEBUG_LOG_TOKENS and not loggedTokens[t] then
            loggedTokens[t]=true
            print("[TokenDebug]",t.Name,key,asset)
        end
        local raw=tostring(read(t,"TokenName") or read(t,"ItemName") or read(t,"Name") or read(t,"Type") or "")
        local name=(t.Name.." "..raw):lower():gsub("[%s_%-]+","")
        if SKIP_HONEY_TOKEN and (HONEY_TOKEN_IDS[asset] or (name:find("honey",1,true) and not name:find("honeysuckle",1,true))) then return end
        if SKIP_TREAT and (TREAT_TOKEN_IDS[asset] or (name:find("treat",1,true) and not name:find("startreat",1,true))) then return end
        return fruit.rank(key)
    end

    --==================================================
    -- AUTO CLAIM HIVE & SCAN SPROUT
    --==================================================
    local keys = {"Owner","OwnerId","OwnerUserId","ClaimedBy","Claimed","IsClaimed"}
    local blank = { [""]=true, ["0"]=true, ["nil"]=true, none=true, empty=true }
    local function state(h)
        local known,busy,other = false,false,false
        for _,key in ipairs(keys) do
            local v,ok = read(h,key)
            if ok then
                known = true
                if v==me or v==me.Name or tostring(v)==tostring(me.UserId) then return "mine" end
                if v==true then busy = true elseif v~=false and not blank[tostring(v):lower()] then other = true end
            end
        end
        return other and "other" or busy and "busy" or known and "free" or "unknown"
    end

    local tried,pending,sentAt,nextHive = {},nil,0,0
    local function hive(now)
        if now<nextHive then return end
        nextHive = now+0.5
        local f = workspace:FindFirstChild("Honeycombs")
        if not f then hiveLine.Text = "Thiếu Honeycombs"; return end
        local best,id
        for _,h in ipairs(f:GetChildren()) do
            local st = state(h)
            if st=="mine" then hiveLine.Text = "Tổ • "..h.Name; pending = nil; nextHive = now+3; return
            elseif st=="free" then
                local n = tonumber(read(h,"HiveId") or h.Name:match("%d+"))
                if n and n>0 and n%1==0 and not tried[n] and (not id or n<id) then best,id = h,n end
            end
        end
        if pending and (not pending.Parent or state(pending)=="other" or now-sentAt>=6) then pending = nil end
        local r = event("ClaimHive")
        if pending then
            if now-sentAt>=5 then hiveLine.Text = "Chưa xác nhận tổ "..pending.Name end
        elseif not r then hiveLine.Text = "Thiếu ClaimHive"
        elseif best then pending,tried[id],sentAt = best,true,now; hiveLine.Text = "Đã yêu cầu tổ "..id; r:FireServer(id)
        else hiveLine.Text = "Chưa thấy tổ trống có ID" end
    end

    local function pos(o)
        if o:IsA("BasePart") then return o.Position end
        if o:IsA("Model") then return o:GetPivot().Position end
    end

    local function inside(f,p)
        if not p then return false end
        local v = f.cf:PointToObjectSpace(p)
        return math.abs(v.X)<=f.size.X/2 and math.abs(v.Z)<=f.size.Z/2 and math.abs(v.Y)<=f.size.Y/2+12
    end

    local function scan()
        local zones = workspace:FindFirstChild("FlowerZones") or workspace:FindFirstChild("Fields")
        local h = workspace:FindFirstChild("Happenings")
        local plants = workspace:FindFirstChild("Sprouts") or (h and h:FindFirstChild("Sprouts"))
        if not zones or not plants then return nil,"Thiếu field hoặc Sprouts" end

        local fields,items,complete = {},{},true
        for _,z in ipairs(zones:GetChildren()) do
            local cf,size
            if z:IsA("BasePart") then cf,size = z.CFrame,z.Size
            elseif z:IsA("Model") then cf,size = z:GetBoundingBox() end
            if cf then table.insert(fields,{ name = z.Name, cf = cf, size = size }) end
        end
        if #fields==0 then return nil,"Chưa tải được field" end

        for _,o in ipairs(plants:GetChildren()) do
            local hp = tonumber(read(o,"Health") or read(o,"HP"))
            if read(o,"Popped")~=true and (not hp or hp>0) then
                local p = pos(o)
                local found = false
                for _,f in ipairs(fields) do
                    if inside(f,p) then
                        table.insert(items,{ uid = o, pos = p, field = f, source = read(o,"SproutId") })
                        found = true; break
                    end
                end
                if not found then complete = false end
            end
        end
        return { items = items, complete = complete }
    end

    --==================================================
    -- NOVA-STYLE SPROUT HOP STATE MACHINE
    -- IDLE_SCAN -> PRE_HOP -> HOPPING -> RECOVER_773
    --==================================================
    local map,serverEmpty,stamp = nil,false,-math.huge
    local hopState = "IDLE_SCAN"
    local waiting,retry,target = 0,0,nil
    local SEARCH_LIMIT = 12
    local LOCAL_LIMIT, V2_LIMIT = 20, 25
    local lookup, flight
    local lastHopNote = nil
    local here = game.JobId:lower()
    local failed,ready = {},true
    local visited = {}
    local friendServers = {}
    local refreshAt = 0
    local streak773 = 0
    local serverCache = {}

    -- Lịch sử chỉ áp dụng cho người chơi và place này, trong cùng phiên Roblox.
    -- JobId đã vào không hết hạn theo thời gian. Lỗi tạm thời được lưu riêng.
    local historyError
    local session = (function()
        local key = "AutoSprout_Hop_v351_"..tostring(TARGET_PLACE_ID).."_"..tostring(me.UserId)
        local state = {
            seen = {}, blocked = {}, page = {}, expires = 0, cursor = "",
            nextAt = 0, strikes = 0, limited = false
        }
        local function clock()
            return DateTime.now().UnixTimestampMillis / 1000
        end
        local function save()
            if historyError then return false end
            local ok,err = pcall(function() TS:SetTeleportSetting(key,state) end)
            if not ok then
                historyError = "Lỗi lưu lịch sử"
                warn("[Hop]",historyError,err)
            end
            return ok
        end
        local function open()
            if game.PlaceId~=TARGET_PLACE_ID then historyError="Sai PlaceId" return end
            if here=="" then historyError="Thiếu JobId" return end
            local ok,data = pcall(function() return TS:GetTeleportSetting(key) end)
            if not ok or (data~=nil and (type(data)~="table" or type(data.seen)~="table")) then
                historyError="Lỗi đọc lịch sử"
                return
            end
            if data then
                for k,default in pairs(state) do
                    if type(data[k])==type(default) then state[k]=data[k] end
                end
            end
            local now=clock()
            for id,t in pairs(state.blocked) do
                if type(t)~="number" or t<=now then state.blocked[id]=nil end
            end
            -- Giữ lại các JobId của bản trước nếu chúng vẫn còn trong phiên.
            local old=_G.__AutoSproutVisited
            if type(old)=="table" then
                for id,t in pairs(old) do
                    if type(id)=="string" and type(t)=="number" and t>os.time() then
                        state.seen[id:lower()]=true
                    end
                end
            end
            state.seen[here]=true
            visited=state.seen
            failed=state.blocked
            serverCache=state.page
            save()
        end
        open()
        return {state=state, now=clock, save=save}
    end)()

    ready = historyError==nil

    local enabled = ready
    local function label(str)
        hopBtn.Text = str
        hopBtn.TextColor3 = enabled and mint or muted
    end
    label(ready and "Tìm Sprout" or historyError or "Thiếu JobId")

    -- Mỗi lượt tìm có một mã riêng. Kết quả cũ không được phép gửi lệnh chuyển.
    local function cancelLookup()
        local job = lookup
        lookup = nil
        -- Đọc nốt phản hồi nếu yêu cầu đã gửi, để không mất thời hạn Retry-After.
        if job and not job.receiving and job.thread and coroutine.status(job.thread) == "suspended" then
            pcall(task.cancel, job.thread)
        end
    end

    local function current(job)
        return lookup == job and job.version == version and isCurrent() and running and enabled
            and os.clock() < job.deadline
    end

    releaseWork = function()
        running = false
        version = version + 1
        cancelLookup()
        flight,target,waiting = nil,nil,0
    end
    connect(pause.Activated,cancelLookup)

    connect(hopBtn.Activated,function()
        if not ready or waiting > 0 then return end
        cancelLookup()
        enabled = not enabled
        since, lastHopNote = nil, nil
        version = version + 1
        if hopState ~= "RECOVER_773" then retry = 0 end
        -- Thao tác trên nút không thay đổi hạn chờ API của cả phiên.
        label(enabled and "Tìm Sprout" or "Hop tắt")
    end)

    local function foundSprout()
        cancelLookup()
        since = nil
        if not flight and hopState ~= "RECOVER_773" then hopState = "IDLE_SCAN" end
        if enabled then
            enabled = AUTO_NEXT
            label("Đã thấy Sprout")
        end
    end

    local function isFull(result,msg)
        if result==Enum.TeleportResult.GameFull then return true end
        if result and result~=Enum.TeleportResult.Failure then return false end
        local t = tostring(msg):lower()
        return t:find("gamefull",1,true) or t:find("full",1,true) or t:find("đầy",1,true)
    end

    local function isRestricted773(result,msg)
        local r = tostring(result or ""):lower()
        local t = tostring(msg or ""):lower()
        return r:find("773",1,true)~=nil or t:find("773",1,true)~=nil
            or r:find("flooded",1,true)~=nil or r:find("unauthorized",1,true)~=nil
            or t:find("restricted",1,true)~=nil or t:find("flooded",1,true)~=nil
    end

    local function failHop(msg,result)
        if not flight or not isCurrent() then return end
        local now = os.clock()
        local full = isFull(result,msg)
        local restricted = not full and isRestricted773(result,msg)
        if target then
            failed[target] = session.now() + (full and FULL_SKIP or (restricted and TELEPORT_773_SKIP or 60))
            session.save()
        end
        flight, target, waiting = nil, nil, 0
        hopState = "IDLE_SCAN"
        if restricted then
            streak773 = streak773 + 1
            local delay = math.min(RECOVER_773_MAX, RECOVER_773_BASE + (streak773 - 1) * 8)
            retry = now + delay
            hopState = "RECOVER_773"
            lastHopNote = "Hạn chế"
        else
            streak773 = 0
            retry = now + (full and FULL_WAIT or 5)
            lastHopNote = full and "Server đầy" or "Thử lại"
        end
        label(full and "Đầy • Đổi server" or lastHopNote.." • "..math.ceil(retry-now).."s")
        warn("[Hop]",result or "",msg)
    end

    -- Chỉ tính thời gian chuyển sau khi đã có đích. Lỗi đến muộn của lượt cũ bị bỏ qua.
    local function beginFlight(id,limit)
        local ticket = {}
        flight, target, waiting = ticket, id, os.clock() + limit
        hopState, lastHopNote = "HOPPING", nil
        label("Đang chuyển…")
        task.delay(limit, function()
            if isCurrent() and flight == ticket and waiting > 0 then
                failHop("Quá thời gian chờ chuyển server")
            end
        end)
        return ticket
    end

    if bus then
        connect(bus.OnClientEvent,function(kind,a,b)
            if kind=="map" then
                map,serverEmpty,stamp = a,b,os.clock()
                if map and #map.items>0 then foundSprout() end
            elseif kind=="result" and flight then
                flight,target,waiting = nil,nil,0
                retry = os.clock() + (tonumber(b) or (a=="full" and FULL_WAIT or HOP_COOLDOWN))
                hopState = "IDLE_SCAN"
                local status = { none="Chưa có đích", failed="Thử server khác", cooldown="Đang chờ", full="Đầy • Đổi server" }
                lastHopNote = status[a] or tostring(a)
                if enabled then label(lastHopNote) end
            end
        end)
    else
        connect(TS.TeleportInitFailed,function(p,result,msg,place,opts)
            if p~=me or place~=game.PlaceId or not flight or not target then return end
            local id = opts and opts.ServerInstanceId
            if id and id~="" and id:lower()~=target then return end
            failHop(msg,result)
        end)
        -- Ưu tiên lý do cụ thể do TeleportInitFailed gửi trước khi xử lý lỗi chung.
        connect(me.OnTeleport,function(state,place)
            local ticket = flight
            if not ticket or place~=game.PlaceId or state~=Enum.TeleportState.Failed then return end
            task.delay(0.25,function()
                if isCurrent() and flight==ticket then failHop("Không thể bắt đầu chuyển server") end
            end)
        end)
    end

    local function refreshFriendServers(job)
        if not BLOCK_FRIEND_SERVERS or os.clock()<refreshAt then return true end
        local ok,res = pcall(function() return me:GetFriendsInUniverseAsync() end)
        if not current(job) then return false end
        if not ok or type(res)~="table" then return false end
        local nextMap = {}
        for _,row in ipairs(res) do
            if tonumber(row.PlaceId)==game.PlaceId and type(row.GameId)=="string" and row.GameId~="" then
                nextMap[row.GameId:lower()] = true
            end
        end
        friendServers = nextMap
        refreshAt = os.clock() + 15
        return true
    end

    local function getRequester()
        if type(request)=="function" then return request end
        if http and type(http.request)=="function" then return http.request end
        if syn and type(syn.request)=="function" then return syn.request end
        if fluxus and type(fluxus.request)=="function" then return fluxus.request end
    end

    -- Chỉ chọn JobId cụ thể. Không dùng ghép trận ngẫu nhiên khi hết đích.
    local function eligible(id)
        if type(id)~="string" or id=="" then return end
        local key = id:lower()
        if key==here or visited[key] or (BLOCK_FRIEND_SERVERS and friendServers[key]) then return end
        if (failed[key] or 0)>session.now() then return end
        return key
    end

    local function pickUnvisited(list)
        local picked,n = nil,0
        for _,id in ipairs(list) do
            local candidate = eligible(id)
            if candidate then
                n=n+1
                if math.random(n)==1 then picked=candidate end
            end
        end
        return picked
    end

    local function cachedDestination()
        -- Khi bị giới hạn chỉ dùng lại danh sách tối đa 5 phút tuổi, vẫn lọc từng JobId.
        local state,now=session.state,session.now()
        local recent=state.expires>0 and now-state.expires+SERVER_CACHE_TTL<300
        if state.expires>now or (state.limited and now<state.nextAt and recent) then
            local dest=pickUnvisited(serverCache)
            if dest then return dest end
        end
        return pickUnvisited(EXTRA)
    end

    -- Retry-After có thể là số giây hoặc ngày giờ GMT. Tên header không phân biệt hoa thường.
    local function retrySeconds(headers,now)
        local delay = 0
        for name,raw in pairs(type(headers)=="table" and headers or {}) do
            local k=tostring(name):lower()
            if k=="retry-after" or k=="x-ratelimit-reset" then
                local value=tostring(type(raw)=="table" and raw[1] or raw)
                local seconds=tonumber(value)
                if not seconds and k=="retry-after" then
                    local d,m,y,h,i,s=value:match("(%d%d?)%s+(%a%a%a)%s+(%d%d%d%d)%s+(%d%d):(%d%d):(%d%d)%s+GMT")
                    local months={Jan=1,Feb=2,Mar=3,Apr=4,May=5,Jun=6,Jul=7,Aug=8,Sep=9,Oct=10,Nov=11,Dec=12}
                    if d and months[m] then
                        local ok,t=pcall(function()
                            return DateTime.fromUniversalTime(tonumber(y),months[m],tonumber(d),
                                tonumber(h),tonumber(i),tonumber(s),0).UnixTimestamp
                        end)
                        if ok and type(t)=="number" then seconds=t-now end
                    end
                end
                if seconds and seconds>=0 and seconds<math.huge then
                    delay=math.max(delay,math.ceil(seconds))
                end
            end
        end
        return delay
    end

    local function fetchPage(job)
        local state = session.state
        local now = session.now()
        if now<state.nextAt then
            return state.limited and "HTTP 429" or "Chờ API"
        end
        local req=getRequester()
        if not req then return "Thiếu nguồn server" end
        local cursor=state.cursor
        local url=string.format(
            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&excludeFullGames=true&limit=100%s",
            TARGET_PLACE_ID,
            cursor~="" and ("&cursor="..HttpService:UrlEncode(cursor)) or ""
        )

        -- Ghi thời điểm trước khi gửi. Bật lại Hop không xóa thời gian chờ.
        state.nextAt=now+HTTP_GAP
        if not session.save() then return historyError end
        job.receiving=true
        local ok,res=pcall(function() return req({Url=url,Method="GET"}) end)
        job.receiving=false
        if not isCurrent() then return end
        now=session.now()
        local response=ok and type(res)=="table" and res or {}
        local status=tonumber(response.StatusCode or response.Status)
        local headers=response.Headers or response.headers
        local errorText = (not ok or type(res)=="string") and tostring(res) or tostring(response.Status or "")
        if status==429 or (not status and errorText:match("%f[%d]429%f[%D]")) then
            state.strikes=math.min(state.strikes+1,5)
            local wait=retrySeconds(headers,now)
            if wait<=0 then wait=math.min(300,30*2^(state.strikes-1)) end
            state.nextAt=math.max(state.nextAt,now+wait+1)
            state.limited=true
            session.save()
            return "HTTP 429"
        end
        -- Một lượt tìm đã hủy chỉ được cập nhật hạn 429, không được chọn đích.
        if not current(job) then return end
        state.limited=false
        local function stopPage(reason,delay)
            state.nextAt=math.max(state.nextAt,now+delay)
            session.save()
            return reason
        end
        if status and (status<200 or status>=300) then
            if status==400 and cursor~="" then state.cursor="" end
            return stopPage("HTTP "..tostring(status), math.max(30,retrySeconds(headers,now)))
        end
        if type(response.Body)~="string" then return stopPage("Lỗi tải danh sách",30) end
        local valid,body=pcall(function() return HttpService:JSONDecode(response.Body) end)
        if not valid or type(body)~="table" or type(body.data)~="table" then
            return stopPage("Danh sách không hợp lệ",30)
        end

        local page,unique={},{}
        for _,row in ipairs(body.data) do
            if type(row)=="table" and type(row.id)=="string" and row.id~="" then
                local id=row.id:lower()
                local players,capacity=tonumber(row.playing),tonumber(row.maxPlayers)
                if players and capacity and players>=3 and players<capacity
                    and not unique[id] and id~=here and not visited[id] then
                    unique[id]=true
                    table.insert(page,id)
                end
            end
        end
        local nextCursor=type(body.nextPageCursor)=="string" and body.nextPageCursor or ""
        state.cursor=nextCursor~=cursor and nextCursor or ""
        state.strikes=0
        serverCache=page
        state.page=page
        state.expires=now+SERVER_CACHE_TTL
        if type(headers)=="table" then
            for k,value in pairs(headers) do
                if tostring(k):lower()=="x-ratelimit-remaining" and tonumber(value)==0 then
                    state.nextAt=math.max(state.nextAt,now+math.max(HTTP_GAP,retrySeconds(headers,now))+1)
                end
            end
        end
        session.save()
        if #page==0 and state.cursor~="" then return "Chờ trang kế" end
    end

    local function choose(job)
        if historyError then return nil,0,0,historyError end
        if not refreshFriendServers(job) then return nil,0,0,"Chờ danh sách bạn bè" end
        if not current(job) then return end
        local dest = cachedDestination()
        local note
        if not dest then
            -- Tối đa một trang mỗi lượt tìm. Giữ con trỏ để không đọc lại trang đầu.
            note=fetchPage(job)
            if not current(job) then return end
            dest=cachedDestination()
        end
        local blocked=0
        for _,id in ipairs(serverCache) do if friendServers[id] then blocked=blocked+1 end end
        return dest,#serverCache,blocked,note
    end

    local function waitForLookup(note,delay)
        cancelLookup()
        hopState, lastHopNote = "IDLE_SCAN", note
        retry = os.clock() + delay
        label(note.." • "..delay.."s")
    end

    -- Việc tải danh sách có thể phải chờ mạng. Vòng chính vẫn quét Sprout trong lúc chờ.
    local function startLookup()
        local job = {version=version, deadline=os.clock()+SEARCH_LIMIT}
        lookup, hopState = job, "FINDING"
        label("Tìm server…")
        job.thread = task.defer(function()
            if not current(job) then return end
            local ok,dest,count,blocked,issue = pcall(choose,job)
            if not current(job) then return end
            if not ok then
                warn("[Hop] Lỗi tìm server",dest)
                job.issue = "Lỗi tìm server"
            else
                job.dest,job.count,job.blocked,job.issue = dest,count,blocked,issue
            end
            job.done = true
        end)
    end

    local function sendHop(dest)
        stop()
        watered = nil
        local v = version
        local ticket = beginFlight(dest,bus and V2_LIMIT or LOCAL_LIMIT)
        task.defer(function()
            if flight~=ticket or not isCurrent() then return end
            if v~=version or not running or not enabled or s or not me.Character
                or not lastHum or lastHum.Parent~=me.Character or lastHum.Health<=0 then
                flight,target,waiting,since = nil,nil,0,nil
                hopState = "IDLE_SCAN"
                return
            end
            fruit.sample(true)
            local ok,err = pcall(function()
                if bus then
                    bus:FireServer("empty")
                elseif flight==ticket and isCurrent() and running and enabled and v==version then
                    TS:TeleportToPlaceInstance(game.PlaceId,dest,me)
                end
            end)
            -- Không gắn mã 773 cho mọi lỗi. Phân loại theo phản hồi thật của Roblox.
            if not ok and isCurrent() and flight==ticket then failHop(err) end
        end)
    end

    local function tryHop(now)
        if historyError then
            cancelLookup()
            enabled,ready = false,false
            label(historyError)
            return
        end
        if not enabled or s or not map or not map.complete or #map.items>0 then
            cancelLookup()
            since = nil
            return
        end
        if waiting>0 then return end
        since = since or now
        if now-since<EMPTY_WAIT then
            label("Chờ "..math.ceil(EMPTY_WAIT-now+since).."s")
            return
        end
        if now<retry then
            label((lastHopNote or "Chờ hop").." • "..math.ceil(retry-now).."s")
            return
        end
        if bus then
            if not serverEmpty then label("Chờ Server V2") return end
            sendHop(nil)
            return
        end

        local job = lookup
        if job and job.version~=version then cancelLookup() job = nil end
        if not job then
            local remaining=session.state.nextAt-session.now()
            if remaining>0 and not cachedDestination() then
                local note = session.state.limited and "HTTP 429" or "Chờ API"
                label(note.." • "..math.ceil(remaining).."s")
                return
            end
            startLookup()
            return
        end
        if now>=job.deadline then
            waitForLookup("Tìm quá hạn",5)
            return
        end
        if not job.done then
            label("Tìm server • "..math.ceil(job.deadline-now).."s")
            return
        end

        lookup = nil
        local dest = eligible(job.dest)
        if not dest then
            local remaining=math.ceil(session.state.nextAt-session.now())
            local delay=remaining>0 and remaining or HTTP_GAP
            local note=job.issue or "Chưa có đích"
            if session.state.limited and remaining>0 then note="HTTP 429" end
            waitForLookup(note,delay)
            return
        end
        -- Xác nhận map và nhân vật lần cuối ngay trước khi chuyển.
        local fresh = scan()
        if fresh and #fresh.items>0 then return foundSprout() end
        if not fresh or not fresh.complete or s then since=nil return end
        if not me.Character or lastHum.Parent~=me.Character or lastHum.Health<=0 then return end
        if not session.save() then label(historyError) return end
        sendHop(dest)
    end

    --==================================================
    -- TRAVEL, LOOT & FARM
    --==================================================
    local function nearSprout(root,item)
        local d = item.pos-root.Position
        return inside(item.field,root.Position) and Vector3.new(d.X,0,d.Z).Magnitude<=REACH
    end

    local function travel(root)
        if tween and tween.PlaybackState==Enum.PlaybackState.Playing then return end
        local f = s.item.field
        local c, sp, p = f.cf.Position, s.item.pos, root.Position
        local dir = Vector3.new(c.X-sp.X,0,c.Z-sp.Z)
        dir = dir.Magnitude>0.1 and dir.Unit or Vector3.xAxis
        local stand = clampToField(f, Vector3.new(sp.X,c.Y+4,sp.Z) + dir*STAND_DIST, 4)
        local top = c.Y + f.size.Y/2 + FLY_HEIGHT
        local flat = Vector3.new(stand.X-p.X,0,stand.Z-p.Z).Magnitude
        local goal = flat<=3 and stand or (p.Y<top-2 and Vector3.new(p.X,top,p.Z) or Vector3.new(stand.X,p.Y,stand.Z))
        tweenTo(root, goal)
    end

    local function tokens()
        local f = workspace:FindFirstChild("Collectibles") or workspace:FindFirstChild("Tokens")
        return f and f:GetChildren() or {}, f
    end

    -- Cùng mức thì đi hết mục tiêu đang theo. Đổi ngay khi có mức cao hơn.
    local function chooseDrop(root,now,afterPop,locked)
        local list,folder=tokens()
        local best,goal,rank,dist=nil,nil,0,math.huge
        local item=s.item
        for _,t in ipairs(list) do
            if not s.skip[t] then
                local p=pos(t)
                local allow=p and inside(item.field,p) and (p-item.pos).Magnitude<=MAX_LOOT_DIST
                if allow and afterPop then
                    s.seen[t]=s.seen[t] or now
                    local dt=s.seen[t]-s.popped
                    local id=read(t,"SourceSproutId") or read(t,"SproutId")
                    allow=dt>=-0.5 and dt<=DROP_WINDOW
                        and (id==nil or item.source==nil or tostring(id)==tostring(item.source))
                end
                if allow then
                    local priority=tokenPriority(t)
                    if priority then
                        local target=clampToField(item.field,p,2)
                        local d=target-root.Position
                        if d.X*d.X+d.Z*d.Z<=4 and math.abs(d.Y)<=6 then
                            s.skip[t]=true
                        elseif priority>rank or (priority==rank and (t==locked or (best~=locked and d.Magnitude<dist))) then
                            best,goal,rank,dist=t,target,priority,d.Magnitude
                        end
                    end
                end
            end
        end
        return best,goal,folder
    end

    local function loot(root,now)
        local best,goal,folder=chooseDrop(root,now,true,s.token)
        taskLine.Text = folder and "Sprout đã vỡ • Nhặt token" or "Thiếu thư mục token"
        local elapsed = now-s.popped
        if elapsed>=LOOT_LIMIT or (not best and elapsed>=DROP_WINDOW) then
            stop(); s = nil
            if HOP_AFTER_POP and ready then enabled = true; since = nil; hopState = "IDLE_SCAN"; label("Tìm Sprout") end
        elseif best then
            if s.token~=best then cancelTween(); s.token,s.started = best,now
            elseif now-s.started>=3 then s.skip[best]=true; stop(); return end
            walk(s.hum,goal)
        elseif s.token then
            stop()
        end
    end


    local function circle(root,now)
        local f, sp = s.item.field, s.item.pos
        if not s.angle then s.angle, s.stepAt = math.atan2(root.Position.Z-sp.Z, root.Position.X-sp.X), 0 end
        local reached = s.goal and Vector3.new(s.goal.X-root.Position.X,0,s.goal.Z-root.Position.Z).Magnitude<=3
        if not s.goal or reached or now-s.stepAt>=1.5 then
            s.angle += math.pi/4
            s.goal = clampToField(f, Vector3.new(sp.X+math.cos(s.angle)*FARM_RADIUS, root.Position.Y, sp.Z+math.sin(s.angle)*FARM_RADIUS), 2)
            s.stepAt = now
        end
        walk(s.hum, s.goal, FARM_SPEED)
    end

    local function farmMove(root,now)
        if s.farmToken and now-s.tokenAt>=3 then
            s.skip[s.farmToken]=true
            s.farmToken=nil
        end
        -- Giới hạn tần suất quét khi đã có đích đi bộ.
        if s.farmToken and s.farmToken.Parent and now<(s.pickAgain or 0) then return end
        local best,goal=chooseDrop(root,now,false,s.farmToken)
        if best~=s.farmToken then s.farmToken,s.tokenAt=best,now end
        s.pickAgain=now+0.12
        if goal then s.goal=nil; walk(s.hum,goal,LOOT_SPEED) else circle(root,now) end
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
            cancelLookup()
            lastHum,s,watered,since = hum,nil,nil,nil
            if not root or not hum or hum.Health<=0 then taskLine.Text = "Chờ hồi sinh…"; return end
        end

        if waiting > 0 then
            if now >= waiting then
                failHop("Quá thời gian chờ")
            else
                stop()
                taskLine.Text = "Đang chuyển server… "..math.ceil(waiting-now).."s"
                return
            end
        end

        hive(now)

        local issue
        if not bus then map,issue = scan(); stamp = now end
        if not map or now-stamp>3 then
            cancelLookup()
            since = nil
            info.Text = bus and "Server V2" or "Local"
            taskLine.Text = issue or "Chờ dữ liệu từ V2"
            return stop()
        end

        info.Text = (bus and "Server V2" or "Local").."   •   "..#map.items.." Sprout"
        if #map.items>0 then foundSprout() end
        if watered and not inside(watered.field,root.Position) then watered = nil end

        if s and s.popped then
            if inside(s.item.field,root.Position) then return loot(root,now) end
            stop(); s = nil
        end

        local best,score,found
        for _,item in ipairs(map.items) do
            if s and s.item.uid==item.uid then found = item end
            local d = inside(item.field,root.Position) and 0 or (item.pos-root.Position).Magnitude
            if not score or d<score then best,score = item,d end
        end

        if s and not found then
            stop()
            if not map.complete then taskLine.Text = "Chưa rõ vị trí Sprout"; return end
            if s.seen and inside(s.item.field,root.Position) then s.popped = now; return loot(root,now) end
            s = nil
        end

        if not s then
            if not best then
                taskLine.Text = map.complete and "Đang chờ Sprout" or "Sprout ngoài vùng field"
                tryHop(now)
                return
            end
            s = { item = best, hum = hum }
        elseif found then
            s.item = found
        end

        local f = s.item.field
        local close = nearSprout(root,s.item) or (s.farming and inside(f,root.Position))
        if not close then
            if walker then stop() end
            s.farming,s.angle,s.goal = false,nil,nil
            taskLine.Text = "Đang bay • "..f.name
            return travel(root)
        end

        s.farming = true
        cancelTween()

        if not watered or watered.uid~=s.item.uid then
            local r = event("PlayerActivesCommand")
            if not r then taskLine.Text = "Thiếu PlayerActivesCommand"; return end
            taskLine.Text = "Đặt vòi • "..f.name
            r:FireServer({ Name = "Sprinkler Builder" })
            watered = { uid = s.item.uid, field = f }
            s.ready = now+SPRAY_WAIT
        end

        if not s.seen then
            s.seen,s.skip,s.nextFarm = {},{},now
            for _,t in ipairs(tokens()) do s.seen[t] = -math.huge end
        end
        for _,t in ipairs(tokens()) do s.seen[t] = s.seen[t] or now end

        if now>=(s.ready or 0) and now>=s.nextFarm then
            local r = event("ToolCollect")
            if not r then taskLine.Text = "Thiếu ToolCollect"; return end
            taskLine.Text = "Farm • "..f.name
            r:FireServer()
            s.nextFarm = now+FARM_DELAY
        end

        if now>=(s.ready or 0) then farmMove(root,now) end
    end

    while isCurrent() do
        fruit.sample(false)
        if running then
            local ok,err = pcall(tickClient)
            if not ok then
                stop(); running = false; rememberRun(); showRun()
                taskLine.Text = "Lỗi • "..tostring(err)
                warn("[AutoSprout]", err)
            end
        end
        if s and s.popped then task.wait(0.075)
        elseif s and s.farming then task.wait(0.05)
        else task.wait(0.15) end
    end
end

-- Dọn cả khi lỗi xảy ra trong lúc khởi tạo, trước khi vào vòng điều khiển.
local success,reason = xpcall(runClient,debug.traceback)
if not success then
    warn("[AutoSprout] Lỗi khởi động",reason)
    shutdown(true)
elseif not isCurrent() then
    shutdown(true)
end
