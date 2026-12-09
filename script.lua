local honeycombs = workspace:FindFirstChild("Honeycombs")
print("--- CHECK HONEYCOMBS ---")
print("workspace.Honeycombs:", honeycombs)

if honeycombs then
    for i, hive in ipairs(honeycombs:GetChildren()) do
        if i <= 3 then
            print("Hive:", hive:GetFullName(), "| Class:", hive.ClassName)
            for _, d in ipairs(hive:GetDescendants()) do
                if d:IsA("BasePart") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("ValueBase") then
                    local info = d.Name .. " [" .. d.ClassName .. "]"
                    if d:IsA("BasePart") then
                        info = info .. " Size=" .. tostring(d.Size) .. " Pos=" .. tostring(d.Position)
                    elseif d:IsA("ValueBase") then
                        info = info .. " Val=" .. tostring(d.Value)
                    end
                    print("  ->", info)
                end
            end
        end
    end
else
    for _, obj in ipairs(workspace:GetChildren()) do
        local low = string.lower(obj.Name)
        if string.find(low, "hive") or string.find(low, "honey") or string.find(low, "claim") then
            print("Workspace candidate:", obj.Name, obj.ClassName)
        end
    end
end
