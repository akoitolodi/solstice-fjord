--!strict
-- AmbientLife.client.luau
-- Pure client-side, distance-culled ambient wildlife:
-- Seagulls around Lighthouse Headland, Koi in Emerald Lagoon, Butterflies at Pine Camp,
-- and distant soaring birds across the sunset horizon (gracefully scaled down on Smooth tier).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))
local Remotes = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "Remotes", 15) :: Folder
local dataSyncRemote = Remotes:WaitForChild("DataSync") :: RemoteEvent
local clientBus = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "ClientBus", 15) :: BindableEvent

InteractionRegistry.RegisterClientRemote(dataSyncRemote, "AmbientLife")

local isSmoothTier = false
dataSyncRemote.OnClientEvent:Connect(function(profile: any)
	if type(profile) == "table" and type(profile.preferences) == "table" then
		isSmoothTier = (profile.preferences.graphics == "Performance")
	end
end)

clientBus.Event:Connect(function(msg: any)
	if type(msg) == "table" and msg.type == "SetGraphics" and type(msg.id) == "string" then
		isSmoothTier = (msg.id == "Performance")
	end
end)

local lifeFolder = Instance.new("Folder")
lifeFolder.Name = "SolsticeAmbientLife"
lifeFolder.Parent = Workspace

local function makeCreaturePart(name: string, size: Vector3, col: Color3, mat: Enum.Material, shape: Enum.PartType?, trans: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = mat
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = trans or 0
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Parent = lifeFolder
	return p
end

local PARK_CF = CFrame.new(0, -600, 0)

-- 1. Seagulls circling Lighthouse Headland
type Gull = {
	body: Part,
	wingL: Part,
	wingR: Part,
	radius: number,
	speed: number,
	phase: number,
	baseY: number,
	flapRate: number,
	active: boolean,
}
local gulls: { Gull } = {}
local GULL_CENTER = Vector3.new(-126, 78, 168)
for i = 1, 6 do
	table.insert(gulls, {
		body = makeCreaturePart("SeagullBody_" .. i, Vector3.new(0.45, 0.35, 1.35), Color3.fromRGB(246, 244, 238), Enum.Material.SmoothPlastic),
		wingL = makeCreaturePart("SeagullWingL_" .. i, Vector3.new(1.5, 0.08, 0.55), Color3.fromRGB(238, 236, 228), Enum.Material.SmoothPlastic),
		wingR = makeCreaturePart("SeagullWingR_" .. i, Vector3.new(1.5, 0.08, 0.55), Color3.fromRGB(238, 236, 228), Enum.Material.SmoothPlastic),
		radius = 22 + (i % 3) * 11,
		speed = 0.28 + (i % 2) * 0.08,
		phase = (i - 1) * (math.pi / 3),
		baseY = GULL_CENTER.Y + (i % 4) * 4.2,
		flapRate = 4.6 + (i % 3) * 0.6,
		active = true,
	})
end

-- 2. Koi swimming in Emerald Lagoon
type Koi = {
	body: Part,
	tail: Part,
	radius: number,
	speed: number,
	phase: number,
	depthOffset: number,
	wobble: number,
	active: boolean,
}
local kois: { Koi } = {}
local KOI_CENTER = Vector3.new(158, 16.9, -10)
local koiColors = {
	Color3.fromRGB(238, 118, 72),
	Color3.fromRGB(246, 212, 118),
	Color3.fromRGB(248, 242, 230),
	Color3.fromRGB(232, 96, 82),
}
for i = 1, 8 do
	local col = koiColors[((i - 1) % #koiColors) + 1]
	table.insert(kois, {
		body = makeCreaturePart("LagoonKoi_" .. i, Vector3.new(0.42, 0.28, 1.35), col, Enum.Material.SmoothPlastic),
		tail = makeCreaturePart("LagoonKoiTail_" .. i, Vector3.new(0.14, 0.28, 0.55), col, Enum.Material.SmoothPlastic, Enum.PartType.Wedge),
		radius = 4.5 + (i % 4) * 2.4,
		speed = (if i % 2 == 0 then 0.24 else -0.21) * (1 + (i % 3) * 0.12),
		phase = (i - 1) * 0.85,
		depthOffset = -0.35 - (i % 3) * 0.28,
		wobble = 1.6 + (i % 3) * 0.4,
		active = true,
	})
end

-- 3. Butterflies fluttering at Whispering Pine Camp meadow
type Butterfly = {
	wingL: Part,
	wingR: Part,
	home: Vector3,
	speed: number,
	phase: number,
	active: boolean,
}
local butterflies: { Butterfly } = {}
local butterflyColors = {
	Color3.fromRGB(248, 206, 108),
	Color3.fromRGB(244, 164, 188),
	Color3.fromRGB(168, 216, 232),
	Color3.fromRGB(252, 240, 214),
}
for i = 1, 10 do
	local col = butterflyColors[((i - 1) % #butterflyColors) + 1]
	local ang = (i - 1) * 0.63
	local dist = 6 + (i % 4) * 4.5
	local homePos = Vector3.new(82 + math.cos(ang) * dist, 18.8 + (i % 3) * 0.9, 114 + math.sin(ang) * dist)
	table.insert(butterflies, {
		wingL = makeCreaturePart("CampButterflyL_" .. i, Vector3.new(0.32, 0.04, 0.42), col, Enum.Material.SmoothPlastic),
		wingR = makeCreaturePart("CampButterflyR_" .. i, Vector3.new(0.32, 0.04, 0.42), col, Enum.Material.SmoothPlastic),
		home = homePos,
		speed = 0.9 + (i % 3) * 0.25,
		phase = i * 1.1,
		active = true,
	})
end

-- 4. Soaring birds crossing sunset horizon
type SkyBird = {
	wingL: Part,
	wingR: Part,
	x0: number,
	y0: number,
	z0: number,
	speed: number,
	phase: number,
	active: boolean,
}
local skyBirds: { SkyBird } = {}
for i = 1, 7 do
	local isNearBridge = (i <= 3)
	table.insert(skyBirds, {
		wingL = makeCreaturePart("HorizonBirdL_" .. i, Vector3.new(1.2, 0.08, 0.35), Color3.fromRGB(74, 58, 56), Enum.Material.SmoothPlastic),
		wingR = makeCreaturePart("HorizonBirdR_" .. i, Vector3.new(1.2, 0.08, 0.35), Color3.fromRGB(74, 58, 56), Enum.Material.SmoothPlastic),
		x0 = if isNearBridge then (40 - (i - 1) * 40) else (140 - i * 48),
		y0 = if isNearBridge then (54 + (i - 1) * 6) else (76 + (i % 4) * 9),
		z0 = if isNearBridge then (-36 + (i - 1) * 24) else (-55 + (i - 4) * 18),
		speed = 11.5 + (i % 3) * 2.2,
		phase = i * 0.9,
		active = true,
	})
end

InteractionRegistry.RegisterClientModule("AmbientLife")

local accumDt = 0
RunService.Heartbeat:Connect(function(dt: number)
	accumDt += dt
	if isSmoothTier and accumDt < 0.032 then
		return
	end
	local step = accumDt
	accumDt = 0
	if step <= 0 then
		return
	end

	local cam = Workspace.CurrentCamera
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local playerPos = if root then root.Position elseif cam then cam.CFrame.Position else Vector3.new(0, 34, 0)
	local now = os.clock()
	local ct = Lighting.ClockTime
	local isDaylight = (ct >= 6.0 and ct < 19.5)

	-- Seagulls (culled > 260 studs)
	local gullNearby = (playerPos - GULL_CENTER).Magnitude <= 260
	local gullLimit = if isSmoothTier then 3 else #gulls
	for i, g in ipairs(gulls) do
		local visible = gullNearby and (i <= gullLimit)
		if visible then
			g.active = true
			local a = now * g.speed + g.phase
			local pos = Vector3.new(
				GULL_CENTER.X + math.cos(a) * g.radius,
				g.baseY + math.sin(now * 0.9 + g.phase) * 2.6,
				GULL_CENTER.Z + math.sin(a) * g.radius
			)
			local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
			local baseCF = CFrame.lookAt(pos, pos + tangent)
			local flap = math.sin(now * g.flapRate + g.phase) * 0.45
			g.body.CFrame = baseCF
			g.wingL.CFrame = baseCF * CFrame.new(-0.72, 0.05, 0) * CFrame.Angles(0, 0, flap)
			g.wingR.CFrame = baseCF * CFrame.new(0.72, 0.05, 0) * CFrame.Angles(0, 0, -flap)
		elseif g.active then
			g.active = false
			g.body.CFrame = PARK_CF
			g.wingL.CFrame = PARK_CF
			g.wingR.CFrame = PARK_CF
		end
	end

	-- Koi (culled > 130 studs)
	local koiNearby = (playerPos - KOI_CENTER).Magnitude <= 130
	local koiLimit = if isSmoothTier then 4 else #kois
	for i, k in ipairs(kois) do
		local visible = koiNearby and (i <= koiLimit)
		if visible then
			k.active = true
			local a = now * k.speed + k.phase
			local r = k.radius + math.sin(now * 0.6 + k.phase) * 1.1
			local pos = Vector3.new(
				KOI_CENTER.X + math.cos(a) * r,
				KOI_CENTER.Y + k.depthOffset,
				KOI_CENTER.Z + math.sin(a) * r
			)
			local dirSign = if k.speed >= 0 then 1 else -1
			local fwd = Vector3.new(-math.sin(a) * dirSign, 0, math.cos(a) * dirSign)
			local bodyCF = CFrame.lookAt(pos, pos + fwd)
			local tailSway = math.sin(now * (4.5 + k.wobble) + k.phase) * 0.35
			k.body.CFrame = bodyCF
			k.tail.CFrame = bodyCF * CFrame.new(0, 0, 0.85) * CFrame.Angles(0, tailSway, 0)
		elseif k.active then
			k.active = false
			k.body.CFrame = PARK_CF
			k.tail.CFrame = PARK_CF
		end
	end

	-- Butterflies (culled > 120 studs & hidden at night)
	local bfNearby = isDaylight and (playerPos - Vector3.new(82, 19, 114)).Magnitude <= 120
	local bfLimit = if isSmoothTier then 5 else #butterflies
	for i, bf in ipairs(butterflies) do
		local visible = bfNearby and (i <= bfLimit)
		if visible then
			bf.active = true
			local t = now * bf.speed + bf.phase
			local pos = bf.home + Vector3.new(math.sin(t) * 2.8, math.sin(t * 2.1) * 0.75, math.cos(t * 0.85) * 2.6)
			local fwd = Vector3.new(math.cos(t), 0, -math.sin(t * 0.85))
			local cf = CFrame.lookAt(pos, pos + fwd)
			local flap = math.sin(now * 14 + bf.phase) * 0.85
			bf.wingL.CFrame = cf * CFrame.new(-0.15, 0, 0) * CFrame.Angles(0, 0, flap)
			bf.wingR.CFrame = cf * CFrame.new(0.15, 0, 0) * CFrame.Angles(0, 0, -flap)
		elseif bf.active then
			bf.active = false
			bf.wingL.CFrame = PARK_CF
			bf.wingR.CFrame = PARK_CF
		end
	end

	-- Sunset Sky Birds (culled > 460 studs from bridge/west horizon)
	local skyNearby = (playerPos - Vector3.new(-60, 50, 0)).Magnitude <= 460
	local skyLimit = if isSmoothTier then 4 else #skyBirds
	for i, sb in ipairs(skyBirds) do
		local visible = skyNearby and (i <= skyLimit)
		if visible then
			sb.active = true
			local span = 480
			local rawX = (sb.x0 - now * sb.speed) + 280
			local wx = (rawX % span) - 280
			local wy = sb.y0 + math.sin(now * 0.4 + sb.phase) * 3.5
			local wz = sb.z0 + math.sin(now * 0.22 + sb.phase) * 14
			local pos = Vector3.new(wx, wy, wz)
			local cf = CFrame.lookAt(pos, pos + Vector3.new(-1, 0, 0))
			local flap = math.sin(now * 3.8 + sb.phase) * 0.35
			sb.wingL.CFrame = cf * CFrame.new(-0.58, 0, 0) * CFrame.Angles(0, 0, flap)
			sb.wingR.CFrame = cf * CFrame.new(0.58, 0, 0) * CFrame.Angles(0, 0, -flap)
		elseif sb.active then
			sb.active = false
			sb.wingL.CFrame = PARK_CF
			sb.wingR.CFrame = PARK_CF
		end
	end
end)
