--!strict
-- GlassHUD.client.luau
-- Warm Storybook-Cozy Nunito HUD (aligned with DESIGN.md):
-- - Warm cream surfaces, sunset amber/coral & sage/teal accents, espresso ink (no pure black/white)
-- - ZIndexBehavior = Sibling + non-blocking sibling drop shadows + button ZIndex >= scrolling container
-- - Smooth TweenService curves (0.96 press / 1.04 hover, Back.Out sheet slide, cross-fade tabs, float toasts)
-- - Soft tap & menu open/close audio feedback + centralized IconCatalog icon slots

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))
local TerrainMath = require(Modules:WaitForChild("TerrainMath"))
local FishCatalog = require(Modules:WaitForChild("FishCatalog"))
local RewardCatalog = require(Modules:WaitForChild("RewardCatalog"))
local IconCatalog = require(Modules:WaitForChild("IconCatalog"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))

local Remotes = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "Remotes", 15) :: Folder
local dataSyncRemote = Remotes:WaitForChild("DataSync") :: RemoteEvent
local prefRemote = Remotes:WaitForChild("PreferenceUpdate") :: RemoteEvent
local fastTravelRemote = Remotes:WaitForChild("FastTravelRequest") :: RemoteEvent
local toastRemote = Remotes:WaitForChild("WorldToast") :: RemoteEvent
local progressionRemote = Remotes:WaitForChild("ProgressionAction") :: RemoteEvent
local clientBus = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "ClientBus", 15) :: BindableEvent

InteractionRegistry.RegisterClientRemote(dataSyncRemote, "GlassHUD")
InteractionRegistry.RegisterClientRemote(prefRemote, "GlassHUD")
InteractionRegistry.RegisterClientRemote(fastTravelRemote, "GlassHUD")
InteractionRegistry.RegisterClientRemote(toastRemote, "GlassHUD")
InteractionRegistry.RegisterClientRemote(progressionRemote, "GlassHUD")

-- DESIGN.md Warm Storybook Palette (zero pure black, zero pure white)
local PALETTE = {
	CREAM = Color3.fromRGB(250, 244, 232),
	CREAM_SOFT = Color3.fromRGB(242, 233, 216),
	CARD = Color3.fromRGB(253, 249, 241),
	BORDER = Color3.fromRGB(214, 195, 168),
	AMBER = Color3.fromRGB(238, 166, 86),
	CORAL = Color3.fromRGB(228, 126, 102),
	SAGE = Color3.fromRGB(134, 174, 142),
	TEAL = Color3.fromRGB(98, 162, 164),
	MINT = Color3.fromRGB(122, 192, 156),
	INK = Color3.fromRGB(66, 48, 38),
	MUTED = Color3.fromRGB(130, 108, 92),
	CREAM_TEXT = Color3.fromRGB(252, 247, 238),
	SHADOW = Color3.fromRGB(78, 56, 40),
	WARM_WHITE = Color3.fromRGB(252, 246, 234),
	TRAVEL_VEIL = Color3.fromRGB(58, 44, 34),
	GRAD_TOP = Color3.fromRGB(252, 250, 245),
	GRAD_BOT = Color3.fromRGB(238, 229, 214),
}

local currentProfile = {
	schemaVersion = 2,
	coins = 0,
	discoveries = {} :: { [string]: boolean },
	fishLog = {} :: { [string]: { count: number, bestKg: number } },
	totalCatches = 0,
	postcards = {} :: { [string]: boolean },
	unlocks = {
		CedarClassic = true,
		WarmCedar = true,
	} :: { [string]: boolean },
	cabinDecor = {} :: { [string]: boolean },
	equipped = {
		holdable = "",
		rod = "CedarClassic",
		kayak = "WarmCedar",
	},
	firstActivities = {} :: { [string]: boolean },
	dailyDay = 0,
	dailyCompleted = {} :: { [string]: boolean },
	auroraUnlocked = false,
	auroraPreview = false,
	seenFirstHint = true,
	preferences = {
		atmosphere = "GoldenSunset",
		season = "Summer",
		weather = "Clear",
		graphics = "HDBalanced",
		audioMuted = false,
		musicMuted = false,
		audio = {
			Ocean = 0.75,
			River = 0.75,
			Wind = 0.65,
			Campfire = 0.80,
			Chimes = 0.60,
			Music = 0.18,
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
local activeJournalTab: "Overview" | "Viewpoints" | "Fish" | "Postcards" | "CozyKit" = "Overview"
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

local function applyNunito(inst: Instance, weight: Enum.FontWeight?)
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		inst.Font = Enum.Font.Nunito
		pcall(function()
			(inst :: any).FontFace = Font.new("rbxasset://fonts/families/Nunito.json", weight or Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
		end)
	end
end

local function addCorner(inst: Instance, rad: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, rad)
	c.Parent = inst
	return c
end

local function addStroke(inst: Instance, trans: number?, col: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = col or PALETTE.BORDER
	s.Transparency = trans or 0.34
	s.Thickness = thickness or 1.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function addWarmGradient(inst: Instance, topCol: Color3?, botCol: Color3?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(topCol or PALETTE.GRAD_TOP, botCol or PALETTE.GRAD_BOT)
	g.Rotation = 90
	g.Parent = inst
	return g
end

local function attachSiblingShadow(
	container: Instance,
	target: GuiObject,
	radius: number,
	extraPx: number,
	yOffsetPx: number,
	trans: number
): Frame
	local sh = Instance.new("Frame")
	sh.Name = target.Name .. "_Shadow"
	sh.AnchorPoint = target.AnchorPoint
	sh.BackgroundColor3 = PALETTE.SHADOW
	sh.BackgroundTransparency = trans
	sh.BorderSizePixel = 0
	sh.Active = false
	sh.ZIndex = math.max(1, target.ZIndex - 1)
	addCorner(sh, radius)
	local targetConstraint = target:FindFirstChildOfClass("UISizeConstraint")
	if targetConstraint then
		local sc = Instance.new("UISizeConstraint")
		sc.MinSize = targetConstraint.MinSize + Vector2.new(extraPx, extraPx)
		sc.MaxSize = targetConstraint.MaxSize + Vector2.new(extraPx, extraPx)
		sc.Parent = sh
	end
	local xOff = if target.AnchorPoint.X == 0 then -math.floor(extraPx * 0.5) else 0
	local function sync()
		sh.Visible = target.Visible
		sh.Size = target.Size + UDim2.fromOffset(extraPx, extraPx)
		sh.Position = target.Position + UDim2.fromOffset(xOff, yOffsetPx)
	end
	sync()
	target:GetPropertyChangedSignal("Visible"):Connect(sync)
	target:GetPropertyChangedSignal("Size"):Connect(sync)
	target:GetPropertyChangedSignal("Position"):Connect(sync)
	sh.Parent = container
	return sh
end

local function attachButtonMotion(btn: TextButton)
	local scale = Instance.new("UIScale")
	scale.Name = "MotionScale"
	scale.Scale = 1.0
	scale.Parent = btn

	local isHovering = false
	local function tweenScale(goal: number, sec: number)
		if InteractionRegistry.TestMode then
			scale.Scale = 1.0
			return
		end
		TweenService:Create(scale, TweenInfo.new(sec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Scale = goal,
		}):Play()
	end

	btn.MouseEnter:Connect(function()
		if UserInputService.TouchEnabled then
			return
		end
		isHovering = true
		tweenScale(1.04, 0.14)
	end)
	btn.MouseLeave:Connect(function()
		if UserInputService.TouchEnabled then
			isHovering = false
			return
		end
		isHovering = false
		tweenScale(1.0, 0.16)
	end)
	btn.MouseButton1Down:Connect(function()
		tweenScale(0.96, 0.09)
	end)
	btn.MouseButton1Up:Connect(function()
		tweenScale(if isHovering and not UserInputService.TouchEnabled then 1.04 else 1.0, 0.14)
	end)
	btn.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			tweenScale(if isHovering and not UserInputService.TouchEnabled then 1.04 else 1.0, 0.14)
		end
	end)
end

local function makeLabel(
	parent: Instance,
	text: string,
	sizePx: number,
	bold: boolean,
	color: Color3?,
	z: number?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Active = false
	applyNunito(lbl, if bold then Enum.FontWeight.Bold else Enum.FontWeight.Medium)
	lbl.Text = text
	lbl.TextSize = sizePx
	lbl.TextColor3 = color or PALETTE.INK
	lbl.ZIndex = z or 4
	lbl.Parent = parent
	return lbl
end

local function makeButton(
	parent: Instance,
	text: string,
	bg: Color3,
	bgTrans: number,
	rad: number,
	z: number?
): TextButton
	local btn = Instance.new("TextButton")
	btn.AutoButtonColor = false
	btn.Active = true
	btn.Selectable = true
	pcall(function()
		(btn :: any).Interactable = true
	end)
	btn.BackgroundColor3 = bg
	btn.BackgroundTransparency = bgTrans
	applyNunito(btn, Enum.FontWeight.Bold)
	btn.Text = text
	btn.TextSize = 13
	btn.TextColor3 = PALETTE.INK
	btn.ZIndex = z or 10
	addCorner(btn, rad)
	addStroke(btn, 0.36, PALETTE.BORDER, 1.0)
	addWarmGradient(btn)
	attachButtonMotion(btn)
	btn.Parent = parent
	return btn
end

local function bindButton(
	id: string,
	btn: TextButton,
	category: string,
	tab: string?,
	subTab: string?,
	fn: () -> ()
)
	btn.Name = id
	btn.Activated:Connect(fn)
	InteractionRegistry.RegisterHandler(id, btn, fn, category, tab, subTab)
end

-- =====================================================================
-- 1. Warm Cream Arrival & Fast-Travel Transition Veil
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
veil.BackgroundColor3 = PALETTE.WARM_WHITE
veil.BackgroundTransparency = 0
veil.Active = false
veil.ZIndex = 10
veil.Parent = arrivalGui

local welcomeBox = Instance.new("Frame")
welcomeBox.Name = "WelcomeBox"
welcomeBox.AnchorPoint = Vector2.new(0.5, 0.5)
welcomeBox.Position = UDim2.fromScale(0.5, 0.5)
welcomeBox.Size = UDim2.fromOffset(304, 128)
welcomeBox.BackgroundColor3 = PALETTE.CREAM
welcomeBox.BackgroundTransparency = 0.04
welcomeBox.Active = false
welcomeBox.ZIndex = 12
addCorner(welcomeBox, 18)
addStroke(welcomeBox, 0.25, PALETTE.AMBER, 1.5)
addWarmGradient(welcomeBox)
welcomeBox.Parent = veil
local welcomeShadow = attachSiblingShadow(veil, welcomeBox, 20, 10, 4, 0.85)

local welcomeSparkle = IconCatalog.AttachIcon(welcomeBox, "Sparkle", 16, PALETTE.AMBER, 13, Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0, 18))
local wTitle = makeLabel(welcomeBox, "Solstice Fjord", 22, true, PALETTE.INK, 13)
wTitle.Size = UDim2.new(1, -24, 0, 28)
wTitle.Position = UDim2.fromOffset(12, 30)

local wSub = makeLabel(welcomeBox, "Coastal Bay · River Bridge · Four Seasons", 12, false, PALETTE.CORAL, 13)
wSub.Size = UDim2.new(1, -24, 0, 18)
wSub.Position = UDim2.fromOffset(12, 62)

local wStatus = makeLabel(welcomeBox, "Preparing scenic valley...", 11, false, PALETTE.MUTED, 13)
wStatus.Size = UDim2.new(1, -24, 0, 16)
wStatus.Position = UDim2.fromOffset(12, 88)

task.spawn(function()
	local started = os.clock()
	while Workspace:GetAttribute("WorldReady") ~= true and os.clock() - started < 6.0 do
		task.wait(0.15)
	end
	wStatus.Text = "Welcome to the bridge overlook · v3.0"
	task.wait(0.25)
	clientBus:Fire({ type = "StartArrivalGlide" })
	TweenService:Create(welcomeShadow, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	TweenService:Create(welcomeBox, TweenInfo.new(0.70, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	for _, ch in ipairs(welcomeBox:GetChildren()) do
		if ch:IsA("TextLabel") then
			TweenService:Create(ch, TweenInfo.new(0.60), { TextTransparency = 1 }):Play()
		elseif ch:IsA("UIStroke") then
			TweenService:Create(ch, TweenInfo.new(0.60), { Transparency = 1 }):Play()
		end
	end
	for _, d in ipairs(welcomeSparkle:GetDescendants()) do
		if d:IsA("Frame") then
			TweenService:Create(d, TweenInfo.new(0.50), { BackgroundTransparency = 1 }):Play()
		end
	end
	local fade = TweenService:Create(veil, TweenInfo.new(1.45, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	})
	fade:Play()
	fade.Completed:Connect(function()
		welcomeBox.Visible = false
		veil.Visible = false
	end)
end)

-- =====================================================================
-- 2. Main Warm Cozy HUD (Sibling ZIndex + CoreUISafeInsets)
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

-- Top-Left Location Pill (Readable on bright sunset & starry night)
local biomePill = Instance.new("Frame")
biomePill.Name = "BiomePill"
biomePill.AnchorPoint = Vector2.new(0, 0)
biomePill.Position = UDim2.fromOffset(12, 8)
biomePill.Size = UDim2.new(1, -168, 0, 36)
biomePill.BackgroundColor3 = PALETTE.CREAM
biomePill.BackgroundTransparency = 0.10
biomePill.Active = false
biomePill.ZIndex = 3
addCorner(biomePill, 999)
local biomeStroke = addStroke(biomePill, 0.28, PALETTE.BORDER, 1.3)
addWarmGradient(biomePill)
local biomeSizeConstraint = Instance.new("UISizeConstraint")
biomeSizeConstraint.MinSize = Vector2.new(124, 36)
biomeSizeConstraint.MaxSize = Vector2.new(256, 36)
biomeSizeConstraint.Parent = biomePill
biomePill.Parent = hudGui
attachSiblingShadow(hudGui, biomePill, 999, 6, 3, 0.84)

IconCatalog.AttachIcon(biomePill, "LocationPin", 14, PALETTE.CORAL, 4, Vector2.new(0, 0.5), UDim2.new(0, 11, 0.5, 0))

local biomeText = makeLabel(biomePill, "Solstice River Bridge · 34m · Summer", 12, true, PALETTE.INK, 4)
biomeText.Size = UDim2.new(1, -38, 1, 0)
biomeText.Position = UDim2.fromOffset(29, 0)
biomeText.TextXAlignment = Enum.TextXAlignment.Left
biomeText.TextTruncate = Enum.TextTruncate.AtEnd

-- Top-Center Cozy Floating Toast Banner
local toastFrame = Instance.new("Frame")
toastFrame.Name = "ToastBanner"
toastFrame.AnchorPoint = Vector2.new(0.5, 0)
toastFrame.Position = UDim2.new(0.5, 0, 0, 54)
toastFrame.Size = UDim2.fromOffset(294, 56)
toastFrame.BackgroundColor3 = PALETTE.CREAM
toastFrame.BackgroundTransparency = 0.05
toastFrame.Active = false
toastFrame.Visible = false
toastFrame.ZIndex = 12
addCorner(toastFrame, 18)
addStroke(toastFrame, 0.20, PALETTE.AMBER, 1.5)
addWarmGradient(toastFrame)
toastFrame.Parent = hudGui
local toastShadow = attachSiblingShadow(hudGui, toastFrame, 20, 8, 4, 0.84)

local toastAccent = Instance.new("Frame")
toastAccent.Size = UDim2.fromOffset(4, 32)
toastAccent.AnchorPoint = Vector2.new(0, 0.5)
toastAccent.Position = UDim2.new(0, 10, 0.5, 0)
toastAccent.BackgroundColor3 = PALETTE.AMBER
toastAccent.BorderSizePixel = 0
toastAccent.Active = false
toastAccent.ZIndex = 13
addCorner(toastAccent, 99)
toastAccent.Parent = toastFrame

IconCatalog.AttachIcon(toastFrame, "Sparkle", 16, PALETTE.CORAL, 13, Vector2.new(0, 0.5), UDim2.new(0, 22, 0.5, 0))

local toastTitle = makeLabel(toastFrame, "Viewpoint Discovered", 13, true, PALETTE.CORAL, 13)
toastTitle.Size = UDim2.new(1, -54, 0, 18)
toastTitle.Position = UDim2.fromOffset(44, 9)
toastTitle.TextXAlignment = Enum.TextXAlignment.Left
toastTitle.TextTruncate = Enum.TextTruncate.AtEnd

local toastSub = makeLabel(toastFrame, "Solstice River Bridge · 34m", 11, false, PALETTE.INK, 13)
toastSub.Size = UDim2.new(1, -54, 0, 16)
toastSub.Position = UDim2.fromOffset(44, 29)
toastSub.TextXAlignment = Enum.TextXAlignment.Left
toastSub.TextTruncate = Enum.TextTruncate.AtEnd

local toastVersion = 0
local function showToast(title: string, sub: string)
	if InteractionRegistry.TestMode then
		return
	end
	toastVersion += 1
	local myVer = toastVersion
	toastTitle.Text = title
	toastSub.Text = sub
	toastFrame.Visible = true
	toastFrame.Position = UDim2.new(0.5, 0, 0, 66)
	toastFrame.BackgroundTransparency = 0.05
	toastShadow.BackgroundTransparency = 0.84
	TweenService:Create(toastFrame, TweenInfo.new(0.28, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 54),
	}):Play()
	task.delay(3.2, function()
		if toastVersion ~= myVer then
			return
		end
		TweenService:Create(toastShadow, TweenInfo.new(0.36, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
		local out = TweenService:Create(toastFrame, TweenInfo.new(0.36, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		})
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
-- 3. Minimalist Top-Right 3-Button Cozy Strip (Touch-Safe Spacing)
-- =====================================================================
local utilityBar = Instance.new("Frame")
utilityBar.Name = "UtilityStrip"
utilityBar.AnchorPoint = Vector2.new(1, 0)
utilityBar.Position = UDim2.new(1, -12, 0, 8)
utilityBar.Size = UDim2.fromOffset(136, 40)
utilityBar.BackgroundTransparency = 1
utilityBar.Active = false
utilityBar.ZIndex = 5
utilityBar.Parent = hudGui

local uLayout = Instance.new("UIListLayout")
uLayout.FillDirection = Enum.FillDirection.Horizontal
uLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
uLayout.Padding = UDim.new(0, 8)
uLayout.SortOrder = Enum.SortOrder.LayoutOrder
uLayout.Parent = utilityBar

-- 1) Photo Mode Circular Icon Button
local photoQuickBtn = makeButton(utilityBar, "", PALETTE.CARD, 0.06, 999, 6)
photoQuickBtn.Size = UDim2.fromOffset(40, 40)
photoQuickBtn.LayoutOrder = 1
IconCatalog.AttachIcon(photoQuickBtn, "Camera", 19, PALETTE.INK, 7)

-- 2) POV Switcher Circular Pill Button ("3P" / "1P")
local povBtn = makeButton(utilityBar, "3P", PALETTE.CARD, 0.06, 999, 6)
povBtn.Size = UDim2.fromOffset(40, 40)
povBtn.TextSize = 12
povBtn.TextColor3 = PALETTE.INK
povBtn.LayoutOrder = 2

-- 3) Unified World Menu Circular Icon Button
local menuBtn = makeButton(utilityBar, "", PALETTE.CARD, 0.06, 999, 6)
menuBtn.Size = UDim2.fromOffset(40, 40)
menuBtn.LayoutOrder = 3
IconCatalog.AttachIcon(menuBtn, "Menu", 18, PALETTE.INK, 7)

-- =====================================================================
-- 4. Warm Storybook Bottom Sheet (Seasons, Sky, Travel, Finds, Audio)
-- =====================================================================
local sheet = Instance.new("Frame")
sheet.Name = "UnifiedGlassSheet"
sheet.AnchorPoint = Vector2.new(0.5, 1)
sheet.Position = UDim2.new(0.5, 0, 1, -14)
sheet.Size = UDim2.fromOffset(392, 304)
sheet.BackgroundColor3 = PALETTE.CREAM
sheet.BackgroundTransparency = 0.04
sheet.Active = true
sheet.Visible = false
sheet.ZIndex = 15
addCorner(sheet, 24)
addStroke(sheet, 0.24, PALETTE.BORDER, 1.5)
addWarmGradient(sheet)
sheet.Parent = hudGui
attachSiblingShadow(hudGui, sheet, 26, 12, 5, 0.84)

local sheetScale = Instance.new("UIScale")
sheetScale.Name = "SheetAnimScale"
sheetScale.Scale = 1.0
sheetScale.Parent = sheet

local photoBarScale: UIScale? = nil
local photoShadowScale: UIScale? = nil
local viewportConn: RBXScriptConnection? = nil

local function updateSheetGeometry()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local w = math.clamp(math.floor(vp.X - 24), 280, 444)
	local h = math.clamp(math.floor(vp.Y - 92), 232, 328)
	sheet.Size = UDim2.fromOffset(w, h)
	local pbS = math.min(1, math.max(0.74, (vp.X - 16) / 352))
	if photoBarScale then
		photoBarScale.Scale = pbS
	end
	if photoShadowScale then
		photoShadowScale.Scale = pbS
	end
end

local function bindCameraViewport()
	if viewportConn then
		viewportConn:Disconnect()
		viewportConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateSheetGeometry)
	end
	updateSheetGeometry()
end
bindCameraViewport()
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)

-- Segmented Warm Tray Tab Bar + Cozy Close Button
local tabBar = Instance.new("Frame")
tabBar.Name = "TabBar"
tabBar.Position = UDim2.fromOffset(12, 10)
tabBar.Size = UDim2.new(1, -60, 0, 44)
tabBar.BackgroundColor3 = PALETTE.CREAM_SOFT
tabBar.BackgroundTransparency = 0.06
tabBar.Active = false
tabBar.ZIndex = 16
addCorner(tabBar, 14)
addStroke(tabBar, 0.35, PALETTE.BORDER, 1.0)
tabBar.Parent = sheet

local tabPad = Instance.new("UIPadding")
tabPad.PaddingLeft = UDim.new(0, 3)
tabPad.PaddingRight = UDim.new(0, 3)
tabPad.PaddingTop = UDim.new(0, 3)
tabPad.PaddingBottom = UDim.new(0, 3)
tabPad.Parent = tabBar

local tabGrid = Instance.new("UIGridLayout")
tabGrid.CellSize = UDim2.new(0.2, -3, 1, 0)
tabGrid.CellPadding = UDim2.fromOffset(3, 0)
tabGrid.VerticalAlignment = Enum.VerticalAlignment.Center
tabGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabGrid.SortOrder = Enum.SortOrder.LayoutOrder
tabGrid.Parent = tabBar

local closeSheetBtn = makeButton(sheet, "", PALETTE.CREAM_SOFT, 0.06, 999, 18)
closeSheetBtn.Size = UDim2.fromOffset(36, 36)
closeSheetBtn.Position = UDim2.new(1, -44, 0, 14)
IconCatalog.AttachIcon(closeSheetBtn, "Close", 14, PALETTE.INK, 19)

-- Scrolling Body (`ZIndex = 16`, buttons inside use `ZIndex >= 20` so mobile touches NEVER drop)
local sheetBody = Instance.new("ScrollingFrame")
sheetBody.Name = "SheetBody"
sheetBody.Position = UDim2.fromOffset(12, 60)
sheetBody.Size = UDim2.new(1, -24, 1, -70)
sheetBody.BackgroundTransparency = 1
sheetBody.BorderSizePixel = 0
sheetBody.ScrollBarThickness = 3
sheetBody.ScrollBarImageColor3 = PALETTE.MUTED
sheetBody.ScrollingEnabled = true
sheetBody.CanvasSize = UDim2.fromOffset(0, 0)
sheetBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
sheetBody.ZIndex = 16
sheetBody.Parent = sheet

local tabOrder: { { id: "Seasons" | "Sky" | "Travel" | "Journal" | "Audio", label: string, icon: string } } = {
	{ id = "Seasons", label = "Seasons", icon = "TabSeasons" },
	{ id = "Sky", label = "Sky", icon = "TabSky" },
	{ id = "Travel", label = "Travel", icon = "TabTravel" },
	{ id = "Journal", label = "Journal", icon = "TabFinds" },
	{ id = "Audio", label = "Audio", icon = "TabAudio" },
}
local tabButtons: { [string]: TextButton } = {}
local tabLabels: { [string]: TextLabel } = {}
local tabIconColors: { [string]: { frame: GuiObject, label: string } } = {}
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
local travelToken = 0
local sheetAnimVer = 0

local function refreshTabStyles()
	for id, b in pairs(tabButtons) do
		local active = (activeTab == id)
		b.BackgroundColor3 = if active then PALETTE.AMBER else PALETTE.CARD
		b.BackgroundTransparency = if active then 0.04 else 0.72
		local lbl = tabLabels[id]
		if lbl then
			lbl.TextColor3 = if active then PALETTE.CREAM_TEXT else PALETTE.INK
		end
		local ic = tabIconColors[id]
		if ic and ic.frame then
			local targetCol = if active then PALETTE.CREAM_TEXT else PALETTE.MUTED
			if ic.frame:IsA("ImageLabel") then
				ic.frame.ImageColor3 = targetCol
			else
				for _, d in ipairs(ic.frame:GetDescendants()) do
					if d:IsA("Frame") then
						d.BackgroundColor3 = targetCol
					elseif d:IsA("UIStroke") then
						d.Color = targetCol
					end
				end
			end
		end
	end
	menuBtn.BackgroundColor3 = if sheetOpen then PALETTE.AMBER else PALETTE.CARD
	menuBtn.BackgroundTransparency = if sheetOpen then 0.04 else 0.06
end

local function setSheetVisible(open: boolean, skipAudio: boolean?)
	sheetAnimVer += 1
	local myVer = sheetAnimVer
	sheetOpen = open
	if open then
		sheet.Visible = true
		refreshTabStyles()
		if not skipAudio then
			clientBus:Fire({ type = "PlayMenuOpen" })
		end
		if InteractionRegistry.TestMode then
			sheet.Position = UDim2.new(0.5, 0, 1, -14)
			sheet.BackgroundTransparency = 0.04
			sheetScale.Scale = 1.0
		else
			sheet.Position = UDim2.new(0.5, 0, 1, 10)
			sheet.BackgroundTransparency = 0.42
			sheetScale.Scale = 0.96
			TweenService:Create(sheet, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Position = UDim2.new(0.5, 0, 1, -14),
				BackgroundTransparency = 0.04,
			}):Play()
			TweenService:Create(sheetScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = 1.0,
			}):Play()
		end
	else
		clearTabConnections()
		refreshTabStyles()
		if not skipAudio and sheet.Visible then
			clientBus:Fire({ type = "PlayMenuClose" })
		end
		if InteractionRegistry.TestMode or not sheet.Visible then
			sheet.Visible = false
			sheet.Position = UDim2.new(0.5, 0, 1, -14)
			sheet.BackgroundTransparency = 0.04
			sheetScale.Scale = 1.0
		else
			local fadeOut = TweenService:Create(sheet, TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = UDim2.new(0.5, 0, 1, 6),
				BackgroundTransparency = 0.65,
			})
			TweenService:Create(sheetScale, TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Scale = 0.97,
			}):Play()
			fadeOut:Play()
			fadeOut.Completed:Connect(function()
				if sheetAnimVer == myVer and not sheetOpen then
					sheet.Visible = false
					sheet.Position = UDim2.new(0.5, 0, 1, -14)
					sheet.BackgroundTransparency = 0.04
					sheetScale.Scale = 1.0
				end
			end)
		end
	end
end

local function doFastTravel(landmarkId: string)
	if InteractionRegistry.TestMode then
		if not WorldLayout.LandmarkById[landmarkId] then
			error("Unknown landmark: " .. tostring(landmarkId))
		end
		return
	end
	travelToken += 1
	local myToken = travelToken
	setSheetVisible(false, true)
	if updateContextPill then
		updateContextPill()
	end
	clientBus:Fire({ type = "FastTravelStart" })

	veil.BackgroundColor3 = PALETTE.TRAVEL_VEIL
	veil.BackgroundTransparency = 1
	veil.Visible = true
	welcomeBox.Visible = false
	local fadeIn = TweenService:Create(veil, TweenInfo.new(0.22, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		BackgroundTransparency = 0.08,
	})
	fadeIn:Play()
	fadeIn.Completed:Connect(function()
		if travelToken ~= myToken then
			return
		end
		fastTravelRemote:FireServer(landmarkId)
		task.delay(0.28, function()
			if travelToken ~= myToken then
				return
			end
			local fadeOut = TweenService:Create(veil, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			})
			fadeOut:Play()
			fadeOut.Completed:Connect(function()
				if travelToken == myToken then
					veil.Visible = false
				end
			end)
		end)
	end)
end

local function fireProgression(payload: { [string]: any })
	if InteractionRegistry.TestMode then
		return
	end
	progressionRemote:FireServer(payload)
end

local JournalViews = {}

function JournalViews.MakeProgressBar(
	parent: Instance,
	yPx: number,
	labelStr: string,
	cur: number,
	total: number,
	fillCol: Color3
)
	local lbl = makeLabel(parent, labelStr, 11, true, PALETTE.INK, 18)
	lbl.Size = UDim2.new(0.62, 0, 0, 14)
	lbl.Position = UDim2.fromOffset(14, yPx)
	lbl.TextXAlignment = Enum.TextXAlignment.Left

	local countLbl = makeLabel(parent, string.format("%d / %d", cur, total), 11, true, PALETTE.MUTED, 18)
	countLbl.Size = UDim2.new(0.32, 0, 0, 14)
	countLbl.Position = UDim2.new(1, -14, 0, yPx)
	countLbl.AnchorPoint = Vector2.new(1, 0)
	countLbl.TextXAlignment = Enum.TextXAlignment.Right

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -28, 0, 6)
	track.Position = UDim2.fromOffset(14, yPx + 15)
	track.BackgroundColor3 = PALETTE.CREAM_SOFT
	track.BackgroundTransparency = 0.08
	track.BorderSizePixel = 0
	track.Active = false
	track.ZIndex = 18
	addCorner(track, 99)
	track.Parent = parent

	local ratio = math.clamp(if total > 0 then cur / total else 0, 0, 1)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(ratio, 1)
	fill.BackgroundColor3 = fillCol
	fill.BorderSizePixel = 0
	fill.Active = false
	fill.ZIndex = 19
	addCorner(fill, 99)
	fill.Parent = track
end

function JournalViews.RenderOverview(
	parent: ScrollingFrame,
	profile: any,
	discCount: number,
	speciesCount: number,
	postcardCount: number,
	decorCount: number
)
	local coins = tonumber(profile.coins) or 0
	local auroraUnlocked = profile.auroraUnlocked == true
	local previewOn = (profile.auroraPreview == true)

	local sumCard = Instance.new("Frame")
	sumCard.Name = "JournalSummaryCard"
	sumCard.Size = UDim2.new(1, 0, 0, 152)
	sumCard.BackgroundColor3 = PALETTE.CARD
	sumCard.BackgroundTransparency = 0.04
	sumCard.Active = false
	sumCard.LayoutOrder = 2
	sumCard.ZIndex = 17
	addCorner(sumCard, 16)
	addStroke(sumCard, 0.25, PALETTE.AMBER, 1.2)
	sumCard.Parent = parent

	local coinBadge = Instance.new("Frame")
	coinBadge.Size = UDim2.fromOffset(28, 28)
	coinBadge.Position = UDim2.fromOffset(12, 10)
	coinBadge.BackgroundColor3 = PALETTE.CREAM_SOFT
	coinBadge.BorderSizePixel = 0
	coinBadge.Active = false
	coinBadge.ZIndex = 18
	addCorner(coinBadge, 99)
	coinBadge.Parent = sumCard
	IconCatalog.AttachIcon(coinBadge, "Coin", 15, PALETTE.AMBER, 19)

	local coinLbl = makeLabel(sumCard, string.format("%d Solstice Coins", coins), 14, true, PALETTE.INK, 18)
	coinLbl.Size = UDim2.new(1, -60, 0, 18)
	coinLbl.Position = UDim2.fromOffset(48, 8)
	coinLbl.TextXAlignment = Enum.TextXAlignment.Left

	local subLbl = makeLabel(sumCard, "Zero pressure · Explore trails, fish, or snap landmarks", 10, false, PALETTE.MUTED, 18)
	subLbl.Size = UDim2.new(1, -60, 0, 14)
	subLbl.Position = UDim2.fromOffset(48, 26)
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd

	JournalViews.MakeProgressBar(sumCard, 48, "Viewpoints", discCount, 8, PALETTE.AMBER)
	JournalViews.MakeProgressBar(sumCard, 73, "Fish Species", speciesCount, 12, PALETTE.TEAL)
	JournalViews.MakeProgressBar(sumCard, 98, "Landmark Postcards", postcardCount, 8, PALETTE.CORAL)
	JournalViews.MakeProgressBar(sumCard, 123, "Pine Cabin Decor", decorCount, 6, PALETTE.SAGE)

	local aurCard = Instance.new("Frame")
	aurCard.Name = "AuroraFinaleCard"
	aurCard.Size = UDim2.new(1, 0, 0, 98)
	aurCard.BackgroundColor3 = if auroraUnlocked then PALETTE.CARD else PALETTE.CREAM_SOFT
	aurCard.BackgroundTransparency = if auroraUnlocked then 0.04 else 0.14
	aurCard.Active = false
	aurCard.LayoutOrder = 3
	aurCard.ZIndex = 17
	addCorner(aurCard, 16)
	addStroke(aurCard, 0.28, if auroraUnlocked then PALETTE.MINT else PALETTE.BORDER, 1.2)
	aurCard.Parent = parent

	IconCatalog.AttachIcon(aurCard, "Aurora", 18, if auroraUnlocked then PALETTE.TEAL else PALETTE.MUTED, 18, Vector2.new(0, 0.5), UDim2.new(0, 12, 0, 22))
	local aurTitle = makeLabel(
		aurCard,
		if auroraUnlocked then "Northern Lights · Glacier Summit Finale" else "Glacier Summit Aurora Finale",
		13,
		true,
		if auroraUnlocked then PALETTE.TEAL else PALETTE.INK,
		18
	)
	aurTitle.Size = UDim2.new(1, -48, 0, 18)
	aurTitle.Position = UDim2.fromOffset(36, 10)
	aurTitle.TextXAlignment = Enum.TextXAlignment.Left
	aurTitle.TextTruncate = Enum.TextTruncate.AtEnd

	local aurDesc = makeLabel(
		aurCard,
		if auroraUnlocked
			then "Shining ribbons now crown Glacier Summit in evening & night skies."
			else "Fill all four Journal tracks above to awaken Aurora ribbons on Glacier Summit.",
		11,
		false,
		PALETTE.MUTED,
		18
	)
	aurDesc.Size = UDim2.new(1, -24, 0, 28)
	aurDesc.Position = UDim2.fromOffset(12, 30)
	aurDesc.TextWrapped = true
	aurDesc.TextXAlignment = Enum.TextXAlignment.Left

	local auroraBtn = makeButton(
		aurCard,
		if auroraUnlocked then (if previewOn then "Aurora: All Skies" else "Aurora: Night Sky") else "Summit Check",
		if auroraUnlocked and previewOn then PALETTE.MINT else PALETTE.CREAM,
		0.04,
		12,
		22
	)
	auroraBtn.Size = UDim2.new(0.47, -14, 0, 30)
	auroraBtn.Position = UDim2.fromOffset(12, 60)
	auroraBtn.TextSize = 11
	auroraBtn.TextColor3 = PALETTE.INK
	bindButton("Aurora_Toggle", auroraBtn, "Sheet", "Journal", "Overview", function()
		clientBus:Fire({ type = "PlayUiTap" })
		if InteractionRegistry.TestMode then
			return
		end
		if profile.auroraUnlocked == true then
			fireProgression({ action = "SetAuroraPreview", enabled = not previewOn })
		else
			showToast("Aurora Finale", "Complete 8 Viewpoints, 12 Fish, 8 Postcards & 6 Cabin pieces!")
		end
	end)

	local summitBtn = makeButton(aurCard, "Visit Summit", PALETTE.AMBER, 0.04, 12, 22)
	summitBtn.Size = UDim2.new(0.47, -14, 0, 30)
	summitBtn.Position = UDim2.new(0.51, 2, 0, 60)
	summitBtn.TextSize = 11
	summitBtn.TextColor3 = PALETTE.CREAM_TEXT
	bindButton("Overview_VisitSummit", summitBtn, "Sheet", "Journal", "Overview", function()
		clientBus:Fire({ type = "PlayUiTap" })
		doFastTravel("summit")
	end)

	local dHead = makeLabel(parent, "TODAY'S GENTLE SUGGESTIONS · NO TIMERS", 11, true, PALETTE.TEAL, 18)
	dHead.Size = UDim2.new(1, 0, 0, 16)
	dHead.TextXAlignment = Enum.TextXAlignment.Left
	dHead.LayoutOrder = 4

	local dayKey = if type(profile.dailyDay) == "number" and profile.dailyDay > 0 then profile.dailyDay else RewardCatalog.GetTodayKey()
	local dailyDone = if type(profile.dailyCompleted) == "table" then profile.dailyCompleted else {}
	local suggestions = RewardCatalog.GetDailySuggestions(dayKey)
	for sIdx, sug in ipairs(suggestions) do
		local done = dailyDone[sug.id] == true
		local dCard = Instance.new("Frame")
		dCard.Name = "DailyCard_" .. sug.id
		dCard.Size = UDim2.new(1, 0, 0, 46)
		dCard.BackgroundColor3 = if done then PALETTE.CARD else PALETTE.CREAM_SOFT
		dCard.BackgroundTransparency = if done then 0.04 else 0.14
		dCard.Active = false
		dCard.LayoutOrder = 4 + sIdx
		dCard.ZIndex = 17
		addCorner(dCard, 14)
		addStroke(dCard, 0.28, if done then PALETTE.SAGE else PALETTE.BORDER, 1.0)
		dCard.Parent = parent

		IconCatalog.AttachIcon(dCard, "Gift", 15, if done then PALETTE.SAGE else PALETTE.CORAL, 18, Vector2.new(0, 0.5), UDim2.new(0, 12, 0.5, 0))
		local tLbl = makeLabel(dCard, sug.title, 12, true, PALETTE.INK, 18)
		tLbl.Size = UDim2.new(1, -124, 0, 18)
		tLbl.Position = UDim2.fromOffset(36, 14)
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local chip = Instance.new("Frame")
		chip.Size = UDim2.fromOffset(76, 26)
		chip.AnchorPoint = Vector2.new(1, 0.5)
		chip.Position = UDim2.new(1, -10, 0.5, 0)
		chip.BackgroundColor3 = if done then PALETTE.MINT else PALETTE.CREAM
		chip.BorderSizePixel = 0
		chip.Active = false
		chip.ZIndex = 18
		addCorner(chip, 99)
		chip.Parent = dCard
		local cLbl = makeLabel(chip, if done then "Done ✓" else string.format("+%d Coins", sug.reward), 10, true, PALETTE.INK, 19)
		cLbl.Size = UDim2.fromScale(1, 1)
	end
end

function JournalViews.RenderPostcards(parent: ScrollingFrame, profile: any)
	local postcards = if type(profile.postcards) == "table" then profile.postcards else {}

	local tip = Instance.new("Frame")
	tip.Name = "PostcardTipCard"
	tip.Size = UDim2.new(1, 0, 0, 50)
	tip.BackgroundColor3 = PALETTE.CARD
	tip.BackgroundTransparency = 0.04
	tip.Active = false
	tip.LayoutOrder = 2
	tip.ZIndex = 17
	addCorner(tip, 14)
	addStroke(tip, 0.26, PALETTE.CORAL, 1.1)
	tip.Parent = parent
	IconCatalog.AttachIcon(tip, "Postcard", 16, PALETTE.CORAL, 18, Vector2.new(0, 0.5), UDim2.new(0, 12, 0.5, 0))
	local tipLbl = makeLabel(tip, "Open Camera near any landmark (<= 85 studs) & tap Snap to collect its postcard (+20 Coins).", 11, false, PALETTE.INK, 18)
	tipLbl.Size = UDim2.new(1, -48, 1, -8)
	tipLbl.Position = UDim2.fromOffset(36, 4)
	tipLbl.TextWrapped = true
	tipLbl.TextXAlignment = Enum.TextXAlignment.Left

	for pIdx, lm in ipairs(WorldLayout.Landmarks) do
		local got = postcards[lm.id] == true
		local card = Instance.new("Frame")
		card.Name = "PostcardCard_" .. lm.id
		card.Size = UDim2.new(1, 0, 0, 62)
		card.BackgroundColor3 = if got then PALETTE.CARD else PALETTE.CREAM_SOFT
		card.BackgroundTransparency = if got then 0.04 else 0.16
		card.Active = false
		card.LayoutOrder = pIdx + 2
		card.ZIndex = 17
		addCorner(card, 16)
		addStroke(card, if got then 0.24 else 0.44, if got then PALETTE.CORAL else PALETTE.BORDER, 1.1)
		card.Parent = parent

		IconCatalog.AttachIcon(card, "Postcard", 16, if got then PALETTE.CORAL else PALETTE.MUTED, 18, Vector2.new(0, 0.5), UDim2.new(0, 12, 0.5, 0))
		local pTitle = makeLabel(card, lm.name, 13, true, if got then PALETTE.CORAL else PALETTE.INK, 18)
		pTitle.Size = UDim2.new(1, -110, 0, 18)
		pTitle.Position = UDim2.fromOffset(36, 10)
		pTitle.TextXAlignment = Enum.TextXAlignment.Left
		pTitle.TextTruncate = Enum.TextTruncate.AtEnd

		local pSub = makeLabel(
			card,
			if got then "Postcard Collected ✓" else "Frame view & Snap within 85 studs",
			11,
			false,
			if got then PALETTE.SAGE else PALETTE.MUTED,
			18
		)
		pSub.Size = UDim2.new(1, -110, 0, 18)
		pSub.Position = UDim2.fromOffset(36, 31)
		pSub.TextXAlignment = Enum.TextXAlignment.Left
		pSub.TextTruncate = Enum.TextTruncate.AtEnd

		local goBtn = makeButton(card, "Go", PALETTE.CREAM, 0.04, 14, 22)
		goBtn.Size = UDim2.fromOffset(56, 36)
		goBtn.Position = UDim2.new(1, -66, 0.5, -18)
		goBtn.TextColor3 = PALETTE.INK
		bindButton("Postcard_Go_" .. lm.id, goBtn, "Sheet", "Journal", "Postcards", function()
			clientBus:Fire({ type = "PlayUiTap" })
			doFastTravel(lm.id)
		end)
	end
end

function JournalViews.RenderCozyKit(parent: ScrollingFrame, profile: any)
	local coins = tonumber(profile.coins) or 0
	local unlocks = if type(profile.unlocks) == "table" then profile.unlocks else {}
	local cabinDecor = if type(profile.cabinDecor) == "table" then profile.cabinDecor else {}
	local equipped = if type(profile.equipped) == "table" then profile.equipped else {}
	local order = 2

	local topCard = Instance.new("Frame")
	topCard.Name = "CozyKitHeaderCard"
	topCard.Size = UDim2.new(1, 0, 0, 56)
	topCard.BackgroundColor3 = PALETTE.CARD
	topCard.BackgroundTransparency = 0.04
	topCard.Active = false
	topCard.LayoutOrder = order
	topCard.ZIndex = 17
	addCorner(topCard, 16)
	addStroke(topCard, 0.26, PALETTE.AMBER, 1.1)
	topCard.Parent = parent

	IconCatalog.AttachIcon(topCard, "Coin", 16, PALETTE.AMBER, 18, Vector2.new(0, 0.5), UDim2.new(0, 12, 0.5, 0))
	local bal = makeLabel(topCard, string.format("%d Coins Available", coins), 13, true, PALETTE.INK, 18)
	bal.Size = UDim2.new(1, -138, 0, 18)
	bal.Position = UDim2.fromOffset(36, 9)
	bal.TextXAlignment = Enum.TextXAlignment.Left

	local hint = makeLabel(topCard, "Decorate Pine Cabin & equip cozy gear", 11, false, PALETTE.MUTED, 18)
	hint.Size = UDim2.new(1, -138, 0, 16)
	hint.Position = UDim2.fromOffset(36, 29)
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.TextTruncate = Enum.TextTruncate.AtEnd

	local campBtn = makeButton(topCard, "Pine Cabin", PALETTE.AMBER, 0.04, 14, 22)
	campBtn.Size = UDim2.fromOffset(88, 36)
	campBtn.Position = UDim2.new(1, -98, 0.5, -18)
	campBtn.TextSize = 11
	campBtn.TextColor3 = PALETTE.CREAM_TEXT
	bindButton("Cabin_GoCamp", campBtn, "Sheet", "Journal", "CozyKit", function()
		clientBus:Fire({ type = "PlayUiTap" })
		doFastTravel("camp")
	end)

	local function addHeader(txt: string, col: Color3)
		order += 1
		local hl = makeLabel(parent, txt, 11, true, col, 18)
		hl.Size = UDim2.new(1, 0, 0, 16)
		hl.TextXAlignment = Enum.TextXAlignment.Left
		hl.LayoutOrder = order
	end

	local function makeKitCard(nameStr: string, descStr: string, unlocked: boolean, accent: Color3, swatchCol: Color3?, iconId: string?): Frame
		order += 1
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, 0, 0, 58)
		card.BackgroundColor3 = if unlocked then PALETTE.CARD else PALETTE.CREAM_SOFT
		card.BackgroundTransparency = if unlocked then 0.04 else 0.14
		card.Active = false
		card.LayoutOrder = order
		card.ZIndex = 17
		addCorner(card, 14)
		addStroke(card, 0.28, if unlocked then accent else PALETTE.BORDER, 1.0)
		card.Parent = parent

		if swatchCol then
			local sw = Instance.new("Frame")
			sw.Size = UDim2.fromOffset(22, 22)
			sw.AnchorPoint = Vector2.new(0, 0.5)
			sw.Position = UDim2.new(0, 10, 0.5, 0)
			sw.BackgroundColor3 = swatchCol
			sw.BorderSizePixel = 0
			sw.Active = false
			sw.ZIndex = 18
			addCorner(sw, 99)
			addStroke(sw, 0.25, PALETTE.BORDER, 1.0)
			sw.Parent = card
		elseif iconId then
			IconCatalog.AttachIcon(card, iconId, 16, if unlocked then accent else PALETTE.MUTED, 18, Vector2.new(0, 0.5), UDim2.new(0, 12, 0.5, 0))
		end

		local nLbl = makeLabel(card, nameStr, 12, true, PALETTE.INK, 18)
		nLbl.Size = UDim2.new(1, -142, 0, 18)
		nLbl.Position = UDim2.fromOffset(38, 9)
		nLbl.TextXAlignment = Enum.TextXAlignment.Left
		nLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local dLbl = makeLabel(card, descStr, 10, false, PALETTE.MUTED, 18)
		dLbl.Size = UDim2.new(1, -142, 0, 22)
		dLbl.Position = UDim2.fromOffset(38, 28)
		dLbl.TextWrapped = true
		dLbl.TextXAlignment = Enum.TextXAlignment.Left
		dLbl.TextTruncate = Enum.TextTruncate.AtEnd
		return card
	end

	local function handleUnlockOr(cost: number, itemId: string, onUnlocked: () -> ())
		clientBus:Fire({ type = "PlayUiTap" })
		if InteractionRegistry.TestMode then
			return
		end
		if unlocks[itemId] == true or cost == 0 then
			onUnlocked()
		elseif coins < cost then
			showToast("Keep Exploring", string.format("Needs %d Coins · You have %d", cost, coins))
		else
			fireProgression({ action = "Unlock", itemId = itemId })
		end
	end

	addHeader("WHISPERING PINE CABIN DECOR (6 SLOTS)", PALETTE.CORAL)
	for _, item in ipairs(RewardCatalog.CabinDecor) do
		local unlocked = (unlocks[item.id] == true or item.cost == 0)
		local placed = unlocked and (cabinDecor[item.id] == true)
		local card = makeKitCard(item.name .. " · " .. item.slot, item.desc, unlocked, PALETTE.SAGE, nil, "Cabin")
		local btnText = if unlocked then (if placed then "Placed ✓" else "Place") else string.format("Unlock · %d", item.cost)
		local btnBg = if placed then PALETTE.MINT elseif unlocked then PALETTE.CREAM_SOFT elseif coins >= item.cost then PALETTE.AMBER else PALETTE.CREAM
		local dBtn = makeButton(card, btnText, btnBg, 0.04, 12, 22)
		dBtn.Size = UDim2.fromOffset(90, 34)
		dBtn.Position = UDim2.new(1, -98, 0.5, -17)
		dBtn.TextSize = 11
		dBtn.TextColor3 = if (not unlocked and coins >= item.cost) then PALETTE.CREAM_TEXT else PALETTE.INK
		dBtn.TextTruncate = Enum.TextTruncate.AtEnd
		bindButton("Cabin_Decor_" .. item.id, dBtn, "Sheet", "Journal", "CozyKit", function()
			handleUnlockOr(item.cost, item.id, function()
				fireProgression({ action = "ToggleCabinDecor", decorId = item.id })
			end)
		end)
	end

	addHeader("COZY HOLDABLES (3)", PALETTE.AMBER)
	for _, item in ipairs(RewardCatalog.Holdables) do
		local unlocked = (unlocks[item.id] == true or item.cost == 0)
		local held = unlocked and (equipped.holdable == item.id)
		local card = makeKitCard(item.name, item.desc, unlocked, PALETTE.AMBER, nil, "Sparkle")
		local btnText = if unlocked then (if held then "Stow" else "Hold") else string.format("Unlock · %d", item.cost)
		local btnBg = if held then PALETTE.MINT elseif unlocked then PALETTE.CREAM_SOFT elseif coins >= item.cost then PALETTE.AMBER else PALETTE.CREAM
		local hBtn = makeButton(card, btnText, btnBg, 0.04, 12, 22)
		hBtn.Size = UDim2.fromOffset(90, 34)
		hBtn.Position = UDim2.new(1, -98, 0.5, -17)
		hBtn.TextSize = 11
		hBtn.TextColor3 = if (not unlocked and coins >= item.cost) then PALETTE.CREAM_TEXT else PALETTE.INK
		hBtn.TextTruncate = Enum.TextTruncate.AtEnd
		bindButton("CozyKit_Holdable_" .. item.id, hBtn, "Sheet", "Journal", "CozyKit", function()
			handleUnlockOr(item.cost, item.id, function()
				fireProgression({ action = "Equip", category = "Holdable", itemId = if held then "" else item.id })
			end)
		end)
	end

	addHeader("FISHING RODS (4)", PALETTE.TEAL)
	for _, item in ipairs(RewardCatalog.FishingRods) do
		local unlocked = (unlocks[item.id] == true or item.cost == 0)
		local eq = unlocked and ((equipped.rod or "CedarClassic") == item.id)
		local card = makeKitCard(item.name, item.desc, unlocked, PALETTE.TEAL, item.rodColor, nil)
		local btnText = if unlocked then (if eq then "Equipped ✓" else "Equip") else string.format("Unlock · %d", item.cost)
		local btnBg = if eq then PALETTE.MINT elseif unlocked then PALETTE.CREAM_SOFT elseif coins >= item.cost then PALETTE.AMBER else PALETTE.CREAM
		local rBtn = makeButton(card, btnText, btnBg, 0.04, 12, 22)
		rBtn.Size = UDim2.fromOffset(90, 34)
		rBtn.Position = UDim2.new(1, -98, 0.5, -17)
		rBtn.TextSize = 11
		rBtn.TextColor3 = if (not unlocked and coins >= item.cost) then PALETTE.CREAM_TEXT else PALETTE.INK
		rBtn.TextTruncate = Enum.TextTruncate.AtEnd
		bindButton("CozyKit_Rod_" .. item.id, rBtn, "Sheet", "Journal", "CozyKit", function()
			handleUnlockOr(item.cost, item.id, function()
				fireProgression({ action = "Equip", category = "Rod", itemId = item.id })
			end)
		end)
	end

	addHeader("KAYAK FINISHES (4)", PALETTE.TEAL)
	for _, item in ipairs(RewardCatalog.KayakFinishes) do
		local unlocked = (unlocks[item.id] == true or item.cost == 0)
		local eq = unlocked and ((equipped.kayak or "WarmCedar") == item.id)
		local card = makeKitCard(item.name, item.desc, unlocked, PALETTE.TEAL, item.hullColor, nil)
		local btnText = if unlocked then (if eq then "Equipped ✓" else "Equip") else string.format("Unlock · %d", item.cost)
		local btnBg = if eq then PALETTE.MINT elseif unlocked then PALETTE.CREAM_SOFT elseif coins >= item.cost then PALETTE.AMBER else PALETTE.CREAM
		local kBtn = makeButton(card, btnText, btnBg, 0.04, 12, 22)
		kBtn.Size = UDim2.fromOffset(90, 34)
		kBtn.Position = UDim2.new(1, -98, 0.5, -17)
		kBtn.TextSize = 11
		kBtn.TextColor3 = if (not unlocked and coins >= item.cost) then PALETTE.CREAM_TEXT else PALETTE.INK
		kBtn.TextTruncate = Enum.TextTruncate.AtEnd
		bindButton("CozyKit_Kayak_" .. item.id, kBtn, "Sheet", "Journal", "CozyKit", function()
			handleUnlockOr(item.cost, item.id, function()
				fireProgression({ action = "Equip", category = "Kayak", itemId = item.id })
			end)
		end)
	end

	addHeader("COZY EMOTES (4)", PALETTE.CORAL)
	for _, item in ipairs(RewardCatalog.Emotes) do
		local unlocked = (unlocks[item.id] == true or item.cost == 0)
		local card = makeKitCard(item.name, item.desc, unlocked, PALETTE.CORAL, nil, "Emote")
		local btnText = if unlocked then "Do Emote" else string.format("Unlock · %d", item.cost)
		local btnBg = if unlocked then PALETTE.SAGE elseif coins >= item.cost then PALETTE.AMBER else PALETTE.CREAM
		local eBtn = makeButton(card, btnText, btnBg, 0.04, 12, 22)
		eBtn.Size = UDim2.fromOffset(90, 34)
		eBtn.Position = UDim2.new(1, -98, 0.5, -17)
		eBtn.TextSize = 11
		eBtn.TextColor3 = if unlocked or coins >= item.cost then PALETTE.CREAM_TEXT else PALETTE.INK
		eBtn.TextTruncate = Enum.TextTruncate.AtEnd
		bindButton("CozyKit_Emote_" .. item.id, eBtn, "Sheet", "Journal", "CozyKit", function()
			handleUnlockOr(item.cost, item.id, function()
				setSheetVisible(false, true)
				updateContextPill()
				fireProgression({ action = "TriggerEmote", emoteId = item.id })
			end)
		end)
	end
end

local renderSheet: () -> ()
local renderVersion = 0

local function scheduleRender()
	if renderPending then
		return
	end
	renderPending = true
	local myVer = renderVersion
	task.defer(function()
		renderPending = false
		if sheetOpen and renderVersion == myVer then
			renderSheet()
		end
	end)
end

local seasonIconMap: { [string]: string } = {
	Spring = "SeasonSpring",
	Summer = "SeasonSummer",
	Autumn = "SeasonAutumn",
	Winter = "SeasonWinter",
}

renderSheet = function()
	renderPending = false
	renderVersion += 1
	clearTabConnections()
	InteractionRegistry.ClearTabHandlers(activeTab)
	mapPlayerStatus = nil
	for _, ch in ipairs(sheetBody:GetChildren()) do
		ch:Destroy()
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = sheetBody

	local switchedTab = (lastRenderedTab ~= activeTab)
	if switchedTab then
		lastRenderedTab = activeTab
		sheetBody.CanvasPosition = Vector2.zero
	end
	refreshTabStyles()

	if activeTab == "Seasons" then
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = sheetBody

		local hdr = makeLabel(sheetBody, "Choose your valley season anytime — foliage, terrain, waters & breeze shift gently.", 12, false, PALETTE.MUTED, 18)
		hdr.Size = UDim2.new(1, 0, 0, 32)
		hdr.TextWrapped = true
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.LayoutOrder = 1

		local sGrid = Instance.new("Frame")
		sGrid.BackgroundTransparency = 1
		sGrid.Active = false
		sGrid.Size = UDim2.new(1, 0, 0, 110)
		sGrid.LayoutOrder = 2
		sGrid.ZIndex = 17
		sGrid.Parent = sheetBody
		local sg = Instance.new("UIGridLayout")
		sg.CellSize = UDim2.new(0.485, 0, 0, 50)
		sg.CellPadding = UDim2.fromOffset(8, 8)
		sg.SortOrder = Enum.SortOrder.LayoutOrder
		sg.Parent = sGrid

		for sIdx, sid in ipairs({ "Spring", "Summer", "Autumn", "Winter" }) do
			local sdef = GameConfig.Seasons[sid]
			local sel = currentProfile.preferences.season == sid
			local btn = makeButton(
				sGrid,
				"      " .. sdef.label,
				if sel then PALETTE.AMBER else PALETTE.CARD,
				if sel then 0.04 else 0.08,
				14,
				20
			)
			btn.LayoutOrder = sIdx
			btn.TextSize = 13
			btn.TextColor3 = if sel then PALETTE.CREAM_TEXT else PALETTE.INK

			local swatch = Instance.new("Frame")
			swatch.Size = UDim2.fromOffset(22, 22)
			swatch.AnchorPoint = Vector2.new(0, 0.5)
			swatch.Position = UDim2.new(0, 8, 0.5, 0)
			swatch.BackgroundColor3 = if sel then PALETTE.CREAM else sdef.accent
			swatch.BackgroundTransparency = 0.12
			swatch.BorderSizePixel = 0
			swatch.Active = false
			swatch.ZIndex = 21
			addCorner(swatch, 99)
			swatch.Parent = btn
			IconCatalog.AttachIcon(swatch, seasonIconMap[sid] or "SeasonSummer", 13, if sel then PALETTE.AMBER else PALETTE.INK, 22)

			bindButton("Season_" .. sid, btn, "Sheet", "Seasons", nil, function()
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
			if autoSel then "    Auto Cycle: All 4 Seasons Active (Tap to Pause)" else "    Enable Auto Four-Season Cycle (~3 min loop)",
			if autoSel then PALETTE.MINT else PALETTE.CARD,
			if autoSel then 0.08 else 0.08,
			14,
			20
		)
		autoBtn.Size = UDim2.new(1, 0, 0, 42)
		autoBtn.LayoutOrder = 3
		autoBtn.TextColor3 = PALETTE.INK
		IconCatalog.AttachIcon(autoBtn, "SeasonAuto", 16, if autoSel then PALETTE.INK else PALETTE.TEAL, 21, Vector2.new(0, 0.5), UDim2.new(0, 12, 0.5, 0))
		bindButton("Season_Auto", autoBtn, "Sheet", "Seasons", nil, function()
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
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = sheetBody

		local l1 = makeLabel(sheetBody, "TIME OF DAY & SKY MOOD", 11, true, PALETTE.CORAL, 18)
		l1.Size = UDim2.new(1, 0, 0, 16)
		l1.TextXAlignment = Enum.TextXAlignment.Left
		l1.LayoutOrder = 1

		local skyGrid = Instance.new("Frame")
		skyGrid.BackgroundTransparency = 1
		skyGrid.Active = false
		skyGrid.Size = UDim2.new(1, 0, 0, 148)
		skyGrid.LayoutOrder = 2
		skyGrid.ZIndex = 17
		skyGrid.Parent = sheetBody
		local sg = Instance.new("UIGridLayout")
		sg.CellSize = UDim2.new(0.485, 0, 0, 44)
		sg.CellPadding = UDim2.fromOffset(8, 8)
		sg.SortOrder = Enum.SortOrder.LayoutOrder
		sg.Parent = skyGrid

		for pIdx, pid in ipairs(GameConfig.AtmosphereOrder) do
			local pdef = GameConfig.AtmospherePresets[pid]
			local sel = currentProfile.preferences.atmosphere == pid
			local b = makeButton(
				skyGrid,
				pdef.label,
				if sel then PALETTE.AMBER else PALETTE.CARD,
				if sel then 0.04 else 0.08,
				14,
				20
			)
			b.LayoutOrder = pIdx
			b.TextColor3 = if sel then PALETTE.CREAM_TEXT else PALETTE.INK
			bindButton("Sky_" .. pid, b, "Sheet", "Sky", nil, function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ atmosphere = pid })
				clientBus:Fire({ type = "SetAtmosphere", id = pid })
				scheduleRender()
			end)
		end

		local l2 = makeLabel(sheetBody, "WEATHER OVERLAY (Peaks snow naturally)", 11, true, PALETTE.TEAL, 18)
		l2.Size = UDim2.new(1, 0, 0, 16)
		l2.TextXAlignment = Enum.TextXAlignment.Left
		l2.LayoutOrder = 3

		local wRow = Instance.new("Frame")
		wRow.BackgroundTransparency = 1
		wRow.Active = false
		wRow.Size = UDim2.new(1, 0, 0, 42)
		wRow.LayoutOrder = 4
		wRow.ZIndex = 17
		wRow.Parent = sheetBody
		local wg = Instance.new("UIGridLayout")
		wg.CellSize = UDim2.new(0.32, 0, 0, 40)
		wg.CellPadding = UDim2.fromOffset(6, 0)
		wg.SortOrder = Enum.SortOrder.LayoutOrder
		wg.Parent = wRow

		for wIdx, wid in ipairs(GameConfig.WeatherOrder) do
			local sel = currentProfile.preferences.weather == wid
			local wb = makeButton(
				wRow,
				GameConfig.WeatherLabels[wid],
				if sel then PALETTE.SAGE else PALETTE.CARD,
				if sel then 0.08 else 0.08,
				14,
				20
			)
			wb.LayoutOrder = wIdx
			wb.TextSize = 12
			wb.TextColor3 = if sel then PALETTE.CREAM_TEXT else PALETTE.INK
			bindButton("Weather_" .. wid, wb, "Sheet", "Sky", nil, function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ weather = wid })
				clientBus:Fire({ type = "SetWeather", id = wid })
				scheduleRender()
			end)
		end
	elseif activeTab == "Travel" then
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = sheetBody

		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil

		local hdr = makeLabel(sheetBody, "Tap Visit on any scenic overlook to travel peacefully.", 12, false, PALETTE.MUTED, 18)
		hdr.Size = UDim2.new(1, 0, 0, 18)
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.LayoutOrder = 1
		mapPlayerStatus = hdr

		for lmIdx, lm in ipairs(WorldLayout.Landmarks) do
			local found = currentProfile.discoveries[lm.id] == true
			local distM = if root then math.round((root.Position - lm.position).Magnitude) else lm.elevationMeters
			local card = Instance.new("Frame")
			card.Name = "TravelCard_" .. lm.id
			card.Size = UDim2.new(1, 0, 0, 64)
			card.BackgroundColor3 = PALETTE.CARD
			card.BackgroundTransparency = 0.04
			card.Active = false
			card.LayoutOrder = lmIdx + 1
			card.ZIndex = 17
			addCorner(card, 16)
			addStroke(card, if found then 0.22 else 0.42, if found then PALETTE.AMBER else PALETTE.BORDER, 1.2)
			addWarmGradient(card)
			card.Parent = sheetBody

			local accentDot = Instance.new("Frame")
			accentDot.Size = UDim2.fromOffset(28, 28)
			accentDot.AnchorPoint = Vector2.new(0, 0.5)
			accentDot.Position = UDim2.new(0, 10, 0.5, 0)
			accentDot.BackgroundColor3 = if found then PALETTE.AMBER else PALETTE.CREAM_SOFT
			accentDot.BackgroundTransparency = 0.14
			accentDot.BorderSizePixel = 0
			accentDot.Active = false
			accentDot.ZIndex = 18
			addCorner(accentDot, 99)
			accentDot.Parent = card
			IconCatalog.AttachIcon(accentDot, "Viewpoint", 15, if found then PALETTE.CREAM_TEXT else PALETTE.MUTED, 19)

			local nameL = makeLabel(card, lm.name, 14, true, if found then PALETTE.CORAL else PALETTE.INK, 18)
			nameL.Size = UDim2.new(1, -124, 0, 20)
			nameL.Position = UDim2.fromOffset(46, 10)
			nameL.TextXAlignment = Enum.TextXAlignment.Left
			nameL.TextTruncate = Enum.TextTruncate.AtEnd

			local subL = makeLabel(
				card,
				string.format("%s · %dm elev · %dm away", lm.biomeTag, lm.elevationMeters, distM),
				11,
				false,
				PALETTE.MUTED,
				18
			)
			subL.Size = UDim2.new(1, -124, 0, 16)
			subL.Position = UDim2.fromOffset(46, 34)
			subL.TextXAlignment = Enum.TextXAlignment.Left
			subL.TextTruncate = Enum.TextTruncate.AtEnd

			local goBtn = makeButton(card, "Visit", if found then PALETTE.AMBER else PALETTE.TEAL, 0.04, 14, 22)
			goBtn.Size = UDim2.fromOffset(68, 38)
			goBtn.Position = UDim2.new(1, -76, 0.5, -19)
			goBtn.TextColor3 = PALETTE.CREAM_TEXT
			bindButton("Travel_Visit_" .. lm.id, goBtn, "Sheet", "Travel", nil, function()
				clientBus:Fire({ type = "PlayUiTap" })
				doFastTravel(lm.id)
			end)
		end
	elseif activeTab == "Journal" then
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = sheetBody

		local discCount = 0
		if type(currentProfile.discoveries) == "table" then
			for _ in pairs(currentProfile.discoveries) do
				discCount += 1
			end
		end
		local speciesCount = 0
		if type(currentProfile.fishLog) == "table" then
			for _ in pairs(currentProfile.fishLog) do
				speciesCount += 1
			end
		end
		local postcardCount = 0
		if type(currentProfile.postcards) == "table" then
			for _ in pairs(currentProfile.postcards) do
				postcardCount += 1
			end
		end
		local decorCount = 0
		if type(currentProfile.cabinDecor) == "table" and type(currentProfile.unlocks) == "table" then
			for decorId, placed in pairs(currentProfile.cabinDecor) do
				if placed == true and currentProfile.unlocks[decorId] == true then
					decorCount += 1
				end
			end
		end

		local tabRow = Instance.new("Frame")
		tabRow.Name = "JournalTabRow"
		tabRow.BackgroundTransparency = 1
		tabRow.Active = false
		tabRow.Size = UDim2.new(1, 0, 0, 36)
		tabRow.LayoutOrder = 1
		tabRow.ZIndex = 17
		tabRow.Parent = sheetBody
		local tg = Instance.new("UIGridLayout")
		tg.CellSize = UDim2.new(0.2, -3, 0, 34)
		tg.CellPadding = UDim2.fromOffset(3, 0)
		tg.HorizontalAlignment = Enum.HorizontalAlignment.Center
		tg.SortOrder = Enum.SortOrder.LayoutOrder
		tg.Parent = tabRow

		local tOverview = makeButton(
			tabRow,
			"Overview",
			if activeJournalTab == "Overview" then PALETTE.AMBER else PALETTE.CARD,
			0.06,
			12,
			22
		)
		tOverview.LayoutOrder = 1
		tOverview.TextSize = 10
		tOverview.TextTruncate = Enum.TextTruncate.AtEnd
		tOverview.TextColor3 = if activeJournalTab == "Overview" then PALETTE.CREAM_TEXT else PALETTE.INK
		bindButton("Journal_Overview", tOverview, "Sheet", "Journal", nil, function()
			clientBus:Fire({ type = "PlayUiTap" })
			activeJournalTab = "Overview"
			scheduleRender()
		end)

		local tView = makeButton(
			tabRow,
			"Spots",
			if activeJournalTab == "Viewpoints" then PALETTE.AMBER else PALETTE.CARD,
			0.06,
			12,
			22
		)
		tView.LayoutOrder = 2
		tView.TextSize = 10
		tView.TextTruncate = Enum.TextTruncate.AtEnd
		tView.TextColor3 = if activeJournalTab == "Viewpoints" then PALETTE.CREAM_TEXT else PALETTE.INK
		bindButton("Journal_Viewpoints", tView, "Sheet", "Journal", nil, function()
			clientBus:Fire({ type = "PlayUiTap" })
			activeJournalTab = "Viewpoints"
			scheduleRender()
		end)

		local tFish = makeButton(
			tabRow,
			"Fish",
			if activeJournalTab == "Fish" then PALETTE.MINT else PALETTE.CARD,
			0.06,
			12,
			22
		)
		tFish.LayoutOrder = 3
		tFish.TextSize = 10
		tFish.TextTruncate = Enum.TextTruncate.AtEnd
		tFish.TextColor3 = PALETTE.INK
		bindButton("Journal_Fish", tFish, "Sheet", "Journal", nil, function()
			clientBus:Fire({ type = "PlayUiTap" })
			activeJournalTab = "Fish"
			scheduleRender()
		end)

		local tPost = makeButton(
			tabRow,
			"Cards",
			if activeJournalTab == "Postcards" then PALETTE.CORAL else PALETTE.CARD,
			0.06,
			12,
			22
		)
		tPost.LayoutOrder = 4
		tPost.TextSize = 10
		tPost.TextTruncate = Enum.TextTruncate.AtEnd
		tPost.TextColor3 = if activeJournalTab == "Postcards" then PALETTE.CREAM_TEXT else PALETTE.INK
		bindButton("Journal_Postcards", tPost, "Sheet", "Journal", nil, function()
			clientBus:Fire({ type = "PlayUiTap" })
			activeJournalTab = "Postcards"
			scheduleRender()
		end)

		local tKit = makeButton(
			tabRow,
			"Kit",
			if activeJournalTab == "CozyKit" then PALETTE.SAGE else PALETTE.CARD,
			0.06,
			12,
			22
		)
		tKit.LayoutOrder = 5
		tKit.TextSize = 10
		tKit.TextTruncate = Enum.TextTruncate.AtEnd
		tKit.TextColor3 = if activeJournalTab == "CozyKit" then PALETTE.CREAM_TEXT else PALETTE.INK
		bindButton("Journal_CozyKit", tKit, "Sheet", "Journal", nil, function()
			clientBus:Fire({ type = "PlayUiTap" })
			activeJournalTab = "CozyKit"
			scheduleRender()
		end)

		if activeJournalTab == "Overview" then
			JournalViews.RenderOverview(sheetBody, currentProfile, discCount, speciesCount, postcardCount, decorCount)
		elseif activeJournalTab == "Viewpoints" then
			for vIdx, lm in ipairs(WorldLayout.Landmarks) do
				local found = currentProfile.discoveries[lm.id] == true
				local card = Instance.new("Frame")
				card.Name = "ViewpointCard_" .. lm.id
				card.Size = UDim2.new(1, 0, 0, 68)
				card.BackgroundColor3 = if found then PALETTE.CARD else PALETTE.CREAM_SOFT
				card.BackgroundTransparency = if found then 0.04 else 0.16
				card.Active = false
				card.LayoutOrder = vIdx + 1
				card.ZIndex = 17
				addCorner(card, 16)
				addStroke(card, if found then 0.24 else 0.44, if found then PALETTE.AMBER else PALETTE.BORDER, 1.1)
				card.Parent = sheetBody

				local strip = Instance.new("Frame")
				strip.Size = UDim2.fromOffset(4, 38)
				strip.AnchorPoint = Vector2.new(0, 0.5)
				strip.Position = UDim2.new(0, 10, 0.5, 0)
				strip.BackgroundColor3 = if found then PALETTE.AMBER else PALETTE.BORDER
				strip.BorderSizePixel = 0
				strip.Active = false
				strip.ZIndex = 18
				addCorner(strip, 99)
				strip.Parent = card

				local n = makeLabel(
					card,
					(if found then lm.name else "Undiscovered Viewpoint") .. " · " .. tostring(lm.elevationMeters) .. "m",
					13,
					true,
					if found then PALETTE.CORAL else PALETTE.INK,
					18
				)
				n.Size = UDim2.new(1, -90, 0, 18)
				n.Position = UDim2.fromOffset(22, 8)
				n.TextXAlignment = Enum.TextXAlignment.Left
				n.TextTruncate = Enum.TextTruncate.AtEnd

				local desc = makeLabel(
					card,
					if found then lm.description else "Wander the valley trails or tap Go to explore.",
					11,
					false,
					PALETTE.MUTED,
					18
				)
				desc.Size = UDim2.new(1, -90, 0, 34)
				desc.Position = UDim2.fromOffset(22, 28)
				desc.TextWrapped = true
				desc.TextXAlignment = Enum.TextXAlignment.Left
				desc.TextYAlignment = Enum.TextYAlignment.Top

				local go = makeButton(card, "Go", PALETTE.CREAM_SOFT, 0.04, 14, 22)
				go.Size = UDim2.fromOffset(56, 36)
				go.Position = UDim2.new(1, -66, 0.5, -18)
				go.TextColor3 = PALETTE.INK
				bindButton("Viewpoint_Go_" .. lm.id, go, "Sheet", "Journal", "Viewpoints", function()
					clientBus:Fire({ type = "PlayUiTap" })
					doFastTravel(lm.id)
				end)
			end
		elseif activeJournalTab == "Fish" then
			for fIdx, f in ipairs(FishCatalog.Species) do
				local rec = currentProfile.fishLog[f.id]
				local card = Instance.new("Frame")
				card.Name = "FishCard_" .. f.id
				card.Size = UDim2.new(1, 0, 0, 62)
				card.BackgroundColor3 = if rec then PALETTE.CARD else PALETTE.CREAM_SOFT
				card.BackgroundTransparency = if rec then 0.04 else 0.16
				card.Active = false
				card.LayoutOrder = fIdx + 1
				card.ZIndex = 17
				addCorner(card, 16)
				addStroke(card, if rec then 0.24 else 0.44, if rec then PALETTE.TEAL else PALETTE.BORDER, 1.1)
				card.Parent = sheetBody

				local badge = Instance.new("Frame")
				badge.Size = UDim2.fromOffset(28, 28)
				badge.AnchorPoint = Vector2.new(0, 0.5)
				badge.Position = UDim2.new(0, 10, 0.5, 0)
				badge.BackgroundColor3 = if rec then PALETTE.MINT else PALETTE.CREAM
				badge.BackgroundTransparency = 0.14
				badge.BorderSizePixel = 0
				badge.Active = false
				badge.ZIndex = 18
				addCorner(badge, 99)
				badge.Parent = card
				IconCatalog.AttachIcon(badge, "Fish", 15, if rec then PALETTE.INK else PALETTE.MUTED, 19)

				local titleStr = if rec
					then string.format("%s (%s) · Best %.1f kg", f.name, f.rarity, rec.bestKg)
					else string.format("??? · %s · %s", f.biome, f.rarity)
				local fn = makeLabel(card, titleStr, 12, true, if rec then PALETTE.TEAL else PALETTE.INK, 18)
				fn.Size = UDim2.new(1, -56, 0, 18)
				fn.Position = UDim2.fromOffset(46, 9)
				fn.TextXAlignment = Enum.TextXAlignment.Left
				fn.TextTruncate = Enum.TextTruncate.AtEnd

				local fnote = makeLabel(card, if rec then f.note else ("Cast a line around " .. f.biome .. " waters."), 11, false, PALETTE.MUTED, 18)
				fnote.Size = UDim2.new(1, -56, 0, 28)
				fnote.Position = UDim2.fromOffset(46, 28)
				fnote.TextWrapped = true
				fnote.TextXAlignment = Enum.TextXAlignment.Left
			end
		elseif activeJournalTab == "Postcards" then
			JournalViews.RenderPostcards(sheetBody, currentProfile)
		else
			JournalViews.RenderCozyKit(sheetBody, currentProfile)
		end
	elseif activeTab == "Audio" then
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = sheetBody

		local glbl = makeLabel(sheetBody, "RENDER QUALITY PRESET", 11, true, PALETTE.TEAL, 18)
		glbl.Size = UDim2.new(1, 0, 0, 16)
		glbl.TextXAlignment = Enum.TextXAlignment.Left
		glbl.LayoutOrder = 1

		local gRow = Instance.new("Frame")
		gRow.BackgroundTransparency = 1
		gRow.Active = false
		gRow.Size = UDim2.new(1, 0, 0, 40)
		gRow.LayoutOrder = 2
		gRow.ZIndex = 17
		gRow.Parent = sheetBody
		local gLayout = Instance.new("UIGridLayout")
		gLayout.CellSize = UDim2.new(0.32, 0, 0, 38)
		gLayout.CellPadding = UDim2.fromOffset(6, 0)
		gLayout.SortOrder = Enum.SortOrder.LayoutOrder
		gLayout.Parent = gRow

		for tIdx, tierId in ipairs(GameConfig.GraphicsOrder) do
			local tier = GameConfig.GraphicsTiers[tierId]
			local sel = currentProfile.preferences.graphics == tierId
			local gb = makeButton(
				gRow,
				tier.label,
				if sel then PALETTE.AMBER else PALETTE.CARD,
				if sel then 0.04 else 0.08,
				14,
				22
			)
			gb.LayoutOrder = tIdx
			gb.TextSize = 12
			gb.TextColor3 = if sel then PALETTE.CREAM_TEXT else PALETTE.INK
			bindButton("Graphics_" .. tierId, gb, "Sheet", "Audio", nil, function()
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ graphics = tierId })
				clientBus:Fire({ type = "SetGraphics", id = tierId })
				scheduleRender()
			end)
		end

		local albl = makeLabel(sheetBody, "AMBIENT AUDIO MIXER", 11, true, PALETTE.CORAL, 18)
		albl.Size = UDim2.new(1, 0, 0, 16)
		albl.TextXAlignment = Enum.TextXAlignment.Left
		albl.LayoutOrder = 3

		for cIdx, ch in ipairs(GameConfig.AudioChannels) do
			local row = Instance.new("Frame")
			row.Name = "AudioRow_" .. ch.id
			row.Size = UDim2.new(1, 0, 0, 38)
			row.BackgroundColor3 = PALETTE.CARD
			row.BackgroundTransparency = 0.20
			row.Active = false
			row.LayoutOrder = 3 + cIdx
			row.ZIndex = 17
			addCorner(row, 14)
			addStroke(row, 0.45, PALETTE.BORDER, 1.0)
			row.Parent = sheetBody

			local nameL = makeLabel(row, ch.label, 12, true, PALETTE.INK, 18)
			nameL.Size = UDim2.new(0.36, -8, 1, 0)
			nameL.Position = UDim2.fromOffset(10, 0)
			nameL.TextXAlignment = Enum.TextXAlignment.Left
			nameL.TextTruncate = Enum.TextTruncate.AtEnd

			local val = (currentProfile.preferences.audio :: any)[ch.id] or ch.defaultVol
			local minusBtn = makeButton(row, "-", PALETTE.CREAM_SOFT, 0.04, 10, 22)
			minusBtn.AnchorPoint = Vector2.new(0, 0.5)
			minusBtn.Position = UDim2.new(0.38, 0, 0.5, 0)
			minusBtn.Size = UDim2.fromOffset(34, 28)
			minusBtn.TextSize = 16
			minusBtn.TextColor3 = PALETTE.INK

			local plusBtn = makeButton(row, "+", PALETTE.CREAM_SOFT, 0.04, 10, 22)
			plusBtn.AnchorPoint = Vector2.new(1, 0.5)
			plusBtn.Position = UDim2.new(1, -6, 0.5, 0)
			plusBtn.Size = UDim2.fromOffset(34, 28)
			plusBtn.TextSize = 16
			plusBtn.TextColor3 = PALETTE.INK

			local track = Instance.new("Frame")
			track.AnchorPoint = Vector2.new(0, 0.5)
			track.Position = UDim2.new(0.38, 38, 0.5, 0)
			track.Size = UDim2.new(0.62, -84, 0, 20)
			track.BackgroundColor3 = PALETTE.CREAM_SOFT
			track.Active = false
			track.ZIndex = 18
			addCorner(track, 999)
			addStroke(track, 0.35, PALETTE.BORDER, 1.0)
			track.Parent = row

			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(math.clamp(val, 0.04, 1), 1)
			fill.BackgroundColor3 = PALETTE.MINT
			fill.BorderSizePixel = 0
			fill.Active = false
			fill.ZIndex = 19
			addCorner(fill, 999)
			fill.Parent = track

			local pctLbl = makeLabel(track, string.format("%d%%", math.round(val * 100)), 11, true, PALETTE.INK, 20)
			pctLbl.Size = UDim2.fromScale(1, 1)

			local function stepAudio(delta: number)
				local curVal = (currentProfile.preferences.audio :: any)[ch.id] or ch.defaultVol
				local nextVal = math.clamp(curVal + delta, 0, 1)
				nextVal = math.floor(nextVal * 10 + 0.5) / 10
				clientBus:Fire({ type = "PlayUiTap" })
				updatePref({ audio = { [ch.id] = nextVal } })
				clientBus:Fire({ type = "SetAudioChannel", channel = ch.id, value = nextVal })
				fill.Size = UDim2.fromScale(math.clamp(nextVal, 0.04, 1), 1)
				pctLbl.Text = string.format("%d%%", math.round(nextVal * 100))
			end

			bindButton("Audio_" .. ch.id .. "_Minus", minusBtn, "Sheet", "Audio", nil, function()
				stepAudio(-0.1)
			end)
			bindButton("Audio_" .. ch.id .. "_Plus", plusBtn, "Sheet", "Audio", nil, function()
				stepAudio(0.1)
			end)
		end

		local musicMuted = currentProfile.preferences.musicMuted == true
		local musicMuteBtn = makeButton(
			sheetBody,
			if musicMuted then "    Unmute Calm Music" else "    Mute Calm Music",
			if musicMuted then PALETTE.AMBER else PALETTE.CARD,
			0.06,
			14,
			22
		)
		musicMuteBtn.Size = UDim2.new(1, 0, 0, 38)
		musicMuteBtn.LayoutOrder = 19
		musicMuteBtn.TextColor3 = if musicMuted then PALETTE.CREAM_TEXT else PALETTE.INK
		IconCatalog.AttachIcon(musicMuteBtn, "MusicNote", 16, if musicMuted then PALETTE.CREAM_TEXT else PALETTE.INK, 23, Vector2.new(0, 0.5), UDim2.new(0, 14, 0.5, 0))
		bindButton("Audio_MusicMute", musicMuteBtn, "Sheet", "Audio", nil, function()
			clientBus:Fire({ type = "PlayUiTap" })
			local nextMusicMute = not currentProfile.preferences.musicMuted
			updatePref({ musicMuted = nextMusicMute })
			clientBus:Fire({ type = "SetMusicMuted", muted = nextMusicMute })
			scheduleRender()
		end)

		local muted = currentProfile.preferences.audioMuted == true
		local muteBtn = makeButton(
			sheetBody,
			if muted then "    Unmute All Sound" else "    Mute All Sound",
			if muted then PALETTE.CORAL else PALETTE.CARD,
			0.06,
			14,
			22
		)
		muteBtn.Size = UDim2.new(1, 0, 0, 40)
		muteBtn.LayoutOrder = 20
		muteBtn.TextColor3 = if muted then PALETTE.CREAM_TEXT else PALETTE.INK
		IconCatalog.AttachIcon(muteBtn, if muted then "SoundMuted" else "SoundOn", 16, if muted then PALETTE.CREAM_TEXT else PALETTE.INK, 23, Vector2.new(0, 0.5), UDim2.new(0, 14, 0.5, 0))
		bindButton("Audio_Mute", muteBtn, "Sheet", "Audio", nil, function()
			clientBus:Fire({ type = "PlayUiTap" })
			local nextMute = not currentProfile.preferences.audioMuted
			updatePref({ audioMuted = nextMute })
			clientBus:Fire({ type = "SetAudioMuted", muted = nextMute })
			scheduleRender()
		end)
	end

	-- Gentle Tab Cross-Fade Animation (`Sine.Out`)
	if InteractionRegistry.TestMode then
		sheetBody.Position = UDim2.fromOffset(12, 60)
	elseif switchedTab then
		sheetBody.Position = UDim2.fromOffset(12, 66)
		TweenService:Create(sheetBody, TweenInfo.new(0.16, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(12, 60),
		}):Play()
		for _, desc in ipairs(sheetBody:GetDescendants()) do
			if desc:IsA("TextLabel") then
				desc.TextTransparency = 0.55
				TweenService:Create(desc, TweenInfo.new(0.16, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
					TextTransparency = 0,
				}):Play()
			end
		end
	end
end

for idx, tdef in ipairs(tabOrder) do
	local tb = makeButton(tabBar, "", PALETTE.CARD, 0.72, 11, 17)
	tb.LayoutOrder = idx
	local ic = IconCatalog.AttachIcon(tb, tdef.icon, 14, PALETTE.MUTED, 18, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.34))
	local tLbl = makeLabel(tb, tdef.label, 10, true, PALETTE.INK, 18)
	tLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	tLbl.Position = UDim2.fromScale(0.5, 0.76)
	tLbl.Size = UDim2.new(1, -4, 0, 12)
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd
	tabButtons[tdef.id] = tb
	tabLabels[tdef.id] = tLbl
	tabIconColors[tdef.id] = { frame = ic, label = tdef.label }
	bindButton("Tab_" .. tdef.id, tb, "SheetTab", nil, nil, function()
		clientBus:Fire({ type = "PlayUiTap" })
		activeTab = tdef.id
		renderSheet()
	end)
end

-- =====================================================================
-- 5. Bottom-Center Cozy Context Action Pill (Mobile Safe Area)
-- =====================================================================
local contextPill = makeButton(hudGui, "Action", PALETTE.CREAM, 0.06, 999, 12)
contextPill.Name = "ContextActionPill"
contextPill.AnchorPoint = Vector2.new(0.5, 1)
contextPill.Position = UDim2.new(0.5, 0, 1, -18)
contextPill.Size = UDim2.fromOffset(172, 44)
contextPill.TextSize = 13
contextPill.TextColor3 = PALETTE.INK
contextPill.Visible = false
attachSiblingShadow(hudGui, contextPill, 999, 8, 3, 0.84)

local contextIconHolder = Instance.new("Frame")
contextIconHolder.Name = "ContextIconHolder"
contextIconHolder.AnchorPoint = Vector2.new(0, 0.5)
contextIconHolder.Position = UDim2.new(0, 16, 0.5, 0)
contextIconHolder.Size = UDim2.fromOffset(16, 16)
contextIconHolder.BackgroundTransparency = 1
contextIconHolder.Active = false
contextIconHolder.ZIndex = 13
contextIconHolder.Parent = contextPill

local lastContextVisual = ""
local resolvedContext = "None"
updateContextPill = function()
	if photoMode or sheetOpen then
		contextPill.Visible = false
		return
	end
	local iconId = "Sparkle"
	local iconCol = PALETTE.INK
	if fishingCtx == "Bite" then
		resolvedContext = "FishBite"
		contextPill.Text = "    Reel In!"
		contextPill.BackgroundColor3 = PALETTE.MINT
		contextPill.TextColor3 = PALETTE.INK
		contextPill.Visible = true
		iconId = "Fish"
		iconCol = PALETTE.INK
	elseif fishingCtx == "Waiting" then
		resolvedContext = "FishWait"
		contextPill.Text = "    Cancel Cast"
		contextPill.BackgroundColor3 = PALETTE.CREAM
		contextPill.TextColor3 = PALETTE.INK
		contextPill.Visible = true
		iconId = "Fish"
		iconCol = PALETTE.TEAL
	elseif traversalCtx == "Gliding" then
		resolvedContext = "Gliding"
		contextPill.Text = "    Stow Glider"
		contextPill.BackgroundColor3 = PALETTE.CREAM
		contextPill.TextColor3 = PALETTE.INK
		contextPill.Visible = true
		iconId = "Glider"
		iconCol = PALETTE.CORAL
	elseif traversalCtx == "Kayak" then
		resolvedContext = "Kayak"
		contextPill.Text = "    Exit Kayak"
		contextPill.BackgroundColor3 = PALETTE.CREAM
		contextPill.TextColor3 = PALETTE.INK
		contextPill.Visible = true
		iconId = "Kayak"
		iconCol = PALETTE.TEAL
	elseif traversalCtx == "Sitting" then
		resolvedContext = "Sitting"
		contextPill.Text = "    Stand Up"
		contextPill.BackgroundColor3 = PALETTE.CREAM
		contextPill.TextColor3 = PALETTE.INK
		contextPill.Visible = true
		iconId = "Bench"
		iconCol = PALETTE.AMBER
	elseif traversalCtx == "CanGlide" then
		resolvedContext = "CanGlide"
		contextPill.Text = "    Deploy Glider"
		contextPill.BackgroundColor3 = PALETTE.AMBER
		contextPill.TextColor3 = PALETTE.CREAM_TEXT
		contextPill.Visible = true
		iconId = "Glider"
		iconCol = PALETTE.CREAM_TEXT
	else
		resolvedContext = "None"
		contextPill.Visible = false
		return
	end
	local key = resolvedContext .. "_" .. iconId
	if lastContextVisual ~= key then
		lastContextVisual = key
		for _, ch in ipairs(contextIconHolder:GetChildren()) do
			ch:Destroy()
		end
		IconCatalog.AttachIcon(contextIconHolder, iconId, 16, iconCol, 14)
	end
end

bindButton("ContextActionPill", contextPill, "Context", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	if InteractionRegistry.TestMode then
		assert(resolvedContext ~= "None", "ContextActionPill clicked when context is None")
		return
	end
	if resolvedContext == "FishBite" or resolvedContext == "FishWait" then
		clientBus:Fire({ type = "FishingButtonPressed" })
	elseif traversalCtx ~= "None" then
		clientBus:Fire({ type = "ContextButtonPressed", context = traversalCtx })
	end
end)

-- =====================================================================
-- 6. Cozy Photo Mode Capsule & Tap-to-Restore Catcher
-- =====================================================================
local photoBar = Instance.new("Frame")
photoBar.Name = "PhotoBar"
photoBar.AnchorPoint = Vector2.new(0.5, 1)
photoBar.Position = UDim2.new(0.5, 0, 1, -12)
photoBar.Size = UDim2.fromOffset(348, 134)
photoBar.BackgroundColor3 = PALETTE.CREAM
photoBar.BackgroundTransparency = 0.05
photoBar.Active = true
photoBar.Visible = false
photoBar.ZIndex = 18
addCorner(photoBar, 20)
addStroke(photoBar, 0.25, PALETTE.BORDER, 1.5)
addWarmGradient(photoBar)
photoBar.Parent = hudGui
local photoShadow = attachSiblingShadow(hudGui, photoBar, 22, 10, 4, 0.84)

local psScale = Instance.new("UIScale")
psScale.Parent = photoShadow
photoShadowScale = psScale

local pbScale = Instance.new("UIScale")
pbScale.Parent = photoBar
photoBarScale = pbScale
updateSheetGeometry()

local fovLbl = makeLabel(photoBar, "FOV 64°", 11, true, PALETTE.INK, 19)
fovLbl.Size = UDim2.fromOffset(66, 26)
fovLbl.Position = UDim2.fromOffset(50, 10)
local fovDown = makeButton(photoBar, "-", PALETTE.CREAM_SOFT, 0.04, 10, 22)
fovDown.Size = UDim2.fromOffset(32, 26)
fovDown.Position = UDim2.fromOffset(12, 10)
fovDown.TextSize = 15
local fovUp = makeButton(photoBar, "+", PALETTE.CREAM_SOFT, 0.04, 10, 22)
fovUp.Size = UDim2.fromOffset(32, 26)
fovUp.Position = UDim2.fromOffset(120, 10)
fovUp.TextSize = 15

local blurLbl = makeLabel(photoBar, "Blur 25%", 11, true, PALETTE.INK, 19)
blurLbl.Size = UDim2.fromOffset(72, 26)
blurLbl.Position = UDim2.fromOffset(216, 10)
local blurDown = makeButton(photoBar, "-", PALETTE.CREAM_SOFT, 0.04, 10, 22)
blurDown.Size = UDim2.fromOffset(32, 26)
blurDown.Position = UDim2.fromOffset(178, 10)
blurDown.TextSize = 15
local blurUp = makeButton(photoBar, "+", PALETTE.CREAM_SOFT, 0.04, 10, 22)
blurUp.Size = UDim2.fromOffset(32, 26)
blurUp.Position = UDim2.fromOffset(298, 10)
blurUp.TextSize = 15

local filterRow = Instance.new("Frame")
filterRow.BackgroundTransparency = 1
filterRow.Active = false
filterRow.Position = UDim2.fromOffset(12, 46)
filterRow.Size = UDim2.new(1, -24, 0, 32)
filterRow.ZIndex = 19
filterRow.Parent = photoBar
local fl = Instance.new("UIGridLayout")
fl.CellSize = UDim2.new(0.235, 0, 0, 30)
fl.CellPadding = UDim2.fromOffset(6, 0)
fl.SortOrder = Enum.SortOrder.LayoutOrder
fl.Parent = filterRow

local filterBtns: { [string]: TextButton } = {}
local function refreshPhotoControls()
	fovLbl.Text = string.format("FOV %d°", math.round(photoFOV))
	blurLbl.Text = string.format("Blur %d%%", math.round(photoBlur * 100))
	for fid, fb in pairs(filterBtns) do
		local sel = (fid == photoFilterId)
		fb.BackgroundColor3 = if sel then PALETTE.AMBER else PALETTE.CARD
		fb.TextColor3 = if sel then PALETTE.CREAM_TEXT else PALETTE.INK
	end
end

for fIdx, fdef in ipairs(GameConfig.PhotoFilters) do
	local fb = makeButton(filterRow, fdef.label, PALETTE.CARD, 0.06, 12, 22)
	fb.LayoutOrder = fIdx
	fb.TextSize = 11
	filterBtns[fdef.id] = fb
	bindButton("Photo_Filter_" .. fdef.id, fb, "Photo", nil, nil, function()
		clientBus:Fire({ type = "PlayUiTap" })
		photoFilterId = fdef.id
		clientBus:Fire({ type = "SetPhotoFilter", id = fdef.id })
		refreshPhotoControls()
	end)
end

bindButton("Photo_FovDown", fovDown, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	photoFOV = math.clamp(photoFOV - 5, 35, 85)
	clientBus:Fire({ type = "SetPhotoFOV", value = photoFOV })
	refreshPhotoControls()
end)
bindButton("Photo_FovUp", fovUp, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	photoFOV = math.clamp(photoFOV + 5, 35, 85)
	clientBus:Fire({ type = "SetPhotoFOV", value = photoFOV })
	refreshPhotoControls()
end)
bindButton("Photo_BlurDown", blurDown, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	photoBlur = math.clamp(photoBlur - 0.15, 0, 1)
	clientBus:Fire({ type = "SetPhotoBlur", value = photoBlur })
	refreshPhotoControls()
end)
bindButton("Photo_BlurUp", blurUp, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	photoBlur = math.clamp(photoBlur + 0.15, 0, 1)
	clientBus:Fire({ type = "SetPhotoBlur", value = photoBlur })
	refreshPhotoControls()
end)

local skyCycleBtn = makeButton(photoBar, "Sky", PALETTE.CARD, 0.06, 12, 22)
skyCycleBtn.Size = UDim2.fromOffset(58, 36)
skyCycleBtn.Position = UDim2.fromOffset(12, 88)
skyCycleBtn.TextSize = 11

local seasonCycleBtn = makeButton(photoBar, "Season", PALETTE.CARD, 0.06, 12, 22)
seasonCycleBtn.Size = UDim2.fromOffset(66, 36)
seasonCycleBtn.Position = UDim2.fromOffset(76, 88)
seasonCycleBtn.TextSize = 11

local shutterBtn = makeButton(photoBar, "Snap", PALETTE.MINT, 0.04, 12, 22)
shutterBtn.Size = UDim2.fromOffset(60, 36)
shutterBtn.Position = UDim2.fromOffset(148, 88)
shutterBtn.TextColor3 = PALETTE.INK
shutterBtn.TextSize = 12

local hideBarBtn = makeButton(photoBar, "Hide", PALETTE.CREAM_SOFT, 0.04, 12, 22)
hideBarBtn.Size = UDim2.fromOffset(58, 36)
hideBarBtn.Position = UDim2.fromOffset(214, 88)
hideBarBtn.TextSize = 11

local exitPhotoBtn = makeButton(photoBar, "Done", PALETTE.CORAL, 0.04, 12, 22)
exitPhotoBtn.Size = UDim2.fromOffset(58, 36)
exitPhotoBtn.Position = UDim2.fromOffset(278, 88)
exitPhotoBtn.TextColor3 = PALETTE.CREAM_TEXT
exitPhotoBtn.TextSize = 12

local restoreCatcher = Instance.new("TextButton")
restoreCatcher.Name = "PhotoRestoreCatcher"
restoreCatcher.AutoButtonColor = false
restoreCatcher.Active = true
restoreCatcher.Selectable = true
pcall(function()
	(restoreCatcher :: any).Interactable = true
end)
restoreCatcher.Size = UDim2.fromScale(1, 1)
restoreCatcher.BackgroundTransparency = 1
restoreCatcher.Text = ""
restoreCatcher.Visible = false
restoreCatcher.ZIndex = 20
restoreCatcher.Parent = hudGui

local hideHintPill = Instance.new("Frame")
hideHintPill.Name = "PhotoHideHintPill"
hideHintPill.AnchorPoint = Vector2.new(0.5, 1)
hideHintPill.Position = UDim2.new(0.5, 0, 1, -18)
hideHintPill.Size = UDim2.fromOffset(292, 32)
hideHintPill.BackgroundColor3 = PALETTE.CREAM
hideHintPill.BackgroundTransparency = 0.14
hideHintPill.Active = false
hideHintPill.ZIndex = 21
addCorner(hideHintPill, 999)
addStroke(hideHintPill, 0.35, PALETTE.BORDER, 1.0)
hideHintPill.Parent = restoreCatcher

local hideHint = makeLabel(hideHintPill, "HUD Hidden · Tap anywhere to show camera bar", 12, true, PALETTE.INK, 22)
hideHint.Size = UDim2.fromScale(1, 1)

bindButton("Photo_SkyCycle", skyCycleBtn, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	local cur = currentProfile.preferences.atmosphere
	local idx = table.find(GameConfig.AtmosphereOrder, cur) or 1
	local nextId = GameConfig.AtmosphereOrder[(idx % #GameConfig.AtmosphereOrder) + 1]
	updatePref({ atmosphere = nextId })
	clientBus:Fire({ type = "SetAtmosphere", id = nextId })
	showToast("Atmosphere", GameConfig.AtmospherePresets[nextId].label)
end)

bindButton("Photo_SeasonCycle", seasonCycleBtn, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	local cur = currentProfile.preferences.season or "Summer"
	local sList = { "Spring", "Summer", "Autumn", "Winter" }
	local idx = table.find(sList, cur) or 1
	local nextId = sList[(idx % #sList) + 1]
	updatePref({ season = nextId })
	clientBus:Fire({ type = "SetSeason", id = nextId })
	showToast("Season", GameConfig.Seasons[nextId].label)
end)

bindButton("Photo_Snap", shutterBtn, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayShutter" })
	if InteractionRegistry.TestMode then
		return
	end
	fireProgression({ action = "PostcardSnap" })
	veil.BackgroundColor3 = PALETTE.WARM_WHITE
	veil.BackgroundTransparency = 0.28
	veil.Visible = true
	welcomeBox.Visible = false
	local flash = TweenService:Create(veil, TweenInfo.new(0.28, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	})
	flash:Play()
	flash.Completed:Connect(function()
		veil.Visible = false
		veil.BackgroundColor3 = PALETTE.WARM_WHITE
	end)
end)

bindButton("Photo_Hide", hideBarBtn, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	photoBarHidden = true
	photoBar.Visible = false
	restoreCatcher.Visible = true
	hideHintPill.BackgroundTransparency = 0.14
	hideHint.TextTransparency = 0
	if not InteractionRegistry.TestMode then
		task.delay(1.8, function()
			if photoBarHidden then
				TweenService:Create(hideHintPill, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
				TweenService:Create(hideHint, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			end
		end)
	end
end)

bindButton("PhotoRestoreCatcher", restoreCatcher, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	photoBarHidden = false
	restoreCatcher.Visible = false
	photoBar.Visible = photoMode
end)

bindButton("Photo_Done", exitPhotoBtn, "Photo", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	clientBus:Fire({ type = "ExitPhotoMode" })
end)

bindButton("MenuBtn", menuBtn, "HUD", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	if photoMode then
		clientBus:Fire({ type = "ExitPhotoMode" })
		photoMode = false
		photoBarHidden = false
		photoBar.Visible = false
		restoreCatcher.Visible = false
		biomePill.Visible = true
		utilityBar.Visible = true
	end
	local wantOpen = not sheetOpen
	setSheetVisible(wantOpen)
	if wantOpen then
		renderSheet()
	end
	updateContextPill()
end)

bindButton("CloseSheetBtn", closeSheetBtn, "SheetTab", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	setSheetVisible(false)
	updateContextPill()
end)

bindButton("PovBtn", povBtn, "HUD", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	clientBus:Fire({ type = "ToggleCameraView" })
end)

bindButton("PhotoQuickBtn", photoQuickBtn, "HUD", nil, nil, function()
	clientBus:Fire({ type = "PlayUiTap" })
	setSheetVisible(false, true)
	clientBus:Fire({ type = "EnterPhotoMode" })
end)

-- =====================================================================
-- 7. Signal Listeners, Test Controls & Live Biome / Season Header Loop
-- =====================================================================
local firstHintTriggered = false
dataSyncRemote.OnClientEvent:Connect(function(profile: any)
	if type(profile) == "table" then
		currentProfile = profile
		if profile.seenFirstHint == false and not firstHintTriggered and not InteractionRegistry.TestMode then
			firstHintTriggered = true
			task.delay(3.2, function()
				if not InteractionRegistry.TestMode then
					showToast("Welcome to Solstice Fjord", "Fish at the bridge, explore the trails, and earn coins for your cabin.")
					fireProgression({ action = "MarkFirstHintSeen" })
				end
			end)
		end
		if sheetOpen then
			scheduleRender()
		end
	end
end)
dataSyncRemote:FireServer()

prefRemote.OnClientEvent:Connect(function(res: any)
	if type(res) == "table" and res.ok == false then
		warn("[SolsticeFjord][PreferenceUpdate]", tostring(res.reason))
		showToast("Setting Failed", tostring(res.reason or "Could not save setting"))
	end
end)

fastTravelRemote.OnClientEvent:Connect(function(res: any)
	if type(res) == "table" and res.ok == false then
		travelToken += 1
		veil.Visible = false
		warn("[SolsticeFjord][FastTravel]", tostring(res.reason))
		showToast("Fast Travel", tostring(res.reason or "Unable to travel right now"))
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
	elseif msg.type == "ShowToast" and type(msg.title) == "string" then
		showToast(msg.title, tostring(msg.subtitle or ""))
	elseif msg.type == "OpenJournalCozyKit" then
		activeTab = "Journal"
		activeJournalTab = "CozyKit"
		setSheetVisible(true)
		renderSheet()
		updateContextPill()
	end
end)

local function exitPhotoIfActive()
	if photoMode then
		clientBus:Fire({ type = "ExitPhotoMode" })
		photoMode = false
		photoBarHidden = false
		photoBar.Visible = false
		restoreCatcher.Visible = false
		biomePill.Visible = true
		utilityBar.Visible = true
	end
end

InteractionRegistry.Controls = {
	OpenSheet = function()
		exitPhotoIfActive()
		setSheetVisible(true, true)
		renderSheet()
		updateContextPill()
	end,
	CloseSheet = function()
		setSheetVisible(false, true)
		updateContextPill()
	end,
	SelectTab = function(tabId: any)
		exitPhotoIfActive()
		activeTab = tabId
		setSheetVisible(true, true)
		renderSheet()
		updateContextPill()
	end,
	SelectJournalTab = function(subId: any)
		exitPhotoIfActive()
		activeTab = "Journal"
		activeJournalTab = subId
		setSheetVisible(true, true)
		renderSheet()
		updateContextPill()
	end,
	SetTestContext = function(kind: string)
		setSheetVisible(false, true)
		exitPhotoIfActive()
		if kind == "FishBite" then
			fishingCtx = "Bite"
			traversalCtx = "None"
		elseif kind == "FishWait" then
			fishingCtx = "Waiting"
			traversalCtx = "None"
		else
			fishingCtx = "Idle"
			traversalCtx = kind
		end
		updateContextPill()
	end,
	ResetTestContext = function()
		fishingCtx = "Idle"
		traversalCtx = "None"
		updateContextPill()
	end,
	EnterPhotoMode = function()
		setSheetVisible(false, true)
		clientBus:Fire({ type = "EnterPhotoMode" })
	end,
	ExitPhotoMode = function()
		clientBus:Fire({ type = "ExitPhotoMode" })
	end,
	IsPhotoMode = function()
		return photoMode
	end,
	HideToast = function()
		toastVersion += 1
		toastFrame.Visible = false
	end,
	SetPhotoHidden = function(hidden: boolean)
		photoBarHidden = hidden
		photoBar.Visible = photoMode and not hidden
		restoreCatcher.Visible = photoMode and hidden
	end,
	GetHudGui = function()
		return hudGui
	end,
	GetArrivalGui = function()
		return arrivalGui
	end,
	GetArrivalVeil = function()
		return veil
	end,
	GetWelcomeBox = function()
		return welcomeBox
	end,
	GetSheetBody = function()
		return sheetBody
	end,
	GetBiomePill = function()
		return biomePill
	end,
	GetUtilityBar = function()
		return utilityBar
	end,
	GetContextPill = function()
		return contextPill
	end,
	GetPhotoBar = function()
		return photoBar
	end,
	GetCameraView = function()
		return cameraView
	end,
	SetCameraView = function(mode: "Third" | "First")
		if cameraView ~= mode then
			clientBus:Fire({ type = "ToggleCameraView" })
		end
	end,
	SnapshotProfile = function()
		local p = currentProfile.preferences
		local audioCopy: { [string]: number } = {}
		for k, v in pairs(p.audio) do
			audioCopy[k] = v
		end
		return {
			atmosphere = p.atmosphere,
			season = p.season,
			weather = p.weather,
			graphics = p.graphics,
			audioMuted = p.audioMuted,
			musicMuted = p.musicMuted == true,
			audio = audioCopy,
			cameraView = cameraView,
		}
	end,
	RestoreProfile = function(snap: any)
		if type(snap) ~= "table" then
			return
		end
		updatePref({
			atmosphere = snap.atmosphere,
			season = snap.season,
			weather = snap.weather,
			graphics = snap.graphics,
			audioMuted = snap.audioMuted,
			musicMuted = snap.musicMuted,
			audio = snap.audio,
		})
		clientBus:Fire({ type = "SetAtmosphere", id = snap.atmosphere })
		clientBus:Fire({ type = "SetSeason", id = snap.season })
		clientBus:Fire({ type = "SetWeather", id = snap.weather })
		clientBus:Fire({ type = "SetGraphics", id = snap.graphics })
		clientBus:Fire({ type = "SetAudioMuted", muted = snap.audioMuted })
		clientBus:Fire({ type = "SetMusicMuted", muted = snap.musicMuted == true })
		if type(snap.audio) == "table" then
			for k, v in pairs(snap.audio) do
				clientBus:Fire({ type = "SetAudioChannel", channel = k, value = v })
			end
		end
		if snap.cameraView and cameraView ~= snap.cameraView then
			clientBus:Fire({ type = "ToggleCameraView" })
		end
	end,
}
InteractionRegistry.Ready = true
InteractionRegistry.RegisterClientModule("GlassHUD")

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
		biomePill.BackgroundTransparency = 0.08
		biomeText.TextTransparency = 0
		biomeStroke.Transparency = 0.25
	else
		local idleSec = os.clock() - lastBiomeChangeTime
		if idleSec > 5.0 and not sheetOpen then
			biomePill.BackgroundTransparency = 0.28
			biomeText.TextTransparency = 0.14
			biomeStroke.Transparency = 0.42
		end
	end
	biomeText.Text = string.format("%s · %dm · %s", bName, elev, currentSeasonLabel)
end)
