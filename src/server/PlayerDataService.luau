--!strict
-- PlayerDataService.luau
-- Full-stack DataStore v2 persistence with seamless v1->v2 migration, retroactive coin credit,
-- viewpoints, fishing log, postcards, cabin decor placements, shop-free unlocks, daily suggestions,
-- and graceful in-memory fallback when Studio API access is disabled.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))
local FishCatalog = require(Modules:WaitForChild("FishCatalog"))
local RewardCatalog = require(Modules:WaitForChild("RewardCatalog"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))

local PlayerDataService = {}

local DATASTORE_NAME_V2 = "SolsticeFjord_PlayerData_v2"
local DATASTORE_NAME_V1 = "SolsticeFjord_PlayerData_v1"
local storeV2: GlobalDataStore? = nil
local storeV1: GlobalDataStore? = nil

pcall(function()
	storeV2 = DataStoreService:GetDataStore(DATASTORE_NAME_V2)
	storeV1 = DataStoreService:GetDataStore(DATASTORE_NAME_V1)
end)

export type FishRecord = {
	count: number,
	bestKg: number,
}

export type EquippedState = {
	holdable: string,
	rod: string,
	kayak: string,
}

export type PlayerProfile = {
	schemaVersion: number,
	coins: number,
	discoveries: { [string]: boolean },
	fishLog: { [string]: FishRecord },
	totalCatches: number,
	postcards: { [string]: boolean },
	unlocks: { [string]: boolean },
	cabinDecor: { [string]: boolean },
	equipped: EquippedState,
	firstActivities: { [string]: boolean },
	dailyDay: number,
	dailyCompleted: { [string]: boolean },
	auroraUnlocked: boolean,
	auroraPreview: boolean,
	seenFirstHint: boolean,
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
		schemaVersion = 2,
		coins = 0,
		discoveries = {},
		fishLog = {},
		totalCatches = 0,
		postcards = {},
		unlocks = {
			CedarClassic = true,
			WarmCedar = true,
		},
		cabinDecor = {},
		equipped = {
			holdable = "",
			rod = "CedarClassic",
			kayak = "WarmCedar",
		},
		firstActivities = {},
		dailyDay = RewardCatalog.GetTodayKey(),
		dailyCompleted = {},
		auroraUnlocked = false,
		auroraPreview = false,
		seenFirstHint = false,
		preferences = deepCopy(GameConfig.DefaultPreferences),
	}
end

local function countTrue(tbl: { [string]: boolean }): number
	local n = 0
	for _, v in pairs(tbl) do
		if v == true then
			n += 1
		end
	end
	return n
end

local function countKeys(tbl: { [string]: any }): number
	local n = 0
	for _ in pairs(tbl) do
		n += 1
	end
	return n
end

local function ensureTodayRollover(prof: PlayerProfile): boolean
	local today = RewardCatalog.GetTodayKey()
	if prof.dailyDay ~= today then
		prof.dailyDay = today
		prof.dailyCompleted = {}
		return true
	end
	return false
end

local function CheckJournalCompletion(prof: PlayerProfile): boolean
	if prof.auroraUnlocked then
		return false
	end
	local discCount = countTrue(prof.discoveries)
	local fishCount = countKeys(prof.fishLog)
	local cardCount = countTrue(prof.postcards)
	local decorOwned = 0
	for _, d in ipairs(RewardCatalog.CabinDecor) do
		if prof.unlocks[d.id] == true then
			decorOwned += 1
		end
	end
	if
		discCount >= #WorldLayout.Landmarks
		and fishCount >= #FishCatalog.Species
		and cardCount >= #WorldLayout.Landmarks
		and decorOwned >= #RewardCatalog.CabinDecor
	then
		prof.auroraUnlocked = true
		prof.auroraPreview = true
		return true
	end
	return false
end

local function reconcileProfile(raw: any): PlayerProfile
	local prof = makeDefaultProfile()
	if type(raw) ~= "table" then
		return prof
	end
	if type(raw.coins) == "number" and raw.coins >= 0 then
		prof.coins = math.floor(raw.coins)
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
	if type(raw.postcards) == "table" then
		for k, v in pairs(raw.postcards) do
			if type(k) == "string" and v == true then
				prof.postcards[k] = true
			end
		end
	end
	if type(raw.unlocks) == "table" then
		for k, v in pairs(raw.unlocks) do
			if type(k) == "string" and v == true then
				prof.unlocks[k] = true
			end
		end
	end
	if type(raw.cabinDecor) == "table" then
		for k, v in pairs(raw.cabinDecor) do
			if type(k) == "string" and v == true and prof.unlocks[k] == true then
				prof.cabinDecor[k] = true
			end
		end
	end
	if type(raw.equipped) == "table" then
		if type(raw.equipped.holdable) == "string" and (raw.equipped.holdable == "" or prof.unlocks[raw.equipped.holdable] == true) then
			prof.equipped.holdable = raw.equipped.holdable
		end
		if type(raw.equipped.rod) == "string" and prof.unlocks[raw.equipped.rod] == true then
			prof.equipped.rod = raw.equipped.rod
		end
		if type(raw.equipped.kayak) == "string" and prof.unlocks[raw.equipped.kayak] == true then
			prof.equipped.kayak = raw.equipped.kayak
		end
	end
	if type(raw.firstActivities) == "table" then
		for k, v in pairs(raw.firstActivities) do
			if type(k) == "string" and v == true then
				prof.firstActivities[k] = true
			end
		end
	end
	if type(raw.dailyDay) == "number" then
		prof.dailyDay = math.floor(raw.dailyDay)
	end
	if type(raw.dailyCompleted) == "table" then
		for k, v in pairs(raw.dailyCompleted) do
			if type(k) == "string" and v == true then
				prof.dailyCompleted[k] = true
			end
		end
	end
	if type(raw.auroraUnlocked) == "boolean" then
		prof.auroraUnlocked = raw.auroraUnlocked
	end
	if type(raw.auroraPreview) == "boolean" then
		prof.auroraPreview = raw.auroraPreview and prof.auroraUnlocked
	end
	if type(raw.seenFirstHint) == "boolean" then
		prof.seenFirstHint = raw.seenFirstHint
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
	ensureTodayRollover(prof)
	CheckJournalCompletion(prof)
	return prof
end

function PlayerDataService.LoadPlayer(player: Player): PlayerProfile
	local key = "player_" .. tostring(player.UserId)
	local loadedV2: any = nil
	local loadedV1: any = nil
	if storeV2 then
		local ok, res = pcall(function()
			return storeV2:GetAsync(key)
		end)
		if ok then
			loadedV2 = res
		end
	end
	if loadedV2 == nil and storeV1 then
		local ok, res = pcall(function()
			return storeV1:GetAsync(key)
		end)
		if ok then
			loadedV1 = res
		end
	end

	local migratedFromV1 = (loadedV2 == nil and loadedV1 ~= nil)
	local prof = reconcileProfile(loadedV2 or loadedV1)
	if migratedFromV1 then
		local discCount = countTrue(prof.discoveries)
		local uniqueFishCount = countKeys(prof.fishLog)
		local retroCoins = discCount * 25 + prof.totalCatches * 20 + uniqueFishCount * 15
		prof.coins += retroCoins
	end
	prof.schemaVersion = 2
	profiles[player] = prof
	dirty[player] = migratedFromV1
	PlayerDataService.SyncPlayer(player)
	return prof
end

function PlayerDataService.SavePlayer(player: Player)
	local prof = profiles[player]
	if not prof or not dirty[player] or not storeV2 then
		return
	end
	local key = "player_" .. tostring(player.UserId)
	local snapshot = deepCopy(prof)
	local ok = pcall(function()
		storeV2:SetAsync(key, snapshot)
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
	ensureTodayRollover(prof)
	return prof
end

function PlayerDataService.SyncPlayer(player: Player)
	if not dataSyncRemote or not player.Parent then
		return
	end
	local prof = profiles[player]
	if prof then
		ensureTodayRollover(prof)
		dataSyncRemote:FireClient(player, prof)
	end
end

function PlayerDataService.AddCoins(player: Player, amount: number): number
	if amount <= 0 then
		return 0
	end
	local prof = PlayerDataService.GetProfile(player)
	local delta = math.floor(amount)
	prof.coins += delta
	dirty[player] = true
	return delta
end

function PlayerDataService.RecordDiscovery(player: Player, landmarkId: string): (boolean, number, boolean)
	local prof = PlayerDataService.GetProfile(player)
	if prof.discoveries[landmarkId] then
		return false, 0, false
	end
	prof.discoveries[landmarkId] = true
	local coinsAwarded = RewardCatalog.CoinRewards.ViewpointDiscovery
	prof.coins += coinsAwarded
	local auroraJustUnlocked = CheckJournalCompletion(prof)
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return true, coinsAwarded, auroraJustUnlocked
end

function PlayerDataService.RecordCatch(player: Player, fishId: string, weightKg: number, rarity: string?): (boolean, boolean, number, boolean)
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
	local baseCoins = RewardCatalog.CoinRewards.FishByRarity[rarity or "Common"] or 10
	local bonusCoins = if isFirst then RewardCatalog.CoinRewards.FirstSpeciesBonus else 0
	local totalCoins = baseCoins + bonusCoins
	prof.coins += totalCoins
	local auroraJustUnlocked = CheckJournalCompletion(prof)
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return isFirst, isNewRecord, totalCoins, auroraJustUnlocked
end

function PlayerDataService.RecordPostcard(player: Player, landmarkId: string): (boolean, number, boolean)
	if not WorldLayout.LandmarkById[landmarkId] then
		return false, 0, false
	end
	local prof = PlayerDataService.GetProfile(player)
	if prof.postcards[landmarkId] then
		return false, 0, false
	end
	prof.postcards[landmarkId] = true
	local coinsAwarded = RewardCatalog.CoinRewards.PostcardStamp
	prof.coins += coinsAwarded
	local auroraJustUnlocked = CheckJournalCompletion(prof)
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return true, coinsAwarded, auroraJustUnlocked
end

function PlayerDataService.RecordFirstActivity(player: Player, activityId: string): (boolean, number)
	local prof = PlayerDataService.GetProfile(player)
	if prof.firstActivities[activityId] then
		return false, 0
	end
	prof.firstActivities[activityId] = true
	local coinsAwarded = RewardCatalog.CoinRewards.FirstActivity
	prof.coins += coinsAwarded
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return true, coinsAwarded
end

function PlayerDataService.TryCompleteDaily(player: Player, kind: string, target: string): { string }
	local prof = PlayerDataService.GetProfile(player)
	ensureTodayRollover(prof)
	local todays = RewardCatalog.GetDailySuggestions(prof.dailyDay)
	local completedTitles: { string } = {}
	for _, s in ipairs(todays) do
		if s.kind == kind and s.target == target and prof.dailyCompleted[s.id] ~= true then
			prof.dailyCompleted[s.id] = true
			prof.coins += s.reward
			table.insert(completedTitles, s.title)
		end
	end
	if #completedTitles > 0 then
		dirty[player] = true
		PlayerDataService.SyncPlayer(player)
	end
	return completedTitles
end

function PlayerDataService.UnlockItem(player: Player, itemId: string): (boolean, string?, boolean)
	local cat, itemDef = RewardCatalog.FindUnlockItem(itemId)
	if not cat or not itemDef then
		return false, "Unknown collection item", false
	end
	local prof = PlayerDataService.GetProfile(player)
	if prof.unlocks[itemId] == true then
		return false, "Already unlocked", false
	end
	if prof.coins < itemDef.cost then
		return false, string.format("Need %d more coins", itemDef.cost - prof.coins), false
	end
	prof.coins -= itemDef.cost
	prof.unlocks[itemId] = true
	if cat == "CabinDecor" then
		prof.cabinDecor[itemId] = true
	elseif cat == "Holdable" then
		prof.equipped.holdable = itemId
	elseif cat == "Rod" then
		prof.equipped.rod = itemId
	elseif cat == "Kayak" then
		prof.equipped.kayak = itemId
	end
	local auroraJustUnlocked = CheckJournalCompletion(prof)
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return true, nil, auroraJustUnlocked
end

function PlayerDataService.EquipItem(player: Player, category: string, itemId: string): (boolean, string?)
	local prof = PlayerDataService.GetProfile(player)
	if category == "Holdable" then
		if itemId == "" then
			prof.equipped.holdable = ""
		elseif prof.unlocks[itemId] == true and RewardCatalog.HoldablesById[itemId] then
			prof.equipped.holdable = itemId
		else
			return false, "Holdable not unlocked"
		end
	elseif category == "Rod" then
		if prof.unlocks[itemId] == true and RewardCatalog.FishingRodsById[itemId] then
			prof.equipped.rod = itemId
		else
			return false, "Fishing rod not unlocked"
		end
	elseif category == "Kayak" then
		if prof.unlocks[itemId] == true and RewardCatalog.KayakFinishesById[itemId] then
			prof.equipped.kayak = itemId
		else
			return false, "Kayak finish not unlocked"
		end
	else
		return false, "Invalid equip category"
	end
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return true, nil
end

function PlayerDataService.ToggleCabinDecor(player: Player, decorId: string): (boolean, string?)
	if not RewardCatalog.CabinDecorById[decorId] then
		return false, "Unknown cabin decoration"
	end
	local prof = PlayerDataService.GetProfile(player)
	if prof.unlocks[decorId] ~= true then
		return false, "Unlock this decoration first"
	end
	prof.cabinDecor[decorId] = if prof.cabinDecor[decorId] == true then false else true
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return true, nil
end

function PlayerDataService.SetAuroraPreview(player: Player, enabled: boolean): (boolean, string?)
	local prof = PlayerDataService.GetProfile(player)
	if not prof.auroraUnlocked then
		return false, "Complete your Journal collections to awaken the Northern Lights"
	end
	prof.auroraPreview = (enabled == true)
	dirty[player] = true
	PlayerDataService.SyncPlayer(player)
	return true, nil
end

function PlayerDataService.MarkFirstHintSeen(player: Player): boolean
	local prof = PlayerDataService.GetProfile(player)
	if prof.seenFirstHint then
		return true
	end
	prof.seenFirstHint = true
	dirty[player] = true
	return true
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
