--!strict
-- AtmosphereClient.client.luau
-- Full 4-Season visual engine (Terrain palette + Foliage canopies + Seasonal particles + Water tint),
-- Dynamic Sky presets / Live Cycle, HD/Ultra graphics tiers, and Photo Mode DOF/Color filters.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local GameConfig = require(Modules:WaitForChild("GameConfig"))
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
local _sky = ensureLightChild("Sky", "SolsticeSky") :: Sky
local sunRays = ensureLightChild("SunRaysEffect", "SunsetRays") :: SunRaysEffect
local bloom = ensureLightChild("BloomEffect", "SolsticeBloom") :: BloomEffect
local grading = ensureLightChild("ColorCorrectionEffect", "SolsticeGrading") :: ColorCorrectionEffect
local dof = ensureLightChild("DepthOfFieldEffect", "SolsticeDOF") :: DepthOfFieldEffect

local terrain = Workspace.Terrain
local clouds = terrain:FindFirstChildOfClass("Clouds")
if not clouds then
	local c = Instance.new("Clouds")
	c.Name = "SolsticeClouds"
	c.Parent = terrain
	clouds = c
end

pcall(function()
	(Lighting :: any).LightingStyle = Enum.LightingStyle.Realistic
	(Lighting :: any).PrioritizeLightingQuality = true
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

-- Cache world emitters for Graphics tier scaling
local emitterBaseRates: { [ParticleEmitter]: number } = {}
local function registerFxEmitters(container: Instance)
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			emitterBaseRates[d] = d.Rate
		end
	end
end
local fxFolder = Workspace:FindFirstChild("SolsticeDynamicFX")
if fxFolder then
	registerFxEmitters(fxFolder)
end
Workspace.ChildAdded:Connect(function(ch: Instance)
	if ch.Name == "SolsticeDynamicFX" then
		registerFxEmitters(ch)
	end
end)

-- Track foliage parts cleanly by naming convention for live seasonal transformations
type FoliageEntry = {
	part: BasePart,
	group: "Evergreen" | "Deciduous" | "SpringZone" | "AutumnZone",
	altBit: boolean,
	elevY: number,
}
local foliageList: { FoliageEntry } = {}
local foliageTracked: { [Instance]: boolean } = {}

local function scanFoliage()
	local world = Workspace:FindFirstChild("SolsticeWorld")
	if not world then
		return
	end
	local nature = world:FindFirstChild("Nature")
	if not nature then
		return
	end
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
				})
			end
		end
	end
end

scanFoliage()
Workspace.ChildAdded:Connect(function(ch: Instance)
	if ch.Name == "SolsticeWorld" then
		task.defer(scanFoliage)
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
	elseif ct >= 13.5 and ct < 17.55 then
		return blendPresets(day, sunset, (ct - 13.5) / 4.05)
	elseif ct >= 17.55 and ct < 18.35 then
		return blendPresets(sunset, dusk, (ct - 17.55) / 0.80)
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
		terrain:SetMaterialColor(Enum.Material.Sand, s.sand)
		terrain:SetMaterialColor(Enum.Material.Rock, s.rock)
		terrain:SetMaterialColor(Enum.Material.Slate, s.slate)
	end)

	if #foliageList == 0 then
		scanFoliage()
	end

	local snowWhite = Color3.fromRGB(224, 236, 248)
	for _, entry in ipairs(foliageList) do
		local p = entry.part
		if p.Parent then
			if entry.group == "Evergreen" then
				if entry.elevY >= 78 and not entry.altBit then
					p.Color = snowWhite
				else
					p.Color = if entry.altBit then s.evergreenA else s.evergreenB
				end
			elseif entry.group == "SpringZone" then
				if s.id == "Winter" then
					p.Color = s.deciduousA
				elseif s.id == "Autumn" then
					p.Color = s.deciduousB
				else
					p.Color = if entry.altBit then Color3.fromRGB(246, 186, 208) else Color3.fromRGB(252, 232, 240)
				end
			elseif entry.group == "AutumnZone" then
				if s.id == "Winter" then
					p.Color = s.deciduousA
				elseif s.id == "Spring" then
					p.Color = Color3.fromRGB(116, 174, 92)
				else
					p.Color = if entry.altBit then Color3.fromRGB(218, 86, 48) else Color3.fromRGB(236, 168, 56)
				end
			else
				p.Color = if entry.altBit then s.deciduousA else s.deciduousB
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
	end
end)

clientBus.Event:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "SetAtmosphere" and type(msg.id) == "string" and GameConfig.AtmospherePresets[msg.id] then
		activePresetId = msg.id
	elseif msg.type == "SetSeason" and type(msg.id) == "string" and GameConfig.Seasons[msg.id] then
		activeSeasonId = msg.id
		lastSeasonApplyClock = -10
	elseif msg.type == "SetWeather" and type(msg.id) == "string" then
		activeWeather = msg.id
	elseif msg.type == "SetGraphics" and type(msg.id) == "string" and GameConfig.GraphicsTiers[msg.id] then
		applyGraphicsTier(msg.id)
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

RunService.RenderStepped:Connect(function(dt: number)
	local alpha = math.clamp(dt * 2.5, 0.01, 0.25)

	local targetClock: number
	local target: GameConfig.AtmosphereDef
	if activePresetId == "LiveCycle" then
		targetClock = (Workspace:GetAttribute("ServerClockTime") :: number?) or 17.55
		target = sampleCycleTarget(targetClock)
	else
		target = GameConfig.AtmospherePresets[activePresetId] or GameConfig.AtmospherePresets.GoldenSunset
		targetClock = target.clockTime or 17.55
	end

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
		local clockDiff = targetClock - Lighting.ClockTime
		if math.abs(clockDiff) > 12 then
			Lighting.ClockTime = targetClock
		else
			Lighting.ClockTime = numLerp(Lighting.ClockTime, targetClock, math.clamp(dt * 3.0, 0.02, 0.3))
		end

		Lighting.GeographicLatitude = numLerp(Lighting.GeographicLatitude, target.geographicLatitude, alpha)
		Lighting.Brightness = numLerp(Lighting.Brightness, target.brightness, alpha)
		Lighting.ExposureCompensation = numLerp(Lighting.ExposureCompensation, target.exposure, alpha)
		Lighting.Ambient = colorLerp(Lighting.Ambient, target.ambient, alpha)
		Lighting.OutdoorAmbient = colorLerp(Lighting.OutdoorAmbient, target.outdoorAmbient, alpha)
		Lighting.ColorShift_Top = colorLerp(Lighting.ColorShift_Top, target.colorShiftTop, alpha)
		Lighting.ColorShift_Bottom = colorLerp(Lighting.ColorShift_Bottom, target.colorShiftBottom, alpha)

		atmosphere.Density = numLerp(atmosphere.Density, target.atmoDensity, alpha)
		atmosphere.Offset = numLerp(atmosphere.Offset, target.atmoOffset, alpha)
		atmosphere.Color = colorLerp(atmosphere.Color, target.atmoColor, alpha)
		atmosphere.Decay = colorLerp(atmosphere.Decay, target.atmoDecay, alpha)
		atmosphere.Glare = numLerp(atmosphere.Glare, target.atmoGlare, alpha)
		atmosphere.Haze = numLerp(atmosphere.Haze, target.atmoHaze, alpha)

		if clouds then
			clouds.Cover = numLerp(clouds.Cover, target.cloudCover, alpha)
			clouds.Density = numLerp(clouds.Density, target.cloudDensity, alpha)
			clouds.Color = colorLerp(clouds.Color, target.cloudColor, alpha)
		end

		local tier = GameConfig.GraphicsTiers[activeGraphics] or GameConfig.GraphicsTiers.HDBalanced
		sunRays.Intensity = numLerp(sunRays.Intensity, target.sunRaysIntensity, alpha)
		bloom.Intensity = numLerp(bloom.Intensity, target.bloomIntensity * tier.bloomScale, alpha)

		-- Water blends sky mood + active season water tint
		local desiredWater = colorLerp(target.waterColor, seasonDef.waterTint, 0.45)
		terrain.WaterColor = colorLerp(terrain.WaterColor, desiredWater, alpha)

		local filter = if photoMode then findFilter(photoFilterId) else GameConfig.PhotoFilters[1]
		grading.Contrast = numLerp(grading.Contrast, filter.contrast, alpha)
		grading.Saturation = numLerp(grading.Saturation, filter.saturation, alpha)
		grading.Brightness = numLerp(grading.Brightness, filter.brightness, alpha)
		grading.TintColor = colorLerp(grading.TintColor, filter.tint, alpha)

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

	-- Seasonal & Weather Particles following camera
	local cam = Workspace.CurrentCamera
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
