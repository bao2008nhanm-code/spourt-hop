--[[
	Atlas-style control panel + config-driven farm loop
	Dùng cho GAME CỦA BẠN trong Roblox Studio.

	Cách dùng:
	1. Đặt file này thành LocalScript trong StarterPlayer > StarterPlayerScripts
	2. Chỉnh bảng Hooks bên dưới cho khớp với game của bạn
	3. Nhấn RightShift để ẩn/hiện giao diện
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

--------------------------------------------------------------------
-- CONFIG (cấu trúc theo file JSON của bạn, rút gọn)
--------------------------------------------------------------------
local Config = {
	autofarm = {
		enabled = false,
		field = "Pine Tree Forest",
		pattern = "CornerXSnake",
		collectTokens = true,
		tokenRadius = 40,
		fieldInterval = 10,
		autodig = true,
		digInterval = 100,     -- mili giây giữa mỗi lần dig
		field2 = "None",       -- Field 2 (chỉ dùng khi bật Farm Multiple Fields)
		field3 = "None",       -- Field 3
		farmMultiple = false,  -- Farm Multiple Fields: xoay Field 1 -> 2 -> 3 theo fieldInterval
		autosprinkler = true,
		sprinklerpos = "Top",
		sprinklerType = "Basic", -- Basic/Supreme Saturator = 1 điểm, Silver Soakers = 2, Golden Gushers = 3, Diamond Drenchers = 4
		sprinklerJump = true,    -- nhảy khi đặt sprinkler
		sprinklerDuration = 600, -- giây trước khi đặt lại sprinkler
		flowerRouting = false,  -- Flower Health Routing: ưu tiên điểm có nhiều hoa còn phấn
		flowerRadius = 30,      -- Flower Health Radius (studs, 10-60)
		-- true = được phép farm field đó
		allowedFields = {
			["Pine Tree Forest"] = true,
			["Sunflower Field"] = false,
			["Dandelion Field"] = false,
			["Mushroom Field"] = false,
			["Blue Flower Field"] = false,
			["Clover Field"] = false,
			["Spider Field"] = false,
			["Strawberry Field"] = false,
			["Bamboo Field"] = false,
			["Pineapple Patch"] = false,
			["Stump Field"] = false,
			["Cactus Field"] = false,
			["Pumpkin Patch"] = false,
			["Rose Field"] = false,
			["Mountain Top Field"] = false,
			["Coconut Field"] = false,
			["Pepper Patch"] = false,
		},
	},
	convert = {
		enabled = true,
		convertAt = 100,       -- % túi đầy thì convert
		instantConvert = false, -- dùng Micro Converter, không cần về hive
		waitBeforeConverting = true,
		timeToWait = 1,        -- giây chờ trước khi convert
		convertTimeout = 60,   -- giây tối đa chờ pollen về 0
		useBalloon = true,
		balloonAt = 50,        -- % balloon thì đi convert balloon
	},
	autoquest = {
		enabled = false,
		feedbees = true,
		pollen = true,
		mobs = false,
	},
	planters = {
		enabled = false,
		harvestAt = 100,
	},
	vars = {
		movement = "Tween",    -- "Tween" hoặc "Walk"
		tweenspeed = 8,
		walkspeed = 16,
	},
	-- Auto Progression: route theo định dạng bạn gửi
	-- "Bees" trong một mục Codes = số ong tối thiểu để dùng code đó
	progression = {
		enabled = false,
		route = {
			{ Type = "Codes", Data = { "38217", "BeesBuzz123", "BopMaster", "Connoisseur", "Crawlers", "777", "Nectar", "Roof", "Wax" } },
			{ Type = "Codes", Data = "ClubBean", Bees = 15 },
			{ Type = "Codes", Data = "ThreeBeeVee", Bees = 35 },
			{ Type = "Field", Data = { "Dandelion Field", "Bamboo Field", "Pineapple Patch", "Pine Tree Forest" } },
			{ Type = "Event Bee", Data = { "Tabby", "Festive", "Gummy", "Vicious", "Puppy" } },
			{
				Type = "Purchase",
				Craft = true,
				Data = {
					"Backpack", "Magnet", "Canister", "Vacuum", "Belt Pocket", "Compressor", "Super-Scooper",
					"Helmet", "Port-O-Hive", "Electro-Magnet", "Honey Dipper", "Propeller Hat", "Looker Guard",
					"Brave Guard", "Hiking Boots", "Belt Bag", "Bubble Wand", "Basic Sprinkler", "PlasticPlanter",
					"Beekeeper's Mask", "Beekeeper's Boots", "Mondo Belt Bag", "Blue Port-O-Hive", "Silver Soakers",
					"Elite Blue Guard", "Elite Red Guard", "CandyPlanter", "Glider", "Porcelain Dipper",
					"Porcelain Port-O-Hive", "Blue ClayPlanter", "Red ClayPlanter", "Bubble Mask", "Cobalt Guard",
					"Golden Gushers", "TackyPlanter", "Diamond Mask", "Honeycomb Belt", "Crimson Guard",
					"Diamond Drenchers", "Coconut Canister", "PesticidePlanter", "The Supreme Saturator",
					"Gummy Boots", "PetalPlanter",
				},
			},
			{ Type = "Bees", Data = 26 },
		},
	},
}

Config.hive = {
	autoclaim = true,
	slot = 4,          -- slot hive ưu tiên (1-6)
	tryOtherSlots = true, -- nếu slot đó có người rồi thì thử slot khác
}

Config.debug = {
	stopEverything = false, -- true = dừng autofarm, auto dig và progression
}

local Options = {
	field = {
		"Pine Tree Forest", "Sunflower Field", "Dandelion Field", "Mushroom Field", "Blue Flower Field",
		"Clover Field", "Spider Field", "Strawberry Field", "Bamboo Field", "Pineapple Patch",
		"Stump Field", "Cactus Field", "Pumpkin Patch", "Rose Field", "Mountain Top Field",
		"Coconut Field", "Pepper Patch",
	},
	pattern = { "CornerXSnake", "Spiral", "Snake", "Circle" },
	movement = { "Tween", "Walk" },
	sprinklerType = { "Basic", "Supreme Saturator", "Silver Soakers", "Golden Gushers", "Diamond Drenchers" },
	sprinklerpos = {
		"Center", "Top", "Bottom", "Left", "Right",
		"Top Left", "Top Right", "Bottom Left", "Bottom Right",
	},
}

--------------------------------------------------------------------
-- HOOKS: nối vào game của bạn ở đây
--------------------------------------------------------------------
local Hooks = {}

-- Trả về (pollen hiện tại, sức chứa)
function Hooks.getPollen()
	return player:GetAttribute("Pollen") or 0, player:GetAttribute("Capacity") or 100
end

-- Trả về Part đại diện cho field
function Hooks.getFieldPart(name)
	local fields = workspace:FindFirstChild("Fields")
	return fields and fields:FindFirstChild(name)
end

-- Trả về danh sách token/collectible đang có trong map
function Hooks.getCollectibles()
	local folder = workspace:FindFirstChild("Collectibles")
	return folder and folder:GetChildren() or {}
end

-- Gọi khi cần convert (ví dụ fire RemoteEvent của game bạn)
function Hooks.convert()
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("ConvertPollen")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer()
	end
end

-- Hành động nông nhẹ trên field (ví dụ click tool)
function Hooks.collectAction()
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("CollectPollen")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer()
	end
end

-- Trả về danh sách hoa (workspace.Flowers). Đổi nếu game bạn lưu hoa ở chỗ khác
function Hooks.getFlowers()
	local folder = workspace:FindFirstChild("Flowers")
	return folder and folder:GetChildren() or {}
end

-- Hoa còn phấn không? Mặc định đọc Attribute "Pollen" hoặc "Health" (> 0 là còn).
-- Nếu hoa không có attribute nào thì coi như còn phấn.
function Hooks.flowerHasPollen(flower)
	local value = flower:GetAttribute("Pollen") or flower:GetAttribute("Health")
	if value == nil then return true end
	return value > 0
end

-- Vị trí hive của người chơi (Vector3). Đổi cho khớp cách game bạn lưu hive
function Hooks.getHivePosition()
	local hives = workspace:FindFirstChild("Hives")
	local hive = hives and hives:FindFirstChild(player.Name)
	return hive and hive:GetPivot().Position or nil
end

-- Convert ngay tại chỗ (kiểu Micro Converter), không cần về hive
function Hooks.instantConvert()
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("InstantConvert")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer()
	end
end

-- % balloon hiện tại (0-100)
function Hooks.getBalloonPercent()
	return player:GetAttribute("BalloonPercent") or 0
end

function Hooks.convertBalloon()
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("ConvertBalloon")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer()
	end
end

-- Đặt sprinkler: gọi Events.PlayerActivesCommand với Name = "Sprinkler Builder"
-- (remote này không nhận vị trí, nên nhân vật phải đứng đúng chỗ trước khi gọi;
-- vòng autofarm đã moveTo(target) trước khi gọi hàm này)
function Hooks.placeSprinkler(position)
	local events = game:GetService("ReplicatedStorage"):FindFirstChild("Events")
	local remote = events and events:FindFirstChild("PlayerActivesCommand")
	if remote and remote:IsA("RemoteEvent") then
		local args = {
			[1] = {
				["Name"] = "Sprinkler Builder"
			}
		}
		remote:FireServer(unpack(args))
	end
end

-- Số ong hiện có
function Hooks.getBeeCount()
	return player:GetAttribute("BeeCount") or 0
end

-- Đã sở hữu item chưa (mặc định: có Value trong player.Inventory)
function Hooks.hasItem(name)
	local inv = player:FindFirstChild("Inventory")
	return inv ~= nil and inv:FindFirstChild(name) ~= nil
end

-- Mua item. Trả về true nếu mua thành công
function Hooks.purchase(name)
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("PurchaseItem")
	if remote and remote:IsA("RemoteFunction") then
		local ok, result = pcall(remote.InvokeServer, remote, name)
		return ok and result == true
	end
	return false
end

-- Craft item (dùng khi mua không được và route có Craft = true)
function Hooks.craft(name)
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("CraftItem")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(name)
	end
end

function Hooks.redeemCode(code)
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("RedeemCode")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(code)
	end
end

function Hooks.claimEventBee(name)
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("ClaimEventBee")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(name)
	end
end

-- Claim hive theo số slot (remote lấy từ bạn gửi: Events.ClaimHive)
function Hooks.claimHive(slot)
	local events = game:GetService("ReplicatedStorage"):FindFirstChild("Events")
	local remote = events and events:FindFirstChild("ClaimHive")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(slot)
	end
end

-- Đã có hive chưa (dựa trên getHivePosition, đổi nếu game bạn lưu khác)
function Hooks.hasHive()
	return Hooks.getHivePosition() ~= nil
end

-- Trạng thái progression (dùng ở UI và vòng lặp phía dưới)
local Progress = { done = {}, fieldIndex = 0, lastRotate = 0 }
local progressLabel

local function asList(data)
	if type(data) == "table" then return data end
	return { data }
end

local function setStatus(text)
	if progressLabel then progressLabel.Text = "Status: " .. text end
end

--------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------
local function getPath(path)
	local node = Config
	for key in string.gmatch(path, "[^%.]+") do
		node = node[key]
	end
	return node
end

local function setPath(path, value)
	local keys = {}
	for key in string.gmatch(path, "[^%.]+") do
		table.insert(keys, key)
	end
	local node = Config
	for i = 1, #keys - 1 do
		node = node[keys[i]]
	end
	node[keys[#keys]] = value
end

local function getRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid")
end

local function moveTo(position)
	local root, humanoid = getRoot()
	if not root or not humanoid then return end
	if Config.vars.movement == "Walk" then
		humanoid:MoveTo(position)
		humanoid.MoveToFinished:Wait()
	else
		local distance = (root.Position - position).Magnitude
		local time = math.max(distance / (Config.vars.tweenspeed * 10), 0.05)
		local tween = TweenService:Create(root, TweenInfo.new(time, Enum.EasingStyle.Linear), { CFrame = CFrame.new(position) })
		tween:Play()
		tween.Completed:Wait()
	end
end

--------------------------------------------------------------------
-- Theme
--------------------------------------------------------------------
local Theme = {
	Background = Color3.fromRGB(18, 18, 24),
	Sidebar = Color3.fromRGB(24, 24, 32),
	Element = Color3.fromRGB(32, 32, 42),
	Accent = Color3.fromRGB(94, 129, 244),
	Text = Color3.fromRGB(235, 235, 245),
	SubText = Color3.fromRGB(150, 150, 170),
	Off = Color3.fromRGB(60, 60, 75),
}

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 6)
	c.Parent = parent
	return c
end

local function label(parent, text, size, color, alignment)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.Font = Enum.Font.GothamMedium
	l.TextSize = size or 14
	l.TextColor3 = color or Theme.Text
	l.TextXAlignment = alignment or Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

--------------------------------------------------------------------
-- Window
--------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "AtlasStyleUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(640, 440)
main.Position = UDim2.new(0.5, -320, 0.5, -220)
main.BackgroundColor3 = Theme.Background
main.BorderSizePixel = 0
main.Parent = gui
corner(main, 10)

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 36)
titleBar.BackgroundColor3 = Theme.Sidebar
titleBar.BorderSizePixel = 0
titleBar.Parent = main
corner(titleBar, 10)

local title = label(titleBar, "Atlas Style  |  Test Panel", 15, Theme.Text)
title.Size = UDim2.new(1, -20, 1, 0)
title.Position = UDim2.fromOffset(14, 0)
title.Font = Enum.Font.GothamBold

-- Kéo cửa sổ
do
	local dragging, dragStart, startPos
	titleBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = main.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 150, 1, -36)
sidebar.Position = UDim2.fromOffset(0, 36)
sidebar.BackgroundColor3 = Theme.Sidebar
sidebar.BorderSizePixel = 0
sidebar.Parent = main

local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 4)
sideLayout.Parent = sidebar
local sidePad = Instance.new("UIPadding")
sidePad.PaddingTop = UDim.new(0, 8)
sidePad.PaddingLeft = UDim.new(0, 8)
sidePad.PaddingRight = UDim.new(0, 8)
sidePad.Parent = sidebar

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -150, 1, -36)
content.Position = UDim2.fromOffset(150, 36)
content.BackgroundTransparency = 1
content.Parent = main

local tabs = {}
local currentTab
local Renderers = {} -- để làm mới toggle khi đổi giá trị từ code
local Refreshers = {} -- làm mới dropdown/slider/ẩn-hiện hàng, chạy mỗi giây

local function selectTab(tab)
	if currentTab then
		currentTab.page.Visible = false
		currentTab.button.BackgroundColor3 = Theme.Sidebar
		currentTab.button.TextColor3 = Theme.SubText
	end
	currentTab = tab
	tab.page.Visible = true
	tab.button.BackgroundColor3 = Theme.Element
	tab.button.TextColor3 = Theme.Text
end

local function addTab(name)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, 0, 0, 32)
	button.BackgroundColor3 = Theme.Sidebar
	button.BorderSizePixel = 0
	button.Text = name
	button.Font = Enum.Font.GothamMedium
	button.TextSize = 14
	button.TextColor3 = Theme.SubText
	button.AutoButtonColor = false
	button.Parent = sidebar
	corner(button, 6)

	local page = Instance.new("ScrollingFrame")
	page.Size = UDim2.new(1, -16, 1, -16)
	page.Position = UDim2.fromOffset(8, 8)
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 3
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.CanvasSize = UDim2.new()
	page.Visible = false
	page.Parent = content

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = page

	local tab = { button = button, page = page }
	tabs[name] = tab
	button.MouseButton1Click:Connect(function() selectTab(tab) end)

	function tab:Section(text)
		local l = label(page, text:upper(), 12, Theme.Accent)
		l.Size = UDim2.new(1, 0, 0, 20)
		l.Font = Enum.Font.GothamBold
	end

	function tab:Toggle(text, path, onChange)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 34)
		row.BackgroundColor3 = Theme.Element
		row.BorderSizePixel = 0
		row.Parent = page
		corner(row)

		local l = label(row, text, 14)
		l.Size = UDim2.new(1, -70, 1, 0)
		l.Position = UDim2.fromOffset(12, 0)

		local pill = Instance.new("TextButton")
		pill.Size = UDim2.fromOffset(38, 20)
		pill.Position = UDim2.new(1, -50, 0.5, -10)
		pill.Text = ""
		pill.AutoButtonColor = false
		pill.Parent = row
		corner(pill, 10)

		local knob = Instance.new("Frame")
		knob.Size = UDim2.fromOffset(14, 14)
		knob.BackgroundColor3 = Color3.new(1, 1, 1)
		knob.BorderSizePixel = 0
		knob.Parent = pill
		corner(knob, 7)

		local function render()
			local on = getPath(path)
			TweenService:Create(pill, TweenInfo.new(0.15), { BackgroundColor3 = on and Theme.Accent or Theme.Off }):Play()
			TweenService:Create(knob, TweenInfo.new(0.15), { Position = on and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3) }):Play()
		end
		render()
		table.insert(Renderers, render)

		pill.MouseButton1Click:Connect(function()
			setPath(path, not getPath(path))
			render()
			if onChange then onChange(getPath(path)) end
		end)
		return row
	end

	function tab:Slider(text, path, min, max)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 48)
		row.BackgroundColor3 = Theme.Element
		row.BorderSizePixel = 0
		row.Parent = page
		corner(row)

		local l = label(row, text, 14)
		l.Size = UDim2.new(1, -80, 0, 24)
		l.Position = UDim2.fromOffset(12, 2)

		local valueLabel = label(row, tostring(getPath(path)), 14, Theme.SubText, Enum.TextXAlignment.Right)
		valueLabel.Size = UDim2.fromOffset(60, 24)
		valueLabel.Position = UDim2.new(1, -72, 0, 2)

		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(1, -24, 0, 6)
		bar.Position = UDim2.new(0, 12, 0, 33)
		bar.BackgroundColor3 = Theme.Off
		bar.BorderSizePixel = 0
		bar.Parent = row
		corner(bar, 3)

		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = Theme.Accent
		fill.BorderSizePixel = 0
		fill.Parent = bar
		corner(fill, 3)

		local function render()
			local alpha = (getPath(path) - min) / (max - min)
			fill.Size = UDim2.new(math.clamp(alpha, 0, 1), 0, 1, 0)
			valueLabel.Text = tostring(getPath(path))
		end
		render()
		table.insert(Refreshers, render)

		local sliding = false
		local function update(x)
			local alpha = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
			setPath(path, math.floor(min + (max - min) * alpha + 0.5))
			render()
		end
		bar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				sliding = true
				update(input.Position.X)
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				update(input.Position.X)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				sliding = false
			end
		end)
		return row
	end

	-- Dropdown đơn giản: bấm để chuyển qua từng lựa chọn
	function tab:Dropdown(text, path, list)
		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, 0, 0, 34)
		row.BackgroundColor3 = Theme.Element
		row.BorderSizePixel = 0
		row.Text = ""
		row.AutoButtonColor = false
		row.Parent = page
		corner(row)

		local l = label(row, text, 14)
		l.Size = UDim2.new(0.5, 0, 1, 0)
		l.Position = UDim2.fromOffset(12, 0)

		local v = label(row, tostring(getPath(path)), 14, Theme.Accent, Enum.TextXAlignment.Right)
		v.Size = UDim2.new(0.5, -12, 1, 0)
		v.Position = UDim2.new(0.5, 0, 0, 0)

		local function render()
			v.Text = tostring(getPath(path))
		end
		table.insert(Refreshers, render)

		-- chuột trái: lựa chọn kế tiếp, chuột phải: lựa chọn trước đó
		local function step(direction)
			local index = table.find(list, getPath(path)) or 0
			index = (index - 1 + direction) % #list + 1
			setPath(path, list[index])
			render()
		end
		row.MouseButton1Click:Connect(function() step(1) end)
		row.MouseButton2Click:Connect(function() step(-1) end)
		return row, l
	end

	function tab:Button(text, callback)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 0, 34)
		b.BackgroundColor3 = Theme.Accent
		b.BorderSizePixel = 0
		b.Text = text
		b.Font = Enum.Font.GothamBold
		b.TextSize = 14
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Parent = page
		corner(b)
		b.MouseButton1Click:Connect(callback)
	end

	function tab:Label(text)
		local l = label(page, text, 13, Theme.SubText)
		l.Size = UDim2.new(1, 0, 0, 24)
		l.TextWrapped = true
		return l
	end

	function tab:TextBox(placeholder)
		local box = Instance.new("TextBox")
		box.Size = UDim2.new(1, 0, 0, 90)
		box.BackgroundColor3 = Theme.Element
		box.BorderSizePixel = 0
		box.PlaceholderText = placeholder
		box.Text = ""
		box.TextWrapped = true
		box.ClearTextOnFocus = false
		box.MultiLine = true
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.TextYAlignment = Enum.TextYAlignment.Top
		box.Font = Enum.Font.Code
		box.TextSize = 12
		box.TextColor3 = Theme.Text
		box.PlaceholderColor3 = Theme.SubText
		box.Parent = page
		corner(box)
		return box
	end

	return tab
end

--------------------------------------------------------------------
-- Tabs
--------------------------------------------------------------------
local farmTab = addTab("Autofarm")
farmTab:Section("Farm")
farmTab:Toggle("Enable Autofarm", "autofarm.enabled")
farmTab:Dropdown("Field", "autofarm.field", Options.field)
farmTab:Dropdown("Pattern", "autofarm.pattern", Options.pattern)
farmTab:Toggle("Collect Tokens", "autofarm.collectTokens")
farmTab:Slider("Token Radius", "autofarm.tokenRadius", 10, 100)
farmTab:Toggle("Flower Health Routing", "autofarm.flowerRouting")
farmTab:Slider("Flower Health Radius", "autofarm.flowerRadius", 10, 60)
farmTab:Section("Dig")
farmTab:Toggle("Auto Dig", "autofarm.autodig")
farmTab:Slider("Dig Interval (ms)", "autofarm.digInterval", 30, 500)
farmTab:Section("Sprinkler")
farmTab:Toggle("Auto Sprinkler", "autofarm.autosprinkler")
farmTab:Dropdown("Sprinkler Position", "autofarm.sprinklerpos", Options.sprinklerpos)
farmTab:Slider("Place Again After (s)", "autofarm.sprinklerDuration", 60, 1800)

local FieldState = { last = os.clock() }

-- Flower Health Routing: lập chỉ mục hoa theo lưới 16x16, chọn ô có nhiều hoa còn phấn nhất
local GRID = 16
local FlowerRouting = { grid = {}, builtAt = 0, builtField = nil, target = nil }

local function cellKey(gx, gz)
	return gx .. ":" .. gz
end

local function buildFlowerGrid(fieldPart)
	local grid = {}
	local center, half = fieldPart.Position, fieldPart.Size / 2
	for _, flower in ipairs(Hooks.getFlowers()) do
		local part = flower:IsA("BasePart") and flower or flower:FindFirstChildWhichIsA("BasePart")
		if part then
			local p = part.Position
			if math.abs(p.X - center.X) <= half.X and math.abs(p.Z - center.Z) <= half.Z then
				local gx, gz = math.floor(p.X / GRID), math.floor(p.Z / GRID)
				local key = cellKey(gx, gz)
				local cell = grid[key]
				if not cell then
					cell = { gx = gx, gz = gz, flowers = {} }
					grid[key] = cell
				end
				table.insert(cell.flowers, { pos = p, alive = Hooks.flowerHasPollen(flower) })
			end
		end
	end
	return grid
end

-- Trả về vị trí tốt nhất (Vector3) hoặc nil nếu không có hoa còn phấn
local function pickFlowerTarget(fieldPart, rootPosition)
	local now = os.clock()
	if FlowerRouting.builtField ~= Config.autofarm.field or now - FlowerRouting.builtAt >= 1.5 then
		FlowerRouting.grid = buildFlowerGrid(fieldPart)
		FlowerRouting.builtAt = now
		FlowerRouting.builtField = Config.autofarm.field
	end

	local radius = Config.autofarm.flowerRadius
	local reach = math.ceil(radius / GRID)
	local bestScore, bestPos = math.huge, nil

	for _, cell in pairs(FlowerRouting.grid) do
		local cellCenter = Vector3.new((cell.gx + 0.5) * GRID, fieldPart.Position.Y, (cell.gz + 0.5) * GRID)

		-- đếm hoa còn phấn trong bán kính quanh ô (chỉ duyệt các ô lân cận)
		local flowerCount = 0
		for dx = -reach, reach do
			for dz = -reach, reach do
				local near = FlowerRouting.grid[cellKey(cell.gx + dx, cell.gz + dz)]
				if near then
					for _, f in ipairs(near.flowers) do
						if f.alive then
							local off = f.pos - cellCenter
							if Vector3.new(off.X, 0, off.Z).Magnitude <= radius then
								flowerCount += 1
							end
						end
					end
				end
			end
		end

		if flowerCount > 0 then
			local dist = (Vector3.new(cellCenter.X, rootPosition.Y, cellCenter.Z) - rootPosition).Magnitude
			local score = dist - flowerCount * 0.5 -- score thấp hơn = tốt hơn
			if score < bestScore then
				bestScore, bestPos = score, cellCenter
			end
		end
	end

	return bestPos
end
local SprinklerState = { field = nil, at = 0 }

-- Vị trí đặt sprinkler so với tâm field (theo kích thước field)
local function sprinklerOffset(fieldPart)
	local halfX, halfZ = fieldPart.Size.X * 0.25, fieldPart.Size.Z * 0.25
	local offsets = {
		["Center"] = Vector3.zero,
		["Top"] = Vector3.new(0, 0, -halfZ),
		["Bottom"] = Vector3.new(0, 0, halfZ),
		["Left"] = Vector3.new(-halfX, 0, 0),
		["Right"] = Vector3.new(halfX, 0, 0),
		["Top Left"] = Vector3.new(-halfX, 0, -halfZ),
		["Top Right"] = Vector3.new(halfX, 0, -halfZ),
		["Bottom Left"] = Vector3.new(-halfX, 0, halfZ),
		["Bottom Right"] = Vector3.new(halfX, 0, halfZ),
	}
	return offsets[Config.autofarm.sprinklerpos] or Vector3.zero
end

local function allowedList()
	local list = {}
	for _, name in ipairs(Options.field) do
		if Config.autofarm.allowedFields[name] then
			table.insert(list, name)
		end
	end
	return list
end

local function setAllFields(value)
	for _, name in ipairs(Options.field) do
		Config.autofarm.allowedFields[name] = value
	end
	for _, r in ipairs(Renderers) do r() end
end

local fieldsTab = addTab("Fields")
fieldsTab:Section("Field được phép farm")
fieldsTab:Toggle("Xoay vòng field đã chọn", "autofarm.rotateFields")
fieldsTab:Button("Chọn tất cả", function() setAllFields(true) end)
fieldsTab:Button("Bỏ chọn tất cả", function() setAllFields(false) end)
for _, name in ipairs(Options.field) do
	fieldsTab:Toggle(name, "autofarm.allowedFields." .. name)
end

local convertTab = addTab("Convert")
convertTab:Section("Convert")
convertTab:Toggle("Auto Convert", "convert.enabled")
convertTab:Slider("Convert At (%)", "convert.convertAt", 10, 100)
convertTab:Toggle("Instant Convert (Micro Converter)", "convert.instantConvert")
convertTab:Toggle("Wait Before Converting", "convert.waitBeforeConverting")
convertTab:Slider("Time To Wait (s)", "convert.timeToWait", 0, 10)
convertTab:Slider("Convert Timeout (s)", "convert.convertTimeout", 10, 180)
convertTab:Section("Balloon")
convertTab:Toggle("Use Balloon", "convert.useBalloon")
convertTab:Slider("Balloon At (%)", "convert.balloonAt", 10, 100)

local questTab = addTab("Autoquest")
questTab:Section("Quests")
questTab:Toggle("Enable Autoquest", "autoquest.enabled")
questTab:Toggle("Feed Bees", "autoquest.feedbees")
questTab:Toggle("Pollen Quests", "autoquest.pollen")
questTab:Toggle("Mob Quests", "autoquest.mobs")

local plantersTab = addTab("Planters")
plantersTab:Section("Planters")
plantersTab:Toggle("Enable Planters", "planters.enabled")
plantersTab:Slider("Harvest At (%)", "planters.harvestAt", 10, 100)

local varsTab = addTab("Vars")
varsTab:Section("Movement")
varsTab:Dropdown("Movement", "vars.movement", Options.movement)
varsTab:Slider("Tween Speed", "vars.tweenspeed", 1, 20)
varsTab:Slider("WalkSpeed", "vars.walkspeed", 16, 100)

local progressTab = addTab("Progression")
progressTab:Section("Auto Progression")
progressTab:Toggle("Enable Progression", "progression.enabled")
progressTab:Slider("Field Rotate (phút)", "autofarm.fieldInterval", 1, 60)
progressLabel = progressTab:Label("Status: Idle")
progressTab:Button("Reset Progress", function()
	Progress.done = {}
	Progress.fieldIndex = 0
	Progress.lastRotate = 0
	setStatus("Đã reset")
end)

local hiveTab = addTab("Hive")
hiveTab:Section("Claim Hive")
hiveTab:Toggle("Auto Claim Hive", "hive.autoclaim")
hiveTab:Slider("Hive Slot", "hive.slot", 1, 6)
hiveTab:Toggle("Try Other Slots", "hive.tryOtherSlots")
hiveTab:Button("Claim Now", function()
	Hooks.claimHive(Config.hive.slot)
end)

local configTab = addTab("Config")
configTab:Section("Import / Export (JSON)")
local jsonBox = configTab:TextBox("Dán JSON config vào đây")
configTab:Button("Export", function()
	jsonBox.Text = HttpService:JSONEncode(Config)
end)
configTab:Button("Import", function()
	local ok, data = pcall(HttpService.JSONDecode, HttpService, jsonBox.Text)
	if not ok or type(data) ~= "table" then
		jsonBox.Text = "JSON không hợp lệ"
		return
	end
	for section, values in pairs(data) do
		if type(values) == "table" and type(Config[section]) == "table" then
			for key, value in pairs(values) do
				if type(Config[section][key]) == type(value) then
					Config[section][key] = value
				end
			end
		end
	end
	jsonBox.Text = "Đã import. Mở lại tab để thấy giá trị mới."
end)

selectTab(farmTab)

-- Ẩn/hiện bằng RightShift
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.RightShift then
		main.Visible = not main.Visible
	end
end)

--------------------------------------------------------------------
-- Vòng lặp logic
--------------------------------------------------------------------
-- Convert pollen: instant hoặc đi về hive rồi đợi pollen về 0
local function convertPollen()
	local cfg = Config.convert
	if cfg.waitBeforeConverting then
		task.wait(cfg.timeToWait)
	end

	if cfg.instantConvert then
		Hooks.instantConvert()
		task.wait(1)
		return
	end

	local hive = Hooks.getHivePosition()
	if hive then
		moveTo(hive + Vector3.new(0, 3, 0))
	end
	Hooks.convert()

	local started = os.clock()
	while os.clock() - started < cfg.convertTimeout do
		local pollen = Hooks.getPollen()
		if pollen <= 0 then break end
		task.wait(0.5)
	end
end

-- Convert balloon: về hive và gọi hook balloon
local function convertBalloonNow()
	local hive = Hooks.getHivePosition()
	if hive then
		moveTo(hive + Vector3.new(0, 3, 0))
	end
	Hooks.convertBalloon()
	task.wait(1)
end

-- WalkSpeed
task.spawn(function()
	while task.wait(0.5) do
		local _, humanoid = getRoot()
		if humanoid and humanoid.WalkSpeed ~= Config.vars.walkspeed then
			humanoid.WalkSpeed = Config.vars.walkspeed
		end
	end
end)

-- Debug: in ra Output lý do autofarm đang không chạy (chỉ in khi lý do đổi)
local lastReason
local function why(reason)
	if reason ~= lastReason then
		lastReason = reason
		print("[Autofarm] " .. reason)
	end
end

-- Autofarm
task.spawn(function()
	while task.wait(0.2) do
		if not Config.autofarm.enabled then why("Autofarm đang TẮT (bật toggle Enable Autofarm)") continue end
		local root = getRoot()
		if not root then why("Không thấy HumanoidRootPart") continue end

		-- Phải có hive rồi mới farm (đợi Auto Claim Hive xong)
		if not Hooks.hasHive() then
			why("Chưa có hive: workspace.Hives." .. player.Name .. " không tồn tại -> sửa Hooks.getHivePosition")
			continue
		end

		-- Convert khi đầy
		if Config.convert.enabled then
			local pollen, capacity = Hooks.getPollen()
			if capacity > 0 and (pollen / capacity) * 100 >= Config.convert.convertAt then
				convertPollen()
				continue
			end
		end

		-- Convert balloon khi đủ %
		if Config.convert.useBalloon and Hooks.getBalloonPercent() >= Config.convert.balloonAt then
			convertBalloonNow()
			continue
		end

		-- Chỉ farm field nằm trong danh sách được chọn
		local allowed = allowedList()
		if #allowed == 0 then continue end
		if not Config.autofarm.allowedFields[Config.autofarm.field] then
			Config.autofarm.field = allowed[1]
			FieldState.last = os.clock()
		elseif Config.autofarm.rotateFields and not Config.progression.enabled and #allowed > 1
			and os.clock() - FieldState.last >= math.max(Config.autofarm.fieldInterval, 1) * 60 then
			local index = table.find(allowed, Config.autofarm.field) or 0
			Config.autofarm.field = allowed[index % #allowed + 1]
			FieldState.last = os.clock()
		end

		-- Đi đến field
		local fieldPart = Hooks.getFieldPart(Config.autofarm.field)
		if not fieldPart then
			why("Không tìm thấy field '" .. Config.autofarm.field .. "' trong workspace.Fields -> sửa Hooks.getFieldPart")
		else
			why("Đang farm tại " .. Config.autofarm.field)
		end
		if fieldPart and (root.Position - fieldPart.Position).Magnitude > fieldPart.Size.X / 2 then
			moveTo(fieldPart.Position + Vector3.new(0, 3, 0))
		end

		-- Auto sprinkler: đặt khi mới tới field hoặc khi hết thời gian
		if Config.autofarm.autosprinkler and fieldPart then
			local fieldChanged = SprinklerState.field ~= Config.autofarm.field
			local expired = os.clock() - SprinklerState.at >= Config.autofarm.sprinklerDuration
			if fieldChanged or expired then
				local target = fieldPart.Position + sprinklerOffset(fieldPart)
				moveTo(target + Vector3.new(0, 3, 0))
				Hooks.placeSprinkler(target)
				SprinklerState.field = Config.autofarm.field
				SprinklerState.at = os.clock()
				task.wait(0.5)
			end
		end

		-- Flower Health Routing: đi tới điểm có nhiều hoa còn phấn nhất
		if Config.autofarm.flowerRouting and fieldPart then
			local target = pickFlowerTarget(fieldPart, root.Position)
			if target then
				FlowerRouting.target = target
				local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
				if flat.Magnitude > 6 then
					moveTo(target + Vector3.new(0, 3, 0))
				end
			end
		end

		-- Thu thập token trong bán kính
		if Config.autofarm.collectTokens then
			for _, item in ipairs(Hooks.getCollectibles()) do
				if not Config.autofarm.enabled then break end
				local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart")
				if part and (part.Position - root.Position).Magnitude <= Config.autofarm.tokenRadius then
					moveTo(part.Position)
				end
			end
		end

	end
end)

-- Auto Dig: kích hoạt tool đang cầm, và/hoặc gọi remote của game bạn
task.spawn(function()
	while true do
		task.wait(math.max(Config.autofarm.digInterval, 30) / 1000)
		if not (Config.autofarm.enabled and Config.autofarm.autodig) then continue end
		if not Hooks.hasHive() then continue end

		local char = player.Character
		if not char then continue end

		-- Nếu chưa cầm tool thì equip tool đầu tiên trong Backpack
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool then
			local backpackTool = player.Backpack:FindFirstChildOfClass("Tool")
			local _, humanoid = getRoot()
			if backpackTool and humanoid then
				humanoid:EquipTool(backpackTool)
				tool = backpackTool
			end
		end

		if tool then
			tool:Activate()
		end
		Hooks.collectAction()
	end
end)

-- Auto Progression: chạy route theo thứ tự ưu tiên
task.spawn(function()
	while task.wait(1) do
		local cfg = Config.progression
		if not cfg.enabled then continue end

		local beeCount = Hooks.getBeeCount()
		local route = cfg.route
		local beeTarget = 0
		local fields = {}

		-- 1) Codes và Event Bee: mỗi mục chỉ thử một lần
		for _, step in ipairs(route) do
			if step.Type == "Codes" or step.Type == "Event Bee" then
				if (step.Bees or 0) <= beeCount then
					for _, entry in ipairs(asList(step.Data)) do
						local key = step.Type .. ":" .. tostring(entry)
						if not Progress.done[key] then
							Progress.done[key] = true
							setStatus(step.Type .. " -> " .. tostring(entry))
							if step.Type == "Codes" then
								Hooks.redeemCode(entry)
							else
								Hooks.claimEventBee(entry)
							end
							task.wait(0.5)
						end
					end
				end
			elseif step.Type == "Field" then
				for _, f in ipairs(asList(step.Data)) do
					-- Chỉ xoay qua field mà bạn đã cho phép ở tab Fields
					if Config.autofarm.allowedFields[f] then
						table.insert(fields, f)
					end
				end
			elseif step.Type == "Bees" then
				beeTarget = tonumber(step.Data) or 0
			end
		end

		-- 2) Mua đồ theo thứ tự: chỉ mua món chưa có đầu tiên
		local nextItem, craft
		for _, step in ipairs(route) do
			if step.Type == "Purchase" then
				for _, item in ipairs(asList(step.Data)) do
					if not Hooks.hasItem(item) then
						nextItem, craft = item, step.Craft
						break
					end
				end
				if nextItem then break end
			end
		end

		if nextItem then
			if not Hooks.purchase(nextItem) and craft then
				Hooks.craft(nextItem)
			end
		end

		-- 3) Xoay field theo thời gian rồi bật autofarm
		if #fields > 0 then
			local rotateEvery = math.max(Config.autofarm.fieldInterval, 1) * 60
			if Progress.fieldIndex == 0 or os.clock() - Progress.lastRotate >= rotateEvery then
				Progress.fieldIndex = Progress.fieldIndex % #fields + 1
				Progress.lastRotate = os.clock()
				Config.autofarm.field = fields[Progress.fieldIndex]
			end
		end
		Config.autofarm.enabled = true

		-- 4) Hoàn thành khi mua hết đồ và đủ ong
		if not nextItem and beeCount >= beeTarget then
			cfg.enabled = false
			setStatus("Hoàn thành route")
		else
			setStatus(string.format("Ong %d/%d | Tiếp theo: %s | Field: %s",
				beeCount, beeTarget, nextItem or "xong đồ", Config.autofarm.field))
		end
	end
end)

-- Auto Claim Hive: chạy khi chưa có hive, thử slot ưu tiên rồi tới các slot khác
task.spawn(function()
	while task.wait(2) do
		if not Config.hive.autoclaim then continue end
		if Hooks.hasHive() then continue end

		local slots = { Config.hive.slot }
		if Config.hive.tryOtherSlots then
			for i = 1, 6 do
				if i ~= Config.hive.slot then table.insert(slots, i) end
			end
		end

		for _, slot in ipairs(slots) do
			Hooks.claimHive(slot)
			task.wait(0.7)
			if Hooks.hasHive() then break end
		end
	end
end)

print("[AtlasStyleUI] Loaded. Nhấn RightShift để ẩn/hiện.")
