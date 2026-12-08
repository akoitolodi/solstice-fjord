--!strict
-- PlayerDataService.luau
-- Full-stack DataStore persistence for discovered viewpoints, fishing log, and preferences,
-- with graceful in-memory fallback when Studio API access is disabled.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))

local PlayerDataService = {}

local DATASTORE_NAME = "SolsticeFjord_PlayerData_v1"
local store: GlobalDataStore? = nil

pcall(function()
	store = DataStoreService:GetDataStore(DATASTORE_NAME)
end)

export type FishRecord = {
	count: number,
	bestKg: number,
}

export type PlayerProfile = {
	discoveries: { [string]: boolean },
	fishLog: { [string]: FishRecord },
	totalCatches: number,
	preferences: { [string]: any },
}

local profiles: { [Player]: PlayerProfile } = {}
local dirty: { [Player]: boolean } = {}
local dataSyncRemote: RemoteEvent? = nil
local prefRemote: RemoteEvent? = nil

local function deepCopy(tbl: any): any
	if type(tbl) ~= "table" then
		return tbl
	end
	local out = {}
	for k, v in pairs(tbl) do
		out[k] = deepCopy(v)
	end
	return out
end

local function makeDefaultProfile(): PlayerProfile
	return {
		discoveries = {},
		fishLog = {},
		totalCatches = 0,
		preferences = deepCopy(GameConfig.DefaultPreferences),
	}
end

local function reconcileProfile(raw: any): PlayerProfile
	local prof = makeDefaultProfile()
	if type(raw) ~= "table" then
		return prof
	end
	if type(raw.discoveries) == "table" then
		for k, v in pairs(raw.discoveries) do
			if type(k) == "string" and v == true then
				prof.discoveries[k] = true
			end
		end
	end
	if type(raw.fishLog) == "table" then
		for k, rec in pairs(raw.fishLog) do
			if type(k) == "string" and type(rec) == "table" then
				prof.fishLog[k] = {
					count = tonumber(rec.count) or 0,
					bestKg = tonumber(rec.bestKg) or 0,
				}
			end
		end
	end
	if type(raw.totalCatches) == "number" then
		prof.totalCatches = raw.totalCatches
	end
	if type(raw.preferences) == "table" then
		for k, v in pairs(raw.preferences) do
			if k == "audio" and type(v) == "table" then
				for ch, vol in pairs(v) do
					if type(vol) == "number" then
						prof.preferences.audio[ch] = math.clamp(vol, 0, 1)
					end
				end
			elseif prof.preferences[k] ~= nil and type(v) == type(prof.preferences[k]) then
				prof.preferences[k] = v
			end
		end
	end
	return prof
end

function PlayerDataService.LoadPlayer(player: Player): PlayerProfile
	local key = "player_" .. tostring(player.UserId)
	local loaded: any = nil
	if store then
		local ok, res = pcall(function()
			return store:GetAsync(key)
		end)
		if ok then
			loaded = res
		end
	end
	local prof = reconcileProfile(loaded)
	profiles[player] = prof
	dirty[player] = false
	PlayerDataService.SyncPlayer(player)
	return prof
end

function PlayerDataService.SavePlayer(player: Player)
	local prof = profiles[player]
	if not prof or not dirty[player] or not store then
		return
	end
	local key = "player_" .. tostring(player.UserId)
	local snapshot = deepCopy(prof)
	local ok = pcall(function()
		store:SetAsync(key, snapshot)
	end)
	if ok then
		dirty[player] = false
	end
end

function PlayerDataService.GetProfile(player: Player): PlayerProfile
	local prof = profiles[player]
	if not prof then
		prof = makeDefaultProfile()
		profiles[player] = prof
	end
	return prof
end

function PlayerDataService.SyncPlayer(player: Player)
	if not dataSyncRemote or not player.Parent then
		return
	end
	local prof = profiles[player]
	if prof then
		dataSyncRemote:FireClient(player, prof)
	end
end

function PlayerDataService.RecordDiscovery(player: Player, landmarkId: string): boolean
	local prof = PlayerDataService.GetProfile(player)
	if prof.discoveries[landmarkId] then
		return false
	end
	prof.discoveries[landmarkId] = true
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return true
end

function PlayerDataService.RecordCatch(player: Player, fishId: string, weightKg: number): (boolean, boolean)
	local prof = PlayerDataService.GetProfile(player)
	local rec = prof.fishLog[fishId]
	local isFirst = (rec == nil)
	local isNewRecord = false
	if not rec then
		rec = { count = 1, bestKg = weightKg }
		prof.fishLog[fishId] = rec
		isNewRecord = true
	else
		rec.count += 1
		if weightKg > rec.bestKg then
			rec.bestKg = weightKg
			isNewRecord = true
		end
	end
	prof.totalCatches += 1
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return isFirst, isNewRecord
end

function PlayerDataService.UpdatePreferences(player: Player, delta: any): (boolean, string?)
	if type(delta) ~= "table" then
		return false, "Invalid preference payload"
	end
	local prof = PlayerDataService.GetProfile(player)
	local changed = false
	if delta.atmosphere ~= nil then
		if type(delta.atmosphere) == "string" and GameConfig.AtmospherePresets[delta.atmosphere] then
			prof.preferences.atmosphere = delta.atmosphere
			changed = true
		else
			return false, "Unknown sky preset"
		end
	end
	if delta.season ~= nil then
		if type(delta.season) == "string" and GameConfig.Seasons[delta.season] then
			prof.preferences.season = delta.season
			changed = true
		else
			return false, "Unknown season"
		end
	end
	if delta.weather ~= nil then
		if type(delta.weather) == "string" and GameConfig.WeatherLabels[delta.weather] then
			prof.preferences.weather = delta.weather
			changed = true
		else
			return false, "Unknown weather overlay"
		end
	end
	if delta.graphics ~= nil then
		if type(delta.graphics) == "string" and GameConfig.GraphicsTiers[delta.graphics] then
			prof.preferences.graphics = delta.graphics
			changed = true
		else
			return false, "Unknown graphics preset"
		end
	end
	if delta.audioMuted ~= nil then
		if type(delta.audioMuted) == "boolean" then
			prof.preferences.audioMuted = delta.audioMuted
			changed = true
		else
			return false, "Invalid mute flag"
		end
	end
	if delta.musicMuted ~= nil then
		if type(delta.musicMuted) == "boolean" then
			prof.preferences.musicMuted = delta.musicMuted
			changed = true
		else
			return false, "Invalid music mute flag"
		end
	end
	if delta.audio ~= nil then
		if type(delta.audio) ~= "table" then
			return false, "Invalid audio payload"
		end
		for ch, vol in pairs(delta.audio) do
			if prof.preferences.audio[ch] ~= nil and type(vol) == "number" then
				prof.preferences.audio[ch] = math.clamp(vol, 0, 1)
				changed = true
			else
				return false, "Invalid audio channel"
			end
		end
	end
	if not changed then
		return false, "No valid preference fields supplied"
	end
	dirty[player] = true
	return true, nil
end

function PlayerDataService.Init(remotesFolder: Folder)
	dataSyncRemote = remotesFolder:WaitForChild("DataSync") :: RemoteEvent
	prefRemote = remotesFolder:WaitForChild("PreferenceUpdate") :: RemoteEvent
	if dataSyncRemote then
		InteractionRegistry.RegisterServerRemote(dataSyncRemote, "PlayerDataService")
		dataSyncRemote.OnServerEvent:Connect(function(player: Player)
			PlayerDataService.SyncPlayer(player)
		end)
	end
	if prefRemote then
		InteractionRegistry.RegisterServerRemote(prefRemote, "PlayerDataService")
		prefRemote.OnServerEvent:Connect(function(player: Player, delta: any)
			local ok, reason = PlayerDataService.UpdatePreferences(player, delta)
			if prefRemote then
				prefRemote:FireClient(player, { ok = ok, reason = reason })
			end
		end)
	end

	Players.PlayerAdded:Connect(function(player: Player)
		PlayerDataService.LoadPlayer(player)
	end)
	for _, existing in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			PlayerDataService.LoadPlayer(existing)
		end)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		PlayerDataService.SavePlayer(player)
		profiles[player] = nil
		dirty[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(90)
			for _, player in ipairs(Players:GetPlayers()) do
				PlayerDataService.SavePlayer(player)
			end
		end
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			PlayerDataService.SavePlayer(player)
		end
	end)
end

return PlayerDataService
