--!strict
-- AmbientAudio.client.luau
-- 5-channel spatial-blended relaxing soundscape: Ocean Waves, River & Waterfall, Alpine Wind, Campfire, and Soft Chimes.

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

local oceanSound = SoundCatalog.CreateSound("OceanSurf", audioFolder)
local riverSound = SoundCatalog.CreateSound("RiverRush", audioFolder)
local windSound = SoundCatalog.CreateSound("AlpineBreeze", audioFolder)
local fireSound = SoundCatalog.CreateSound("CampfireCrackle", audioFolder)

oceanSound.Volume = 0
riverSound.Volume = 0
windSound.Volume = 0
fireSound.Volume = 0

oceanSound:Play()
riverSound:Play()
windSound:Play()
fireSound:Play()

local audioMuted = false
local mixer = {
	Ocean = GameConfig.DefaultPreferences.audio.Ocean,
	River = GameConfig.DefaultPreferences.audio.River,
	Wind = GameConfig.DefaultPreferences.audio.Wind,
	Campfire = GameConfig.DefaultPreferences.audio.Campfire,
	Chimes = GameConfig.DefaultPreferences.audio.Chimes,
}

dataSyncRemote.OnClientEvent:Connect(function(profile: any)
	if type(profile) == "table" and type(profile.preferences) == "table" then
		local p = profile.preferences
		if type(p.audioMuted) == "boolean" then
			audioMuted = p.audioMuted
		end
		if type(p.audio) == "table" then
			for ch, val in pairs(p.audio) do
				if mixer[ch] ~= nil and type(val) == "number" then
					mixer[ch] = math.clamp(val, 0, 1)
				end
			end
		end
	end
end)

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
	elseif msg.type == "PlayUiTap" then
		if not audioMuted and mixer.Chimes > 0.02 then
			SoundCatalog.PlayOneShot("UiTap", audioFolder, mixer.Chimes)
		end
	elseif msg.type == "PlayMenuOpen" then
		if not audioMuted and mixer.Chimes > 0.02 then
			SoundCatalog.PlayOneShot("MenuOpen", audioFolder, mixer.Chimes)
		end
	elseif msg.type == "PlayMenuClose" then
		if not audioMuted and mixer.Chimes > 0.02 then
			SoundCatalog.PlayOneShot("MenuClose", audioFolder, mixer.Chimes)
		end
	elseif msg.type == "PlayShutter" then
		if not audioMuted then
			SoundCatalog.PlayOneShot("ShutterClick", audioFolder, math.max(0.35, mixer.Chimes))
		end
	end
end)

toastRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) == "table" and payload.chime == true then
		if not audioMuted and mixer.Chimes > 0.02 then
			SoundCatalog.PlayOneShot("DiscoveryChime", audioFolder, mixer.Chimes)
		end
	end
end)

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

RunService.Heartbeat:Connect(function(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local pos = cam.CFrame.Position
	local muteScale = if audioMuted then 0 else 1

	-- 1. Ocean wave proximity (strongest west of X = -45)
	local oceanDist = math.max(0, pos.X + 75)
	local oceanSpatial = math.clamp(1.0 - oceanDist / 190, 0.08, 1.0)
	local targetOcean = (SoundCatalog.Presets.OceanSurf.Volume or 0.24) * oceanSpatial * mixer.Ocean * muteScale

	-- 2. River & Waterfall proximity
	local rcZ = TerrainMath.riverCenterZ(pos.X)
	local riverDist = if pos.X > -110 and pos.X < 185 then math.abs(pos.Z - rcZ) else 200
	local wfDist = (pos - Vector3.new(128, 12, -10)).Magnitude
	local riverSpatial = math.max(math.clamp(1.0 - riverDist / 90, 0, 0.85), math.clamp(1.0 - wfDist / 110, 0, 1.0))
	local targetRiver = (SoundCatalog.Presets.RiverRush.Volume or 0.22) * riverSpatial * mixer.River * muteScale

	-- 3. Alpine Wind scales gently with elevation
	local windSpatial = math.clamp((pos.Y + 10) / 140, 0.22, 1.0)
	local targetWind = (SoundCatalog.Presets.AlpineBreeze.Volume or 0.18) * windSpatial * mixer.Wind * muteScale

	-- 4. Nearest Campfire warmth
	local minFireDist = 999
	for _, cf in ipairs(WorldLayout.Campfires) do
		local d = (pos - cf.position).Magnitude
		if d < minFireDist then
			minFireDist = d
		end
	end
	local fireSpatial = math.clamp(1.0 - minFireDist / 38, 0, 1)
	local targetFire = (SoundCatalog.Presets.CampfireCrackle.Volume or 0.16) * fireSpatial * mixer.Campfire * muteScale

	local alpha = math.clamp(dt * 4, 0.02, 0.25)
	oceanSound.Volume = lerp(oceanSound.Volume, targetOcean, alpha)
	riverSound.Volume = lerp(riverSound.Volume, targetRiver, alpha)
	windSound.Volume = lerp(windSound.Volume, targetWind, alpha)
	fireSound.Volume = lerp(fireSound.Volume, targetFire, alpha)
end)
