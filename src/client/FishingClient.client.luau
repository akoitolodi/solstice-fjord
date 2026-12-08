--!strict
-- FishingClient.client.luau
-- Renders cozy local timber fishing rod, taut line Beam, floating bobber, splash ripples,
-- and handles PromptCast / Cast / Bite / Reel / Cancel flow seamlessly for phone & desktop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local TerrainMath = require(Modules:WaitForChild("TerrainMath"))
local SoundCatalog = require(Modules:WaitForChild("SoundCatalog"))
local RewardCatalog = require(Modules:WaitForChild("RewardCatalog"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))
local Remotes = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "Remotes", 15) :: Folder
local fishingRemote = Remotes:WaitForChild("FishingAction") :: RemoteEvent
local clientBus = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "ClientBus", 15) :: BindableEvent

InteractionRegistry.RegisterClientRemote(fishingRemote, "FishingClient")

local state: "Idle" | "Waiting" | "Bite" = "Idle"
local activeBiome = "River"
local bobberPos = Vector3.zero

local rigFolder: Folder? = nil
local rodPart: Part? = nil
local bobberPart: Part? = nil
local lineBeam: Beam? = nil
local bitePhase = 0

local function cleanupRig()
	if rigFolder then
		rigFolder:Destroy()
		rigFolder = nil
	end
	rodPart = nil
	bobberPart = nil
	lineBeam = nil
end

local function updateFishingContext()
	if state == "Waiting" then
		clientBus:Fire({ type = "FishingContext", state = "Waiting" })
	elseif state == "Bite" then
		clientBus:Fire({ type = "FishingContext", state = "Bite" })
	else
		clientBus:Fire({ type = "FishingContext", state = "Idle" })
	end
end

local function cancelFishing(notifyServer: boolean)
	if state == "Idle" then
		return
	end
	state = "Idle"
	cleanupRig()
	updateFishingContext()
	if notifyServer then
		fishingRemote:FireServer({ action = "Cancel" })
	end
end

local function startCast(biome: string, targetWater: Vector3)
	cancelFishing(false)
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or not root then
		return
	end

	activeBiome = biome
	local waterY = TerrainMath.waterSurfaceAt(targetWater.X, targetWater.Z) or targetWater.Y
	bobberPos = Vector3.new(targetWater.X, waterY, targetWater.Z)

	local rodId = (InteractionRegistry.ClientState.equippedRod :: string?) or "CedarClassic"
	local rodDef = RewardCatalog.FishingRodsById[rodId] or RewardCatalog.FishingRodsById.CedarClassic

	local folder = Instance.new("Folder")
	folder.Name = "LocalFishingRig"
	folder.Parent = Workspace
	rigFolder = folder

	local rod = Instance.new("Part")
	rod.Name = "TimberRod"
	rod.Size = Vector3.new(0.14, 0.14, 4.8)
	rod.Color = rodDef.rodColor
	rod.Material = rodDef.mat
	rod.Anchored = true
	rod.CanCollide = false
	rod.CastShadow = false
	rod.Parent = folder
	rodPart = rod

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "TipAtt"
	tipAtt.Position = Vector3.new(0, 0, -2.35)
	tipAtt.Parent = rod

	local bobber = Instance.new("Part")
	bobber.Name = "Bobber"
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(0.75, 0.75, 0.75)
	bobber.Color = rodDef.bobberColor
	bobber.Material = Enum.Material.SmoothPlastic
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.Position = bobberPos
	bobber.Parent = folder
	bobberPart = bobber

	local bobAtt = Instance.new("Attachment")
	bobAtt.Name = "BobAtt"
	bobAtt.Position = Vector3.new(0, 0.3, 0)
	bobAtt.Parent = bobber

	local beam = Instance.new("Beam")
	beam.Attachment0 = tipAtt
	beam.Attachment1 = bobAtt
	beam.Width0 = 0.04
	beam.Width1 = 0.04
	beam.Color = ColorSequence.new(Color3.fromRGB(235, 240, 246))
	beam.Transparency = NumberSequence.new(0.25)
	beam.FaceCamera = true
	beam.Parent = folder
	lineBeam = beam

	state = "Waiting"
	updateFishingContext()
	SoundCatalog.PlayOneShot("WaterSplash", bobber, 0.75)
	fishingRemote:FireServer({ action = "Cast", biome = activeBiome })
end

fishingRemote.OnClientEvent:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.action == "PromptCast" then
		local biome = if type(msg.biome) == "string" then msg.biome else "River"
		local waterTarget = if typeof(msg.waterTarget) == "Vector3" then msg.waterTarget else Vector3.new(-24, 0, 0)
		startCast(biome, waterTarget)
	elseif msg.action == "Bite" then
		if state == "Waiting" then
			state = "Bite"
			bitePhase = os.clock()
			updateFishingContext()
			if bobberPart then
				SoundCatalog.PlayOneShot("FishingBite", bobberPart, 1.0)
			end
		end
	elseif msg.action == "Caught" or msg.action == "CalmSlip" or msg.action == "EarlyReel" or msg.action == "Cancel" or msg.action == "Error" then
		if msg.action == "Caught" and bobberPart then
			SoundCatalog.PlayOneShot("WaterSplash", bobberPart, 1.0)
		elseif msg.action == "CalmSlip" then
			clientBus:Fire({ type = "ShowToast", title = "Fish Slipped Away", subtitle = "Cast again whenever you're ready" })
		elseif msg.action == "EarlyReel" then
			clientBus:Fire({ type = "ShowToast", title = "Reeled Early", subtitle = "Wait for the bobber dip & chime before reeling" })
		elseif msg.action == "Error" then
			warn("[SolsticeFjord][FishingAction]", tostring(msg.reason))
			clientBus:Fire({ type = "ShowToast", title = "Fishing", subtitle = tostring(msg.reason or "Action could not complete") })
		end
		state = "Idle"
		cleanupRig()
		updateFishingContext()
	end
end)

clientBus.Event:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "FishingButtonPressed" then
		if state == "Bite" then
			fishingRemote:FireServer({ action = "Reel" })
		elseif state == "Waiting" then
			cancelFishing(true)
		end
	elseif msg.type == "FastTravelStart" then
		cancelFishing(true)
	end
end)

localPlayer.CharacterAdded:Connect(function()
	cancelFishing(false)
end)

InteractionRegistry.RegisterClientModule("FishingClient")

RunService.Heartbeat:Connect(function()
	if state == "Idle" then
		return
	end
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not root or not hum or hum.Health <= 0 then
		cancelFishing(true)
		return
	end
	if (root.Position - bobberPos).Magnitude > 65 then
		cancelFishing(true)
		return
	end

	if rodPart and bobberPart then
		local handOrigin = root.Position + root.CFrame.RightVector * 1.1 + Vector3.new(0, 0.8, 0)
		local aimCF = CFrame.lookAt(handOrigin, bobberPos + Vector3.new(0, 14, 0))
		rodPart.CFrame = aimCF * CFrame.new(0, 0, -2.2)

		local t = os.clock()
		local bobY = bobberPos.Y + math.sin(t * 2.4) * 0.14
		if state == "Bite" then
			bobY = bobberPos.Y - 0.35 + math.sin((t - bitePhase) * 14) * 0.28
		end
		bobberPart.Position = Vector3.new(bobberPos.X, bobY, bobberPos.Z)
	end
end)
