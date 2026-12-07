local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local PlaceId = game.PlaceId
local JobId = game.JobId

-- Trạng thái mặc định của các tính năng
getgenv().AutoDig = true
getgenv().AutoCollectTokens = true
getgenv().UseTokenFilter = true
getgenv().AutoConvert = true
getgenv().AutoSproutHop = false -- Mặc định tắt để tránh nhảy server ngay khi mới mở menu

-- Danh sách Token cần lọc (Texture ID)
local TargetTokens = {
    ["1629547638"] = "Token Link",
    ["1472135114"] = "Honey Token",
    ["2028574353"] = "Treat",
    ["1471882621"] = "Royal Jelly",
    ["2504978518"] = "Glue",
    ["2542899798"] = "Glitter",
    ["2584584968"] = "Enzymes",
    ["2545746569"] = "Oil",
    ["1838129169"] = "Strawberry",
    ["1838129274"] = "Blueberry",
    ["1838129400"] = "Sunflower Seed",
    ["1838129517"] = "Pineapple",
    ["2319943273"] = "Star Jelly",
    ["3030569073"] = "Cloud Vial",
    ["3835877932"] = "Tropical Drink",
    ["1952682401"] = "Ticket"
}

-- Chống AFK
LocalPlayer.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

-- ==========================================
-- TẠO MENU ĐIỀU KHIỂN (GUI)
-- ==========================================
local function createMenu()
    local playerGui = LocalPlayer:WaitForChild("PlayerGui")
    local oldGui = playerGui:FindFirstChild("BSS_Helper_Menu")
    if oldGui then
        oldGui:Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "BSS_Helper_Menu"
    screenGui.ResetOnSpawn = false
    screenGui.Parent = playerGui

    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainFrame"
    mainFrame.Size = UDim2.new(0, 230, 0, 255)
    mainFrame.Position = UDim2.new(0, 20, 0.3, 0)
    mainFrame.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
    mainFrame.BorderSizePixel = 0
    mainFrame.Active = true
    mainFrame.Draggable = true
    mainFrame.Parent = screenGui

    local mainCorner = Instance.new("UICorner")
    mainCorner.CornerRadius = UDim.new(0, 10)
    mainCorner.Parent = mainFrame

    local titleBar = Instance.new("Frame")
    titleBar.Size = UDim2.new(1, 0, 0, 36)
    titleBar.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
    titleBar.BorderSizePixel = 0
    titleBar.Parent = mainFrame

    local titleCorner = Instance.new("UICorner")
    titleCorner.CornerRadius = UDim.new(0, 10)
    titleCorner.Parent = titleBar

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -40, 1, 0)
    titleLabel.Position = UDim2.new(0, 10, 0, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text = "BSS Control Menu"
    titleLabel.TextColor3 = Color3.fromRGB(255, 215, 64)
    titleLabel.TextSize = 14
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.Parent = titleBar

    local toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(0, 28, 0, 28)
    toggleBtn.Position = UDim2.new(1, -32, 0, 4)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(60, 65, 82)
    toggleBtn.Text = "-"
    toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    toggleBtn.TextSize = 16
    toggleBtn.Font = Enum.Font.GothamBold
    toggleBtn.Parent = titleBar

    local toggleCorner = Instance.new("UICorner")
    toggleCorner.CornerRadius = UDim.new(0, 6)
    toggleCorner.Parent = toggleBtn

    local listContainer = Instance.new("Frame")
    listContainer.Name = "ListContainer"
    listContainer.Size = UDim2.new(1, -16, 1, -46)
    listContainer.Position = UDim2.new(0, 8, 0, 42)
    listContainer.BackgroundTransparency = 1
    listContainer.Parent = mainFrame

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = listContainer

    local minimized = false
    toggleBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        listContainer.Visible = not minimized
        mainFrame.Size = minimized and UDim2.new(0, 230, 0, 36) or UDim2.new(0, 230, 0, 255)
        toggleBtn.Text = minimized and "+" or "-"
    end)

    local function addFeatureToggle(text, globalKey, order)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 0, 30)
        btn.LayoutOrder = order
        btn.BorderSizePixel = 0
        btn.TextSize = 12
        btn.Font = Enum.Font.GothamSemibold
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Parent = listContainer

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 6)
        corner.Parent = btn

        local function refreshVisual()
            local enabled = getgenv()[globalKey] == true
            btn.Text = text .. ": " .. (enabled and "ON" or "OFF")
            btn.BackgroundColor3 = enabled and Color3.fromRGB(46, 139, 87) or Color3.fromRGB(130, 48, 56)
        end

        refreshVisual()

        btn.MouseButton1Click:Connect(function()
            getgenv()[globalKey] = not (getgenv()[globalKey] == true)
            refreshVisual()
        end)
    end

    addFeatureToggle("Auto Dig", "AutoDig", 1)
    addFeatureToggle("Auto Tokens", "AutoCollectTokens", 2)
    addFeatureToggle("Token Filter", "UseTokenFilter", 3)
    addFeatureToggle("Auto Convert", "AutoConvert", 4)
    addFeatureToggle("Sprout Hop", "AutoSproutHop", 5)
end

createMenu()

-- ==========================================
-- CÁC HÀM XỬ LÝ TÍNH NĂNG
-- ==========================================
local function getCharacterParts()
    local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local hrp = char:WaitForChild("HumanoidRootPart")
    return char, hrp
end

local function isTargetToken(tokenPart)
    if not getgenv().UseTokenFilter then
        return true
    end
    for _, child in ipairs(tokenPart:GetChildren()) do
        if child:IsA("Decal") and child.Texture ~= "" then
            local assetId = string.match(child.Texture, "%d+")
            if assetId and TargetTokens[assetId] then
                return true
            end
        end
    end
    return false
end

local function findActiveSprout()
    local sproutsFolder = workspace:FindFirstChild("Sprouts")
    if sproutsFolder then
        for _, sprout in ipairs(sproutsFolder:GetChildren()) do
            if sprout:IsA("Model") or sprout:IsA("BasePart") then
                return sprout
            end
        end
    end
    return nil
end

local function serverHop()
    local url = string.format(
        "https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Desc&limit=100&excludeFullGames=true",
        tostring(PlaceId)
    )
    local ok, res = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and res then
        local decoded = HttpService:JSONDecode(res)
        if decoded and decoded.data then
            for _, srv in ipairs(decoded.data) do
                if srv.id ~= JobId and srv.playing < srv.maxPlayers then
                    TeleportService:TeleportToPlaceInstance(PlaceId, srv.id, LocalPlayer)
                    task.wait(5)
                    return
                end
            end
        end
    end
    TeleportService:Teleport(PlaceId, LocalPlayer)
end

-- 1. Auto Dig
task.spawn(function()
    while task.wait(0.1) do
        if getgenv().AutoDig then
            local char = LocalPlayer.Character
            local tool = char and char:FindFirstChildOfClass("Tool")
            if tool and tool:FindFirstChild("ClickEvent") then
                tool.ClickEvent:FireServer()
            end
        end
    end
end)

-- 2. Auto Collect Tokens (có lọc)
task.spawn(function()
    while task.wait(0.15) do
        if getgenv().AutoCollectTokens and workspace:FindFirstChild("Collectibles") then
            local _, hrp = getCharacterParts()
            for _, token in ipairs(workspace.Collectibles:GetChildren()) do
                if token:IsA("BasePart") and token.Transparency < 0.8 then
                    local dist = (hrp.Position - token.Position).Magnitude
                    if dist <= 70 and isTargetToken(token) then
                        hrp.CFrame = CFrame.new(token.Position)
                        task.wait(0.1)
                    end
                end
            end
        end
    end
end)

-- 3. Auto Convert khi đầy túi
task.spawn(function()
    while task.wait(1) do
        if getgenv().AutoConvert then
            local coreStats = LocalPlayer:FindFirstChild("CoreStats")
            local pollen = coreStats and coreStats:FindFirstChild("Pollen")
            local capacity = coreStats and coreStats:FindFirstChild("Capacity")
            if pollen and capacity and pollen.Value >= capacity.Value then
                local prevCollect = getgenv().AutoCollectTokens
                getgenv().AutoCollectTokens = false

                local _, hrp = getCharacterParts()
                local spawnPos = LocalPlayer:FindFirstChild("SpawnPos")
                if spawnPos and spawnPos.Value then
                    hrp.CFrame = spawnPos.Value * CFrame.new(0, 3, 0)
                    task.wait(1)
                    pcall(function()
                        ReplicatedStorage.Events.PlayerHiveCommand:FireServer("ToggleHoneyMaking")
                    end)
                    repeat
                        task.wait(1)
                    until pollen.Value <= 0 or not getgenv().AutoConvert
                    task.wait(2)
                end

                getgenv().AutoCollectTokens = prevCollect
            end
        end
    end
end)

-- 4. Sprout Hop
task.spawn(function()
    if not game:IsLoaded() then
        game.Loaded:Wait()
    end
    task.wait(3)

    while true do
        if getgenv().AutoSproutHop then
            local sprout = findActiveSprout()
            if sprout then
                local _, hrp = getCharacterParts()
                local targetPos = sprout:GetPivot().Position
                hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 5, 0))
                repeat
                    task.wait(1)
                until not sprout.Parent or not getgenv().AutoSproutHop
                task.wait(4)
            else
                serverHop()
                break
            end
        end
        task.wait(1)
    end
end)
