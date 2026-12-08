--!strict
-- RewardCatalog.luau
-- Shared catalog & relaxed coin economy for Phase 3 (Round 3):
-- Server-authoritative Coins, 6 Cabin Decor slots, 3 Holdables, 4 Fishing Rods,
-- 4 Kayak Finishes, 4 Cozy Emotes, and 12 Daily Gentle Suggestions.

local RewardCatalog = {}

RewardCatalog.CoinRewards = {
	FishByRarity = {
		Common = 10,
		Uncommon = 20,
		Rare = 40,
		Legendary = 75,
	} :: { [string]: number },
	FirstSpeciesBonus = 15,
	ViewpointDiscovery = 25,
	PostcardStamp = 20,
	FirstActivity = 20,
	DailySuggestion = 30,
}

RewardCatalog.FirstActivities = {
	"Kayak",
	"Glider",
	"Bench",
	"Campfire",
	"Fishing",
}

export type CabinDecorDef = {
	id: string,
	name: string,
	cost: number,
	slot: string,
	desc: string,
}

RewardCatalog.CabinDecor = {
	{ id = "Rug", name = "Woven Fjord Rug", cost = 30, slot = "Rug", desc = "Warm coral & cream woven rug for the cabin floor." },
	{ id = "Lantern", name = "Hanging Amber Lantern", cost = 35, slot = "Lantern", desc = "Soft warm overhead lantern inside the cabin." },
	{ id = "Plant", name = "Cedar Potted Ferns", cost = 30, slot = "Plant", desc = "Lush potted woodland ferns by the doorway." },
	{ id = "Shelf", name = "Pinewood Curio Shelf", cost = 45, slot = "Shelf", desc = "Timber wall shelf with ceramic mugs & field books." },
	{ id = "Trophy", name = "Explorer's Brass Compass", cost = 60, slot = "Trophy", desc = "Carved keepsake stand celebrating your travels." },
	{ id = "FishTank", name = "Living Fjord Fish Tank", cost = 80, slot = "FishTank", desc = "Glass aquarium showcasing fish you have caught." },
} :: { CabinDecorDef }

RewardCatalog.CabinDecorById = {} :: { [string]: CabinDecorDef }
for _, d in ipairs(RewardCatalog.CabinDecor) do
	RewardCatalog.CabinDecorById[d.id] = d
end

export type HoldableDef = {
	id: string,
	name: string,
	cost: number,
	desc: string,
}

RewardCatalog.Holdables = {
	{ id = "TeaCup", name = "Warm Herbal Tea Cup", cost = 35, desc = "Cozy cream mug with gentle rising steam." },
	{ id = "TrailLantern", name = "Brass Trail Lantern", cost = 45, desc = "Portable warm lantern for twilight valley walks." },
	{ id = "FieldJournal", name = "Leather Field Journal", cost = 40, desc = "Cream-bound notebook carried along the trails." },
} :: { HoldableDef }

RewardCatalog.HoldablesById = {} :: { [string]: HoldableDef }
for _, h in ipairs(RewardCatalog.Holdables) do
	RewardCatalog.HoldablesById[h.id] = h
end

export type RodFinishDef = {
	id: string,
	name: string,
	cost: number,
	rodColor: Color3,
	bobberColor: Color3,
	mat: Enum.Material,
	desc: string,
}

RewardCatalog.FishingRods = {
	{
		id = "CedarClassic",
		name = "Cedar Classic Rod",
		cost = 0,
		rodColor = Color3.fromRGB(132, 86, 52),
		bobberColor = Color3.fromRGB(236, 98, 72),
		mat = Enum.Material.Wood,
		desc = "Classic warm mountain cedar rod & coral bobber.",
	},
	{
		id = "SakuraBlossom",
		name = "Sakura Blossom Rod",
		cost = 45,
		rodColor = Color3.fromRGB(232, 166, 186),
		bobberColor = Color3.fromRGB(248, 206, 220),
		mat = Enum.Material.SmoothPlastic,
		desc = "Delicate spring blossom pink timber finish.",
	},
	{
		id = "GoldenBirch",
		name = "Golden Birch Rod",
		cost = 55,
		rodColor = Color3.fromRGB(224, 174, 96),
		bobberColor = Color3.fromRGB(246, 202, 108),
		mat = Enum.Material.WoodPlanks,
		desc = "Polished sunlit amber birch & golden bobber.",
	},
	{
		id = "GlacierCrystal",
		name = "Glacier Crystal Rod",
		cost = 65,
		rodColor = Color3.fromRGB(158, 214, 232),
		bobberColor = Color3.fromRGB(198, 238, 250),
		mat = Enum.Material.Glass,
		desc = "Cool alpine ice-teal finish from Solstice Summit.",
	},
} :: { RodFinishDef }

RewardCatalog.FishingRodsById = {} :: { [string]: RodFinishDef }
for _, r in ipairs(RewardCatalog.FishingRods) do
	RewardCatalog.FishingRodsById[r.id] = r
end

export type KayakFinishDef = {
	id: string,
	name: string,
	cost: number,
	hullColor: Color3,
	trimColor: Color3,
	cushionColor: Color3,
	desc: string,
}

RewardCatalog.KayakFinishes = {
	{
		id = "WarmCedar",
		name = "Warm Cedar",
		cost = 0,
		hullColor = Color3.fromRGB(142, 82, 46),
		trimColor = Color3.fromRGB(108, 60, 34),
		cushionColor = Color3.fromRGB(204, 178, 138),
		desc = "Hand-oiled valley cedar hull & woven cream cushion.",
	},
	{
		id = "CoastalTeal",
		name = "Coastal Teal",
		cost = 40,
		hullColor = Color3.fromRGB(84, 148, 152),
		trimColor = Color3.fromRGB(62, 114, 118),
		cushionColor = Color3.fromRGB(242, 232, 212),
		desc = "Calming fjord sea-teal finish with soft linen backrest.",
	},
	{
		id = "SunsetCoral",
		name = "Sunset Coral",
		cost = 45,
		hullColor = Color3.fromRGB(214, 118, 94),
		trimColor = Color3.fromRGB(168, 86, 66),
		cushionColor = Color3.fromRGB(248, 224, 178),
		desc = "Terracotta-coral hull reflecting Golden Cove waves.",
	},
	{
		id = "StarlitIndigo",
		name = "Starlit Indigo",
		cost = 55,
		hullColor = Color3.fromRGB(66, 86, 134),
		trimColor = Color3.fromRGB(48, 64, 102),
		cushionColor = Color3.fromRGB(228, 234, 246),
		desc = "Quiet twilight navy hull for moonlit paddles.",
	},
} :: { KayakFinishDef }

RewardCatalog.KayakFinishesById = {} :: { [string]: KayakFinishDef }
for _, k in ipairs(RewardCatalog.KayakFinishes) do
	RewardCatalog.KayakFinishesById[k.id] = k
end

export type EmoteDef = {
	id: string,
	name: string,
	cost: number,
	desc: string,
}

RewardCatalog.Emotes = {
	{ id = "Wave", name = "Friendly Wave", cost = 20, desc = "Share a warm wave along the bridge or trails." },
	{ id = "SitAnywhere", name = "Sit Anywhere", cost = 30, desc = "Settle down peacefully to rest anywhere in the fjord." },
	{ id = "Stargaze", name = "Stargaze", cost = 35, desc = "Gaze calmly upward at sunset clouds, stars & aurora." },
	{ id = "CheersTea", name = "Cheers with Tea", cost = 40, desc = "Raise a steaming mug with a gentle bell chime." },
} :: { EmoteDef }

RewardCatalog.EmotesById = {} :: { [string]: EmoteDef }
for _, e in ipairs(RewardCatalog.Emotes) do
	RewardCatalog.EmotesById[e.id] = e
end

export type DailyDef = {
	id: string,
	title: string,
	kind: "Visit" | "FishBiome" | "Postcard" | "Activity",
	target: string,
	reward: number,
}

RewardCatalog.DailyPool = {
	{ id = "visit_lighthouse", title = "Watch the view from Headland Lighthouse", kind = "Visit", target = "lighthouse", reward = 30 },
	{ id = "fish_waterfall", title = "Catch a fish at Emerald Waterfall Basin", kind = "FishBiome", target = "Waterfall", reward = 30 },
	{ id = "photo_bridge", title = "Stamp a postcard at Solstice River Bridge", kind = "Postcard", target = "bridge", reward = 30 },
	{ id = "visit_hotspring", title = "Relax by Frostpeak Hot Spring", kind = "Visit", target = "hotspring", reward = 30 },
	{ id = "glide_summit", title = "Launch the glider from Glacier Summit", kind = "Activity", target = "Glider", reward = 30 },
	{ id = "kayak_cove", title = "Paddle a kayak along the bay or river", kind = "Activity", target = "Kayak", reward = 30 },
	{ id = "fish_ocean", title = "Catch a fish in Golden Cove ocean waters", kind = "FishBiome", target = "Ocean", reward = 30 },
	{ id = "photo_camp", title = "Stamp a postcard at Whispering Pine Camp", kind = "Postcard", target = "camp", reward = 30 },
	{ id = "bench_rest", title = "Take a peaceful seat on any scenic bench", kind = "Activity", target = "Bench", reward = 30 },
	{ id = "campfire_warm", title = "Kindle or tend a cozy valley campfire", kind = "Activity", target = "Campfire", reward = 30 },
	{ id = "fish_river", title = "Catch a fish from the Solstice River", kind = "FishBiome", target = "River", reward = 30 },
	{ id = "photo_summit", title = "Stamp a postcard at Solstice Glacier Summit", kind = "Postcard", target = "summit", reward = 30 },
} :: { DailyDef }

RewardCatalog.FishTankColors = {
	fjord_salmon = Color3.fromRGB(204, 218, 232),
	rainbow_trout = Color3.fromRGB(168, 212, 182),
	solstice_sturgeon = Color3.fromRGB(148, 174, 198),
	golden_mackerel = Color3.fromRGB(242, 196, 98),
	coastal_seabass = Color3.fromRGB(134, 168, 178),
	amber_flounder = Color3.fromRGB(218, 164, 108),
	starlit_moonjelly = Color3.fromRGB(186, 158, 238),
	emerald_grayling = Color3.fromRGB(118, 196, 162),
	glacial_char = Color3.fromRGB(238, 148, 134),
	sunset_koi = Color3.fromRGB(244, 138, 78),
	silver_smelt = Color3.fromRGB(224, 234, 244),
	twilight_lanternfish = Color3.fromRGB(164, 146, 224),
} :: { [string]: Color3 }

function RewardCatalog.GetTodayKey(): number
	return math.floor(os.time() / 86400)
end

function RewardCatalog.GetDailySuggestions(dayKey: number): { DailyDef }
	local n = #RewardCatalog.DailyPool
	local out: { DailyDef } = {}
	local used: { [number]: boolean } = {}
	for offset = 0, 2 do
		local idx = ((dayKey * 3 + offset * 4) % n) + 1
		while used[idx] do
			idx = (idx % n) + 1
		end
		used[idx] = true
		table.insert(out, RewardCatalog.DailyPool[idx])
	end
	return out
end

function RewardCatalog.FindUnlockItem(itemId: string): (string?, any?)
	if RewardCatalog.CabinDecorById[itemId] then
		return "CabinDecor", RewardCatalog.CabinDecorById[itemId]
	elseif RewardCatalog.HoldablesById[itemId] then
		return "Holdable", RewardCatalog.HoldablesById[itemId]
	elseif RewardCatalog.FishingRodsById[itemId] then
		return "Rod", RewardCatalog.FishingRodsById[itemId]
	elseif RewardCatalog.KayakFinishesById[itemId] then
		return "Kayak", RewardCatalog.KayakFinishesById[itemId]
	elseif RewardCatalog.EmotesById[itemId] then
		return "Emote", RewardCatalog.EmotesById[itemId]
	end
	return nil, nil
end

return RewardCatalog
