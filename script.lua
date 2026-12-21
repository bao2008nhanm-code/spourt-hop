--[[
	Atlas-style control panel + config-driven farm loop (patched for Studio + Atlas v1.0)
	Đặt LocalScript trong StarterPlayer > StarterPlayerScripts. Nhấn RightShift để ẩn/hiện.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

--------------------------------------------------------------------
-- CONFIG
--------------------------------------------------------------------
local Config = {
	home = {
		startedAt = os.clock(),
		sessionHoney = 0,
	},
	autofarm = {
		enabled = false,
		field = "Pine Tree Forest",
		pattern = "CornerXSnake",
		nearPosition = "Center", -- Center | Left | Right (Atlas v1.0)
		faceMode = "None",       -- None | BodyGyro | ShiftLock
		collectTokens = true,
		ignoreHoneyToken = false,
		tokenRadius = 40,
		fieldInterval = 10,
		autodig = true,
		digInterval = 100,
		field2 = "None",
		field3 = "None",
		farmMultiple = false,
		autosprinkler = true,
		sprinklerpos = "Top",
		sprinklerType = "Basic",
		sprinklerJump = true,
		sprinklerDuration = 600,
		flowerRouting = false,
		flowerRadius = 30,
		farmBloom = false,
		farmPetal = false,
		farmBubble = false,
		farmFire = false,
		farmFireflies = false,
		farmFuzzyBomb = false,
		allowedFields = {
			["Pine Tree Forest"] = true, ["Sunflower Field"] = false, ["Dandelion Field"] = false,
			["Mushroom Field"] = false, ["Blue Flower Field"] = false, ["Clover Field"] = false,
			["Spider Field"] = false, ["Strawberry Field"] = false, ["Bamboo Field"] = false,
			["Pineapple Patch"] = false, ["Stump Field"] = false, ["Cactus Field"] = false,
			["Pumpkin Patch"] = false, ["Rose Field"] = false, ["Mountain Top Field"] = false,
			["Coconut Field"] = false, ["Pepper Patch"] = false,
		},
	},
	convert = {
		enabled = true,
		convertAt = 100,
		instantConvert = false,
		waitBeforeConverting = true,
		timeToWait = 1,
		convertTimeout = 60,
		useBalloon = true,
		balloonAt = 50,
		convertBalloonWhenFull = false,
		convertOnlyInField = false,
		useCoconutAt = 85,
		enzymeForBalloon = false,
		resetWhenConverting = false,
	},
	autoquest = {
		enabled = false,
		feedbees = true,
		pollen = true,
		mobs = false,
		checkInterval = 30,
		npcs = {
			["Black Bear"] = true, ["Brown Bear"] = true, ["Mother Bear"] = true,
			["Panda Bear"] = true, ["Science Bear"] = true, ["Polar Bear"] = true,
			["Bucko Bee"] = true, ["Riley Bee"] = true, ["Honey Bee"] = false,
			["Spirit Bear"] = false, ["Dapper Bear"] = false,
		},
	},
	planters = {
		enabled = false,
		method = "Nectar", -- Nectar | Manual | Circle
		hiveColor = "Red", -- Red | Blue | White
		harvestByPercent = false,
		harvestAt = 100,
		harvestByTime = true,
		harvestHours = 2,
		farmInField = false,
		minNectarHours = 18,
		nectarPriority = { Comforting = 5, Refreshing = 2, Invigorating = 1, Satisfying = 3, Motivating = 4 },
		autoCondenseNectar = false,
		condenseType = "Comforting",
	},
	toys = {
		enabled = false,
		allowInterrupt = true,
		autoBooster = false,
		rewindBooster = false,
		boosters = { Mountain = false, Blue = false, Red = true, FieldDice = false, LoadedDice = false, Glitter = true },
		minFieldBoosts = 1,
		wantFieldBoosts = 2,
		dispensers = { Glue = true, AntPass = false, Coconut = false, Blueberry = false, Strawberry = false, Honey = false, Treat = false },
		memoryMatch = { normal = false, mega = false, night = false, extreme = false },
		windShrine = { enabled = false, itemName = "Red Extract", amount = 2, checkFavor = false },
		materials = {
			enabled = false,
			gumdrops = false,
			gumdropInterval = 15,
			stinger = false,
			enzyme = false,
			glue = false,
			oil = false,
			snowball = false,
			blueExtract = false,
			redExtract = false,
		},
	},
	stickers = {
		stackerEnabled = false,
		stackerMode = "Stickers", -- Stickers | Tickets
		autoDelete = false,
		autoPrinter = false,
		printerEgg = "Gifted Silver Egg",
		collectHiveStickers = false,
	},
	misc = {
		autoHoneyStorm = false,
		autoWealthClock = true,
		autoSamovar = false,
		autoMeteor = false,
		autoMoonAmulet = false,
		autoSSA = false,
		rollDoublePassive = false,
	},
	beequips = {
		autoBuy = false,
		lowSlot = false,
		autoDelete = false,
		showRealPotential = false,
	},
	hiveRoll = {
		autoRoyalJelly = false,
		stopOnAnyGifted = false,
		stopOnMythic = false,
		autoGiftedBasic = false,
		autoMutation = false,
		feedBitterberry = false,
		mutationByRJ = false,
		berryBatch = 50,
	},
	puffshroom = { enabled = false, minLevel = 1, maxLevel = 20, maintainBlessing = false },
	vars = { movement = "Tween", tweenspeed = 8, walkspeed = 16 },
	progression = {
		enabled = false,
		route = {
			{ Type = "Codes", Data = { "38217", "BeesBuzz123", "BopMaster", "Connoisseur", "Crawlers", "777", "Nectar", "Roof", "Wax" } },
			{ Type = "Codes", Data = "ClubBean", Bees = 15 },
			{ Type = "Codes", Data = "ThreeBeeVee", Bees = 35 },
			{ Type = "Field", Data = { "Dandelion Field", "Bamboo Field", "Pineapple Patch", "Pine Tree Forest" } },
			{ Type = "Event Bee", Data = { "Tabby", "Festive", "Gummy", "Vicious", "Puppy" } },
			{ Type = "Purchase", Craft = true, Data = { "Backpack", "Basic Sprinkler", "Silver Soakers", "Golden Gushers", "Diamond Drenchers", "The Supreme Saturator" } },
			{ Type = "Bees", Data = 26 },
		},
	},
	hive = { autoclaim = true, slot = 4, tryOtherSlots = true },
	rbc = {
		enabled = false,
		preset = "Red", -- Red | Blue | White
		drivesToBuy = { Blue = true, Red = true, White = true, Glitched = true },
		drivesToUse = { Blue = false, Red = false, White = false, Glitched = false },
		quitAfterRound = false,
		maxRound = 15,
		disableAfterRound = false,
		autoBuyPass = false,
		passCooldown = 20,
		maintainPrecision = false,
		precisionMinRound = 15,
		rerollForDigital = false,
		maxDigitalRerolls = 2,
		killCogmowers = false,
		chaseMobs = false,
		autoUseMaterials = false,
		gooMethod = "Gumdrops", -- Bees | Gumdrops
		autoHomePay = false,
		homePayMinLv = 5,
		chooseHighCogs = false,
		rerollWrongColor = false,
		rerollMinRound = 15,
		autoBuyUpgrades = false,
		lockUpgrades = false,
		rerollAfterBuy = false,
		maxUpgradeRerolls = 2,
		autoEquipMask = false,
		autoEquipTool = false,
		equipMinRound = 15,
		autoCogAmulet = false,
		keepCogAmulet = true,
	},
	webhook = {
		enabled = false,
		url = "",
		interval = 15,
		sendHoney = true,
		sendPlanters = true,
		sendBosses = true,
		sendDrops = false,
	},
	profiles = {
		preset = "Default", -- Default | Blue | Red
		autoLoadForUser = false,
	},
	antilag = {
		hideTokens = false,
		hideBees = false,
		hideParticles = false,
		hideTargets = false,
		hideOtherPlayers = false,
		destroyBalloons = false,
		destroyDecor = false,
	},
	debug = {
		stopEverything = false,
		farmMultiple = false,
		anonymousMode = false,
		mobileToggleButton = false,
		showConsole = false,
		autoRejoin = false,
	},
	questModes = {
		autoClaim = true,
		mainQuests = true,
		repeatableQuests = true,
		gooMethod = "Bees", -- Bees | Gumdrops
		autoFeedBees = false,
		autoLevelBees = false,
		autoRoyalJelly = false,
		autoPlantersInQuest = false,
	},
	bosses = {
		autoDemonMask = false,
		autoStinger = false,
		autoSaw = false,
		waitForBabyLove = false,
		killTunnelBear = false,
		killKingBeetle = false,
		autoKingAmulet = false,
		keepKingAmulet = true,
		killVicious = false,
		giftedViciousOnly = false,
		viciousMinLevel = 1,
		viciousMaxLevel = 12,
		killCoconutCrab = false,
		crabMethod = "Walk", -- Walk | Fly
		autoOil = false,
		killMondo = false,
		collectMondoLoot = true,
		mondoTimeout = 120,
		killWindy = false,
		windyMinLevel = 1,
		windyMaxLevel = 25,
		donateCloudVial = false,
		killAnt = false,
		autoBuyAntPass = false,
		autoAntAmulet = false,
		keepAntAmulet = true,
		killSnail = false,
		autoSnailAmulet = false,
		keepSnailAmulet = true,
		killCommando = false,
		commandoMethod = "Walk", -- Walk | Swing
		autoStickBug = false,
		stickBugFly = false,
		destroyTotem = true,
		collectStickLoot = false,
		autoSummonStick = false,
		stickUseTickets = false,
		autoStickAmulet = false,
		keepStickAmulet = true,
	},
	combat = {
		enabled = false,
		radius = 40,
		huntRadius = 150,
		stayDistance = 8,
		maxFightTime = 30,
		skipTime = 20,
		attackInterval = 150,
		targets = {
			["Ladybug"] = true, ["Rhino Beetle"] = true, ["Spider"] = true,
			["Scorpion"] = true, ["Mantis"] = true, ["Werewolf"] = true,
			["Ant"] = true, ["Tunnel Bear"] = false, ["King Beetle"] = false,
			["Coconut Crab"] = false, ["Stump Snail"] = false, ["Commando Chick"] = false,
		},
	},
}
Config.autofarm.farmMultiple = Config.debug.farmMultiple

local Options = {
	field = {
		"Pine Tree Forest", "Sunflower Field", "Dandelion Field", "Mushroom Field", "Blue Flower Field",
		"Clover Field", "Spider Field", "Strawberry Field", "Bamboo Field", "Pineapple Patch",
		"Stump Field", "Cactus Field", "Pumpkin Patch", "Rose Field", "Mountain Top Field",
		"Coconut Field", "Pepper Patch",
	},
	pattern = { "CornerXSnake", "Spiral", "Snake", "Circle" },
	nearPosition = { "Center", "Left", "Right" },
	faceMode = { "None", "BodyGyro", "ShiftLock" },
	movement = { "Tween", "Walk" },
	sprinklerType = { "Basic", "Supreme Saturator", "Silver Soakers", "Golden Gushers", "Diamond Drenchers" },
	npc = { "Black Bear", "Brown Bear", "Mother Bear", "Panda Bear", "Science Bear", "Polar Bear", "Bucko Bee", "Riley Bee", "Honey Bee", "Spirit Bear", "Dapper Bear" },
	mob = { "Ladybug", "Rhino Beetle", "Spider", "Scorpion", "Mantis", "Werewolf", "Ant", "Tunnel Bear", "King Beetle", "Coconut Crab", "Stump Snail", "Commando Chick" },
	sprinklerpos = { "Center", "Top", "Bottom", "Left", "Right", "Top Left", "Top Right", "Bottom Left", "Bottom Right" },
	gooMethod = { "Bees", "Gumdrops" },
	crabMethod = { "Walk", "Fly" },
	commandoMethod = { "Walk", "Swing" },
	planterMethod = { "Nectar", "Manual", "Circle" },
	hiveColor = { "Red", "Blue", "White" },
	nectarType = { "Comforting", "Refreshing", "Invigorating", "Satisfying", "Motivating" },
	stackerMode = { "Stickers", "Tickets" },
	configPreset = { "Default", "Blue", "Red" },
}

--------------------------------------------------------------------
-- HOOKS (chỉ ClaimHive và PlayerActivesCommand đã xác nhận từ handoff)
--------------------------------------------------------------------
local Hooks = { _fakeWarned = {} }
local function warnFake(name)
	if not Hooks._fakeWarned[name] then
		Hooks._fakeWarned[name] = true
		warn("[Hooks:FAKE] '" .. name .. "' chưa nối Explorer/Remote thật của game.")
	end
end

local function fireEvent(path, ...)
	local cur = ReplicatedStorage
	for _, seg in ipairs(path) do
		cur = cur and cur:FindFirstChild(seg)
	end
	if cur and cur:IsA("RemoteEvent") then
		cur:FireServer(...)
		return true
	end
	return false
end

function Hooks.getPollen()
	warnFake("getPollen")
	return player:GetAttribute("Pollen") or 0, player:GetAttribute("Capacity") or 100
end
function Hooks.getFieldPart(name)
	local fields = workspace:FindFirstChild("Fields")
	return fields and fields:FindFirstChild(name)
end
function Hooks.getCollectibles()
	local folder = workspace:FindFirstChild("Collectibles")
	return folder and folder:GetChildren() or {}
end
function Hooks.convert()
	if not fireEvent({ "ConvertPollen" }) then warnFake("convert") end
end
function Hooks.collectAction()
	fireEvent({ "CollectPollen" })
end
function Hooks.getFlowers()
	local folder = workspace:FindFirstChild("Flowers")
	return folder and folder:GetChildren() or {}
end
function Hooks.flowerHasPollen(flower)
	local v = flower:GetAttribute("Pollen") or flower:GetAttribute("Health")
	return v == nil or v > 0
end
function Hooks.getMobs()
	local folder = workspace:FindFirstChild("Monsters")
	return folder and folder:GetChildren() or {}
end
function Hooks.getMobName(mob)
	return (mob.Name:gsub("%s*%b()", ""):gsub("%s*%d+$", ""))
end
function Hooks.getMobPart(mob)
	if mob:IsA("BasePart") then return mob end
	return mob:FindFirstChild("HumanoidRootPart") or mob.PrimaryPart or mob:FindFirstChildWhichIsA("BasePart", true)
end
function Hooks.isMobAlive(mob)
	if not mob or not mob.Parent then return false end
	local hum = mob:FindFirstChildOfClass("Humanoid")
	if hum then return hum.Health > 0 end
	local hp = mob:GetAttribute("Health")
	return hp == nil or hp > 0
end
function Hooks.attack(mob)
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	if tool then tool:Activate() end
	fireEvent({ "AttackMob" }, mob)
end
function Hooks.getNpcPart(name)
	local folder = workspace:FindFirstChild("NPCs")
	local npc = folder and folder:FindFirstChild(name)
	if not npc then return nil end
	return npc:IsA("BasePart") and npc or (npc.PrimaryPart or npc:FindFirstChildWhichIsA("BasePart", true))
end
function Hooks.getQuests()
	warnFake("getQuests")
	local out = {}
	local folder = player:FindFirstChild("Quests")
	if not folder then return out end
	for _, q in ipairs(folder:GetChildren()) do
		table.insert(out, {
			npc = q:GetAttribute("Npc") or q.Name,
			type = q:GetAttribute("Type"),
			target = q:GetAttribute("Target"),
			progress = q:GetAttribute("Progress") or 0,
			goal = q:GetAttribute("Goal") or 1,
		})
	end
	return out
end
function Hooks.acceptQuest(npcName) if not fireEvent({ "Events", "GiveQuest" }, npcName) then warnFake("acceptQuest") end end
function Hooks.completeQuest(npcName) if not fireEvent({ "Events", "CompleteQuest" }, npcName) then warnFake("completeQuest") end end
function Hooks.feedBees() if not fireEvent({ "Events", "FeedBees" }) then warnFake("feedBees") end end
function Hooks.getHivePosition()
	local hives = workspace:FindFirstChild("Hives")
	local hive = hives and hives:FindFirstChild(player.Name)
	return hive and hive:GetPivot().Position or nil
end
function Hooks.instantConvert() if not fireEvent({ "InstantConvert" }) then warnFake("instantConvert") end end
function Hooks.getBalloonPercent() return player:GetAttribute("BalloonPercent") or 0 end
function Hooks.convertBalloon() if not fireEvent({ "ConvertBalloon" }) then warnFake("convertBalloon") end end
function Hooks.placeSprinkler()
	fireEvent({ "Events", "PlayerActivesCommand" }, { Name = "Sprinkler Builder" })
end
function Hooks.getBeeCount() return player:GetAttribute("BeeCount") or 0 end
function Hooks.hasItem(name)
	local inv = player:FindFirstChild("Inventory")
	return inv ~= nil and inv:FindFirstChild(name) ~= nil
end
function Hooks.purchase(name)
	local r = ReplicatedStorage:FindFirstChild("PurchaseItem")
	if r and r:IsA("RemoteFunction") then
		local ok, res = pcall(r.InvokeServer, r, name)
		return ok and res == true
	end
	return false
end
function Hooks.craft(name) fireEvent({ "CraftItem" }, name) end
function Hooks.redeemCode(code) fireEvent({ "RedeemCode" }, code) end
function Hooks.claimEventBee(name) fireEvent({ "ClaimEventBee" }, name) end
function Hooks.claimHive(slot) fireEvent({ "Events", "ClaimHive" }, slot) end
function Hooks.hasHive() return Hooks.getHivePosition() ~= nil end
function Hooks.equipMask(name) warnFake("equipMask:" .. tostring(name)) end
function Hooks.useActiveItem(name) fireEvent({ "Events", "PlayerActivesCommand" }, { Name = name }) end
function Hooks.hasBabyLove() return player:GetAttribute("BabyLove") == true end
function Hooks.handleAmulet(kind, keep) warnFake("handleAmulet:" .. tostring(kind)) end
function Hooks.buyAntPass() warnFake("buyAntPass") end
function Hooks.donateCloudVial() warnFake("donateCloudVial") end
function Hooks.summonStickBug(useTickets) warnFake("summonStickBug") end
function Hooks.feedBeesLevel() warnFake("feedBeesLevel") end
function Hooks.useRoyalJelly() warnFake("useRoyalJelly") end
function Hooks.condenseNectar(kind) warnFake("condenseNectar:" .. tostring(kind)) end
function Hooks.useBooster(name) warnFake("useBooster:" .. tostring(name)) end
function Hooks.claimDispenser(name) warnFake("claimDispenser:" .. tostring(name)) end
function Hooks.playMemoryMatch(kind) warnFake("playMemoryMatch:" .. tostring(kind)) end
function Hooks.donateWindShrine(item, amount) warnFake("donateWindShrine:" .. tostring(item)) end
function Hooks.checkFavor() warnFake("checkFavor") end
function Hooks.useMaterial(name) fireEvent({ "Events", "PlayerActivesCommand" }, { Name = name }) end
function Hooks.stackSticker(mode) warnFake("stackSticker:" .. tostring(mode)) end
function Hooks.deleteStickers() warnFake("deleteStickers") end
function Hooks.printSticker(egg) warnFake("printSticker:" .. tostring(egg)) end
function Hooks.collectHiveStickers() warnFake("collectHiveStickers") end
function Hooks.triggerMisc(name) warnFake("triggerMisc:" .. tostring(name)) end
function Hooks.rollAmulet(kind, doublePassive) warnFake("rollAmulet:" .. tostring(kind)) end
function Hooks.manageBeequips(action) warnFake("manageBeequips:" .. tostring(action)) end
function Hooks.rollHive(mode) warnFake("rollHive:" .. tostring(mode)) end
function Hooks.runRBC(action) warnFake("runRBC:" .. tostring(action)) end
function Hooks.sendWebhook(url, payload) warnFake("sendWebhook") end
function Hooks.applyAntiLag(cfg) warnFake("applyAntiLag") end

--------------------------------------------------------------------
-- Helpers (hủy tween khi stopEverything, timeout MoveTo)
--------------------------------------------------------------------
local Progress = { done = {}, fieldIndex = 0, lastRotate = 0 }
local progressLabel, homeStatsLabel
local activeTween

local function isStopped()
	return Config.debug.stopEverything == true
end

local function cancelMotion()
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end
end

local function asList(data) return type(data) == "table" and data or { data } end
local function setStatus(text) if progressLabel then progressLabel.Text = "Status: " .. text end end

local function getPath(path)
	local node = Config
	for key in string.gmatch(path, "[^%.]+") do
		node = node and node[key]
	end
	return node
end

local function setPath(path, value)
	local keys = {}
	for key in string.gmatch(path, "[^%.]+") do table.insert(keys, key) end
	local node = Config
	for i = 1, #keys - 1 do node = node[keys[i]] end
	node[keys[#keys]] = value
end

local function deepMerge(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" and type(dst[k]) == "table" then
			deepMerge(dst[k], v)
		elseif type(dst[k]) == type(v) or dst[k] == nil then
			dst[k] = v
		end
	end
end

local function getRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid")
end

local function moveTo(position)
	if isStopped() then cancelMotion(); return end
	local root, humanoid = getRoot()
	if not root or not humanoid then return end
	if Config.vars.movement == "Walk" then
		local done = false
		local conn = humanoid.MoveToFinished:Connect(function() done = true end)
		humanoid:MoveTo(position)
		local t0 = os.clock()
		while not done and not isStopped() and os.clock() - t0 < 4 do
			task.wait(0.05)
		end
		conn:Disconnect()
	else
		local dist = (root.Position - position).Magnitude
		local dur = math.max(dist / math.max(Config.vars.tweenspeed * 10, 1), 0.05)
		cancelMotion()
		local tw = TweenService:Create(root, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(position) })
		activeTween = tw
		tw:Play()
		while tw.PlaybackState == Enum.PlaybackState.Playing do
			if isStopped() then cancelMotion(); return end
			task.wait(0.05)
		end
		if activeTween == tw then activeTween = nil end
	end
end

--------------------------------------------------------------------
-- UI (giữ cấu trúc gọn, bổ sung tab Home + Renderers sau Import)
--------------------------------------------------------------------
local Theme = {
	Background = Color3.fromRGB(18, 18, 24), Sidebar = Color3.fromRGB(24, 24, 32),
	Element = Color3.fromRGB(32, 32, 42), Accent = Color3.fromRGB(94, 129, 244),
	Text = Color3.fromRGB(235, 235, 245), SubText = Color3.fromRGB(150, 150, 170), Off = Color3.fromRGB(60, 60, 75),
}

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 6)
	c.Parent = parent
end

local function label(parent, text, size, color, align)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.Font = Enum.Font.GothamMedium
	l.TextSize = size or 14
	l.TextColor3 = color or Theme.Text
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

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

do
	local dragging, dragStart, startPos
	titleBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, input.Position, main.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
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
Instance.new("UIListLayout", sidebar).Padding = UDim.new(0, 4)
local sp = Instance.new("UIPadding", sidebar)
sp.PaddingTop, sp.PaddingLeft, sp.PaddingRight = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 8)

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -150, 1, -36)
content.Position = UDim2.fromOffset(150, 36)
content.BackgroundTransparency = 1
content.Parent = main

local tabs, currentTab, Renderers, Refreshers = {}, nil, {}, {}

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
	Instance.new("UIListLayout", page).Padding = UDim.new(0, 6)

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
			local on = getPath(path) == true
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
			local val = tonumber(getPath(path)) or min
			local alpha = math.clamp((val - min) / math.max(max - min, 1), 0, 1)
			fill.Size = UDim2.new(alpha, 0, 1, 0)
			valueLabel.Text = tostring(val)
		end
		render()
		table.insert(Refreshers, render)

		local sliding = false
		local function update(x)
			local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
			setPath(path, math.floor(min + (max - min) * alpha + 0.5))
			render()
		end
		bar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				sliding = true; update(input.Position.X)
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

		local function render() v.Text = tostring(getPath(path)) end
		table.insert(Refreshers, render)

		local function step(dir)
			local idx = table.find(list, getPath(path)) or 0
			idx = (idx - 1 + dir) % #list + 1
			setPath(path, list[idx])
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
		l.Size = UDim2.new(1, 0, 0, 36)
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
-- TABS (gom đúng cấu trúc các video Atlas v1.0)
--------------------------------------------------------------------
Options.fieldOptional = { "None" }
for _, name in ipairs(Options.field) do table.insert(Options.fieldOptional, name) end

-- 1. Home: tổng quan, dừng khẩn cấp, claim hive nhanh
local homeTab = addTab("Home")
homeTab:Section("Session Stats")
homeStatsLabel = homeTab:Label("Uptime: 0s | Server: 0s | Session Honey: 0 | Honey/hr: 0")
homeTab:Toggle("Stop Everything (Emergency)", "debug.stopEverything", function(on)
	if on then cancelMotion() end
end)
homeTab:Section("Hive")
homeTab:Toggle("Auto Claim Hive", "hive.autoclaim")
homeTab:Slider("Hive Slot", "hive.slot", 1, 6)
homeTab:Toggle("Try Other Slots", "hive.tryOtherSlots")
homeTab:Button("Claim Now", function() Hooks.claimHive(Config.hive.slot) end)

-- 2. Autofarm: farm, sprinkler, dig, combat, puffshroom
local farmTab = addTab("Autofarm")
farmTab:Section("Farm")
farmTab:Toggle("Autofarm", "autofarm.enabled")
local field1Row, field1Label = farmTab:Dropdown("Field", "autofarm.field", Options.field)
local field2Row = farmTab:Dropdown("Field 2", "autofarm.field2", Options.fieldOptional)
local field3Row = farmTab:Dropdown("Field 3", "autofarm.field3", Options.fieldOptional)
local intervalRow = farmTab:Slider("Field Interval (minutes)", "autofarm.fieldInterval", 1, 60)
farmTab:Dropdown("Pattern", "autofarm.pattern", Options.pattern)
farmTab:Dropdown("Near Position", "autofarm.nearPosition", Options.nearPosition)
farmTab:Dropdown("Face Mode", "autofarm.faceMode", Options.faceMode)
farmTab:Toggle("Collect Tokens", "autofarm.collectTokens")
farmTab:Toggle("Ignore Honey Token", "autofarm.ignoreHoneyToken")
farmTab:Slider("Token Radius", "autofarm.tokenRadius", 10, 100)
farmTab:Section("Auto Sprinkler")
farmTab:Toggle("Auto Sprinkler", "autofarm.autosprinkler")
farmTab:Dropdown("Sprinkler Type", "autofarm.sprinklerType", Options.sprinklerType)
farmTab:Dropdown("Sprinkler Position", "autofarm.sprinklerpos", Options.sprinklerpos)
farmTab:Toggle("Jump When Placing", "autofarm.sprinklerJump")
farmTab:Slider("Place Again After (s)", "autofarm.sprinklerDuration", 60, 1800)
farmTab:Section("Flower & Skills")
farmTab:Toggle("Flower Health Routing", "autofarm.flowerRouting")
farmTab:Slider("Flower Health Radius", "autofarm.flowerRadius", 10, 60)
farmTab:Toggle("Farm Bloom", "autofarm.farmBloom")
farmTab:Toggle("Farm Petal", "autofarm.farmPetal")
farmTab:Toggle("Farm Bubble", "autofarm.farmBubble")
farmTab:Toggle("Farm Fire", "autofarm.farmFire")
farmTab:Toggle("Farm Fireflies", "autofarm.farmFireflies")
farmTab:Toggle("Farm Fuzzy Bomb", "autofarm.farmFuzzyBomb")
farmTab:Section("Dig")
farmTab:Toggle("Auto Dig", "autofarm.autodig")
farmTab:Slider("Dig Interval (ms)", "autofarm.digInterval", 30, 500)
farmTab:Section("Puffshroom")
farmTab:Toggle("Farm Puffshroom", "puffshroom.enabled")
farmTab:Slider("Min Level", "puffshroom.minLevel", 1, 25)
farmTab:Slider("Max Level", "puffshroom.maxLevel", 1, 25)
farmTab:Toggle("Maintain 100x Blessing", "puffshroom.maintainBlessing")
farmTab:Section("Combat")
farmTab:Toggle("Auto Combat", "combat.enabled")
farmTab:Slider("Combat Radius", "combat.radius", 10, 100)
farmTab:Slider("Hunt Radius (Mob Quests)", "combat.huntRadius", 50, 300)
farmTab:Slider("Stay Distance", "combat.stayDistance", 3, 20)
farmTab:Slider("Max Fight Time (s)", "combat.maxFightTime", 5, 120)
farmTab:Slider("Attack Interval (ms)", "combat.attackInterval", 50, 500)
for _, name in ipairs(Options.mob) do farmTab:Toggle(name, "combat.targets." .. name) end

local function refreshFieldUI()
	local multi = Config.debug.farmMultiple or Config.autofarm.farmMultiple
	field1Label.Text = multi and "Field 1" or "Field"
	field2Row.Visible = multi
	field3Row.Visible = multi
	intervalRow.Visible = multi
end
table.insert(Refreshers, refreshFieldUI)
refreshFieldUI()

-- 3. Convert: chuyển mật, balloon, NPC quests, bosses & progression
local convertTab = addTab("Convert")
convertTab:Section("Convert")
convertTab:Toggle("Auto Convert", "convert.enabled")
convertTab:Slider("Convert At (%)", "convert.convertAt", 10, 100)
convertTab:Toggle("Instant Convert", "convert.instantConvert")
convertTab:Toggle("Wait Before Converting", "convert.waitBeforeConverting")
convertTab:Slider("Time To Wait (s)", "convert.timeToWait", 0, 10)
convertTab:Slider("Convert Timeout (s)", "convert.convertTimeout", 10, 180)
convertTab:Toggle("Convert Only When In Field", "convert.convertOnlyInField")
convertTab:Toggle("Reset When Converting", "convert.resetWhenConverting")
convertTab:Section("Balloon")
convertTab:Toggle("Use Balloon", "convert.useBalloon")
convertTab:Slider("Balloon At (%)", "convert.balloonAt", 10, 100)
convertTab:Toggle("Convert Balloon When Full", "convert.convertBalloonWhenFull")
convertTab:Toggle("Enzyme For Balloon", "convert.enzymeForBalloon")
convertTab:Slider("Use Coconut At (%)", "convert.useCoconutAt", 10, 100)
convertTab:Section("Autoquest")
convertTab:Toggle("Enable Autoquest", "autoquest.enabled")
convertTab:Toggle("Feed Bees", "autoquest.feedbees")
convertTab:Toggle("Pollen Quests", "autoquest.pollen")
convertTab:Toggle("Mob Quests", "autoquest.mobs")
convertTab:Slider("Check Interval (s)", "autoquest.checkInterval", 10, 300)
convertTab:Toggle("Auto Claim Quests", "questModes.autoClaim")
convertTab:Toggle("Main Quests", "questModes.mainQuests")
convertTab:Toggle("Repeatable Quests", "questModes.repeatableQuests")
convertTab:Dropdown("Goo Method", "questModes.gooMethod", Options.gooMethod)
convertTab:Toggle("Auto Feed Bees (Quest)", "questModes.autoFeedBees")
convertTab:Toggle("Auto Level Bees", "questModes.autoLevelBees")
convertTab:Toggle("Auto Royal Jelly", "questModes.autoRoyalJelly")
convertTab:Toggle("Planters For Quests", "questModes.autoPlantersInQuest")
for _, name in ipairs(Options.npc) do convertTab:Toggle(name, "autoquest.npcs." .. name) end
convertTab:Section("Bosses & Loadout")
convertTab:Toggle("Auto Demon Mask", "bosses.autoDemonMask")
convertTab:Toggle("Auto Stinger", "bosses.autoStinger")
convertTab:Toggle("Auto Star Saw", "bosses.autoSaw")
convertTab:Toggle("Wait For Baby Love", "bosses.waitForBabyLove")
convertTab:Toggle("Auto Oil", "bosses.autoOil")
convertTab:Toggle("Kill Tunnel Bear", "bosses.killTunnelBear")
convertTab:Toggle("Kill King Beetle", "bosses.killKingBeetle")
convertTab:Toggle("Auto King Amulet", "bosses.autoKingAmulet")
convertTab:Toggle("Keep King Amulet", "bosses.keepKingAmulet")
convertTab:Toggle("Kill Stump Snail", "bosses.killSnail")
convertTab:Toggle("Auto Snail Amulet", "bosses.autoSnailAmulet")
convertTab:Toggle("Keep Snail Amulet", "bosses.keepSnailAmulet")
convertTab:Toggle("Kill Commando Chick", "bosses.killCommando")
convertTab:Dropdown("Commando Method", "bosses.commandoMethod", Options.commandoMethod)
convertTab:Toggle("Kill Coconut Crab", "bosses.killCoconutCrab")
convertTab:Dropdown("Crab Method", "bosses.crabMethod", Options.crabMethod)
convertTab:Toggle("Kill Mondo Chick", "bosses.killMondo")
convertTab:Toggle("Collect Mondo Loot", "bosses.collectMondoLoot")
convertTab:Slider("Mondo Timeout (s)", "bosses.mondoTimeout", 30, 300)
convertTab:Toggle("Kill Vicious Bee", "bosses.killVicious")
convertTab:Toggle("Gifted Vicious Only", "bosses.giftedViciousOnly")
convertTab:Slider("Vicious Min Lv", "bosses.viciousMinLevel", 1, 20)
convertTab:Slider("Vicious Max Lv", "bosses.viciousMaxLevel", 1, 20)
convertTab:Toggle("Kill Windy Bee", "bosses.killWindy")
convertTab:Slider("Windy Min Lv", "bosses.windyMinLevel", 1, 25)
convertTab:Slider("Windy Max Lv", "bosses.windyMaxLevel", 1, 25)
convertTab:Toggle("Donate Cloud Vial", "bosses.donateCloudVial")
convertTab:Toggle("Kill Ant Challenge", "bosses.killAnt")
convertTab:Toggle("Auto Buy Ant Pass", "bosses.autoBuyAntPass")
convertTab:Toggle("Auto Ant Amulet", "bosses.autoAntAmulet")
convertTab:Toggle("Keep Ant Amulet", "bosses.keepAntAmulet")
convertTab:Toggle("Auto Stick Bug", "bosses.autoStickBug")
convertTab:Toggle("Stick Bug Fly", "bosses.stickBugFly")
convertTab:Toggle("Destroy Totem", "bosses.destroyTotem")
convertTab:Toggle("Collect Stick Loot", "bosses.collectStickLoot")
convertTab:Toggle("Auto Summon Stick Bug", "bosses.autoSummonStick")
convertTab:Toggle("Stick Use Tickets", "bosses.stickUseTickets")
convertTab:Toggle("Auto Stick Amulet", "bosses.autoStickAmulet")
convertTab:Toggle("Keep Stick Amulet", "bosses.keepStickAmulet")
convertTab:Section("Progression")
convertTab:Toggle("Enable Progression", "progression.enabled")
convertTab:Slider("Field Rotate (phút)", "autofarm.fieldInterval", 1, 60)
progressLabel = convertTab:Label("Status: Idle")
convertTab:Button("Reset Progress", function()
	Progress.done, Progress.fieldIndex, Progress.lastRotate = {}, 0, 0
	setStatus("Đã reset")
end)

-- 4. Planters: chậu, Nectar & Condenser (Phần 3)
local plantersTab = addTab("Planters")
plantersTab:Section("Planters & Nectar")
plantersTab:Toggle("Enable Planters", "planters.enabled")
plantersTab:Dropdown("Method", "planters.method", Options.planterMethod)
plantersTab:Dropdown("Hive Color Preset", "planters.hiveColor", Options.hiveColor)
plantersTab:Toggle("Harvest By %", "planters.harvestByPercent")
plantersTab:Slider("Harvest At (%)", "planters.harvestAt", 10, 100)
plantersTab:Toggle("Harvest By Time", "planters.harvestByTime")
plantersTab:Slider("Harvest Hours", "planters.harvestHours", 1, 12)
plantersTab:Toggle("Farm In Planter Field", "planters.farmInField")
plantersTab:Slider("Min Nectar Hours", "planters.minNectarHours", 1, 24)
plantersTab:Section("Nectar Condenser")
plantersTab:Toggle("Auto Condense Nectar", "planters.autoCondenseNectar")
plantersTab:Dropdown("Condense Nectar", "planters.condenseType", Options.nectarType)

-- 5. Toys: boosters, dispensers, memory match, wind shrine, materials, stickers, misc, amulets, beequips, hive roll (Phần 3)
local toysTab = addTab("Toys")
toysTab:Section("Boosters & Interrupt")
toysTab:Toggle("Auto Toys", "toys.enabled")
toysTab:Toggle("Allow Interrupt Farm", "toys.allowInterrupt")
toysTab:Toggle("Auto Booster", "toys.autoBooster")
toysTab:Toggle("Rewind Booster Field", "toys.rewindBooster")
toysTab:Toggle("Mountain Booster", "toys.boosters.Mountain")
toysTab:Toggle("Blue Booster", "toys.boosters.Blue")
toysTab:Toggle("Red Booster", "toys.boosters.Red")
toysTab:Toggle("Field Dice", "toys.boosters.FieldDice")
toysTab:Toggle("Loaded Dice", "toys.boosters.LoadedDice")
toysTab:Toggle("Glitter", "toys.boosters.Glitter")
toysTab:Slider("Min Field Boosts", "toys.minFieldBoosts", 0, 4)
toysTab:Slider("Want Field Boosts", "toys.wantFieldBoosts", 1, 4)
toysTab:Section("Dispensers & Memory Match")
toysTab:Toggle("Glue Dispenser", "toys.dispensers.Glue")
toysTab:Toggle("Ant Pass Dispenser", "toys.dispensers.AntPass")
toysTab:Toggle("Coconut Dispenser", "toys.dispensers.Coconut")
toysTab:Toggle("Blueberry Dispenser", "toys.dispensers.Blueberry")
toysTab:Toggle("Strawberry Dispenser", "toys.dispensers.Strawberry")
toysTab:Toggle("Honey Dispenser", "toys.dispensers.Honey")
toysTab:Toggle("Treat Dispenser", "toys.dispensers.Treat")
toysTab:Toggle("Memory Match", "toys.memoryMatch.normal")
toysTab:Toggle("Mega Memory Match", "toys.memoryMatch.mega")
toysTab:Toggle("Night Memory Match", "toys.memoryMatch.night")
toysTab:Toggle("Extreme Memory Match", "toys.memoryMatch.extreme")
toysTab:Section("Wind Shrine & Materials")
toysTab:Toggle("Auto Wind Shrine", "toys.windShrine.enabled")
toysTab:Slider("Donate Amount", "toys.windShrine.amount", 1, 50)
toysTab:Button("Check Favor (Warn)", function() Hooks.checkFavor() end)
toysTab:Toggle("Auto Use Materials", "toys.materials.enabled")
toysTab:Toggle("Gumdrops", "toys.materials.gumdrops")
toysTab:Slider("Gumdrop Interval (s)", "toys.materials.gumdropInterval", 5, 120)
toysTab:Toggle("Stinger", "toys.materials.stinger")
toysTab:Toggle("Enzyme", "toys.materials.enzyme")
toysTab:Toggle("Glue", "toys.materials.glue")
toysTab:Toggle("Oil", "toys.materials.oil")
toysTab:Toggle("Snowball", "toys.materials.snowball")
toysTab:Toggle("Blue Extract", "toys.materials.blueExtract")
toysTab:Toggle("Red Extract", "toys.materials.redExtract")
toysTab:Section("Stickers")
toysTab:Toggle("Auto Sticker Stacker", "stickers.stackerEnabled")
toysTab:Dropdown("Stacker Mode", "stickers.stackerMode", Options.stackerMode)
toysTab:Toggle("Auto Delete Stickers", "stickers.autoDelete")
toysTab:Toggle("Auto Sticker Printer", "stickers.autoPrinter")
toysTab:Toggle("Collect Hive Stickers", "stickers.collectHiveStickers")
toysTab:Section("Misc, Amulets & Beequips")
toysTab:Toggle("Auto Honey Storm", "misc.autoHoneyStorm")
toysTab:Toggle("Auto Wealth Clock", "misc.autoWealthClock")
toysTab:Toggle("Auto Samovar", "misc.autoSamovar")
toysTab:Toggle("Auto Meteor Shower", "misc.autoMeteor")
toysTab:Toggle("Auto Moon Amulet", "misc.autoMoonAmulet")
toysTab:Toggle("Auto SSA", "misc.autoSSA")
toysTab:Toggle("Roll Double Passive", "misc.rollDoublePassive")
toysTab:Toggle("Auto Buy Beequips", "beequips.autoBuy")
toysTab:Toggle("Low Slot Buy", "beequips.lowSlot")
toysTab:Toggle("Auto Delete Beequips", "beequips.autoDelete")
toysTab:Toggle("Show Real Potential", "beequips.showRealPotential")
toysTab:Section("Hive Roll")
toysTab:Toggle("Auto Royal Jelly", "hiveRoll.autoRoyalJelly")
toysTab:Toggle("Stop On Any Gifted", "hiveRoll.stopOnAnyGifted")
toysTab:Toggle("Stop On Mythic", "hiveRoll.stopOnMythic")
toysTab:Toggle("Auto Gifted Basic Bee", "hiveRoll.autoGiftedBasic")
toysTab:Toggle("Auto Mutation", "hiveRoll.autoMutation")
toysTab:Toggle("Feed Bitterberry", "hiveRoll.feedBitterberry")
toysTab:Toggle("Mutation By Royal Jelly", "hiveRoll.mutationByRJ")
toysTab:Slider("Berry Batch", "hiveRoll.berryBatch", 1, 250)

-- 6. RBC: Robo Bear Challenge (Phần cuối)
local rbcTab = addTab("RBC")
rbcTab:Section("Robo Bear Challenge")
rbcTab:Toggle("Auto Robo Challenge", "rbc.enabled")
rbcTab:Dropdown("RBC Preset", "rbc.preset", Options.hiveColor)
rbcTab:Toggle("Buy Blue Drive", "rbc.drivesToBuy.Blue")
rbcTab:Toggle("Buy Red Drive", "rbc.drivesToBuy.Red")
rbcTab:Toggle("Buy White Drive", "rbc.drivesToBuy.White")
rbcTab:Toggle("Buy Glitched Drive", "rbc.drivesToBuy.Glitched")
rbcTab:Toggle("Use Blue Drive (Digital)", "rbc.drivesToUse.Blue")
rbcTab:Toggle("Use Red Drive (Digital)", "rbc.drivesToUse.Red")
rbcTab:Toggle("Use White Drive (Digital)", "rbc.drivesToUse.White")
rbcTab:Toggle("Use Glitched Drive (Digital)", "rbc.drivesToUse.Glitched")
rbcTab:Toggle("Quit After Round", "rbc.quitAfterRound")
rbcTab:Slider("Max Round", "rbc.maxRound", 1, 25)
rbcTab:Toggle("Disable After Round", "rbc.disableAfterRound")
rbcTab:Toggle("Auto Buy Pass", "rbc.autoBuyPass")
rbcTab:Slider("Pass Cooldown (min)", "rbc.passCooldown", 0, 120)
rbcTab:Toggle("Maintain 10x Precision", "rbc.maintainPrecision")
rbcTab:Slider("Precision Min Round", "rbc.precisionMinRound", 1, 25)
rbcTab:Toggle("Reroll For Digital Bee", "rbc.rerollForDigital")
rbcTab:Slider("Max Digital Rerolls", "rbc.maxDigitalRerolls", 1, 10)
rbcTab:Toggle("Kill Cogmowers", "rbc.killCogmowers")
rbcTab:Toggle("Chase Mobs", "rbc.chaseMobs")
rbcTab:Toggle("Auto Use Materials (RBC)", "rbc.autoUseMaterials")
rbcTab:Section("Quest & Upgrades")
rbcTab:Dropdown("RBC Goo Method", "rbc.gooMethod", Options.gooMethod)
rbcTab:Toggle("Auto Home Pay", "rbc.autoHomePay")
rbcTab:Slider("Home Pay Min Lv", "rbc.homePayMinLv", 1, 10)
rbcTab:Toggle("Choose High Cogs", "rbc.chooseHighCogs")
rbcTab:Toggle("Reroll Wrong Color", "rbc.rerollWrongColor")
rbcTab:Slider("Reroll Min Round", "rbc.rerollMinRound", 1, 25)
rbcTab:Toggle("Auto Buy Upgrades", "rbc.autoBuyUpgrades")
rbcTab:Toggle("Lock Upgrades", "rbc.lockUpgrades")
rbcTab:Toggle("Reroll After Buy", "rbc.rerollAfterBuy")
rbcTab:Slider("Max Upgrade Rerolls", "rbc.maxUpgradeRerolls", 1, 10)
rbcTab:Section("Equip & Amulet")
rbcTab:Toggle("Auto Equip Mask", "rbc.autoEquipMask")
rbcTab:Toggle("Auto Equip Tool", "rbc.autoEquipTool")
rbcTab:Slider("Equip Min Round", "rbc.equipMinRound", 1, 25)
rbcTab:Toggle("Auto Cog Amulet", "rbc.autoCogAmulet")
rbcTab:Toggle("Keep Cog Amulet", "rbc.keepCogAmulet")

-- 7. Webhook: Discord Webhook (Phần cuối)
local webhookTab = addTab("Webhook")
webhookTab:Toggle("Enable Webhook", "webhook.enabled")
local webhookUrlBox = webhookTab:TextBox("Dán Discord Webhook URL vào đây")
webhookTab:Button("Save Webhook URL", function() Config.webhook.url = webhookUrlBox.Text end)
webhookTab:Slider("Send Interval (min)", "webhook.interval", 1, 60)
webhookTab:Toggle("Send Honey", "webhook.sendHoney")
webhookTab:Toggle("Send Planters", "webhook.sendPlanters")
webhookTab:Toggle("Send Bosses", "webhook.sendBosses")
webhookTab:Toggle("Send Drops", "webhook.sendDrops")

-- 8. Config: movement, speed, profiles, export/import JSON (Phần cuối)
local configTab = addTab("Config")
configTab:Section("Movement")
configTab:Dropdown("Movement", "vars.movement", Options.movement)
configTab:Slider("Tween Speed", "vars.tweenspeed", 1, 20)
configTab:Slider("WalkSpeed", "vars.walkspeed", 16, 100)
configTab:Section("Profiles & JSON")
configTab:Dropdown("Create/Preset Profile", "profiles.preset", Options.configPreset)
configTab:Toggle("Auto Load For Username", "profiles.autoLoadForUser")
local jsonBox = configTab:TextBox("Dán JSON config vào đây")
configTab:Button("Export", function() jsonBox.Text = HttpService:JSONEncode(Config) end)
configTab:Button("Import", function()
	local ok, data = pcall(HttpService.JSONDecode, HttpService, jsonBox.Text)
	if not ok or type(data) ~= "table" then jsonBox.Text = "JSON không hợp lệ"; return end
	deepMerge(Config, data)
	Config.autofarm.farmMultiple = Config.debug.farmMultiple or Config.autofarm.farmMultiple
	for _, r in ipairs(Renderers) do r() end
	refreshFieldUI()
	jsonBox.Text = "Đã import và đồng bộ UI."
end)

-- 9. Debug: debug flags & Anti-Lag (Phần cuối)
local debugTab = addTab("Debug")
debugTab:Section("Debug")
debugTab:Toggle("Stop Everything", "debug.stopEverything", function(on) if on then cancelMotion() end end)
debugTab:Toggle("Farm Multiple Fields", "debug.farmMultiple", function(on)
	Config.autofarm.farmMultiple = on
	refreshFieldUI()
end)
debugTab:Toggle("Anonymous Mode", "debug.anonymousMode")
debugTab:Toggle("Mobile Toggle Button", "debug.mobileToggleButton")
debugTab:Toggle("Show Console", "debug.showConsole")
debugTab:Toggle("Auto Rejoin", "debug.autoRejoin")
debugTab:Section("Anti-Lag")
debugTab:Toggle("Hide Tokens", "antilag.hideTokens")
debugTab:Toggle("Hide Bees", "antilag.hideBees")
debugTab:Toggle("Hide Particles", "antilag.hideParticles")
debugTab:Toggle("Hide Targets", "antilag.hideTargets")
debugTab:Toggle("Hide Other Players", "antilag.hideOtherPlayers")
debugTab:Toggle("Destroy Balloons", "antilag.destroyBalloons")
debugTab:Toggle("Destroy Decor", "antilag.destroyDecor")

selectTab(homeTab)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.RightShift then
		main.Visible = not main.Visible
	end
end)

--------------------------------------------------------------------
-- LOOPS (mọi loop đều tôn trọng stopEverything)
--------------------------------------------------------------------
local FieldState = { last = os.clock(), index = 1, sig = nil }
local Quest = { lastCheck = 0, field = nil, mobs = {}, feed = false }
local SprinklerState = { field = nil, at = 0 }
local Combat = { skip = {} }
local GRID = 16
local FlowerRouting = { grid = {}, builtAt = 0, builtField = nil }

local SprinklerLayouts = {
	["Silver Soakers"] = { { -1, -1 }, { 1, 1 } },
	["Golden Gushers"] = { { -1, 1 }, { 1, 1 }, { 0, -1 } },
	["Diamond Drenchers"] = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } },
}

local function sprinklerOffset(fieldPart)
	local hx, hz = fieldPart.Size.X * 0.25, fieldPart.Size.Z * 0.25
	local map = {
		Center = Vector3.zero, Top = Vector3.new(0, 0, -hz), Bottom = Vector3.new(0, 0, hz),
		Left = Vector3.new(-hx, 0, 0), Right = Vector3.new(hx, 0, 0),
		["Top Left"] = Vector3.new(-hx, 0, -hz), ["Top Right"] = Vector3.new(hx, 0, -hz),
		["Bottom Left"] = Vector3.new(-hx, 0, hz), ["Bottom Right"] = Vector3.new(hx, 0, hz),
	}
	return map[Config.autofarm.sprinklerpos] or Vector3.zero
end

local function sprinklerPoints(fieldPart)
	local layout = SprinklerLayouts[Config.autofarm.sprinklerType]
	local pts = {}
	if layout then
		local ox = math.min(12, math.max(fieldPart.Size.X / 2 - 3, 0))
		local oz = math.min(12, math.max(fieldPart.Size.Z / 2 - 3, 0))
		for _, o in ipairs(layout) do
			table.insert(pts, fieldPart.Position + Vector3.new(o[1] * ox, 0, o[2] * oz))
		end
	else
		table.insert(pts, fieldPart.Position + sprinklerOffset(fieldPart))
	end
	return pts
end

local function resolveActiveField()
	local af = Config.autofarm
	if Config.autoquest.enabled and Config.autoquest.pollen and Quest.field then return Quest.field end
	if (af.farmMultiple or Config.debug.farmMultiple) and not Config.progression.enabled then
		local list = {}
		for _, n in ipairs({ af.field, af.field2, af.field3 }) do
			if n and n ~= "None" and not table.find(list, n) then table.insert(list, n) end
		end
		local sig = table.concat(list, "|")
		if FieldState.sig ~= sig then FieldState.sig, FieldState.index, FieldState.last = sig, 1, os.clock() end
		if #list > 1 and os.clock() - FieldState.last >= math.max(af.fieldInterval, 1) * 60 then
			FieldState.index = FieldState.index % #list + 1
			FieldState.last = os.clock()
		end
		return list[FieldState.index] or af.field
	end
	return af.field
end

local function pickFlowerTarget(fieldPart, rootPos, fieldName)
	local now = os.clock()
	if FlowerRouting.builtField ~= fieldName or now - FlowerRouting.builtAt >= 1.5 then
		local grid, c, h = {}, fieldPart.Position, fieldPart.Size / 2
		for _, flower in ipairs(Hooks.getFlowers()) do
			local p = flower:IsA("BasePart") and flower or flower:FindFirstChildWhichIsA("BasePart")
			if p and math.abs(p.Position.X - c.X) <= h.X and math.abs(p.Position.Z - c.Z) <= h.Z then
				local gx, gz = math.floor(p.Position.X / GRID), math.floor(p.Position.Z / GRID)
				local key = gx .. ":" .. gz
				grid[key] = grid[key] or { gx = gx, gz = gz, flowers = {} }
				table.insert(grid[key].flowers, { pos = p.Position, alive = Hooks.flowerHasPollen(flower) })
			end
		end
		FlowerRouting.grid, FlowerRouting.builtAt, FlowerRouting.builtField = grid, now, fieldName
	end
	local rad = Config.autofarm.flowerRadius
	local reach = math.ceil(rad / GRID)
	local bestScore, bestPos = math.huge, nil
	for _, cell in pairs(FlowerRouting.grid) do
		local cc = Vector3.new((cell.gx + 0.5) * GRID, fieldPart.Position.Y, (cell.gz + 0.5) * GRID)
		local cnt = 0
		for dx = -reach, reach do
			for dz = -reach, reach do
				local near = FlowerRouting.grid[(cell.gx + dx) .. ":" .. (cell.gz + dz)]
				if near then
					for _, f in ipairs(near.flowers) do
						if f.alive and Vector3.new(f.pos.X - cc.X, 0, f.pos.Z - cc.Z).Magnitude <= rad then cnt += 1 end
					end
				end
			end
		end
		if cnt > 0 then
			local dist = Vector3.new(cc.X - rootPos.X, 0, cc.Z - rootPos.Z).Magnitude
			local score = dist - cnt * 0.5
			if score < bestScore then bestScore, bestPos = score, cc end
		end
	end
	return bestPos
end

local function findMob(rootPos, radius)
	local now = os.clock()
	local best, bestDist = nil, radius
	for _, mob in ipairs(Hooks.getMobs()) do
		local n = Hooks.getMobName(mob)
		if (Config.combat.targets[n] or Quest.mobs[n]) and (Combat.skip[mob] or 0) <= now and Hooks.isMobAlive(mob) then
			local part = Hooks.getMobPart(mob)
			if part then
				local d = (part.Position - rootPos).Magnitude
				if d <= bestDist then best, bestDist = mob, d end
			end
		end
	end
	return best
end

local function fightMob(mob)
	local cfg, started = Config.combat, os.clock()
	setStatus("Combat -> " .. Hooks.getMobName(mob))
	while Hooks.isMobAlive(mob) do
		if isStopped() or not Config.autofarm.enabled then return end
		if os.clock() - started >= cfg.maxFightTime then Combat.skip[mob] = os.clock() + cfg.skipTime; return end
		local root = getRoot()
		local part = Hooks.getMobPart(mob)
		if not root or not part then return end
		local away = Vector3.new(root.Position.X - part.Position.X, 0, root.Position.Z - part.Position.Z)
		local dir = away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 0, 1)
		local goal = part.Position + dir * cfg.stayDistance + Vector3.new(0, 3, 0)
		if (root.Position - goal).Magnitude > 4 then moveTo(goal) end
		Hooks.attack(mob)
		task.wait(math.max(cfg.attackInterval, 30) / 1000)
	end
end

local function convertPollen()
	local cfg = Config.convert
	if cfg.waitBeforeConverting then task.wait(cfg.timeToWait) end
	if isStopped() then return end
	if cfg.instantConvert then Hooks.instantConvert(); task.wait(1); return end
	local hive = Hooks.getHivePosition()
	if hive then moveTo(hive + Vector3.new(0, 3, 0)) end
	if isStopped() then return end
	Hooks.convert()
	local t0 = os.clock()
	while not isStopped() and os.clock() - t0 < cfg.convertTimeout do
		local pollen = Hooks.getPollen()
		if pollen <= 0 then break end
		task.wait(0.5)
	end
end

task.spawn(function()
	while task.wait(0.5) do
		if isStopped() then continue end
		local _, hum = getRoot()
		if hum and hum.WalkSpeed ~= Config.vars.walkspeed then hum.WalkSpeed = Config.vars.walkspeed end
	end
end)

local lastReason
local function why(r) if r ~= lastReason then lastReason = r; print("[Autofarm] " .. r) end end

task.spawn(function()
	while task.wait(0.2) do
		if isStopped() then why("Stop Everything đang BẬT"); continue end
		if not Config.autofarm.enabled then why("Autofarm đang TẮT"); continue end
		local root = getRoot()
		if not root then why("Không thấy HumanoidRootPart"); continue end
		if not Hooks.hasHive() then why("Chưa có hive -> sửa Hooks.getHivePosition"); continue end

		if Config.convert.enabled then
			local pollen, cap = Hooks.getPollen()
			if cap > 0 and (pollen / cap) * 100 >= Config.convert.convertAt then
				convertPollen(); continue
			end
		end
		if Config.convert.useBalloon and Hooks.getBalloonPercent() >= Config.convert.balloonAt then
			local hive = Hooks.getHivePosition()
			if hive then moveTo(hive + Vector3.new(0, 3, 0)) end
			if not isStopped() then Hooks.convertBalloon() end
			continue
		end

		local activeField = resolveActiveField()
		local fieldPart = Hooks.getFieldPart(activeField)
		if not fieldPart then why("Thiếu field '" .. activeField .. "' trong workspace.Fields") else why("Farm tại " .. activeField) end
		if fieldPart and (root.Position - fieldPart.Position).Magnitude > fieldPart.Size.X / 2 then
			moveTo(fieldPart.Position + Vector3.new(0, 3, 0))
		end

		if Config.autofarm.autosprinkler and fieldPart then
			if SprinklerState.field ~= activeField or os.clock() - SprinklerState.at >= Config.autofarm.sprinklerDuration then
				for _, pt in ipairs(sprinklerPoints(fieldPart)) do
					if isStopped() or not Config.autofarm.enabled then break end
					moveTo(pt + Vector3.new(0, 3, 0))
					local _, hum = getRoot()
					if Config.autofarm.sprinklerJump and hum then hum.Jump = true; task.wait(0.15) end
					Hooks.placeSprinkler()
					task.wait(0.5)
				end
				SprinklerState.field, SprinklerState.at = activeField, os.clock()
			end
		end

		local huntMobs = Config.autoquest.enabled and Config.autoquest.mobs
		if Config.combat.enabled or huntMobs then
			local mob = findMob(root.Position, huntMobs and Config.combat.huntRadius or Config.combat.radius)
			if mob then fightMob(mob); continue end
		end

		if Config.autofarm.flowerRouting and fieldPart then
			local target = pickFlowerTarget(fieldPart, root.Position, activeField)
			if target and Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z).Magnitude > 6 then
				moveTo(target + Vector3.new(0, 3, 0))
			end
		end

		if Config.autofarm.collectTokens then
			for _, item in ipairs(Hooks.getCollectibles()) do
				if isStopped() or not Config.autofarm.enabled then break end
				if Config.autofarm.ignoreHoneyToken and string.find(string.lower(item.Name), "honey") then continue end
				local p = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart")
				if p and (p.Position - root.Position).Magnitude <= Config.autofarm.tokenRadius then
					moveTo(p.Position)
				end
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(math.max(Config.autofarm.digInterval, 30) / 1000)
		if isStopped() or not (Config.autofarm.enabled and Config.autofarm.autodig) or not Hooks.hasHive() then continue end
		local char = player.Character
		if not char then continue end
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool then
			local bt = player.Backpack:FindFirstChildOfClass("Tool")
			local _, hum = getRoot()
			if bt and hum then hum:EquipTool(bt); tool = bt end
		end
		if tool then tool:Activate() end
		Hooks.collectAction()
	end
end)

task.spawn(function()
	while task.wait(2) do
		if isStopped() or not Config.hive.autoclaim or Hooks.hasHive() then continue end
		local slots = { Config.hive.slot }
		if Config.hive.tryOtherSlots then
			for i = 1, 6 do if i ~= Config.hive.slot then table.insert(slots, i) end end
		end
		for _, slot in ipairs(slots) do
			if isStopped() then break end
			Hooks.claimHive(slot)
			task.wait(0.7)
			if Hooks.hasHive() then break end
		end
	end
end)

task.spawn(function()
	while task.wait(1) do
		if homeStatsLabel then
			local up = math.floor(os.clock() - Config.home.startedAt)
			local hr = up > 0 and math.floor((Config.home.sessionHoney / up) * 3600) or 0
			homeStatsLabel.Text = string.format("Uptime: %ds | Session Honey: %d | Honey/hr: %d", up, Config.home.sessionHoney, hr)
		end
		if isStopped() then continue end
		for _, refresh in ipairs(Refreshers) do refresh() end
	end
end)

task.spawn(function()
	while task.wait(2) do
		if isStopped() then continue end
		local b = Config.bosses
		if b.waitForBabyLove and not Hooks.hasBabyLove() then continue end
		if b.autoDemonMask and (b.killTunnelBear or b.killKingBeetle or b.killCommando or b.killAnt) then
			Hooks.equipMask("Demon Mask")
		end
		if b.autoStinger and (b.killVicious or b.killCoconutCrab or b.killStickBug) then
			Hooks.useActiveItem("Stinger")
		end
		if b.autoSaw and (b.killCoconutCrab or b.killStickBug) then
			Hooks.useActiveItem("Star Saw")
		end
		if b.autoOil and (b.killCoconutCrab or b.killMondo) then
			Hooks.useActiveItem("Oil")
		end
		if b.donateCloudVial and b.killWindy then Hooks.donateCloudVial() end
		if b.autoBuyAntPass and b.killAnt then Hooks.buyAntPass() end
		if b.autoSummonStick then Hooks.summonStickBug(b.stickUseTickets) end
		if Config.questModes.autoFeedBees then Hooks.feedBees() end
		if Config.questModes.autoLevelBees then Hooks.feedBeesLevel() end
		if Config.questModes.autoRoyalJelly then Hooks.useRoyalJelly() end
	end
end)

task.spawn(function()
	local lastGum = 0
	while task.wait(3) do
		if isStopped() then continue end
		local t, m, st = Config.toys, Config.misc, Config.stickers
		if t.enabled then
			if t.autoBooster then
				for k, on in pairs(t.boosters) do if on then Hooks.useBooster(k) end end
			end
			for k, on in pairs(t.dispensers) do if on then Hooks.claimDispenser(k) end end
			for k, on in pairs(t.memoryMatch) do if on then Hooks.playMemoryMatch(k) end end
			if t.windShrine.enabled then Hooks.donateWindShrine(t.windShrine.itemName, t.windShrine.amount) end
			if t.materials.enabled then
				if t.materials.gumdrops and os.clock() - lastGum >= math.max(t.materials.gumdropInterval, 5) then
					lastGum = os.clock(); Hooks.useMaterial("Gumdrops")
				end
				for _, pair in ipairs({
					{ "stinger", "Stinger" }, { "enzyme", "Enzyme" }, { "glue", "Glue" },
					{ "oil", "Oil" }, { "snowball", "Snowball" }, { "blueExtract", "Blue Extract" }, { "redExtract", "Red Extract" },
				}) do
					if t.materials[pair[1]] then Hooks.useMaterial(pair[2]) end
				end
			end
		end
		if st.stackerEnabled then Hooks.stackSticker(st.stackerMode) end
		if st.autoDelete then Hooks.deleteStickers() end
		if st.autoPrinter then Hooks.printSticker(st.printerEgg) end
		if st.collectHiveStickers then Hooks.collectHiveStickers() end
		if m.autoHoneyStorm then Hooks.triggerMisc("HoneyStorm") end
		if m.autoWealthClock then Hooks.triggerMisc("WealthClock") end
		if m.autoSamovar then Hooks.triggerMisc("Samovar") end
		if m.autoMeteor then Hooks.triggerMisc("Meteor") end
		if m.autoMoonAmulet then Hooks.rollAmulet("Moon", false) end
		if m.autoSSA then Hooks.rollAmulet("SSA", m.rollDoublePassive) end
		if Config.beequips.autoBuy then Hooks.manageBeequips("buy") end
		if Config.beequips.autoDelete then Hooks.manageBeequips("delete") end
		if Config.hiveRoll.autoRoyalJelly then Hooks.rollHive("rj") end
		if Config.hiveRoll.autoGiftedBasic then Hooks.rollHive("gifted_basic") end
		if Config.hiveRoll.autoMutation then Hooks.rollHive("mutation") end
		if Config.planters.autoCondenseNectar then Hooks.condenseNectar(Config.planters.condenseType) end
	end
end)

task.spawn(function()
	local lastWebhook = 0
	while task.wait(5) do
		if isStopped() then continue end
		if Config.rbc.enabled then Hooks.runRBC("tick") end
		if Config.webhook.enabled and Config.webhook.url ~= "" then
			if os.clock() - lastWebhook >= math.max(Config.webhook.interval, 1) * 60 then
				lastWebhook = os.clock()
				Hooks.sendWebhook(Config.webhook.url, { honey = Config.home.sessionHoney })
			end
		end
	end
end)

print("[AtlasStyleUI] Loaded.")
