--!strict
-- IconCatalog.luau
-- Centralized cozy icon registry & clean non-interactive geometric placeholders.
-- Paste Creator Store / uploaded rbxassetid:// values into IconCatalog.CustomOverrides to swap any icon live.

local IconCatalog = {}

export type IconSlotInfo = {
	id: string,
	sizePx: number,
	usage: string,
	field: string,
}

IconCatalog.CustomOverrides = {
	Camera = nil :: string?,
	ViewToggle = nil :: string?,
	Menu = nil :: string?,
	Close = nil :: string?,
	LocationPin = nil :: string?,
	TabSeasons = nil :: string?,
	TabSky = nil :: string?,
	TabTravel = nil :: string?,
	TabFinds = nil :: string?,
	TabAudio = nil :: string?,
	SeasonSpring = nil :: string?,
	SeasonSummer = nil :: string?,
	SeasonAutumn = nil :: string?,
	SeasonWinter = nil :: string?,
	SeasonAuto = nil :: string?,
	Fish = nil :: string?,
	Viewpoint = nil :: string?,
	SoundOn = nil :: string?,
	SoundMuted = nil :: string?,
	MusicNote = nil :: string?,
	Glider = nil :: string?,
	Kayak = nil :: string?,
	Bench = nil :: string?,
	Sparkle = nil :: string?,
	Coin = nil :: string?,
	Postcard = nil :: string?,
	Cabin = nil :: string?,
	Aurora = nil :: string?,
	Emote = nil :: string?,
	Gift = nil :: string?,
}

IconCatalog.Slots = {
	{ id = "Camera", sizePx = 64, usage = "Top-right Photo Mode button", field = "IconCatalog.CustomOverrides.Camera" },
	{ id = "ViewToggle", sizePx = 64, usage = "Top-right 3P / 1P view indicator", field = "IconCatalog.CustomOverrides.ViewToggle" },
	{ id = "Menu", sizePx = 64, usage = "Top-right World Sheet menu button", field = "IconCatalog.CustomOverrides.Menu" },
	{ id = "Close", sizePx = 48, usage = "Bottom sheet close button", field = "IconCatalog.CustomOverrides.Close" },
	{ id = "LocationPin", sizePx = 48, usage = "Top-left location pill marker", field = "IconCatalog.CustomOverrides.LocationPin" },
	{ id = "TabSeasons", sizePx = 48, usage = "Seasons sheet tab icon", field = "IconCatalog.CustomOverrides.TabSeasons" },
	{ id = "TabSky", sizePx = 48, usage = "Sky & Weather sheet tab icon", field = "IconCatalog.CustomOverrides.TabSky" },
	{ id = "TabTravel", sizePx = 48, usage = "Fast Travel sheet tab icon", field = "IconCatalog.CustomOverrides.TabTravel" },
	{ id = "TabFinds", sizePx = 48, usage = "Journal & Cozy Kit tab icon", field = "IconCatalog.CustomOverrides.TabFinds" },
	{ id = "TabAudio", sizePx = 48, usage = "Audio & Graphics sheet tab icon", field = "IconCatalog.CustomOverrides.TabAudio" },
	{ id = "SeasonSpring", sizePx = 48, usage = "Spring Blossom card & toast accent", field = "IconCatalog.CustomOverrides.SeasonSpring" },
	{ id = "SeasonSummer", sizePx = 48, usage = "Golden Summer card & toast accent", field = "IconCatalog.CustomOverrides.SeasonSummer" },
	{ id = "SeasonAutumn", sizePx = 48, usage = "Autumn Fjord card & toast accent", field = "IconCatalog.CustomOverrides.SeasonAutumn" },
	{ id = "SeasonWinter", sizePx = 48, usage = "Winter Snow card & toast accent", field = "IconCatalog.CustomOverrides.SeasonWinter" },
	{ id = "SeasonAuto", sizePx = 48, usage = "4-Season Auto cycle button", field = "IconCatalog.CustomOverrides.SeasonAuto" },
	{ id = "Fish", sizePx = 48, usage = "Reel In context pill & Fish Log cards", field = "IconCatalog.CustomOverrides.Fish" },
	{ id = "Viewpoint", sizePx = 48, usage = "Discovery toasts & Viewpoints cards", field = "IconCatalog.CustomOverrides.Viewpoint" },
	{ id = "SoundOn", sizePx = 48, usage = "Audio mixer active speaker icon", field = "IconCatalog.CustomOverrides.SoundOn" },
	{ id = "SoundMuted", sizePx = 48, usage = "Audio mute toggle icon", field = "IconCatalog.CustomOverrides.SoundMuted" },
	{ id = "MusicNote", sizePx = 48, usage = "Calm Music mixer channel & mute", field = "IconCatalog.CustomOverrides.MusicNote" },
	{ id = "Glider", sizePx = 48, usage = "Deploy / Stow Glider context pill", field = "IconCatalog.CustomOverrides.Glider" },
	{ id = "Kayak", sizePx = 48, usage = "Exit Kayak context pill", field = "IconCatalog.CustomOverrides.Kayak" },
	{ id = "Bench", sizePx = 48, usage = "Stand Up bench context pill", field = "IconCatalog.CustomOverrides.Bench" },
	{ id = "Sparkle", sizePx = 48, usage = "Photo Snap, Welcome crest & highlights", field = "IconCatalog.CustomOverrides.Sparkle" },
	{ id = "Coin", sizePx = 48, usage = "Solstice Coins badge & rewards", field = "IconCatalog.CustomOverrides.Coin" },
	{ id = "Postcard", sizePx = 48, usage = "Landmark Postcards sub-tab", field = "IconCatalog.CustomOverrides.Postcard" },
	{ id = "Cabin", sizePx = 48, usage = "Whispering Pine Cabin Decor", field = "IconCatalog.CustomOverrides.Cabin" },
	{ id = "Aurora", sizePx = 48, usage = "Northern Lights Glacier finale", field = "IconCatalog.CustomOverrides.Aurora" },
	{ id = "Emote", sizePx = 48, usage = "Cozy Emotes row", field = "IconCatalog.CustomOverrides.Emote" },
	{ id = "Gift", sizePx = 48, usage = "Daily Gentle Suggestions card", field = "IconCatalog.CustomOverrides.Gift" },
} :: { IconSlotInfo }

local function makePart(
	parent: Instance,
	wScale: number,
	hScale: number,
	xScale: number,
	yScale: number,
	col: Color3,
	z: number,
	cornerPx: number?,
	rotDeg: number?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(xScale, yScale)
	f.Size = UDim2.fromScale(wScale, hScale)
	f.BackgroundColor3 = col
	f.BorderSizePixel = 0
	f.Active = false
	f.Rotation = rotDeg or 0
	f.ZIndex = z
	if cornerPx then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, cornerPx)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function makeRing(
	parent: Instance,
	wScale: number,
	hScale: number,
	xScale: number,
	yScale: number,
	col: Color3,
	z: number,
	cornerPx: number,
	thick: number
): Frame
	local f = makePart(parent, wScale, hScale, xScale, yScale, col, z, cornerPx, 0)
	f.BackgroundTransparency = 1
	local st = Instance.new("UIStroke")
	st.Color = col
	st.Thickness = thick
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = f
	return f
end

function IconCatalog.AttachIcon(
	parent: Instance,
	iconId: string,
	sizePx: number,
	color: Color3,
	zIndex: number,
	anchorPoint: Vector2?,
	position: UDim2?
): GuiObject
	local override = (IconCatalog.CustomOverrides :: { [string]: string? })[iconId]
	if override and override ~= "" then
		local img = Instance.new("ImageLabel")
		img.Name = "Icon_" .. iconId
		img.BackgroundTransparency = 1
		img.Active = false
		img.AnchorPoint = anchorPoint or Vector2.new(0.5, 0.5)
		img.Position = position or UDim2.fromScale(0.5, 0.5)
		img.Size = UDim2.fromOffset(sizePx, sizePx)
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = override
		img.ImageColor3 = color
		img.ZIndex = zIndex
		img.Parent = parent
		return img
	end

	local root = Instance.new("Frame")
	root.Name = "Icon_" .. iconId
	root.BackgroundTransparency = 1
	root.Active = false
	root.AnchorPoint = anchorPoint or Vector2.new(0.5, 0.5)
	root.Position = position or UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(sizePx, sizePx)
	root.ZIndex = zIndex
	root.Parent = parent

	if iconId == "Camera" then
		makeRing(root, 0.86, 0.64, 0.50, 0.56, color, zIndex, 4, 1.8)
		makePart(root, 0.32, 0.14, 0.36, 0.22, color, zIndex, 3, 0)
		makeRing(root, 0.36, 0.36, 0.50, 0.56, color, zIndex, 99, 1.8)
		makePart(root, 0.14, 0.14, 0.76, 0.38, color, zIndex, 99, 0)
	elseif iconId == "ViewToggle" then
		makeRing(root, 0.86, 0.52, 0.50, 0.50, color, zIndex, 99, 1.6)
		makePart(root, 0.30, 0.30, 0.50, 0.50, color, zIndex, 99, 0)
	elseif iconId == "Menu" then
		makePart(root, 0.78, 0.13, 0.50, 0.25, color, zIndex, 99, 0)
		makePart(root, 0.58, 0.13, 0.50, 0.50, color, zIndex, 99, 0)
		makePart(root, 0.78, 0.13, 0.50, 0.75, color, zIndex, 99, 0)
	elseif iconId == "Close" then
		makePart(root, 0.76, 0.15, 0.50, 0.50, color, zIndex, 99, 45)
		makePart(root, 0.76, 0.15, 0.50, 0.50, color, zIndex, 99, -45)
	elseif iconId == "LocationPin" then
		makeRing(root, 0.62, 0.62, 0.50, 0.38, color, zIndex, 99, 1.8)
		makePart(root, 0.22, 0.22, 0.50, 0.38, color, zIndex, 99, 0)
		makePart(root, 0.26, 0.26, 0.50, 0.72, color, zIndex, 2, 45)
	elseif iconId == "TabSeasons" or iconId == "SeasonSpring" then
		makePart(root, 0.44, 0.72, 0.52, 0.46, color, zIndex, 99, 28)
		makePart(root, 0.14, 0.45, 0.40, 0.64, color, zIndex, 99, 28)
	elseif iconId == "TabSky" or iconId == "SeasonSummer" then
		makePart(root, 0.48, 0.48, 0.50, 0.50, color, zIndex, 99, 0)
		makePart(root, 0.88, 0.12, 0.50, 0.50, color, zIndex, 99, 0)
		makePart(root, 0.12, 0.88, 0.50, 0.50, color, zIndex, 99, 0)
	elseif iconId == "SeasonAutumn" then
		makePart(root, 0.46, 0.46, 0.50, 0.42, color, zIndex, 3, 45)
		makePart(root, 0.14, 0.38, 0.50, 0.74, color, zIndex, 99, 0)
	elseif iconId == "SeasonWinter" then
		makePart(root, 0.82, 0.13, 0.50, 0.50, color, zIndex, 99, 0)
		makePart(root, 0.82, 0.13, 0.50, 0.50, color, zIndex, 99, 60)
		makePart(root, 0.82, 0.13, 0.50, 0.50, color, zIndex, 99, -60)
	elseif iconId == "SeasonAuto" or iconId == "Sparkle" then
		makePart(root, 0.18, 0.82, 0.50, 0.50, color, zIndex, 99, 0)
		makePart(root, 0.82, 0.18, 0.50, 0.50, color, zIndex, 99, 0)
		makePart(root, 0.34, 0.34, 0.50, 0.50, color, zIndex, 99, 45)
	elseif iconId == "TabTravel" or iconId == "Viewpoint" then
		makeRing(root, 0.84, 0.84, 0.50, 0.50, color, zIndex, 99, 1.7)
		makePart(root, 0.24, 0.52, 0.50, 0.50, color, zIndex, 99, 32)
		makePart(root, 0.20, 0.20, 0.50, 0.50, color, zIndex, 99, 0)
	elseif iconId == "TabFinds" then
		makeRing(root, 0.78, 0.70, 0.50, 0.50, color, zIndex, 3, 1.6)
		makePart(root, 0.12, 0.68, 0.50, 0.50, color, zIndex, 2, 0)
		makePart(root, 0.22, 0.10, 0.30, 0.42, color, zIndex, 2, 0)
		makePart(root, 0.22, 0.10, 0.70, 0.42, color, zIndex, 2, 0)
	elseif iconId == "TabAudio" or iconId == "MusicNote" then
		makePart(root, 0.32, 0.26, 0.34, 0.72, color, zIndex, 99, 0)
		makePart(root, 0.13, 0.54, 0.44, 0.44, color, zIndex, 2, 0)
		makePart(root, 0.36, 0.14, 0.58, 0.20, color, zIndex, 3, -10)
		makePart(root, 0.26, 0.22, 0.70, 0.64, color, zIndex, 99, 0)
		makePart(root, 0.12, 0.44, 0.77, 0.40, color, zIndex, 2, 0)
	elseif iconId == "Fish" then
		makePart(root, 0.58, 0.40, 0.56, 0.50, color, zIndex, 99, 0)
		makePart(root, 0.26, 0.26, 0.22, 0.50, color, zIndex, 2, 45)
	elseif iconId == "SoundOn" then
		makePart(root, 0.24, 0.34, 0.28, 0.50, color, zIndex, 3, 0)
		makePart(root, 0.30, 0.42, 0.42, 0.50, color, zIndex, 3, 45)
		makePart(root, 0.11, 0.42, 0.72, 0.50, color, zIndex, 99, 0)
		makePart(root, 0.11, 0.64, 0.88, 0.50, color, zIndex, 99, 0)
	elseif iconId == "SoundMuted" then
		makePart(root, 0.24, 0.34, 0.28, 0.50, color, zIndex, 3, 0)
		makePart(root, 0.44, 0.12, 0.72, 0.50, color, zIndex, 99, 45)
		makePart(root, 0.44, 0.12, 0.72, 0.50, color, zIndex, 99, -45)
	elseif iconId == "Glider" then
		makePart(root, 0.86, 0.26, 0.50, 0.36, color, zIndex, 4, -8)
		makePart(root, 0.14, 0.42, 0.50, 0.62, color, zIndex, 99, 0)
	elseif iconId == "Kayak" then
		makePart(root, 0.84, 0.24, 0.50, 0.62, color, zIndex, 99, 0)
		makePart(root, 0.14, 0.56, 0.52, 0.44, color, zIndex, 99, 32)
	elseif iconId == "Bench" then
		makePart(root, 0.80, 0.16, 0.50, 0.46, color, zIndex, 4, 0)
		makePart(root, 0.14, 0.36, 0.26, 0.68, color, zIndex, 3, 0)
		makePart(root, 0.14, 0.36, 0.74, 0.68, color, zIndex, 3, 0)
	elseif iconId == "Coin" then
		makeRing(root, 0.74, 0.74, 0.50, 0.50, color, zIndex, 99, 1.8)
		makePart(root, 0.14, 0.34, 0.50, 0.50, color, zIndex, 4, 0)
	elseif iconId == "Postcard" then
		makeRing(root, 0.84, 0.64, 0.50, 0.50, color, zIndex, 4, 1.8)
		makePart(root, 0.16, 0.16, 0.72, 0.36, color, zIndex, 99, 0)
		makePart(root, 0.34, 0.22, 0.38, 0.58, color, zIndex, 2, 0)
	elseif iconId == "Cabin" then
		makePart(root, 0.54, 0.13, 0.32, 0.32, color, zIndex, 4, -32)
		makePart(root, 0.54, 0.13, 0.68, 0.32, color, zIndex, 4, 32)
		makeRing(root, 0.60, 0.42, 0.50, 0.64, color, zIndex, 3, 1.8)
	elseif iconId == "Aurora" then
		makePart(root, 0.76, 0.12, 0.50, 0.28, color, zIndex, 99, -12)
		makePart(root, 0.66, 0.12, 0.48, 0.50, color, zIndex, 99, 10)
		makePart(root, 0.54, 0.10, 0.52, 0.72, color, zIndex, 99, -8)
	elseif iconId == "Emote" then
		makeRing(root, 0.76, 0.76, 0.50, 0.50, color, zIndex, 99, 1.8)
		makePart(root, 0.11, 0.11, 0.38, 0.42, color, zIndex, 99, 0)
		makePart(root, 0.11, 0.11, 0.62, 0.42, color, zIndex, 99, 0)
		makePart(root, 0.32, 0.10, 0.50, 0.64, color, zIndex, 99, 0)
	elseif iconId == "Gift" then
		makeRing(root, 0.70, 0.52, 0.50, 0.62, color, zIndex, 4, 1.8)
		makePart(root, 0.78, 0.14, 0.50, 0.36, color, zIndex, 3, 0)
		makePart(root, 0.14, 0.54, 0.50, 0.56, color, zIndex, 2, 0)
		makePart(root, 0.20, 0.12, 0.40, 0.22, color, zIndex, 99, -20)
		makePart(root, 0.20, 0.12, 0.60, 0.22, color, zIndex, 99, 20)
	else
		makePart(root, 0.56, 0.56, 0.50, 0.50, color, zIndex, 99, 0)
	end

	return root
end

return IconCatalog
