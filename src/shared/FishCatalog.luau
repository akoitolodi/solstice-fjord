--!strict
-- FishCatalog.luau
-- 12 biome-specific fish & coastal treasures for relaxing pier, bridge, and waterfall fishing.

local FishCatalog = {}

export type FishDef = {
	id: string,
	name: string,
	biome: "Ocean" | "River" | "Waterfall" | "Any",
	rarity: "Common" | "Uncommon" | "Rare",
	minKg: number,
	maxKg: number,
	weight: number,
	note: string,
}

FishCatalog.Species = {
	{
		id = "fjord_salmon",
		name = "Fjord Silver Salmon",
		biome = "River",
		rarity = "Common",
		minKg = 1.4,
		maxKg = 4.6,
		weight = 26,
		note = "Shimmering silver scales catching the bridge lanterns above the gorge.",
	},
	{
		id = "rainbow_trout",
		name = "Canyon Rainbow Trout",
		biome = "River",
		rarity = "Common",
		minKg = 0.7,
		maxKg = 2.4,
		weight = 28,
		note = "Thrives in cool, oxygen-rich currents rushing down from the falls.",
	},
	{
		id = "solstice_sturgeon",
		name = "Ancient Solstice Sturgeon",
		biome = "River",
		rarity = "Rare",
		minKg = 6.0,
		maxKg = 16.5,
		weight = 7,
		note = "A gentle deep-channel giant rarely spotted beneath Solstice Bridge.",
	},
	{
		id = "golden_mackerel",
		name = "Sunset Golden Mackerel",
		biome = "Ocean",
		rarity = "Common",
		minKg = 0.6,
		maxKg = 1.9,
		weight = 28,
		note = "Swims in bright schools along the warm wooden pilings of Golden Cove.",
	},
	{
		id = "coastal_seabass",
		name = "Coastal Fjord Sea Bass",
		biome = "Ocean",
		rarity = "Common",
		minKg = 1.8,
		maxKg = 5.4,
		weight = 24,
		note = "Patrols rocky kelp beds just beyond the sandy surf line.",
	},
	{
		id = "amber_flounder",
		name = "Amber Tide Flounder",
		biome = "Ocean",
		rarity = "Uncommon",
		minKg = 1.1,
		maxKg = 3.2,
		weight = 14,
		note = "Rests calmly along sunlit sandbars beside the ocean pier.",
	},
	{
		id = "starlit_moonjelly",
		name = "Starlit Sea Lantern",
		biome = "Ocean",
		rarity = "Rare",
		minKg = 0.4,
		maxKg = 1.2,
		weight = 6,
		note = "A bioluminescent coastal drifter trailing soft violet light in twilight swells.",
	},
	{
		id = "emerald_grayling",
		name = "Emerald Mist Grayling",
		biome = "Waterfall",
		rarity = "Common",
		minKg = 0.6,
		maxKg = 1.8,
		weight = 26,
		note = "Sail-finned mountain swimmer drawn to cascading glacial spray.",
	},
	{
		id = "glacial_char",
		name = "Arctic Snowpeak Char",
		biome = "Waterfall",
		rarity = "Uncommon",
		minKg = 1.5,
		maxKg = 4.0,
		weight = 15,
		note = "Rosy belly glowing against crystal emerald stones in the upper lagoon.",
	},
	{
		id = "sunset_koi",
		name = "Solstice Golden Koi",
		biome = "Waterfall",
		rarity = "Rare",
		minKg = 2.0,
		maxKg = 4.8,
		weight = 7,
		note = "A luminous amber carp believed to bring stillness to the upper basin.",
	},
	{
		id = "silver_smelt",
		name = "Tidal Silver Smelt",
		biome = "Any",
		rarity = "Common",
		minKg = 0.3,
		maxKg = 0.9,
		weight = 16,
		note = "Quick, glittering traveler moving freely between ocean surf and river pools.",
	},
	{
		id = "twilight_lanternfish",
		name = "Fjord Twilight Char",
		biome = "Any",
		rarity = "Uncommon",
		minKg = 1.0,
		maxKg = 2.8,
		weight = 11,
		note = "Iridescent purple flanks mirror the dusk horizon across the fjord.",
	},
} :: { FishDef }

FishCatalog.ById = {} :: { [string]: FishDef }
for _, f in ipairs(FishCatalog.Species) do
	FishCatalog.ById[f.id] = f
end

function FishCatalog.PickForBiome(biome: string): (FishDef, number)
	local pool: { FishDef } = {}
	local totalWeight = 0
	for _, f in ipairs(FishCatalog.Species) do
		if f.biome == biome or f.biome == "Any" then
			table.insert(pool, f)
			totalWeight += f.weight
		end
	end
	if #pool == 0 then
		pool = FishCatalog.Species
		totalWeight = 100
	end

	local roll = math.random() * totalWeight
	local acc = 0
	local chosen = pool[1]
	for _, f in ipairs(pool) do
		acc += f.weight
		if roll <= acc then
			chosen = f
			break
		end
	end
	local kg = chosen.minKg + math.random() * (chosen.maxKg - chosen.minKg)
	kg = math.floor(kg * 10 + 0.5) / 10
	return chosen, kg
end

return FishCatalog
