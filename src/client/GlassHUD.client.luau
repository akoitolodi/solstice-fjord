--!strict
-- GlassHUD.client.luau
-- Refined Frosted-Glass Mobile-First UI/UX:
-- - ZIndexBehavior = Sibling + high button ZIndex (> ScrollingFrame) fixing mobile touch taps
-- - Async-deferred tab renders & clean connection tracking (no callback button destruction / leaks)
-- - Whisper Top-Left Location Pill & Clean Top-Right 3-Button Utility Strip (no Jump/Thumbstick clash)
-- - Unified Frosted Glass Sheet (Seasons, Sky, Travel, Journal, Audio & HD Quality) + Bottom-Center Context Pill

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

-- Refined Smoked-Glass Editorial Palette
local C_GLASS = Color3.fromRGB(16, 18, 24)
local C_GLASS_ALT = Color3.fromRGB(28, 32, 42)
local C_IVORY = Color3.fromRGB(246, 244, 238)
local C_INK = Color3.fromRGB(20, 22, 28)
local C_STROKE = Color3.fromRGB(230, 234, 242)
local C_TEXT = Color3.fromRGB(244, 246, 250)
local C_MUTED = Color3.fromRGB(168, 178, 196)
local C_AMBER = Color3.fromRGB(242, 182, 102)
local C_MINT = Color3.fromRGB(110, 210, 172)

local currentProfile = {
	discoveries = {} :: { [string]: boolean },
	fishLog = {} :: { [string]: { count: number, bestKg: number } },
	totalCatches = 0,
	preferences = {
		atmosphere = "GoldenSunset",
		season = "Summer",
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
local sheetOpen = false
local activeTab: "Seasons" | "Sky" | "Travel" | "Journal" | "Audio" = "Seasons"
local activeJournalTab: "Viewpoints" | "Fish" = "Viewpoints"
local currentBiome = ""
local currentSeasonLabel = "Summer"
local lastBiomeChangeTime = os.clock()
local tabConnections: { RBXScriptConnection } = {}
local renderPending = false

local function clearTabConnections()
	for _, conn in ipairs(tabConnections) do
		conn:Disconnect()
	end
	table.clear(tabConnections)
end

local function addCorner(inst: Instance, rad: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, rad)
	c.Parent = inst
	return c
end

local function addStroke(inst: Instance, trans: number?, col: Color3?)
	local s = Instance.new("UIStroke")
	s.Color = col or C_STROKE
	s.Transparency = trans or 0.84
	s.Thickness = 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function makeLabel(parent: Instance, text: string, sizePx: number, bold: boolean, color: Color3?, z: number?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = if bold then Enum.Font.GothamSemibold else Enum.Font.GothamMedium
	lbl.Text = text
	lbl.TextSize = sizePx
	lbl.TextColor3 = color or C_TEXT
	lbl.ZIndex = z or 4
	lbl.Parent = parent
	return lbl
end

local function makeButton(parent: Instance, text: string, bg: Color3, bgTrans: number, rad: number, z: number?): TextButton
	local btn = Instance.new("TextButton")
	btn.AutoButtonColor = true
	btn.Active = true
	btn.Selectable = true
	btn.BackgroundColor3 = bg
	btn.BackgroundTransparency = bgTrans
	btn.Font = Enum.Font.GothamSemibold
	btn.Text = text
	btn.TextSize = 13
	btn.TextColor3 = C_TEXT
	btn.ZIndex = z or 10
	addCorner(btn, rad)
	addStroke(btn, 0.80)
	btn.Parent = parent
	return btn
end

-- =====================================================================
-- 1. Arrival & Fast-Travel Transition Veil
-- =====================================================================
local arrivalGui = Instance.new("ScreenGui")
arrivalGui.Name = "SolsticeArrivalGui"
arrivalGui.ResetOnSpawn = false
arrivalGui.DisplayOrder = 50
arrivalGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
arrivalGui.IgnoreGuiInset = true
pcall(function()
	arrivalGui.ScreenInsets = Enum.ScreenInsets.None
end)
arrivalGui.Parent = playerGui

local veil = Instance.new("Frame")
veil.Name = "TransitionVeil"
veil.Size = UDim2.fromScale(1, 1)
veil.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
veil.BackgroundTransparency = 0
veil.ZIndex = 10
veil.Parent = arrivalGui

local welcomeBox = Instance.new("Frame")
welcomeBox.AnchorPoint = Vector2.new(0.5, 0.5)
welcomeBox.Position = UDim2.fromScale(0.5, 0.5)
welcomeBox.Size = UDim2.fromOffset(292, 118)
welcomeBox.BackgroundColor3 = C_GLASS
welcomeBox.BackgroundTransparency = 0.22
welcomeBox.ZIndex = 11
addCorner(welcomeBox, 16)
addStroke(welcomeBox, 0.72, C_AMBER)
welcomeBox.Parent = veil

local wTitle = makeLabel(welcomeBox, "SOLSTICE FJORD", 21, true, C_IVORY, 12)
wTitle.Size = UDim2.new(1, -24, 0, 28)
wTitle.Position = UDim2.fromOffset(12, 20)

local wSub = makeLabel(welcomeBox, "Ocean Bay · River Bridge · Four Seasons", 12, false, C_AMBER, 12)
wSub.Size = UDim2.new(1, -24, 0, 18)
wSub.Position = UDim2.fromOffset(12, 52)

local wStatus = makeLabel(welcomeBox, "Sculpting valley & waters...", 11, false, C_MUTED, 12)
wStatus.Size = UDim2.new(1, -24, 0, 16)
wStatus.Position = UDim2.fromOffset(12, 78)

task.spawn(function()
	local started = os.clock()
	while Workspace:GetAttribute("WorldReady") ~= true and os.clock() - started < 6.0 do
		task.wait(0.15)
	end
	wStatus.Text = "Enjoy the view"
	task.wait(0.35)
	TweenService:Create(welcomeBox, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	for _, ch in ipairs(welcomeBox:GetChildren()) do
		if ch:IsA("TextLabel") then
			TweenService:Create(ch, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		elseif ch:IsA("UIStroke") then
			TweenService:Create(ch, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		end
	end
	local fade = TweenService:Create(veil, TweenInfo.new(0.95, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	})
	fade:Play()
	fade.Completed:Connect(function()
		welcomeBox.Visible = false
		veil.Visible = false
	end)
end)

-- =====================================================================
-- 2. Main Sleek Frosted-Glass HUD (Sibling ZIndex + CoreUISafeInsets)
-- =====================================================================
local hudGui = Instance.new("ScreenGui")
hudGui.Name = "SolsticeHUD"
hudGui.ResetOnSpawn = false
hudGui.DisplayOrder = 10
hudGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
	hudGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
end)
hudGui.Parent = playerGui

-- Top-Left Whisper Location Pill
local biomePill = Instance.new("Frame")
biomePill.Name = "BiomePill"
biomePill.AnchorPoint = Vector2.new(0, 0)
biomePill.Position = UDim2.fromOffset(12, 8)
biomePill.Size = UDim2.fromOffset(248, 34)
biomePill.BackgroundColor3 = C_GLASS
biomePill.BackgroundTransparency = 0.34
biomePill.ZIndex = 2
addCorner(biomePill, 999)
local biomeStroke = addStroke(biomePill, 0.84)
biomePill.Parent = hudGui

local biomeDot = Instance.new("Frame")
biomeDot.Size = UDim2.fromOffset(7, 7)
biomeDot.Position = UDim2.new(0, 12, 0.5, -3)
biomeDot.BackgroundColor3 = C_AMBER
biomeDot.BorderSizePixel = 0
biomeDot.ZIndex = 3
addCorner(biomeDot, 99)
biomeDot.Parent = biomePill

local biomeText = makeLabel(biomePill, "Solstice River Bridge · 34m · Summer", 12, true, C_IVORY, 3)
biomeText.Size = UDim2.new(1, -28, 1, 0)
biomeText.Position = UDim2.fromOffset(25, 0)
biomeText.TextXAlignment = Enum.TextXAlignment.Left
biomeText.TextTruncate = Enum.TextTruncate.AtEnd

-- Top-Center Toast Banner
local toastFrame = Instance.new("Frame")
toastFrame.Name = "ToastBanner"
toastFrame.AnchorPoint = Vector2.new(0.5, 0)
toastFrame.Position = UDim2.new(0.5, 0, 0, 50)
toastFrame.Size = UDim2.fromOffset(286, 52)
toastFrame.BackgroundColor3 = C_GLASS
toastFrame.BackgroundTransparency = 0.16
toastFrame.Visible = false
toastFrame.ZIndex = 12
addCorner(toastFrame, 14)
addStroke(toastFrame, 0.50, C_AMBER)
toastFrame.Parent = hudGui

local toastTitle = makeLabel(toastFrame, "Viewpoint Discovered", 13, true, C_AMBER, 13)
toastTitle.Size = UDim2.new(1, -24, 0, 18)
toastTitle.Position = UDim2.fromOffset(12, 7)

local toastSub = makeLabel(toastFrame, "Solstice River Bridge · 34m", 11, false, C_TEXT, 13)
toastSub.Size = UDim2.new(1, -24, 0, 16)
toastSub.Position = UDim2.fromOffset(12, 27)

local toastVersion = 0
local function showToast(title: string, sub: string)
	toastVersion += 1
	local myVer = toastVersion
	toastTitle.Text = title
	toastSub.Text = sub
	toastFrame.Visible = true
	toastFrame.Position = UDim2.new(0.5, 0, 0, 42)
	toastFrame.BackgroundTransparency = 0.16
	TweenService:Create(toastFrame, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 50),
	}):Play()
	task.delay(3.2, function()
		if toastVersion ~= myVer then
			return
		end
		local out = TweenService:Create(toastFrame, TweenInfo.new(0.35), { BackgroundTransparency = 1 })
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
-- 3. Minimalist Top-Right 3-Button Utility Strip (Zero AI Slop)
-- =====================================================================
local utilityBar = Instance.new("Frame")
utilityBar.Name = "UtilityStrip"
utilityBar.AnchorPoint = Vector2.new(1, 0)
utilityBar.Position = UDim2.new(1, -12, 0, 8)
utilityBar.Size = UDim2.fromOffset(132, 38)
utilityBar.BackgroundTransparency = 1
utilityBar.ZIndex = 5
utilityBar.Parent = hudGui

local uLayout = Instance.new("UIListLayout")
uLayout.FillDirection = Enum.FillDirection.Horizontal
uLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
uLayout.Padding = UDim.new(0, 7)
uLayout.SortOrder = Enum.SortOrder.LayoutOrder
uLayout.Parent = utilityBar

-- 1) Photo Mode Circular Icon Button
local photoQuickBtn = makeButton(utilityBar, "", C_GLASS, 0.30, 999, 6)
photoQuickBtn.Size = UDim2.fromOffset(38, 38)
photoQuickBtn.LayoutOrder = 1
local camBody = Instance.new("Frame")
camBody.Size = UDim2.fromOffset(18, 13)
camBody.AnchorPoint = Vector2.new(0.5, 0.5)
camBody.Position = UDim2.fromScale(0.5, 0.52)
camBody.BackgroundTransparency = 1
camBody.ZIndex = 7
addCorner(camBody, 3)
addStroke(camBody, 0.05, C_IVORY)
camBody.Parent = photoQuickBtn
local camLens = Instance.new("Frame")
camLens.Size = UDim2.fromOffset(6, 6)
camLens.AnchorPoint = Vector2.new(0.5, 0.5)
camLens.Position = UDim2.fromScale(0.5, 0.5)
camLens.BackgroundColor3 = C_IVORY
camLens.ZIndex = 7
addCorner(camLens, 99)
camLens.Parent = camBody
local camShutter = Instance.new("Frame")
camShutter.Size = UDim2.fromOffset(6, 2)
camShutter.Position = UDim2.fromOffset(2, -3)
camShutter.BackgroundColor3 = C_IVORY
camShutter.BorderSizePixel = 0
camShutter.ZIndex = 7
camShutter.Parent = camBody

-- 2) POV Switcher Circular Pill Button ("3P" / "1P")
local povBtn = makeButton(utilityBar, "3P", C_GLASS, 0.30, 999, 6)
povBtn.Size = UDim2.fromOffset(38, 38)
povBtn.TextSize = 12
povBtn.TextColor3 = C_IVORY
povBtn.LayoutOrder = 2

-- 3) Unified World Menu Circular Icon Button (3 crisp horizontal bars)
local menuBtn = makeButton(utilityBar, "", C_GLASS, 0.30, 999, 6)
menuBtn.Size = UDim2.fromOffset(38, 38)
menuBtn.LayoutOrder = 3
for bIdx, yOff in ipairs({ -5, 0, 5 }) do
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Position = UDim2.new(0.5, 0, 0.5, yOff)
	bar.Size = UDim2.fromOffset(if bIdx == 2 then 12 else 16, 2)
	bar.BackgroundColor3 = C_IVORY
	bar.BorderSizePixel = 0
	bar.ZIndex = 7
	addCorner(bar, 2)
	bar.Parent = menuBtn
end

-- =====================================================================
-- 4. Unified Frosted Glass Sheet (Seasons, Sky, Travel, Journal, Audio)
-- =====================================================================
local sheet = Instance.new("Frame")
sheet.Name = "UnifiedGlassSheet"
sheet.AnchorPoint = Vector2.new(0.5, 1)
sheet.Position = UDim2.new(0.5, 0, 1, -14)
sheet.Size = UDim2.fromOffset(380, 290)
sheet.BackgroundColor3 = C_GLASS
sheet.BackgroundTransparency = 0.12
sheet.Visible = false
sheet.ZIndex = 15
addCorner(sheet, 18)
addStroke(sheet, 0.70, C_STROKE)
sheet.Parent = hudGui

local function updateSheetGeometry()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local w = math.clamp(math.floor(vp.X - 24), 276, 432)
	local h = math.clamp(math.floor(vp.Y - 94), 220, 316)
	sheet.Size = UDim2.fromOffset(w, h)
end
updateSheetGeometry()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateSheetGeometry)
end

-- Segmented Top Tab Bar + Close Button
local tabBar = Instance.new("Frame")
tabBar.Name = "TabBar"
tabBar.Position = UDim2.fromOffset(10, 10)
tabBar.Size = UDim2.new(1, -54, 0, 34)
tabBar.BackgroundColor3 = C_GLASS_ALT
tabBar.BackgroundTransparency = 0.35
tabBar.ZIndex = 16
addCorner(tabBar, 12)
tabBar.Parent = sheet

local tabGrid = Instance.new("UIGridLayout")
tabGrid.CellSize = UDim2.new(0.2, -3, 1, -4)
tabGrid.CellPadding = UDim2.fromOffset(3, 0)
tabGrid.VerticalAlignment = Enum.VerticalAlignment.Center
tabGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabGrid.Parent = tabBar

local closeSheetBtn = makeButton(sheet, "X", C_GLASS_ALT, 0.2, 999, 18)
closeSheetBtn.Size = UDim2.fromOffset(32, 32)
closeSheetBtn.Position = UDim2.new(1, -40, 0, 11)
closeSheetBtn.TextSize = 12

-- Scrolling Body (`ZIndex = 16`, buttons inside use `ZIndex = 20` so mobile touches NEVER drop!)
local sheetBody = Instance.new("ScrollingFrame")
sheetBody.Name = "SheetBody"
sheetBody.Position = UDim2.fromOffset(10, 52)
sheetBody.Size = UDim2.new(1, -20, 1, -62)
sheetBody.BackgroundTransparency = 1
sheetBody.BorderSizePixel = 0
sheetBody.ScrollBarThickness = 3
sheetBody.ScrollBarImageColor3 = C_IVORY
sheetBody.ScrollingEnabled = true
sheetBody.CanvasSize = UDim2.fromOffset(0, 0)
sheetBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
sheetBody.ZIndex = 16
sheetBody.Parent = sheet

local tabOrder: { { id: "Seasons" | "Sky" | "Travel" | "Journal" | "Audio", label: string } } = {
	{ id = "Seasons", label = "Seasons" },
	{ id = "Sky", label = "Sky" },
	{ id = "Travel", label = "Travel" },
	{ id = "Journal", label = "Finds" },
	{ id = "Audio", label = "Audio" },
}
local tabButtons: { [string]: TextButton } = {}
local mapPlayerStatus: TextLabel? = nil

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

local updateContextPill: () -> ()
local lastRenderedTab: string? = nil

local function doFastTravel(landmarkId: string)
	sheetOpen = false
	sheet.Visible = false
	clearTabConnections()
	menuBtn.BackgroundColor3 = C_GLASS
	if updateContextPill then
		updateContextPill()
	end
	clientBus:Fire({ type = "FastTravelStart" })

	veil.BackgroundTransparency = 1
	veil.Visible = true
	welcomeBox.Visible = false
	local fadeIn = TweenService:Create(veil, TweenInfo.new(0.20), { BackgroundTransparency = 0.08 })
	fadeIn:Play()
	fadeIn.Completed:Connect(function()
		fastTravelRemote:FireServer(landmarkId)
		task.delay(0.25, function()
			local fadeOut = TweenService:Create(veil, TweenInfo.new(0.42), { BackgroundTransparency = 1 })
			fadeOut:Play()
			fadeOut.Completed:Connect(function()
				veil.Visible = false
			end)
		end)
	end)
end

local renderSheet: () -> ()

local function scheduleRender()
	if renderPending then
		return
	end
	renderPending = true
	task.defer(function()
		renderPending = false
		if sheetOpen then
			renderSheet()
		end
	end)
end

local function refreshTabStyles()
	for id, b in pairs(tabButtons) do
		local active = (activeTab == id)
		b.BackgroundColor3 = if active then C_IVORY else C_GLASS_ALT
		b.BackgroundTransparency = if active then 0.05 else 0.75
		b.TextColor3 = if active then C_INK else C_MUTED
	end
	menuBtn.BackgroundColor3 = if sheetOpen then C_AMBER else C_GLASS
	menuBtn.BackgroundTransparency = if sheetOpen then 0.25 else 0.30
end

renderSheet = function()
	clearTabConnections()
	mapPlayerStatus = nil
	for _, ch in ipairs(sheetBody:GetChildren()) do
		ch:Destroy()
	end
	if lastRenderedTab ~= activeTab then
		lastRenderedTab = activeTab
		sheetBody.CanvasPosition = Vector2.zero
	end
	refreshTabStyles()

	if activeTab == "Seasons" then
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.Parent = sheetBody

		local hdr = makeLabel(sheetBody, "Choose your world season anytime — terrain, trees, water & breeze transform live.", 11, false, C_MUTED, 18)
		hdr.Size = UDim2.new(1, 0, 0, 28)
		hdr.TextWrapped = true
		hdr.TextXAlignment = Enum.TextXAlignment.Left

		local sGrid = Instance.new("Frame")
		sGrid.BackgroundTransparency = 1
		sGrid.Size = UDim2.new(1, 0, 0, 108)
		sGrid.ZIndex = 17
		sGrid.Parent = sheetBody
		local sg = Instance.new("UIGridLayout")
		sg.CellSize = UDim2.new(0.485, 0, 0, 48)
		sg.CellPadding = UDim2.fromOffset(6, 6)
		sg.Parent = sGrid

		for _, sid in ipairs({ "Spring", "Summer", "Autumn", "Winter" }) do
			local sdef = GameConfig.Seasons[sid]
			local sel = currentProfile.preferences.season == sid
			local btn = makeButton(
				sGrid,
				sdef.label,
				if sel then C_IVORY else C_GLASS_ALT,
				if sel then 0.06 else 0.32,
				12,
				20
			)
			if sel then
				btn.TextColor3 = C_INK
			end
			local swatch = Instance.new("Frame")
			swatch.Size = UDim2.fromOffset(8, 22)
			swatch.AnchorPoint = Vector2.new(0, 0.5)
			swatch.Position = UDim2.new(0, 8, 0.5, 0)
			swatch.BackgroundColor3 = sdef.accent
			swatch.BorderSizePixel = 0
			swatch.ZIndex = 21
			addCorner(swatch, 99)
			swatch.Parent = btn

			btn.Activated:Connect(function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ season = sid })
				clientBus:Fire({ type = "SetSeason", id = sid })
				showToast("Season Updated", sdef.label)
				scheduleRender()
			end)
		end

		local autoSel = currentProfile.preferences.season == "Auto"
		local autoBtn = makeButton(
			sheetBody,
			if autoSel then "Auto Cycle: All 4 Seasons Active (Tap to Keep)" else "Enable Auto Four-Season Cycle (~3 min loop)",
			if autoSel then C_MINT else C_GLASS_ALT,
			if autoSel then 0.18 else 0.30,
			12,
			20
		)
		autoBtn.Size = UDim2.new(1, 0, 0, 40)
		if autoSel then
			autoBtn.TextColor3 = C_INK
		end
		autoBtn.Activated:Connect(function()
			clientBus:Fire({ type = "PlayUiTap" })
			local nextS = if autoSel then "Summer" else "Auto"
			updatePref({ season = nextS })
			clientBus:Fire({ type = "SetSeason", id = nextS })
			showToast("Season Mode", if nextS == "Auto" then "Cycling All 4 Seasons" else "Golden Summer")
			scheduleRender()
		end)
	elseif activeTab == "Sky" then
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.Parent = sheetBody

		local l1 = makeLabel(sheetBody, "TIME OF DAY & SKY MOOD", 10, true, C_AMBER, 18)
		l1.Size = UDim2.new(1, 0, 0, 16)
		l1.TextXAlignment = Enum.TextXAlignment.Left

		local skyGrid = Instance.new("Frame")
		skyGrid.BackgroundTransparency = 1
		skyGrid.Size = UDim2.new(1, 0, 0, 142)
		skyGrid.ZIndex = 17
		skyGrid.Parent = sheetBody
		local sg = Instance.new("UIGridLayout")
		sg.CellSize = UDim2.new(0.485, 0, 0, 42)
		sg.CellPadding = UDim2.fromOffset(6, 6)
		sg.Parent = skyGrid

		for _, pid in ipairs(GameConfig.AtmosphereOrder) do
			local pdef = GameConfig.AtmospherePresets[pid]
			local sel = currentProfile.preferences.atmosphere == pid
			local b = makeButton(
				skyGrid,
				pdef.label,
				if sel then C_IVORY else C_GLASS_ALT,
				if sel then 0.06 else 0.30,
				11,
				20
			)
			if sel then
				b.TextColor3 = C_INK
			end
			b.Activated:Connect(function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ atmosphere = pid })
				clientBus:Fire({ type = "SetAtmosphere", id = pid })
				scheduleRender()
			end)
		end

		local l2 = makeLabel(sheetBody, "WEATHER OVERLAY (Peaks snow naturally)", 10, true, C_AMBER, 18)
		l2.Size = UDim2.new(1, 0, 0, 16)
		l2.TextXAlignment = Enum.TextXAlignment.Left

		local wRow = Instance.new("Frame")
		wRow.BackgroundTransparency = 1
		wRow.Size = UDim2.new(1, 0, 0, 40)
		wRow.ZIndex = 17
		wRow.Parent = sheetBody
		local wg = Instance.new("UIGridLayout")
		wg.CellSize = UDim2.new(0.32, 0, 0, 38)
		wg.CellPadding = UDim2.fromOffset(5, 0)
		wg.Parent = wRow

		for _, wid in ipairs(GameConfig.WeatherOrder) do
			local sel = currentProfile.preferences.weather == wid
			local wb = makeButton(
				wRow,
				GameConfig.WeatherLabels[wid],
				if sel then C_MINT else C_GLASS_ALT,
				if sel then 0.16 else 0.30,
				10,
				20
			)
			wb.TextSize = 12
			if sel then
				wb.TextColor3 = C_INK
			end
			wb.Activated:Connect(function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ weather = wid })
				clientBus:Fire({ type = "SetWeather", id = wid })
				scheduleRender()
			end)
		end
	elseif activeTab == "Travel" then
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 7)
		list.Parent = sheetBody

		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil

		local hdr = makeLabel(sheetBody, "Tap Visit on any landmark to travel instantly.", 11, false, C_MUTED, 18)
		hdr.Size = UDim2.new(1, 0, 0, 18)
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		mapPlayerStatus = hdr

		for _, lm in ipairs(WorldLayout.Landmarks) do
			local found = currentProfile.discoveries[lm.id] == true
			local distM = if root then math.round((root.Position - lm.position).Magnitude) else lm.elevationMeters
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, 0, 0, 58)
			card.BackgroundColor3 = C_GLASS_ALT
			card.BackgroundTransparency = 0.28
			card.ZIndex = 17
			addCorner(card, 12)
			addStroke(card, if found then 0.55 else 0.84, if found then C_AMBER else C_STROKE)
			card.Parent = sheetBody

			local nameL = makeLabel(card, lm.name, 13, true, if found then C_AMBER else C_IVORY, 18)
			nameL.Size = UDim2.new(1, -86, 0, 20)
			nameL.Position = UDim2.fromOffset(12, 8)
			nameL.TextXAlignment = Enum.TextXAlignment.Left

			local subL = makeLabel(
				card,
				string.format("%s · %dm elev · %dm away", lm.biomeTag, lm.elevationMeters, distM),
				11,
				false,
				C_MUTED,
				18
			)
			subL.Size = UDim2.new(1, -86, 0, 16)
			subL.Position = UDim2.fromOffset(12, 30)
			subL.TextXAlignment = Enum.TextXAlignment.Left

			local goBtn = makeButton(card, "Visit", C_IVORY, 0.08, 10, 22)
			goBtn.Size = UDim2.fromOffset(64, 38)
			goBtn.Position = UDim2.new(1, -72, 0.5, -19)
			goBtn.TextColor3 = C_INK
			goBtn.Activated:Connect(function()
				clientBus:Fire({ type = "PlayUiTap" })
				doFastTravel(lm.id)
			end)
		end
	elseif activeTab == "Journal" then
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 7)
		list.Parent = sheetBody

		local discCount = 0
		for _ in pairs(currentProfile.discoveries) do
			discCount += 1
		end
		local speciesCount = 0
		for _ in pairs(currentProfile.fishLog) do
			speciesCount += 1
		end

		local tabRow = Instance.new("Frame")
		tabRow.BackgroundTransparency = 1
		tabRow.Size = UDim2.new(1, 0, 0, 36)
		tabRow.ZIndex = 17
		tabRow.Parent = sheetBody
		local tg = Instance.new("UIGridLayout")
		tg.CellSize = UDim2.new(0.485, 0, 0, 34)
		tg.CellPadding = UDim2.fromOffset(6, 0)
		tg.Parent = tabRow

		local t1 = makeButton(
			tabRow,
			string.format("Viewpoints (%d/8)", discCount),
			if activeJournalTab == "Viewpoints" then C_IVORY else C_GLASS_ALT,
			if activeJournalTab == "Viewpoints" then 0.06 else 0.35,
			10,
			22
		)
		if activeJournalTab == "Viewpoints" then
			t1.TextColor3 = C_INK
		end
		t1.Activated:Connect(function()
			activeJournalTab = "Viewpoints"
			scheduleRender()
		end)

		local t2 = makeButton(
			tabRow,
			string.format("Fish Log (%d/12)", speciesCount),
			if activeJournalTab == "Fish" then C_MINT else C_GLASS_ALT,
			if activeJournalTab == "Fish" then 0.16 else 0.35,
			10,
			22
		)
		if activeJournalTab == "Fish" then
			t2.TextColor3 = C_INK
		end
		t2.Activated:Connect(function()
			activeJournalTab = "Fish"
			scheduleRender()
		end)

		if activeJournalTab == "Viewpoints" then
			for _, lm in ipairs(WorldLayout.Landmarks) do
				local found = currentProfile.discoveries[lm.id] == true
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, 0, 0, 64)
				card.BackgroundColor3 = C_GLASS_ALT
				card.BackgroundTransparency = if found then 0.25 else 0.52
				card.ZIndex = 17
				addCorner(card, 11)
				addStroke(card, 0.82, if found then C_AMBER else C_STROKE)
				card.Parent = sheetBody

				local n = makeLabel(
					card,
					(if found then lm.name else "Undiscovered Viewpoint") .. " · " .. tostring(lm.elevationMeters) .. "m",
					12,
					true,
					if found then C_AMBER else C_MUTED,
					18
				)
				n.Size = UDim2.new(1, -76, 0, 18)
				n.Position = UDim2.fromOffset(10, 6)
				n.TextXAlignment = Enum.TextXAlignment.Left

				local desc = makeLabel(card, if found then lm.description else "Explore the valley or visit from Travel.", 10, false, C_MUTED, 18)
				desc.Size = UDim2.new(1, -76, 0, 32)
				desc.Position = UDim2.fromOffset(10, 26)
				desc.TextWrapped = true
				desc.TextXAlignment = Enum.TextXAlignment.Left
				desc.TextYAlignment = Enum.TextYAlignment.Top

				local go = makeButton(card, "Go", C_GLASS, 0.2, 9, 22)
				go.Size = UDim2.fromOffset(52, 34)
				go.Position = UDim2.new(1, -60, 0.5, -17)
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
				card.BackgroundTransparency = if rec then 0.25 else 0.55
				card.ZIndex = 17
				addCorner(card, 10)
				addStroke(card, 0.82)
				card.Parent = sheetBody

				local titleStr = if rec
					then string.format("%s (%s) · Best %.1f kg", f.name, f.rarity, rec.bestKg)
					else string.format("??? · %s · %s", f.biome, f.rarity)
				local fn = makeLabel(card, titleStr, 11, true, if rec then C_MINT else C_MUTED, 18)
				fn.Size = UDim2.new(1, -20, 0, 18)
				fn.Position = UDim2.fromOffset(10, 6)
				fn.TextXAlignment = Enum.TextXAlignment.Left

				local fnote = makeLabel(card, if rec then f.note else ("Fish around " .. f.biome .. " waters."), 10, false, C_MUTED, 18)
				fnote.Size = UDim2.new(1, -20, 0, 26)
				fnote.Position = UDim2.fromOffset(10, 25)
				fnote.TextWrapped = true
				fnote.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
	elseif activeTab == "Audio" then
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.Parent = sheetBody

		local glbl = makeLabel(sheetBody, "RENDER QUALITY PRESET", 10, true, C_AMBER, 18)
		glbl.Size = UDim2.new(1, 0, 0, 16)
		glbl.TextXAlignment = Enum.TextXAlignment.Left

		local gRow = Instance.new("Frame")
		gRow.BackgroundTransparency = 1
		gRow.Size = UDim2.new(1, 0, 0, 38)
		gRow.ZIndex = 17
		gRow.Parent = sheetBody
		local gLayout = Instance.new("UIGridLayout")
		gLayout.CellSize = UDim2.new(0.32, 0, 0, 36)
		gLayout.CellPadding = UDim2.fromOffset(5, 0)
		gLayout.Parent = gRow

		for _, tierId in ipairs(GameConfig.GraphicsOrder) do
			local tier = GameConfig.GraphicsTiers[tierId]
			local sel = currentProfile.preferences.graphics == tierId
			local gb = makeButton(
				gRow,
				tier.label,
				if sel then C_IVORY else C_GLASS_ALT,
				if sel then 0.06 else 0.35,
				10,
				22
			)
			gb.TextSize = 11
			if sel then
				gb.TextColor3 = C_INK
			end
			gb.Activated:Connect(function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ graphics = tierId })
				clientBus:Fire({ type = "SetGraphics", id = tierId })
				scheduleRender()
			end)
		end

		local albl = makeLabel(sheetBody, "AMBIENT AUDIO MIXER", 10, true, C_AMBER, 18)
		albl.Size = UDim2.new(1, 0, 0, 16)
		albl.TextXAlignment = Enum.TextXAlignment.Left

		for _, ch in ipairs(GameConfig.AudioChannels) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 32)
			row.BackgroundTransparency = 1
			row.ZIndex = 17
			row.Parent = sheetBody

			local nameL = makeLabel(row, ch.label, 12, false, C_TEXT, 18)
			nameL.Size = UDim2.new(0.42, 0, 1, 0)
			nameL.TextXAlignment = Enum.TextXAlignment.Left

			local val = (currentProfile.preferences.audio :: any)[ch.id] or ch.defaultVol
			local track = Instance.new("TextButton")
			track.AutoButtonColor = false
			track.Active = true
			track.Text = ""
			track.AnchorPoint = Vector2.new(0, 0.5)
			track.Position = UDim2.new(0.44, 0, 0.5, 0)
			track.Size = UDim2.new(0.54, 0, 0, 20)
			track.BackgroundColor3 = C_GLASS_ALT
			track.ZIndex = 22
			addCorner(track, 99)
			addStroke(track, 0.72)
			track.Parent = row

			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(math.clamp(val, 0.04, 1), 1)
			fill.BackgroundColor3 = C_MINT
			fill.BorderSizePixel = 0
			fill.ZIndex = 23
			addCorner(fill, 99)
			fill.Parent = track

			local dragging = false
			local function applyX(px: number)
				local rel = math.clamp((px - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
				rel = math.floor(rel * 20 + 0.5) / 20
				fill.Size = UDim2.fromScale(math.max(0.04, rel), 1)
				updatePref({ audio = { [ch.id] = rel } })
				clientBus:Fire({ type = "SetAudioChannel", channel = ch.id, value = rel })
			end

			table.insert(tabConnections, track.InputBegan:Connect(function(inp: InputObject)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = true
					applyX(inp.Position.X)
				end
			end))
			table.insert(tabConnections, UserInputService.InputChanged:Connect(function(inp: InputObject)
				if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
					applyX(inp.Position.X)
				end
			end))
			table.insert(tabConnections, UserInputService.InputEnded:Connect(function(inp: InputObject)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = false
				end
			end))
		end

		local muteBtn = makeButton(
			sheetBody,
			if currentProfile.preferences.audioMuted then "Unmute All Sound" else "Mute All Sound",
			if currentProfile.preferences.audioMuted then C_AMBER else C_GLASS_ALT,
			0.22,
			11,
			22
		)
		muteBtn.Size = UDim2.new(1, 0, 0, 38)
		if currentProfile.preferences.audioMuted then
			muteBtn.TextColor3 = C_INK
		end
		muteBtn.Activated:Connect(function()
			local nextMute = not currentProfile.preferences.audioMuted
			updatePref({ audioMuted = nextMute })
			clientBus:Fire({ type = "SetAudioMuted", muted = nextMute })
			scheduleRender()
		end)
	end
end

for idx, tdef in ipairs(tabOrder) do
	local tb = makeButton(tabBar, tdef.label, C_GLASS_ALT, 0.75, 9, 17)
	tb.TextSize = 11
	tb.LayoutOrder = idx
	tabButtons[tdef.id] = tb
	tb.Activated:Connect(function()
		clientBus:Fire({ type = "PlayUiTap" })
		activeTab = tdef.id
		scheduleRender()
	end)
end

menuBtn.Activated:Connect(function()
	clientBus:Fire({ type = "PlayUiTap" })
	sheetOpen = not sheetOpen
	sheet.Visible = sheetOpen
	if sheetOpen then
		renderSheet()
	else
		clearTabConnections()
		refreshTabStyles()
	end
	updateContextPill()
end)

closeSheetBtn.Activated:Connect(function()
	clientBus:Fire({ type = "PlayUiTap" })
	sheetOpen = false
	sheet.Visible = false
	clearTabConnections()
	refreshTabStyles()
	updateContextPill()
end)

povBtn.Activated:Connect(function()
	clientBus:Fire({ type = "PlayUiTap" })
	clientBus:Fire({ type = "ToggleCameraView" })
end)

photoQuickBtn.Activated:Connect(function()
	clientBus:Fire({ type = "PlayUiTap" })
	sheetOpen = false
	sheet.Visible = false
	clearTabConnections()
	refreshTabStyles()
	clientBus:Fire({ type = "EnterPhotoMode" })
end)

-- =====================================================================
-- 5. Bottom-Center Context Action Pill (Never overlaps Thumbstick or Jump)
-- =====================================================================
local contextPill = makeButton(hudGui, "Action", C_IVORY, 0.08, 999, 12)
contextPill.Name = "ContextActionPill"
contextPill.AnchorPoint = Vector2.new(0.5, 1)
contextPill.Position = UDim2.new(0.5, 0, 1, -18)
contextPill.Size = UDim2.fromOffset(152, 42)
contextPill.TextSize = 13
contextPill.TextColor3 = C_INK
contextPill.Visible = false

local resolvedContext = "None"
updateContextPill = function()
	if photoMode or sheetOpen then
		contextPill.Visible = false
		return
	end
	if fishingCtx == "Bite" then
		resolvedContext = "FishBite"
		contextPill.Text = "Reel In!"
		contextPill.BackgroundColor3 = C_MINT
		contextPill.TextColor3 = C_INK
		contextPill.Visible = true
	elseif fishingCtx == "Waiting" then
		resolvedContext = "FishWait"
		contextPill.Text = "Cancel Cast"
		contextPill.BackgroundColor3 = C_GLASS
		contextPill.TextColor3 = C_TEXT
		contextPill.Visible = true
	elseif traversalCtx == "Gliding" then
		resolvedContext = "Gliding"
		contextPill.Text = "Stow Glider"
		contextPill.BackgroundColor3 = C_GLASS
		contextPill.TextColor3 = C_TEXT
		contextPill.Visible = true
	elseif traversalCtx == "Kayak" then
		resolvedContext = "Kayak"
		contextPill.Text = "Exit Kayak"
		contextPill.BackgroundColor3 = C_GLASS
		contextPill.TextColor3 = C_TEXT
		contextPill.Visible = true
	elseif traversalCtx == "Sitting" then
		resolvedContext = "Sitting"
		contextPill.Text = "Stand Up"
		contextPill.BackgroundColor3 = C_GLASS
		contextPill.TextColor3 = C_TEXT
		contextPill.Visible = true
	elseif traversalCtx == "CanGlide" then
		resolvedContext = "CanGlide"
		contextPill.Text = "Deploy Glider"
		contextPill.BackgroundColor3 = C_AMBER
		contextPill.TextColor3 = C_INK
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
-- 6. Studio Photo Mode Capsule & Pure 0-UI Tap-to-Restore Layer
-- =====================================================================
local photoBar = Instance.new("Frame")
photoBar.Name = "PhotoBar"
photoBar.AnchorPoint = Vector2.new(0.5, 1)
photoBar.Position = UDim2.new(0.5, 0, 1, -12)
photoBar.Size = UDim2.fromOffset(344, 128)
photoBar.BackgroundColor3 = C_GLASS
photoBar.BackgroundTransparency = 0.16
photoBar.Visible = false
photoBar.ZIndex = 18
addCorner(photoBar, 18)
addStroke(photoBar, 0.72)
photoBar.Parent = hudGui

local fovLbl = makeLabel(photoBar, "FOV 64°", 11, true, C_TEXT, 19)
fovLbl.Size = UDim2.fromOffset(66, 26)
fovLbl.Position = UDim2.fromOffset(50, 10)
local fovDown = makeButton(photoBar, "-", C_GLASS_ALT, 0.2, 8, 22)
fovDown.Size = UDim2.fromOffset(32, 26)
fovDown.Position = UDim2.fromOffset(12, 10)
local fovUp = makeButton(photoBar, "+", C_GLASS_ALT, 0.2, 8, 22)
fovUp.Size = UDim2.fromOffset(32, 26)
fovUp.Position = UDim2.fromOffset(120, 10)

local blurLbl = makeLabel(photoBar, "Blur 25%", 11, true, C_TEXT, 19)
blurLbl.Size = UDim2.fromOffset(72, 26)
blurLbl.Position = UDim2.fromOffset(214, 10)
local blurDown = makeButton(photoBar, "-", C_GLASS_ALT, 0.2, 8, 22)
blurDown.Size = UDim2.fromOffset(32, 26)
blurDown.Position = UDim2.fromOffset(178, 10)
local blurUp = makeButton(photoBar, "+", C_GLASS_ALT, 0.2, 8, 22)
blurUp.Size = UDim2.fromOffset(32, 26)
blurUp.Position = UDim2.fromOffset(296, 10)

local filterRow = Instance.new("Frame")
filterRow.BackgroundTransparency = 1
filterRow.Position = UDim2.fromOffset(12, 44)
filterRow.Size = UDim2.new(1, -24, 0, 30)
filterRow.ZIndex = 19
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
		fb.BackgroundColor3 = if sel then C_IVORY else C_GLASS_ALT
		fb.TextColor3 = if sel then C_INK else C_TEXT
	end
end

for _, fdef in ipairs(GameConfig.PhotoFilters) do
	local fb = makeButton(filterRow, fdef.label, C_GLASS_ALT, 0.28, 8, 22)
	fb.TextSize = 11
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

local skyCycleBtn = makeButton(photoBar, "Sky", C_GLASS_ALT, 0.2, 10, 22)
skyCycleBtn.Size = UDim2.fromOffset(60, 34)
skyCycleBtn.Position = UDim2.fromOffset(12, 84)
skyCycleBtn.TextSize = 11

local seasonCycleBtn = makeButton(photoBar, "Season", C_GLASS_ALT, 0.2, 10, 22)
seasonCycleBtn.Size = UDim2.fromOffset(66, 34)
seasonCycleBtn.Position = UDim2.fromOffset(78, 84)
seasonCycleBtn.TextSize = 11

local shutterBtn = makeButton(photoBar, "Snap", C_MINT, 0.18, 10, 22)
shutterBtn.Size = UDim2.fromOffset(58, 34)
shutterBtn.Position = UDim2.fromOffset(150, 84)
shutterBtn.TextColor3 = C_INK
shutterBtn.TextSize = 11

local hideBarBtn = makeButton(photoBar, "Hide", C_GLASS_ALT, 0.2, 10, 22)
hideBarBtn.Size = UDim2.fromOffset(58, 34)
hideBarBtn.Position = UDim2.fromOffset(214, 84)
hideBarBtn.TextSize = 11

local exitPhotoBtn = makeButton(photoBar, "Done", C_IVORY, 0.08, 10, 22)
exitPhotoBtn.Size = UDim2.fromOffset(54, 34)
exitPhotoBtn.Position = UDim2.fromOffset(278, 84)
exitPhotoBtn.TextColor3 = C_INK
exitPhotoBtn.TextSize = 12

local restoreCatcher = Instance.new("TextButton")
restoreCatcher.Name = "PhotoRestoreCatcher"
restoreCatcher.Size = UDim2.fromScale(1, 1)
restoreCatcher.BackgroundTransparency = 1
restoreCatcher.Text = ""
restoreCatcher.Visible = false
restoreCatcher.ZIndex = 20
restoreCatcher.Parent = hudGui

local hideHint = makeLabel(restoreCatcher, "HUD Hidden · Tap anywhere to show camera bar", 12, false, C_IVORY, 21)
hideHint.AnchorPoint = Vector2.new(0.5, 1)
hideHint.Position = UDim2.new(0.5, 0, 1, -18)
hideHint.Size = UDim2.fromOffset(320, 24)

skyCycleBtn.Activated:Connect(function()
	local cur = currentProfile.preferences.atmosphere
	local idx = table.find(GameConfig.AtmosphereOrder, cur) or 1
	local nextId = GameConfig.AtmosphereOrder[(idx % #GameConfig.AtmosphereOrder) + 1]
	updatePref({ atmosphere = nextId })
	clientBus:Fire({ type = "SetAtmosphere", id = nextId })
	showToast("Atmosphere", GameConfig.AtmospherePresets[nextId].label)
end)

seasonCycleBtn.Activated:Connect(function()
	local cur = currentProfile.preferences.season or "Summer"
	local sList = { "Spring", "Summer", "Autumn", "Winter" }
	local idx = table.find(sList, cur) or 1
	local nextId = sList[(idx % #sList) + 1]
	updatePref({ season = nextId })
	clientBus:Fire({ type = "SetSeason", id = nextId })
	showToast("Season", GameConfig.Seasons[nextId].label)
end)

shutterBtn.Activated:Connect(function()
	clientBus:Fire({ type = "PlayShutter" })
	veil.BackgroundColor3 = Color3.new(1, 1, 1)
	veil.BackgroundTransparency = 0.28
	veil.Visible = true
	welcomeBox.Visible = false
	local flash = TweenService:Create(veil, TweenInfo.new(0.26), { BackgroundTransparency = 1 })
	flash:Play()
	flash.Completed:Connect(function()
		veil.Visible = false
		veil.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
	end)
end)

hideBarBtn.Activated:Connect(function()
	photoBarHidden = true
	photoBar.Visible = false
	restoreCatcher.Visible = true
	hideHint.TextTransparency = 0
	task.delay(1.6, function()
		if photoBarHidden then
			TweenService:Create(hideHint, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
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
-- 7. Signal Listeners & Live Biome / Season Header Loop
-- =====================================================================
dataSyncRemote.OnClientEvent:Connect(function(profile: any)
	if type(profile) == "table" then
		currentProfile = profile
		if sheetOpen then
			scheduleRender()
		end
	end
end)

clientBus.Event:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "CameraViewChanged" and (msg.mode == "Third" or msg.mode == "First") then
		cameraView = msg.mode
		povBtn.Text = if cameraView == "Third" then "3P" else "1P"
	elseif msg.type == "SeasonDisplayChanged" and type(msg.label) == "string" then
		currentSeasonLabel = msg.label
	elseif msg.type == "PhotoModeState" then
		photoMode = msg.active == true
		if type(msg.fov) == "number" then
			photoFOV = msg.fov
		end
		photoBarHidden = false
		restoreCatcher.Visible = false
		biomePill.Visible = not photoMode
		utilityBar.Visible = not photoMode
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
		biomePill.BackgroundTransparency = 0.28
		biomeText.TextTransparency = 0
		biomeStroke.Transparency = 0.80
	else
		local idleSec = os.clock() - lastBiomeChangeTime
		if idleSec > 5.0 and not sheetOpen then
			biomePill.BackgroundTransparency = 0.62
			biomeText.TextTransparency = 0.35
			biomeStroke.Transparency = 0.90
		end
	end
	biomeText.Text = string.format("%s · %dm · %s", bName, elev, currentSeasonLabel)
end)
