-- ==========================================
-- H HUB - RNG FIGHTS AUTOFARM, MULTI-TARGET AUTO ROLL & ANTIBAN (PATCHED & IMPROVED)
-- ==========================================

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
if not player then return end

local playerGui = player:WaitForChild("PlayerGui", 10)
if not playerGui then return end

-- Hệ thống quản lý kết nối và task trung tâm (Cleanup an toàn)
local activeConnections = {}
local activeTasks = {}

local function addConnection(key, conn)
    if activeConnections[key] then
        pcall(function() activeConnections[key]:Disconnect() end)
    end
    activeConnections[key] = conn
    return conn
end

local function disconnectKey(key)
    if activeConnections[key] then
        pcall(function() activeConnections[key]:Disconnect() end)
        activeConnections[key] = nil
    end
end

local function addTask(key, t)
    if activeTasks[key] then
        pcall(function() task.cancel(activeTasks[key]) end)
    end
    activeTasks[key] = t
    return t
end

local function cancelTaskKey(key)
    if activeTasks[key] then
        pcall(function() task.cancel(activeTasks[key]) end)
        activeTasks[key] = nil
    end
end

-- Lưu trạng thái ban đầu của môi trường để khôi phục chuẩn xác
local originalLightingValues = {
    GlobalShadows = Lighting.GlobalShadows,
    FogEnd = Lighting.FogEnd,
    FogStart = Lighting.FogStart,
    Brightness = Lighting.Brightness,
    Technology = Lighting.Technology
}

local function cleanupAll()
    for key, conn in pairs(activeConnections) do
        pcall(function() conn:Disconnect() end)
        activeConnections[key] = nil
    end

    for key, t in pairs(activeTasks) do
        pcall(function() task.cancel(t) end)
        activeTasks[key] = nil
    end

    -- Khôi phục Lighting ban đầu
    pcall(function()
        Lighting.GlobalShadows = originalLightingValues.GlobalShadows
        Lighting.FogEnd = originalLightingValues.FogEnd
        Lighting.FogStart = originalLightingValues.FogStart
        Lighting.Brightness = originalLightingValues.Brightness
        Lighting.Technology = originalLightingValues.Technology
    end)
end

-- 1. Dọn GUI cũ hoàn toàn
pcall(function()
    local old1 = playerGui:FindFirstChild("AutoFarmHubGui")
    if old1 then old1:Destroy() end
    if typeof(gethui) == "function" then
        local hui = gethui()
        if hui then
            local oldHui1 = hui:FindFirstChild("AutoFarmHubGui")
            if oldHui1 then oldHui1:Destroy() end
        end
    end
end)

-- 2. Tạo ScreenGui An Toàn có kiểm tra
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AutoFarmHubGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local guiParent = playerGui
pcall(function()
    if typeof(gethui) == "function" then
        local hui = gethui()
        if hui then guiParent = hui end
    end
end)
screenGui.Parent = guiParent

if not screenGui.Parent then
    screenGui.Parent = playerGui
end

-- Trạng thái Hệ thống
local tpEnabled = false
local walkEnabled = false
local jumpEnabled = false
local noclipEnabled = false
local invisibleEnabled = false
local flyEnabled = false
local infJumpEnabled = false
local espEnabled = false
local fpsEnabled = false
local gravityEnabled = false
local autoPressButtonEnabled = false
local fixLagEnabled = false
local hideMapOthersEnabled = false
local muteAllSoundsEnabled = false

-- Trạng thái Antiban & Server Hop & Auto Roll
local autoServerHopEnabled = false
local adminDetectorEnabled = true
local autoRollEnabled = false

-- Danh sách toàn bộ sức mạnh RNG Fights (từ thường -> cao cấp -> sự kiện/hiếm)
local allRngAttacks = {
    "Punch", "Slap", "Laser", "Shockwave", "Rage", "Get Out", "Streak",
    "Rapid Fire", "Phase", "Nope", "Party", "Rock", "UltraPunch", "Orbital Strike",
    "Nani", "Bounty", "Randomized",
    -- Từ Ultra Instinct (1/150) trở lên + các chiêu sự kiện / cuối bảng:
    "Ultra Instinct", "Cloned", "Cyborg", "Time God",
    "360-NoScope", "Divinity", "SuperCharged", "Supernova", "Gravity", "Hacker",
    "D E A T H", "Singularity", "Eternal", "E R R O R", "Present", "Ghost",
    "Reverse", "Hellfire", "Reaper", "Nuke"
}

local DEFAULT_START_ATTACK = "Ultra Instinct"
local selectedAttacksMap = {}

local function initDefaultSelectedAttacks()
    selectedAttacksMap = {}
    local startSelecting = false
    for _, atkName in ipairs(allRngAttacks) do
        if string.lower(atkName) == string.lower(DEFAULT_START_ATTACK) then
            startSelecting = true
        end
        if startSelecting then
            selectedAttacksMap[atkName] = true
        end
    end
end
initDefaultSelectedAttacks()

-- Cấu hình mặc định & giới hạn an toàn
local tpSpeed = 0.15
local walkSpeed = 35
local jumpPower = 25
local flySpeed = 100
local customGravity = 196.2
local coinName = "Coin"
local autoPressRadius = 15
local autoPressDelay = 0.1

local espColor = Color3.fromRGB(255, 0, 0)
local currentThemeColor = Color3.fromRGB(35, 35, 45)
local currentTextColor = Color3.fromRGB(255, 255, 255)
local currentLang = "VI"

local themeButtons = {}
local textElements = {}
local GLOBAL_FONT = Enum.Font.GothamBold

local translations = {
    EN = {
        title = "H HUB - RNG Fights",
        tabMain = "Main", tabRoll = "Auto Roll", tabEsp = "ESP", tabFixLag = "Fix Lag", tabMisc = "Settings", tabExperimental = "Exp",
        tpSpd = "TP Speed (s):", walkSpd = "Walk Speed:", flySpd = "Fly Speed:",
        jumpSpd = "Jump Power:", gravSpd = "Gravity:",
        tpBtn = "Auto TP Coins", walkBtn = "Custom Speed", jumpBtn = "Custom Jump",
        flyBtn = "Fly Mode", gravBtn = "Custom Gravity", noclipBtn = "Noclip Pass-Wall",
        invisBtn = "Invisibility", infJumpBtn = "Infinite Jump",
        autoEquipBtn = "Equip Items", godBtn = "⚡ God Mode Panel",
        espBtn = "ESP Wallhack", fpsBtn = "Display FPS",
        autoPressRadiusLabel = "Click Button Range:", autoPressDelayLabel = "Click Delay (s):",
        autoPressBtn = "Auto Click Buttons", fixLagBtn = "Ultra Fix Lag",
        hideMapBtn = "Hide Map & Players", muteSoundsBtn = "Mute Sounds",
        espColorLabel = "ESP Color:", boardColorLabel = "Board Background Color:",
        themeLabel = "UI Button Color:", textLabel = "UI Text Color:", langLabel = "Language:",
        rejoinBtn = "Rejoin", serverHopBtn = "Server Hop", on = "ON", off = "OFF",
        specBtnToggle = "👁️ Spectate Mode",
        autoHopBtn = "Auto Server Hop (20m)", adminDetectBtn = "Anti-Admin Detector",
        autoRollBtn = "Auto Roll (Stop on Match)", rollOnceBtn = "Roll 1 Time", rollTargetLabel = "Selected: ",
        specClose = "Close Spectate", noOtherPlayers = "No other players found!",
        selectorHeader = "Select Target Attacks", clearAllSelection = "Clear All Selection"
    },
    VI = {
        title = "H HUB - RNG Fights",
        tabMain = "Chính", tabRoll = "Quay Sức Mạnh", tabEsp = "Người chơi/ESP", tabFixLag = "Fix Lag", tabMisc = "Cài đặt", tabExperimental = "Thử nghiệm",
        tpSpd = "Tốc độ TP (giây):", walkSpd = "Tốc độ Đi bộ:", flySpd = "Tốc độ Bay:",
        jumpSpd = "Độ Cao Nhảy:", gravSpd = "Trọng Lực Game:",
        tpBtn = "Auto TP Nhặt Xu", walkBtn = "Chỉnh Tốc Độ Đi", jumpBtn = "Chỉnh Độ Nhảy",
        flyBtn = "Chế Độ Bay", gravBtn = "Trọng Lực Tùy Chỉnh", noclipBtn = "Đi Xuyên Tường (Noclip)",
        invisBtn = "Tàng Hình Nhìn Thấy", infJumpBtn = "Nhảy Vô Hạn",
        autoEquipBtn = "Trang Bị Đồ", godBtn = "⚡ Bảng God Mode (Bất Tử)",
        espBtn = "ESP Nhìn Xuyên Tường", fpsBtn = "Hiển Thị FPS",
        autoPressRadiusLabel = "Bán kính Click Nút:", autoPressDelayLabel = "Tốc độ Click Nút (s):",
        autoPressBtn = "Auto Click Nút", fixLagBtn = "Siêu Giảm Lag (Max FPS)",
        hideMapBtn = "Ẩn Bản Đồ & Người Khác", muteSoundsBtn = "Tắt Âm Thanh Game",
        espColorLabel = "Màu ESP Xuyên Tường:", boardColorLabel = "Màu Bảng Điều Khiển:",
        themeLabel = "Màu Nút Giao Diện:", textLabel = "Màu Chữ Giao Diện:",
        langLabel = "Ngôn ngữ / Language:", rejoinBtn = "Vào Lại Server",
        serverHopBtn = "Đổi Server Khác", on = "BẬT", off = "TẮT",
        specBtnToggle = "👁️ Chế Độ Spectate",
        autoHopBtn = "Tự Động Đổi Server (20p)", adminDetectBtn = "Phát Hiện Admin (Antiban)",
        autoRollBtn = "Auto Roll (Dừng Khi Trúng)", rollOnceBtn = "Quay 1 Lần", rollTargetLabel = "Đã chọn: ",
        specClose = "Đóng Spectate", noOtherPlayers = "Không có người chơi khác!",
        selectorHeader = "Chọn Nhiều Sức Mạnh Mục Tiêu", clearAllSelection = "Bỏ chọn tất cả"
    }
}

-- ==========================================
-- HỆ THỐNG CẢNH BÁO AN TOÀN (ANTIBAN)
-- ==========================================

local banWarningPopup = Instance.new("Frame")
banWarningPopup.Size = UDim2.fromOffset(340, 150)
banWarningPopup.Position = UDim2.new(0.5, -170, 0.35, -75)
banWarningPopup.BackgroundColor3 = Color3.fromRGB(25, 20, 25)
banWarningPopup.BorderSizePixel = 0
banWarningPopup.Visible = false
banWarningPopup.ZIndex = 99999
banWarningPopup.Parent = screenGui
Instance.new("UICorner", banWarningPopup).CornerRadius = UDim.new(0, 10)
local bwStroke = Instance.new("UIStroke"); bwStroke.Color = Color3.fromRGB(255, 50, 50); bwStroke.Thickness = 2; bwStroke.Parent = banWarningPopup

local bwTitle = Instance.new("TextLabel")
bwTitle.Size = UDim2.new(1, 0, 0, 35); bwTitle.BackgroundTransparency = 1; bwTitle.Text = "⚠️ CẢNH BÁO: BẠN CÓ THỂ BỊ BAN"
bwTitle.TextColor3 = Color3.fromRGB(255, 60, 60); bwTitle.Font = GLOBAL_FONT; bwTitle.TextSize = 13; bwTitle.Parent = banWarningPopup

local bwDesc = Instance.new("TextLabel")
bwDesc.Size = UDim2.new(1, -20, 0, 55); bwDesc.Position = UDim2.new(0, 10, 0, 35); bwDesc.BackgroundTransparency = 1
bwDesc.Text = "Thông số vượt ngưỡng an toàn! Bạn có thể bị ban khỏi game."
bwDesc.TextColor3 = Color3.fromRGB(255, 255, 255); bwDesc.Font = GLOBAL_FONT; bwDesc.TextSize = 11; bwDesc.TextWrapped = true; bwDesc.Parent = banWarningPopup

local bwBtnConfirm = Instance.new("TextButton")
bwBtnConfirm.Size = UDim2.new(0, 145, 0, 30); bwBtnConfirm.Position = UDim2.new(0, 15, 1, -40); bwBtnConfirm.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
bwBtnConfirm.Text = "Bật luôn"; bwBtnConfirm.TextColor3 = Color3.fromRGB(255, 255, 255); bwBtnConfirm.Font = GLOBAL_FONT; bwBtnConfirm.TextSize = 12; bwBtnConfirm.Parent = banWarningPopup
Instance.new("UICorner", bwBtnConfirm).CornerRadius = UDim.new(0, 6)

local bwBtnCancel = Instance.new("TextButton")
bwBtnCancel.Size = UDim2.new(0, 145, 0, 30); bwBtnCancel.Position = UDim2.new(1, -160, 1, -40); bwBtnCancel.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
bwBtnCancel.Text = "Thôi (Tắt)"; bwBtnCancel.TextColor3 = Color3.fromRGB(255, 255, 255); bwBtnCancel.Font = GLOBAL_FONT; bwBtnCancel.TextSize = 12; bwBtnCancel.Parent = banWarningPopup
Instance.new("UICorner", bwBtnCancel).CornerRadius = UDim.new(0, 6)

local pendingActionCallback = nil
local pendingCancelCallback = nil

bwBtnConfirm.MouseButton1Click:Connect(function()
    banWarningPopup.Visible = false
    if pendingActionCallback then
        pendingActionCallback(true)
        pendingActionCallback = nil
        pendingCancelCallback = nil
    end
end)

bwBtnCancel.MouseButton1Click:Connect(function()
    banWarningPopup.Visible = false
    if pendingCancelCallback then pendingCancelCallback() end
    pendingActionCallback = nil
    pendingCancelCallback = nil
end)

local function checkSafetyThreshold(typeStr, value, applyCallback, cancelCallback)
    if (typeStr == "walk" and value > 50) or (typeStr == "jump" and value > 30) then
        banWarningPopup.Visible = true
        bwDesc.Text = "Cảnh báo: " .. (typeStr == "walk" and "Tốc độ đi (" .. value .. " > 50)" or "Độ cao nhảy (" .. value .. " > 30)") .. ". Bạn có thể bị ban!"
        pendingActionCallback = applyCallback
        pendingCancelCallback = cancelCallback
        return false
    else
        applyCallback(true)
        return true
    end
end

-- ==========================================
-- HỆ THỐNG SERVER HOP & ANTIBAN
-- ==========================================

local function serverHopFiltered()
    task.spawn(function()
        local placeId = game.PlaceId
        local url = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100"
        local ok, result = pcall(function() return HttpService:JSONDecode(game:HttpGet(url)) end)
        if ok and result and result.data then
            for _, server in ipairs(result.data) do
                if server.id ~= game.JobId and server.playing >= 5 and server.playing < server.maxPlayers then
                    pcall(function() TeleportService:TeleportToPlaceInstance(placeId, server.id, player) end)
                    return
                end
            end
        end
        pcall(function() TeleportService:Teleport(placeId, player) end)
    end)
end

local alertPopup = Instance.new("Frame")
alertPopup.Size = UDim2.fromOffset(320, 140)
alertPopup.Position = UDim2.new(0.5, -160, 0.3, -70)
alertPopup.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
alertPopup.BorderSizePixel = 0
alertPopup.Visible = false
alertPopup.ZIndex = 99999
alertPopup.Parent = screenGui
Instance.new("UICorner", alertPopup).CornerRadius = UDim.new(0, 10)
local alertStroke = Instance.new("UIStroke"); alertStroke.Color = Color3.fromRGB(255, 100, 100); alertStroke.Thickness = 2; alertStroke.Parent = alertPopup

local alertTitle = Instance.new("TextLabel")
alertTitle.Size = UDim2.new(1, 0, 0, 35); alertTitle.BackgroundTransparency = 1; alertTitle.Text = "⚠️ CẢNH BÁO BẢO MẬT"
alertTitle.TextColor3 = Color3.fromRGB(255, 80, 80); alertTitle.Font = GLOBAL_FONT; alertTitle.TextSize = 14; alertTitle.Parent = alertPopup

local alertDesc = Instance.new("TextLabel")
alertDesc.Size = UDim2.new(1, -20, 0, 50); alertDesc.Position = UDim2.new(0, 10, 0, 35); alertDesc.BackgroundTransparency = 1
alertDesc.Text = "Sắp tiến hành chuyển server..."
alertDesc.TextColor3 = Color3.fromRGB(255, 255, 255); alertDesc.Font = GLOBAL_FONT; alertDesc.TextSize = 12; alertDesc.TextWrapped = true; alertDesc.Parent = alertPopup

local btnNow = Instance.new("TextButton")
btnNow.Size = UDim2.new(0, 135, 0, 30); btnNow.Position = UDim2.new(0, 15, 1, -40); btnNow.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
btnNow.Text = "Chuyển ngay"; btnNow.TextColor3 = Color3.fromRGB(255, 255, 255); btnNow.Font = GLOBAL_FONT; btnNow.TextSize = 12; btnNow.Parent = alertPopup
Instance.new("UICorner", btnNow).CornerRadius = UDim.new(0, 6)

local btnIgnore = Instance.new("TextButton")
btnIgnore.Size = UDim2.new(0, 135, 0, 30); btnIgnore.Position = UDim2.new(1, -150, 1, -40); btnIgnore.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
btnIgnore.Text = "Kệ"; btnIgnore.TextColor3 = Color3.fromRGB(255, 255, 255); btnIgnore.Font = GLOBAL_FONT; btnIgnore.TextSize = 12; btnIgnore.Parent = alertPopup
Instance.new("UICorner", btnIgnore).CornerRadius = UDim.new(0, 6)

local alertActiveAction = nil
btnNow.MouseButton1Click:Connect(function()
    alertPopup.Visible = false
    cancelTaskKey("AlertCountdownTask")
    if alertActiveAction then alertActiveAction() end
end)
btnIgnore.MouseButton1Click:Connect(function()
    alertPopup.Visible = false
    cancelTaskKey("AlertCountdownTask")
end)

local function showAlertPopup(titleTextStr, descTextStr, actionCallback, countdownSec)
    alertTitle.Text = titleTextStr
    alertDesc.Text = descTextStr
    alertActiveAction = actionCallback
    alertPopup.Visible = true

    if countdownSec then
        addTask("AlertCountdownTask", task.spawn(function()
            for i = countdownSec, 1, -1 do
                if not alertPopup.Visible then break end
                alertDesc.Text = descTextStr .. " (" .. i .. "s)"
                task.wait(1)
            end
            if alertPopup.Visible then
                alertPopup.Visible = false
                if alertActiveAction then alertActiveAction() end
            end
            activeTasks["AlertCountdownTask"] = nil
        end))
    end
end

addTask("AutoServerHopLoop", task.spawn(function()
    while true do
        task.wait(1170)
        if autoServerHopEnabled then
            showAlertPopup("⚠️ CHUYỂN SERVER ĐỊNH KỲ", "Sắp tiến hành chuyển sang server mới để tránh quét bảo mật!", serverHopFiltered, 30)
        else
            task.wait(30)
        end
    end
end))

local function isAdminOrDev(p)
    if not p then return false end
    local success, isMember = pcall(function() return p:IsInGroup(12000000) end)
    if success and isMember then return true end
    if p.UserId == game.CreatorId then return true end
    local nameLower = p.Name:lower()
    local displayLower = p.DisplayName:lower()
    if nameLower:find("admin") or nameLower:find("owner") or nameLower:find("developer") or
       displayLower:find("admin") or displayLower:find("owner") or displayLower:find("dev") then
        return true
    end
    return false
end

addTask("AdminDetectLoop", task.spawn(function()
    while true do
        task.wait(5)
        if adminDetectorEnabled then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= player and isAdminOrDev(p) then
                    showAlertPopup("🚨 PHÁT HIỆN ADMIN TRONG SERVER!", "Hiện đang có admin (" .. p.Name .. ") trong server. Chuyển đổi bảo mật khẩn cấp...", serverHopFiltered, 10)
                    break
                end
            end
        end
    end
end))

-- ==========================================
-- LOGIC AUTO ROLL ĐA MỤC TIÊU (PATCHED)
-- ==========================================

local function hasSelectedAttack()
    local countSelected = 0
    for _, selected in pairs(selectedAttacksMap) do
        if selected then
            countSelected += 1
        end
    end

    -- Không chọn mục tiêu thì quay tự do, chỉ dừng khi chết hoặc tắt thủ công.
    if countSelected == 0 then
        return false
    end

    local function checkContainer(container)
        if not container then
            return false
        end

        for _, item in ipairs(container:GetChildren()) do
            local itemName = string.lower(item.Name)
            for targetName, isSelected in pairs(selectedAttacksMap) do
                if isSelected then
                    local wantedName = string.lower(targetName)
                    if itemName == wantedName or string.find(itemName, wantedName, 1, true) then
                        return true
                    end
                end
            end
        end

        return false
    end

    return checkContainer(player:FindFirstChildOfClass("Backpack"))
        or checkContainer(player.Character)
end

-- Trả về true nếu RemoteEvent tồn tại và gửi yêu cầu thành công.
local function fireGenerateAttackRandom()
    local eventsFolder = ReplicatedStorage:FindFirstChild("EventsFolder")
    local generateEvent = eventsFolder and eventsFolder:FindFirstChild("GenerateAttack")

    if not generateEvent or not generateEvent:IsA("RemoteEvent") then
        warn("[H HUB] Không tìm thấy RemoteEvent EventsFolder.GenerateAttack.")
        return false
    end

    local ok, err = pcall(function()
        generateEvent:FireServer("Random")
    end)

    if not ok then
        warn("[H HUB] Gửi yêu cầu Auto Roll thất bại: " .. tostring(err))
        return false
    end

    return true
end

local autoRollRefreshUI = nil
local autoRollGeneration = 0
local autoRollDeathConnection = nil
local autoRollRemovingConnection = nil
local autoRollCharacter = nil

local function disconnectAutoRollDeathSignals()
    if autoRollDeathConnection then
        autoRollDeathConnection:Disconnect()
        autoRollDeathConnection = nil
    end

    if autoRollRemovingConnection then
        autoRollRemovingConnection:Disconnect()
        autoRollRemovingConnection = nil
    end

    autoRollCharacter = nil
end

local function stopAutoRoll()
    -- Tăng mã phiên để mọi vòng lặp cũ tự thoát, kể cả khi đang chờ task.wait().
    autoRollGeneration += 1
    autoRollEnabled = false
    activeTasks["AutoRollTask"] = nil
    disconnectAutoRollDeathSignals()

    if autoRollRefreshUI then
        pcall(autoRollRefreshUI, false)
    end
end

local function toggleAutoRoll(state)
    if not state then
        stopAutoRoll()
        return
    end

    -- Dừng phiên trước để không tạo hai vòng Auto Roll chạy chồng nhau.
    stopAutoRoll()

    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")

    -- Không cho bật Auto Roll khi chưa có nhân vật sống.
    if not character or not humanoid or humanoid.Health <= 0 then
        autoRollEnabled = false
        if autoRollRefreshUI then
            pcall(autoRollRefreshUI, false)
        end
        warn("[H HUB] Auto Roll chưa bật: nhân vật chưa xuất hiện hoặc đã chết.")
        return
    end

    autoRollGeneration += 1
    local thisGeneration = autoRollGeneration
    autoRollCharacter = character
    autoRollEnabled = true

    if autoRollRefreshUI then
        pcall(autoRollRefreshUI, true)
    end

    -- Dừng ngay khi Humanoid chết.
    autoRollDeathConnection = humanoid.Died:Connect(function()
        if autoRollGeneration == thisGeneration then
            stopAutoRoll()
            warn("[H HUB] Auto Roll đã tự dừng vì nhân vật chết.")
        end
    end)

    -- Cũng dừng nếu nhân vật bị gỡ khỏi Workspace / bắt đầu respawn.
    autoRollRemovingConnection = player.CharacterRemoving:Connect(function(removingCharacter)
        if removingCharacter == character and autoRollGeneration == thisGeneration then
            stopAutoRoll()
        end
    end)

    local worker = task.spawn(function()
        -- Nhường một nhịp để worker được lưu vào activeTasks trước khi chạy logic.
        task.wait()

        while autoRollEnabled and autoRollGeneration == thisGeneration do
            -- Kiểm tra sống trước MỖI lần gửi yêu cầu.
            if player.Character ~= character or not character.Parent or humanoid.Health <= 0 then
                if autoRollGeneration == thisGeneration then
                    stopAutoRoll()
                end
                return
            end

            local foundTarget = false
            local checkOK, checkResult = pcall(hasSelectedAttack)
            if checkOK then
                foundTarget = checkResult
            else
                warn("[H HUB] Lỗi kiểm tra sức mạnh: " .. tostring(checkResult))
                stopAutoRoll()
                return
            end

            if foundTarget then
                stopAutoRoll()
                return
            end

            -- Kiểm tra mã phiên và máu lần nữa ngay trước khi gửi.
            if not autoRollEnabled
                or autoRollGeneration ~= thisGeneration
                or player.Character ~= character
                or humanoid.Health <= 0 then
                if autoRollGeneration == thisGeneration then
                    stopAutoRoll()
                end
                return
            end

            if not fireGenerateAttackRandom() then
                stopAutoRoll()
                return
            end

            task.wait(0.45)
        end
    end)

    activeTasks["AutoRollTask"] = worker
end

-- Các tính năng phụ trợ
local allEquipItems = {"PieThrow","SmallPotion","GiantPotion","GhostPotion","Healing","GravityPotion","Bloxiade","ClownBomb"}
local function equipItemsOnce()
    task.spawn(function()
        local equipEvent = ReplicatedStorage:FindFirstChild("Equip")
        if not equipEvent or not equipEvent:IsA("RemoteEvent") then return end
        for _, item in ipairs(allEquipItems) do pcall(function() equipEvent:FireServer("UNEQUIP", item) end); task.wait(0.03) end
        task.wait(0.2)
        for _, item in ipairs(allEquipItems) do pcall(function() equipEvent:FireServer("EQUIP", item) end); task.wait(0.03) end
    end)
end

local hiddenObjects, mutedSounds = {}, {}

local function toggleMuteAllSounds(state)
    muteAllSoundsEnabled = state
    if state then
        for _, v in ipairs(game:GetDescendants()) do
            if v:IsA("Sound") then
                mutedSounds[v] = v.Volume
                v.Volume = 0
            end
        end
        addConnection("MuteSoundDescendantAdded", game.DescendantAdded:Connect(function(v)
            if muteAllSoundsEnabled and v:IsA("Sound") then
                mutedSounds[v] = v.Volume
                v.Volume = 0
            end
        end))
    else
        disconnectKey("MuteSoundDescendantAdded")
        for sound, origVol in pairs(mutedSounds) do
            if sound and sound.Parent then pcall(function() sound.Volume = origVol end) end
        end
        mutedSounds = {}
    end
end

local function toggleHideMapAndOthers(state)
    hideMapOthersEnabled = state
    local char = player.Character
    local backpack = player:FindFirstChild("Backpack")
    if state then
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v ~= char and not (char and v:IsDescendantOf(char)) and v ~= backpack and not (backpack and v:IsDescendantOf(backpack)) then
                if v:IsA("BasePart") then
                    hiddenObjects[v] = v.LocalTransparencyModifier
                    v.LocalTransparencyModifier = 1
                end
            end
        end
        addConnection("HideMapDescendantAdded", Workspace.DescendantAdded:Connect(function(v)
            local curChar = player.Character
            local curBackpack = player:FindFirstChild("Backpack")
            if hideMapOthersEnabled and v:IsA("BasePart")
                and v ~= curChar and not (curChar and v:IsDescendantOf(curChar))
                and v ~= curBackpack and not (curBackpack and v:IsDescendantOf(curBackpack)) then
                hiddenObjects[v] = v.LocalTransparencyModifier
                v.LocalTransparencyModifier = 1
            end
        end))
    else
        disconnectKey("HideMapDescendantAdded")
        for obj, originalVal in pairs(hiddenObjects) do
            if obj and obj.Parent and obj:IsA("BasePart") then obj.LocalTransparencyModifier = originalVal end
        end
        hiddenObjects = {}
    end
end

local function toggleFixLag(state)
    fixLagEnabled = state
    if state then
        pcall(function()
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 9e9; Lighting.FogStart = 9e9
            Lighting.Brightness = 1
            Lighting.Technology = Enum.Technology.Compatibility
        end)
    else
        pcall(function()
            Lighting.GlobalShadows = originalLightingValues.GlobalShadows
            Lighting.FogEnd = originalLightingValues.FogEnd
            Lighting.FogStart = originalLightingValues.FogStart
            Lighting.Brightness = originalLightingValues.Brightness
            Lighting.Technology = originalLightingValues.Technology
        end)
    end
end

local function rejoinServer()
    pcall(function()
        if #Players:GetPlayers() <= 1 then TeleportService:Teleport(game.PlaceId, player)
        else TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player) end
    end)
end

local function toggleAutoPressButton(state)
    autoPressButtonEnabled = state
    if state then
        addTask("AutoPressButtonTask", task.spawn(function()
            while autoPressButtonEnabled do
                pcall(function()
                    local char = player.Character
                    local root = char and char:FindFirstChild("HumanoidRootPart")
                    if root then
                        for _, v in ipairs(Workspace:GetDescendants()) do
                            if not autoPressButtonEnabled then break end
                            local pos = v:IsA("BasePart") and v.Position or (v:IsA("PVInstance") and v:GetPivot().Position)
                            if pos and (root.Position - pos).Magnitude <= autoPressRadius then
                                if v:IsA("ClickDetector") and fireclickdetector then fireclickdetector(v)
                                elseif v:IsA("ProximityPrompt") and fireproximityprompt then fireproximityprompt(v) end
                            end
                        end
                    end
                end)
                task.wait(math.max(autoPressDelay, 0.05))
            end
            activeTasks["AutoPressButtonTask"] = nil
        end))
    else
        cancelTaskKey("AutoPressButtonTask")
    end
end

local originalHipHeight
local function toggleNoclip(state)
    noclipEnabled = state
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if state then
        if humanoid and not originalHipHeight then originalHipHeight = humanoid.HipHeight; humanoid.HipHeight = originalHipHeight + 0.5 end
        addConnection("NoclipLoop", RunService.Stepped:Connect(function()
            local char = player.Character
            if char then
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") then part.CanCollide = false end
                end
            end
        end))
    else
        disconnectKey("NoclipLoop")
        if humanoid and originalHipHeight then humanoid.HipHeight = originalHipHeight; originalHipHeight = nil end
    end
end

local savedTransparencies = {}
local function toggleInvisibility(state)
    invisibleEnabled = state
    if state then
        savedTransparencies = {}
        addConnection("InvisLoop", RunService.RenderStepped:Connect(function()
            local char = player.Character
            if char then
                for _, child in ipairs(char:GetDescendants()) do
                    if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
                        if savedTransparencies[child] == nil then
                            savedTransparencies[child] = child.Transparency
                        end
                        child.Transparency = 1
                    end
                end
            end
        end))
    else
        disconnectKey("InvisLoop")
        for child, transp in pairs(savedTransparencies) do
            if child and child.Parent then child.Transparency = transp end
        end
        savedTransparencies = {}
    end
end

local function removeFlyInstances(character)
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")
    if rootPart then
        local bg = rootPart:FindFirstChild("FlyGyro")
        local bv = rootPart:FindFirstChild("FlyVelocity")
        if bg then bg:Destroy() end
        if bv then bv:Destroy() end
    end
end

local function toggleFly(state)
    flyEnabled = state
    local character = player.Character
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if state then
        if not character or not rootPart or not humanoid then return end
        removeFlyInstances(character)
        humanoid.PlatformStand = true
        local bg = Instance.new("BodyGyro")
        bg.Name = "FlyGyro"; bg.P = 9e4; bg.MaxTorque = Vector3.new(9e4, 9e4, 9e4); bg.CFrame = rootPart.CFrame; bg.Parent = rootPart
        local bv = Instance.new("BodyVelocity")
        bv.Name = "FlyVelocity"; bv.Velocity = Vector3.zero; bv.MaxForce = Vector3.new(9e4, 9e4, 9e4); bv.Parent = rootPart

        addConnection("FlyLoop", RunService.RenderStepped:Connect(function()
            if not flyEnabled or not character.Parent or not rootPart.Parent or not humanoid.Parent then
                removeFlyInstances(character)
                return
            end
            local cam = Workspace.CurrentCamera
            local moveDir = humanoid.MoveDirection
            if moveDir.Magnitude > 0 and cam then
                bv.Velocity = moveDir * flySpeed
            else
                bv.Velocity = Vector3.zero
            end
            bg.CFrame = cam and cam.CFrame or rootPart.CFrame
        end))
    else
        disconnectKey("FlyLoop")
        removeFlyInstances(character)
        if humanoid then humanoid.PlatformStand = false end
    end
end

local function toggleInfJump(state)
    infJumpEnabled = state
    if state then
        addConnection("InfJumpRequest", UserInputService.JumpRequest:Connect(function()
            if infJumpEnabled then
                local character = player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                if humanoid and humanoid.Health > 0 then
                    humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
                end
            end
        end))
    else
        disconnectKey("InfJumpRequest")
    end
end

local function createHighlight(character, targetPlayer)
    if not character then return end
    local head = character:FindFirstChild("Head")
    if head and not head:FindFirstChild("H_HUB_NameESP") then
        local billboard = Instance.new("BillboardGui")
        billboard.Name = "H_HUB_NameESP"; billboard.Adornee = head; billboard.Size = UDim2.fromOffset(150, 30); billboard.StudsOffset = Vector3.new(0, 2.5, 0); billboard.AlwaysOnTop = true
        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromScale(1, 1); label.BackgroundTransparency = 1; label.Text = targetPlayer.DisplayName .. " (@" .. targetPlayer.Name .. ")"
        label.TextColor3 = espColor; label.TextStrokeTransparency = 0; label.TextStrokeColor3 = Color3.new(0, 0, 0); label.TextScaled = true; label.Font = GLOBAL_FONT; label.Parent = billboard
        billboard.Parent = head
    end
    local highlight = character:FindFirstChild("H_HUB_ESP")
    if not highlight then
        highlight = Instance.new("Highlight")
        highlight.Name = "H_HUB_ESP"; highlight.Adornee = character; highlight.FillTransparency = 0.5; highlight.OutlineColor = Color3.new(1, 1, 1); highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; highlight.Parent = character
    end
    highlight.FillColor = espColor
end

local function removeHighlight(character)
    if not character then return end
    local h = character:FindFirstChild("H_HUB_ESP"); if h then h:Destroy() end
    local head = character:FindFirstChild("Head"); local n = head and head:FindFirstChild("H_HUB_NameESP"); if n then n:Destroy() end
end

local function updateESP()
    for _, p in ipairs(Players:GetPlayers()) do if p.Character then removeHighlight(p.Character) end end
    if not espEnabled then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player and p.Character then
            createHighlight(p.Character, p)
        end
    end
end

local function findAllCoins()
    local coins = {}
    for _, part in ipairs(Workspace:GetDescendants()) do
        if part:IsA("BasePart") and part.Name == coinName then coins[#coins + 1] = part end
    end
    return coins
end

addTask("AutoTPTask", task.spawn(function()
    while true do
        task.wait(math.max(tpSpeed, 0.05))
        if tpEnabled then
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if char and hum and root and hum.Health > 0 then
                for _, coin in ipairs(findAllCoins()) do
                    if not tpEnabled then break end
                    if coin and coin.Parent and root.Parent then
                        root.CFrame = CFrame.new(coin.Position + Vector3.new(0, 1, 0))
                        hum:Move(Vector3.new(1, 0, 0), true); hum.Jump = false
                        task.wait(math.max(tpSpeed, 0.05))
                    end
                end
            end
        end
    end
end))

-- ==========================================
-- GIAO DIỆN CHÍNH (UI)
-- ==========================================

local openUIButton = Instance.new("TextButton")
openUIButton.Name = "OpenHubButton"
openUIButton.Size = UDim2.fromOffset(50, 50); openUIButton.Position = UDim2.new(0.02, 0, 0.4, 0); openUIButton.BackgroundColor3 = Color3.fromRGB(25, 25, 30); openUIButton.Text = "HUB"; openUIButton.TextColor3 = Color3.new(1, 1, 1); openUIButton.Font = GLOBAL_FONT; openUIButton.TextSize = 16; openUIButton.Visible = false; openUIButton.Active = true; openUIButton.Draggable = true; openUIButton.ZIndex = 100; openUIButton.Parent = screenGui
Instance.new("UICorner", openUIButton).CornerRadius = UDim.new(1, 0)
local openStroke = Instance.new("UIStroke"); openStroke.Thickness = 2; openStroke.Color = Color3.fromRGB(80, 80, 255); openStroke.Parent = openUIButton

local fpsButton = Instance.new("TextButton")
fpsButton.Name = "FPSDisplayButton"
fpsButton.Size = UDim2.fromOffset(85, 32); fpsButton.Position = UDim2.new(1, -95, 0.1, 0); fpsButton.BackgroundColor3 = Color3.fromRGB(20, 20, 20); fpsButton.Text = "FPS: --"; fpsButton.TextColor3 = Color3.fromRGB(0, 255, 0); fpsButton.Font = GLOBAL_FONT; fpsButton.TextSize = 14; fpsButton.Visible = false; fpsButton.Active = true; fpsButton.Draggable = true; fpsButton.Parent = screenGui
Instance.new("UICorner", fpsButton).CornerRadius = UDim.new(0, 6)

local frameCount, lastUpdate = 0, os.clock()
local function toggleFPSDisplay(state)
    fpsEnabled = state
    fpsButton.Visible = state
    if state then
        lastUpdate = os.clock()
        frameCount = 0
        addConnection("FPSLoop", RunService.RenderStepped:Connect(function()
            if not fpsButton or not fpsButton.Parent then return end
            frameCount += 1
            local now = os.clock()
            if now - lastUpdate >= 1 then
                local fps = math.floor(frameCount / (now - lastUpdate))
                fpsButton.Text = "FPS: " .. fps
                fpsButton.TextColor3 = fps <= 15 and Color3.fromRGB(255, 50, 50) or Color3.fromRGB(50, 255, 50)
                frameCount, lastUpdate = 0, now
            end
        end))
    else
        disconnectKey("FPSLoop")
    end
end

local frame = Instance.new("Frame")
frame.Name = "MainFrame"
frame.Size = UDim2.fromOffset(410, 340); frame.Position = UDim2.new(0.5, -205, 0.5, -170); frame.BackgroundColor3 = Color3.fromRGB(20, 20, 25); frame.BorderSizePixel = 0; frame.Active = true; frame.Draggable = true; frame.ClipsDescendants = true; frame.Visible = true; frame.ZIndex = 10; frame.Parent = screenGui

local gradientFrame = Instance.new("UIGradient")
gradientFrame.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(15, 15, 20)),
    ColorSequenceKeypoint.new(.5, Color3.fromRGB(30, 25, 40)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 15, 20))
}
gradientFrame.Parent = frame
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
local frameStroke = Instance.new("UIStroke"); frameStroke.Thickness = 2; frameStroke.Color = Color3.fromRGB(60, 60, 100); frameStroke.Transparency = 0.4; frameStroke.Parent = frame

local titleBar = Instance.new("Frame")
titleBar.Name = "TitleBar"
titleBar.Size = UDim2.new(1, 0, 0, 35); titleBar.BackgroundColor3 = Color3.fromRGB(10, 10, 15); titleBar.BackgroundTransparency = .2; titleBar.BorderSizePixel = 0; titleBar.ZIndex = 20; titleBar.Parent = frame

local titleText = Instance.new("TextLabel")
titleText.Size = UDim2.new(1, -70, 1, 0); titleText.Position = UDim2.new(0, 12, 0, 0); titleText.BackgroundTransparency = 1; titleText.TextColor3 = currentTextColor; titleText.Font = GLOBAL_FONT; titleText.TextSize = 15; titleText.TextXAlignment = Enum.TextXAlignment.Left; titleText.ZIndex = 21; titleText.Parent = titleBar
table.insert(textElements, titleText)

local minimizeButton = Instance.new("TextButton")
minimizeButton.Size = UDim2.fromOffset(28, 22); minimizeButton.Position = UDim2.new(1, -62, 0, 6); minimizeButton.BackgroundColor3 = Color3.fromRGB(45, 45, 55); minimizeButton.Text = "-"; minimizeButton.TextColor3 = Color3.new(1, 1, 1); minimizeButton.Font = GLOBAL_FONT; minimizeButton.TextSize = 20; minimizeButton.ZIndex = 22; minimizeButton.Parent = titleBar
Instance.new("UICorner", minimizeButton).CornerRadius = UDim.new(0, 4)

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(28, 22); closeButton.Position = UDim2.new(1, -30, 0, 6); closeButton.BackgroundColor3 = Color3.fromRGB(200, 50, 50); closeButton.Text = "X"; closeButton.TextColor3 = Color3.new(1, 1, 1); closeButton.Font = GLOBAL_FONT; closeButton.TextSize = 13; closeButton.ZIndex = 22; closeButton.Parent = titleBar
Instance.new("UICorner", closeButton).CornerRadius = UDim.new(0, 4)

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 110, 1, -35); sidebar.Position = UDim2.new(0, 0, 0, 35); sidebar.BackgroundColor3 = Color3.fromRGB(15, 15, 20); sidebar.BackgroundTransparency = .35; sidebar.BorderSizePixel = 0; sidebar.ZIndex = 15; sidebar.Parent = frame

local container = Instance.new("Frame")
container.Size = UDim2.new(1, -115, 1, -35); container.Position = UDim2.new(0, 115, 0, 35); container.BackgroundTransparency = 1; container.ZIndex = 15; container.Parent = frame

local tabs = {}
local tabNames = {"Main", "Roll", "ESP", "FixLag", "Misc", "Experimental"}
for _, name in ipairs(tabNames) do
    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = name .. "Tab"
    scroll.Size = UDim2.new(1, -5, 1, 0); scroll.BackgroundTransparency = 1; scroll.BorderSizePixel = 0; scroll.ScrollBarThickness = 4; scroll.CanvasSize = UDim2.new(); scroll.Visible = (name == "Main"); scroll.ZIndex = 16; scroll.Parent = container

    local layout = Instance.new("UIListLayout"); layout.SortOrder = Enum.SortOrder.LayoutOrder; layout.Padding = UDim.new(0, 8); layout.Parent = scroll
    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 10); pad.PaddingLeft = UDim.new(0, 2); pad.PaddingRight = UDim.new(0, 6); pad.Parent = scroll

    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        scroll.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 20)
    end)
    tabs[name] = scroll
end

local function updateButtonVisual(btn, isOn)
    btn.BackgroundColor3 = isOn and Color3.fromRGB(45, 160, 85) or currentThemeColor
end

local function applyThemeColor(color)
    currentThemeColor = color
    for _, btn in ipairs(themeButtons) do
        if btn and btn.Parent and not btn:GetAttribute("IsOnState") then btn.BackgroundColor3 = color end
    end
end

local function applyBoardColor(baseColor)
    local r, g, b = baseColor.R * 255, baseColor.G * 255, baseColor.B * 255
    local dark = Color3.fromRGB(math.clamp(r - 15, 0, 255), math.clamp(g - 15, 0, 255), math.clamp(b - 15, 0, 255))
    local light = Color3.fromRGB(math.clamp(r + 10, 0, 255), math.clamp(g + 10, 0, 255), math.clamp(b + 10, 0, 255))
    gradientFrame.Color = ColorSequence.new{ColorSequenceKeypoint.new(0, dark), ColorSequenceKeypoint.new(.5, light), ColorSequenceKeypoint.new(1, dark)}
    sidebar.BackgroundColor3 = dark
    titleBar.BackgroundColor3 = Color3.fromRGB(math.clamp(r - 20, 0, 255), math.clamp(g - 20, 0, 255), math.clamp(b - 20, 0, 255))
end

local function applyTextColor(color)
    currentTextColor = color
    for _, txt in ipairs(textElements) do if txt and txt.Parent then txt.TextColor3 = color end end
end

-- Hàm tạo nút nổi ngoài màn hình khi bấm [+]
local function createFloatingFeatureShortcut(labelKey, stateGetter, callback)
    local floatBtn = Instance.new("TextButton")
    floatBtn.Size = UDim2.fromOffset(125, 32)
    floatBtn.Position = UDim2.new(0.02, 0, 0.55 + math.random() * 0.25, 0)
    floatBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
    floatBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    floatBtn.Font = GLOBAL_FONT
    floatBtn.TextSize = 10
    floatBtn.Text = labelKey
    floatBtn.Visible = false
    floatBtn.Active = true
    floatBtn.Draggable = true
    floatBtn.ZIndex = 500
    floatBtn.Parent = screenGui
    Instance.new("UICorner", floatBtn).CornerRadius = UDim.new(0, 6)
    local fs = Instance.new("UIStroke"); fs.Color = Color3.fromRGB(80, 80, 255); fs.Parent = floatBtn

    floatBtn.MouseButton1Click:Connect(function()
        local newState = not stateGetter()
        callback(newState)
    end)
    return floatBtn
end

local function createToggleRow(parent, labelKey, initialState, callback, hasPlus)
    local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 32); row.BackgroundTransparency = 1; row.Parent = parent
    local btnWidth = hasPlus and UDim2.new(1, -36, 1, 0) or UDim2.fromScale(1, 1)
    local btn = Instance.new("TextButton"); btn.Size = btnWidth
    btn.BackgroundColor3 = currentThemeColor; btn.TextColor3 = currentTextColor; btn.Font = GLOBAL_FONT; btn.TextSize = 11; btn.Parent = row
    table.insert(themeButtons, btn); table.insert(textElements, btn)
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    local currentState = initialState
    local floatWidget = nil

    local function setVisualState(newState)
        currentState = newState
        local t = translations[currentLang]
        local txt = (t[labelKey] or labelKey) .. (currentState and " [" .. t.on .. "]" or " [" .. t.off .. "]")
        btn.Text = txt
        if floatWidget then
            floatWidget.Text = t[labelKey] or labelKey
            floatWidget.BackgroundColor3 = currentState and Color3.fromRGB(45, 160, 85) or Color3.fromRGB(30, 30, 45)
        end
        btn:SetAttribute("IsOnState", currentState)
        updateButtonVisual(btn, currentState)
    end

    if hasPlus then
        local plusBtn = Instance.new("TextButton")
        plusBtn.Size = UDim2.fromOffset(30, 32)
        plusBtn.Position = UDim2.new(1, -30, 0, 0)
        plusBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 80)
        plusBtn.Text = "+"
        plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        plusBtn.Font = GLOBAL_FONT
        plusBtn.TextSize = 14
        plusBtn.Parent = row
        Instance.new("UICorner", plusBtn).CornerRadius = UDim.new(0, 6)

        floatWidget = createFloatingFeatureShortcut(labelKey, function() return currentState end, function(newState)
            callback(newState, setVisualState)
        end)

        plusBtn.MouseButton1Click:Connect(function()
            floatWidget.Visible = not floatWidget.Visible
        end)
    end

    btn.MouseButton1Click:Connect(function()
        callback(not currentState, setVisualState)
    end)

    setVisualState(currentState)
    return btn, function() setVisualState(currentState) end, setVisualState
end

local function createButtonRow(parent, labelKey, callback, hasPlus)
    local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 32); row.BackgroundTransparency = 1; row.Parent = parent
    local btnWidth = hasPlus and UDim2.new(1, -36, 1, 0) or UDim2.fromScale(1, 1)
    local btn = Instance.new("TextButton"); btn.Size = btnWidth
    btn.BackgroundColor3 = currentThemeColor; btn.TextColor3 = currentTextColor; btn.Font = GLOBAL_FONT; btn.TextSize = 11; btn.Parent = row
    table.insert(themeButtons, btn); table.insert(textElements, btn)
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    local floatWidget = nil
    if hasPlus then
        local plusBtn = Instance.new("TextButton")
        plusBtn.Size = UDim2.fromOffset(30, 32)
        plusBtn.Position = UDim2.new(1, -30, 0, 0)
        plusBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 80)
        plusBtn.Text = "+"
        plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        plusBtn.Font = GLOBAL_FONT
        plusBtn.TextSize = 14
        plusBtn.Parent = row
        Instance.new("UICorner", plusBtn).CornerRadius = UDim.new(0, 6)

        floatWidget = createFloatingFeatureShortcut(labelKey, function() return false end, function() callback() end)
        plusBtn.MouseButton1Click:Connect(function() floatWidget.Visible = not floatWidget.Visible end)
    end

    local function refresh()
        local txt = translations[currentLang][labelKey] or labelKey
        btn.Text = txt
        if floatWidget then floatWidget.Text = txt end
    end
    refresh(); btn.MouseButton1Click:Connect(callback)
    return btn, refresh
end

local function createInputRow(parent, labelKey, defaultVal, callback, minVal, maxVal)
    local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 30); row.BackgroundTransparency = 1; row.Parent = parent
    local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.new(.55, 0, 1, 0); lbl.BackgroundTransparency = 1; lbl.TextColor3 = currentTextColor; lbl.Font = GLOBAL_FONT; lbl.TextSize = 11; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = row
    table.insert(textElements, lbl)
    local box = Instance.new("TextBox"); box.Size = UDim2.new(.43, 0, 1, 0); box.Position = UDim2.new(.57, 0, 0, 0); box.BackgroundColor3 = currentThemeColor; box.TextColor3 = currentTextColor; box.Font = GLOBAL_FONT; box.TextSize = 11; box.Text = tostring(defaultVal); box.Parent = row
    table.insert(themeButtons, box); table.insert(textElements, box)
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)

    box.FocusLost:Connect(function()
        local val = tonumber(box.Text)
        if val and val == val and val ~= math.huge and val ~= -math.huge then
            if minVal and val < minVal then val = minVal end
            if maxVal and val > maxVal then val = maxVal end
            box.Text = tostring(val)
            callback(val, box)
        else
            box.Text = tostring(defaultVal)
            callback(defaultVal, box)
        end
    end)

    local function refresh() lbl.Text = translations[currentLang][labelKey] or labelKey end
    refresh(); return row, refresh, box
end

local mainTab = tabs.Main
local rollTab = tabs.Roll
local refreshFuncs = {}

local function addToggle(parent, key, state, callback, hasPlus)
    local btn, r, setVis = createToggleRow(parent, key, state, callback, hasPlus)
    table.insert(refreshFuncs, r)
    return btn, setVis
end
local function addInput(parent, key, value, callback, minVal, maxVal)
    local _, r, box = createInputRow(parent, key, value, callback, minVal, maxVal)
    table.insert(refreshFuncs, r)
    return box
end
local function addButton(parent, key, callback, hasPlus)
    local _, r = createButtonRow(parent, key, callback, hasPlus)
    table.insert(refreshFuncs, r)
end

-- ==========================================
-- TAB ROLL & BẢNG CHỌN NHIỀU SỨC MẠNH [^]
-- ==========================================

-- MỤC B — NÚT AUTO ROLL
local _, setAutoRollVisual = addToggle(rollTab, "autoRollBtn", autoRollEnabled, function(v)
    -- toggleAutoRoll tự cập nhật giao diện để tránh nút hiện BẬT khi nhân vật đã chết.
    toggleAutoRoll(v)
end, true)
autoRollRefreshUI = setAutoRollVisual

addButton(rollTab, "rollOnceBtn", function() fireGenerateAttackRandom() end, true)

local rollTargetRow = Instance.new("Frame"); rollTargetRow.Size = UDim2.new(1, 0, 0, 34); rollTargetRow.BackgroundTransparency = 1; rollTargetRow.Parent = rollTab
local rollTargetLabel = Instance.new("TextLabel"); rollTargetLabel.Size = UDim2.new(1, -40, 1, 0); rollTargetLabel.BackgroundTransparency = 1; rollTargetLabel.TextColor3 = currentTextColor; rollTargetLabel.Font = GLOBAL_FONT; rollTargetLabel.TextSize = 11; rollTargetLabel.TextXAlignment = Enum.TextXAlignment.Left; rollTargetLabel.TextWrapped = true; rollTargetLabel.Parent = rollTargetRow
table.insert(textElements, rollTargetLabel)

local function updateRollTargetText()
    local selectedNames = {}
    for _, name in ipairs(allRngAttacks) do
        if selectedAttacksMap[name] then table.insert(selectedNames, name) end
    end
    local prefix = translations[currentLang]["rollTargetLabel"] or "Đã chọn: "
    if #selectedNames == 0 then
        rollTargetLabel.Text = prefix .. "Chưa chọn (Quay tự do)"
    elseif #selectedNames <= 2 then
        rollTargetLabel.Text = prefix .. table.concat(selectedNames, ", ")
    else
        rollTargetLabel.Text = prefix .. #selectedNames .. " sức mạnh"
    end
end
updateRollTargetText()
table.insert(refreshFuncs, updateRollTargetText)

local arrowBtn = Instance.new("TextButton")
arrowBtn.Size = UDim2.fromOffset(32, 32); arrowBtn.Position = UDim2.new(1, -32, 0, 1); arrowBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 110); arrowBtn.Text = "^"; arrowBtn.TextColor3 = Color3.new(1, 1, 1); arrowBtn.Font = GLOBAL_FONT; arrowBtn.TextSize = 16; arrowBtn.Parent = rollTargetRow
Instance.new("UICorner", arrowBtn).CornerRadius = UDim.new(0, 6)

local selectorPopup = Instance.new("Frame")
selectorPopup.Size = UDim2.fromOffset(290, 260); selectorPopup.Position = UDim2.new(0.5, -145, 0.5, -130); selectorPopup.BackgroundColor3 = Color3.fromRGB(18, 18, 25); selectorPopup.BorderSizePixel = 0; selectorPopup.Visible = false; selectorPopup.ZIndex = 800; selectorPopup.Parent = screenGui
Instance.new("UICorner", selectorPopup).CornerRadius = UDim.new(0, 8)
local sfStroke = Instance.new("UIStroke"); sfStroke.Color = Color3.fromRGB(90, 90, 255); sfStroke.Thickness = 2; sfStroke.Parent = selectorPopup

local selHeader = Instance.new("TextLabel")
selHeader.Size = UDim2.new(1, -40, 0, 32); selHeader.Position = UDim2.new(0, 10, 0, 0); selHeader.BackgroundTransparency = 1; selHeader.Text = "Chọn Nhiều Sức Mạnh Mục Tiêu"; selHeader.TextColor3 = Color3.fromRGB(255, 255, 255); selHeader.Font = GLOBAL_FONT; selHeader.TextSize = 12; selHeader.Parent = selectorPopup
table.insert(textElements, selHeader)
table.insert(refreshFuncs, function() selHeader.Text = translations[currentLang]["selectorHeader"] end)

local selClose = Instance.new("TextButton")
selClose.Size = UDim2.fromOffset(26, 22); selClose.Position = UDim2.new(1, -30, 0, 5); selClose.BackgroundColor3 = Color3.fromRGB(200, 50, 50); selClose.Text = "X"; selClose.TextColor3 = Color3.new(1, 1, 1); selClose.Font = GLOBAL_FONT; selClose.TextSize = 12; selClose.Parent = selectorPopup
Instance.new("UICorner", selClose).CornerRadius = UDim.new(0, 4)
selClose.MouseButton1Click:Connect(function() selectorPopup.Visible = false end)

local selectorScroll = Instance.new("ScrollingFrame")
selectorScroll.Size = UDim2.new(1, -12, 1, -72); selectorScroll.Position = UDim2.new(0, 6, 0, 34); selectorScroll.BackgroundTransparency = 1; selectorScroll.BorderSizePixel = 0; selectorScroll.ScrollBarThickness = 4; selectorScroll.Parent = selectorPopup

local selLayout = Instance.new("UIListLayout"); selLayout.SortOrder = Enum.SortOrder.LayoutOrder; selLayout.Padding = UDim.new(0, 4); selLayout.Parent = selectorScroll
selLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    selectorScroll.CanvasSize = UDim2.new(0, 0, 0, selLayout.AbsoluteContentSize.Y + 10)
end)

local choiceButtonsMap = {}
local clearSelBtn = Instance.new("TextButton")
clearSelBtn.Size = UDim2.new(1, -12, 0, 28); clearSelBtn.Position = UDim2.new(0, 6, 1, -32); clearSelBtn.BackgroundColor3 = Color3.fromRGB(70, 40, 40); clearSelBtn.Text = "Bỏ chọn tất cả"; clearSelBtn.TextColor3 = Color3.new(1, 1, 1); clearSelBtn.Font = GLOBAL_FONT; clearSelBtn.TextSize = 11; clearSelBtn.Parent = selectorPopup
Instance.new("UICorner", clearSelBtn).CornerRadius = UDim.new(0, 5)
table.insert(textElements, clearSelBtn)
table.insert(refreshFuncs, function() clearSelBtn.Text = translations[currentLang]["clearAllSelection"] end)

local function syncChoiceButtonsVisual()
    for atkName, btn in pairs(choiceButtonsMap) do
        if selectedAttacksMap[atkName] then
            btn.BackgroundColor3 = Color3.fromRGB(45, 160, 85)
            btn.Text = "✔ " .. atkName
        else
            btn.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
            btn.Text = atkName
        end
    end
end

clearSelBtn.MouseButton1Click:Connect(function()
    selectedAttacksMap = {}
    syncChoiceButtonsVisual()
    updateRollTargetText()
end)

for _, atkName in ipairs(allRngAttacks) do
    local choiceBtn = Instance.new("TextButton")
    choiceBtn.Size = UDim2.new(1, 0, 0, 28); choiceBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 45); choiceBtn.TextColor3 = Color3.fromRGB(255, 255, 255); choiceBtn.Font = GLOBAL_FONT; choiceBtn.TextSize = 11; choiceBtn.Text = atkName; choiceBtn.Parent = selectorScroll
    Instance.new("UICorner", choiceBtn).CornerRadius = UDim.new(0, 5)
    choiceButtonsMap[atkName] = choiceBtn

    choiceBtn.MouseButton1Click:Connect(function()
        selectedAttacksMap[atkName] = not selectedAttacksMap[atkName]
        syncChoiceButtonsVisual()
        updateRollTargetText()
    end)
end

syncChoiceButtonsVisual()
arrowBtn.MouseButton1Click:Connect(function() selectorPopup.Visible = not selectorPopup.Visible end)

-- ==========================================
-- TAB CHÍNH & TÍNH NĂNG KÈM [+]
-- ==========================================

addInput(mainTab, "tpSpd", tpSpeed, function(v) tpSpeed = v end, 0.05, 5)
addToggle(mainTab, "tpBtn", tpEnabled, function(v, setVis) tpEnabled = v; if setVis then setVis(v) end end, true)

addInput(mainTab, "walkSpd", walkSpeed, function(v, box)
    checkSafetyThreshold("walk", v, function(allowed)
        if allowed then
            walkSpeed = v
            if walkEnabled then
                local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                if h then h.WalkSpeed = v end
            end
        end
    end, function() box.Text = tostring(walkSpeed) end)
end, 16, 200)

local originalWalkSpeed = 16
addToggle(mainTab, "walkBtn", walkEnabled, function(v, setVis)
    if v then
        checkSafetyThreshold("walk", walkSpeed, function(allowed)
            if allowed then
                walkEnabled = true; if setVis then setVis(true) end
                local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                if h then originalWalkSpeed = h.WalkSpeed end
                addConnection("WalkSpeedLoop", RunService.RenderStepped:Connect(function()
                    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health > 0 then hum.WalkSpeed = walkSpeed end
                end))
            end
        end, function() walkEnabled = false; if setVis then setVis(false) end end)
    else
        walkEnabled = false; if setVis then setVis(false) end
        disconnectKey("WalkSpeedLoop")
        local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if h then h.WalkSpeed = originalWalkSpeed end
    end
end, true)

addInput(mainTab, "jumpSpd", jumpPower, function(v, box)
    checkSafetyThreshold("jump", v, function(allowed)
        if allowed then
            jumpPower = v
            local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if jumpEnabled and h then h.UseJumpPower = true; h.JumpPower = v end
        end
    end, function() box.Text = tostring(jumpPower) end)
end, 5, 200)

local originalJumpPower = 50
local originalUseJumpPower = false
addToggle(mainTab, "jumpBtn", jumpEnabled, function(v, setVis)
    if v then
        checkSafetyThreshold("jump", jumpPower, function(allowed)
            if allowed then
                jumpEnabled = true; if setVis then setVis(true) end
                local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                if h then originalJumpPower = h.JumpPower; originalUseJumpPower = h.UseJumpPower end
                addConnection("JumpPowerLoop", RunService.RenderStepped:Connect(function()
                    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health > 0 then hum.UseJumpPower = true; hum.JumpPower = jumpPower end
                end))
            end
        end, function() jumpEnabled = false; if setVis then setVis(false) end end)
    else
        jumpEnabled = false; if setVis then setVis(false) end
        disconnectKey("JumpPowerLoop")
        local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if h then h.UseJumpPower = originalUseJumpPower; h.JumpPower = originalJumpPower end
    end
end, true)

addInput(mainTab, "flySpd", flySpeed, function(v) flySpeed = v end, 10, 500)
addToggle(mainTab, "flyBtn", flyEnabled, function(v, setVis) toggleFly(v); if setVis then setVis(v) end end, true)
addInput(mainTab, "gravSpd", customGravity, function(v) customGravity = v; if gravityEnabled then Workspace.Gravity = v end end, 0, 500)

addToggle(mainTab, "gravBtn", gravityEnabled, function(v, setVis)
    gravityEnabled = v; if setVis then setVis(v) end
    if v then
        addConnection("GravityLoop", RunService.RenderStepped:Connect(function() Workspace.Gravity = customGravity end))
    else
        disconnectKey("GravityLoop")
        Workspace.Gravity = 196.2
    end
end, true)

addToggle(mainTab, "noclipBtn", noclipEnabled, function(v, setVis) toggleNoclip(v); if setVis then setVis(v) end end, true)
addToggle(mainTab, "invisBtn", invisibleEnabled, function(v, setVis) toggleInvisibility(v); if setVis then setVis(v) end end, true)
addToggle(mainTab, "infJumpBtn", infJumpEnabled, function(v, setVis) toggleInfJump(v); if setVis then setVis(v) end end, true)
addButton(mainTab, "autoEquipBtn", equipItemsOnce, true)
addInput(mainTab, "autoPressRadiusLabel", autoPressRadius, function(v) autoPressRadius = v end, 5, 100)
addInput(mainTab, "autoPressDelayLabel", autoPressDelay, function(v) autoPressDelay = v end, 0.05, 5)
addToggle(mainTab, "autoPressBtn", autoPressButtonEnabled, function(v, setVis) toggleAutoPressButton(v); if setVis then setVis(v) end end, true)

local godRow = Instance.new("Frame"); godRow.Size = UDim2.new(1, 0, 0, 36); godRow.BackgroundTransparency = 1; godRow.Parent = mainTab
local godButton = Instance.new("TextButton"); godButton.Size = UDim2.fromScale(1, 1); godButton.BackgroundColor3 = Color3.fromRGB(180, 40, 40); godButton.TextColor3 = Color3.new(1, 1, 1); godButton.Font = GLOBAL_FONT; godButton.TextSize = 12; godButton.Parent = godRow
Instance.new("UICorner", godButton).CornerRadius = UDim.new(0, 6)
godButton.MouseButton1Click:Connect(function()
    pcall(function() loadstring(game:HttpGet("https://raw.githubusercontent.com/Rawbr10/Roblox-Scripts/refs/heads/main/God%20Mode%20Script%20Universal"))() end)
end)

local espTab = tabs.ESP
addToggle(espTab, "espBtn", espEnabled, function(v, setVis) espEnabled = v; if setVis then setVis(v) end; updateESP() end, true)
addToggle(espTab, "fpsBtn", fpsEnabled, function(v, setVis) toggleFPSDisplay(v); if setVis then setVis(v) end end, true)

local espColorLabel = Instance.new("TextLabel"); espColorLabel.Size = UDim2.new(1, 0, 0, 20); espColorLabel.BackgroundTransparency = 1; espColorLabel.TextColor3 = currentTextColor; espColorLabel.Font = GLOBAL_FONT; espColorLabel.TextSize = 11; espColorLabel.TextXAlignment = Enum.TextXAlignment.Left; espColorLabel.Parent = espTab
table.insert(textElements, espColorLabel)

local espPalette = Instance.new("Frame"); espPalette.Size = UDim2.new(1, 0, 0, 28); espPalette.BackgroundTransparency = 1; espPalette.Parent = espTab
local espColors = {Color3.fromRGB(255, 50, 50), Color3.fromRGB(50, 255, 50), Color3.fromRGB(50, 150, 255), Color3.fromRGB(255, 255, 50), Color3.fromRGB(255, 50, 255), Color3.fromRGB(255, 255, 255)}
for i, col in ipairs(espColors) do
    local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(28, 28); b.Position = UDim2.new(0, (i - 1) * 34, 0, 0); b.BackgroundColor3 = col; b.Text = ""; b.Parent = espPalette
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(function() espColor = col; updateESP() end)
end

local fixTab = tabs.FixLag
addToggle(fixTab, "fixLagBtn", fixLagEnabled, function(v, setVis) toggleFixLag(v); if setVis then setVis(v) end end, true)
addToggle(fixTab, "hideMapBtn", hideMapOthersEnabled, function(v, setVis) toggleHideMapAndOthers(v); if setVis then setVis(v) end end, true)
addToggle(fixTab, "muteSoundsBtn", muteAllSoundsEnabled, function(v, setVis) toggleMuteAllSounds(v); if setVis then setVis(v) end end, true)

local miscTab = tabs.Misc
local function addLabel(parent, key)
    local l = Instance.new("TextLabel"); l.Size = UDim2.new(1, 0, 0, 18); l.BackgroundTransparency = 1; l.TextColor3 = currentTextColor; l.Font = GLOBAL_FONT; l.TextSize = 11; l.TextXAlignment = Enum.TextXAlignment.Left; l.Parent = parent
    table.insert(textElements, l)
    local function refresh() l.Text = translations[currentLang][key] or key end
    refresh(); return l, refresh
end
local _, rBoard = addLabel(miscTab, "boardColorLabel"); table.insert(refreshFuncs, rBoard)

local function addPalette(parent, colors, callback)
    local pal = Instance.new("Frame"); pal.Size = UDim2.new(1, 0, 0, 28); pal.BackgroundTransparency = 1; pal.Parent = parent
    for i, col in ipairs(colors) do
        local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(28, 28); b.Position = UDim2.new(0, (i - 1) * 34, 0, 0); b.BackgroundColor3 = col; b.Text = ""; b.Parent = pal
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.MouseButton1Click:Connect(function() callback(col) end)
    end
end

addPalette(miscTab, {Color3.fromRGB(20, 20, 25), Color3.fromRGB(40, 20, 20), Color3.fromRGB(20, 40, 20), Color3.fromRGB(20, 25, 40), Color3.fromRGB(40, 30, 20)}, applyBoardColor)

local _, rTheme = addLabel(miscTab, "themeLabel"); table.insert(refreshFuncs, rTheme)
addPalette(miscTab, {Color3.fromRGB(35, 35, 45), Color3.fromRGB(50, 40, 80), Color3.fromRGB(30, 60, 90), Color3.fromRGB(70, 30, 40), Color3.fromRGB(30, 70, 50)}, applyThemeColor)

local _, rText = addLabel(miscTab, "textLabel"); table.insert(refreshFuncs, rText)
addPalette(miscTab, {Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 220, 100), Color3.fromRGB(100, 255, 200), Color3.fromRGB(255, 150, 200)}, applyTextColor)

addToggle(miscTab, "autoHopBtn", autoServerHopEnabled, function(v, setVis) autoServerHopEnabled = v; if setVis then setVis(v) end end, true)
addToggle(miscTab, "adminDetectBtn", adminDetectorEnabled, function(v, setVis) adminDetectorEnabled = v; if setVis then setVis(v) end end, true)

local _, rLang = addLabel(miscTab, "langLabel"); table.insert(refreshFuncs, rLang)
local langFrame = Instance.new("Frame"); langFrame.Size = UDim2.new(1, 0, 0, 30); langFrame.BackgroundTransparency = 1; langFrame.Parent = miscTab
local btnEnglish = Instance.new("TextButton"); btnEnglish.Size = UDim2.new(.48, 0, 1, 0); btnEnglish.BackgroundColor3 = currentThemeColor; btnEnglish.TextColor3 = currentTextColor; btnEnglish.Font = GLOBAL_FONT; btnEnglish.TextSize = 11; btnEnglish.Text = "English"; btnEnglish.Parent = langFrame
local btnVietnamese = btnEnglish:Clone(); btnVietnamese.Position = UDim2.new(.52, 0, 0, 0); btnVietnamese.Text = "Tiếng Việt"; btnVietnamese.Parent = langFrame
for _, b in ipairs({btnEnglish, btnVietnamese}) do
    table.insert(themeButtons, b); table.insert(textElements, b)
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
end

local serverFrame = Instance.new("Frame"); serverFrame.Size = UDim2.new(1, 0, 0, 32); serverFrame.BackgroundTransparency = 1; serverFrame.Parent = miscTab
local rejoinButton = btnEnglish:Clone(); rejoinButton.Size = UDim2.new(.48, 0, 1, 0); rejoinButton.Position = UDim2.new(); rejoinButton.Parent = serverFrame
local serverHopButton = btnVietnamese:Clone(); serverHopButton.Size = UDim2.new(.48, 0, 1, 0); serverHopButton.Position = UDim2.new(.52, 0, 0, 0); serverHopButton.Parent = serverFrame
for _, b in ipairs({rejoinButton, serverHopButton}) do table.insert(themeButtons, b); table.insert(textElements, b) end
rejoinButton.MouseButton1Click:Connect(rejoinServer)
serverHopButton.MouseButton1Click:Connect(serverHopFiltered)

local tabButtons = {}
local tabTextKeys = {Main = "tabMain", Roll = "tabRoll", ESP = "tabEsp", FixLag = "tabFixLag", Misc = "tabMisc", Experimental = "tabExperimental"}
local y = 10
for i, name in ipairs(tabNames) do
    local b = Instance.new("TextButton"); b.Size = UDim2.new(1, -16, 0, 32); b.Position = UDim2.new(0, 8, 0, y)
    b.BackgroundColor3 = i == 1 and Color3.fromRGB(70, 70, 90) or Color3.fromRGB(30, 30, 40)
    b.TextColor3 = currentTextColor; b.Font = GLOBAL_FONT; b.TextSize = 11; b.Parent = sidebar
    table.insert(textElements, b)
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(function()
        for _, t in pairs(tabs) do t.Visible = false end
        for _, other in pairs(tabButtons) do other.BackgroundColor3 = Color3.fromRGB(30, 30, 40) end
        tabs[name].Visible = true; b.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
    end)
    tabButtons[name] = b; y += 40
end

local function updateLanguage()
    local t = translations[currentLang]
    titleText.Text = t.title; godButton.Text = t.godBtn
    espColorLabel.Text = t.espColorLabel
    for _, rf in ipairs(refreshFuncs) do rf() end
    rejoinButton.Text = t.rejoinBtn; serverHopButton.Text = t.serverHopBtn
    for name, key in pairs(tabTextKeys) do tabButtons[name].Text = t[key] end
end

btnEnglish.MouseButton1Click:Connect(function() currentLang = "EN"; updateLanguage() end)
btnVietnamese.MouseButton1Click:Connect(function() currentLang = "VI"; updateLanguage() end)

-- ==========================================
-- TAB THỬ NGHIỆM: SPECTATE
-- ==========================================

local expTab = tabs.Experimental

local toggleButton = Instance.new("TextButton")
toggleButton.Name = "ToggleSpectateButton"
toggleButton.Size = UDim2.new(0, 110, 0, 40)
toggleButton.Position = UDim2.new(0.02, 0, 0.48, 0)
toggleButton.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
toggleButton.Text = "👁️ Spectate"
toggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleButton.Font = GLOBAL_FONT
toggleButton.TextSize = 14
toggleButton.Active = true
toggleButton.Draggable = true
toggleButton.ZIndex = 100
toggleButton.Visible = false
toggleButton.Parent = screenGui
Instance.new("UICorner", toggleButton).CornerRadius = UDim.new(0, 8)

local spectateFrame = Instance.new("Frame")
spectateFrame.Size = UDim2.fromOffset(320, 115)
spectateFrame.Position = UDim2.new(0.5, -160, 0.85, -55)
spectateFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
spectateFrame.BackgroundTransparency = 0.2
spectateFrame.BorderSizePixel = 0
spectateFrame.Visible = false
spectateFrame.ZIndex = 50
spectateFrame.Parent = screenGui
Instance.new("UICorner", spectateFrame).CornerRadius = UDim.new(0, 8)

local specNameLabel = Instance.new("TextLabel")
specNameLabel.Size = UDim2.new(1, -90, 0, 34); specNameLabel.Position = UDim2.new(0, 45, 0, 6); specNameLabel.BackgroundTransparency = 1
specNameLabel.Text = "Player Name"; specNameLabel.TextColor3 = currentTextColor; specNameLabel.Font = GLOBAL_FONT; specNameLabel.TextSize = 13; specNameLabel.Parent = spectateFrame

local specPrevBtn = Instance.new("TextButton")
specPrevBtn.Size = UDim2.fromOffset(35, 34); specPrevBtn.Position = UDim2.new(0, 8, 0, 6); specPrevBtn.BackgroundColor3 = currentThemeColor
specPrevBtn.Text = "<"; specPrevBtn.TextColor3 = currentTextColor; specPrevBtn.Font = GLOBAL_FONT; specPrevBtn.TextSize = 16; specPrevBtn.Parent = spectateFrame
Instance.new("UICorner", specPrevBtn).CornerRadius = UDim.new(0, 6)

local specNextBtn = specPrevBtn:Clone()
specNextBtn.Position = UDim2.new(1, -43, 0, 6); specNextBtn.Text = ">"; specNextBtn.Parent = spectateFrame

local teleportBtn = Instance.new("TextButton")
teleportBtn.Size = UDim2.fromOffset(160, 28); teleportBtn.Position = UDim2.new(0.5, -80, 0, 44); teleportBtn.BackgroundColor3 = Color3.fromRGB(45, 120, 210)
teleportBtn.Text = "🚀 Dịch Chuyển Tới"; teleportBtn.TextColor3 = Color3.fromRGB(255, 255, 255); teleportBtn.Font = GLOBAL_FONT; teleportBtn.TextSize = 11; teleportBtn.Parent = spectateFrame
Instance.new("UICorner", teleportBtn).CornerRadius = UDim.new(0, 5)

local specCloseBtn = Instance.new("TextButton")
specCloseBtn.Size = UDim2.fromOffset(120, 24); specCloseBtn.Position = UDim2.new(0.5, -60, 0, 78); specCloseBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
specCloseBtn.Text = "Đóng Spectate"; specCloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255); specCloseBtn.Font = GLOBAL_FONT; specCloseBtn.TextSize = 11; specCloseBtn.Parent = spectateFrame
Instance.new("UICorner", specCloseBtn).CornerRadius = UDim.new(0, 5)
table.insert(textElements, specCloseBtn)
table.insert(refreshFuncs, function() specCloseBtn.Text = translations[currentLang]["specClose"] end)

local spectateIndex = 1
local function getSpectateTargets()
    local targets = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p and p ~= player and p.Parent and p.Character and p.Character:FindFirstChildOfClass("Humanoid") then
            table.insert(targets, p)
        end
    end
    return targets
end

local function updateSpectateCamera()
    pcall(function()
        local cam = Workspace.CurrentCamera
        if not cam then return end
        local targets = getSpectateTargets()
        if #targets == 0 then
            specNameLabel.Text = translations[currentLang]["noOtherPlayers"]
            cam.CameraSubject = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            return
        end
        if spectateIndex > #targets then spectateIndex = 1 end
        if spectateIndex < 1 then spectateIndex = #targets end

        local target = targets[spectateIndex]
        if not target then return end
        specNameLabel.Text = (target.DisplayName or target.Name) .. " (@" .. target.Name .. ")"

        if target.Character then
            local hum = target.Character:FindFirstChildOfClass("Humanoid")
            if hum then cam.CameraSubject = hum end
        end
    end)
end

local function toggleSpectateWindow(state)
    spectateFrame.Visible = state
    local cam = Workspace.CurrentCamera
    if not cam then return end

    if state then
        spectateIndex = 1
        updateSpectateCamera()
        addConnection("SpectateLoop", RunService.RenderStepped:Connect(function()
            if not spectateFrame.Visible then return end
            pcall(function()
                local targets = getSpectateTargets()
                if #targets == 0 then
                    specNameLabel.Text = translations[currentLang]["noOtherPlayers"]
                    return
                end
                local target = targets[spectateIndex]
                if target and target.Character then
                    local hum = target.Character:FindFirstChildOfClass("Humanoid")
                    if hum and cam.CameraSubject ~= hum then cam.CameraSubject = hum end
                end
            end)
        end))
    else
        disconnectKey("SpectateLoop")
        if player.Character then
            local myHum = player.Character:FindFirstChildOfClass("Humanoid")
            if myHum then cam.CameraSubject = myHum end
        end
    end
end

toggleButton.MouseButton1Click:Connect(function() toggleSpectateWindow(not spectateFrame.Visible) end)
specPrevBtn.MouseButton1Click:Connect(function() spectateIndex -= 1; updateSpectateCamera() end)
specNextBtn.MouseButton1Click:Connect(function() spectateIndex += 1; updateSpectateCamera() end)
teleportBtn.MouseButton1Click:Connect(function()
    pcall(function()
        local targets = getSpectateTargets()
        local target = targets[spectateIndex]
        if target and target.Character and player.Character then
            local tRoot = target.Character:FindFirstChild("HumanoidRootPart")
            local mRoot = player.Character:FindFirstChild("HumanoidRootPart")
            if tRoot and mRoot then mRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 3) end
        end
    end)
end)
specCloseBtn.MouseButton1Click:Connect(function() toggleSpectateWindow(false) end)

addToggle(expTab, "specBtnToggle", false, function(state, setVis)
    toggleButton.Visible = state
    if setVis then setVis(state) end
    if not state then toggleSpectateWindow(false) end
end, true)

-- Đồng bộ nhân vật khi respawn
addConnection("CharacterRespawnSync", player.CharacterAdded:Connect(function(newChar)
    originalHipHeight = nil
    if autoRollEnabled then
        stopAutoRoll()
    end
    if flyEnabled then
        task.defer(function()
            if flyEnabled and player.Character == newChar then
                toggleFly(true)
            end
        end)
    end
end))

-- ==========================================
-- THU PHÓNG & ĐIỀU KHIỂN GIAO DIỆN
-- ==========================================

local currentTween = nil
local isAnimating = false

minimizeButton.MouseButton1Click:Connect(function()
    if isAnimating then return end
    isAnimating = true
    if currentTween then currentTween:Cancel() end
    currentTween = TweenService:Create(frame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Size = UDim2.fromOffset(0, 0)})
    currentTween:Play()
    currentTween.Completed:Connect(function()
        if not frame.Parent then return end
        frame.Visible = false
        openUIButton.Visible = true
        openUIButton.Size = UDim2.fromOffset(0, 0)
        currentTween = TweenService:Create(openUIButton, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(50, 50)})
        currentTween:Play()
        isAnimating = false
    end)
end)

openUIButton.MouseButton1Click:Connect(function()
    if isAnimating then return end
    isAnimating = true
    if currentTween then currentTween:Cancel() end
    currentTween = TweenService:Create(openUIButton, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Size = UDim2.fromOffset(0, 0)})
    currentTween:Play()
    currentTween.Completed:Connect(function()
        if not openUIButton.Parent then return end
        openUIButton.Visible = false
        frame.Visible = true
        frame.Size = UDim2.fromOffset(0, 0)
        currentTween = TweenService:Create(frame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(410, 340)})
        currentTween:Play()
        isAnimating = false
    end)
end)

closeButton.MouseButton1Click:Connect(function()
    if currentTween then currentTween:Cancel() end
    stopAutoRoll()
    toggleSpectateWindow(false)
    toggleHideMapAndOthers(false)
    toggleMuteAllSounds(false)
    toggleFixLag(false)
    cleanupAll()
    pcall(function() screenGui:Destroy() end)
end)

updateLanguage()
frame.Visible = true
frame.Size = UDim2.fromOffset(1, 1)

task.defer(function()
    task.wait(0.05)
    if frame and frame.Parent then
        currentTween = TweenService:Create(frame, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(410, 340)})
        currentTween:Play()
    end
end)

print("[H HUB] Default Selection From Ultra Instinct Onward Enabled!")
