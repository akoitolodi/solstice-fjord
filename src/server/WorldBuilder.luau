--!strict
-- WorldBuilder.luau
-- Wires runtime animations (waterfall spray, hot spring steam, campfires, fireflies, rotating lighthouse)
-- and interactive ProximityPrompts cleanly atop the pre-baked SolsticeWorld model.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local WorldBuilder = {}

local function makePrompt(parent: Instance, actionText: string, objectText: string, distance: number, keyCode: Enum.KeyCode): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ActionPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = keyCode
	prompt.Parent = parent
	return prompt
end

local function makeAnchor(parent: Instance, name: string, pos: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(2, 2, 2)
	p.Position = pos
	p.Anchored = true
	p.CanCollide = false
	p.Transparency = 1
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function upgradeSnowMaterials(worldFolder: Instance)
	for _, inst in ipairs(worldFolder:GetDescendants()) do
		if inst:IsA("BasePart") then
			if string.find(inst.Name, "Snow") or string.find(inst.Name, "Drift") then
				inst.Material = Enum.Material.Snow
			elseif string.find(inst.Name, "Glacier") or string.find(inst.Name, "Ice") then
				inst.Material = Enum.Material.Glacier
			end
		end
	end
end

local function createWaterfallEffects(fxFolder: Instance)
	-- Waterfall falling mist curtains between upper lagoon (128, 17, -10) and lower river (120, 0, -10)
	for idx = -1, 1 do
		local zPos = -10 + idx * 5.2
		local strip = Instance.new("Part")
		strip.Name = "WaterfallSprayStrip_" .. tostring(idx + 2)
		strip.Size = Vector3.new(2.2, 18.5, 5.4)
		strip.CFrame = CFrame.new(124.5, 9.0, zPos) * CFrame.Angles(0, 0, math.rad(14))
		strip.Anchored = true
		strip.CanCollide = false
		strip.CastShadow = false
		strip.Color = Color3.fromRGB(224, 246, 255)
		strip.Material = Enum.Material.SmoothPlastic
		strip.Transparency = 0.42
		strip.Parent = fxFolder

		local mist = Instance.new("ParticleEmitter")
		mist.Name = "FallsMist"
		mist.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255))
		mist.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.4),
			NumberSequenceKeypoint.new(0.5, 5.0),
			NumberSequenceKeypoint.new(1, 7.2),
		})
		mist.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.6, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		})
		mist.Lifetime = NumberRange.new(1.8, 3.0)
		mist.Rate = 18
		mist.Speed = NumberRange.new(6, 12)
		mist.SpreadAngle = Vector2.new(45, 35)
		mist.Acceleration = Vector3.new(-2, -14, 0)
		mist.Parent = strip
	end

	-- Base plunge foam pool emitter
	local plunge = makeAnchor(fxFolder, "WaterfallPlungeFoam", Vector3.new(118, 0.8, -10))
	plunge.Size = Vector3.new(10, 1, 18)
	local foam = Instance.new("ParticleEmitter")
	foam.Name = "PlungeMist"
	foam.Color = ColorSequence.new(Color3.fromRGB(240, 250, 255))
	foam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.5),
		NumberSequenceKeypoint.new(1, 9.5),
	})
	foam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	foam.Lifetime = NumberRange.new(2.2, 3.8)
	foam.Rate = 24
	foam.Speed = NumberRange.new(4, 9)
	foam.SpreadAngle = Vector2.new(75, 45)
	foam.EmissionDirection = Enum.NormalId.Top
	foam.Parent = plunge
end

local function createHotSpringSteam(fxFolder: Instance)
	local steamPart = makeAnchor(fxFolder, "HotSpringSteamAnchor", Vector3.new(44, 117.8, -222))
	steamPart.Size = Vector3.new(16, 1, 16)
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "ThermalSteam"
	steam.Color = ColorSequence.new(Color3.fromRGB(238, 246, 255))
	steam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.2),
		NumberSequenceKeypoint.new(1, 6.8),
	})
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.92),
		NumberSequenceKeypoint.new(0.28, 0.68),
		NumberSequenceKeypoint.new(1, 1),
	})
	steam.Lifetime = NumberRange.new(3.5, 5.8)
	steam.Rate = 16
	steam.Speed = NumberRange.new(1.2, 2.8)
	steam.SpreadAngle = Vector2.new(25, 25)
	steam.EmissionDirection = Enum.NormalId.Top
	steam.Parent = steamPart
end

local function createFireflies(fxFolder: Instance)
	local campAnchor = makeAnchor(fxFolder, "PineCampFireflies", Vector3.new(82, 21, 114))
	campAnchor.Size = Vector3.new(34, 8, 34)
	local flies = Instance.new("ParticleEmitter")
	flies.Name = "TwilightFireflies"
	flies.Color = ColorSequence.new(Color3.fromRGB(255, 224, 122))
	flies.LightEmission = 1
	flies.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	flies.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.15),
		NumberSequenceKeypoint.new(0.7, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	flies.Lifetime = NumberRange.new(4, 7)
	flies.Rate = 12
	flies.Speed = NumberRange.new(0.4, 1.4)
	flies.SpreadAngle = Vector2.new(180, 180)
	flies.Parent = campAnchor
end

local function setupCampfires(fxFolder: Instance)
	for _, cfDef in ipairs(WorldLayout.Campfires) do
		local firePart = makeAnchor(fxFolder, cfDef.id .. "_FX", cfDef.position)
		local fire = Instance.new("Fire")
		fire.Size = 3.6
		fire.Heat = 4.5
		fire.Color = Color3.fromRGB(255, 168, 72)
		fire.SecondaryColor = Color3.fromRGB(255, 108, 36)
		fire.Parent = firePart

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "WarmEmbers"
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 196, 98))
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new(0.18, 0.02)
		sparks.Lifetime = NumberRange.new(1.4, 2.8)
		sparks.Rate = 7
		sparks.Speed = NumberRange.new(2.2, 4.2)
		sparks.SpreadAngle = Vector2.new(22, 22)
		sparks.EmissionDirection = Enum.NormalId.Top
		sparks.Parent = firePart

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 174, 92)
		light.Range = 28
		light.Brightness = 2.0
		light.Shadows = true
		light.Parent = firePart

		local prompt = makePrompt(firePart, "Relax by Fire", cfDef.name, 10, Enum.KeyCode.F)
		local lit = true
		prompt.Triggered:Connect(function()
			lit = not lit
			fire.Enabled = lit
			sparks.Enabled = lit
			light.Enabled = lit
			prompt.ActionText = if lit then "Extinguish Fire" else "Kindle Fire"
		end)
		prompt.ActionText = "Extinguish Fire"
	end
end

function WorldBuilder.Setup(onBoatRequested: (Player, string) -> (), onGliderRequested: (Player) -> (), remotesFolder: Folder)
	local worldFolder = Workspace:FindFirstChild("SolsticeWorld")
	if worldFolder then
		upgradeSnowMaterials(worldFolder)
	end

	local fxFolder = Workspace:FindFirstChild("SolsticeDynamicFX")
	if not fxFolder then
		fxFolder = Instance.new("Folder")
		fxFolder.Name = "SolsticeDynamicFX"
		fxFolder.Parent = Workspace
	end

	createWaterfallEffects(fxFolder)
	createHotSpringSteam(fxFolder)
	createFireflies(fxFolder)
	setupCampfires(fxFolder)

	-- Boat Dock Prompts
	for _, dock in ipairs(WorldLayout.BoatDocks) do
		local anchor = makeAnchor(fxFolder, dock.id .. "_Prompt", dock.promptPos)
		local prompt = makePrompt(anchor, "Launch Kayak", dock.name, 15, Enum.KeyCode.E)
		prompt.Triggered:Connect(function(player: Player)
			onBoatRequested(player, dock.id)
		end)
	end

	-- Fishing Spot Prompts
	local fishingRemote = remotesFolder:WaitForChild("FishingAction") :: RemoteEvent
	for _, spot in ipairs(WorldLayout.FishingSpots) do
		local anchor = makeAnchor(fxFolder, spot.id .. "_Prompt", spot.position)
		local prompt = makePrompt(anchor, "Cast Fishing Line", spot.name, 13, Enum.KeyCode.E)
		prompt.Triggered:Connect(function(player: Player)
			fishingRemote:FireClient(player, {
				action = "PromptCast",
				spotId = spot.id,
				biome = spot.biome,
				waterTarget = spot.waterTarget,
			})
		end)
	end

	-- Summit Hang-Glider Launch Prompt
	local gliderAnchor = makeAnchor(fxFolder, "SummitGlider_Prompt", WorldLayout.GliderPad.position)
	local gliderPrompt = makePrompt(gliderAnchor, "Launch Hang-Glider", WorldLayout.GliderPad.name, 15, Enum.KeyCode.G)
	gliderPrompt.Triggered:Connect(function(player: Player)
		onGliderRequested(player)
	end)

	-- Slow rotating Headland Lighthouse Beacon
	local lighthouseBeacon = if worldFolder then worldFolder:FindFirstChild("LighthouseBeaconPivot", true) else nil
	if lighthouseBeacon and lighthouseBeacon:IsA("BasePart") then
		RunService.Heartbeat:Connect(function(dt: number)
			lighthouseBeacon.CFrame = lighthouseBeacon.CFrame * CFrame.Angles(0, dt * 0.42, 0)
		end)
	end

	-- Gentle dusk/night lantern scaling
	local lanternLights: { PointLight } = {}
	if worldFolder then
		for _, inst in ipairs(worldFolder:GetDescendants()) do
			if inst:IsA("PointLight") and inst.Name == "LanternGlow" then
				table.insert(lanternLights, inst)
			end
		end
	end
	if #lanternLights > 0 then
		task.spawn(function()
			while true do
				local ct = Lighting.ClockTime
				local isDim = (ct >= 17.4 or ct <= 6.8)
				local targetBright = if isDim then 2.2 else 0.35
				for _, pl in ipairs(lanternLights) do
					pl.Brightness = targetBright
				end
				task.wait(1.5)
			end
		end)
	end
end

return WorldBuilder
