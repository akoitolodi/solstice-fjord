--!strict
-- ActivityService.luau
-- Server-authoritative manager for Landmark Discoveries, Fast Travel, Wooden Kayaks, Cozy Fishing,
-- Alpine Hang-Gliders, Coins, Postcards, Cabin Decor, Unlocks, Emotes, and Daily Gentle Suggestions.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))
local FishCatalog = require(Modules:WaitForChild("FishCatalog"))
local RewardCatalog = require(Modules:WaitForChild("RewardCatalog"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local ActivityService = {}

local activeKayaks: { [Player]: Model } = {}
local lastTeleport: { [Player]: number } = {}
local fishingState: { [Player]: { state: string, biome: string, sessionId: number } } = {}
local fishingCounter = 0

local toastRemote: RemoteEvent
local fishingRemote: RemoteEvent
local gliderRemote: RemoteEvent
local fastTravelRemote: RemoteEvent
local boatRemote: RemoteEvent
local progressionRemote: RemoteEvent

local function notifyAuroraUnlocked(player: Player)
	toastRemote:FireClient(player, {
		title = "Northern Lights Awakened",
		subtitle = "Journal Complete! Look above Glacier Summit & toggle anytime in Journal",
		chime = true,
	})
end

local function awardFirstActivityAndDaily(player: Player, activityId: string)
	local isFirst, firstCoins = PlayerDataService.RecordFirstActivity(player, activityId)
	local dailyTitles = PlayerDataService.TryCompleteDaily(player, "Activity", activityId)
	if #dailyTitles > 0 then
		toastRemote:FireClient(player, {
			title = "Daily Suggestion Complete",
			subtitle = dailyTitles[1] .. " · +30 coins",
			chime = true,
		})
	elseif isFirst and firstCoins > 0 then
		toastRemote:FireClient(player, {
			title = "First Time: " .. activityId,
			subtitle = string.format("+%d coins added to your pouch", firstCoins),
			chime = true,
		})
	end
end

function ActivityService.OnBenchSat(player: Player)
	awardFirstActivityAndDaily(player, "Bench")
end

function ActivityService.OnCampfireToggled(player: Player)
	awardFirstActivityAndDaily(player, "Campfire")
end

local function removeGlider(character: Model?)
	if not character then
		return
	end
	character:SetAttribute("SolsticeGliding", false)
	local existing = character:FindFirstChild("AlpineHangGlider")
	if existing then
		existing:Destroy()
	end
end

local function createGliderWing(character: Model)
	removeGlider(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local model = Instance.new("Model")
	model.Name = "AlpineHangGlider"

	local function addPart(name: string, size: Vector3, offsetCF: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = root.CFrame * offsetCF
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.Massless = true
		p.CastShadow = true
		p.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
		return p
	end

	-- Central spruce spar + left/right swept canvas wings + crossbar
	addPart("CenterSpar", Vector3.new(0.35, 0.35, 5.4), CFrame.new(0, 3.3, 0.3), Color3.fromRGB(118, 76, 44), Enum.Material.WoodPlanks)
	addPart("LeftWing", Vector3.new(6.8, 0.16, 4.2), CFrame.new(-3.2, 3.1, 0.6) * CFrame.Angles(0, math.rad(16), math.rad(-8)), Color3.fromRGB(246, 238, 224), Enum.Material.Fabric)
	addPart("RightWing", Vector3.new(6.8, 0.16, 4.2), CFrame.new(3.2, 3.1, 0.6) * CFrame.Angles(0, math.rad(-16), math.rad(8)), Color3.fromRGB(246, 238, 224), Enum.Material.Fabric)
	addPart("AccentLeft", Vector3.new(6.4, 0.18, 0.9), CFrame.new(-3.2, 3.12, -1.0) * CFrame.Angles(0, math.rad(16), math.rad(-8)), Color3.fromRGB(224, 128, 66), Enum.Material.Fabric)
	addPart("AccentRight", Vector3.new(6.4, 0.18, 0.9), CFrame.new(3.2, 3.12, -1.0) * CFrame.Angles(0, math.rad(-16), math.rad(8)), Color3.fromRGB(224, 128, 66), Enum.Material.Fabric)
	addPart("StrutL", Vector3.new(0.22, 2.8, 0.22), CFrame.new(-1.1, 1.8, 0) * CFrame.Angles(0, 0, math.rad(22)), Color3.fromRGB(92, 62, 42), Enum.Material.Wood)
	addPart("StrutR", Vector3.new(0.22, 2.8, 0.22), CFrame.new(1.1, 1.8, 0) * CFrame.Angles(0, 0, math.rad(-22)), Color3.fromRGB(92, 62, 42), Enum.Material.Wood)

	model.Parent = character
	character:SetAttribute("SolsticeGliding", true)
end

local function removeKayak(player: Player)
	local kayak = activeKayaks[player]
	if kayak then
		activeKayaks[player] = nil
		kayak:Destroy()
	end
end

local function spawnKayakModel(player: Player, spawnCF: CFrame): Model
	removeKayak(player)

	local prof = PlayerDataService.GetProfile(player)
	local finish = RewardCatalog.KayakFinishesById[prof.equipped.kayak] or RewardCatalog.KayakFinishesById.WarmCedar

	local kayak = Instance.new("Model")
	kayak.Name = "SolsticeKayak_" .. tostring(player.UserId)
	kayak:SetAttribute("OwnerUserId", player.UserId)
	kayak:SetAttribute("IsSolsticeKayak", true)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "HelmSeat"
	seat.Size = Vector3.new(2.4, 0.5, 2.6)
	seat.CFrame = spawnCF * CFrame.new(0, 0.25, 0)
	seat.Color = finish.trimColor
	seat.Material = Enum.Material.WoodPlanks
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.CanCollide = true
	seat.CustomPhysicalProperties = PhysicalProperties.new(0.35, 0.2, 0.1)
	seat.Parent = kayak

	local function attachHull(name: string, size: Vector3, relCF: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?, massless: boolean): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Shape = shape or Enum.PartType.Block
		p.CFrame = seat.CFrame * relCF
		p.Color = color
		p.Material = mat
		p.Massless = massless
		p.CanCollide = true
		p.CustomPhysicalProperties = PhysicalProperties.new(0.32, 0.15, 0.05)
		p.Parent = kayak
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = seat
		weld.Part1 = p
		weld.Parent = p
		return p
	end

	-- Cedar kayak body, gunwales, tapered bow/stern & backrest styled with equipped finish
	attachHull("HullCenter", Vector3.new(3.4, 0.9, 6.2), CFrame.new(0, -0.35, 0), finish.hullColor, Enum.Material.WoodPlanks, nil, false)
	attachHull("GunwaleLeft", Vector3.new(0.45, 0.85, 6.4), CFrame.new(-1.55, 0.15, 0), finish.trimColor, Enum.Material.Wood, nil, true)
	attachHull("GunwaleRight", Vector3.new(0.45, 0.85, 6.4), CFrame.new(1.55, 0.15, 0), finish.trimColor, Enum.Material.Wood, nil, true)
	attachHull("BowNose", Vector3.new(2.2, 0.85, 3.2), CFrame.new(0, -0.15, -4.4) * CFrame.Angles(0, math.rad(45), 0), finish.hullColor, Enum.Material.WoodPlanks, nil, true)
	attachHull("SternTail", Vector3.new(2.0, 0.8, 2.8), CFrame.new(0, -0.15, 4.2) * CFrame.Angles(0, math.rad(45), 0), finish.hullColor, Enum.Material.WoodPlanks, nil, true)
	attachHull("CushionBack", Vector3.new(2.2, 1.1, 0.4), CFrame.new(0, 0.65, 1.35) * CFrame.Angles(math.rad(-14), 0, 0), finish.cushionColor, Enum.Material.Fabric, nil, true)

	local lantern = attachHull("BowLantern", Vector3.new(0.55, 0.65, 0.55), CFrame.new(0, 0.72, -5.2), Color3.fromRGB(255, 206, 128), Enum.Material.Neon, nil, true)
	lantern.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 198, 118)
	light.Range = 22
	light.Brightness = 1.6
	light.Parent = lantern

	kayak.PrimaryPart = seat
	kayak.Parent = Workspace
	activeKayaks[player] = kayak

	pcall(function()
		seat:SetNetworkOwner(player)
	end)

	return kayak
end

function ActivityService.LaunchKayakForPlayer(player: Player, dockId: string)
	local dockDef: WorldLayout.DockDef? = nil
	for _, d in ipairs(WorldLayout.BoatDocks) do
		if d.id == dockId then
			dockDef = d
			break
		end
	end
	if not dockDef then
		boatRemote:FireClient(player, { ok = false, reason = "Unknown kayak dock" })
		return
	end

	local character = player.Character
	local hum = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not hum or hum.Health <= 0 then
		boatRemote:FireClient(player, { ok = false, reason = "Character not ready" })
		return
	end

	removeGlider(character)
	fishingState[player] = nil
	fishingRemote:FireClient(player, { action = "Cancel" })

	local kayak = spawnKayakModel(player, dockDef.spawnCFrame)
	local seat = kayak:FindFirstChild("HelmSeat") :: VehicleSeat?
	if seat then
		task.delay(0.08, function()
			if seat.Parent and hum.Parent and hum.Health > 0 then
				seat:Sit(hum)
			end
		end)
	end

	boatRemote:FireClient(player, { ok = true, action = "Spawn", dockId = dockId })
	toastRemote:FireClient(player, {
		title = "Kayak Launched",
		subtitle = "Move with thumbstick or WASD · Tap Exit when ready",
		chime = false,
	})
	awardFirstActivityAndDaily(player, "Kayak")
end

function ActivityService.LaunchGliderFromPad(player: Player)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not root or not hum then
		gliderRemote:FireClient(player, { ok = false, active = false, reason = "Character not ready" })
		return
	end
	removeKayak(player)
	fishingState[player] = nil
	fishingRemote:FireClient(player, { action = "Cancel" })
	hum.Sit = false
	task.wait(0.05)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = WorldLayout.GliderPad.launchCFrame
	createGliderWing(character)
	gliderRemote:FireClient(player, { ok = true, active = true })
	toastRemote:FireClient(player, {
		title = "Alpine Hang-Glider",
		subtitle = "Steer left or right to bank gently over Solstice Fjord",
		chime = false,
	})
	awardFirstActivityAndDaily(player, "Glider")
end

function ActivityService.Init(remotesFolder: Folder)
	toastRemote = remotesFolder:WaitForChild("WorldToast") :: RemoteEvent
	fishingRemote = remotesFolder:WaitForChild("FishingAction") :: RemoteEvent
	gliderRemote = remotesFolder:WaitForChild("GliderAction") :: RemoteEvent
	fastTravelRemote = remotesFolder:WaitForChild("FastTravelRequest") :: RemoteEvent
	boatRemote = remotesFolder:WaitForChild("BoatRequest") :: RemoteEvent
	progressionRemote = remotesFolder:WaitForChild("ProgressionAction") :: RemoteEvent

	InteractionRegistry.RegisterServerRemote(toastRemote, "ActivityService")
	InteractionRegistry.RegisterServerRemote(fishingRemote, "ActivityService")
	InteractionRegistry.RegisterServerRemote(gliderRemote, "ActivityService")
	InteractionRegistry.RegisterServerRemote(fastTravelRemote, "ActivityService")
	InteractionRegistry.RegisterServerRemote(boatRemote, "ActivityService")
	InteractionRegistry.RegisterServerRemote(progressionRemote, "ActivityService")

	local lastClientLog: { [Player]: number } = {}
	toastRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		local now = os.clock()
		if lastClientLog[player] and now - lastClientLog[player] < 0.5 then
			return
		end
		lastClientLog[player] = now
		if type(payload) == "table" and type(payload.message) == "string" then
			warn("[SolsticeFjord][ClientReport]", player.Name, tostring(payload.context or ""), payload.message)
		end
	end)

	-- Phase 3 ProgressionAction handler (Postcards, Unlocks, Equip, Cabin Decor, Emotes, Aurora)
	progressionRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" or type(payload.action) ~= "string" then
			progressionRemote:FireClient(player, { ok = false, reason = "Invalid progression payload" })
			return
		end
		local act = payload.action
		if act == "PostcardSnap" then
			local character = player.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if not root then
				progressionRemote:FireClient(player, { ok = false, action = "PostcardSnap", reason = "Character not ready" })
				return
			end
			local pos = root.Position
			local closest: WorldLayout.LandmarkDef? = nil
			local bestDist = 85.0
			for _, lm in ipairs(WorldLayout.Landmarks) do
				local d = (pos - lm.position).Magnitude
				if d <= bestDist then
					bestDist = d
					closest = lm
				end
			end
			if closest then
				local isNew, coins, auroraJust = PlayerDataService.RecordPostcard(player, closest.id)
				local dailyTitles = PlayerDataService.TryCompleteDaily(player, "Postcard", closest.id)
				progressionRemote:FireClient(player, {
					ok = true,
					action = "PostcardSnap",
					landmarkId = closest.id,
					isNew = isNew,
					coins = coins,
				})
				if isNew then
					toastRemote:FireClient(player, {
						title = "Postcard Stamped",
						subtitle = string.format("%s · +%d coins", closest.name, coins),
						chime = true,
					})
				elseif #dailyTitles > 0 then
					toastRemote:FireClient(player, {
						title = "Daily Suggestion Complete",
						subtitle = dailyTitles[1] .. " · +30 coins",
						chime = true,
					})
				end
				if auroraJust then
					notifyAuroraUnlocked(player)
				end
			else
				progressionRemote:FireClient(player, { ok = true, action = "PostcardSnap", landmarkId = nil })
				toastRemote:FireClient(player, {
					title = "Photo Captured",
					subtitle = "Snap near any of the 8 landmarks to stamp a postcard",
					chime = false,
				})
			end
		elseif act == "Unlock" and type(payload.itemId) == "string" then
			local ok, reason, auroraJust = PlayerDataService.UnlockItem(player, payload.itemId)
			progressionRemote:FireClient(player, { ok = ok, action = "Unlock", itemId = payload.itemId, reason = reason })
			if ok then
				local _, def = RewardCatalog.FindUnlockItem(payload.itemId)
				toastRemote:FireClient(player, {
					title = "Unlocked!",
					subtitle = if def then def.name else payload.itemId,
					chime = true,
				})
				if auroraJust then
					notifyAuroraUnlocked(player)
				end
			end
		elseif act == "Equip" and type(payload.category) == "string" and type(payload.itemId) == "string" then
			local ok, reason = PlayerDataService.EquipItem(player, payload.category, payload.itemId)
			progressionRemote:FireClient(player, { ok = ok, action = "Equip", category = payload.category, itemId = payload.itemId, reason = reason })
		elseif act == "ToggleCabinDecor" and type(payload.decorId) == "string" then
			local ok, reason = PlayerDataService.ToggleCabinDecor(player, payload.decorId)
			progressionRemote:FireClient(player, { ok = ok, action = "ToggleCabinDecor", decorId = payload.decorId, reason = reason })
		elseif act == "TriggerEmote" and type(payload.emoteId) == "string" then
			local prof = PlayerDataService.GetProfile(player)
			if RewardCatalog.EmotesById[payload.emoteId] and prof.unlocks[payload.emoteId] == true then
				progressionRemote:FireClient(player, { ok = true, action = "TriggerEmote", emoteId = payload.emoteId })
			else
				progressionRemote:FireClient(player, { ok = false, action = "TriggerEmote", reason = "Unlock this emote in Cozy Kit first" })
			end
		elseif act == "SetAuroraPreview" then
			local ok, reason = PlayerDataService.SetAuroraPreview(player, payload.enabled == true)
			progressionRemote:FireClient(player, { ok = ok, action = "SetAuroraPreview", enabled = payload.enabled == true, reason = reason })
		elseif act == "MarkFirstHintSeen" then
			local ok = PlayerDataService.MarkFirstHintSeen(player)
			progressionRemote:FireClient(player, { ok = ok, action = "MarkFirstHintSeen" })
		else
			progressionRemote:FireClient(player, { ok = false, action = act, reason = "Unknown progression action" })
		end
	end)

	-- Fast Travel handler
	fastTravelRemote.OnServerEvent:Connect(function(player: Player, landmarkId: any)
		if type(landmarkId) ~= "string" then
			fastTravelRemote:FireClient(player, { ok = false, reason = "Invalid destination" })
			return
		end
		local lm = WorldLayout.LandmarkById[landmarkId]
		if not lm then
			fastTravelRemote:FireClient(player, { ok = false, reason = "Unknown destination" })
			return
		end
		local now = os.clock()
		if lastTeleport[player] and now - lastTeleport[player] < 1.2 then
			fastTravelRemote:FireClient(player, { ok = false, reason = "Wait a moment before traveling again" })
			return
		end
		lastTeleport[player] = now

		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if not character or not root or not hum then
			fastTravelRemote:FireClient(player, { ok = false, reason = "Character not ready yet" })
			return
		end

		removeGlider(character)
		removeKayak(player)
		fishingState[player] = nil
		fishingRemote:FireClient(player, { action = "Cancel" })

		if hum.Sit then
			hum.Sit = false
			task.wait(0.08)
		end

		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CFrame.lookAt(lm.fastTravelPos, lm.fastTravelLookAt)

		local isNew, coins, auroraJust = PlayerDataService.RecordDiscovery(player, lm.id)
		local dailyTitles = PlayerDataService.TryCompleteDaily(player, "Visit", lm.id)
		fastTravelRemote:FireClient(player, { ok = true, landmarkId = lm.id })
		toastRemote:FireClient(player, {
			title = if isNew then "Viewpoint Discovered" else "Arrived",
			subtitle = if isNew
				then string.format("%s · %dm · +%d coins", lm.name, lm.elevationMeters, coins)
				else string.format("%s · %dm", lm.name, lm.elevationMeters),
			chime = isNew,
		})
		if #dailyTitles > 0 then
			toastRemote:FireClient(player, {
				title = "Daily Suggestion Complete",
				subtitle = dailyTitles[1] .. " · +30 coins",
				chime = true,
			})
		end
		if auroraJust then
			notifyAuroraUnlocked(player)
		end
	end)

	-- Boat request handler (Exit / Stow / Launch)
	boatRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then
			boatRemote:FireClient(player, { ok = false, reason = "Invalid kayak request" })
			return
		end
		if payload.action == "Exit" then
			local character = player.Character
			local hum = if character then character:FindFirstChildOfClass("Humanoid") else nil
			local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hum and hum.Sit then
				hum.Sit = false
			end
			if root then
				root.CFrame = root.CFrame + Vector3.new(0, 3.0, 0)
			end
			task.delay(0.3, function()
				removeKayak(player)
			end)
			boatRemote:FireClient(player, { ok = true, action = "Exit" })
		elseif payload.action == "Spawn" and type(payload.dockId) == "string" then
			ActivityService.LaunchKayakForPlayer(player, payload.dockId)
		else
			boatRemote:FireClient(player, { ok = false, reason = "Unknown kayak action" })
		end
	end)

	-- Cozy Fishing handler
	fishingRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then
			fishingRemote:FireClient(player, { action = "Error", reason = "Invalid fishing payload" })
			return
		end
		local act = payload.action
		if act == "Cast" then
			local biome = if type(payload.biome) == "string" then payload.biome else "River"
			fishingCounter += 1
			local sid = fishingCounter
			fishingState[player] = { state = "Waiting", biome = biome, sessionId = sid }
			awardFirstActivityAndDaily(player, "Fishing")
			local waitSec = 3.0 + math.random() * 2.8
			task.delay(waitSec, function()
				local st = fishingState[player]
				if not st or st.sessionId ~= sid or st.state ~= "Waiting" or not player.Parent then
					return
				end
				st.state = "Bite"
				fishingRemote:FireClient(player, { action = "Bite", sessionId = sid })
				task.delay(7.0, function()
					local st2 = fishingState[player]
					if st2 and st2.sessionId == sid and st2.state == "Bite" and player.Parent then
						fishingState[player] = nil
						fishingRemote:FireClient(player, { action = "CalmSlip" })
					end
				end)
			end)
		elseif act == "Reel" then
			local st = fishingState[player]
			if not st then
				fishingRemote:FireClient(player, { action = "EarlyReel" })
				return
			end
			if st.state ~= "Bite" then
				fishingState[player] = nil
				fishingRemote:FireClient(player, { action = "EarlyReel" })
				return
			end
			local biome = st.biome
			fishingState[player] = nil
			local fish, kg = FishCatalog.PickForBiome(biome)
			local isFirst, isRecord, coinsAwarded, auroraJust = PlayerDataService.RecordCatch(player, fish.id, kg, fish.rarity)
			local dailyTitles = PlayerDataService.TryCompleteDaily(player, "FishBiome", biome)
			fishingRemote:FireClient(player, {
				action = "Caught",
				fishId = fish.id,
				name = fish.name,
				weightKg = kg,
				rarity = fish.rarity,
				isFirst = isFirst,
				isRecord = isRecord,
				coins = coinsAwarded,
			})
			toastRemote:FireClient(player, {
				title = (if isFirst then "New Catch: " else "Caught: ") .. fish.name,
				subtitle = string.format("%.1f kg · %s%s · +%d coins", kg, fish.rarity, if isRecord then " · Best!" else "", coinsAwarded),
				chime = true,
			})
			if #dailyTitles > 0 then
				toastRemote:FireClient(player, {
					title = "Daily Suggestion Complete",
					subtitle = dailyTitles[1] .. " · +30 coins",
					chime = true,
				})
			end
			if auroraJust then
				notifyAuroraUnlocked(player)
			end
		elseif act == "Cancel" then
			fishingState[player] = nil
		else
			fishingRemote:FireClient(player, { action = "Error", reason = "Unknown fishing command" })
		end
	end)

	-- Glider handler
	gliderRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then
			gliderRemote:FireClient(player, { ok = false, active = false, reason = "Invalid glider request" })
			return
		end
		local character = player.Character
		if not character then
			gliderRemote:FireClient(player, { ok = false, active = false, reason = "Character not ready" })
			return
		end
		if payload.action == "Deploy" then
			removeKayak(player)
			fishingState[player] = nil
			createGliderWing(character)
			gliderRemote:FireClient(player, { ok = true, active = true })
			awardFirstActivityAndDaily(player, "Glider")
		elseif payload.action == "Stow" then
			removeGlider(character)
			gliderRemote:FireClient(player, { ok = true, active = false })
		else
			gliderRemote:FireClient(player, { ok = false, active = false, reason = "Unknown glider action" })
		end
	end)

	local lastBoundaryToast: { [Player]: number } = {}

	Players.PlayerRemoving:Connect(function(player: Player)
		removeKayak(player)
		fishingState[player] = nil
		lastTeleport[player] = nil
		lastBoundaryToast[player] = nil
		lastClientLog[player] = nil
	end)

	local function bindCharacter(player: Player, char: Model)
		char:SetAttribute("SolsticeGliding", false)
		fishingState[player] = nil
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5) :: Humanoid?
		if hum then
			hum.Died:Connect(function()
				removeGlider(char)
				fishingState[player] = nil
			end)
		end
	end

	Players.PlayerAdded:Connect(function(player: Player)
		if player.Character then
			bindCharacter(player, player.Character)
		end
		player.CharacterAdded:Connect(function(char: Model)
			bindCharacter(player, char)
		end)
	end)
	for _, existing in ipairs(Players:GetPlayers()) do
		if existing.Character then
			bindCharacter(existing, existing.Character)
		end
		existing.CharacterAdded:Connect(function(char: Model)
			bindCharacter(existing, char)
		end)
	end

	-- Passive Viewpoint Discovery Loop (every 1.0s)
	task.spawn(function()
		while true do
			task.wait(1.0)
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if root then
					local pos = root.Position
					for _, lm in ipairs(WorldLayout.Landmarks) do
						local dist = (pos - lm.position).Magnitude
						if dist <= lm.discoverRadius then
							local isNew, coins, auroraJust = PlayerDataService.RecordDiscovery(player, lm.id)
							local dailyTitles = PlayerDataService.TryCompleteDaily(player, "Visit", lm.id)
							if isNew then
								toastRemote:FireClient(player, {
									title = "Viewpoint Discovered",
									subtitle = string.format("%s · %dm · +%d coins", lm.name, lm.elevationMeters, coins),
									chime = true,
								})
							end
							if #dailyTitles > 0 then
								toastRemote:FireClient(player, {
									title = "Daily Suggestion Complete",
									subtitle = dailyTitles[1] .. " · +30 coins",
									chime = true,
								})
							end
							if auroraJust then
								notifyAuroraUnlocked(player)
							end
						end
					end
				end
			end
		end
	end)

	-- Soft World Boundary & Void Rescue Loop (every 0.4s)
	task.spawn(function()
		while true do
			task.wait(0.4)
			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local hum = if character then character:FindFirstChildOfClass("Humanoid") else nil
				if root and hum and hum.Health > 0 then
					local pos = root.Position
					if pos.Y < -28 then
						removeGlider(character)
						removeKayak(player)
						hum.Sit = false
						root.AssemblyLinearVelocity = Vector3.zero
						root.CFrame = CFrame.lookAt(Vector3.new(0, 37, 56), Vector3.new(-16, 36, -12))
						toastRemote:FireClient(player, {
							title = "Solstice Bridge",
							subtitle = "Returned safely to the valley overlook",
							chime = false,
						})
					elseif math.abs(pos.X) > 485 or math.abs(pos.Z) > 485 then
						local clampedX = math.clamp(pos.X, -460, 460)
						local clampedZ = math.clamp(pos.Z, -460, 460)
						local targetY = math.max(pos.Y, 2.0)
						local safePos = Vector3.new(clampedX, targetY, clampedZ)
						local turnCF = CFrame.lookAt(safePos, Vector3.new(0, targetY, 0))
						local kayak = activeKayaks[player]
						if kayak and kayak.PrimaryPart then
							kayak.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
							kayak:PivotTo(CFrame.lookAt(Vector3.new(clampedX, 0.35, clampedZ), Vector3.new(0, 0.35, 0)))
						else
							root.AssemblyLinearVelocity = Vector3.zero
							root.CFrame = turnCF
						end
						if not lastBoundaryToast[player] or now - lastBoundaryToast[player] > 4.0 then
							lastBoundaryToast[player] = now
							toastRemote:FireClient(player, {
								title = "Outer Fjord Waters",
								subtitle = "Gentle currents guide you back toward the bay",
								chime = false,
							})
						end
					end
				end
			end
		end
	end)
end

return ActivityService
