local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
local HumanoidRootPart = Character:WaitForChild("HumanoidRootPart")

getgenv().AutoCollectTokens = true
getgenv().UseTokenFilter = true -- Bật/tắt chế độ lọc token

-- Danh sách ID hình ảnh (Texture ID) của các Token muốn nhặt
-- Bạn có thể thêm hoặc xóa bớt tùy mục đích farm
local TargetTokens = {
    ["1629547638"] = "Token Link",       -- Đồng xu liên kết (hút tất cả xu khác)
    ["1472135114"] = "Honey Token",      -- Đồng xu mật ong cơ bản
    ["2028574353"] = "Treat",            -- Bánh thưởng cho ong
    ["1471882621"] = "Royal Jelly",      -- Sữa ong chúa
    ["2504978518"] = "Glue",             -- Keo dán
    ["2542899798"] = "Glitter",          -- Kim tuyến
    ["2584584968"] = "Enzymes",          -- Enzyme
    ["2545746569"] = "Oil",              -- Dầu
    ["1838129169"] = "Strawberry",       -- Dâu tây
    ["1838129274"] = "Blueberry",        -- Việt quất
    ["1838129400"] = "Sunflower Seed",   -- Hạt hướng dương
    ["1838129517"] = "Pineapple",        -- Dứa
    ["2319943273"] = "Star Jelly",       -- Sữa ong chúa sao
    ["3030569073"] = "Cloud Vial",       -- Lọ mây
    ["3835877932"] = "Tropical Drink",   -- Nước nhiệt đới
    ["1952682401"] = "Ticket"            -- Vé (Ticket)
}

-- Hàm kiểm tra xem token có nằm trong danh sách cần nhặt không
local function isTargetToken(tokenPart)
    if not getgenv().UseTokenFilter then
        return true -- Nếu tắt bộ lọc thì nhặt tất cả
    end

    -- Trong BSS, mặt đồng xu hiển thị qua đối tượng Decal (thường nằm ở mặt Front hoặc Back)
    for _, child in ipairs(tokenPart:GetChildren()) do
        if child:IsA("Decal") and child.Texture ~= "" then
            -- Tách lấy dãy số ID từ chuỗi "rbxassetid://1629547638" hoặc link web
            local assetId = string.match(child.Texture, "%d+")
            if assetId and TargetTokens[assetId] then
                return true, TargetTokens[assetId]
            end
        end
    end
    return false
end

-- Vòng lặp quét và nhặt Token
task.spawn(function()
    while task.wait(0.15) do
        if getgenv().AutoCollectTokens and workspace:FindFirstChild("Collectibles") then
            for _, token in ipairs(workspace.Collectibles:GetChildren()) do
                -- Kiểm tra token còn tồn tại (Transparency < 0.8 là chưa biến mất)
                if token:IsA("BasePart") and token.Transparency < 0.8 then
                    local distance = (HumanoidRootPart.Position - token.Position).Magnitude
                    
                    -- Chỉ xét các token trong bán kính 70 studs
                    if distance <= 70 then
                        local shouldCollect, tokenName = isTargetToken(token)
                        if shouldCollect then
                            -- Di chuyển tới vị trí token
                            HumanoidRootPart.CFrame = CFrame.new(token.Position)
                            task.wait(0.1)
                        end
                    end
                end
            end
        end
    end
end)
