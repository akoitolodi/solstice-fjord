--!strict
-- AmbientAudio.client.luau
-- Layered 6-channel spatial-blended soundscape:
-- Ocean (2-layer swell), River & Waterfall Splash, Alpine Wind + Gusts, Forest Birds/Crickets,
-- Campfire, Soft Chimes/UI/Traversal One-Shots, Surface Footsteps, and Day/Night Calm Music.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))
local TerrainMath = require(Modules:WaitForChild("TerrainMath"))
local SoundCatalog = require(Modules:WaitForChild("SoundCatalog"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))
local Remotes = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "Remotes", 15) :: Folder
local dataSyncRemote = Remotes:WaitForChild("DataSync") :: RemoteEvent
local toastRemote = Remotes:WaitForChild("WorldToast") :: RemoteEvent
local clientBus = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "ClientBus", 15) :: BindableEvent

InteractionRegistry.RegisterClientRemote(dataSyncRemote, "AmbientAudio")
InteractionRegistry.RegisterClientRemote(toastRemote, "AmbientAudio")

local audioFolder = Instance.new("Folder")
audioFolder.Name = "SolsticeAmbientAudio"
audioFolder.Parent = SoundService

local oceanDeepSound = SoundCatalog.CreateSound("OceanSurfDeep", audioFolder)
local oceanFoamSound = SoundCatalog.CreateSound("OceanSurfFoam", audioFolder)
local riverSound = SoundCatalog.CreateSound("RiverRush", audioFolder)
local waterfallSound = SoundCatalog.CreateSound("WaterfallSplash", audioFolder)
local windLowSound = SoundCatalog.CreateSound("WindLow", audioFolder)
local windGustSound = SoundCatalog.CreateSound("WindGust", audioFolder)
local fireSound = SoundCatalog.CreateSound("CampfireCrackle", audioFolder)
local cricketsSound = SoundCatalog.CreateSound("ForestCricketsNight", audioFolder)

local hasCustomForestDay = SoundCatalog.HasCustomOverride("ForestBirdsDay")
local hasCustomMusicDay = SoundCatalog.HasCustomOverride("MusicDay")
local hasCustomMusicNight = SoundCatalog.HasCustomOverride("MusicNight")

local forestDayLoop: Sound? = nil
if hasCustomForestDay then
	local s = SoundCatalog.CreateSound("ForestBirdsDay", audioFolder)
	s.Looped = true
	s.Volume = 0
	s:Play()
	forestDayLoop = s
end

local musicDayLoop: Sound? = nil
if hasCustomMusicDay then
	local s = SoundCatalog.CreateSound("MusicDay", audioFolder)
	s.Looped = true
	s.Volume = 0
	s:Play()
	musicDayLoop = s
end

local musicNightLoop: Sound? = nil
if hasCustomMusicNight then
	local s = SoundCatalog.CreateSound("MusicNight", audioFolder)
	s.Looped = true
	s.Volume = 0
	s:Play()
	musicNightLoop = s
end

for _, snd in ipairs({ oceanDeepSound, oceanFoamSound, riverSound, waterfallSound, windLowSound, windGustSound, fireSound, cricketsSound }) do
	snd.Volume = 0
	snd:Play()
end

local audioMuted = false
local musicMuted = false
local mixer = {
	Ocean = GameConfig.DefaultPreferences.audio.Ocean,
	River = GameConfig.DefaultPreferences.audio.River,
	Wind = GameConfig.DefaultPreferences.audio.Wind,
	Campfire = GameConfig.DefaultPreferences.audio.Campfire,
	Chimes = GameConfig.DefaultPreferences.audio.Chimes,
	Music = GameConfig.DefaultPreferences.audio.Music,
}

local function syncAudioClientState()
	InteractionRegistry.ClientState.audioMuted = audioMuted
	InteractionRegistry.ClientState.musicMuted = musicMuted
end
syncAudioClientState()

dataSyncRemote.OnClientEvent:Connect(function(profile: any)
	if type(profile) == "table" and type(profile.preferences) == "table" then
		local p = profile.preferences
		if type(p.audioMuted) == "boolean" then
			audioMuted = p.audioMuted
		end
		if type(p.musicMuted) == "boolean" then
			musicMuted = p.musicMuted
		end
		if type(p.audio) == "table" then
			for ch, val in pairs(p.audio) do
				if mixer[ch] ~= nil and type(val) == "number" then
					mixer[ch] = math.clamp(val, 0, 1)
				end
			end
		end
		syncAudioClientState()
	end
end)

local function playSfx(slotName: string, volScale: number?)
	if audioMuted then
		return
	end
	local finalScale = math.min(1.0, volScale or 1.0)
	if finalScale <= 0.01 then
		return
	end
	SoundCatalog.PlayOneShot(slotName, audioFolder, finalScale)
end

clientBus.Event:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "SetAudioChannel" and type(msg.channel) == "string" and type(msg.value) == "number" then
		if mixer[msg.channel] ~= nil then
			mixer[msg.channel] = math.clamp(msg.value, 0, 1)
		end
	elseif msg.type == "SetAudioMuted" and type(msg.muted) == "boolean" then
		audioMuted = msg.muted
		syncAudioClientState()
	elseif msg.type == "SetMusicMuted" and type(msg.muted) == "boolean" then
		musicMuted = msg.muted
		syncAudioClientState()
	elseif msg.type == "PlayUiTap" then
		playSfx("UiTap", mixer.Chimes)
	elseif msg.type == "PlayMenuOpen" then
		playSfx("MenuOpen", mixer.Chimes)
	elseif msg.type == "PlayMenuClose" then
		playSfx("MenuClose", mixer.Chimes)
	elseif msg.type == "PlayShutter" then
		playSfx("ShutterClick", math.max(0.35, mixer.Chimes))
	elseif msg.type == "PlaySitSound" then
		playSfx("SitDown", math.max(0.45, mixer.Chimes))
	elseif msg.type == "PlayKayakPaddle" then
		playSfx("KayakPaddle", math.max(0.45, mixer.River))
	elseif msg.type == "PlayGliderWhoosh" then
		playSfx("GliderWhoosh", math.max(0.45, mixer.Wind))
	end
end)

InteractionRegistry.RegisterClientModule("AmbientAudio")

toastRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) == "table" and payload.chime == true then
		playSfx("DiscoveryChime", mixer.Chimes)
	end
end)

-- Mute default Roblox footsteps cleanly so surface-aware cozy footsteps take over
local function silenceDefaultSteps(char: Model)
	local root = char:WaitForChild("HumanoidRootPart", 8)
	if root then
		local runSnd = root:FindFirstChild("Running")
		if runSnd and runSnd:IsA("Sound") then
			runSnd.Volume = 0
		end
		root.ChildAdded:Connect(function(ch: Instance)
			if ch.Name == "Running" and ch:IsA("Sound") then
				ch.Volume = 0
			end
		end)
	end
end
if localPlayer.Character then
	task.spawn(silenceDefaultSteps, localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(silenceDefaultSteps)

local function surfaceFootstepPreset(mat: Enum.Material): string
	if mat == Enum.Material.Sand then
		return "FootstepSand"
	elseif mat == Enum.Material.Snow or mat == Enum.Material.Glacier or mat == Enum.Material.Ice then
		return "FootstepSnow"
	elseif mat == Enum.Material.Wood or mat == Enum.Material.WoodPlanks then
		return "FootstepWood"
	elseif
		mat == Enum.Material.Rock
		or mat == Enum.Material.Slate
		or mat == Enum.Material.Granite
		or mat == Enum.Material.Cobblestone
		or mat == Enum.Material.Basalt
		or mat == Enum.Material.Marble
		or mat == Enum.Material.Concrete
		or mat == Enum.Material.Pebble
		or mat == Enum.Material.Brick
	then
		return "FootstepStone"
	end
	return "FootstepGrass"
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function computeDayWeight(ct: number): number
	if ct >= 7.0 and ct < 18.0 then
		return 1.0
	elseif ct >= 5.5 and ct < 7.0 then
		return (ct - 5.5) / 1.5
	elseif ct >= 18.0 and ct < 19.8 then
		return 1.0 - (ct - 18.0) / 1.8
	end
	return 0.0
end

local DAY_NOTES = { 0.50, 0.5625, 0.667, 0.75, 0.89, 0.75 }
local NIGHT_NOTES = { 0.333, 0.375, 0.445, 0.50 }
local nextMusicNoteAt = os.clock() + 1.8
local musicNoteIdx = 1
local nextBirdNoteAt = os.clock() + 3.5
local lastStepAt = 0.0

RunService.Heartbeat:Connect(function(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	local pos = cam.CFrame.Position
	local muteScale = if audioMuted then 0 else 1
	local ct = Lighting.ClockTime
	local dayW = computeDayWeight(ct)
	local nightW = 1.0 - dayW

	-- 1. Two-layer ocean waves with out-of-phase slow volume swells
	local oceanDist = math.max(0, pos.X + 75)
	local oceanSpatial = math.clamp(1.0 - oceanDist / 195, 0.08, 1.0)
	local deepSwell = 0.72 + 0.28 * math.sin(now * 0.23)
	local foamSwell = 0.65 + 0.35 * math.sin(now * 0.36 + 1.6)
	local targetOceanDeep = SoundCatalog.NormalizeVolume(SoundCatalog.Presets.OceanSurfDeep.Volume * oceanSpatial * deepSwell * mixer.Ocean * muteScale)
	local targetOceanFoam = SoundCatalog.NormalizeVolume(SoundCatalog.Presets.OceanSurfFoam.Volume * oceanSpatial * foamSwell * mixer.Ocean * muteScale)

	-- 2. River flow + distinct brighter waterfall splash near Emerald Falls
	local rcZ = TerrainMath.riverCenterZ(pos.X)
	local riverDist = if pos.X > -110 and pos.X < 185 then math.abs(pos.Z - rcZ) else 200
	local riverSpatial = math.clamp(1.0 - riverDist / 92, 0, 0.90)
	local wfDist = (pos - Vector3.new(126, 12, -10)).Magnitude
	local wfSpatial = math.clamp(1.0 - wfDist / 96, 0, 1.0)
	local targetRiver = SoundCatalog.NormalizeVolume(SoundCatalog.Presets.RiverRush.Volume * riverSpatial * mixer.River * muteScale)
	local targetFalls = SoundCatalog.NormalizeVolume(SoundCatalog.Presets.WaterfallSplash.Volume * wfSpatial * mixer.River * muteScale)

	-- 3. Soft low wind + natural intermittent ridge gusts
	local windSpatial = math.clamp((pos.Y + 10) / 140, 0.22, 1.0)
	local gustEnv = math.max(0, math.sin(now * 0.21) * math.sin(now * 0.09 + 1.1))
	local targetWindLow = SoundCatalog.NormalizeVolume(SoundCatalog.Presets.WindLow.Volume * windSpatial * mixer.Wind * muteScale)
	local targetWindGust = SoundCatalog.NormalizeVolume(SoundCatalog.Presets.WindGust.Volume * windSpatial * (gustEnv ^ 1.5) * mixer.Wind * muteScale)

	-- 4. Nearest Campfire warmth
	local minFireDist = 999
	for _, cf in ipairs(WorldLayout.Campfires) do
		local d = (pos - cf.position).Magnitude
		if d < minFireDist then
			minFireDist = d
		end
	end
	local fireSpatial = math.clamp(1.0 - minFireDist / 38, 0, 1)
	local targetFire = SoundCatalog.NormalizeVolume(SoundCatalog.Presets.CampfireCrackle.Volume * fireSpatial * mixer.Campfire * muteScale)

	-- 5. Woodland birds by day & gentle crickets by night
	local forestSpatial = math.clamp(1.0 - ((pos - Vector3.new(82, 16, 114)).Magnitude / 155), 0.10, 1.0) * math.clamp(1.0 - (pos.Y - 45) / 45, 0.1, 1.0)
	local targetCrickets = SoundCatalog.NormalizeVolume(SoundCatalog.Presets.ForestCricketsNight.Volume * forestSpatial * nightW * mixer.Wind * muteScale)
	local targetDayBirds = SoundCatalog.NormalizeVolume(SoundCatalog.Presets.ForestBirdsDay.Volume * forestSpatial * dayW * mixer.Wind * muteScale)
	if forestDayLoop then
		forestDayLoop.Volume = lerp(forestDayLoop.Volume, targetDayBirds, math.clamp(dt * 3, 0.02, 0.2))
	elseif not audioMuted and not InteractionRegistry.TestMode and dayW > 0.25 and forestSpatial > 0.28 and mixer.Wind > 0.08 then
		if now >= nextBirdNoteAt then
			nextBirdNoteAt = now + 4.5 + math.random() * 6.5
			SoundCatalog.PlayOneShot("ForestBirdsDay", audioFolder, forestSpatial * dayW * mixer.Wind * 0.65)
		end
	end

	-- 6. Calm Day/Night Music Channel (respects master mute + musicMuted)
	local musicScale = if (audioMuted or musicMuted) then 0 else math.clamp(mixer.Music, 0, 1)
	if musicDayLoop then
		local tDay = SoundCatalog.NormalizeVolume(0.28 * dayW * musicScale)
		musicDayLoop.Volume = lerp(musicDayLoop.Volume, tDay, math.clamp(dt * 1.5, 0.01, 0.12))
	end
	if musicNightLoop then
		local tNight = SoundCatalog.NormalizeVolume(0.26 * nightW * musicScale)
		musicNightLoop.Volume = lerp(musicNightLoop.Volume, tNight, math.clamp(dt * 1.5, 0.01, 0.12))
	end
	if (not musicDayLoop or not musicNightLoop) and musicScale > 0.01 and not InteractionRegistry.TestMode then
		if now >= nextMusicNoteAt then
			nextMusicNoteAt = now + (if dayW >= 0.5 then 2.8 + math.random() * 1.6 else 3.8 + math.random() * 2.2)
			local isDayNote = (dayW >= 0.5)
			if (isDayNote and not musicDayLoop) or (not isDayNote and not musicNightLoop) then
				local notes = if isDayNote then DAY_NOTES else NIGHT_NOTES
				local pitch = notes[((musicNoteIdx - 1) % #notes) + 1]
				musicNoteIdx += 1
				local slotName = if isDayNote then "MusicDay" else "MusicNight"
				SoundCatalog.PlayOneShot(slotName, audioFolder, math.clamp(musicScale * 1.15, 0, 1.0), pitch)
			end
		end
	end

	-- Smoothly blend all continuous loop volumes (normalized & capped)
	local alpha = math.clamp(dt * 4, 0.02, 0.25)
	oceanDeepSound.Volume = lerp(oceanDeepSound.Volume, targetOceanDeep, alpha)
	oceanFoamSound.Volume = lerp(oceanFoamSound.Volume, targetOceanFoam, alpha)
	riverSound.Volume = lerp(riverSound.Volume, targetRiver, alpha)
	waterfallSound.Volume = lerp(waterfallSound.Volume, targetFalls, alpha)
	windLowSound.Volume = lerp(windLowSound.Volume, targetWindLow, alpha)
	windGustSound.Volume = lerp(windGustSound.Volume, targetWindGust, alpha)
	fireSound.Volume = lerp(fireSound.Volume, targetFire, alpha)
	cricketsSound.Volume = lerp(cricketsSound.Volume, targetCrickets, alpha)

	-- 7. Surface-Aware Soft Footsteps
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if char and hum and hum.Health > 0 and not audioMuted and not InteractionRegistry.TestMode then
		local isMoving = hum.MoveDirection.Magnitude > 0.18
		local grounded = (hum.FloorMaterial ~= Enum.Material.Air and not hum.Sit and char:GetAttribute("SolsticeGliding") ~= true)
		if isMoving and grounded and (now - lastStepAt) >= 0.42 then
			lastStepAt = now
			local stepPreset = surfaceFootstepPreset(hum.FloorMaterial)
			SoundCatalog.PlayOneShot(stepPreset, audioFolder, math.clamp(0.45 + mixer.Chimes * 0.55, 0.35, 1.0))
		end
	end
end)
