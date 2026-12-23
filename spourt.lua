--==================================================
-- AUTO HOP SPROUT MOBILE
--==================================================

if not bus then

    local TS = game:GetService("TeleportService")

    -- Cấu hình
    local EXTRA = {}
    local USE_FRIENDS = true
    local AUTO_NEXT = false

    -- Lưu lịch sử server đã ghé
    local KEY = "SproutVisited_" .. tostring(game.PlaceId)

    local ok, seen = pcall(function()
        return TS:GetTeleportSetting(KEY)
    end)

    local here = string.lower(game.JobId)

    local ready = ok
        and here ~= ""
        and (
            seen == nil
            or type(seen) == "table"
        )

    if ready then
        seen = seen or {}

        seen[here] = true

        ready = pcall(function()
            TS:SetTeleportSetting(KEY, seen)
        end)
    end

    local enabled = ready
    local since = nil
    local version = 0

    local failed = {}
    local target = nil

    -- Cập nhật nút Hop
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

    -- Bật tắt Auto Hop
    hopBtn.Activated:Connect(function()

        if not ready or waiting > 0 then
            return
        end

        enabled = not enabled

        since = nil
        empty = false
        version = version + 1

        label(
            enabled
            and "Tìm Sprout"
            or "Hop tắt"
        )
    end)

    -- Dừng đếm thời gian khi tạm dừng
    pause.Activated:Connect(function()

        since = nil
        empty = false
        version = version + 1

    end)

    --==================================================
    -- KIỂM TRA SPROUT
    --==================================================

    local originalScan = scan

    scan = function()

        if target and waiting == 0 then
            target = nil
            label("Hop quá hạn")
        end

        local m, err = originalScan()

        empty = false

        -- Phát hiện Sprout
        if enabled and m and #m.items > 0 then

            since = nil

            enabled = AUTO_NEXT

            label("Đã thấy Sprout")

        -- Thiếu dữ liệu hoặc đang xử lý Sprout
        elseif not enabled
            or not m
            or not m.complete
            or s then

            since = nil

        else

            local now = os.clock()

            if not since then
                label("Chờ 12 giây")
            end

            since = since or now

            -- Chỉ Hop khi không có Sprout liên tục 12 giây
            empty = now - since >= 12

        end

        return m, err
    end

    --==================================================
    -- KIỂM TRA SERVER HỢP LỆ
    --==================================================

    local function usable(id)

        if type(id) ~= "string" or id == "" then
            return
        end

        id = string.lower(id)

        -- Không chọn server hiện tại
        -- Không chọn server đã ghé
        -- Không chọn server vừa chuyển thất bại

        if id ~= here
            and not seen[id]
            and (failed[id] or 0) <= os.clock() then

            return id
        end
    end

    --==================================================
    -- TÌM SERVER KHÁC
    --==================================================

    local function choose()

        -- Ưu tiên danh sách JobId có sẵn
        for _, id in ipairs(EXTRA) do

            local dest = usable(id)

            if dest then
                return dest
            end
        end

        if not USE_FRIENDS then
            return
        end

        -- Tìm server khác có bạn bè đang chơi
        local friends = me:GetFriendsInUniverseAsync()

        for _, row in ipairs(friends) do

            if tonumber(row.PlaceId) == game.PlaceId then

                local dest = usable(row.GameId)

                if dest then
                    return dest
                end
            end
        end
    end

    --==================================================
    -- XỬ LÝ LỖI CHUYỂN SERVER
    --==================================================

    local function failHop(msg)

        if target then
            failed[target] = os.clock() + 90
        end

        target = nil
        waiting = 0
        retry = os.clock() + 30

        label("Hop lỗi • 30s")

        warn("[Hop]", msg)
    end

    inbox = TS.TeleportInitFailed:Connect(
        function(p, result, msg, place)

            if p == me
                and place == game.PlaceId
                and target
                and waiting > 0 then

                failHop(
                    tostring(result)
                    .. " "
                    .. tostring(msg)
                )
            end
        end
    )

    --==================================================
    -- AUTO SERVER HOP
    --==================================================

    hop = function(reason)

        if reason ~= "empty"
            or not enabled
            or not empty
            or s then

            return
        end

        if waiting > 0 or os.clock() < retry then
            return
        end

        local v = version

        retry = os.clock() + 30

        label("Tìm server…")

        local success, dest = pcall(choose)

        -- Kiểm tra người chơi có tạm dừng không
        if not alive
            or not running
            or v ~= version
            or not enabled then

            return
        end

        -- Kiểm tra lại Sprout ngay trước khi chuyển
        local fresh = scan()

        if not fresh or not empty or s then
            return
        end

        if not success then
            return failHop(dest)
        end

        -- Không có server phù hợp thì ở lại
        if not dest then

            label("Chưa có đích")

            return
        end

        local char = me.Character

        if not char
            or lastHum.Parent ~= char
            or lastHum.Health <= 0 then

            return
        end

        target = dest

        waiting = os.clock() + 40

        failed[dest] = os.clock() + 90

        label("Đang chuyển…")

        local sent, err = pcall(function()

            TS:TeleportToPlaceInstance(
                game.PlaceId,
                dest,
                me
            )

        end)

        if not sent then
            failHop(err)
        end
    end
end
