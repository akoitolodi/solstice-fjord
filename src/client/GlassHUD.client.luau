--!strict
-- GlassHUD.client.luau
-- Sleek mobile-first Frosted-Glass UI: Arrival & Fast-Travel Veil, Auto-Fading Biome Pill,
-- 5-Button Right Dock (Camera, Sky, Map, Journal, Settings/Audio), Context Action Pill, and Photo Mode Bar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))
local TerrainMath = require(Modules:WaitForChild("TerrainMath"))
local FishCatalog = require(Modules:WaitForChild("FishCatalog"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local dataSyncRemote = Remotes:WaitForChild("DataSync") :: RemoteEvent
local prefRemote = Remotes:WaitForChild("PreferenceUpdate") :: RemoteEvent
local fastTravelRemote = Remotes:WaitForChild("FastTravelRequest") :: RemoteEvent
local toastRemote = Remotes:WaitForChild("WorldToast") :: RemoteEvent
local clientBus = ReplicatedStorage:WaitForChild("ClientBus") :: BindableEvent

-- Theme Tokens
local C_GLASS = Color3.fromRGB(16, 22, 34)
local C_GLASS_ALT = Color3.fromRGB(26, 35, 52)
local C_STROKE = Color3.fromRGB(220, 232, 248)
local C_TEXT = Color3.fromRGB(246, 248, 252)
local C_MUTED = Color3.fromRGB(174, 188, 208)
local C_AMBER = Color3.fromRGB(245, 178, 96)
local C_MINT = Color3.fromRGB(98, 212, 168)

local currentProfile = {
	discoveries = {} :: { [string]: boolean },
	fishLog = {} :: { [string]: { count: number, bestKg: number } },
	totalCatches = 0,
	preferences = {
		atmosphere = "GoldenSunset",
		weather = "Clear",
		graphics = "HDBalanced",
		audioMuted = false,
		audio = {
			Ocean = 0.75,
			River = 0.75,
			Wind = 0.65,
			Campfire = 0.80,
			Chimes = 0.60,
		},
	},
}

local cameraView: "Third" | "First" = "Third"
local photoMode = false
local photoBarHidden = false
local photoFOV = 64
local photoBlur = 0.25
local photoFilterId = "Natural"
local traversalCtx = "None"
local fishingCtx = "Idle"
local activePanel: string? = nil
local activeJournalTab: "Viewpoints" | "Fish" = "Viewpoints"
local currentBiome = ""
local lastBiomeChangeTime = os.clock()

local function addCorner(inst: Instance, rad: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, rad)
	c.Parent = inst
	return c
end

local function addStroke(inst: Instance, trans: number?, col: Color3?)
	local s = Instance.new("UIStroke")
	s.Color = col or C_STROKE
	s.Transparency = trans or 0.80
	s.Thickness = 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function makeLabel(parent: Instance, text: string, sizePx: number, bold: boolean, color: Color3?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = if bold then Enum.Font.GothamSemibold else Enum.Font.GothamMedium
	lbl.Text = text
	lbl.TextSize = sizePx
	lbl.TextColor3 = color or C_TEXT
	lbl.Parent = parent
	return lbl
end

local function makeButton(parent: Instance, text: string, bg: Color3, bgTrans: number, rad: number): TextButton
	local btn = Instance.new("TextButton")
	btn.AutoButtonColor = true
	btn.BackgroundColor3 = bg
	btn.BackgroundTransparency = bgTrans
	btn.Font = Enum.Font.GothamSemibold
	btn.Text = text
	btn.TextSize = 13
	btn.TextColor3 = C_TEXT
	addCorner(btn, rad)
	addStroke(btn, 0.78)
	btn.Parent = parent
	return btn
end

-- =====================================================================
-- 1. Arrival & Fast-Travel Transition Veil (Fullscreen safe-area None)
-- =====================================================================
local arrivalGui = Instance.new("ScreenGui")
arrivalGui.Name = "SolsticeArrivalGui"
arrivalGui.ResetOnSpawn = false
arrivalGui.DisplayOrder = 50
arrivalGui.IgnoreGuiInset = true
pcall(function()
	arrivalGui.ScreenInsets = Enum.ScreenInsets.None
end)
arrivalGui.Parent = playerGui

local veil = Instance.new("Frame")
veil.Name = "TransitionVeil"
veil.Size = UDim2.fromScale(1, 1)
veil.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
veil.BackgroundTransparency = 0
veil.ZIndex = 10
veil.Parent = arrivalGui

local welcomeBox = Instance.new("Frame")
welcomeBox.AnchorPoint = Vector2.new(0.5, 0.5)
welcomeBox.Position = UDim2.fromScale(0.5, 0.5)
welcomeBox.Size = UDim2.fromOffset(300, 128)
welcomeBox.BackgroundColor3 = C_GLASS
welcomeBox.BackgroundTransparency = 0.25
welcomeBox.ZIndex = 11
addCorner(welcomeBox, 18)
addStroke(welcomeBox, 0.72, C_AMBER)
welcomeBox.Parent = veil

local wTitle = makeLabel(welcomeBox, "SOLSTICE FJORD", 22, true, C_AMBER)
wTitle.Size = UDim2.new(1, -24, 0, 32)
wTitle.Position = UDim2.fromOffset(12, 22)
wTitle.ZIndex = 12

local wSub = makeLabel(welcomeBox, "Coastal Bay · Sunset Bridge · Alpine Peaks", 12, false, C_TEXT)
wSub.Size = UDim2.new(1, -24, 0, 20)
wSub.Position = UDim2.fromOffset(12, 58)
wSub.ZIndex = 12

local wStatus = makeLabel(welcomeBox, "Shaping fjord terrain & waters...", 11, false, C_MUTED)
wStatus.Size = UDim2.new(1, -24, 0, 18)
wStatus.Position = UDim2.fromOffset(12, 86)
wStatus.ZIndex = 12

task.spawn(function()
	local started = os.clock()
	while Workspace:GetAttribute("WorldReady") ~= true and os.clock() - started < 6.0 do
		task.wait(0.15)
	end
	wStatus.Text = "Welcome to the view"
	task.wait(0.45)
	TweenService:Create(welcomeBox, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	for _, ch in ipairs(welcomeBox:GetChildren()) do
		if ch:IsA("TextLabel") then
			TweenService:Create(ch, TweenInfo.new(0.55), { TextTransparency = 1 }):Play()
		elseif ch:IsA("UIStroke") then
			TweenService:Create(ch, TweenInfo.new(0.55), { Transparency = 1 }):Play()
		end
	end
	local fade = TweenService:Create(veil, TweenInfo.new(1.0, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	})
	fade:Play()
	fade.Completed:Connect(function()
		welcomeBox.Visible = false
		veil.Visible = false
	end)
end)

-- =====================================================================
-- 2. Main Frosted-Glass HUD (CoreUISafeInsets for notch/topbar safety)
-- =====================================================================
local hudGui = Instance.new("ScreenGui")
hudGui.Name = "SolsticeHUD"
hudGui.ResetOnSpawn = false
hudGui.DisplayOrder = 10
pcall(function()
	hudGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
end)
hudGui.Parent = playerGui

-- Top-Center Auto-Fading Biome Pill
local biomePill = Instance.new("Frame")
biomePill.Name = "BiomePill"
biomePill.AnchorPoint = Vector2.new(0.5, 0)
biomePill.Position = UDim2.new(0.5, 0, 0, 8)
biomePill.Size = UDim2.fromOffset(276, 36)
biomePill.BackgroundColor3 = C_GLASS
biomePill.BackgroundTransparency = 0.28
addCorner(biomePill, 999)
local biomeStroke = addStroke(biomePill, 0.78)
biomePill.Parent = hudGui

local biomeDot = Instance.new("Frame")
biomeDot.Size = UDim2.fromOffset(8, 8)
biomeDot.Position = UDim2.new(0, 14, 0.5, -4)
biomeDot.BackgroundColor3 = C_AMBER
biomeDot.BorderSizePixel = 0
addCorner(biomeDot, 99)
biomeDot.Parent = biomePill

local biomeText = makeLabel(biomePill, "Solstice River Bridge · 34m", 13, true, C_TEXT)
biomeText.Size = UDim2.new(1, -34, 1, 0)
biomeText.Position = UDim2.fromOffset(28, 0)
biomeText.TextXAlignment = Enum.TextXAlignment.Left

-- Top-Center Toast Banner
local toastFrame = Instance.new("Frame")
toastFrame.Name = "ToastBanner"
toastFrame.AnchorPoint = Vector2.new(0.5, 0)
toastFrame.Position = UDim2.new(0.5, 0, 0, 52)
toastFrame.Size = UDim2.fromOffset(296, 56)
toastFrame.BackgroundColor3 = C_GLASS
toastFrame.BackgroundTransparency = 0.16
toastFrame.Visible = false
addCorner(toastFrame, 14)
addStroke(toastFrame, 0.45, C_AMBER)
toastFrame.Parent = hudGui

local toastTitle = makeLabel(toastFrame, "Viewpoint Discovered", 14, true, C_AMBER)
toastTitle.Size = UDim2.new(1, -24, 0, 20)
toastTitle.Position = UDim2.fromOffset(12, 8)

local toastSub = makeLabel(toastFrame, "Solstice River Bridge · 34m", 12, false, C_TEXT)
toastSub.Size = UDim2.new(1, -24, 0, 18)
toastSub.Position = UDim2.fromOffset(12, 29)

local toastVersion = 0
local function showToast(title: string, sub: string)
	toastVersion += 1
	local myVer = toastVersion
	toastTitle.Text = title
	toastSub.Text = sub
	toastFrame.Visible = true
	toastFrame.Position = UDim2.new(0.5, 0, 0, 44)
	toastFrame.BackgroundTransparency = 0.16
	TweenService:Create(toastFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 54),
	}):Play()
	task.delay(3.4, function()
		if toastVersion ~= myVer then
			return
		end
		local out = TweenService:Create(toastFrame, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
		out:Play()
		out.Completed:Connect(function()
			if toastVersion == myVer then
				toastFrame.Visible = false
			end
		end)
	end)
end

toastRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) == "table" and type(payload.title) == "string" then
		showToast(payload.title, tostring(payload.subtitle or ""))
	end
end)

-- =====================================================================
-- 3. Right-Edge Compact 5-Button Glass Dock + Responsive Drawer
-- =====================================================================
local dockFrame = Instance.new("Frame")
dockFrame.Name = "RightDock"
dockFrame.AnchorPoint = Vector2.new(1, 0.5)
dockFrame.Position = UDim2.new(1, -10, 0.44, 0)
dockFrame.Size = UDim2.fromOffset(60, 286)
dockFrame.BackgroundColor3 = C_GLASS
dockFrame.BackgroundTransparency = 0.30
addCorner(dockFrame, 18)
addStroke(dockFrame, 0.78)
dockFrame.Parent = hudGui

local dockPad = Instance.new("UIPadding")
dockPad.PaddingTop = UDim.new(0, 7)
dockPad.PaddingBottom = UDim.new(0, 7)
dockPad.PaddingLeft = UDim.new(0, 5)
dockPad.PaddingRight = UDim.new(0, 5)
dockPad.Parent = dockFrame

local dockLayout = Instance.new("UIListLayout")
dockLayout.Padding = UDim.new(0, 6)
dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
dockLayout.Parent = dockFrame

local dockButtons: { [string]: TextButton } = {}
local dockDefs = {
	{ id = "Camera", glyph = "CAM", hint = "View" },
	{ id = "Sky", glyph = "SKY", hint = "Mood" },
	{ id = "Map", glyph = "MAP", hint = "Travel" },
	{ id = "Journal", glyph = "LOG", hint = "Finds" },
	{ id = "Settings", glyph = "HD", hint = "Audio" },
}

-- Responsive Glass Drawer Window
local drawer = Instance.new("Frame")
drawer.Name = "GlassDrawer"
drawer.AnchorPoint = Vector2.new(1, 0.5)
drawer.Position = UDim2.new(1, -78, 0.46, 0)
drawer.Size = UDim2.fromOffset(308, 336)
drawer.BackgroundColor3 = C_GLASS
drawer.BackgroundTransparency = 0.14
drawer.Visible = false
addCorner(drawer, 18)
addStroke(drawer, 0.72)
drawer.Parent = hudGui

local function updateDrawerWidth()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local w = math.clamp(math.floor(vp.X * 0.46), 240, 326)
	local h = math.clamp(math.floor(vp.Y * 0.68), 240, 360)
	drawer.Size = UDim2.fromOffset(w, h)
end
updateDrawerWidth()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateDrawerWidth)
end

local drawerHeader = Instance.new("Frame")
drawerHeader.Size = UDim2.new(1, 0, 0, 40)
drawerHeader.BackgroundTransparency = 1
drawerHeader.Parent = drawer

local drawerTitle = makeLabel(drawerHeader, "Fjord Controls", 15, true, C_TEXT)
drawerTitle.Size = UDim2.new(1, -56, 1, 0)
drawerTitle.Position = UDim2.fromOffset(14, 0)
drawerTitle.TextXAlignment = Enum.TextXAlignment.Left

local closeDrawerBtn = makeButton(drawerHeader, "X", C_GLASS_ALT, 0.2, 10)
closeDrawerBtn.Size = UDim2.fromOffset(28, 28)
closeDrawerBtn.Position = UDim2.new(1, -36, 0.5, -14)

local drawerBody = Instance.new("ScrollingFrame")
drawerBody.Name = "Body"
drawerBody.Position = UDim2.fromOffset(10, 42)
drawerBody.Size = UDim2.new(1, -20, 1, -52)
drawerBody.BackgroundTransparency = 1
drawerBody.BorderSizePixel = 0
drawerBody.ScrollBarThickness = 3
drawerBody.ScrollBarImageColor3 = C_AMBER
drawerBody.CanvasSize = UDim2.fromOffset(0, 0)
drawerBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
drawerBody.Parent = drawer

local function clearDrawer()
	for _, child in ipairs(drawerBody:GetChildren()) do
		child:Destroy()
	end
end

local function refreshDockHighlights()
	for id, btn in pairs(dockButtons) do
		local isOpen = (activePanel == id)
		btn.BackgroundColor3 = if isOpen then C_AMBER else C_GLASS_ALT
		btn.BackgroundTransparency = if isOpen then 0.20 else 0.35
		btn.TextColor3 = if isOpen then Color3.fromRGB(20, 24, 34) else C_TEXT
	end
end

-- Helper to save & dispatch preference changes
local function updatePref(patch: { [string]: any })
	for k, v in pairs(patch) do
		if k == "audio" and type(v) == "table" then
			for ch, val in pairs(v) do
				currentProfile.preferences.audio[ch] = val
			end
		else
			(currentProfile.preferences :: any)[k] = v
		end
	end
	prefRemote:FireServer(patch)
end

local function doFastTravel(landmarkId: string)
	activePanel = nil
	drawer.Visible = false
	refreshDockHighlights()
	clientBus:Fire({ type = "FastTravelStart" })

	veil.BackgroundTransparency = 1
	veil.Visible = true
	welcomeBox.Visible = false
	local fadeIn = TweenService:Create(veil, TweenInfo.new(0.22), { BackgroundTransparency = 0.08 })
	fadeIn:Play()
	fadeIn.Completed:Connect(function()
		fastTravelRemote:FireServer(landmarkId)
		task.delay(0.25, function()
			local fadeOut = TweenService:Create(veil, TweenInfo.new(0.45), { BackgroundTransparency = 1 })
			fadeOut:Play()
			fadeOut.Completed:Connect(function()
				veil.Visible = false
			end)
		end)
	end)
end

-- Forward declaration for map live dot updates inside render loop
local mapPlayerDot: Frame? = nil

local function renderPanel(panelId: string)
	clearDrawer()
	mapPlayerDot = nil

	if panelId == "Camera" then
		drawerTitle.Text = "Camera & Photo Mode"
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 10)
		list.Parent = drawerBody

		local info = makeLabel(
			drawerBody,
			"Switch perspectives anytime or enter Photo Mode to frame sunset vistas and hide all HUD.",
			12,
			false,
			C_MUTED
		)
		info.Size = UDim2.new(1, 0, 0, 38)
		info.TextWrapped = true
		info.TextXAlignment = Enum.TextXAlignment.Left

		local viewBtn = makeButton(
			drawerBody,
			if cameraView == "Third" then "View: 3rd Person (Tap for 1st)" else "View: 1st Person (Tap for 3rd)",
			C_GLASS_ALT,
			0.2,
			12
		)
		viewBtn.Size = UDim2.new(1, 0, 0, 44)
		viewBtn.Activated:Connect(function()
			clientBus:Fire({ type = "PlayUiTap" })
			clientBus:Fire({ type = "ToggleCameraView" })
		end)

		local photoBtn = makeButton(drawerBody, "Open Studio Photo Mode", C_AMBER, 0.16, 12)
		photoBtn.Size = UDim2.new(1, 0, 0, 48)
		photoBtn.TextColor3 = Color3.fromRGB(22, 24, 34)
		photoBtn.Activated:Connect(function()
			clientBus:Fire({ type = "PlayUiTap" })
			activePanel = nil
			drawer.Visible = false
			refreshDockHighlights()
			clientBus:Fire({ type = "EnterPhotoMode" })
		end)
	elseif panelId == "Sky" then
		drawerTitle.Text = "Sky, Sunset & Weather"
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.Parent = drawerBody

		local lbl1 = makeLabel(drawerBody, "ATMOSPHERE PRESET", 11, true, C_AMBER)
		lbl1.Size = UDim2.new(1, 0, 0, 18)
		lbl1.TextXAlignment = Enum.TextXAlignment.Left

		local skyGrid = Instance.new("Frame")
		skyGrid.BackgroundTransparency = 1
		skyGrid.Size = UDim2.new(1, 0, 0, 148)
		skyGrid.Parent = drawerBody
		local sg = Instance.new("UIGridLayout")
		sg.CellSize = UDim2.new(0.48, 0, 0, 42)
		sg.CellPadding = UDim2.fromOffset(6, 6)
		sg.Parent = skyGrid

		for _, presetId in ipairs(GameConfig.AtmosphereOrder) do
			local def = GameConfig.AtmospherePresets[presetId]
			local selected = currentProfile.preferences.atmosphere == presetId
			local b = makeButton(
				skyGrid,
				def.label,
				if selected then C_AMBER else C_GLASS_ALT,
				if selected then 0.22 else 0.30,
				11
			)
			if selected then
				b.TextColor3 = Color3.fromRGB(20, 24, 32)
			end
			b.Activated:Connect(function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ atmosphere = presetId })
				clientBus:Fire({ type = "SetAtmosphere", id = presetId })
				renderPanel("Sky")
			end)
		end

		local lbl2 = makeLabel(drawerBody, "WEATHER OVERLAY (Auto snows >74m)", 11, true, C_AMBER)
		lbl2.Size = UDim2.new(1, 0, 0, 18)
		lbl2.TextXAlignment = Enum.TextXAlignment.Left

		local wxRow = Instance.new("Frame")
		wxRow.BackgroundTransparency = 1
		wxRow.Size = UDim2.new(1, 0, 0, 44)
		wxRow.Parent = drawerBody
		local wl = Instance.new("UIGridLayout")
		wl.CellSize = UDim2.new(0.315, 0, 0, 40)
		wl.CellPadding = UDim2.fromOffset(5, 0)
		wl.Parent = wxRow

		for _, wId in ipairs(GameConfig.WeatherOrder) do
			local selected = currentProfile.preferences.weather == wId
			local wb = makeButton(
				wxRow,
				GameConfig.WeatherLabels[wId],
				if selected then C_MINT else C_GLASS_ALT,
				if selected then 0.22 else 0.30,
				10
			)
			wb.TextSize = 11
			if selected then
				wb.TextColor3 = Color3.fromRGB(16, 28, 26)
			end
			wb.Activated:Connect(function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ weather = wId })
				clientBus:Fire({ type = "SetWeather", id = wId })
				renderPanel("Sky")
			end)
		end
	elseif panelId == "Map" then
		drawerTitle.Text = "Fjord Map · Tap Pin to Travel"
		local mapCard = Instance.new("Frame")
		mapCard.Size = UDim2.new(1, 0, 0, 246)
		mapCard.BackgroundColor3 = Color3.fromRGB(22, 42, 56)
		mapCard.BackgroundTransparency = 0.05
		mapCard.ClipsDescendants = true
		addCorner(mapCard, 12)
		addStroke(mapCard, 0.72)
		mapCard.Parent = drawerBody

		-- Stylized Ocean West gradient + Snow North highlight + Valley East + River ribbon
		local oceanZone = Instance.new("Frame")
		oceanZone.Size = UDim2.fromScale(0.30, 1)
		oceanZone.BackgroundColor3 = Color3.fromRGB(24, 96, 124)
		oceanZone.BorderSizePixel = 0
		oceanZone.Parent = mapCard

		local snowZone = Instance.new("Frame")
		snowZone.Size = UDim2.fromScale(0.75, 0.34)
		snowZone.Position = UDim2.fromScale(0.25, 0)
		snowZone.BackgroundColor3 = Color3.fromRGB(216, 230, 246)
		snowZone.BackgroundTransparency = 0.45
		snowZone.BorderSizePixel = 0
		snowZone.Parent = mapCard

		local riverLine = Instance.new("Frame")
		riverLine.AnchorPoint = Vector2.new(0, 0.5)
		riverLine.Position = UDim2.fromScale(0.24, 0.60)
		riverLine.Size = UDim2.fromScale(0.55, 0.055)
		riverLine.BackgroundColor3 = Color3.fromRGB(48, 168, 194)
		riverLine.BorderSizePixel = 0
		riverLine.Parent = mapCard

		-- Compass hints
		local wLbl = makeLabel(mapCard, "SUNSET\nOCEAN", 9, true, Color3.fromRGB(255, 214, 164))
		wLbl.Size = UDim2.fromOffset(58, 30)
		wLbl.Position = UDim2.fromScale(0.03, 0.46)
		local nLbl = makeLabel(mapCard, "GLACIER PEAKS (N)", 9, true, C_TEXT)
		nLbl.Size = UDim2.fromOffset(120, 16)
		nLbl.Position = UDim2.fromScale(0.54, 0.02)

		-- Landmark Pins
		for _, lm in ipairs(WorldLayout.Landmarks) do
			local discovered = currentProfile.discoveries[lm.id] == true
			local pin = Instance.new("TextButton")
			pin.AnchorPoint = Vector2.new(0.5, 0.5)
			pin.Position = UDim2.fromScale(lm.mapNormX, lm.mapNormY)
			pin.Size = UDim2.fromOffset(22, 22)
			pin.Text = ""
			pin.BackgroundColor3 = if discovered then C_AMBER else Color3.fromRGB(168, 190, 218)
			addCorner(pin, 99)
			addStroke(pin, 0.1, Color3.fromRGB(20, 26, 38))
			pin.ZIndex = 4
			pin.Parent = mapCard

			local pName = makeLabel(mapCard, lm.name, 9, true, C_TEXT)
			pName.AnchorPoint = Vector2.new(0.5, 0)
			pName.Position = UDim2.new(lm.mapNormX, 0, lm.mapNormY, 12)
			pName.Size = UDim2.fromOffset(92, 14)
			pName.ZIndex = 3

			pin.Activated:Connect(function()
				clientBus:Fire({ type = "PlayUiTap" })
				doFastTravel(lm.id)
			end)
		end

		-- Live Player Dot
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Size = UDim2.fromOffset(10, 10)
		dot.BackgroundColor3 = C_MINT
		addCorner(dot, 99)
		addStroke(dot, 0.0, Color3.new(1, 1, 1))
		dot.ZIndex = 6
		dot.Parent = mapCard
		mapPlayerDot = dot

		local hint = makeLabel(drawerBody, "Mint dot = You · Amber pins = Discovered viewpoints", 11, false, C_MUTED)
		hint.Size = UDim2.new(1, 0, 0, 22)
		hint.Position = UDim2.fromOffset(0, 252)
	elseif panelId == "Journal" then
		local discCount = 0
		for _ in pairs(currentProfile.discoveries) do
			discCount += 1
		end
		local speciesCount = 0
		for _ in pairs(currentProfile.fishLog) do
			speciesCount += 1
		end
		drawerTitle.Text = "Fjord Discovery Journal"

		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 7)
		list.Parent = drawerBody

		local tabRow = Instance.new("Frame")
		tabRow.BackgroundTransparency = 1
		tabRow.Size = UDim2.new(1, 0, 0, 34)
		tabRow.Parent = drawerBody
		local tl = Instance.new("UIGridLayout")
		tl.CellSize = UDim2.new(0.485, 0, 0, 32)
		tl.CellPadding = UDim2.fromOffset(6, 0)
		tl.Parent = tabRow

		local t1 = makeButton(
			tabRow,
			string.format("Viewpoints (%d/8)", discCount),
			if activeJournalTab == "Viewpoints" then C_AMBER else C_GLASS_ALT,
			if activeJournalTab == "Viewpoints" then 0.2 else 0.35,
			10
		)
		if activeJournalTab == "Viewpoints" then
			t1.TextColor3 = Color3.fromRGB(20, 24, 32)
		end
		t1.Activated:Connect(function()
			activeJournalTab = "Viewpoints"
			renderPanel("Journal")
		end)

		local t2 = makeButton(
			tabRow,
			string.format("Fish Log (%d/12)", speciesCount),
			if activeJournalTab == "Fish" then C_MINT else C_GLASS_ALT,
			if activeJournalTab == "Fish" then 0.2 else 0.35,
			10
		)
		if activeJournalTab == "Fish" then
			t2.TextColor3 = Color3.fromRGB(16, 28, 24)
		end
		t2.Activated:Connect(function()
			activeJournalTab = "Fish"
			renderPanel("Journal")
		end)

		if activeJournalTab == "Viewpoints" then
			for _, lm in ipairs(WorldLayout.Landmarks) do
				local found = currentProfile.discoveries[lm.id] == true
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, 0, 0, 62)
				card.BackgroundColor3 = C_GLASS_ALT
				card.BackgroundTransparency = if found then 0.25 else 0.55
				addCorner(card, 10)
				addStroke(card, if found then 0.55 else 0.85, if found then C_AMBER else C_STROKE)
				card.Parent = drawerBody

				local n = makeLabel(
					card,
					(if found then lm.name else "Undiscovered Viewpoint") .. " · " .. tostring(lm.elevationMeters) .. "m",
					12,
					true,
					if found then C_AMBER else C_MUTED
				)
				n.Size = UDim2.new(1, -74, 0, 18)
				n.Position = UDim2.fromOffset(10, 6)
				n.TextXAlignment = Enum.TextXAlignment.Left

				local desc = makeLabel(card, if found then lm.description else "Explore the fjord or tap Travel.", 10, false, C_MUTED)
				desc.Size = UDim2.new(1, -74, 0, 30)
				desc.Position = UDim2.fromOffset(10, 25)
				desc.TextWrapped = true
				desc.TextXAlignment = Enum.TextXAlignment.Left
				desc.TextYAlignment = Enum.TextYAlignment.Top

				local go = makeButton(card, "Go", C_GLASS, 0.2, 8)
				go.Size = UDim2.fromOffset(50, 30)
				go.Position = UDim2.new(1, -58, 0.5, -15)
				go.Activated:Connect(function()
					doFastTravel(lm.id)
				end)
			end
		else
			for _, f in ipairs(FishCatalog.Species) do
				local rec = currentProfile.fishLog[f.id]
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, 0, 0, 56)
				card.BackgroundColor3 = C_GLASS_ALT
				card.BackgroundTransparency = if rec then 0.25 else 0.58
				addCorner(card, 10)
				addStroke(card, 0.82)
				card.Parent = drawerBody

				local titleStr = if rec
					then string.format("%s (%s) · Best %.1f kg", f.name, f.rarity, rec.bestKg)
					else string.format("??? · %s · %s", f.biome, f.rarity)
				local fn = makeLabel(card, titleStr, 11, true, if rec then C_MINT else C_MUTED)
				fn.Size = UDim2.new(1, -20, 0, 18)
				fn.Position = UDim2.fromOffset(10, 6)
				fn.TextXAlignment = Enum.TextXAlignment.Left

				local fnote = makeLabel(card, if rec then f.note else ("Fish around " .. f.biome .. " waters."), 10, false, C_MUTED)
				fnote.Size = UDim2.new(1, -20, 0, 26)
				fnote.Position = UDim2.fromOffset(10, 24)
				fnote.TextWrapped = true
				fnote.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
	elseif panelId == "Settings" then
		drawerTitle.Text = "Display Quality & Audio"
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.Parent = drawerBody

		local glbl = makeLabel(drawerBody, "RENDER QUALITY PRESET", 11, true, C_AMBER)
		glbl.Size = UDim2.new(1, 0, 0, 16)
		glbl.TextXAlignment = Enum.TextXAlignment.Left

		local gRow = Instance.new("Frame")
		gRow.BackgroundTransparency = 1
		gRow.Size = UDim2.new(1, 0, 0, 38)
		gRow.Parent = drawerBody
		local gLayout = Instance.new("UIGridLayout")
		gLayout.CellSize = UDim2.new(0.315, 0, 0, 36)
		gLayout.CellPadding = UDim2.fromOffset(5, 0)
		gLayout.Parent = gRow

		for _, tierId in ipairs(GameConfig.GraphicsOrder) do
			local tier = GameConfig.GraphicsTiers[tierId]
			local sel = currentProfile.preferences.graphics == tierId
			local gb = makeButton(
				gRow,
				tier.label,
				if sel then C_AMBER else C_GLASS_ALT,
				if sel then 0.20 else 0.35,
				9
			)
			gb.TextSize = 11
			if sel then
				gb.TextColor3 = Color3.fromRGB(20, 24, 34)
			end
			gb.Activated:Connect(function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ graphics = tierId })
				clientBus:Fire({ type = "SetGraphics", id = tierId })
				renderPanel("Settings")
			end)
		end

		local albl = makeLabel(drawerBody, "AMBIENT SOUND MIXER (Tap/Drag)", 11, true, C_AMBER)
		albl.Size = UDim2.new(1, 0, 0, 16)
		albl.TextXAlignment = Enum.TextXAlignment.Left

		for _, ch in ipairs(GameConfig.AudioChannels) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 32)
			row.BackgroundTransparency = 1
			row.Parent = drawerBody

			local nameL = makeLabel(row, ch.label, 11, false, C_TEXT)
			nameL.Size = UDim2.new(0.42, 0, 1, 0)
			nameL.TextXAlignment = Enum.TextXAlignment.Left

			local val = (currentProfile.preferences.audio :: any)[ch.id] or ch.defaultVol
			local track = Instance.new("TextButton")
			track.AutoButtonColor = false
			track.Text = ""
			track.AnchorPoint = Vector2.new(0, 0.5)
			track.Position = UDim2.new(0.44, 0, 0.5, 0)
			track.Size = UDim2.new(0.54, 0, 0, 16)
			track.BackgroundColor3 = C_GLASS_ALT
			addCorner(track, 99)
			addStroke(track, 0.75)
			track.Parent = row

			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(math.clamp(val, 0.02, 1), 1)
			fill.BackgroundColor3 = C_MINT
			fill.BorderSizePixel = 0
			addCorner(fill, 99)
			fill.Parent = track

			local dragging = false
			local function applyX(px: number)
				local rel = math.clamp((px - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
				rel = math.floor(rel * 20 + 0.5) / 20
				fill.Size = UDim2.fromScale(math.max(0.02, rel), 1)
				updatePref({ audio = { [ch.id] = rel } })
				clientBus:Fire({ type = "SetAudioChannel", channel = ch.id, value = rel })
			end
			track.InputBegan:Connect(function(inp: InputObject)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = true
					applyX(inp.Position.X)
				end
			end)
			UserInputService.InputChanged:Connect(function(inp: InputObject)
				if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
					applyX(inp.Position.X)
				end
			end)
			UserInputService.InputEnded:Connect(function(inp: InputObject)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = false
				end
			end)
		end

		local muteBtn = makeButton(
			drawerBody,
			if currentProfile.preferences.audioMuted then "Unmute All Sound" else "Mute All Sound",
			if currentProfile.preferences.audioMuted then C_AMBER else C_GLASS_ALT,
			0.25,
			10
		)
		muteBtn.Size = UDim2.new(1, 0, 0, 36)
		if currentProfile.preferences.audioMuted then
			muteBtn.TextColor3 = Color3.fromRGB(20, 24, 34)
		end
		muteBtn.Activated:Connect(function()
			local nextMute = not currentProfile.preferences.audioMuted
			updatePref({ audioMuted = nextMute })
			clientBus:Fire({ type = "SetAudioMuted", muted = nextMute })
			renderPanel("Settings")
		end)
	end
end

local function togglePanel(panelId: string)
	clientBus:Fire({ type = "PlayUiTap" })
	if activePanel == panelId and drawer.Visible then
		activePanel = nil
		drawer.Visible = false
	else
		activePanel = panelId
		renderPanel(panelId)
		drawer.Visible = true
	end
	refreshDockHighlights()
end

for idx, def in ipairs(dockDefs) do
	local btn = makeButton(dockFrame, def.glyph .. "\n" .. def.hint, C_GLASS_ALT, 0.35, 13)
	btn.Size = UDim2.fromOffset(50, 48)
	btn.TextSize = 10
	btn.LayoutOrder = idx
	dockButtons[def.id] = btn
	btn.Activated:Connect(function()
		togglePanel(def.id)
	end)
end

closeDrawerBtn.Activated:Connect(function()
	activePanel = nil
	drawer.Visible = false
	refreshDockHighlights()
end)

-- =====================================================================
-- 4. Context-Aware Bottom-Right Action Pill (Above Mobile Jump Button)
-- =====================================================================
local contextPill = makeButton(hudGui, "Action", C_AMBER, 0.14, 999)
contextPill.Name = "ContextActionPill"
contextPill.AnchorPoint = Vector2.new(1, 1)
contextPill.Position = UDim2.new(1, -16, 1, -112)
contextPill.Size = UDim2.fromOffset(146, 44)
contextPill.TextSize = 14
contextPill.TextColor3 = Color3.fromRGB(20, 24, 34)
contextPill.Visible = false

local resolvedContext = "None"
local function updateContextPill()
	if photoMode then
		contextPill.Visible = false
		return
	end
	if fishingCtx == "Bite" then
		resolvedContext = "FishBite"
		contextPill.Text = "Reel In!"
		contextPill.BackgroundColor3 = C_MINT
		contextPill.Visible = true
	elseif fishingCtx == "Waiting" then
		resolvedContext = "FishWait"
		contextPill.Text = "Cancel Cast"
		contextPill.BackgroundColor3 = C_GLASS_ALT
		contextPill.TextColor3 = C_TEXT
		contextPill.Visible = true
	elseif traversalCtx == "Gliding" then
		resolvedContext = "Gliding"
		contextPill.Text = "Stow Glider"
		contextPill.BackgroundColor3 = C_GLASS_ALT
		contextPill.TextColor3 = C_TEXT
		contextPill.Visible = true
	elseif traversalCtx == "Kayak" then
		resolvedContext = "Kayak"
		contextPill.Text = "Exit Kayak"
		contextPill.BackgroundColor3 = C_GLASS_ALT
		contextPill.TextColor3 = C_TEXT
		contextPill.Visible = true
	elseif traversalCtx == "Sitting" then
		resolvedContext = "Sitting"
		contextPill.Text = "Stand Up"
		contextPill.BackgroundColor3 = C_GLASS_ALT
		contextPill.TextColor3 = C_TEXT
		contextPill.Visible = true
	elseif traversalCtx == "CanGlide" then
		resolvedContext = "CanGlide"
		contextPill.Text = "Deploy Glider"
		contextPill.BackgroundColor3 = C_AMBER
		contextPill.TextColor3 = Color3.fromRGB(20, 24, 34)
		contextPill.Visible = true
	else
		resolvedContext = "None"
		contextPill.Visible = false
	end
end

contextPill.Activated:Connect(function()
	if resolvedContext == "FishBite" or resolvedContext == "FishWait" then
		clientBus:Fire({ type = "FishingButtonPressed" })
	elseif traversalCtx ~= "None" then
		clientBus:Fire({ type = "ContextButtonPressed", context = traversalCtx })
	end
end)

-- =====================================================================
-- 5. Studio Photo Mode Toolbar & Pure 0-UI Tap-to-Restore Layer
-- =====================================================================
local photoBar = Instance.new("Frame")
photoBar.Name = "PhotoBar"
photoBar.AnchorPoint = Vector2.new(0.5, 1)
photoBar.Position = UDim2.new(0.5, 0, 1, -12)
photoBar.Size = UDim2.fromOffset(332, 128)
photoBar.BackgroundColor3 = C_GLASS
photoBar.BackgroundTransparency = 0.18
photoBar.Visible = false
addCorner(photoBar, 18)
addStroke(photoBar, 0.70)
photoBar.Parent = hudGui

local fovLbl = makeLabel(photoBar, "FOV 64°", 11, true, C_TEXT)
fovLbl.Size = UDim2.fromOffset(66, 26)
fovLbl.Position = UDim2.fromOffset(50, 10)
local fovDown = makeButton(photoBar, "-", C_GLASS_ALT, 0.2, 8)
fovDown.Size = UDim2.fromOffset(32, 26)
fovDown.Position = UDim2.fromOffset(12, 10)
local fovUp = makeButton(photoBar, "+", C_GLASS_ALT, 0.2, 8)
fovUp.Size = UDim2.fromOffset(32, 26)
fovUp.Position = UDim2.fromOffset(120, 10)

local blurLbl = makeLabel(photoBar, "Blur 25%", 11, true, C_TEXT)
blurLbl.Size = UDim2.fromOffset(68, 26)
blurLbl.Position = UDim2.fromOffset(208, 10)
local blurDown = makeButton(photoBar, "-", C_GLASS_ALT, 0.2, 8)
blurDown.Size = UDim2.fromOffset(32, 26)
blurDown.Position = UDim2.fromOffset(172, 10)
local blurUp = makeButton(photoBar, "+", C_GLASS_ALT, 0.2, 8)
blurUp.Size = UDim2.fromOffset(32, 26)
blurUp.Position = UDim2.fromOffset(284, 10)

local filterRow = Instance.new("Frame")
filterRow.BackgroundTransparency = 1
filterRow.Position = UDim2.fromOffset(12, 44)
filterRow.Size = UDim2.new(1, -24, 0, 30)
filterRow.Parent = photoBar
local fl = Instance.new("UIGridLayout")
fl.CellSize = UDim2.new(0.235, 0, 0, 28)
fl.CellPadding = UDim2.fromOffset(5, 0)
fl.Parent = filterRow

local filterBtns: { [string]: TextButton } = {}
local function refreshPhotoControls()
	fovLbl.Text = string.format("FOV %d°", math.round(photoFOV))
	blurLbl.Text = string.format("Blur %d%%", math.round(photoBlur * 100))
	for fid, fb in pairs(filterBtns) do
		local sel = (fid == photoFilterId)
		fb.BackgroundColor3 = if sel then C_AMBER else C_GLASS_ALT
		fb.TextColor3 = if sel then Color3.fromRGB(20, 24, 32) else C_TEXT
	end
end

for _, fdef in ipairs(GameConfig.PhotoFilters) do
	local fb = makeButton(filterRow, fdef.label, C_GLASS_ALT, 0.28, 8)
	fb.TextSize = 10
	filterBtns[fdef.id] = fb
	fb.Activated:Connect(function()
		photoFilterId = fdef.id
		clientBus:Fire({ type = "SetPhotoFilter", id = fdef.id })
		refreshPhotoControls()
	end)
end

fovDown.Activated:Connect(function()
	photoFOV = math.clamp(photoFOV - 5, 35, 85)
	clientBus:Fire({ type = "SetPhotoFOV", value = photoFOV })
	refreshPhotoControls()
end)
fovUp.Activated:Connect(function()
	photoFOV = math.clamp(photoFOV + 5, 35, 85)
	clientBus:Fire({ type = "SetPhotoFOV", value = photoFOV })
	refreshPhotoControls()
end)
blurDown.Activated:Connect(function()
	photoBlur = math.clamp(photoBlur - 0.15, 0, 1)
	clientBus:Fire({ type = "SetPhotoBlur", value = photoBlur })
	refreshPhotoControls()
end)
blurUp.Activated:Connect(function()
	photoBlur = math.clamp(photoBlur + 0.15, 0, 1)
	clientBus:Fire({ type = "SetPhotoBlur", value = photoBlur })
	refreshPhotoControls()
end)

local skyCycleBtn = makeButton(photoBar, "Next Sky", C_GLASS_ALT, 0.2, 10)
skyCycleBtn.Size = UDim2.fromOffset(74, 34)
skyCycleBtn.Position = UDim2.fromOffset(12, 84)
skyCycleBtn.TextSize = 11

local shutterBtn = makeButton(photoBar, "Snap FX", C_MINT, 0.2, 10)
shutterBtn.Size = UDim2.fromOffset(74, 34)
shutterBtn.Position = UDim2.fromOffset(92, 84)
shutterBtn.TextColor3 = Color3.fromRGB(16, 28, 24)
shutterBtn.TextSize = 11

local hideBarBtn = makeButton(photoBar, "Hide UI", C_GLASS_ALT, 0.2, 10)
hideBarBtn.Size = UDim2.fromOffset(72, 34)
hideBarBtn.Position = UDim2.fromOffset(172, 84)
hideBarBtn.TextSize = 11

local exitPhotoBtn = makeButton(photoBar, "Done", C_AMBER, 0.15, 10)
exitPhotoBtn.Size = UDim2.fromOffset(70, 34)
exitPhotoBtn.Position = UDim2.fromOffset(250, 84)
exitPhotoBtn.TextColor3 = Color3.fromRGB(20, 24, 32)
exitPhotoBtn.TextSize = 12

local restoreCatcher = Instance.new("TextButton")
restoreCatcher.Name = "PhotoRestoreCatcher"
restoreCatcher.Size = UDim2.fromScale(1, 1)
restoreCatcher.BackgroundTransparency = 1
restoreCatcher.Text = ""
restoreCatcher.Visible = false
restoreCatcher.ZIndex = 2
restoreCatcher.Parent = hudGui

local hideHint = makeLabel(restoreCatcher, "HUD Hidden · Take your screenshot, then tap here to return", 12, false, C_TEXT)
hideHint.AnchorPoint = Vector2.new(0.5, 1)
hideHint.Position = UDim2.new(0.5, 0, 1, -18)
hideHint.Size = UDim2.fromOffset(340, 24)

skyCycleBtn.Activated:Connect(function()
	local cur = currentProfile.preferences.atmosphere
	local idx = table.find(GameConfig.AtmosphereOrder, cur) or 1
	local nextId = GameConfig.AtmosphereOrder[(idx % #GameConfig.AtmosphereOrder) + 1]
	updatePref({ atmosphere = nextId })
	clientBus:Fire({ type = "SetAtmosphere", id = nextId })
	showToast("Atmosphere", GameConfig.AtmospherePresets[nextId].label)
end)

shutterBtn.Activated:Connect(function()
	clientBus:Fire({ type = "PlayShutter" })
	veil.BackgroundColor3 = Color3.new(1, 1, 1)
	veil.BackgroundTransparency = 0.25
	veil.Visible = true
	welcomeBox.Visible = false
	local flash = TweenService:Create(veil, TweenInfo.new(0.28), { BackgroundTransparency = 1 })
	flash:Play()
	flash.Completed:Connect(function()
		veil.Visible = false
		veil.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	end)
end)

hideBarBtn.Activated:Connect(function()
	photoBarHidden = true
	photoBar.Visible = false
	restoreCatcher.Visible = true
	hideHint.TextTransparency = 0
	task.delay(1.8, function()
		if photoBarHidden then
			TweenService:Create(hideHint, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
		end
	end)
end)

restoreCatcher.Activated:Connect(function()
	photoBarHidden = false
	restoreCatcher.Visible = false
	photoBar.Visible = photoMode
end)

exitPhotoBtn.Activated:Connect(function()
	clientBus:Fire({ type = "ExitPhotoMode" })
end)

-- =====================================================================
-- 6. Signal Listeners & Live Biome / Map Dot Loop
-- =====================================================================
dataSyncRemote.OnClientEvent:Connect(function(profile: any)
	if type(profile) == "table" then
		currentProfile = profile
		if activePanel and drawer.Visible then
			renderPanel(activePanel)
		end
	end
end)

clientBus.Event:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "CameraViewChanged" and (msg.mode == "Third" or msg.mode == "First") then
		cameraView = msg.mode
		if activePanel == "Camera" and drawer.Visible then
			renderPanel("Camera")
		end
	elseif msg.type == "PhotoModeState" then
		photoMode = msg.active == true
		if type(msg.fov) == "number" then
			photoFOV = msg.fov
		end
		photoBarHidden = false
		restoreCatcher.Visible = false
		biomePill.Visible = not photoMode
		dockFrame.Visible = not photoMode
		photoBar.Visible = photoMode
		refreshPhotoControls()
		updateContextPill()
	elseif msg.type == "TraversalContext" and type(msg.context) == "string" then
		traversalCtx = msg.context
		updateContextPill()
	elseif msg.type == "FishingContext" and type(msg.state) == "string" then
		fishingCtx = msg.state
		updateContextPill()
	end
end)

RunService.Heartbeat:Connect(function()
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return
	end
	local pos = root.Position
	local bName = TerrainMath.biomeNameAt(pos.X, pos.Y, pos.Z)
	local elev = math.max(0, math.round(pos.Y))

	if bName ~= currentBiome then
		currentBiome = bName
		lastBiomeChangeTime = os.clock()
		biomePill.BackgroundTransparency = 0.24
		biomeText.TextTransparency = 0
		biomeStroke.Transparency = 0.72
	else
		local idleSec = os.clock() - lastBiomeChangeTime
		if idleSec > 5.0 then
			biomePill.BackgroundTransparency = 0.62
			biomeText.TextTransparency = 0.42
			biomeStroke.Transparency = 0.90
		end
	end
	biomeText.Text = string.format("%s · %dm", bName, elev)

	if mapPlayerDot and mapPlayerDot.Parent then
		local mx = math.clamp((pos.X + 240) / 520, 0.04, 0.96)
		local my = math.clamp((pos.Z + 360) / 600, 0.04, 0.96)
		mapPlayerDot.Position = UDim2.fromScale(mx, my)
	end
end)
