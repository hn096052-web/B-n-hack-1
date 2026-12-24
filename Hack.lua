-- ==========================================
-- H HUB - RNG FIGHTS AUTOFARM, MULTI-TARGET AUTO ROLL & ANTIBAN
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

-- Dọn GUI cũ hoàn toàn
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

-- Khóa Nhảy cao & Bay ở game hiện tại; chỉ mở khi vào game khác
local LOCKED_PLACE_ID = game.PlaceId
local function isUnlockedForOtherGame()
	return game.PlaceId ~= LOCKED_PLACE_ID
end

-- Kho trạng thái & tài nguyên trung tâm
local Hub = {
	Connections = {},
	Tasks = {},
	Font = Enum.Font.GothamBold,
	Lang = "VI",
	ThemeColor = Color3.fromRGB(35, 35, 45),
	TextColor = Color3.fromRGB(255, 255, 255),
	EspColor = Color3.fromRGB(255, 0, 0),
	ThemeButtons = {},
	TextElements = {},
	RefreshFuncs = {},
	Tabs = {},
	TabButtons = {},
	OrigLighting = {
		GlobalShadows = Lighting.GlobalShadows,
		FogEnd = Lighting.FogEnd,
		FogStart = Lighting.FogStart,
		Brightness = Lighting.Brightness,
		Technology = Lighting.Technology
	},
	Config = {
		tpSpeed = 0.15,
		walkSpeed = 30,
		jumpPower = 25,
		flySpeed = 100,
		rollDelay = 0.01,
		customGravity = 196.2,
		coinName = "Coin",
		autoPressRadius = 15,
		autoPressDelay = 0.1,
		hitboxSize = 10,
		hitboxTransparency = 0.65,
		hitboxColor = Color3.fromRGB(255, 50, 50),
		targetServerPlayers = 12,
		uiScale = "medium"
	},
	State = {
		tpEnabled = false,
		walkEnabled = false,
		jumpEnabled = false,
		noclipEnabled = false,
		invisibleEnabled = false,
		flyEnabled = false,
		infJumpEnabled = false,
		espEnabled = false,
		hpEspEnabled = true,
		selfHpEspEnabled = true,
		fpsEnabled = false,
		gravityEnabled = false,
		autoPressButtonEnabled = false,
		fixLagEnabled = false,
		hideMapOthersEnabled = false,
		muteAllSoundsEnabled = false,
		autoServerHopEnabled = false,
		adminDetectorEnabled = true,
		autoRollEnabled = false,
		hitboxShowEnabled = false,
		hitboxExpandEnabled = false
	}
}

function Hub:AddConn(key, conn)
	if self.Connections[key] then
		pcall(function() self.Connections[key]:Disconnect() end)
	end
	self.Connections[key] = conn
	return conn
end

function Hub:DelConn(key)
	if self.Connections[key] then
		pcall(function() self.Connections[key]:Disconnect() end)
		self.Connections[key] = nil
	end
end

function Hub:AddTask(key, t)
	if self.Tasks[key] then
		pcall(function() task.cancel(self.Tasks[key]) end)
	end
	self.Tasks[key] = t
	return t
end

function Hub:DelTask(key)
	if self.Tasks[key] then
		pcall(function() task.cancel(self.Tasks[key]) end)
		self.Tasks[key] = nil
	end
end

-- Cuộn mượt tối đa trên mobile
local lastScrollTime = 0
local isAnyScrolling = false
local function setupFastScroll(sf)
	sf.Active = true
	sf.ScrollingEnabled = true
	sf.ElasticBehavior = Enum.ElasticBehavior.Always
	sf.ScrollingDirection = Enum.ScrollingDirection.Y
	sf.ScrollBarThickness = 3

	local prevPos = sf.CanvasPosition
	sf:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		local curPos = sf.CanvasPosition
		if (curPos - prevPos).Magnitude > 1 then
			prevPos = curPos
			lastScrollTime = os.clock()
			isAnyScrolling = true
			task.delay(0.16, function()
				if (os.clock() - lastScrollTime) >= 0.15 then
					isAnyScrolling = false
				end
			end)
		end
	end)
end

-- Kéo thả mượt cho nút nổi / cửa sổ + nhận tap gọn khi không kéo
local dragSeq = 0
local function makeDraggable(guiObj, onTap, onDragMoved)
	dragSeq += 1
	local dragConnName = "Drag_" .. dragSeq
	local dragging = false
	local movedFar = false
	local dragStart = Vector2.zero
	local startPos = guiObj.Position
	local activeInput = nil

	local function finishInteraction(wasCancelled)
		if not dragging then return end
		local wasTap = (not movedFar) and (not wasCancelled)
		dragging = false
		activeInput = nil
		Hub:DelConn(dragConnName)
		if wasTap and onTap then
			task.defer(onTap)
		elseif movedFar and onDragMoved then
			task.defer(function() onDragMoved(guiObj.Position) end)
		end
	end

	guiObj.InputBegan:Connect(function(input)
		if dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			movedFar = false
			activeInput = input
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			startPos = guiObj.Position

			Hub:AddConn(dragConnName, RunService.RenderStepped:Connect(function()
				if not dragging or not activeInput or not guiObj.Parent then return end
				if activeInput.UserInputState == Enum.UserInputState.Cancel then
					finishInteraction(true)
					return
				end
				local cur = Vector2.new(activeInput.Position.X, activeInput.Position.Y)
				local delta = cur - dragStart
				if delta.Magnitude > 8 then
					movedFar = true
				end
				guiObj.Position = UDim2.new(
					startPos.X.Scale,
					startPos.X.Offset + delta.X,
					startPos.Y.Scale,
					startPos.Y.Offset + delta.Y
				)
			end))
		end
	end)

	guiObj.InputEnded:Connect(function(input)
		if input == activeInput then
			finishInteraction(input.UserInputState == Enum.UserInputState.Cancel)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input == activeInput then
			finishInteraction(input.UserInputState == Enum.UserInputState.Cancel)
		end
	end)
end

-- Nút bấm chống bấm nhầm khi lướt
local tapSeq = 0
local function bindTap(btn, callback)
	tapSeq += 1
	local moveKey = "TapGuard_" .. tapSeq
	local downPos = nil
	local aborted = false
	local curInput = nil

	local function resetGuard()
		curInput = nil
		downPos = nil
		aborted = false
		Hub:DelConn(moveKey)
	end

	btn.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		resetGuard()
		curInput = input
		downPos = Vector2.new(input.Position.X, input.Position.Y)
		aborted = isAnyScrolling or ((os.clock() - lastScrollTime) < 0.14)

		Hub:AddConn(moveKey, UserInputService.InputChanged:Connect(function(chg)
			if not curInput or not downPos then return end
			if chg == curInput or chg.UserInputType == Enum.UserInputType.MouseMovement or chg.UserInputType == Enum.UserInputType.Touch then
				if curInput.UserInputState == Enum.UserInputState.Cancel or isAnyScrolling or ((os.clock() - lastScrollTime) < 0.14) then
					aborted = true
					return
				end
				local dist = (Vector2.new(chg.Position.X, chg.Position.Y) - downPos).Magnitude
				if dist > 6 then
					aborted = true
				end
			end
		end))
	end)

	btn.InputEnded:Connect(function(input)
		if input == curInput then
			local ok = (not aborted) and (downPos ~= nil) and (input.UserInputState ~= Enum.UserInputState.Cancel) and (not isAnyScrolling) and ((os.clock() - lastScrollTime) >= 0.14)
			resetGuard()
			if ok and callback then
				callback()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input == curInput then
			resetGuard()
		end
	end)
end

Hub.Translations = {
	EN = {
		title = "H HUB - RNG Fights",
		tabMain = "Main", tabRoll = "Auto Roll", tabEsp = "ESP", tabHitbox = "Hitbox", tabFixLag = "Fix Lag", tabMisc = "Settings", tabExperimental = "Exp",
		tpSpd = "TP Speed (s):", walkSpd = "Walk Speed:", flySpd = "Fly Speed:",
		jumpSpd = "Jump Power:", gravSpd = "Gravity:", rollSpd = "Roll Speed (s):",
		tpBtn = "Auto TP Coins", walkBtn = "Custom Speed", jumpBtn = "Custom Jump",
		flyBtn = "Fly Mode", gravBtn = "Custom Gravity", noclipBtn = "Noclip Pass-Wall",
		invisBtn = "Invisibility", infJumpBtn = "Infinite Jump",
		autoEquipBtn = "Equip Items", godBtn = "⚡ God Mode Panel",
		espBtn = "ESP Wallhack", hpEspBtn = "ESP HP + SP Bar", selfHpEspBtn = "Self HP + SP", fpsBtn = "Display FPS",
		hitboxShowBtn = "Show Player Hitbox", hitboxExpandBtn = "Expand Hitbox", hitboxSizeLabel = "Hitbox Size:",
		autoPressRadiusLabel = "Click Button Range:", autoPressDelayLabel = "Click Delay (s):",
		autoPressBtn = "Auto Click Buttons", fixLagBtn = "Ultra Fix Lag",
		hideMapBtn = "Hide Map & Players", muteSoundsBtn = "Mute Sounds",
		espColorLabel = "ESP Color:", boardColorLabel = "Board Background Color:",
		themeLabel = "UI Button Color:", textLabel = "UI Text Color:", langLabel = "Language:",
		uiSizeLabel = "Board Size:", uiSizeSmall = "Small", uiSizeMedium = "Medium", uiSizeLarge = "Large",
		targetPlayersLabel = "Target Players:",
		rejoinBtn = "Rejoin", serverHopBtn = "Server Hop", on = "ON", off = "OFF", locked = "LOCKED (OTHER GAME)",
		specBtnToggle = "👁️ Spectate Mode",
		autoHopBtn = "Auto Server Hop (20m)", adminDetectBtn = "Anti-Admin Detector",
		autoRollBtn = "Auto Roll (Stop on Match)", rollOnceBtn = "Roll 1 Time", rollTargetLabel = "Selected: ",
		specClose = "Close Spectate", noOtherPlayers = "No other players found!",
		selectorHeader = "Select Target Attacks", clearAllSelection = "Clear All Selection"
	},
	VI = {
		title = "H HUB - RNG Fights",
		tabMain = "Chính", tabRoll = "Quay Sức Mạnh", tabEsp = "Người chơi/ESP", tabHitbox = "Hitbox", tabFixLag = "Fix Lag", tabMisc = "Cài đặt", tabExperimental = "Thử nghiệm",
		tpSpd = "Tốc độ TP (giây):", walkSpd = "Tốc độ Đi bộ:", flySpd = "Tốc độ Bay:",
		jumpSpd = "Độ Cao Nhảy:", gravSpd = "Trọng Lực Game:", rollSpd = "Tốc độ Roll (giây):",
		tpBtn = "Auto TP Nhặt Xu", walkBtn = "Chỉnh Tốc Độ Đi", jumpBtn = "Chỉnh Độ Nhảy",
		flyBtn = "Chế Độ Bay", gravBtn = "Trọng Lực Tùy Chỉnh", noclipBtn = "Đi Xuyên Tường (Noclip)",
		invisBtn = "Tàng Hình Nhìn Thấy", infJumpBtn = "Nhảy Vô Hạn",
		autoEquipBtn = "Trang Bị Đồ", godBtn = "⚡ Bảng God Mode (Bất Tử)",
		espBtn = "ESP Nhìn Xuyên Tường", hpEspBtn = "ESP Hiển Thị HP + SP", selfHpEspBtn = "Hiển Thị HP + SP Cả Mình", fpsBtn = "Hiển Thị FPS",
		hitboxShowBtn = "Hiện Hitbox Người Chơi", hitboxExpandBtn = "Tăng Hitbox", hitboxSizeLabel = "Kích Thước Hitbox:",
		autoPressRadiusLabel = "Bán kính Click Nút:", autoPressDelayLabel = "Tốc độ Click Nút (s):",
		autoPressBtn = "Auto Click Nút", fixLagBtn = "Siêu Giảm Lag (Max FPS)",
		hideMapBtn = "Ẩn Bản Đồ & Người Khác", muteSoundsBtn = "Tắt Âm Thanh Game",
		espColorLabel = "Màu ESP Xuyên Tường:", boardColorLabel = "Màu Bảng Điều Khiển:",
		themeLabel = "Màu Nút Giao Diện:", textLabel = "Màu Chữ Giao Diện:",
		langLabel = "Ngôn ngữ / Language:",
		uiSizeLabel = "Độ To Nhỏ Bảng:", uiSizeSmall = "Nhỏ", uiSizeMedium = "Vừa", uiSizeLarge = "To",
		targetPlayersLabel = "Số Người Vào Server:",
		rejoinBtn = "Vào Lại Server",
		serverHopBtn = "Đổi Server Khác", on = "BẬT", off = "TẮT", locked = "KHÓA (MỞ Ở GAME KHÁC)",
		specBtnToggle = "👁️ Chế Độ Spectate",
		autoHopBtn = "Tự Động Đổi Server (20p)", adminDetectBtn = "Phát Hiện Admin (Antiban)",
		autoRollBtn = "Auto Roll (Dừng Khi Trúng)", rollOnceBtn = "Quay 1 Lần", rollTargetLabel = "Đã chọn: ",
		specClose = "Đóng Spectate", noOtherPlayers = "Không có người chơi khác!",
		selectorHeader = "Chọn Nhiều Sức Mạnh Mục Tiêu", clearAllSelection = "Bỏ chọn tất cả"
	}
}

-- ==========================================
-- KHỐI 1: HITBOX (HIỆN HITBOX & TĂNG HITBOX - REGISTER SAFE)
-- ==========================================
do
	local origData = {}

	function Hub:RestoreHitboxes()
		for userId, data in pairs(origData) do
			local targetPlayer = Players:GetPlayerByUserId(userId)
			local hrp = targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				pcall(function()
					if data.Size then hrp.Size = data.Size end
					if data.Transparency ~= nil then hrp.Transparency = data.Transparency end
					if data.CanCollide ~= nil then hrp.CanCollide = data.CanCollide end
					if data.Material then hrp.Material = data.Material end
					if data.Color then hrp.Color = data.Color end
					local box = hrp:FindFirstChild("H_HUB_HitboxBox")
					if box then box:Destroy() end
				end)
			end
		end
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and p.Character then
				local hrp = p.Character:FindFirstChild("HumanoidRootPart")
				local box = hrp and hrp:FindFirstChild("H_HUB_HitboxBox")
				if box then pcall(function() box:Destroy() end) end
			end
		end
		origData = {}
	end

	function Hub:UpdateHitboxes()
		if not self.State.hitboxShowEnabled and not self.State.hitboxExpandEnabled then
			self:RestoreHitboxes()
			return
		end
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and p.Character then
				local hrp = p.Character:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					if not origData[p.UserId] then
						origData[p.UserId] = {
							Size = hrp.Size,
							Transparency = hrp.Transparency,
							CanCollide = hrp.CanCollide,
							Material = hrp.Material,
							Color = hrp.Color
						}
					end
					local orig = origData[p.UserId]
					if self.State.hitboxExpandEnabled then
						hrp.Size = Vector3.new(self.Config.hitboxSize, self.Config.hitboxSize, self.Config.hitboxSize)
						hrp.CanCollide = false
					else
						if orig and orig.Size then hrp.Size = orig.Size end
						if orig and orig.CanCollide ~= nil then hrp.CanCollide = orig.CanCollide end
					end
					local box = hrp:FindFirstChild("H_HUB_HitboxBox")
					if self.State.hitboxShowEnabled then
						hrp.Transparency = self.Config.hitboxTransparency
						hrp.Color = self.Config.hitboxColor
						hrp.Material = Enum.Material.ForceField
						if not box then
							box = Instance.new("SelectionBox")
							box.Name = "H_HUB_HitboxBox"
							box.Adornee = hrp
							box.Color3 = Color3.fromRGB(255, 255, 255)
							box.LineThickness = 0.05
							box.Parent = hrp
						end
					else
						if orig then
							if orig.Transparency ~= nil then hrp.Transparency = orig.Transparency end
							if orig.Material then hrp.Material = orig.Material end
							if orig.Color then hrp.Color = orig.Color end
						end
						if box then box:Destroy() end
					end
				end
			end
		end
	end

	function Hub:ToggleHitbox(mode, state)
		if mode == "show" then
			self.State.hitboxShowEnabled = state
		elseif mode == "expand" then
			self.State.hitboxExpandEnabled = state
		end
		if self.State.hitboxShowEnabled or self.State.hitboxExpandEnabled then
			self:AddConn("HitboxLoop", RunService.RenderStepped:Connect(function()
				pcall(function() Hub:UpdateHitboxes() end)
			end))
			pcall(function() self:UpdateHitboxes() end)
		else
			self:DelConn("HitboxLoop")
			self:RestoreHitboxes()
		end
	end

	Hub:AddConn("HitboxPlayerRemoving", Players.PlayerRemoving:Connect(function(p)
		if p then origData[p.UserId] = nil end
	end))
end

-- ==========================================
-- KHỐI 2: CẢNH BÁO AN TOÀN, SERVER HOP & ANTIBAN
-- ==========================================
do
	local pendingOk, pendingCancel, alertAction = nil, nil, nil

	local banPopup = Instance.new("Frame")
	banPopup.Size = UDim2.fromOffset(340, 150)
	banPopup.Position = UDim2.new(0.5, -170, 0.35, -75)
	banPopup.BackgroundColor3 = Color3.fromRGB(25, 20, 25)
	banPopup.BorderSizePixel = 0
	banPopup.Visible = false
	banPopup.ZIndex = 99999
	banPopup.Parent = screenGui
	Instance.new("UICorner", banPopup).CornerRadius = UDim.new(0, 10)
	local bwStroke = Instance.new("UIStroke"); bwStroke.Color = Color3.fromRGB(255, 50, 50); bwStroke.Thickness = 2; bwStroke.Parent = banPopup

	local bwTitle = Instance.new("TextLabel")
	bwTitle.Size = UDim2.new(1, 0, 0, 35); bwTitle.BackgroundTransparency = 1; bwTitle.Text = "⚠️ CẢNH BÁO: BẠN CÓ THỂ BỊ BAN"
	bwTitle.TextColor3 = Color3.fromRGB(255, 60, 60); bwTitle.Font = Hub.Font; bwTitle.TextSize = 13; bwTitle.Parent = banPopup

	local bwDesc = Instance.new("TextLabel")
	bwDesc.Size = UDim2.new(1, -20, 0, 55); bwDesc.Position = UDim2.new(0, 10, 0, 35); bwDesc.BackgroundTransparency = 1
	bwDesc.Text = ""; bwDesc.TextColor3 = Color3.fromRGB(255, 255, 255); bwDesc.Font = Hub.Font; bwDesc.TextSize = 11; bwDesc.TextWrapped = true; bwDesc.Parent = banPopup

	local bwBtnConfirm = Instance.new("TextButton")
	bwBtnConfirm.Size = UDim2.new(0, 145, 0, 30); bwBtnConfirm.Position = UDim2.new(0, 15, 1, -40); bwBtnConfirm.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
	bwBtnConfirm.Text = "Bật luôn"; bwBtnConfirm.TextColor3 = Color3.fromRGB(255, 255, 255); bwBtnConfirm.Font = Hub.Font; bwBtnConfirm.TextSize = 12; bwBtnConfirm.Parent = banPopup
	Instance.new("UICorner", bwBtnConfirm).CornerRadius = UDim.new(0, 6)

	local bwBtnCancel = Instance.new("TextButton")
	bwBtnCancel.Size = UDim2.new(0, 145, 0, 30); bwBtnCancel.Position = UDim2.new(1, -160, 1, -40); bwBtnCancel.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
	bwBtnCancel.Text = "Thôi (Tắt)"; bwBtnCancel.TextColor3 = Color3.fromRGB(255, 255, 255); bwBtnCancel.Font = Hub.Font; bwBtnCancel.TextSize = 12; bwBtnCancel.Parent = banPopup
	Instance.new("UICorner", bwBtnCancel).CornerRadius = UDim.new(0, 6)

	bindTap(bwBtnConfirm, function()
		banPopup.Visible = false
		if pendingOk then local fn = pendingOk; pendingOk, pendingCancel = nil, nil; fn(true) end
	end)
	bindTap(bwBtnCancel, function()
		banPopup.Visible = false
		if pendingCancel then local fn = pendingCancel; pendingOk, pendingCancel = nil, nil; fn() end
	end)

	function Hub:CheckSafety(kind, val, okCb, cancelCb)
		if (kind == "walk" and val > 50) or (kind == "jump" and val > 30) then
			banPopup.Visible = true
			bwDesc.Text = "Cảnh báo: " .. (kind == "walk" and ("Tốc độ đi (" .. val .. " > 50)") or ("Độ cao nhảy (" .. val .. " > 30)")) .. ". Bạn có thể bị ban!"
			pendingOk, pendingCancel = okCb, cancelCb
			return false
		end
		okCb(true)
		return true
	end

	function Hub:ServerHop(desiredPlayers)
		task.spawn(function()
			local placeId = game.PlaceId
			local targetCount = math.max(1, math.floor(tonumber(desiredPlayers) or tonumber(Hub.Config.targetServerPlayers) or 1))
			local url = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100"
			local ok, res = pcall(function() return HttpService:JSONDecode(game:HttpGet(url)) end)
			if ok and res and res.data then
				local bestSrv = nil
				local bestDiff = math.huge
				local bestPlaying = -1
				for _, srv in ipairs(res.data) do
					if srv.id ~= game.JobId and type(srv.playing) == "number" and type(srv.maxPlayers) == "number" and srv.playing < srv.maxPlayers then
						local diff = math.abs(srv.playing - targetCount)
						if diff < bestDiff or (diff == bestDiff and srv.playing > bestPlaying) then
							bestDiff = diff
							bestPlaying = srv.playing
							bestSrv = srv
						end
					end
				end
				if bestSrv then
					pcall(function() TeleportService:TeleportToPlaceInstance(placeId, bestSrv.id, player) end)
					return
				end
			end
			pcall(function() TeleportService:Teleport(placeId, player) end)
		end)
	end

	function Hub:Rejoin()
		pcall(function()
			if #Players:GetPlayers() <= 1 then TeleportService:Teleport(game.PlaceId, player)
			else TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player) end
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
	local aStroke = Instance.new("UIStroke"); aStroke.Color = Color3.fromRGB(255, 100, 100); aStroke.Thickness = 2; aStroke.Parent = alertPopup

	local alertTitle = Instance.new("TextLabel")
	alertTitle.Size = UDim2.new(1, 0, 0, 35); alertTitle.BackgroundTransparency = 1; alertTitle.Text = "⚠️ CẢNH BÁO BẢO MẬT"
	alertTitle.TextColor3 = Color3.fromRGB(255, 80, 80); alertTitle.Font = Hub.Font; alertTitle.TextSize = 14; alertTitle.Parent = alertPopup

	local alertDesc = Instance.new("TextLabel")
	alertDesc.Size = UDim2.new(1, -20, 0, 50); alertDesc.Position = UDim2.new(0, 10, 0, 35); alertDesc.BackgroundTransparency = 1
	alertDesc.Text = ""; alertDesc.TextColor3 = Color3.fromRGB(255, 255, 255); alertDesc.Font = Hub.Font; alertDesc.TextSize = 12; alertDesc.TextWrapped = true; alertDesc.Parent = alertPopup

	local btnNow = Instance.new("TextButton")
	btnNow.Size = UDim2.new(0, 135, 0, 30); btnNow.Position = UDim2.new(0, 15, 1, -40); btnNow.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
	btnNow.Text = "Chuyển ngay"; btnNow.TextColor3 = Color3.fromRGB(255, 255, 255); btnNow.Font = Hub.Font; btnNow.TextSize = 12; btnNow.Parent = alertPopup
	Instance.new("UICorner", btnNow).CornerRadius = UDim.new(0, 6)

	local btnIgnore = Instance.new("TextButton")
	btnIgnore.Size = UDim2.new(0, 135, 0, 30); btnIgnore.Position = UDim2.new(1, -150, 1, -40); btnIgnore.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
	btnIgnore.Text = "Kệ"; btnIgnore.TextColor3 = Color3.fromRGB(255, 255, 255); btnIgnore.Font = Hub.Font; btnIgnore.TextSize = 12; btnIgnore.Parent = alertPopup
	Instance.new("UICorner", btnIgnore).CornerRadius = UDim.new(0, 6)

	bindTap(btnNow, function()
		alertPopup.Visible = false
		Hub:DelTask("AlertCountdownTask")
		if alertAction then alertAction() end
	end)
	bindTap(btnIgnore, function()
		alertPopup.Visible = false
		Hub:DelTask("AlertCountdownTask")
	end)

	local function showAlert(tStr, dStr, cb, sec)
		alertTitle.Text = tStr
		alertDesc.Text = dStr
		alertAction = cb
		alertPopup.Visible = true
		if sec then
			Hub:AddTask("AlertCountdownTask", task.spawn(function()
				for i = sec, 1, -1 do
					if not alertPopup.Visible then break end
					alertDesc.Text = dStr .. " (" .. i .. "s)"
					task.wait(1)
				end
				if alertPopup.Visible then
					alertPopup.Visible = false
					if alertAction then alertAction() end
				end
				Hub.Tasks["AlertCountdownTask"] = nil
			end))
		end
	end

	local function isAdminOrDev(p)
		if not p then return false end
		local ok, inGrp = pcall(function() return p:IsInGroup(12000000) end)
		if ok and inGrp then return true end
		if p.UserId == game.CreatorId then return true end
		local n, d = p.Name:lower(), p.DisplayName:lower()
		return n:find("admin") or n:find("owner") or n:find("developer") or d:find("admin") or d:find("owner") or d:find("dev")
	end

	Hub:AddTask("AutoHopLoop", task.spawn(function()
		while true do
			task.wait(1170)
			if Hub.State.autoServerHopEnabled then
				showAlert("⚠️ CHUYỂN SERVER ĐỊNH KỲ", "Sắp chuyển sang server mới để tránh quét bảo mật!", function() Hub:ServerHop() end, 30)
			else
				task.wait(30)
			end
		end
	end))

	Hub:AddTask("AdminLoop", task.spawn(function()
		while true do
			task.wait(5)
			if Hub.State.adminDetectorEnabled then
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= player and isAdminOrDev(p) then
						showAlert("🚨 PHÁT HIỆN ADMIN TRONG SERVER!", "Có admin (" .. p.Name .. ") trong server. Đang chuẩn bị chuyển...", function() Hub:ServerHop() end, 10)
						break
					end
				end
			end
		end
	end))
end

-- ==========================================
-- KHỐI 3: AUTO ROLL ĐA MỤC TIÊU (MẶC ĐỊNH & MIN 0.01s)
-- ==========================================
do
	Hub.Attacks = {
		"Punch", "Slap", "Laser", "Shockwave", "Rage", "Get Out", "Streak",
		"Rapid Fire", "Phase", "Nope", "Party", "Rock", "UltraPunch", "Orbital Strike",
		"Nani", "Bounty", "Randomized",
		"Ultra Instinct", "Cloned", "Cyborg", "Time God",
		"360-NoScope", "Divinity", "SuperCharged", "Supernova", "Gravity", "Hacker",
		"D E A T H", "Singularity", "Eternal", "E R R O R", "Present", "Ghost",
		"Reverse", "Hellfire", "Reaper", "Nuke", "Santa Claus"
	}
	Hub.SelectedAttacks = {}

	local function resetDefaultAttacks()
		Hub.SelectedAttacks = {}
		local active = false
		for _, atk in ipairs(Hub.Attacks) do
			if string.lower(atk) == "ultra instinct" then active = true end
			if active then Hub.SelectedAttacks[atk] = true end
		end
		Hub.SelectedAttacks["Santa Claus"] = true
	end
	resetDefaultAttacks()

	local genId = 0
	local diedConn, remConn = nil, nil

	local function disconnectRollSignals()
		if diedConn then diedConn:Disconnect(); diedConn = nil end
		if remConn then remConn:Disconnect(); remConn = nil end
	end

	function Hub:StopAutoRoll()
		genId += 1
		self.State.autoRollEnabled = false
		self.Tasks["AutoRollTask"] = nil
		disconnectRollSignals()
		if self.AutoRollUI then pcall(self.AutoRollUI, false) end
	end

	function Hub:RollOnce()
		local evFolder = ReplicatedStorage:FindFirstChild("EventsFolder")
		local genEv = evFolder and evFolder:FindFirstChild("GenerateAttack")
		if not genEv or not genEv:IsA("RemoteEvent") then return false end
		return pcall(function() genEv:FireServer("Random") end)
	end

	local function hasMatchedAttack()
		local count = 0
		for _, v in pairs(Hub.SelectedAttacks) do if v then count += 1 end end
		if count == 0 then return false end

		local function scan(cont)
			if not cont then return false end
			for _, item in ipairs(cont:GetChildren()) do
				local low = string.lower(item.Name)
				for target, sel in pairs(Hub.SelectedAttacks) do
					if sel then
						local want = string.lower(target)
						if low == want or string.find(low, want, 1, true) then return true end
						if want == "santa claus" and string.find(low, "santa", 1, true) then return true end
					end
				end
			end
			return false
		end

		return scan(player:FindFirstChildOfClass("Backpack")) or scan(player.Character)
	end

	function Hub:ToggleAutoRoll(state)
		if not state then
			self:StopAutoRoll()
			return
		end
		self:StopAutoRoll()

		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not char or not hum or hum.Health <= 0 then
			if self.AutoRollUI then pcall(self.AutoRollUI, false) end
			return
		end

		genId += 1
		local myGen = genId
		self.State.autoRollEnabled = true
		if self.AutoRollUI then pcall(self.AutoRollUI, true) end

		diedConn = hum.Died:Connect(function()
			if genId == myGen then Hub:StopAutoRoll() end
		end)
		remConn = player.CharacterRemoving:Connect(function(rc)
			if rc == char and genId == myGen then Hub:StopAutoRoll() end
		end)

		self.Tasks["AutoRollTask"] = task.spawn(function()
			task.wait()
			while Hub.State.autoRollEnabled and genId == myGen do
				if player.Character ~= char or not char.Parent or hum.Health <= 0 then
					Hub:StopAutoRoll()
					return
				end
				local okCheck, matched = pcall(hasMatchedAttack)
				if not okCheck or matched then
					Hub:StopAutoRoll()
					return
				end
				if not Hub:RollOnce() then
					Hub:StopAutoRoll()
					return
				end
				local delaySec = math.max(tonumber(Hub.Config.rollDelay) or 0.01, 0.01)
				local elapsed = 0
				while elapsed < delaySec and Hub.State.autoRollEnabled and genId == myGen do
					elapsed += task.wait(math.min(0.01, delaySec - elapsed))
				end
			end
		end)
	end
end

-- ==========================================
-- KHỐI 4: CÁC TÍNH NĂNG PHỤ TRỢ & ESP HP + SP
-- ==========================================
do
	local hiddenObjs, mutedSnds, savedTrans = {}, {}, {}
	local origHip

	-- Dọn mọi ESP hộp quà cũ nếu từng chạy bản trước
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d.Name == "H_HUB_GiftESP" or d.Name == "H_HUB_GiftTag" then
			pcall(function() d:Destroy() end)
		end
	end

	local function removeFly(char)
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			local bg = root:FindFirstChild("FlyGyro")
			local bv = root:FindFirstChild("FlyVelocity")
			if bg then bg:Destroy() end
			if bv then bv:Destroy() end
		end
	end

	function Hub:EquipItems()
		task.spawn(function()
			local ev = ReplicatedStorage:FindFirstChild("Equip")
			if not ev or not ev:IsA("RemoteEvent") then return end
			local items = {"PieThrow","SmallPotion","GiantPotion","GhostPotion","Healing","GravityPotion","Bloxiade","ClownBomb"}
			for _, it in ipairs(items) do pcall(function() ev:FireServer("UNEQUIP", it) end); task.wait(0.03) end
			task.wait(0.2)
			for _, it in ipairs(items) do pcall(function() ev:FireServer("EQUIP", it) end); task.wait(0.03) end
		end)
	end

	function Hub:ToggleMute(state)
		self.State.muteAllSoundsEnabled = state
		if state then
			for _, v in ipairs(game:GetDescendants()) do
				if v:IsA("Sound") then mutedSnds[v] = v.Volume; v.Volume = 0 end
			end
			self:AddConn("MuteAdded", game.DescendantAdded:Connect(function(v)
				if Hub.State.muteAllSoundsEnabled and v:IsA("Sound") then mutedSnds[v] = v.Volume; v.Volume = 0 end
			end))
		else
			self:DelConn("MuteAdded")
			for s, vol in pairs(mutedSnds) do if s and s.Parent then pcall(function() s.Volume = vol end) end end
			mutedSnds = {}
		end
	end

	function Hub:ToggleHideMap(state)
		self.State.hideMapOthersEnabled = state
		local char = player.Character
		local bp = player:FindFirstChild("Backpack")
		if state then
			for _, v in ipairs(Workspace:GetDescendants()) do
				if v:IsA("BasePart") and v ~= char and not (char and v:IsDescendantOf(char)) and v ~= bp and not (bp and v:IsDescendantOf(bp)) then
					hiddenObjs[v] = v.LocalTransparencyModifier
					v.LocalTransparencyModifier = 1
				end
			end
			self:AddConn("HideMapAdded", Workspace.DescendantAdded:Connect(function(v)
				local c = player.Character
				local b = player:FindFirstChild("Backpack")
				if Hub.State.hideMapOthersEnabled and v:IsA("BasePart") and v ~= c and not (c and v:IsDescendantOf(c)) and v ~= b and not (b and v:IsDescendantOf(b)) then
					hiddenObjs[v] = v.LocalTransparencyModifier
					v.LocalTransparencyModifier = 1
				end
			end))
		else
			self:DelConn("HideMapAdded")
			for obj, val in pairs(hiddenObjs) do if obj and obj.Parent and obj:IsA("BasePart") then obj.LocalTransparencyModifier = val end end
			hiddenObjs = {}
		end
	end

	function Hub:ToggleFixLag(state)
		self.State.fixLagEnabled = state
		pcall(function()
			if state then
				Lighting.GlobalShadows = false
				Lighting.FogEnd = 9e9; Lighting.FogStart = 9e9
				Lighting.Brightness = 1
				Lighting.Technology = Enum.Technology.Compatibility
			else
				Lighting.GlobalShadows = self.OrigLighting.GlobalShadows
				Lighting.FogEnd = self.OrigLighting.FogEnd
				Lighting.FogStart = self.OrigLighting.FogStart
				Lighting.Brightness = self.OrigLighting.Brightness
				Lighting.Technology = self.OrigLighting.Technology
			end
		end)
	end

	function Hub:ToggleAutoPress(state)
		self.State.autoPressButtonEnabled = state
		if state then
			self:AddTask("AutoPressTask", task.spawn(function()
				while Hub.State.autoPressButtonEnabled do
					pcall(function()
						local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
						if root then
							for _, v in ipairs(Workspace:GetDescendants()) do
								if not Hub.State.autoPressButtonEnabled then break end
								local pos = v:IsA("BasePart") and v.Position or (v:IsA("PVInstance") and v:GetPivot().Position)
								if pos and (root.Position - pos).Magnitude <= Hub.Config.autoPressRadius then
									if v:IsA("ClickDetector") and fireclickdetector then fireclickdetector(v)
									elseif v:IsA("ProximityPrompt") and fireproximityprompt then fireproximityprompt(v) end
								end
							end
						end
					end)
					task.wait(math.max(Hub.Config.autoPressDelay, 0.05))
				end
				Hub.Tasks["AutoPressTask"] = nil
			end))
		else
			self:DelTask("AutoPressTask")
		end
	end

	function Hub:ToggleNoclip(state)
		self.State.noclipEnabled = state
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if state then
			if hum and not origHip then origHip = hum.HipHeight; hum.HipHeight = origHip + 0.5 end
			self:AddConn("NoclipLoop", RunService.Stepped:Connect(function()
				local c = player.Character
				if c then
					for _, part in ipairs(c:GetDescendants()) do
						if part:IsA("BasePart") then part.CanCollide = false end
					end
				end
			end))
		else
			self:DelConn("NoclipLoop")
			if hum and origHip then hum.HipHeight = origHip; origHip = nil end
		end
	end

	function Hub:ToggleInvis(state)
		self.State.invisibleEnabled = state
		if state then
			savedTrans = {}
			self:AddConn("InvisLoop", RunService.RenderStepped:Connect(function()
				local c = player.Character
				if c then
					for _, child in ipairs(c:GetDescendants()) do
						if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
							if savedTrans[child] == nil then savedTrans[child] = child.Transparency end
							child.Transparency = 1
						end
					end
				end
			end))
		else
			self:DelConn("InvisLoop")
			for child, tr in pairs(savedTrans) do if child and child.Parent then child.Transparency = tr end end
			savedTrans = {}
		end
	end

	function Hub:ToggleFly(state)
		if state and not isUnlockedForOtherGame() then
			self.State.flyEnabled = false
			removeFly(player.Character)
			return
		end
		self.State.flyEnabled = state
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if state then
			if not char or not root or not hum then return end
			removeFly(char)
			hum.PlatformStand = true
			local bg = Instance.new("BodyGyro"); bg.Name = "FlyGyro"; bg.P = 9e4; bg.MaxTorque = Vector3.new(9e4, 9e4, 9e4); bg.CFrame = root.CFrame; bg.Parent = root
			local bv = Instance.new("BodyVelocity"); bv.Name = "FlyVelocity"; bv.Velocity = Vector3.zero; bv.MaxForce = Vector3.new(9e4, 9e4, 9e4); bv.Parent = root
			self:AddConn("FlyLoop", RunService.RenderStepped:Connect(function()
				if not Hub.State.flyEnabled or not char.Parent or not root.Parent or not hum.Parent then removeFly(char); return end
				local cam = Workspace.CurrentCamera
				local dir = hum.MoveDirection
				bv.Velocity = (dir.Magnitude > 0 and cam) and (dir * Hub.Config.flySpeed) or Vector3.zero
				bg.CFrame = cam and cam.CFrame or root.CFrame
			end))
		else
			self:DelConn("FlyLoop")
			removeFly(char)
			if hum then hum.PlatformStand = false end
		end
	end

	function Hub:ToggleInfJump(state)
		self.State.infJumpEnabled = state
		if state then
			self:AddConn("InfJumpReq", UserInputService.JumpRequest:Connect(function()
				if Hub.State.infJumpEnabled then
					local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health > 0 then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
				end
			end))
		else
			self:DelConn("InfJumpReq")
		end
	end

	-- Tính màu HP mượt: >= 100 HP là xanh lá, 50% là vàng, <= 25% đổ về đỏ
	local function getSmoothHpColor(hp, maxHp)
		local green = Color3.fromRGB(0, 230, 80)
		local yellow = Color3.fromRGB(255, 220, 0)
		local red = Color3.fromRGB(255, 35, 35)

		if hp >= 100 then
			return green
		end
		local safeMax = (maxHp and maxHp > 0) and maxHp or 100
		local ratio = math.clamp(hp / math.min(safeMax, 100), 0, 1)
		if ratio >= 0.5 then
			local t = (ratio - 0.5) / 0.5
			return yellow:Lerp(green, t)
		else
			local t = ratio / 0.5
			return red:Lerp(yellow, t)
		end
	end

	local SP_BLUE_HEX = "#28A0FF" -- Màu xanh biển cho SP

	local function colorToHex(c)
		local r = math.clamp(math.floor(c.R * 255 + 0.5), 0, 255)
		local g = math.clamp(math.floor(c.G * 255 + 0.5), 0, 255)
		local b = math.clamp(math.floor(c.B * 255 + 0.5), 0, 255)
		return string.format("#%02X%02X%02X", r, g, b)
	end

	local function getPlayerSpeed(p, char, hum)
		local spd = hum and hum.WalkSpeed or 16
		if p then
			local attr = p:GetAttribute("WalkSpeed") or p:GetAttribute("Speed")
			if type(attr) == "number" and attr > 0 then
				spd = attr
			end
		end
		if char then
			local attr = char:GetAttribute("WalkSpeed") or char:GetAttribute("Speed")
			if type(attr) == "number" and attr > 0 then
				spd = attr
			end
		end
		return math.max(0, math.floor(spd + 0.5))
	end

	local hpConns = {}
	local function clearHpEspOnChar(char, userId, includeSelf)
		if userId and hpConns[userId] then
			for _, c in ipairs(hpConns[userId]) do pcall(function() c:Disconnect() end) end
			hpConns[userId] = nil
		end
		if not char then return end
		local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
		if head then
			local hGui = head:FindFirstChild("H_HUB_HpESP")
			if hGui then pcall(function() hGui:Destroy() end) end
			if includeSelf then
				local sGui = head:FindFirstChild("H_HUB_SelfHpESP")
				if sGui then pcall(function() sGui:Destroy() end) end
			end
		end
	end

	local function updateCharHpGui(p, char, isSelf)
		if not p or not char or not char.Parent then return end
		local adornee = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not adornee or not hum then return end

		local guiName = isSelf and "H_HUB_SelfHpESP" or "H_HUB_HpESP"
		local bb = adornee:FindFirstChild(guiName)
		if not bb then
			bb = Instance.new("BillboardGui")
			bb.Name = guiName
			bb.Adornee = adornee
			bb.Size = isSelf and UDim2.fromOffset(186, 38) or UDim2.fromOffset(180, 24)
			bb.StudsOffset = isSelf and Vector3.new(0, 5.4, 0) or Vector3.new(0, 3.6, 0)
			bb.AlwaysOnTop = true
			bb.Parent = adornee

			local barBg = Instance.new("Frame")
			barBg.Name = "BarBg"
			barBg.Size = UDim2.new(1, 0, 0, 6)
			barBg.Position = isSelf and UDim2.new(0, 0, 0, 17) or UDim2.new(0, 0, 1, -6)
			barBg.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
			barBg.BorderSizePixel = 0
			barBg.Parent = bb
			Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 3)

			local barFill = Instance.new("Frame")
			barFill.Name = "Fill"
			barFill.Size = UDim2.fromScale(1, 1)
			barFill.BackgroundColor3 = getSmoothHpColor(hum.Health, hum.MaxHealth)
			barFill.BorderSizePixel = 0
			barFill.Parent = barBg
			Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 3)

			local lb = Instance.new("TextLabel")
			lb.Name = "HpText"
			lb.Size = UDim2.new(1, 0, 0, 15)
			lb.Position = UDim2.new(0, 0, 0, 0)
			lb.BackgroundTransparency = 1
			lb.RichText = true
			lb.TextColor3 = Color3.new(1, 1, 1)
			lb.TextStrokeTransparency = 0
			lb.TextStrokeColor3 = Color3.new(0, 0, 0)
			lb.TextScaled = true
			lb.Font = Hub.Font
			lb.Parent = bb

			if isSelf then
				local numLb = Instance.new("TextLabel")
				numLb.Name = "SelfHpNum"
				numLb.Size = UDim2.new(1, 0, 0, 14)
				numLb.Position = UDim2.new(0, 0, 0, 24)
				numLb.BackgroundTransparency = 1
				numLb.RichText = true
				numLb.TextColor3 = Color3.new(1, 1, 1)
				numLb.TextStrokeTransparency = 0
				numLb.TextStrokeColor3 = Color3.new(0, 0, 0)
				numLb.TextScaled = true
				numLb.Font = Hub.Font
				numLb.Parent = bb
			end
		end

		local hp = math.max(0, math.floor(hum.Health + 0.5))
		local maxHp = math.max(1, math.floor(hum.MaxHealth + 0.5))
		local sp = getPlayerSpeed(p, char, hum)
		local col = getSmoothHpColor(hum.Health, hum.MaxHealth)
		local hpHex = colorToHex(col)
		local ratio = math.clamp(hum.Health / maxHp, 0, 1)

		local lb = bb:FindFirstChild("HpText")
		if lb then
			lb.RichText = true
			lb.TextColor3 = Color3.new(1, 1, 1)
			local prefix = isSelf and "YOU " or ""
			lb.Text = string.format(
				"<font color=\"%s\">%sHP: %d/%d</font> | <font color=\"%s\">%dSP</font>",
				hpHex, prefix, hp, maxHp, SP_BLUE_HEX, sp
			)
		end
		local barBg = bb:FindFirstChild("BarBg")
		local fill = barBg and barBg:FindFirstChild("Fill")
		if fill then
			fill.BackgroundColor3 = col
			fill.Size = UDim2.fromScale(ratio, 1)
		end
		if isSelf then
			local numLb = bb:FindFirstChild("SelfHpNum")
			if numLb then
				numLb.RichText = true
				numLb.TextColor3 = Color3.new(1, 1, 1)
				numLb.Text = string.format(
					"<font color=\"%s\">%dHP</font> | <font color=\"%s\">%dSP</font>",
					hpHex, hp, SP_BLUE_HEX, sp
				)
			end
		end
	end

	local function bindPlayerHp(p)
		if not p then return end
		local isSelf = (p == player)
		if hpConns[p.UserId] then
			for _, c in ipairs(hpConns[p.UserId]) do pcall(function() c:Disconnect() end) end
		end
		hpConns[p.UserId] = {}

		local function shouldShow()
			return isSelf and Hub.State.selfHpEspEnabled or ((not isSelf) and Hub.State.hpEspEnabled)
		end

		local function hookChar(char)
			if not char then return end
			clearHpEspOnChar(char, nil, isSelf)
			if not shouldShow() then return end
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then
				updateCharHpGui(p, char, isSelf)
				table.insert(hpConns[p.UserId], hum.HealthChanged:Connect(function()
					if shouldShow() and p.Parent then
						updateCharHpGui(p, char, isSelf)
					else
						clearHpEspOnChar(char, nil, isSelf)
					end
				end))
				table.insert(hpConns[p.UserId], hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
					if shouldShow() and p.Parent then
						updateCharHpGui(p, char, isSelf)
					end
				end))
			end
			table.insert(hpConns[p.UserId], char.ChildAdded:Connect(function(child)
				if child:IsA("Humanoid") and shouldShow() and p.Parent then
					updateCharHpGui(p, char, isSelf)
					table.insert(hpConns[p.UserId], child.HealthChanged:Connect(function()
						if shouldShow() and p.Parent then
							updateCharHpGui(p, char, isSelf)
						end
					end))
					table.insert(hpConns[p.UserId], child:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
						if shouldShow() and p.Parent then
							updateCharHpGui(p, char, isSelf)
						end
					end))
				end
			end))
		end

		if p.Character then hookChar(p.Character) end
		table.insert(hpConns[p.UserId], p.CharacterAdded:Connect(hookChar))
	end

	function Hub:UpdateHpESP()
		for _, p in ipairs(Players:GetPlayers()) do
			if p == player then
				if self.State.selfHpEspEnabled then
					if not hpConns[p.UserId] then bindPlayerHp(p) end
					if p.Character then updateCharHpGui(p, p.Character, true) end
				else
					clearHpEspOnChar(p.Character, p.UserId, true)
				end
			else
				if self.State.hpEspEnabled then
					if not hpConns[p.UserId] then bindPlayerHp(p) end
					if p.Character then updateCharHpGui(p, p.Character, false) end
				else
					clearHpEspOnChar(p.Character, p.UserId, false)
				end
			end
		end
	end

	local function clearEspOnChar(char)
		if not char then return end
		local h = char:FindFirstChild("H_HUB_ESP"); if h then h:Destroy() end
		local head = char:FindFirstChild("Head"); local n = head and head:FindFirstChild("H_HUB_NameESP"); if n then n:Destroy() end
	end

	function Hub:UpdateESP()
		for _, p in ipairs(Players:GetPlayers()) do if p.Character then clearEspOnChar(p.Character) end end
		if self.State.espEnabled then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= player and p.Character then
					local head = p.Character:FindFirstChild("Head")
					if head and not head:FindFirstChild("H_HUB_NameESP") then
						local bb = Instance.new("BillboardGui"); bb.Name = "H_HUB_NameESP"; bb.Adornee = head; bb.Size = UDim2.fromOffset(150, 30); bb.StudsOffset = Vector3.new(0, 2.5, 0); bb.AlwaysOnTop = true
						local lb = Instance.new("TextLabel"); lb.Size = UDim2.fromScale(1, 1); lb.BackgroundTransparency = 1; lb.Text = p.DisplayName .. " (@" .. p.Name .. ")"; lb.TextColor3 = self.EspColor; lb.TextStrokeTransparency = 0; lb.TextStrokeColor3 = Color3.new(0, 0, 0); lb.TextScaled = true; lb.Font = self.Font; lb.Parent = bb
						bb.Parent = head
					end
					if not p.Character:FindFirstChild("H_HUB_ESP") then
						local hl = Instance.new("Highlight"); hl.Name = "H_HUB_ESP"; hl.Adornee = p.Character; hl.FillTransparency = 0.5; hl.OutlineColor = Color3.new(1, 1, 1); hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; hl.FillColor = self.EspColor; hl.Parent = p.Character
					end
				end
			end
		end
		self:UpdateHpESP()
	end

	-- Đăng ký theo dõi HP + SP (cả người chơi khác lẫn chính mình)
	for _, p in ipairs(Players:GetPlayers()) do
		bindPlayerHp(p)
	end
	Hub:AddConn("HpPlayerAdded", Players.PlayerAdded:Connect(function(p)
		bindPlayerHp(p)
		task.defer(function()
			if p.Character then
				if p == player and Hub.State.selfHpEspEnabled then
					updateCharHpGui(p, p.Character, true)
				elseif p ~= player and Hub.State.hpEspEnabled then
					updateCharHpGui(p, p.Character, false)
				end
			end
		end)
	end))
	Hub:AddConn("HpPlayerRemoving", Players.PlayerRemoving:Connect(function(p)
		if p then
			clearHpEspOnChar(p.Character, p.UserId, p == player)
		end
	end))
	Hub:AddTask("HpSyncLoop", task.spawn(function()
		while true do
			task.wait(0.35)
			if Hub.State.hpEspEnabled or Hub.State.selfHpEspEnabled then
				pcall(function() Hub:UpdateHpESP() end)
			end
		end
	end))

	Hub:AddTask("AutoTPTask", task.spawn(function()
		while true do
			task.wait(math.max(Hub.Config.tpSpeed, 0.05))
			if Hub.State.tpEnabled then
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if char and hum and root and hum.Health > 0 then
					for _, part in ipairs(Workspace:GetDescendants()) do
						if not Hub.State.tpEnabled then break end
						if part:IsA("BasePart") and part.Name == Hub.Config.coinName and part.Parent and root.Parent then
							root.CFrame = CFrame.new(part.Position + Vector3.new(0, 1, 0))
							hum:Move(Vector3.new(1, 0, 0), true); hum.Jump = false
							task.wait(math.max(Hub.Config.tpSpeed, 0.05))
						end
					end
				end
			end
		end
	end))

	Hub:AddConn("CharRespawnSync", player.CharacterAdded:Connect(function(newChar)
		origHip = nil
		if Hub.State.autoRollEnabled then Hub:StopAutoRoll() end
		if Hub.State.selfHpEspEnabled then
			task.defer(function()
				if Hub.State.selfHpEspEnabled and player.Character == newChar then
					updateCharHpGui(player, newChar, true)
				end
			end)
		end
		if Hub.State.flyEnabled and isUnlockedForOtherGame() then
			task.defer(function()
				if Hub.State.flyEnabled and player.Character == newChar then Hub:ToggleFly(true) end
			end)
		else
			Hub.State.flyEnabled = false
		end
	end))

	function Hub:CleanupAll()
		self.State.hitboxShowEnabled = false
		self.State.hitboxExpandEnabled = false
		self.State.hpEspEnabled = false
		self.State.selfHpEspEnabled = false
		for _, p in ipairs(Players:GetPlayers()) do
			clearHpEspOnChar(p.Character, p.UserId, p == player)
		end
		self:RestoreHitboxes()
		for k, c in pairs(self.Connections) do pcall(function() c:Disconnect() end); self.Connections[k] = nil end
		for k, t in pairs(self.Tasks) do pcall(function() task.cancel(t) end); self.Tasks[k] = nil end
		pcall(function()
			Lighting.GlobalShadows = self.OrigLighting.GlobalShadows
			Lighting.FogEnd = self.OrigLighting.FogEnd
			Lighting.FogStart = self.OrigLighting.FogStart
			Lighting.Brightness = self.OrigLighting.Brightness
			Lighting.Technology = self.OrigLighting.Technology
		end)
	end
end

-- ==========================================
-- KHỐI 5: GIAO DIỆN CHÍNH & CÁC TAB
-- ==========================================
do
	local guiAlive = true
	local defaultOpenPos = UDim2.new(0, 14, 0, 56)
	local savedOpenPos = nil
	local pinnedFloats = {}

	local openBtn = Instance.new("TextButton")
	openBtn.Name = "OpenHubButton"
	openBtn.Size = UDim2.fromOffset(72, 30)
	openBtn.Position = defaultOpenPos
	openBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 32)
	openBtn.Text = "UI HUB"
	openBtn.TextColor3 = Color3.new(1, 1, 1)
	openBtn.Font = Hub.Font
	openBtn.TextSize = 12
	openBtn.Visible = false
	openBtn.ZIndex = 200
	openBtn.Parent = screenGui
	Instance.new("UICorner", openBtn).CornerRadius = UDim.new(0, 8)
	local oStroke = Instance.new("UIStroke"); oStroke.Thickness = 1.8; oStroke.Color = Color3.fromRGB(95, 95, 255); oStroke.Parent = openBtn

	local function layoutPinnedFloats()
		if not guiAlive then return end
		local basePos = savedOpenPos or openBtn.Position or defaultOpenPos
		local idx = 0
		for _, fb in ipairs(pinnedFloats) do
			if fb and fb.Parent and fb.Visible and not fb:GetAttribute("CustomMoved") then
				idx += 1
				fb.Position = UDim2.new(
					basePos.X.Scale,
					basePos.X.Offset,
					basePos.Y.Scale,
					basePos.Y.Offset + 36 + (idx - 1) * 38
				)
			end
		end
	end

	local fpsBtn = Instance.new("TextButton")
	fpsBtn.Name = "FPSDisplayButton"; fpsBtn.Size = UDim2.fromOffset(85, 32); fpsBtn.Position = UDim2.new(1, -95, 0.1, 0); fpsBtn.BackgroundColor3 = Color3.fromRGB(20, 20, 20); fpsBtn.Text = "FPS: --"; fpsBtn.TextColor3 = Color3.fromRGB(0, 255, 0); fpsBtn.Font = Hub.Font; fpsBtn.TextSize = 14; fpsBtn.Visible = false; fpsBtn.Parent = screenGui
	Instance.new("UICorner", fpsBtn).CornerRadius = UDim.new(0, 6)
	makeDraggable(fpsBtn, nil)

	local fc, lu = 0, os.clock()
	function Hub:ToggleFPS(state)
		self.State.fpsEnabled = state
		fpsBtn.Visible = state
		if state then
			lu = os.clock(); fc = 0
			self:AddConn("FPSLoop", RunService.RenderStepped:Connect(function()
				if not fpsBtn or not fpsBtn.Parent then return end
				fc += 1
				local now = os.clock()
				if now - lu >= 1 then
					local fps = math.floor(fc / (now - lu))
					fpsBtn.Text = "FPS: " .. fps
					fpsBtn.TextColor3 = fps <= 15 and Color3.fromRGB(255, 50, 50) or Color3.fromRGB(50, 255, 50)
					fc, lu = 0, now
				end
			end))
		else
			self:DelConn("FPSLoop")
		end
	end

	local boardSizes = {
		small = Vector2.new(350, 290),
		medium = Vector2.new(420, 350),
		large = Vector2.new(515, 425)
	}
	local function getBoardSize()
		return boardSizes[Hub.Config.uiScale] or boardSizes.medium
	end

	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"; mainFrame.Size = UDim2.fromOffset(420, 350); mainFrame.Position = UDim2.new(0.5, -210, 0.5, -175); mainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 25); mainFrame.BorderSizePixel = 0; mainFrame.ClipsDescendants = true; mainFrame.Visible = false; mainFrame.Active = false; mainFrame.ZIndex = 10; mainFrame.Parent = screenGui
	Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 10)
	local mStroke = Instance.new("UIStroke"); mStroke.Thickness = 2; mStroke.Color = Color3.fromRGB(70, 70, 130); mStroke.Transparency = 0.25; mStroke.Parent = mainFrame

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new{ColorSequenceKeypoint.new(0, Color3.fromRGB(15, 15, 20)), ColorSequenceKeypoint.new(.5, Color3.fromRGB(30, 25, 40)), ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 15, 20))}
	grad.Parent = mainFrame

	local titleBar = Instance.new("Frame"); titleBar.Size = UDim2.new(1, 0, 0, 36); titleBar.BackgroundColor3 = Color3.fromRGB(10, 10, 15); titleBar.BackgroundTransparency = .2; titleBar.BorderSizePixel = 0; titleBar.Active = true; titleBar.ZIndex = 20; titleBar.Parent = mainFrame
	do
		local draggingBar, barStart, frameStart, barInput = false, Vector2.zero, mainFrame.Position, nil
		titleBar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				draggingBar = true; barInput = input
				barStart = Vector2.new(input.Position.X, input.Position.Y)
				frameStart = mainFrame.Position
				Hub:AddConn("TitleBarDrag", RunService.RenderStepped:Connect(function()
					if not draggingBar or not barInput then return end
					local delta = Vector2.new(barInput.Position.X, barInput.Position.Y) - barStart
					mainFrame.Position = UDim2.new(frameStart.X.Scale, frameStart.X.Offset + delta.X, frameStart.Y.Scale, frameStart.Y.Offset + delta.Y)
				end))
			end
		end)
		local function endBarDrag(inp)
			if inp == barInput then draggingBar = false; barInput = nil; Hub:DelConn("TitleBarDrag") end
		end
		titleBar.InputEnded:Connect(endBarDrag)
		UserInputService.InputEnded:Connect(endBarDrag)
	end

	local titleLbl = Instance.new("TextLabel"); titleLbl.Size = UDim2.new(1, -74, 1, 0); titleLbl.Position = UDim2.new(0, 12, 0, 0); titleLbl.BackgroundTransparency = 1; titleLbl.Active = false; titleLbl.TextColor3 = Hub.TextColor; titleLbl.Font = Hub.Font; titleLbl.TextSize = 15; titleLbl.TextXAlignment = Enum.TextXAlignment.Left; titleLbl.ZIndex = 21; titleLbl.Parent = titleBar
	table.insert(Hub.TextElements, titleLbl)

	local minBtn = Instance.new("TextButton"); minBtn.Size = UDim2.fromOffset(28, 22); minBtn.Position = UDim2.new(1, -64, 0, 7); minBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 55); minBtn.Text = "-"; minBtn.TextColor3 = Color3.new(1, 1, 1); minBtn.Font = Hub.Font; minBtn.TextSize = 20; minBtn.ZIndex = 22; minBtn.Parent = titleBar
	Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 4)

	local closeBtn = Instance.new("TextButton"); closeBtn.Size = UDim2.fromOffset(28, 22); closeBtn.Position = UDim2.new(1, -32, 0, 7); closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50); closeBtn.Text = "X"; closeBtn.TextColor3 = Color3.new(1, 1, 1); closeBtn.Font = Hub.Font; closeBtn.TextSize = 13; closeBtn.ZIndex = 22; closeBtn.Parent = titleBar
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 4)

	local sidebar = Instance.new("ScrollingFrame"); sidebar.Size = UDim2.new(0, 114, 1, -36); sidebar.Position = UDim2.new(0, 0, 0, 36); sidebar.BackgroundColor3 = Color3.fromRGB(15, 15, 20); sidebar.BackgroundTransparency = .35; sidebar.BorderSizePixel = 0; sidebar.ZIndex = 15; sidebar.Parent = mainFrame
	setupFastScroll(sidebar)

	local container = Instance.new("Frame"); container.Size = UDim2.new(1, -120, 1, -36); container.Position = UDim2.new(0, 120, 0, 36); container.BackgroundTransparency = 1; container.Active = false; container.ZIndex = 15; container.Parent = mainFrame

	local tabList = {"Main", "Roll", "ESP", "Hitbox", "FixLag", "Misc", "Experimental"}
	for _, name in ipairs(tabList) do
		local sc = Instance.new("ScrollingFrame"); sc.Name = name .. "Tab"; sc.Size = UDim2.new(1, -5, 1, 0); sc.BackgroundTransparency = 1; sc.BorderSizePixel = 0; sc.Visible = (name == "Main"); sc.ZIndex = 16; sc.Parent = container
		setupFastScroll(sc)
		local lay = Instance.new("UIListLayout"); lay.SortOrder = Enum.SortOrder.LayoutOrder; lay.Padding = UDim.new(0, 8); lay.Parent = sc
		local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 10); pad.PaddingLeft = UDim.new(0, 2); pad.PaddingRight = UDim.new(0, 6); pad.Parent = sc
		lay:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() sc.CanvasSize = UDim2.new(0, 0, 0, lay.AbsoluteContentSize.Y + 20) end)
		Hub.Tabs[name] = sc
	end

	local function makeFloat(labelKey, getter, cb)
		local fb = Instance.new("TextButton")
		fb.Size = UDim2.fromOffset(132, 32)
		fb.Position = UDim2.new(0, 14, 0, 92)
		fb.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
		fb.TextColor3 = Color3.new(1, 1, 1)
		fb.Font = Hub.Font; fb.TextSize = 10; fb.Text = labelKey
		fb.Visible = false; fb.ZIndex = 500; fb.Parent = screenGui
		Instance.new("UICorner", fb).CornerRadius = UDim.new(0, 6)
		local fs = Instance.new("UIStroke"); fs.Color = Color3.fromRGB(80, 80, 255); fs.Parent = fb
		table.insert(pinnedFloats, fb)

		makeDraggable(fb, function()
			cb(not getter())
		end, function()
			fb:SetAttribute("CustomMoved", true)
		end)
		return fb
	end

	local function addToggleRow(parent, key, initState, cb, hasPlus, isLockedFn)
		local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 32); row.BackgroundTransparency = 1; row.Active = false; row.Parent = parent
		local btn = Instance.new("TextButton"); btn.Size = hasPlus and UDim2.new(1, -36, 1, 0) or UDim2.fromScale(1, 1); btn.BackgroundColor3 = Hub.ThemeColor; btn.TextColor3 = Hub.TextColor; btn.Font = Hub.Font; btn.TextSize = 11; btn.Parent = row
		table.insert(Hub.ThemeButtons, btn); table.insert(Hub.TextElements, btn)
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		local cur = initState
		local floatBtn
		local function setVis(st)
			cur = st
			local t = Hub.Translations[Hub.Lang]
			local locked = isLockedFn and isLockedFn() or false
			if locked then
				cur = false
				btn.Text = "🔒 " .. (t[key] or key) .. " [" .. t.locked .. "]"
				btn:SetAttribute("IsOnState", false)
				btn.BackgroundColor3 = Color3.fromRGB(55, 35, 40)
				if floatBtn then
					floatBtn.Text = "🔒 " .. (t[key] or key)
					floatBtn.BackgroundColor3 = Color3.fromRGB(55, 35, 40)
				end
			else
				btn.Text = (t[key] or key) .. (cur and (" [" .. t.on .. "]") or (" [" .. t.off .. "]"))
				btn:SetAttribute("IsOnState", cur)
				btn.BackgroundColor3 = cur and Color3.fromRGB(45, 160, 85) or Hub.ThemeColor
				if floatBtn then
					floatBtn.Text = t[key] or key
					floatBtn.BackgroundColor3 = cur and Color3.fromRGB(45, 160, 85) or Color3.fromRGB(30, 30, 45)
				end
			end
		end

		if hasPlus then
			local pb = Instance.new("TextButton"); pb.Size = UDim2.fromOffset(30, 32); pb.Position = UDim2.new(1, -30, 0, 0); pb.BackgroundColor3 = Color3.fromRGB(50, 50, 80); pb.Text = "+"; pb.TextColor3 = Color3.new(1, 1, 1); pb.Font = Hub.Font; pb.TextSize = 14; pb.Parent = row
			Instance.new("UICorner", pb).CornerRadius = UDim.new(0, 6)
			floatBtn = makeFloat(key, function() return cur end, function(ns)
				if isLockedFn and isLockedFn() then return end
				cb(ns, setVis)
			end)
			bindTap(pb, function()
				floatBtn.Visible = not floatBtn.Visible
				if floatBtn.Visible then
					floatBtn:SetAttribute("CustomMoved", false)
				end
				layoutPinnedFloats()
			end)
		end

		bindTap(btn, function()
			if isLockedFn and isLockedFn() then
				setVis(false)
				return
			end
			cb(not cur, setVis)
		end)
		setVis(cur)
		table.insert(Hub.RefreshFuncs, function() setVis(cur) end)
		return btn, setVis
	end

	local function addActionRow(parent, key, cb, hasPlus)
		local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 32); row.BackgroundTransparency = 1; row.Active = false; row.Parent = parent
		local btn = Instance.new("TextButton"); btn.Size = hasPlus and UDim2.new(1, -36, 1, 0) or UDim2.fromScale(1, 1); btn.BackgroundColor3 = Hub.ThemeColor; btn.TextColor3 = Hub.TextColor; btn.Font = Hub.Font; btn.TextSize = 11; btn.Parent = row
		table.insert(Hub.ThemeButtons, btn); table.insert(Hub.TextElements, btn)
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		local floatBtn
		if hasPlus then
			local pb = Instance.new("TextButton"); pb.Size = UDim2.fromOffset(30, 32); pb.Position = UDim2.new(1, -30, 0, 0); pb.BackgroundColor3 = Color3.fromRGB(50, 50, 80); pb.Text = "+"; pb.TextColor3 = Color3.new(1, 1, 1); pb.Font = Hub.Font; pb.TextSize = 14; pb.Parent = row
			Instance.new("UICorner", pb).CornerRadius = UDim.new(0, 6)
			floatBtn = makeFloat(key, function() return false end, cb)
			bindTap(pb, function()
				floatBtn.Visible = not floatBtn.Visible
				if floatBtn.Visible then
					floatBtn:SetAttribute("CustomMoved", false)
				end
				layoutPinnedFloats()
			end)
		end

		local function refresh()
			local txt = Hub.Translations[Hub.Lang][key] or key
			btn.Text = txt
			if floatBtn then floatBtn.Text = txt end
		end
		refresh()
		table.insert(Hub.RefreshFuncs, refresh)
		bindTap(btn, cb)
	end

	local function addInputRow(parent, key, defVal, cb, minV, maxV)
		local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 30); row.BackgroundTransparency = 1; row.Active = false; row.Parent = parent
		local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.new(.55, 0, 1, 0); lbl.BackgroundTransparency = 1; lbl.Active = false; lbl.TextColor3 = Hub.TextColor; lbl.Font = Hub.Font; lbl.TextSize = 11; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = row
		table.insert(Hub.TextElements, lbl)
		local box = Instance.new("TextBox"); box.Size = UDim2.new(.43, 0, 1, 0); box.Position = UDim2.new(.57, 0, 0, 0); box.BackgroundColor3 = Hub.ThemeColor; box.TextColor3 = Hub.TextColor; box.Font = Hub.Font; box.TextSize = 11; box.Text = tostring(defVal); box.ClearTextOnFocus = false; box.Parent = row
		table.insert(Hub.ThemeButtons, box); table.insert(Hub.TextElements, box)
		Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)

		box.FocusLost:Connect(function()
			local raw = box.Text:gsub(",", ".")
			local v = tonumber(raw)
			if v and v == v and v ~= math.huge and v ~= -math.huge then
				if minV and v < minV then v = minV end
				if maxV and v > maxV then v = maxV end
				box.Text = tostring(v)
				cb(v, box)
			else
				box.Text = tostring(defVal)
				cb(defVal, box)
			end
		end)

		local function refresh() lbl.Text = Hub.Translations[Hub.Lang][key] or key end
		refresh()
		table.insert(Hub.RefreshFuncs, refresh)
		return box
	end

	local function addLabelRow(parent, key)
		local l = Instance.new("TextLabel"); l.Size = UDim2.new(1, 0, 0, 18); l.BackgroundTransparency = 1; l.Active = false; l.TextColor3 = Hub.TextColor; l.Font = Hub.Font; l.TextSize = 11; l.TextXAlignment = Enum.TextXAlignment.Left; l.Parent = parent
		table.insert(Hub.TextElements, l)
		local function refresh() l.Text = Hub.Translations[Hub.Lang][key] or key end
		refresh()
		table.insert(Hub.RefreshFuncs, refresh)
	end

	local function addPaletteRow(parent, colors, cb)
		local pal = Instance.new("Frame"); pal.Size = UDim2.new(1, 0, 0, 28); pal.BackgroundTransparency = 1; pal.Active = false; pal.Parent = parent
		for i, c in ipairs(colors) do
			local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(28, 28); b.Position = UDim2.new(0, (i - 1) * 34, 0, 0); b.BackgroundColor3 = c; b.Text = ""; b.Parent = pal
			Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
			bindTap(b, function() cb(c) end)
		end
	end

	-- Tab Roll
	do
		local rt = Hub.Tabs.Roll
		local _, setRollVis = addToggleRow(rt, "autoRollBtn", Hub.State.autoRollEnabled, function(v) Hub:ToggleAutoRoll(v) end, true)
		Hub.AutoRollUI = setRollVis
		addInputRow(rt, "rollSpd", Hub.Config.rollDelay, function(v) Hub.Config.rollDelay = v end, 0.01, 5)
		addActionRow(rt, "rollOnceBtn", function() Hub:RollOnce() end, true)

		local tRow = Instance.new("Frame"); tRow.Size = UDim2.new(1, 0, 0, 34); tRow.BackgroundTransparency = 1; tRow.Active = false; tRow.Parent = rt
		local tLbl = Instance.new("TextLabel"); tLbl.Size = UDim2.new(1, -40, 1, 0); tLbl.BackgroundTransparency = 1; tLbl.Active = false; tLbl.TextColor3 = Hub.TextColor; tLbl.Font = Hub.Font; tLbl.TextSize = 11; tLbl.TextXAlignment = Enum.TextXAlignment.Left; tLbl.TextWrapped = true; tLbl.Parent = tRow
		table.insert(Hub.TextElements, tLbl)

		local function updTargetTxt()
			local names = {}
			for _, n in ipairs(Hub.Attacks) do if Hub.SelectedAttacks[n] then table.insert(names, n) end end
			local pre = Hub.Translations[Hub.Lang]["rollTargetLabel"] or "Đã chọn: "
			if #names == 0 then tLbl.Text = pre .. "Chưa chọn (Quay tự do)"
			elseif #names <= 2 then tLbl.Text = pre .. table.concat(names, ", ")
			else tLbl.Text = pre .. #names .. " sức mạnh" end
		end
		updTargetTxt()
		table.insert(Hub.RefreshFuncs, updTargetTxt)

		local arrBtn = Instance.new("TextButton"); arrBtn.Size = UDim2.fromOffset(32, 32); arrBtn.Position = UDim2.new(1, -32, 0, 1); arrBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 110); arrBtn.Text = "^"; arrBtn.TextColor3 = Color3.new(1, 1, 1); arrBtn.Font = Hub.Font; arrBtn.TextSize = 16; arrBtn.Parent = tRow
		Instance.new("UICorner", arrBtn).CornerRadius = UDim.new(0, 6)

		local pop = Instance.new("Frame"); pop.Size = UDim2.fromOffset(290, 260); pop.Position = UDim2.new(0.5, -145, 0.5, -130); pop.BackgroundColor3 = Color3.fromRGB(18, 18, 25); pop.BorderSizePixel = 0; pop.Visible = false; pop.ZIndex = 800; pop.Parent = screenGui
		Instance.new("UICorner", pop).CornerRadius = UDim.new(0, 8)
		local pStroke = Instance.new("UIStroke"); pStroke.Color = Color3.fromRGB(90, 90, 255); pStroke.Thickness = 2; pStroke.Parent = pop

		local hdr = Instance.new("TextLabel"); hdr.Size = UDim2.new(1, -40, 0, 32); hdr.Position = UDim2.new(0, 10, 0, 0); hdr.BackgroundTransparency = 1; hdr.Active = false; hdr.TextColor3 = Color3.new(1, 1, 1); hdr.Font = Hub.Font; hdr.TextSize = 12; hdr.Parent = pop
		table.insert(Hub.TextElements, hdr)
		table.insert(Hub.RefreshFuncs, function() hdr.Text = Hub.Translations[Hub.Lang]["selectorHeader"] end)

		local cls = Instance.new("TextButton"); cls.Size = UDim2.fromOffset(26, 22); cls.Position = UDim2.new(1, -30, 0, 5); cls.BackgroundColor3 = Color3.fromRGB(200, 50, 50); cls.Text = "X"; cls.TextColor3 = Color3.new(1, 1, 1); cls.Font = Hub.Font; cls.TextSize = 12; cls.Parent = pop
		Instance.new("UICorner", cls).CornerRadius = UDim.new(0, 4)
		bindTap(cls, function() pop.Visible = false end)

		local sc = Instance.new("ScrollingFrame"); sc.Size = UDim2.new(1, -12, 1, -72); sc.Position = UDim2.new(0, 6, 0, 34); sc.BackgroundTransparency = 1; sc.BorderSizePixel = 0; sc.Parent = pop
		setupFastScroll(sc)
		local lay = Instance.new("UIListLayout"); lay.SortOrder = Enum.SortOrder.LayoutOrder; lay.Padding = UDim.new(0, 4); lay.Parent = sc
		lay:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() sc.CanvasSize = UDim2.new(0, 0, 0, lay.AbsoluteContentSize.Y + 10) end)

		local clrBtn = Instance.new("TextButton"); clrBtn.Size = UDim2.new(1, -12, 0, 28); clrBtn.Position = UDim2.new(0, 6, 1, -32); clrBtn.BackgroundColor3 = Color3.fromRGB(70, 40, 40); clrBtn.TextColor3 = Color3.new(1, 1, 1); clrBtn.Font = Hub.Font; clrBtn.TextSize = 11; clrBtn.Parent = pop
		Instance.new("UICorner", clrBtn).CornerRadius = UDim.new(0, 5)
		table.insert(Hub.TextElements, clrBtn)
		table.insert(Hub.RefreshFuncs, function() clrBtn.Text = Hub.Translations[Hub.Lang]["clearAllSelection"] end)

		local choiceMap = {}
		local function syncChoices()
			for atk, b in pairs(choiceMap) do
				if Hub.SelectedAttacks[atk] then b.BackgroundColor3 = Color3.fromRGB(45, 160, 85); b.Text = "✔ " .. atk
				else b.BackgroundColor3 = Color3.fromRGB(30, 30, 45); b.Text = atk end
			end
		end

		bindTap(clrBtn, function() Hub.SelectedAttacks = {}; syncChoices(); updTargetTxt() end)
		for _, atk in ipairs(Hub.Attacks) do
			local cb = Instance.new("TextButton"); cb.Size = UDim2.new(1, 0, 0, 28); cb.BackgroundColor3 = Color3.fromRGB(30, 30, 45); cb.TextColor3 = Color3.new(1, 1, 1); cb.Font = Hub.Font; cb.TextSize = 11; cb.Text = atk; cb.Parent = sc
			Instance.new("UICorner", cb).CornerRadius = UDim.new(0, 5)
			choiceMap[atk] = cb
			bindTap(cb, function() Hub.SelectedAttacks[atk] = not Hub.SelectedAttacks[atk]; syncChoices(); updTargetTxt() end)
		end
		syncChoices()
		bindTap(arrBtn, function() pop.Visible = not pop.Visible end)
	end

	-- Tab Main
	do
		local mt = Hub.Tabs.Main
		local origWalk, origJump, origUseJump = 16, 50, false
		local function isJumpOrFlyLocked()
			return not isUnlockedForOtherGame()
		end

		addInputRow(mt, "tpSpd", Hub.Config.tpSpeed, function(v) Hub.Config.tpSpeed = v end, 0.05, 5)
		addToggleRow(mt, "tpBtn", Hub.State.tpEnabled, function(v, s) Hub.State.tpEnabled = v; if s then s(v) end end, true)

		addInputRow(mt, "walkSpd", Hub.Config.walkSpeed, function(v, box)
			Hub:CheckSafety("walk", v, function(ok)
				if ok then
					Hub.Config.walkSpeed = v
					if Hub.State.walkEnabled then
						local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
						if h then h.WalkSpeed = v end
					end
				end
			end, function() box.Text = tostring(Hub.Config.walkSpeed) end)
		end, 16, 200)

		addToggleRow(mt, "walkBtn", Hub.State.walkEnabled, function(v, s)
			if v then
				Hub:CheckSafety("walk", Hub.Config.walkSpeed, function(ok)
					if ok then
						Hub.State.walkEnabled = true; if s then s(true) end
						local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
						if h then origWalk = h.WalkSpeed end
						Hub:AddConn("WalkLoop", RunService.RenderStepped:Connect(function()
							local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
							if hum and hum.Health > 0 then hum.WalkSpeed = Hub.Config.walkSpeed end
						end))
					end
				end, function() Hub.State.walkEnabled = false; if s then s(false) end end)
			else
				Hub.State.walkEnabled = false; if s then s(false) end
				Hub:DelConn("WalkLoop")
				local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if h then h.WalkSpeed = origWalk end
			end
		end, true)

		addInputRow(mt, "jumpSpd", Hub.Config.jumpPower, function(v, box)
			if isJumpOrFlyLocked() then box.Text = tostring(Hub.Config.jumpPower); return end
			Hub:CheckSafety("jump", v, function(ok)
				if ok then
					Hub.Config.jumpPower = v
					local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if Hub.State.jumpEnabled and h then h.UseJumpPower = true; h.JumpPower = v end
				end
			end, function() box.Text = tostring(Hub.Config.jumpPower) end)
		end, 5, 200)

		addToggleRow(mt, "jumpBtn", false, function(v, s)
			if isJumpOrFlyLocked() then
				Hub.State.jumpEnabled = false
				if s then s(false) end
				return
			end
			if v then
				Hub:CheckSafety("jump", Hub.Config.jumpPower, function(ok)
					if ok then
						Hub.State.jumpEnabled = true; if s then s(true) end
						local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
						if h then origJump = h.JumpPower; origUseJump = h.UseJumpPower end
						Hub:AddConn("JumpLoop", RunService.RenderStepped:Connect(function()
							local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
							if hum and hum.Health > 0 then hum.UseJumpPower = true; hum.JumpPower = Hub.Config.jumpPower end
						end))
					end
				end, function() Hub.State.jumpEnabled = false; if s then s(false) end end)
			else
				Hub.State.jumpEnabled = false; if s then s(false) end
				Hub:DelConn("JumpLoop")
				local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if h then h.UseJumpPower = origUseJump; h.JumpPower = origJump end
			end
		end, true, isJumpOrFlyLocked)

		addInputRow(mt, "flySpd", Hub.Config.flySpeed, function(v) Hub.Config.flySpeed = v end, 10, 500)
		addToggleRow(mt, "flyBtn", false, function(v, s)
			if isJumpOrFlyLocked() then
				Hub.State.flyEnabled = false
				if s then s(false) end
				return
			end
			Hub:ToggleFly(v); if s then s(Hub.State.flyEnabled) end
		end, true, isJumpOrFlyLocked)

		addInputRow(mt, "gravSpd", Hub.Config.customGravity, function(v) Hub.Config.customGravity = v; if Hub.State.gravityEnabled then Workspace.Gravity = v end end, 0, 500)
		addToggleRow(mt, "gravBtn", Hub.State.gravityEnabled, function(v, s)
			Hub.State.gravityEnabled = v; if s then s(v) end
			if v then Hub:AddConn("GravLoop", RunService.RenderStepped:Connect(function() Workspace.Gravity = Hub.Config.customGravity end))
			else Hub:DelConn("GravLoop"); Workspace.Gravity = 196.2 end
		end, true)

		addToggleRow(mt, "noclipBtn", Hub.State.noclipEnabled, function(v, s) Hub:ToggleNoclip(v); if s then s(v) end end, true)
		addToggleRow(mt, "invisBtn", Hub.State.invisibleEnabled, function(v, s) Hub:ToggleInvis(v); if s then s(v) end end, true)
		addToggleRow(mt, "infJumpBtn", Hub.State.infJumpEnabled, function(v, s) Hub:ToggleInfJump(v); if s then s(v) end end, true)
		addActionRow(mt, "autoEquipBtn", function() Hub:EquipItems() end, true)
		addInputRow(mt, "autoPressRadiusLabel", Hub.Config.autoPressRadius, function(v) Hub.Config.autoPressRadius = v end, 5, 100)
		addInputRow(mt, "autoPressDelayLabel", Hub.Config.autoPressDelay, function(v) Hub.Config.autoPressDelay = v end, 0.05, 5)
		addToggleRow(mt, "autoPressBtn", Hub.State.autoPressButtonEnabled, function(v, s) Hub:ToggleAutoPress(v); if s then s(v) end end, true)

		local gRow = Instance.new("Frame"); gRow.Size = UDim2.new(1, 0, 0, 36); gRow.BackgroundTransparency = 1; gRow.Active = false; gRow.Parent = mt
		local gBtn = Instance.new("TextButton"); gBtn.Size = UDim2.fromScale(1, 1); gBtn.BackgroundColor3 = Color3.fromRGB(180, 40, 40); gBtn.TextColor3 = Color3.new(1, 1, 1); gBtn.Font = Hub.Font; gBtn.TextSize = 12; gBtn.Parent = gRow
		Instance.new("UICorner", gBtn).CornerRadius = UDim.new(0, 6)
		table.insert(Hub.RefreshFuncs, function() gBtn.Text = Hub.Translations[Hub.Lang].godBtn end)
		bindTap(gBtn, function()
			pcall(function() loadstring(game:HttpGet("https://raw.githubusercontent.com/Rawbr10/Roblox-Scripts/refs/heads/main/God%20Mode%20Script%20Universal"))() end)
		end)
	end

	-- Tab ESP
	do
		local et = Hub.Tabs.ESP
		addToggleRow(et, "espBtn", Hub.State.espEnabled, function(v, s) Hub.State.espEnabled = v; if s then s(v) end; Hub:UpdateESP() end, true)
		addToggleRow(et, "hpEspBtn", Hub.State.hpEspEnabled, function(v, s) Hub.State.hpEspEnabled = v; if s then s(v) end; Hub:UpdateHpESP() end, true)
		addToggleRow(et, "selfHpEspBtn", Hub.State.selfHpEspEnabled, function(v, s) Hub.State.selfHpEspEnabled = v; if s then s(v) end; Hub:UpdateHpESP() end, true)
		addToggleRow(et, "fpsBtn", Hub.State.fpsEnabled, function(v, s) Hub:ToggleFPS(v); if s then s(v) end end, true)
		addLabelRow(et, "espColorLabel")
		addPaletteRow(et, {Color3.fromRGB(255, 50, 50), Color3.fromRGB(50, 255, 50), Color3.fromRGB(50, 150, 255), Color3.fromRGB(255, 255, 50), Color3.fromRGB(255, 50, 255), Color3.fromRGB(255, 255, 255)}, function(c) Hub.EspColor = c; Hub:UpdateESP() end)
	end

	-- Tab Hitbox
	do
		local ht = Hub.Tabs.Hitbox
		addToggleRow(ht, "hitboxShowBtn", Hub.State.hitboxShowEnabled, function(v, s)
			Hub:ToggleHitbox("show", v)
			if s then s(Hub.State.hitboxShowEnabled) end
		end, true)
		addToggleRow(ht, "hitboxExpandBtn", Hub.State.hitboxExpandEnabled, function(v, s)
			Hub:ToggleHitbox("expand", v)
			if s then s(Hub.State.hitboxExpandEnabled) end
		end, true)
		addInputRow(ht, "hitboxSizeLabel", Hub.Config.hitboxSize, function(v)
			Hub.Config.hitboxSize = v
			if Hub.State.hitboxShowEnabled or Hub.State.hitboxExpandEnabled then
				pcall(function() Hub:UpdateHitboxes() end)
			end
		end, 2, 100)
	end

	-- Tab FixLag
	do
		local ft = Hub.Tabs.FixLag
		addToggleRow(ft, "fixLagBtn", Hub.State.fixLagEnabled, function(v, s) Hub:ToggleFixLag(v); if s then s(v) end end, true)
		addToggleRow(ft, "hideMapBtn", Hub.State.hideMapOthersEnabled, function(v, s) Hub:ToggleHideMap(v); if s then s(v) end end, true)
		addToggleRow(ft, "muteSoundsBtn", Hub.State.muteAllSoundsEnabled, function(v, s) Hub:ToggleMute(v); if s then s(v) end end, true)
	end

	-- Tab Misc
	do
		local msc = Hub.Tabs.Misc
		addLabelRow(msc, "uiSizeLabel")
		local sizeFrame = Instance.new("Frame"); sizeFrame.Size = UDim2.new(1, 0, 0, 30); sizeFrame.BackgroundTransparency = 1; sizeFrame.Active = false; sizeFrame.Parent = msc
		local bSmall = Instance.new("TextButton"); bSmall.Size = UDim2.new(.31, 0, 1, 0); bSmall.Position = UDim2.new(0, 0, 0, 0); bSmall.BackgroundColor3 = Hub.ThemeColor; bSmall.TextColor3 = Hub.TextColor; bSmall.Font = Hub.Font; bSmall.TextSize = 11; bSmall.Parent = sizeFrame
		local bMed = bSmall:Clone(); bMed.Position = UDim2.new(.345, 0, 0, 0); bMed.Parent = sizeFrame
		local bLarge = bSmall:Clone(); bLarge.Position = UDim2.new(.69, 0, 0, 0); bLarge.Parent = sizeFrame
		for _, b in ipairs({bSmall, bMed, bLarge}) do table.insert(Hub.TextElements, b); Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6) end

		local function applyBoardSize(scaleKey, animate)
			Hub.Config.uiScale = scaleKey
			local sz = getBoardSize()
			local targetPos = UDim2.new(0.5, -sz.X * 0.5, 0.5, -sz.Y * 0.5)
			local targetSize = UDim2.fromOffset(sz.X, sz.Y)
			if mainFrame.Visible then
				if animate then
					TweenService:Create(mainFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = targetSize, Position = targetPos}):Play()
				else
					mainFrame.Size = targetSize
					mainFrame.Position = targetPos
				end
			end
			bSmall.BackgroundColor3 = (scaleKey == "small") and Color3.fromRGB(45, 160, 85) or Hub.ThemeColor
			bMed.BackgroundColor3 = (scaleKey == "medium") and Color3.fromRGB(45, 160, 85) or Hub.ThemeColor
			bLarge.BackgroundColor3 = (scaleKey == "large") and Color3.fromRGB(45, 160, 85) or Hub.ThemeColor
		end
		bindTap(bSmall, function() applyBoardSize("small", true) end)
		bindTap(bMed, function() applyBoardSize("medium", true) end)
		bindTap(bLarge, function() applyBoardSize("large", true) end)
		table.insert(Hub.RefreshFuncs, function()
			local t = Hub.Translations[Hub.Lang]
			bSmall.Text = t.uiSizeSmall; bMed.Text = t.uiSizeMedium; bLarge.Text = t.uiSizeLarge
			applyBoardSize(Hub.Config.uiScale, false)
		end)

		addLabelRow(msc, "boardColorLabel")
		addPaletteRow(msc, {Color3.fromRGB(20, 20, 25), Color3.fromRGB(40, 20, 20), Color3.fromRGB(20, 40, 20), Color3.fromRGB(20, 25, 40), Color3.fromRGB(40, 30, 20)}, function(base)
			local r, g, b = base.R * 255, base.G * 255, base.B * 255
			local dark = Color3.fromRGB(math.clamp(r - 15, 0, 255), math.clamp(g - 15, 0, 255), math.clamp(b - 15, 0, 255))
			local light = Color3.fromRGB(math.clamp(r + 10, 0, 255), math.clamp(g + 10, 0, 255), math.clamp(b + 10, 0, 255))
			grad.Color = ColorSequence.new{ColorSequenceKeypoint.new(0, dark), ColorSequenceKeypoint.new(.5, light), ColorSequenceKeypoint.new(1, dark)}
			sidebar.BackgroundColor3 = dark
			titleBar.BackgroundColor3 = Color3.fromRGB(math.clamp(r - 20, 0, 255), math.clamp(g - 20, 0, 255), math.clamp(b - 20, 0, 255))
		end)

		addLabelRow(msc, "themeLabel")
		addPaletteRow(msc, {Color3.fromRGB(35, 35, 45), Color3.fromRGB(50, 40, 80), Color3.fromRGB(30, 60, 90), Color3.fromRGB(70, 30, 40), Color3.fromRGB(30, 70, 50)}, function(col)
			Hub.ThemeColor = col
			for _, btn in ipairs(Hub.ThemeButtons) do if btn and btn.Parent and not btn:GetAttribute("IsOnState") then btn.BackgroundColor3 = col end end
			applyBoardSize(Hub.Config.uiScale, false)
		end)

		addLabelRow(msc, "textLabel")
		addPaletteRow(msc, {Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 220, 100), Color3.fromRGB(100, 255, 200), Color3.fromRGB(255, 150, 200)}, function(col)
			Hub.TextColor = col
			for _, txt in ipairs(Hub.TextElements) do if txt and txt.Parent then txt.TextColor3 = col end end
		end)

		addToggleRow(msc, "autoHopBtn", Hub.State.autoServerHopEnabled, function(v, s) Hub.State.autoServerHopEnabled = v; if s then s(v) end end, true)
		addToggleRow(msc, "adminDetectBtn", Hub.State.adminDetectorEnabled, function(v, s) Hub.State.adminDetectorEnabled = v; if s then s(v) end end, true)

		addLabelRow(msc, "langLabel")
		local lFrame = Instance.new("Frame"); lFrame.Size = UDim2.new(1, 0, 0, 30); lFrame.BackgroundTransparency = 1; lFrame.Active = false; lFrame.Parent = msc
		local bEn = Instance.new("TextButton"); bEn.Size = UDim2.new(.48, 0, 1, 0); bEn.BackgroundColor3 = Hub.ThemeColor; bEn.TextColor3 = Hub.TextColor; bEn.Font = Hub.Font; bEn.TextSize = 11; bEn.Text = "English"; bEn.Parent = lFrame
		local bVi = bEn:Clone(); bVi.Position = UDim2.new(.52, 0, 0, 0); bVi.Text = "Tiếng Việt"; bVi.Parent = lFrame
		for _, b in ipairs({bEn, bVi}) do table.insert(Hub.ThemeButtons, b); table.insert(Hub.TextElements, b); Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6) end

		addInputRow(msc, "targetPlayersLabel", Hub.Config.targetServerPlayers, function(v)
			Hub.Config.targetServerPlayers = math.max(1, math.floor(v))
		end, 1, 500)

		local sFrame = Instance.new("Frame"); sFrame.Size = UDim2.new(1, 0, 0, 32); sFrame.BackgroundTransparency = 1; sFrame.Active = false; sFrame.Parent = msc
		local bRej = bEn:Clone(); bRej.Size = UDim2.new(.48, 0, 1, 0); bRej.Position = UDim2.new(); bRej.Parent = sFrame
		local bHop = bVi:Clone(); bHop.Size = UDim2.new(.48, 0, 1, 0); bHop.Position = UDim2.new(.52, 0, 0, 0); bHop.Parent = sFrame
		for _, b in ipairs({bRej, bHop}) do table.insert(Hub.ThemeButtons, b); table.insert(Hub.TextElements, b) end
		bindTap(bRej, function() Hub:Rejoin() end)
		bindTap(bHop, function() Hub:ServerHop(Hub.Config.targetServerPlayers) end)

		local function refreshLang()
			local t = Hub.Translations[Hub.Lang]
			titleLbl.Text = t.title
			bRej.Text = t.rejoinBtn; bHop.Text = t.serverHopBtn
			for _, rf in ipairs(Hub.RefreshFuncs) do rf() end
			for name, tb in pairs(Hub.TabButtons) do tb.Text = t["tab" .. name] or name end
		end
		Hub.RefreshLang = refreshLang
		bindTap(bEn, function() Hub.Lang = "EN"; refreshLang() end)
		bindTap(bVi, function() Hub.Lang = "VI"; refreshLang() end)
	end

	-- Tab Experimental (Spectate)
	do
		local specFloat = Instance.new("TextButton"); specFloat.Name = "ToggleSpectateButton"; specFloat.Size = UDim2.new(0, 114, 0, 40); specFloat.Position = UDim2.new(0.02, 0, 0.48, 0); specFloat.BackgroundColor3 = Color3.fromRGB(25, 25, 30); specFloat.Text = "👁️ Spectate"; specFloat.TextColor3 = Color3.new(1, 1, 1); specFloat.Font = Hub.Font; specFloat.TextSize = 13; specFloat.ZIndex = 100; specFloat.Visible = false; specFloat.Parent = screenGui
		Instance.new("UICorner", specFloat).CornerRadius = UDim.new(0, 8)

		local spFrame = Instance.new("Frame"); spFrame.Size = UDim2.fromOffset(320, 115); spFrame.Position = UDim2.new(0.5, -160, 0.85, -55); spFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 20); spFrame.BackgroundTransparency = 0.2; spFrame.BorderSizePixel = 0; spFrame.Visible = false; spFrame.ZIndex = 50; spFrame.Parent = screenGui
		Instance.new("UICorner", spFrame).CornerRadius = UDim.new(0, 8)

		local spLbl = Instance.new("TextLabel"); spLbl.Size = UDim2.new(1, -90, 0, 34); spLbl.Position = UDim2.new(0, 45, 0, 6); spLbl.BackgroundTransparency = 1; spLbl.Active = false; spLbl.Text = "Player Name"; spLbl.TextColor3 = Hub.TextColor; spLbl.Font = Hub.Font; spLbl.TextSize = 13; spLbl.Parent = spFrame
		local prevB = Instance.new("TextButton"); prevB.Size = UDim2.fromOffset(35, 34); prevB.Position = UDim2.new(0, 8, 0, 6); prevB.BackgroundColor3 = Hub.ThemeColor; prevB.Text = "<"; prevB.TextColor3 = Hub.TextColor; prevB.Font = Hub.Font; prevB.TextSize = 16; prevB.Parent = spFrame
		Instance.new("UICorner", prevB).CornerRadius = UDim.new(0, 6)
		local nextB = prevB:Clone(); nextB.Position = UDim2.new(1, -43, 0, 6); nextB.Text = ">"; nextB.Parent = spFrame
		local tpB = Instance.new("TextButton"); tpB.Size = UDim2.fromOffset(160, 28); tpB.Position = UDim2.new(0.5, -80, 0, 44); tpB.BackgroundColor3 = Color3.fromRGB(45, 120, 210); tpB.Text = "🚀 Dịch Chuyển Tới"; tpB.TextColor3 = Color3.new(1, 1, 1); tpB.Font = Hub.Font; tpB.TextSize = 11; tpB.Parent = spFrame
		Instance.new("UICorner", tpB).CornerRadius = UDim.new(0, 5)
		local clsB = Instance.new("TextButton"); clsB.Size = UDim2.fromOffset(120, 24); clsB.Position = UDim2.new(0.5, -60, 0, 78); clsB.BackgroundColor3 = Color3.fromRGB(200, 50, 50); clsB.Text = "Đóng Spectate"; clsB.TextColor3 = Color3.new(1, 1, 1); clsB.Font = Hub.Font; clsB.TextSize = 11; clsB.Parent = spFrame
		Instance.new("UICorner", clsB).CornerRadius = UDim.new(0, 5)
		table.insert(Hub.TextElements, clsB)
		table.insert(Hub.RefreshFuncs, function() clsB.Text = Hub.Translations[Hub.Lang]["specClose"] end)

		local idx = 1
		local function getTargets()
			local t = {}
			for _, p in ipairs(Players:GetPlayers()) do
				if p and p ~= player and p.Parent and p.Character and p.Character:FindFirstChildOfClass("Humanoid") then
					table.insert(t, p)
				end
			end
			return t
		end

		local function updCam()
			pcall(function()
				local cam = Workspace.CurrentCamera; if not cam then return end
				local t = getTargets()
				if #t == 0 then
					spLbl.Text = Hub.Translations[Hub.Lang]["noOtherPlayers"]
					cam.CameraSubject = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					return
				end
				if idx > #t then idx = 1 end
				if idx < 1 then idx = #t end
				local target = t[idx]
				spLbl.Text = (target.DisplayName or target.Name) .. " (@" .. target.Name .. ")"
				local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
				if hum then cam.CameraSubject = hum end
			end)
		end

		local function setSpec(st)
			spFrame.Visible = st
			local cam = Workspace.CurrentCamera; if not cam then return end
			if st then
				idx = 1; updCam()
				Hub:AddConn("SpecLoop", RunService.RenderStepped:Connect(function()
					if not spFrame.Visible then return end
					pcall(function()
						local t = getTargets()
						if #t == 0 then spLbl.Text = Hub.Translations[Hub.Lang]["noOtherPlayers"]; return end
						local target = t[idx]
						local hum = target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
						if hum and cam.CameraSubject ~= hum then cam.CameraSubject = hum end
					end)
				end))
			else
				Hub:DelConn("SpecLoop")
				local myHum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if myHum then cam.CameraSubject = myHum end
			end
		end
		Hub.SetSpectate = setSpec

		makeDraggable(specFloat, function() setSpec(not spFrame.Visible) end)
		bindTap(prevB, function() idx -= 1; updCam() end)
		bindTap(nextB, function() idx += 1; updCam() end)
		bindTap(tpB, function()
			pcall(function()
				local target = getTargets()[idx]
				local tRoot = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
				local mRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if tRoot and mRoot then mRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 3) end
			end)
		end)
		bindTap(clsB, function() setSpec(false) end)

		addToggleRow(Hub.Tabs.Experimental, "specBtnToggle", false, function(st, s)
			specFloat.Visible = st; if s then s(st) end; if not st then setSpec(false) end
		end, true)
	end

	-- Sidebar buttons
	local yPos = 10
	for i, name in ipairs(tabList) do
		local b = Instance.new("TextButton"); b.Size = UDim2.new(1, -16, 0, 32); b.Position = UDim2.new(0, 8, 0, yPos); b.BackgroundColor3 = i == 1 and Color3.fromRGB(70, 70, 90) or Color3.fromRGB(30, 30, 40); b.TextColor3 = Hub.TextColor; b.Font = Hub.Font; b.TextSize = 11; b.Parent = sidebar
		table.insert(Hub.TextElements, b)
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		bindTap(b, function()
			for _, t in pairs(Hub.Tabs) do t.Visible = false end
			for _, ob in pairs(Hub.TabButtons) do ob.BackgroundColor3 = Color3.fromRGB(30, 30, 40) end
			Hub.Tabs[name].Visible = true; b.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
		end)
		Hub.TabButtons[name] = b; yPos += 40
	end
	sidebar.CanvasSize = UDim2.new(0, 0, 0, yPos + 10)

	-- Thu phóng & Đóng
	local curTween, tweenToken = nil, 0
	local function cancelActiveTween()
		tweenToken += 1
		if curTween then
			pcall(function() curTween:Cancel() end)
			curTween = nil
		end
	end

	local function openMainUI()
		if not guiAlive or mainFrame.Visible then return end
		cancelActiveTween()
		local myToken = tweenToken
		if openBtn.Visible then
			savedOpenPos = openBtn.Position
		end
		openBtn.Visible = false
		local sz = getBoardSize()
		mainFrame.Position = UDim2.new(0.5, -sz.X * 0.5, 0.5, -sz.Y * 0.5)
		mainFrame.Size = UDim2.fromOffset(1, 1)
		mainFrame.Visible = true
		curTween = TweenService:Create(mainFrame, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(sz.X, sz.Y)})
		curTween.Completed:Connect(function(state)
			if not guiAlive or tweenToken ~= myToken then return end
			if state == Enum.PlaybackState.Completed then
				mainFrame.Size = UDim2.fromOffset(sz.X, sz.Y)
			end
		end)
		curTween:Play()
	end

	local function minimizeMainUI()
		if not guiAlive or not mainFrame.Visible then return end
		cancelActiveTween()
		local myToken = tweenToken
		curTween = TweenService:Create(mainFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Size = UDim2.fromOffset(1, 1)})
		curTween.Completed:Connect(function(state)
			if not guiAlive or tweenToken ~= myToken then return end
			if state == Enum.PlaybackState.Completed then
				mainFrame.Visible = false
				openBtn.Position = savedOpenPos or defaultOpenPos
				openBtn.Size = UDim2.fromOffset(72, 30)
				openBtn.Visible = true
				layoutPinnedFloats()
			end
		end)
		curTween:Play()
	end

	makeDraggable(openBtn, function()
		if guiAlive and openBtn.Visible and not mainFrame.Visible then
			openMainUI()
		end
	end, function(newPos)
		savedOpenPos = newPos
		layoutPinnedFloats()
	end)

	bindTap(minBtn, minimizeMainUI)

	bindTap(closeBtn, function()
		guiAlive = false
		cancelActiveTween()
		Hub:StopAutoRoll()
		if Hub.SetSpectate then Hub.SetSpectate(false) end
		Hub:ToggleHideMap(false)
		Hub:ToggleMute(false)
		Hub:ToggleFixLag(false)
		Hub:CleanupAll()
		for _, fb in ipairs(pinnedFloats) do
			if fb then pcall(function() fb:Destroy() end) end
		end
		pcall(function() screenGui:Destroy() end)
	end)

	Hub.RefreshLang()
	local initSz = getBoardSize()
	mainFrame.Position = UDim2.new(0.5, -initSz.X * 0.5, 0.5, -initSz.Y * 0.5)
	mainFrame.Size = UDim2.fromOffset(1, 1)
	mainFrame.Visible = true
	cancelActiveTween()
	local bootToken = tweenToken
	task.defer(function()
		task.wait(0.05)
		if guiAlive and tweenToken == bootToken and mainFrame and mainFrame.Parent then
			curTween = TweenService:Create(mainFrame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(initSz.X, initSz.Y)})
			curTween:Play()
		end
	end)
end

print("[H HUB] RNG Fights Ready - WalkSpeed=30 & RollDelay=0.01!")
