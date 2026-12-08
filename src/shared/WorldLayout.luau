--!strict
-- WorldLayout.luau
-- Single source of truth for landmarks, fast-travel anchors, boat docks, fishing spots, glider pads, and campfires.

local WorldLayout = {}

export type LandmarkDef = {
	id: string,
	name: string,
	subtitle: string,
	description: string,
	elevationMeters: number,
	position: Vector3,
	fastTravelPos: Vector3,
	fastTravelLookAt: Vector3,
	discoverRadius: number,
	biomeTag: string,
	mapNormX: number,
	mapNormY: number,
}

export type DockDef = {
	id: string,
	name: string,
	promptPos: Vector3,
	spawnCFrame: CFrame,
	waterY: number,
}

export type FishingSpotDef = {
	id: string,
	name: string,
	biome: "Ocean" | "River" | "Waterfall",
	position: Vector3,
	waterTarget: Vector3,
	promptRadius: number?,
}

export type CampfireDef = {
	id: string,
	name: string,
	position: Vector3,
}

local function toMapXY(x: number, z: number): (number, number)
	local nx = math.clamp((x + 240) / 520, 0.06, 0.94)
	local ny = math.clamp((z + 360) / 600, 0.06, 0.94)
	return nx, ny
end

local function makeLandmark(
	id: string,
	name: string,
	subtitle: string,
	description: string,
	elevationMeters: number,
	pos: Vector3,
	ftPos: Vector3,
	ftLook: Vector3,
	discoverRadius: number,
	biomeTag: string
): LandmarkDef
	local mx, my = toMapXY(pos.X, pos.Z)
	return {
		id = id,
		name = name,
		subtitle = subtitle,
		description = description,
		elevationMeters = elevationMeters,
		position = pos,
		fastTravelPos = ftPos,
		fastTravelLookAt = ftLook,
		discoverRadius = discoverRadius,
		biomeTag = biomeTag,
		mapNormX = mx,
		mapNormY = my,
	}
end

WorldLayout.Landmarks = {
	makeLandmark(
		"bridge",
		"Solstice River Bridge",
		"Grand Canyon Suspension Span",
		"Warm lantern light arches above a crystal river gorge flowing straight toward the glowing sunset horizon.",
		34,
		Vector3.new(0, 34, 0),
		Vector3.new(0, 37, 56),
		Vector3.new(-16, 36, -12),
		40,
		"River"
	),
	makeLandmark(
		"beach",
		"Golden Cove Pier",
		"Sunset Tidal Bay & Dock",
		"Timber pilings stretch across gentle waves where coastal sea breezes meet amber reflections on wet sand.",
		4,
		Vector3.new(-106, 4.5, 56),
		Vector3.new(-102, 7.0, 56),
		Vector3.new(-170, 5.5, 56),
		40,
		"Ocean"
	),
	makeLandmark(
		"lighthouse",
		"Headland Lighthouse",
		"Basalt Cape Overlook",
		"Perched high above crashing swells on dark coastal basalt, its sweeping lantern guides distant boats at dusk.",
		42,
		Vector3.new(-126, 42, 168),
		Vector3.new(-114, 45.5, 152),
		Vector3.new(-156, 45, 168),
		42,
		"Ocean"
	),
	makeLandmark(
		"waterfall",
		"Emerald Waterfall Basin",
		"Upper Gorge Lagoon",
		"A turquoise alpine pool plunges down mossy granite ledges, filling the canyon air with cool silver mist.",
		19,
		Vector3.new(146, 19.2, 24),
		Vector3.new(144, 24.0, 22),
		Vector3.new(134, 18, -10),
		44,
		"Waterfall"
	),
	makeLandmark(
		"camp",
		"Whispering Pine Camp",
		"Sheltered Meadow Clearing",
		"Cedar smoke drifts under towering evergreens beside a cozy trail cabin where fireflies gather after sunset.",
		16,
		Vector3.new(82, 16, 114),
		Vector3.new(72, 19.5, 106),
		Vector3.new(84, 18, 116),
		40,
		"Meadow"
	),
	makeLandmark(
		"timberline",
		"Timberline Switchbacks",
		"First Snowline Terrace",
		"Where emerald pines yield to powdered granite and frost-tipped branches overlooking the entire fjord valley.",
		74,
		Vector3.new(-38, 74, -148),
		Vector3.new(-36, 79.5, -140),
		Vector3.new(-90, 52, -60),
		38,
		"Alpine"
	),
	makeLandmark(
		"hotspring",
		"Frostpeak Hot Spring",
		"Geothermal Snow Basin",
		"Steaming azure mineral water nestled between quiet snowdrifts and a warm A-frame timber lodge.",
		118,
		Vector3.new(58, 118, -226),
		Vector3.new(60, 123.0, -210),
		Vector3.new(44, 118, -222),
		40,
		"Alpine"
	),
	makeLandmark(
		"summit",
		"Solstice Glacier Summit",
		"360° Overlook & Glider Deck",
		"Crisp high-altitude silence crowned by glacier ice and a timber launch ramp above the clouds and sea.",
		162,
		Vector3.new(164, 162, -268),
		Vector3.new(164, 167.0, -256),
		Vector3.new(60, 120, -120),
		42,
		"Glacier"
	),
} :: { LandmarkDef }

WorldLayout.LandmarkById = {} :: { [string]: LandmarkDef }
for _, lm in ipairs(WorldLayout.Landmarks) do
	WorldLayout.LandmarkById[lm.id] = lm
end

WorldLayout.BoatDocks = {
	{
		id = "GoldenCoveDock",
		name = "Golden Cove Kayak Dock",
		promptPos = Vector3.new(-150, 4.8, 56),
		spawnCFrame = CFrame.lookAt(Vector3.new(-156, 0.35, 66), Vector3.new(-210, 0.35, 66)),
		waterY = 0.0,
	},
	{
		id = "RiverGorgeDock",
		name = "Lower Gorge Kayak Dock",
		promptPos = Vector3.new(98, 4.2, 16),
		spawnCFrame = CFrame.lookAt(Vector3.new(92, 0.35, -2), Vector3.new(0, 0.35, 0)),
		waterY = 0.0,
	},
} :: { DockDef }

WorldLayout.FishingSpots = {
	{
		id = "BridgeWestBalcony",
		name = "Bridge West Balcony",
		biome = "River",
		position = Vector3.new(-10.5, 35.6, 0),
		waterTarget = Vector3.new(-24, 0, 0),
		promptRadius = 8.5,
	},
	{
		id = "BridgeEastBalcony",
		name = "Bridge East Balcony",
		biome = "River",
		position = Vector3.new(10.5, 35.6, 0),
		waterTarget = Vector3.new(24, 0, 0),
		promptRadius = 8.5,
	},
	{
		id = "GoldenCovePierEnd",
		name = "Golden Cove Pier End",
		biome = "Ocean",
		position = Vector3.new(-168, 6.0, 56),
		waterTarget = Vector3.new(-188, 0, 56),
		promptRadius = 11,
	},
	{
		id = "WaterfallBasinShore",
		name = "Emerald Lagoon Ledge",
		biome = "Waterfall",
		position = Vector3.new(146, 21.0, 14),
		waterTarget = Vector3.new(152, 18.0, -4),
		promptRadius = 11,
	},
} :: { FishingSpotDef }

WorldLayout.GliderPad = {
	id = "SummitLaunchDeck",
	name = "Summit Hang-Glider Ramp",
	position = Vector3.new(150, 165.0, -264),
	launchCFrame = CFrame.lookAt(Vector3.new(144, 169.0, -261), Vector3.new(0, 105, -90)),
}

WorldLayout.Campfires = {
	{ id = "PineCampFire", name = "Pine Camp Bonfire", position = Vector3.new(82, 16.4, 114) },
	{ id = "CoveDriftwoodFire", name = "Golden Cove Fire", position = Vector3.new(-92, 3.6, 70) },
	{ id = "TimberlineBrazier", name = "Timberline Brazier", position = Vector3.new(-38.8, 78.2, -148) },
	{ id = "FrostpeakHearth", name = "Frostpeak Lodge Hearth", position = Vector3.new(70, 121.2, -216.0) },
} :: { CampfireDef }

return WorldLayout
