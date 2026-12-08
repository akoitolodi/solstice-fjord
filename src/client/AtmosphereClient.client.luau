--!strict
-- AtmosphereClient.client.luau
-- Full 4-Season engine + smooth position-blended Per-Area Atmosphere & Water tuning + Night lantern pools +
-- Dynamic Sky presets / Live Cycle, HD/Ultra graphics tiers, and Photo Mode DOF/Color filters.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local TerrainMath = require(Modules:WaitForChild("TerrainMath"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))
local Remotes = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "Remotes", 15) :: Folder
local dataSyncRemote = Remotes:WaitForChild("DataSync") :: RemoteEvent
local clientBus = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "ClientBus", 15) :: BindableEvent

InteractionRegistry.RegisterClientRemote(dataSyncRemote, "AtmosphereClient")

local function ensureLightChild(className: string, preferredName: string): Instance
	local existing = Lighting:FindFirstChildOfClass(className)
	if existing then
		return existing
	end
	local inst = Instance.new(className)
	inst.Name = preferredName
	inst.Parent = Lighting
	return inst
end

local atmosphere = ensureLightChild("Atmosphere", "SolsticeAtmosphere") :: Atmosphere
local sky = ensureLightChild("Sky", "SolsticeSky") :: Sky
local sunRays = ensureLightChild("SunRaysEffect", "SunsetRays") :: SunRaysEffect
local bloom = ensureLightChild("BloomEffect", "SolsticeBloom") :: BloomEffect
local grading = ensureLightChild("ColorCorrectionEffect", "SolsticeGrading") :: ColorCorrectionEffect
local dof = ensureLightChild("DepthOfFieldEffect", "SolsticeDOF") :: DepthOfFieldEffect

pcall(function()
	sky.StarCount = 3600
	sky.MoonAngularSize = 14
	sunRays.Spread = 0.82
	bloom.Size = 26
	bloom.Threshold = 1.18
end)

local terrain = Workspace.Terrain
local clouds = terrain:FindFirstChildOfClass("Clouds")
if not clouds then
	local c = Instance.new("Clouds")
	c.Name = "SolsticeClouds"
	c.Parent = terrain
	clouds = c
end

pcall(function()
	local lightingAny: any = Lighting
	lightingAny.LightingStyle = Enum.LightingStyle.Realistic
	lightingAny.PrioritizeLightingQuality = true
end)

local activePresetId = "GoldenSunset"
local activeSeasonId = "Summer"
local activeWeather = "Clear"
local activeGraphics = "HDBalanced"
local photoMode = false
local photoBlur = 0.25
local photoFilterId = "Natural"
local lastSeasonApplyClock = -10
local lastAppliedSeasonDisplay = "Summer"

-- Cache world emitters & shoreline foam strips for Graphics tier scaling
local emitterBaseRates: { [ParticleEmitter]: number } = {}
local shorelineFoamStrips: { { part: BasePart, smoothHide: boolean, phase: number } } = {}
local function registerFxEmitters(container: Instance)
	table.clear(shorelineFoamStrips)
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			emitterBaseRates[d] = d.Rate
		elseif d:IsA("BasePart") and string.find(d.Name, "^FoamStrip_") then
			table.insert(shorelineFoamStrips, {
				part = d,
				smoothHide = (d:GetAttribute("SmoothHide") == true),
				phase = (#shorelineFoamStrips + 1) * 0.65,
			})
		end
	end
end
local fxFolder = Workspace:FindFirstChild("SolsticeDynamicFX")
if fxFolder then
	registerFxEmitters(fxFolder)
end
Workspace.ChildAdded:Connect(function(ch: Instance)
	if ch.Name == "SolsticeDynamicFX" then
		task.defer(function()
			registerFxEmitters(ch)
		end)
	end
end)

-- Track lantern PointLights client-side for warm Night & Sunset ground glow pools
local lanternLights: { PointLight } = {}
local beaconLights: { PointLight } = {}
local function scanLanternLights()
	table.clear(lanternLights)
	table.clear(beaconLights)
	local world = Workspace:FindFirstChild("SolsticeWorld")
	if world then
		for _, inst in ipairs(world:GetDescendants()) do
			if inst:IsA("PointLight") then
				if inst.Name == "LanternGlow" then
					table.insert(lanternLights, inst)
				elseif inst.Name == "BeaconAmbient" then
					table.insert(beaconLights, inst)
				end
			end
		end
	end
end

-- Track foliage parts (procedural Nature + runtime LoadedAssets), WinterHeroProps, and small ground details
type FoliageEntry = {
	part: BasePart,
	group: "Evergreen" | "Deciduous" | "SpringZone" | "AutumnZone",
	altBit: boolean,
	elevY: number,
	isLoaded: boolean,
	sa: SurfaceAppearance?,
}
type WinterPartRec = {
	part: BasePart,
	origTrans: number,
	origCollide: boolean,
}
type WinterLightRec = {
	light: Light,
	origBright: number,
}
type DetailPropEntry = {
	pos: Vector3,
	smoothHide: boolean,
	parts: { { part: BasePart, baseTrans: number } },
}

local foliageList: { FoliageEntry } = {}
local foliageTracked: { [Instance]: boolean } = {}
local winterParts: { WinterPartRec } = {}
local winterLights: { WinterLightRec } = {}
local detailPropsList: { DetailPropEntry } = {}

local function scanFoliage()
	local world = Workspace:FindFirstChild("SolsticeWorld")
	if not world then
		return
	end
	local nature = world:FindFirstChild("Nature")
	if nature then
		for _, d in ipairs(nature:GetDescendants()) do
			if d:IsA("BasePart") and not foliageTracked[d] then
				local n = d.Name
				local grp: ("Evergreen" | "Deciduous" | "SpringZone" | "AutumnZone")? = nil
				if string.find(n, "^EvergreenBough_") then
					grp = "Evergreen"
				elseif string.find(n, "^SpringLeaf_") then
					grp = "SpringZone"
				elseif string.find(n, "^AutumnLeaf_") then
					grp = "AutumnZone"
				elseif string.find(n, "^DeciduousLeaf_") then
					grp = "Deciduous"
				end
				if grp then
					foliageTracked[d] = true
					local idxSeed = (math.round(math.abs(d.Position.X + d.Position.Z)) % 2 == 1)
					table.insert(foliageList, {
						part = d,
						group = grp,
						altBit = idxSeed,
						elevY = d.Position.Y,
						isLoaded = false,
						sa = nil,
					})
				end
			end
		end
	end

	local loaded = world:FindFirstChild("LoadedAssets")
	if loaded then
		for _, d in ipairs(loaded:GetDescendants()) do
			if d:IsA("BasePart") and not foliageTracked[d] then
				local gAttr = d:GetAttribute("SolsticeFoliageGroup")
				if gAttr == "Evergreen" or gAttr == "Deciduous" or gAttr == "SpringZone" or gAttr == "AutumnZone" then
					foliageTracked[d] = true
					local idxSeed = (math.round(math.abs(d.Position.X + d.Position.Z)) % 2 == 1)
					table.insert(foliageList, {
						part = d,
						group = gAttr,
						altBit = idxSeed,
						elevY = d.Position.Y,
						isLoaded = true,
						sa = d:FindFirstChildOfClass("SurfaceAppearance"),
					})
				end
			end
		end
	end

	table.clear(winterParts)
	table.clear(winterLights)
	local winterFolder = world:FindFirstChild("WinterHeroProps")
	if winterFolder then
		for _, d in ipairs(winterFolder:GetDescendants()) do
			if d:IsA("BasePart") then
				local oTrans = d:GetAttribute("OrigTransparency")
				local oColl = d:GetAttribute("OrigCanCollide")
				table.insert(winterParts, {
					part = d,
					origTrans = if type(oTrans) == "number" then oTrans else 0,
					origCollide = if type(oColl) == "boolean" then oColl else false,
				})
			elseif d:IsA("Light") then
				local oB = d:GetAttribute("OrigBrightness")
				table.insert(winterLights, {
					light = d,
					origBright = if type(oB) == "number" then oB else 1.0,
				})
			end
		end
	end

	table.clear(detailPropsList)
	local dIdx = 0
	for _, folderName in ipairs({ "WorldDetails", "LoadedAssets" }) do
		local fld = world:FindFirstChild(folderName)
		if fld then
			for _, m in ipairs(fld:GetChildren()) do
				if m:IsA("Model") then
					local mn = m.Name
					if
						string.find(mn, "Flower")
						or string.find(mn, "Grass")
						or string.find(mn, "Mushroom")
						or string.find(mn, "Shell")
						or string.find(mn, "Bush")
					then
						local parts: { { part: BasePart, baseTrans: number } } = {}
						local repPos: Vector3? = nil
						for _, p in ipairs(m:GetDescendants()) do
							if p:IsA("BasePart") then
								if not repPos then
									repPos = p.Position
								end
								table.insert(parts, { part = p, baseTrans = p.Transparency })
							end
						end
						if repPos and #parts > 0 then
							dIdx += 1
							table.insert(detailPropsList, {
								pos = repPos,
								smoothHide = (dIdx % 2 == 0),
								parts = parts,
							})
						end
					end
				end
			end
		end
	end
end

scanFoliage()
scanLanternLights()
Workspace.ChildAdded:Connect(function(ch: Instance)
	if ch.Name == "SolsticeWorld" then
		task.defer(function()
			scanFoliage()
			scanLanternLights()
		end)
	end
end)
Workspace:GetAttributeChangedSignal("AssetsLoaded"):Connect(function()
	if Workspace:GetAttribute("AssetsLoaded") == true then
		scanFoliage()
		scanLanternLights()
		lastSeasonApplyClock = -10
	end
end)

-- Camera-attached Weather & Seasonal Particle Rig (Snow, Rain, Petals, Leaves, Fireflies/Motes)
local weatherPart = Instance.new("Part")
weatherPart.Name = "SolsticeLocalWeather"
weatherPart.Size = Vector3.new(78, 1, 78)
weatherPart.Anchored = true
weatherPart.CanCollide = false
weatherPart.Transparency = 1
weatherPart.CastShadow = false
weatherPart.Parent = Workspace

local snowEmitter = Instance.new("ParticleEmitter")
snowEmitter.Name = "AlpineSnow"
snowEmitter.Color = ColorSequence.new(Color3.fromRGB(246, 250, 255))
snowEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.20),
	NumberSequenceKeypoint.new(0.7, 0.28),
	NumberSequenceKeypoint.new(1, 0.08),
})
snowEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.25),
	NumberSequenceKeypoint.new(0.85, 0.35),
	NumberSequenceKeypoint.new(1, 1),
})
snowEmitter.Lifetime = NumberRange.new(3.2, 5.4)
snowEmitter.Rate = 0
snowEmitter.Speed = NumberRange.new(4, 8)
snowEmitter.SpreadAngle = Vector2.new(25, 25)
snowEmitter.EmissionDirection = Enum.NormalId.Bottom
snowEmitter.Acceleration = Vector3.new(2.5, -2.5, -1)
snowEmitter.Parent = weatherPart

local rainEmitter = Instance.new("ParticleEmitter")
rainEmitter.Name = "LightCoastalRain"
rainEmitter.Color = ColorSequence.new(Color3.fromRGB(210, 224, 238))
rainEmitter.Size = NumberSequence.new(0.08)
rainEmitter.Squash = NumberSequence.new(-2.4)
rainEmitter.Transparency = NumberSequence.new(0.55)
rainEmitter.Lifetime = NumberRange.new(0.9, 1.4)
rainEmitter.Rate = 0
rainEmitter.Speed = NumberRange.new(36, 48)
rainEmitter.SpreadAngle = Vector2.new(8, 8)
rainEmitter.EmissionDirection = Enum.NormalId.Bottom
rainEmitter.Parent = weatherPart

local petalsEmitter = Instance.new("ParticleEmitter")
petalsEmitter.Name = "SpringPetals"
petalsEmitter.Color = ColorSequence.new(Color3.fromRGB(252, 198, 218), Color3.fromRGB(255, 238, 246))
petalsEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.22),
	NumberSequenceKeypoint.new(0.6, 0.26),
	NumberSequenceKeypoint.new(1, 0.10),
})
petalsEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.9),
	NumberSequenceKeypoint.new(0.2, 0.2),
	NumberSequenceKeypoint.new(0.85, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
petalsEmitter.Lifetime = NumberRange.new(4.0, 6.2)
petalsEmitter.Rate = 0
petalsEmitter.Speed = NumberRange.new(2.5, 5.0)
petalsEmitter.SpreadAngle = Vector2.new(45, 45)
petalsEmitter.RotSpeed = NumberRange.new(-90, 90)
petalsEmitter.EmissionDirection = Enum.NormalId.Bottom
petalsEmitter.Acceleration = Vector3.new(3.2, -1.2, -1.5)
petalsEmitter.Parent = weatherPart

local leavesEmitter = Instance.new("ParticleEmitter")
leavesEmitter.Name = "AutumnLeaves"
leavesEmitter.Color = ColorSequence.new(Color3.fromRGB(224, 86, 44), Color3.fromRGB(242, 178, 56))
leavesEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.28),
	NumberSequenceKeypoint.new(0.6, 0.34),
	NumberSequenceKeypoint.new(1, 0.14),
})
leavesEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.9),
	NumberSequenceKeypoint.new(0.2, 0.15),
	NumberSequenceKeypoint.new(0.85, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
leavesEmitter.Lifetime = NumberRange.new(3.8, 5.8)
leavesEmitter.Rate = 0
leavesEmitter.Speed = NumberRange.new(3.5, 6.5)
leavesEmitter.SpreadAngle = Vector2.new(50, 50)
leavesEmitter.RotSpeed = NumberRange.new(-120, 120)
leavesEmitter.EmissionDirection = Enum.NormalId.Bottom
leavesEmitter.Acceleration = Vector3.new(4.2, -2.0, -1.8)
leavesEmitter.Parent = weatherPart

local motesEmitter = Instance.new("ParticleEmitter")
motesEmitter.Name = "SummerGoldenMotes"
motesEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 224, 146))
motesEmitter.LightEmission = 0.9
motesEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.4, 0.20),
	NumberSequenceKeypoint.new(1, 0),
})
motesEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.35, 0.3),
	NumberSequenceKeypoint.new(1, 1),
})
motesEmitter.Lifetime = NumberRange.new(3.5, 5.8)
motesEmitter.Rate = 0
motesEmitter.Speed = NumberRange.new(0.8, 2.2)
motesEmitter.SpreadAngle = Vector2.new(85, 85)
motesEmitter.EmissionDirection = Enum.NormalId.Bottom
motesEmitter.Parent = weatherPart

local function colorLerp(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

local function numLerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function gaussianWeight(pos: Vector3, center: Vector3, sigma: number): number
	local d = (pos - center).Magnitude / sigma
	return math.exp(-(d * d))
end

local function computeAreaMood(pos: Vector3)
	-- Smooth Gaussian weights across the 6 characteristic zones (zero hard pops)
	local wBeach = math.max(
		gaussianWeight(pos, Vector3.new(-112, 12, 84), 88),
		math.clamp((-65 - pos.X) / 48, 0, 1) * 0.72
	)
	local wBridge = gaussianWeight(pos, Vector3.new(0, 34, 0), 68)
	local wCamp = gaussianWeight(pos, Vector3.new(82, 16, 114), 76)
	local wWaterfall = gaussianWeight(pos, Vector3.new(146, 19, 8), 66)
	local elevAlpine = math.clamp((pos.Y - 62) / 28, 0, 1) * math.clamp((148 - pos.Y) / 30, 0, 1)
	local wAlpine = math.max(gaussianWeight(pos, Vector3.new(12, 96, -188), 92), elevAlpine * 0.85)
	local elevSummit = math.clamp((pos.Y - 134) / 26, 0, 1)
	local wSummit = math.max(gaussianWeight(pos, Vector3.new(164, 162, -268), 78), elevSummit)

	local totalW = math.max(1.0, wBeach + wBridge + wCamp + wWaterfall + wAlpine + wSummit)
	local b = wBeach / totalW
	local br = wBridge / totalW
	local cp = wCamp / totalW
	local wf = wWaterfall / totalW
	local al = wAlpine / totalW
	local sm = wSummit / totalW

	-- Area tint & atmosphere offsets layered gently onto base preset
	local atmoShift = Color3.new(
		(236 * b + 255 * br + 214 * cp + 188 * wf + 196 * al + 218 * sm) / 255,
		(208 * b + 198 * br + 228 * cp + 224 * wf + 222 * al + 234 * sm) / 255,
		(154 * b + 124 * br + 178 * cp + 236 * wf + 250 * al + 252 * sm) / 255
	)
	local ccTint = Color3.new(
		(252 * b + 254 * br + 238 * cp + 228 * wf + 234 * al + 244 * sm) / 255,
		(248 * b + 242 * br + 250 * cp + 246 * wf + 244 * al + 250 * sm) / 255,
		(234 * b + 222 * br + 236 * cp + 252 * wf + 254 * al + 254 * sm) / 255
	)
	local areaStrength = math.clamp((wBeach + wBridge + wCamp + wWaterfall + wAlpine + wSummit) * 0.55, 0, 0.72)

	return {
		atmoTint = atmoShift,
		atmoTintWeight = areaStrength * 0.34,
		ccTint = Color3.fromRGB(252, 248, 242):Lerp(ccTint, areaStrength * 0.85),
		densDelta = 0.045 * wf - 0.035 * al - 0.065 * sm + 0.010 * b,
		hazeDelta = 0.16 * b + 0.30 * wf - 0.22 * al - 0.45 * sm + 0.08 * cp,
		glareDelta = 0.08 * b + 0.06 * br - 0.05 * al,
		bloomDelta = 0.06 * br + 0.06 * wf + 0.02 * b - 0.04 * sm,
		raysDelta = 0.16 * cp + 0.05 * br + 0.02 * b,
		brightDelta = 0.16 * br + 0.08 * cp - 0.08 * sm,
		expDelta = -0.04 * al - 0.06 * sm + 0.02 * cp,
		contrastDelta = 0.02 * al + 0.02 * br - 0.01 * wf,
	}
end

local function computeWaterTuning(pos: Vector3)
	-- Distinct per-body look: Ocean (deep blue), River (clear turquoise), Lagoon (emerald), Hot Spring (mineral azure)
	local riverDist = math.abs(pos.Z - TerrainMath.riverCenterZ(pos.X))
	local inRiverX = math.clamp((pos.X + 68) / 28, 0, 1) * math.clamp((126 - pos.X) / 22, 0, 1)
	local wOcean = math.clamp((-52 - pos.X) / 38, 0.05, 1.0)
	local wRiver = inRiverX * math.clamp(1.0 - riverDist / 68, 0, 1)
	local wLagoon = gaussianWeight(pos, Vector3.new(152, 18, -6), 44) * 1.35
	local wSpring = gaussianWeight(pos, Vector3.new(44, 117, -222), 28) * 1.45

	local sumW = wOcean + wRiver + wLagoon + wSpring
	if sumW < 0.001 then
		wOcean = 1
		sumW = 1
	end
	local o = wOcean / sumW
	local r = wRiver / sumW
	local l = wLagoon / sumW
	local s = wSpring / sumW

	local col = Color3.new(
		(22 * o + 24 * r + 18 * l + 48 * s) / 255,
		(82 * o + 124 * r + 116 * l + 154 * s) / 255,
		(102 * o + 136 * r + 98 * l + 180 * s) / 255
	)
	local trans = 0.24 * o + 0.42 * r + 0.34 * l + 0.38 * s
	local waveSz = 0.34 * o + 0.18 * r + 0.14 * l + 0.08 * s
	local waveSpd = 12.0 * o + 14.0 * r + 8.0 * l + 5.0 * s
	return col, trans, waveSz, waveSpd
end

local function blendPresets(pA: GameConfig.AtmosphereDef, pB: GameConfig.AtmosphereDef, t: number): GameConfig.AtmosphereDef
	return {
		id = "Blended",
		label = "Live Sky Cycle",
		clockTime = Lighting.ClockTime,
		geographicLatitude = numLerp(pA.geographicLatitude, pB.geographicLatitude, t),
		brightness = numLerp(pA.brightness, pB.brightness, t),
		exposure = numLerp(pA.exposure, pB.exposure, t),
		ambient = colorLerp(pA.ambient, pB.ambient, t),
		outdoorAmbient = colorLerp(pA.outdoorAmbient, pB.outdoorAmbient, t),
		colorShiftTop = colorLerp(pA.colorShiftTop, pB.colorShiftTop, t),
		colorShiftBottom = colorLerp(pA.colorShiftBottom, pB.colorShiftBottom, t),
		atmoDensity = numLerp(pA.atmoDensity, pB.atmoDensity, t),
		atmoOffset = numLerp(pA.atmoOffset, pB.atmoOffset, t),
		atmoColor = colorLerp(pA.atmoColor, pB.atmoColor, t),
		atmoDecay = colorLerp(pA.atmoDecay, pB.atmoDecay, t),
		atmoGlare = numLerp(pA.atmoGlare, pB.atmoGlare, t),
		atmoHaze = numLerp(pA.atmoHaze, pB.atmoHaze, t),
		cloudCover = numLerp(pA.cloudCover, pB.cloudCover, t),
		cloudDensity = numLerp(pA.cloudDensity, pB.cloudDensity, t),
		cloudColor = colorLerp(pA.cloudColor, pB.cloudColor, t),
		sunRaysIntensity = numLerp(pA.sunRaysIntensity, pB.sunRaysIntensity, t),
		bloomIntensity = numLerp(pA.bloomIntensity, pB.bloomIntensity, t),
		waterColor = colorLerp(pA.waterColor, pB.waterColor, t),
	}
end

local function sampleCycleTarget(ct: number): GameConfig.AtmosphereDef
	local dawn = GameConfig.AtmospherePresets.MistyDawn
	local day = GameConfig.AtmospherePresets.CrispDay
	local sunset = GameConfig.AtmospherePresets.GoldenSunset
	local dusk = GameConfig.AtmospherePresets.PinkDusk
	local night = GameConfig.AtmospherePresets.StarryNight

	if ct >= 5.5 and ct < 8.0 then
		return blendPresets(night, dawn, (ct - 5.5) / 2.5)
	elseif ct >= 8.0 and ct < 13.5 then
		return blendPresets(dawn, day, (ct - 8.0) / 5.5)
	elseif ct >= 13.5 and ct < 17.30 then
		return blendPresets(day, sunset, (ct - 13.5) / 3.80)
	elseif ct >= 17.30 and ct < 18.35 then
		return blendPresets(sunset, dusk, (ct - 17.30) / 1.05)
	elseif ct >= 18.35 and ct < 20.2 then
		return blendPresets(dusk, night, (ct - 18.35) / 1.85)
	else
		return night
	end
end

local SEASON_SEQ = { "Spring", "Summer", "Autumn", "Winter" }

local function resolveSeasonState(): (GameConfig.SeasonDef, string)
	if activeSeasonId ~= "Auto" then
		local s = GameConfig.Seasons[activeSeasonId] or GameConfig.Seasons.Summer
		return s, s.shortLabel
	end
	local sIdx = (Workspace:GetAttribute("ServerSeasonIndex") :: number?) or 1.0
	local idx0 = math.floor(sIdx) % 4
	local frac = sIdx - math.floor(sIdx)
	local sA = GameConfig.Seasons[SEASON_SEQ[idx0 + 1]]
	local sB = GameConfig.Seasons[SEASON_SEQ[((idx0 + 1) % 4) + 1]]
	local blended: GameConfig.SeasonDef = {
		id = "Auto",
		label = sA.label,
		shortLabel = sA.shortLabel,
		accent = sA.accent:Lerp(sB.accent, frac),
		grass = sA.grass:Lerp(sB.grass, frac),
		leafyGrass = sA.leafyGrass:Lerp(sB.leafyGrass, frac),
		ground = sA.ground:Lerp(sB.ground, frac),
		pebble = sA.pebble:Lerp(sB.pebble, frac),
		sand = sA.sand:Lerp(sB.sand, frac),
		rock = sA.rock:Lerp(sB.rock, frac),
		slate = sA.slate:Lerp(sB.slate, frac),
		waterTint = sA.waterTint:Lerp(sB.waterTint, frac),
		evergreenA = sA.evergreenA:Lerp(sB.evergreenA, frac),
		evergreenB = sA.evergreenB:Lerp(sB.evergreenB, frac),
		deciduousA = sA.deciduousA:Lerp(sB.deciduousA, frac),
		deciduousB = sA.deciduousB:Lerp(sB.deciduousB, frac),
		deciduousAlt = sA.deciduousAlt:Lerp(sB.deciduousAlt, frac),
		particleMode = sA.particleMode,
	}
	return blended, sA.shortLabel
end

local function applySeasonWorld(s: GameConfig.SeasonDef)
	pcall(function()
		terrain:SetMaterialColor(Enum.Material.Grass, s.grass)
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, s.leafyGrass)
		terrain:SetMaterialColor(Enum.Material.Ground, s.ground)
		terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(92, 76, 56))
		terrain:SetMaterialColor(Enum.Material.Pebble, s.pebble)
		terrain:SetMaterialColor(Enum.Material.Sand, s.sand)
		terrain:SetMaterialColor(Enum.Material.Rock, s.rock)
		terrain:SetMaterialColor(Enum.Material.Slate, s.slate)
		terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(238, 238, 234))
	end)

	if #foliageList == 0 then
		scanFoliage()
	end

	local snowWhite = Color3.fromRGB(224, 232, 240)
	for _, entry in ipairs(foliageList) do
		local p = entry.part
		if p.Parent then
			local targetCol: Color3
			if entry.group == "Evergreen" then
				if entry.elevY >= 78 and not entry.altBit then
					targetCol = snowWhite
				else
					targetCol = if entry.altBit then s.evergreenA else s.evergreenB
				end
			elseif entry.group == "SpringZone" then
				if s.id == "Winter" then
					targetCol = s.deciduousA
					if not entry.isLoaded then p.Material = Enum.Material.SmoothPlastic end
				elseif s.id == "Autumn" then
					targetCol = s.deciduousB
					if not entry.isLoaded then p.Material = Enum.Material.LeafyGrass end
				else
					targetCol = if entry.altBit then Color3.fromRGB(252, 178, 206) else Color3.fromRGB(255, 214, 230)
					if not entry.isLoaded then p.Material = Enum.Material.SmoothPlastic end
				end
			elseif entry.group == "AutumnZone" then
				if s.id == "Winter" then
					targetCol = s.deciduousA
				elseif s.id == "Spring" then
					targetCol = Color3.fromRGB(118, 152, 88)
				else
					targetCol = if entry.altBit then Color3.fromRGB(208, 84, 52) else Color3.fromRGB(224, 134, 54)
				end
			else
				targetCol = if entry.altBit then s.deciduousA else s.deciduousB
				if not entry.isLoaded then
					p.Material = if s.id == "Spring" or s.id == "Winter" then Enum.Material.SmoothPlastic else Enum.Material.LeafyGrass
				end
			end
			p.Color = targetCol
			if entry.sa and entry.sa.Parent then
				pcall(function()
					(entry.sa :: any).Color = targetCol
				end)
			end
		end
	end
end

local function applyGraphicsTier(tierId: string)
	local tier = GameConfig.GraphicsTiers[tierId] or GameConfig.GraphicsTiers.HDBalanced
	activeGraphics = tierId
	pcall(function()
		Lighting.GlobalShadows = tier.shadows
		Lighting.ShadowSoftness = tier.shadowSoftness
		sunRays.Enabled = tier.sunRays
		dof.Enabled = tier.dof or photoMode
		bloom.Enabled = tier.bloom
		if clouds then
			clouds.Enabled = tier.cloudsEnabled
		end
	end)
	for emitter, baseRate in pairs(emitterBaseRates) do
		if emitter.Parent then
			emitter.Rate = baseRate * tier.particleRateScale
		end
	end
end

local function findFilter(filterId: string)
	for _, f in ipairs(GameConfig.PhotoFilters) do
		if f.id == filterId then
			return f
		end
	end
	return GameConfig.PhotoFilters[1]
end

local function syncClientState()
	InteractionRegistry.ClientState.atmosphere = activePresetId
	InteractionRegistry.ClientState.season = activeSeasonId
	InteractionRegistry.ClientState.weather = activeWeather
	InteractionRegistry.ClientState.graphics = activeGraphics
end

dataSyncRemote.OnClientEvent:Connect(function(profile: any)
	if type(profile) == "table" and type(profile.preferences) == "table" then
		local prefs = profile.preferences
		if type(prefs.atmosphere) == "string" and GameConfig.AtmospherePresets[prefs.atmosphere] then
			activePresetId = prefs.atmosphere
		end
		if type(prefs.season) == "string" and GameConfig.Seasons[prefs.season] then
			activeSeasonId = prefs.season
			lastSeasonApplyClock = -10
		end
		if type(prefs.weather) == "string" and GameConfig.WeatherLabels[prefs.weather] then
			activeWeather = prefs.weather
		end
		if type(prefs.graphics) == "string" and GameConfig.GraphicsTiers[prefs.graphics] then
			applyGraphicsTier(prefs.graphics)
		end
		syncClientState()
	end
end)

clientBus.Event:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "SetAtmosphere" and type(msg.id) == "string" and GameConfig.AtmospherePresets[msg.id] then
		activePresetId = msg.id
		syncClientState()
	elseif msg.type == "SetSeason" and type(msg.id) == "string" and GameConfig.Seasons[msg.id] then
		activeSeasonId = msg.id
		lastSeasonApplyClock = -10
		syncClientState()
	elseif msg.type == "SetWeather" and type(msg.id) == "string" then
		activeWeather = msg.id
		syncClientState()
	elseif msg.type == "SetGraphics" and type(msg.id) == "string" and GameConfig.GraphicsTiers[msg.id] then
		applyGraphicsTier(msg.id)
		syncClientState()
	elseif msg.type == "PhotoModeState" then
		photoMode = msg.active == true
		applyGraphicsTier(activeGraphics)
	elseif msg.type == "SetPhotoBlur" and type(msg.value) == "number" then
		photoBlur = math.clamp(msg.value, 0, 1)
	elseif msg.type == "SetPhotoFilter" and type(msg.id) == "string" then
		photoFilterId = msg.id
	end
end)

-- Re-apply terrain material colors cleanly after respawn (works around Roblox respawn reset)
localPlayer.CharacterAdded:Connect(function()
	task.delay(0.35, function()
		lastSeasonApplyClock = -10
	end)
end)

applyGraphicsTier(activeGraphics)
syncClientState()
InteractionRegistry.RegisterClientModule("AtmosphereClient")

local lastLanternUpdate = -10
local winterVis = 0
local lastAppliedWinterVis = -1
local lastDetailCullClock = -10

RunService.RenderStepped:Connect(function(dt: number)
	local alpha = math.clamp(dt * 2.4, 0.01, 0.22)
	local isSmoothTier = (activeGraphics == "Performance")

	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local cam = Workspace.CurrentCamera
	local refPos = if root then root.Position elseif cam then cam.CFrame.Position else Vector3.new(0, 34, 0)

	local targetClock: number
	local target: GameConfig.AtmosphereDef
	if activePresetId == "LiveCycle" then
		targetClock = (Workspace:GetAttribute("ServerClockTime") :: number?) or 17.42
		target = sampleCycleTarget(targetClock)
	else
		target = GameConfig.AtmospherePresets[activePresetId] or GameConfig.AtmospherePresets.GoldenSunset
		targetClock = target.clockTime or 17.42
	end

	local areaMood = computeAreaMood(refPos)
	local localWaterCol, localWaterTrans, localWaveSize, localWaveSpeed = computeWaterTuning(refPos)

	local seasonDef, seasonDisplay = resolveSeasonState()
	local now = os.clock()
	if now - lastSeasonApplyClock >= (if activeSeasonId == "Auto" then 0.5 else 2.5) then
		lastSeasonApplyClock = now
		applySeasonWorld(seasonDef)
	end
	if seasonDisplay ~= lastAppliedSeasonDisplay then
		lastAppliedSeasonDisplay = seasonDisplay
		clientBus:Fire({ type = "SeasonDisplayChanged", label = seasonDisplay })
	end

	pcall(function()
		local clockDiff = ((targetClock - Lighting.ClockTime + 12) % 24) - 12
		Lighting.ClockTime = (Lighting.ClockTime + clockDiff * math.clamp(dt * 3.0, 0.02, 0.25)) % 24

		Lighting.GeographicLatitude = numLerp(Lighting.GeographicLatitude, target.geographicLatitude, alpha)
		Lighting.Brightness = numLerp(Lighting.Brightness, math.max(0.55, target.brightness + areaMood.brightDelta), alpha)
		Lighting.ExposureCompensation = numLerp(Lighting.ExposureCompensation, math.clamp(target.exposure + areaMood.expDelta, -0.10, 0.65), alpha)
		Lighting.Ambient = colorLerp(Lighting.Ambient, target.ambient, alpha)
		Lighting.OutdoorAmbient = colorLerp(Lighting.OutdoorAmbient, target.outdoorAmbient, alpha)
		Lighting.ColorShift_Top = colorLerp(Lighting.ColorShift_Top, target.colorShiftTop, alpha)
		Lighting.ColorShift_Bottom = colorLerp(Lighting.ColorShift_Bottom, target.colorShiftBottom, alpha)

		local desiredDens = math.clamp(target.atmoDensity + areaMood.densDelta, 0.12, 0.34)
		local desiredHaze = math.clamp(target.atmoHaze + areaMood.hazeDelta, 0.45, 2.45)
		local desiredGlare = math.clamp(target.atmoGlare + areaMood.glareDelta, 0.05, 1.0)
		local desiredAtmoCol = colorLerp(target.atmoColor, areaMood.atmoTint, areaMood.atmoTintWeight)

		atmosphere.Density = numLerp(atmosphere.Density, desiredDens, alpha)
		atmosphere.Offset = numLerp(atmosphere.Offset, target.atmoOffset, alpha)
		atmosphere.Color = colorLerp(atmosphere.Color, desiredAtmoCol, alpha)
		atmosphere.Decay = colorLerp(atmosphere.Decay, target.atmoDecay, alpha)
		atmosphere.Glare = numLerp(atmosphere.Glare, desiredGlare, alpha)
		atmosphere.Haze = numLerp(atmosphere.Haze, desiredHaze, alpha)

		if clouds then
			clouds.Cover = numLerp(clouds.Cover, target.cloudCover, alpha)
			clouds.Density = numLerp(clouds.Density, target.cloudDensity, alpha)
			clouds.Color = colorLerp(clouds.Color, target.cloudColor, alpha)
		end

		local tier = GameConfig.GraphicsTiers[activeGraphics] or GameConfig.GraphicsTiers.HDBalanced
		local desiredRays = math.max(0, target.sunRaysIntensity + areaMood.raysDelta)
		local bloomAreaScale = if isSmoothTier then 0.35 else 1.0
		local desiredBloom = math.max(0.18, (target.bloomIntensity + areaMood.bloomDelta * bloomAreaScale) * tier.bloomScale)

		sunRays.Intensity = numLerp(sunRays.Intensity, desiredRays, alpha)
		bloom.Intensity = numLerp(bloom.Intensity, desiredBloom, alpha)

		-- Water preserves distinct Ocean / River / Emerald Lagoon / Hot Spring identity by day,
		-- and settles into deep moonlit navy with restrained reflectance at night (no bright cyan horizon band)
		local curClock = Lighting.ClockTime
		local nightFactor = 0
		if curClock >= 18.3 then
			nightFactor = math.clamp((curClock - 18.3) / 1.9, 0, 1)
		elseif curClock <= 6.5 then
			nightFactor = math.clamp((6.5 - curClock) / 1.7, 0, 1)
		end
		local skySeasonWater = colorLerp(target.waterColor, seasonDef.waterTint, 0.45)
		local baseWater = colorLerp(localWaterCol, skySeasonWater, 0.28)
		local desiredWater = colorLerp(baseWater, Color3.fromRGB(10, 20, 40), nightFactor * 0.88)
		local dayReflectance = if isSmoothTier then 0.72 else 0.90
		terrain.WaterColor = colorLerp(terrain.WaterColor, desiredWater, alpha)
		terrain.WaterTransparency = numLerp(terrain.WaterTransparency, numLerp(localWaterTrans, 0.14, nightFactor), alpha)
		terrain.WaterWaveSize = numLerp(terrain.WaterWaveSize, localWaveSize * (if isSmoothTier then 0.75 else 1.0), alpha)
		terrain.WaterWaveSpeed = numLerp(terrain.WaterWaveSpeed, localWaveSpeed, alpha)
		terrain.WaterReflectance = numLerp(terrain.WaterReflectance, numLerp(dayReflectance, 0.38, nightFactor), alpha)

		local filter = if photoMode then findFilter(photoFilterId) else GameConfig.PhotoFilters[1]
		local desiredContrast = filter.contrast + (if photoMode then 0 else areaMood.contrastDelta)
		local desiredTint = if photoMode then filter.tint else colorLerp(filter.tint, areaMood.ccTint, 0.65)
		grading.Contrast = numLerp(grading.Contrast, desiredContrast, alpha)
		grading.Saturation = numLerp(grading.Saturation, filter.saturation, alpha)
		grading.Brightness = numLerp(grading.Brightness, filter.brightness, alpha)
		grading.TintColor = colorLerp(grading.TintColor, desiredTint, alpha)

		if photoMode then
			dof.FarIntensity = numLerp(dof.FarIntensity, photoBlur * 0.85, alpha)
			dof.FocusDistance = 24
			dof.InFocusRadius = numLerp(dof.InFocusRadius, 48 - photoBlur * 32, alpha)
		else
			dof.FarIntensity = numLerp(dof.FarIntensity, 0.14, alpha)
			dof.FocusDistance = 42
			dof.InFocusRadius = 60
		end
	end)

	-- Dynamic client-side warm lantern pools matching local ClockTime & mobile tier
	if now - lastLanternUpdate >= 0.35 then
		lastLanternUpdate = now
		if #lanternLights == 0 then
			scanLanternLights()
		end
		local ct = Lighting.ClockTime
		local isNight = (ct >= 19.0 or ct <= 5.8)
		local isDim = (ct >= 17.1 or ct <= 7.0)
		local lBright = if isNight then 2.85 elseif isDim then 1.45 else 0.25
		local baseRange = if isNight then 32 elseif isDim then 22 else 12
		local lRange = if isSmoothTier then baseRange * 0.78 else baseRange
		local lColor = Color3.fromRGB(255, 186, 102)
		for _, pl in ipairs(lanternLights) do
			if pl.Parent then
				pl.Brightness = lBright
				pl.Range = lRange
				pl.Color = lColor
			end
		end
		local bBright = if isNight then 3.4 elseif isDim then 2.4 else 1.6
		local bRange = if isNight then 56 elseif isDim then 48 else 40
		for _, bl in ipairs(beaconLights) do
			if bl.Parent then
				bl.Brightness = bBright
				bl.Range = bRange
			end
		end
		local foamCol = Color3.fromRGB(238, 244, 248):Lerp(Color3.fromRGB(154, 170, 194), nightFactor)
		local foamNightFade = nightFactor * 0.20
		for _, item in ipairs(shorelineFoamStrips) do
			local fp = item.part
			if fp.Parent then
				if isSmoothTier and item.smoothHide then
					fp.Transparency = 1
				elseif (fp.Position - refPos).Magnitude > 165 then
					fp.Transparency = 1
				else
					fp.Color = foamCol
					fp.Transparency = math.clamp(0.54 + foamNightFade + 0.12 * math.sin(now * 1.4 + item.phase), 0.44, 0.92)
				end
			end
		end
	end

	-- Winter-only Christmas Trees gentle fade in/out + mobile ground prop distance culling
	local winterTarget = if activeSeasonId == "Winter" or (activeSeasonId == "Auto" and seasonDisplay == "Winter") then 1 else 0
	if math.abs(winterTarget - winterVis) < 0.005 then
		winterVis = winterTarget
	else
		winterVis = numLerp(winterVis, winterTarget, math.clamp(dt * 1.8, 0.01, 0.15))
	end
	if #winterParts > 0 and math.abs(winterVis - lastAppliedWinterVis) > 0.005 then
		lastAppliedWinterVis = winterVis
		for _, wp in ipairs(winterParts) do
			if wp.part.Parent then
				wp.part.Transparency = numLerp(1, wp.origTrans, winterVis)
				wp.part.CanCollide = (winterVis > 0.5 and wp.origCollide)
			end
		end
		for _, wl in ipairs(winterLights) do
			if wl.light.Parent then
				wl.light.Enabled = (winterVis > 0.08)
				wl.light.Brightness = wl.origBright * winterVis
			end
		end
	end

	if now - lastDetailCullClock >= 0.45 and #detailPropsList > 0 then
		lastDetailCullClock = now
		local maxDist = if isSmoothTier then 105 else 155
		for _, entry in ipairs(detailPropsList) do
			local show = ((entry.pos - refPos).Magnitude <= maxDist) and not (isSmoothTier and entry.smoothHide)
			for _, pRec in ipairs(entry.parts) do
				if pRec.part.Parent then
					pRec.part.Transparency = if show then pRec.baseTrans else 1
				end
			end
		end
	end

	-- Seasonal & Weather Particles following camera
	if cam then
		local tier = GameConfig.GraphicsTiers[activeGraphics] or GameConfig.GraphicsTiers.HDBalanced
		local rateScale = tier.particleRateScale
		local cPos = cam.CFrame.Position
		weatherPart.CFrame = CFrame.new(cPos.X, cPos.Y + 26, cPos.Z)

		local isAlpineSnow = (cPos.Y >= 74)
		if activeWeather == "LightRain" then
			rainEmitter.Rate = 58 * rateScale
			snowEmitter.Rate = 0
			petalsEmitter.Rate = 0
			leavesEmitter.Rate = 0
			motesEmitter.Rate = 0
		elseif activeWeather == "GentleSnow" or seasonDef.particleMode == "Snow" or isAlpineSnow then
			rainEmitter.Rate = 0
			snowEmitter.Rate = (if activeWeather == "GentleSnow" or seasonDef.particleMode == "Snow" then 56 else 38) * rateScale
			petalsEmitter.Rate = 0
			leavesEmitter.Rate = 0
			motesEmitter.Rate = 0
		elseif seasonDef.particleMode == "Petals" then
			rainEmitter.Rate = 0
			snowEmitter.Rate = 0
			petalsEmitter.Rate = 24 * rateScale
			leavesEmitter.Rate = 0
			motesEmitter.Rate = 0
		elseif seasonDef.particleMode == "Leaves" then
			rainEmitter.Rate = 0
			snowEmitter.Rate = 0
			petalsEmitter.Rate = 0
			leavesEmitter.Rate = 24 * rateScale
			motesEmitter.Rate = 0
		else
			rainEmitter.Rate = 0
			snowEmitter.Rate = 0
			petalsEmitter.Rate = 0
			leavesEmitter.Rate = 0
			motesEmitter.Rate = 18 * rateScale
		end
	end
end)
