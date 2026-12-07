--!strict
-- AtmosphereClient.client.luau
-- Controls live sky presets, Smooth Sunset-to-Night cycle, HD/Ultra graphics tiers,
-- Photo Mode DOF/Color filters, and elevation-aware Snow/Mist particles.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local dataSyncRemote = Remotes:WaitForChild("DataSync") :: RemoteEvent
local clientBus = ReplicatedStorage:WaitForChild("ClientBus") :: BindableEvent

-- Ensure visual instances exist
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

-- Active local state
local activePresetId = "GoldenSunset"
local activeWeather = "Clear"
local activeGraphics = "HDBalanced"
local photoMode = false
local photoBlur = 0.25
local photoFilterId = "Natural"

-- Cache baseline emitter rates so Graphics Tiers scale cleanly
local fxFolder = Workspace:FindFirstChild("SolsticeDynamicFX")
local emitterBaseRates: { [ParticleEmitter]: number } = {}
local function registerEmitters(container: Instance)
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			emitterBaseRates[d] = d.Rate
		end
	end
end
if fxFolder then
	registerEmitters(fxFolder)
end
Workspace.ChildAdded:Connect(function(ch: Instance)
	if ch.Name == "SolsticeDynamicFX" then
		registerEmitters(ch)
	end
end)

-- Camera-attached Weather Box (Snow on mountain OR manual snow/rain)
local weatherPart = Instance.new("Part")
weatherPart.Name = "SolsticeLocalWeather"
weatherPart.Size = Vector3.new(72, 1, 72)
weatherPart.Anchored = true
weatherPart.CanCollide = false
weatherPart.Transparency = 1
weatherPart.CastShadow = false
weatherPart.Parent = Workspace

local snowEmitter = Instance.new("ParticleEmitter")
snowEmitter.Name = "AlpineSnow"
snowEmitter.Color = ColorSequence.new(Color3.fromRGB(246, 250, 255))
snowEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.22),
	NumberSequenceKeypoint.new(0.7, 0.30),
	NumberSequenceKeypoint.new(1, 0.08),
})
snowEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.25),
	NumberSequenceKeypoint.new(0.85, 0.35),
	NumberSequenceKeypoint.new(1, 1),
})
snowEmitter.Lifetime = NumberRange.new(3.2, 5.2)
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
	elseif ct >= 13.5 and ct < 17.65 then
		return blendPresets(day, sunset, (ct - 13.5) / 4.15)
	elseif ct >= 17.65 and ct < 18.45 then
		return blendPresets(sunset, dusk, (ct - 17.65) / 0.80)
	elseif ct >= 18.45 and ct < 20.2 then
		return blendPresets(dusk, night, (ct - 18.45) / 1.75)
	else
		return night
	end
end

local function applyGraphicsTier(tierId: string)
	local tier = GameConfig.GraphicsTiers[tierId] or GameConfig.GraphicsTiers.HDBalanced
	activeGraphics = tierId
	Lighting.GlobalShadows = tier.shadows
	Lighting.ShadowSoftness = tier.shadowSoftness
	sunRays.Enabled = tier.sunRays
	dof.Enabled = tier.dof or photoMode
	bloom.Enabled = tier.bloom
	if clouds then
		clouds.Enabled = tier.cloudsEnabled
	end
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

applyGraphicsTier(activeGraphics)

RunService.RenderStepped:Connect(function(dt: number)
	local alpha = math.clamp(dt * 2.5, 0.01, 0.25)

	local targetClock: number
	local target: GameConfig.AtmosphereDef
	if activePresetId == "LiveCycle" then
		targetClock = (Workspace:GetAttribute("ServerClockTime") :: number?) or 17.65
		target = sampleCycleTarget(targetClock)
	else
		target = GameConfig.AtmospherePresets[activePresetId] or GameConfig.AtmospherePresets.GoldenSunset
		targetClock = target.clockTime or 17.65
	end

	-- Smooth clock transition avoiding harsh jumps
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
	terrain.WaterColor = colorLerp(terrain.WaterColor, target.waterColor, alpha)

	-- Grading + Photo Filter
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

	-- Snow & Rain position follow + natural high-altitude snowfall
	local cam = Workspace.CurrentCamera
	if cam then
		local cPos = cam.CFrame.Position
		weatherPart.CFrame = CFrame.new(cPos.X, cPos.Y + 26, cPos.Z)
		local rateScale = tier.particleRateScale
		local isAlpineSnow = (cPos.Y >= 74)
		if activeWeather == "GentleSnow" or (activeWeather == "Clear" and isAlpineSnow) then
			snowEmitter.Rate = (if activeWeather == "GentleSnow" then 52 else 36) * rateScale
			rainEmitter.Rate = 0
		elseif activeWeather == "LightRain" then
			snowEmitter.Rate = 0
			rainEmitter.Rate = 58 * rateScale
		else
			snowEmitter.Rate = 0
			rainEmitter.Rate = 0
		end
	end
end)
