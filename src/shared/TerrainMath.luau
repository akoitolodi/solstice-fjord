--!strict
-- TerrainMath.luau
-- Deterministic 5-octave multifractal coastal-to-alpine fjord heightfield, trail network,
-- river canyon, outer enclosing alpine rim, and biome classification.
-- Kept in 1:1 sync with tools/build_rbxlx.py and validated by tools/validate_project.py.

local TerrainMath = {}

TerrainMath.SEA_LEVEL = 0.0
TerrainMath.WATERFALL_POOL_WATER_Y = 18.0
TerrainMath.HOTSPRING_WATER_Y = 117.4

export type PlateauDef = {
	id: string,
	x: number,
	z: number,
	y: number,
	flatR: number,
	blendR: number,
}

export type TrailSeg = {
	ax: number,
	az: number,
	ay: number,
	bx: number,
	bz: number,
	by: number,
}

TerrainMath.Plateaus = {
	{ id = "SouthBridgehead", x = 0, z = 58, y = 32.0, flatR = 14, blendR = 26 },
	{ id = "NorthBridgehead", x = 0, z = -58, y = 32.0, flatR = 14, blendR = 26 },
	{ id = "GoldenCoveBeach", x = -96, z = 56, y = 3.2, flatR = 15, blendR = 32 },
	{ id = "HeadlandLighthouse", x = -126, z = 168, y = 42.0, flatR = 18, blendR = 42 },
	{ id = "WhisperingPineCamp", x = 82, z = 114, y = 16.0, flatR = 20, blendR = 38 },
	{ id = "LowerRiverDock", x = 98, z = 22, y = 3.0, flatR = 9, blendR = 22 },
	{ id = "WaterfallShore", x = 146, z = 24, y = 19.2, flatR = 12, blendR = 28 },
	{ id = "TimberlineRest", x = -38, z = -148, y = 74.0, flatR = 16, blendR = 36 },
	{ id = "FrostpeakHotSpring", x = 58, z = -226, y = 118.0, flatR = 28, blendR = 48 },
	{ id = "GlacierSummit", x = 164, z = -268, y = 162.0, flatR = 18, blendR = 46 },
} :: { PlateauDef }

TerrainMath.Trails = {
	-- Westward Bridge -> Golden Cove -> Headland Lighthouse
	{ ax = 0, az = 58, ay = 32.0, bx = -52, bz = 62, by = 16.0 },
	{ ax = -52, az = 62, ay = 16.0, bx = -96, bz = 56, by = 3.2 },
	{ ax = -96, az = 56, ay = 3.2, bx = -112, bz = 112, by = 22.0 },
	{ ax = -112, az = 112, ay = 22.0, bx = -126, bz = 168, by = 42.0 },

	-- Eastward Bridge -> Whispering Pine Camp -> Lower Dock & Waterfall
	{ ax = 0, az = 58, ay = 32.0, bx = 44, bz = 88, by = 24.0 },
	{ ax = 44, az = 88, ay = 24.0, bx = 82, bz = 114, by = 16.0 },
	{ ax = 82, az = 114, ay = 16.0, bx = 88, bz = 68, by = 9.5 },
	{ ax = 88, az = 68, ay = 9.5, bx = 98, bz = 22, by = 3.0 },
	{ ax = 82, az = 114, ay = 16.0, bx = 118, bz = 68, by = 17.5 },
	{ ax = 118, az = 68, ay = 17.5, bx = 146, bz = 24, by = 19.2 },

	-- Northward Bridge -> Timberline -> Frostpeak Hot Spring -> Glacier Summit
	{ ax = 0, az = -58, ay = 32.0, bx = -22, bz = -104, by = 53.0 },
	{ ax = -22, az = -104, ay = 53.0, bx = -38, bz = -148, by = 74.0 },
	{ ax = -38, az = -148, ay = 74.0, bx = 12, bz = -190, by = 96.0 },
	{ ax = 12, az = -190, ay = 96.0, bx = 58, bz = -226, by = 118.0 },
	{ ax = 58, az = -226, ay = 118.0, bx = 112, bz = -248, by = 140.0 },
	{ ax = 112, az = -248, ay = 140.0, bx = 164, bz = -268, by = 162.0 },
} :: { TrailSeg }

local function clamp01(t: number): number
	if t <= 0 then
		return 0
	elseif t >= 1 then
		return 1
	end
	return t
end

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = clamp01((x - edge0) / (edge1 - edge0))
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function fbm2(x: number, z: number): number
	local s1 = math.sin(x * 0.013 + z * 0.011) * math.cos(z * 0.015 - x * 0.009)
	local s2 = 0.50 * math.sin(x * 0.031 - z * 0.027 + 1.1)
	local s3 = 0.25 * math.cos(x * 0.067 + z * 0.059 - 0.8)
	local s4 = 0.125 * math.sin(x * 0.129 - z * 0.113 + 2.3)
	local s5 = 0.0625 * math.cos(x * 0.241 + z * 0.217 - 1.5)
	return (s1 + s2 + s3 + s4 + s5) / 1.9375
end

local function ridged2(x: number, z: number): number
	local a1 = 1.0 - math.abs(math.sin(x * 0.009 + z * 0.007))
	local a2 = 0.50 * (1.0 - math.abs(math.cos(x * 0.019 - z * 0.017 + 0.6)))
	local a3 = 0.25 * (1.0 - math.abs(math.sin(x * 0.043 + z * 0.038 - 1.1)))
	return (a1 * a1 + a2 * a2 + a3 * a3) / 1.3125
end

local function gauss(x: number, z: number, cx: number, cz: number, amp: number, radius: number): number
	local dx = x - cx
	local dz = z - cz
	return amp * math.exp(-(dx * dx + dz * dz) / (radius * radius))
end

function TerrainMath.riverCenterZ(x: number): number
	return -12.0 * math.sin(x * 0.014)
end

function TerrainMath.riverHalfWidth(x: number): number
	local basinWiden = if x > 128 then math.min(20.0, (x - 128.0) * 0.65) else 0.0
	return 20.0 + basinWiden
end

function TerrainMath.heightAt(x: number, z: number): number
	-- 1. Multi-octave fjord valley + sharp ridged alpine peaks
	local n = fbm2(x, z)
	local rd = ridged2(x, z)
	local northClimb = math.max(0.0, (-z - 35.0) * 0.27)
	local eastClimb = math.max(0.0, (x - 45.0) * 0.14)
	local alpineMask = smoothstep(-50.0, -220.0, z)
	local baseLand = 13.0 + northClimb + eastClimb + n * 10.5 + rd * 18.0 * alpineMask

	-- Signature peaks and coastal headlands
	baseLand += gauss(x, z, 164, -268, 72.0, 95.0) -- Glacier Summit
	baseLand += gauss(x, z, 265, -330, 128.0, 96.0) -- NE Glacier Crown
	baseLand += gauss(x, z, 72, -352, 118.0, 88.0) -- N Alpine Spire
	baseLand += gauss(x, z, -148, -295, 110.0, 86.0) -- NW Fjord Horn
	baseLand += gauss(x, z, 275, 205, 86.0, 115.0) -- SE Pine Ridge
	baseLand += gauss(x, z, -126, 168, 52.0, 62.0) -- Lighthouse Headland Bluff

	-- Natural outer fjord mountain walls framing N, E, and SE horizons (preventing awkward world cutoff)
	local rimNorth = smoothstep(-320.0, -490.0, z) * smoothstep(-190.0, 40.0, x) * (75.0 + 46.0 * rd)
	local rimEast = smoothstep(295.0, 485.0, x) * (68.0 + 42.0 * rd)
	local rimSE = smoothstep(260.0, 475.0, z) * smoothstep(25.0, 185.0, x) * (58.0 + 28.0 * math.abs(n))
	baseLand += rimNorth + rimEast + rimSE

	-- Western Open Sunset Ocean Shelf transition (keeps Lighthouse Headland bluff intact)
	local headlandProtect = math.exp(-((x + 126) ^ 2 + (z - 168) ^ 2) / (58.0 * 58.0))
	local oceanDropT = smoothstep(-62.0, -145.0, x) * (1.0 - headlandProtect * 0.92)
	local seabed = -22.0 + n * 2.8
	local h = lerp(baseLand, seabed, oceanDropT)

	-- Gentle sandy beach slope around Golden Cove
	if x > -118 and x < -78 and z > 15 and z < 105 then
		local coveT = smoothstep(105, 70, z) * smoothstep(-78, -96, x)
		h = lerp(h, lerp(6.0, -4.5, smoothstep(-82, -116, x)), coveT * 0.65)
	end

	-- Edge taper into seamless outer ocean on open Western/Southwestern ocean perimeter
	local westOceanFade = smoothstep(-380.0, -504.0, x)
	if westOceanFade > 0.001 then
		h = lerp(h, -18.0, westOceanFade)
	end
	local southWestOceanFade = smoothstep(380.0, 504.0, z) * smoothstep(40.0, -120.0, x)
	if southWestOceanFade > 0.001 then
		h = lerp(h, -18.0, southWestOceanFade)
	end

	-- 2. Blend walkable trails cleanly so slopes remain comfortable
	local trailWeightTotal = 0.0
	local trailHeightSum = 0.0
	for _, seg in ipairs(TerrainMath.Trails) do
		local abx = seg.bx - seg.ax
		local abz = seg.bz - seg.az
		local lenSq = abx * abx + abz * abz
		if lenSq > 1 then
			local proj = clamp01(((x - seg.ax) * abx + (z - seg.az) * abz) / lenSq)
			local px = seg.ax + abx * proj
			local pz = seg.az + abz * proj
			local dist = math.sqrt((x - px) * (x - px) + (z - pz) * (z - pz))
			if dist < 19.0 then
				local w = 1.0 - smoothstep(7.0, 19.0, dist)
				local targetH = lerp(seg.ay, seg.by, proj)
				trailWeightTotal += w
				trailHeightSum += targetH * w
			end
		end
	end
	if trailWeightTotal > 0.001 then
		local trailBlend = clamp01(trailWeightTotal)
		h = lerp(h, trailHeightSum / trailWeightTotal, trailBlend * 0.92)
	end

	-- 3. Landmark plateau flattening for clean structure & prop seating
	for _, p in ipairs(TerrainMath.Plateaus) do
		local dist = math.sqrt((x - p.x) * (x - p.x) + (z - p.z) * (z - p.z))
		if dist < p.blendR then
			local w = 1.0 - smoothstep(p.flatR, p.blendR, dist)
			h = lerp(h, p.y, w)
		end
	end

	-- 4. Carve Solstice River Gorge (x < 127) & Upper Emerald Waterfall Basin (x >= 120)
	local rcZ = TerrainMath.riverCenterZ(x)
	local rHW = TerrainMath.riverHalfWidth(x)
	local dz = math.abs(z - rcZ)

	if x < 127.0 and dz < rHW + 9.0 then
		local bankT = 1.0 - smoothstep(rHW - 2.0, rHW + 9.0, dz)
		local riverEndFade = 1.0 - smoothstep(115.0, 126.0, x)
		local gorgeBed = -8.0 + fbm2(x * 1.4, z * 1.4) * 1.4
		h = lerp(h, math.min(h, gorgeBed), bankT * riverEndFade)
	end

	-- Upper Emerald Waterfall Pool & Shelf around (158, -10)
	local wfDist = math.sqrt((x - 158.0) ^ 2 + (z + 10.0) ^ 2)
	if wfDist < 38.0 then
		if wfDist < 26.0 then
			local poolW = 1.0 - smoothstep(14.0, 26.0, wfDist)
			h = lerp(h, 11.5, poolW)
		end
		if x >= 118.0 and x <= 136.0 and math.abs(z + 10.0) < 16.0 then
			local spillT = 1.0 - smoothstep(7.0, 16.0, math.abs(z + 10.0))
			local lipY = lerp(-6.0, 16.6, smoothstep(120.0, 132.0, x))
			h = lerp(h, lipY, spillT)
		end
	end

	-- 5. Frostpeak Steaming Hot Spring Basin cavity at (44, -222)
	local hsDist = math.sqrt((x - 44.0) ^ 2 + (z + 222.0) ^ 2)
	if hsDist < 15.0 then
		local poolW = 1.0 - smoothstep(7.0, 13.5, hsDist)
		h = lerp(h, 113.2, poolW)
	end

	return h
end

function TerrainMath.waterSurfaceAt(x: number, z: number): number?
	local groundY = TerrainMath.heightAt(x, z)
	local hsDist = math.sqrt((x - 44.0) ^ 2 + (z + 222.0) ^ 2)
	if hsDist < 12.5 and groundY < TerrainMath.HOTSPRING_WATER_Y then
		return TerrainMath.HOTSPRING_WATER_Y
	end
	local wfDist = math.sqrt((x - 158.0) ^ 2 + (z + 10.0) ^ 2)
	if wfDist < 25.0 and groundY < TerrainMath.WATERFALL_POOL_WATER_Y then
		return TerrainMath.WATERFALL_POOL_WATER_Y
	end
	if groundY < TerrainMath.SEA_LEVEL then
		return TerrainMath.SEA_LEVEL
	end
	return nil
end

function TerrainMath.trailDistanceAt(x: number, z: number): number
	local minDist = 999.0
	for _, seg in ipairs(TerrainMath.Trails) do
		local abx = seg.bx - seg.ax
		local abz = seg.bz - seg.az
		local lenSq = abx * abx + abz * abz
		if lenSq > 1 then
			local proj = clamp01(((x - seg.ax) * abx + (z - seg.az) * abz) / lenSq)
			local px = seg.ax + abx * proj
			local pz = seg.az + abz * proj
			local dist = math.sqrt((x - px) * (x - px) + (z - pz) * (z - pz))
			if dist < minDist then
				minDist = dist
			end
		end
	end
	return minDist
end

function TerrainMath.slopeAt(x: number, z: number): number
	local hx = (TerrainMath.heightAt(x + 4, z) - TerrainMath.heightAt(x - 4, z)) / 8.0
	local hz = (TerrainMath.heightAt(x, z + 4) - TerrainMath.heightAt(x, z - 4)) / 8.0
	return math.sqrt(hx * hx + hz * hz)
end

function TerrainMath.surfaceMaterialAt(x: number, y: number, z: number, slopeOpt: number?): Enum.Material
	local trailDist = TerrainMath.trailDistanceAt(x, z)
	local tn = fbm2(x * 0.24, z * 0.24)
	local slope = if slopeOpt ~= nil then slopeOpt else TerrainMath.slopeAt(x, z)
	local noiseBig = fbm2(x * 0.45, z * 0.45)
	local noiseDetail = fbm2(x * 1.9, z * 1.9)

	-- Keep trails clearly readable across all elevations
	if y >= 134.0 and trailDist < 3.8 + tn * 1.1 and y < 156.0 then
		return Enum.Material.Slate
	elseif y >= 56.0 and y < 134.0 and trailDist < 4.4 + tn * 1.3 then
		return if tn > 0.05 then Enum.Material.Pebble else Enum.Material.Slate
	elseif y > 2.2 and y < 56.0 and trailDist < 5.6 + tn * 1.4 then
		if y <= 6.2 and x < -50.0 then
			return if tn > 0.12 then Enum.Material.Pebble else Enum.Material.Sand
		end
		if trailDist < 3.4 + tn * 1.1 then
			return Enum.Material.Pebble
		end
		return Enum.Material.Ground
	end

	-- Steep rock/slate cliffs never hold flat snow or lush grass
	if (y >= 56.0 and slope > 0.55) or (y > 22.0 and slope > 0.72) then
		return if noiseDetail < -0.10 then Enum.Material.Slate else Enum.Material.Rock
	end

	if y >= 134.0 then
		local n = fbm2(x * 1.6, z * 1.6)
		if y >= 156.0 and n > 0.22 then
			return Enum.Material.Glacier
		end
		return if slope > 0.62 then Enum.Material.Rock else Enum.Material.Snow
	elseif y >= 56.0 then
		-- Gradual 40-to-60-stud rocky alpine & snow transition band biased toward flatter ground and ridges
		local effY = y + noiseBig * 18.0 - slope * 26.0
		if effY >= 104.0 then
			return Enum.Material.Snow
		elseif effY >= 82.0 then
			if slope < 0.30 and noiseDetail > 0.10 then
				return Enum.Material.Snow
			elseif noiseDetail > -0.12 then
				return Enum.Material.Slate
			elseif noiseDetail > -0.32 then
				return Enum.Material.Rock
			end
			return Enum.Material.Ground
		elseif effY >= 62.0 then
			if noiseDetail > 0.25 and slope < 0.35 then
				return Enum.Material.LeafyGrass
			elseif noiseDetail > 0.05 then
				return Enum.Material.Ground
			elseif noiseDetail > -0.22 then
				return Enum.Material.Slate
			end
			return Enum.Material.Rock
		end
	end

	local rcZ = TerrainMath.riverCenterZ(x)
	local rHW = TerrainMath.riverHalfWidth(x)
	if math.abs(z - rcZ) < rHW + 12.0 and x > -68.0 and x < 175.0 and y > -2.0 and y < 28.0 then
		return Enum.Material.Rock
	end

	local lhDist = math.sqrt((x + 126.0) ^ 2 + (z - 168.0) ^ 2)
	if lhDist < 42.0 and y < 38.0 then
		return Enum.Material.Basalt
	end

	if y <= 5.2 and x < -25.0 then
		return Enum.Material.Sand
	elseif y < 1.5 then
		return Enum.Material.Ground
	end

	-- Non-repeating domain-warped organic meadows (Grass, LeafyGrass, Ground & forest Mud)
	local wx = x + fbm2(x * 0.3, z * 0.3) * 28.0
	local wz = z + fbm2(z * 0.3, -x * 0.3) * 28.0
	local patchVal = fbm2(wx * 1.35, wz * 1.35) + fbm2(x * 3.1, z * 3.1) * 0.28
	if patchVal > 0.20 then
		return Enum.Material.Grass
	elseif patchVal > -0.14 then
		return Enum.Material.LeafyGrass
	elseif patchVal > -0.36 then
		return Enum.Material.Ground
	end
	return Enum.Material.Mud
end

function TerrainMath.biomeNameAt(x: number, y: number, z: number): string
	if math.abs(x) < 26 and math.abs(z) < 62 and y > 24 then
		return "Solstice River Bridge"
	end
	if math.sqrt((x + 126) ^ 2 + (z - 168) ^ 2) < 42 then
		return "Headland Lighthouse"
	end
	if x < -78 and z > 10 and z < 110 then
		return "Golden Cove Beach"
	end
	if math.sqrt((x - 154) ^ 2 + (z + 6) ^ 2) < 52 then
		return "Emerald Waterfall Basin"
	end
	if math.sqrt((x - 82) ^ 2 + (z - 114) ^ 2) < 44 then
		return "Whispering Pine Camp"
	end
	if math.sqrt((x + 38) ^ 2 + (z + 148) ^ 2) < 44 then
		return "Timberline Switchbacks"
	end
	if math.sqrt((x - 58) ^ 2 + (z + 226) ^ 2) < 50 then
		return "Frostpeak Hot Spring"
	end
	if math.sqrt((x - 164) ^ 2 + (z + 268) ^ 2) < 52 or y >= 145 then
		return "Solstice Glacier Summit"
	end
	if x < -115 then
		return "Sunset Open Ocean"
	end
	if y >= 78 then
		return "Alpine Snowfields"
	end
	if math.abs(z - TerrainMath.riverCenterZ(x)) < TerrainMath.riverHalfWidth(x) + 6 and x < 128 then
		return "Fjord River Gorge"
	end
	return "Solstice Pine Valley"
end

return TerrainMath
