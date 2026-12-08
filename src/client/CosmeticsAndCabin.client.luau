--!strict
-- CosmeticsAndCabin.client.luau
-- Client-side Phase 3 renderer for:
-- 1. Personal Whispering Pine Camp Cabin Decor (6 slots + animated Living Fish Tank from player's FishLog)
-- 2. Equipped Holdables (TeaCup, TrailLantern, FieldJournal) cleaned up safely on respawn
-- 3. Cozy Emotes (Wave, SitAnywhere, Stargaze, CheersTea)
-- 4. Glacier Summit Northern Lights Aurora finale when Journal is completed

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local RewardCatalog = require(Modules:WaitForChild("RewardCatalog"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))
local Remotes = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "Remotes", 15) :: Folder
local dataSyncRemote = Remotes:WaitForChild("DataSync") :: RemoteEvent
local progressionRemote = Remotes:WaitForChild("ProgressionAction") :: RemoteEvent
local clientBus = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "ClientBus", 15) :: BindableEvent

InteractionRegistry.RegisterClientRemote(dataSyncRemote, "CosmeticsAndCabin")
InteractionRegistry.RegisterClientRemote(progressionRemote, "CosmeticsAndCabin")

local isSmoothTier = false
local activeProfile: any = {
	cabinDecor = {},
	fishLog = {},
	equipped = { holdable = "", rod = "CedarClassic", kayak = "WarmCedar" },
	auroraUnlocked = false,
	auroraPreview = false,
}

local CABIN_CENTER = Vector3.new(98.0, 17.5, 124.0)
local AURORA_CENTER = Vector3.new(164.0, 218.0, -268.0)

-- Folders cleaned and rebuilt on profile sync
local cabinFolder = Instance.new("Folder")
cabinFolder.Name = "SolsticePlayerCabinDecor"
cabinFolder.Parent = Workspace

local auroraFolder = Instance.new("Folder")
auroraFolder.Name = "SolsticeAurora"
auroraFolder.Parent = Workspace

type TankFish = {
	body: Part,
	tail: Part,
	phase: number,
	speed: number,
	centerOffset: Vector3,
	rx: number,
	rz: number,
}
local tankFishList: { TankFish } = {}

type AuroraRibbon = {
	part: Part,
	basePos: Vector3,
	yaw: number,
	phase: number,
}
local auroraRibbons: { AuroraRibbon } = {}

local function makePropPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	col: Color3,
	mat: Enum.Material,
	shape: Enum.PartType?,
	trans: number?,
	canCollide: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Material = mat
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = trans or 0
	p.Anchored = true
	p.CanCollide = if canCollide == nil then false else canCollide
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function makeUprightCyl(parent: Instance, name: string, diam: number, height: number, pos: Vector3, col: Color3, mat: Enum.Material): Part
	return makePropPart(
		parent,
		name,
		Vector3.new(height, diam, diam),
		CFrame.new(pos) * CFrame.Angles(0, 0, math.pi * 0.5),
		col,
		mat,
		Enum.PartType.Cylinder
	)
end

local function rebuildCabinDecor()
	table.clear(tankFishList)
	for _, ch in ipairs(cabinFolder:GetChildren()) do
		ch:Destroy()
	end
	local decor = if type(activeProfile.cabinDecor) == "table" then activeProfile.cabinDecor else {}
	local yFloor = CABIN_CENTER.Y

	-- 1. Woven Fjord Rug
	if decor.Rug == true then
		makePropPart(cabinFolder, "RugBase", Vector3.new(5.6, 0.08, 6.6), CFrame.new(97.2, yFloor + 0.04, 124.0), Color3.fromRGB(224, 124, 98), Enum.Material.Fabric)
		makePropPart(cabinFolder, "RugBorder", Vector3.new(4.6, 0.10, 5.6), CFrame.new(97.2, yFloor + 0.05, 124.0), Color3.fromRGB(246, 232, 206), Enum.Material.Fabric)
		makePropPart(cabinFolder, "RugCenter", Vector3.new(3.2, 0.12, 4.0), CFrame.new(97.2, yFloor + 0.06, 124.0), Color3.fromRGB(122, 166, 146), Enum.Material.Fabric)
	end

	-- 2. Hanging Amber Lantern
	if decor.Lantern == true then
		makePropPart(cabinFolder, "LanternChain", Vector3.new(0.14, 2.4, 0.14), CFrame.new(98.0, yFloor + 6.4, 124.0), Color3.fromRGB(64, 68, 76), Enum.Material.Metal)
		makePropPart(cabinFolder, "LanternCap", Vector3.new(1.1, 0.25, 1.1), CFrame.new(98.0, yFloor + 5.2, 124.0), Color3.fromRGB(72, 76, 84), Enum.Material.Metal)
		local orb = makePropPart(cabinFolder, "LanternOrb", Vector3.new(0.75, 0.85, 0.75), CFrame.new(98.0, yFloor + 4.75, 124.0), Color3.fromRGB(255, 208, 134), Enum.Material.Neon)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 198, 122)
		pl.Brightness = 1.4
		pl.Range = 22
		pl.Parent = orb
	end

	-- 3. Cedar Potted Ferns
	if decor.Plant == true then
		local px, pz = 94.2, 120.4
		makePropPart(cabinFolder, "PlantPot", Vector3.new(1.6, 1.0, 1.6), CFrame.new(px, yFloor + 0.5, pz), Color3.fromRGB(138, 92, 56), Enum.Material.WoodPlanks, nil, 0, true)
		makePropPart(cabinFolder, "PlantSoil", Vector3.new(1.3, 0.2, 1.3), CFrame.new(px, yFloor + 0.96, pz), Color3.fromRGB(84, 64, 48), Enum.Material.Ground)
		for k = 1, 5 do
			local ang = k * (math.pi * 2 / 5)
			local cf = CFrame.new(px + math.cos(ang) * 0.45, yFloor + 1.45, pz + math.sin(ang) * 0.45)
				* CFrame.Angles(math.rad(25), ang, 0)
			makePropPart(cabinFolder, "FernLeaf_" .. k, Vector3.new(0.45, 0.9, 0.14), cf, Color3.fromRGB(108, 168, 114), Enum.Material.SmoothPlastic, Enum.PartType.Wedge)
		end
	end

	-- 4. Pinewood Curio Shelf (East wall)
	if decor.Shelf == true then
		makePropPart(cabinFolder, "CurioShelfBoard", Vector3.new(1.1, 0.26, 4.4), CFrame.new(102.3, yFloor + 3.6, 121.8), Color3.fromRGB(142, 96, 58), Enum.Material.WoodPlanks)
		makePropPart(cabinFolder, "CurioBook1", Vector3.new(0.7, 0.28, 0.9), CFrame.new(102.2, yFloor + 3.86, 120.6), Color3.fromRGB(224, 126, 102), Enum.Material.SmoothPlastic)
		makePropPart(cabinFolder, "CurioBook2", Vector3.new(0.65, 0.24, 0.85), CFrame.new(102.2, yFloor + 4.10, 120.6) * CFrame.Angles(0, 0.2, 0), Color3.fromRGB(98, 162, 164), Enum.Material.SmoothPlastic)
		makeUprightCyl(cabinFolder, "CurioMug1", 0.42, 0.45, Vector3.new(102.2, yFloor + 3.94, 122.3), Color3.fromRGB(248, 238, 218), Enum.Material.SmoothPlastic)
		makeUprightCyl(cabinFolder, "CurioMug2", 0.42, 0.45, Vector3.new(102.2, yFloor + 3.94, 123.1), Color3.fromRGB(238, 166, 86), Enum.Material.SmoothPlastic)
	end

	-- 5. Explorer's Brass Compass Trophy
	if decor.Trophy == true then
		local tx, tz = 101.6, 127.0
		makePropPart(cabinFolder, "TrophyStand", Vector3.new(1.5, 2.2, 1.5), CFrame.new(tx, yFloor + 1.1, tz), Color3.fromRGB(118, 78, 48), Enum.Material.WoodPlanks, nil, 0, true)
		makeUprightCyl(cabinFolder, "CompassRing", 1.1, 0.24, Vector3.new(tx, yFloor + 2.34, tz), Color3.fromRGB(224, 184, 96), Enum.Material.Metal)
		makePropPart(cabinFolder, "CompassNeedle", Vector3.new(0.16, 0.14, 0.85), CFrame.new(tx, yFloor + 2.50, tz) * CFrame.Angles(0, math.rad(32), 0), Color3.fromRGB(224, 112, 86), Enum.Material.SmoothPlastic)
	end

	-- 6. Living Fjord Fish Tank (animated swimming fish from player's FishLog)
	if decor.FishTank == true then
		local fx, fz = 98.4, 120.2
		makePropPart(cabinFolder, "TankStand", Vector3.new(4.4, 2.0, 2.0), CFrame.new(fx, yFloor + 1.0, fz), Color3.fromRGB(122, 82, 50), Enum.Material.WoodPlanks, nil, 0, true)
		makePropPart(cabinFolder, "TankGlass", Vector3.new(4.2, 2.4, 1.8), CFrame.new(fx, yFloor + 3.2, fz), Color3.fromRGB(206, 236, 246), Enum.Material.Glass, nil, 0.72)
		makePropPart(cabinFolder, "TankWater", Vector3.new(3.9, 2.0, 1.5), CFrame.new(fx, yFloor + 3.1, fz), Color3.fromRGB(72, 174, 188), Enum.Material.Glass, nil, 0.45)
		makePropPart(cabinFolder, "TankRim", Vector3.new(4.4, 0.22, 2.0), CFrame.new(fx, yFloor + 4.45, fz), Color3.fromRGB(110, 74, 46), Enum.Material.Wood)

		local caughtIds: { string } = {}
		if type(activeProfile.fishLog) == "table" then
			for fid in pairs(activeProfile.fishLog) do
				table.insert(caughtIds, fid)
			end
		end
		table.sort(caughtIds)

		local maxFish = if isSmoothTier then 2 else 4
		local swimCount = math.min(maxFish, #caughtIds)
		if swimCount == 0 then
			makePropPart(cabinFolder, "TankPebbleBed", Vector3.new(3.4, 0.2, 1.2), CFrame.new(fx, yFloor + 2.2, fz), Color3.fromRGB(154, 138, 116), Enum.Material.Pebble)
		else
			for i = 1, swimCount do
				local fid = caughtIds[i]
				local fcol = RewardCatalog.FishTankColors[fid] or Color3.fromRGB(242, 182, 102)
				local center = Vector3.new(fx, yFloor + 2.55 + (i - 1) * 0.34, fz)
				local body = makePropPart(cabinFolder, "TankFish_" .. fid, Vector3.new(0.18, 0.16, 0.48), CFrame.new(center), fcol, Enum.Material.SmoothPlastic)
				local tail = makePropPart(cabinFolder, "TankFishTail_" .. fid, Vector3.new(0.08, 0.16, 0.20), CFrame.new(center), fcol, Enum.Material.SmoothPlastic, Enum.PartType.Wedge)
				table.insert(tankFishList, {
					body = body,
					tail = tail,
					phase = i * 1.4,
					speed = 0.9 + (i % 3) * 0.25,
					centerOffset = center,
					rx = 1.25 - (i % 2) * 0.25,
					rz = 0.38,
				})
			end
		end
	end
end

-- =====================================================================
-- Equipped Holdables Renderer
-- =====================================================================
local function clearHoldable(char: Model?)
	if not char then
		return
	end
	local old = char:FindFirstChild("SolsticeHoldable")
	if old then
		old:Destroy()
	end
end

local function attachHoldablePart(model: Model, attachTo: BasePart, name: string, size: Vector3, offsetCF: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.CFrame = attachTo.CFrame * offsetCF
	p.Color = col
	p.Material = mat
	p.CanCollide = false
	p.Massless = true
	p.CastShadow = false
	p.Parent = model
	local w = Instance.new("WeldConstraint")
	w.Part0 = attachTo
	w.Part1 = p
	w.Parent = p
	return p
end

local function applyEquippedHoldable(holdableIdOverride: string?)
	local char = localPlayer.Character
	if not char then
		return
	end
	clearHoldable(char)
	local hid = if holdableIdOverride ~= nil
		then holdableIdOverride
		elseif type(activeProfile.equipped) == "table" and type(activeProfile.equipped.holdable) == "string" then activeProfile.equipped.holdable
		else ""
	if hid == "" then
		return
	end

	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local baseOffset = if hand.Name == "HumanoidRootPart" then CFrame.new(1.35, -0.1, -0.75) else CFrame.new(0, -0.5, -0.35)

	local m = Instance.new("Model")
	m.Name = "SolsticeHoldable"
	if hid == "TeaCup" then
		local cup = attachHoldablePart(
			m,
			hand,
			"CupBody",
			Vector3.new(0.62, 0.56, 0.56),
			baseOffset * CFrame.Angles(0, 0, math.pi * 0.5),
			Color3.fromRGB(248, 240, 224),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		attachHoldablePart(
			m,
			hand,
			"CupTea",
			Vector3.new(0.10, 0.44, 0.44),
			baseOffset * CFrame.new(0, 0.24, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
			Color3.fromRGB(186, 128, 72),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		if not isSmoothTier then
			local steam = Instance.new("ParticleEmitter")
			steam.Color = ColorSequence.new(Color3.fromRGB(250, 246, 238))
			steam.Size = NumberSequence.new(0.18, 0.42)
			steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
			steam.Lifetime = NumberRange.new(0.9, 1.5)
			steam.Rate = 4
			steam.Speed = NumberRange.new(0.5, 1.1)
			steam.EmissionDirection = Enum.NormalId.Top
			steam.Parent = cup
		end
	elseif hid == "TrailLantern" then
		attachHoldablePart(m, hand, "LanternTop", Vector3.new(0.75, 0.14, 0.75), baseOffset * CFrame.new(0, 0.22, -0.2), Color3.fromRGB(196, 158, 86), Enum.Material.Metal)
		local orb = attachHoldablePart(m, hand, "LanternGlowCore", Vector3.new(0.52, 0.65, 0.52), baseOffset * CFrame.new(0, -0.18, -0.2), Color3.fromRGB(255, 206, 128), Enum.Material.Neon)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 196, 118)
		pl.Range = 16
		pl.Brightness = 1.1
		pl.Parent = orb
	elseif hid == "FieldJournal" then
		attachHoldablePart(m, hand, "JournalCover", Vector3.new(0.85, 0.16, 1.05), baseOffset * CFrame.Angles(0, math.rad(12), math.rad(-14)), Color3.fromRGB(128, 82, 48), Enum.Material.Wood)
		attachHoldablePart(m, hand, "JournalPages", Vector3.new(0.76, 0.14, 0.96), baseOffset * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, math.rad(12), math.rad(-14)), Color3.fromRGB(250, 242, 224), Enum.Material.SmoothPlastic)
		attachHoldablePart(m, hand, "JournalRibbon", Vector3.new(0.12, 0.18, 0.65), baseOffset * CFrame.new(0.18, 0.06, 0.35), Color3.fromRGB(228, 126, 102), Enum.Material.Fabric)
	end
	m.Parent = char
end

-- =====================================================================
-- Cozy Emotes Controller (Wave, SitAnywhere, Stargaze, CheersTea)
-- =====================================================================
local sitSeat: Seat? = nil
local emoteFxFolder: Folder? = nil
local activeEmoteEmitter: ParticleEmitter? = nil
local activeEmoteEndAt = 0

local function stopEmotes()
	if sitSeat then
		if sitSeat.Parent then
			sitSeat:Destroy()
		end
		sitSeat = nil
	end
	if activeEmoteEmitter then
		if activeEmoteEmitter.Parent then
			activeEmoteEmitter:Destroy()
		end
		activeEmoteEmitter = nil
	end
	if emoteFxFolder then
		emoteFxFolder:Destroy()
		emoteFxFolder = nil
	end
	activeEmoteEndAt = 0
	applyEquippedHoldable(nil)
end

local function playCozyEmote(emoteId: string)
	stopEmotes()
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or not hum or not root or hum.Health <= 0 then
		return
	end

	clientBus:Fire({ type = "PlayUiTap" })
	if emoteId == "SitAnywhere" then
		if hum.FloorMaterial == Enum.Material.Air then
			clientBus:Fire({ type = "ShowToast", title = "Sit Anywhere", subtitle = "Stand on solid ground before sitting" })
			return
		end
		local s = Instance.new("Seat")
		s.Name = "EmoteRestSeat"
		s.Size = Vector3.new(2, 0.4, 2)
		s.CFrame = root.CFrame * CFrame.new(0, -1.9, 0)
		s.Transparency = 1
		s.Anchored = true
		s.CanCollide = false
		s.Parent = Workspace
		sitSeat = s
		s:Sit(hum)
		s:GetPropertyChangedSignal("Occupant"):Connect(function()
			if s.Occupant ~= hum and s.Parent then
				s:Destroy()
				if sitSeat == s then
					sitSeat = nil
				end
			end
		end)
		clientBus:Fire({ type = "ShowToast", title = "Resting Peacefully", subtitle = "Tap Stand Up or move anytime" })
		return
	end

	local ef = Instance.new("Folder")
	ef.Name = "SolsticeEmoteFX"
	ef.Parent = char
	emoteFxFolder = ef

	local head = char:FindFirstChild("Head")
	local anchorPart = if head and head:IsA("BasePart") then head else root
	local pe = Instance.new("ParticleEmitter")
	activeEmoteEmitter = pe
	pe.LightEmission = 0.9
	pe.Lifetime = NumberRange.new(1.2, 2.2)
	pe.Rate = if isSmoothTier then 5 else 12
	pe.Speed = NumberRange.new(1.2, 2.8)
	pe.SpreadAngle = Vector2.new(60, 60)

	if emoteId == "Wave" then
		pe.Color = ColorSequence.new(Color3.fromRGB(252, 206, 128), Color3.fromRGB(246, 168, 134))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) })
		pe.Parent = anchorPart
		clientBus:Fire({ type = "ShowToast", title = "Friendly Wave", subtitle = "Sending warm Solstice greetings" })
	elseif emoteId == "Stargaze" then
		pe.Color = ColorSequence.new(Color3.fromRGB(168, 224, 248), Color3.fromRGB(204, 178, 246))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
		pe.Parent = anchorPart
		clientBus:Fire({ type = "ShowToast", title = "Stargazing", subtitle = "Look up toward the horizon & Glacier Summit" })
	elseif emoteId == "CheersTea" then
		applyEquippedHoldable("TeaCup")
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 224, 152))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
		pe.Parent = anchorPart
		clientBus:Fire({ type = "ShowToast", title = "Cheers with Tea", subtitle = "Warm herbal tea under the fjord sky" })
	end
	activeEmoteEndAt = os.clock() + 4.5
end

-- =====================================================================
-- Northern Lights Aurora Finale above Glacier Summit
-- =====================================================================
local function rebuildAurora()
	table.clear(auroraRibbons)
	for _, ch in ipairs(auroraFolder:GetChildren()) do
		ch:Destroy()
	end
	if activeProfile.auroraUnlocked ~= true then
		return
	end
	local count = if isSmoothTier then 3 else 6
	local cols = {
		Color3.fromRGB(78, 224, 172),
		Color3.fromRGB(96, 196, 232),
		Color3.fromRGB(176, 146, 236),
	}
	for i = 1, count do
		local yaw = math.rad(-35 + i * 18)
		local offset = Vector3.new((i - 3.5) * 34, 18 + (i % 3) * 14, (i % 2) * 28 - 14)
		local p = makePropPart(
			auroraFolder,
			"AuroraRibbon_" .. i,
			Vector3.new(1.2, 26 + (i % 2) * 8, 140),
			CFrame.new(AURORA_CENTER + offset) * CFrame.Angles(0, yaw, math.rad(14)),
			cols[((i - 1) % #cols) + 1],
			Enum.Material.Neon,
			nil,
			0.72
		)
		table.insert(auroraRibbons, {
			part = p,
			basePos = AURORA_CENTER + offset,
			yaw = yaw,
			phase = i * 1.15,
		})
	end
end

-- =====================================================================
-- Profile Sync & Remote Listeners
-- =====================================================================
dataSyncRemote.OnClientEvent:Connect(function(profile: any)
	if type(profile) ~= "table" then
		return
	end
	activeProfile = profile
	if type(profile.preferences) == "table" then
		isSmoothTier = (profile.preferences.graphics == "Performance")
	end
	if type(profile.equipped) == "table" then
		InteractionRegistry.ClientState.equippedRod = profile.equipped.rod
		InteractionRegistry.ClientState.equippedKayak = profile.equipped.kayak
		InteractionRegistry.ClientState.equippedHoldable = profile.equipped.holdable
	end
	InteractionRegistry.ClientState.coins = profile.coins
	InteractionRegistry.ClientState.auroraUnlocked = (profile.auroraUnlocked == true)
	rebuildCabinDecor()
	applyEquippedHoldable(nil)
	rebuildAurora()
end)

clientBus.Event:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "SetGraphics" and type(msg.id) == "string" then
		isSmoothTier = (msg.id == "Performance")
		rebuildCabinDecor()
		rebuildAurora()
	end
end)

progressionRemote.OnClientEvent:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.action == "OpenCabinDecor" then
		clientBus:Fire({ type = "OpenJournalCozyKit" })
	elseif msg.action == "TriggerEmote" and msg.ok == true and type(msg.emoteId) == "string" then
		playCozyEmote(msg.emoteId)
	elseif msg.ok == false and type(msg.reason) == "string" then
		clientBus:Fire({ type = "ShowToast", title = "Collection", subtitle = msg.reason })
	end
end)

local function onCharacterAdded(char: Model)
	stopEmotes()
	task.delay(0.25, function()
		if char.Parent then
			applyEquippedHoldable(nil)
		end
	end)
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5) :: Humanoid?
	if hum then
		hum.Died:Connect(function()
			stopEmotes()
			clearHoldable(char)
		end)
	end
end
if localPlayer.Character then
	task.spawn(onCharacterAdded, localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(onCharacterAdded)

InteractionRegistry.RegisterClientModule("CosmeticsAndCabin")

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local refPos = if root then root.Position else CABIN_CENTER

	-- Cancel temporary non-sit emotes cleanly after duration or movement
	if emoteFxFolder and activeEmoteEndAt > 0 then
		if now >= activeEmoteEndAt or (hum and hum.MoveDirection.Magnitude > 0.25) then
			stopEmotes()
		end
	end

	-- Animate Fish Tank swimmers smoothly when near Whispering Pine Camp
	if #tankFishList > 0 and (refPos - CABIN_CENTER).Magnitude <= 90 then
		for _, f in ipairs(tankFishList) do
			if f.body.Parent then
				local a = now * f.speed + f.phase
				local pos = f.centerOffset + Vector3.new(math.cos(a) * f.rx, math.sin(a * 1.4) * 0.14, math.sin(a) * f.rz)
				local fwd = Vector3.new(-math.sin(a) * f.rx, 0, math.cos(a) * f.rz).Unit
				local bcf = CFrame.lookAt(pos, pos + fwd)
				local wag = math.sin(now * 6 + f.phase) * 0.35
				f.body.CFrame = bcf
				f.tail.CFrame = bcf * CFrame.new(0, 0, 0.32) * CFrame.Angles(0, wag, 0)
			end
		end
	end

	-- Animate Glacier Summit Northern Lights ribbons when night or preview active
	if #auroraRibbons > 0 then
		local ct = Lighting.ClockTime
		local showAurora = (activeProfile.auroraUnlocked == true) and (ct >= 18.5 or ct <= 6.2 or activeProfile.auroraPreview == true)
		for _, rb in ipairs(auroraRibbons) do
			if rb.part.Parent then
				if showAurora then
					local swayX = math.sin(now * 0.28 + rb.phase) * 14
					local swayY = math.cos(now * 0.36 + rb.phase) * 5.5
					local roll = math.rad(14 + math.sin(now * 0.42 + rb.phase) * 8)
					rb.part.Transparency = 0.64 + 0.12 * math.sin(now * 0.55 + rb.phase)
					rb.part.CFrame = CFrame.new(rb.basePos + Vector3.new(swayX, swayY, 0)) * CFrame.Angles(0, rb.yaw, roll)
				else
					rb.part.Transparency = 1
				end
			end
		end
	end
end)
