--!strict
-- TraversalClient.client.luau
-- Smooth mobile + desktop physics for Wooden Kayaks, Alpine Hang-Gliders, and Sitting/Mid-Air context pills.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local TerrainMath = require(Modules:WaitForChild("TerrainMath"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))
local Remotes = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "Remotes", 15) :: Folder
local boatRemote = Remotes:WaitForChild("BoatRequest") :: RemoteEvent
local gliderRemote = Remotes:WaitForChild("GliderAction") :: RemoteEvent
local clientBus = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "ClientBus", 15) :: BindableEvent

InteractionRegistry.RegisterClientRemote(boatRemote, "TraversalClient")
InteractionRegistry.RegisterClientRemote(gliderRemote, "TraversalClient")

local currentContext: string = "None"
local glideStartClock = 0
local glideHeading = 0
local lastPaddleSound = 0

-- Client kayak movers
local kayakSeat: VehicleSeat? = nil
local kayakAtt: Attachment? = nil
local kayakLinVel: LinearVelocity? = nil
local kayakAlignPos: AlignPosition? = nil
local kayakAlignOri: AlignOrientation? = nil
local kayakYaw = 0

-- Client glider movers
local gliderRoot: BasePart? = nil
local gliderAtt: Attachment? = nil
local gliderLinVel: LinearVelocity? = nil
local gliderAlignOri: AlignOrientation? = nil

local function setContext(newCtx: string)
	if currentContext ~= newCtx then
		currentContext = newCtx
		clientBus:Fire({ type = "TraversalContext", context = newCtx })
		if newCtx == "Sitting" then
			clientBus:Fire({ type = "PlaySitSound" })
		end
	end
end

local function cleanupKayakMovers()
	if kayakLinVel then
		kayakLinVel:Destroy()
		kayakLinVel = nil
	end
	if kayakAlignPos then
		kayakAlignPos:Destroy()
		kayakAlignPos = nil
	end
	if kayakAlignOri then
		kayakAlignOri:Destroy()
		kayakAlignOri = nil
	end
	if kayakAtt then
		kayakAtt:Destroy()
		kayakAtt = nil
	end
	kayakSeat = nil
end

local function setupKayakMovers(seat: VehicleSeat)
	cleanupKayakMovers()
	kayakSeat = seat
	local _, y, _ = seat.CFrame:ToEulerAnglesYXZ()
	kayakYaw = y

	local att = Instance.new("Attachment")
	att.Name = "KayakControlAtt"
	att.Parent = seat
	kayakAtt = att

	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	lv.MaxForce = 18000
	lv.PlaneVelocity = Vector2.zero
	lv.Parent = seat
	kayakLinVel = lv

	local ap = Instance.new("AlignPosition")
	ap.Attachment0 = att
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Position = Vector3.new(seat.Position.X, 0.35, seat.Position.Z)
	ap.MaxForce = 24000
	ap.Responsiveness = 18
	ap.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	ap.MaxAxesForce = Vector3.new(0, 24000, 0)
	ap.Parent = seat
	kayakAlignPos = ap

	local ao = Instance.new("AlignOrientation")
	ao.Attachment0 = att
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.MaxTorque = 24000
	ao.Responsiveness = 14
	ao.CFrame = CFrame.Angles(0, kayakYaw, 0)
	ao.Parent = seat
	kayakAlignOri = ao
end

local function cleanupGliderMovers()
	if gliderLinVel then
		gliderLinVel:Destroy()
		gliderLinVel = nil
	end
	if gliderAlignOri then
		gliderAlignOri:Destroy()
		gliderAlignOri = nil
	end
	if gliderAtt then
		gliderAtt:Destroy()
		gliderAtt = nil
	end
	gliderRoot = nil
end

local function setupGliderMovers(root: BasePart)
	cleanupGliderMovers()
	gliderRoot = root
	glideStartClock = os.clock()
	clientBus:Fire({ type = "PlayGliderWhoosh" })
	local _, yaw, _ = root.CFrame:ToEulerAnglesYXZ()
	glideHeading = yaw

	local att = Instance.new("Attachment")
	att.Name = "GliderFlightAtt"
	att.Parent = root
	gliderAtt = att

	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = 18000
	lv.VectorVelocity = root.CFrame.LookVector * 34 + Vector3.new(0, -3.6, 0)
	lv.Parent = root
	gliderLinVel = lv

	local ao = Instance.new("AlignOrientation")
	ao.Attachment0 = att
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.MaxTorque = 18000
	ao.Responsiveness = 10
	ao.CFrame = CFrame.Angles(math.rad(-8), glideHeading, 0)
	ao.Parent = root
	gliderAlignOri = ao
end

boatRemote.OnClientEvent:Connect(function(msg: any)
	if type(msg) == "table" and msg.ok == false then
		warn("[SolsticeFjord][BoatRequest]", tostring(msg.reason))
		clientBus:Fire({ type = "ShowToast", title = "Kayak", subtitle = tostring(msg.reason or "Unable to use kayak") })
	end
end)

gliderRemote.OnClientEvent:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.ok == false then
		warn("[SolsticeFjord][GliderAction]", tostring(msg.reason))
		clientBus:Fire({ type = "ShowToast", title = "Hang-Glider", subtitle = tostring(msg.reason or "Unable to use glider") })
	elseif msg.active == false then
		cleanupGliderMovers()
	end
end)

clientBus.Event:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "ContextButtonPressed" then
		if msg.context == "Kayak" then
			boatRemote:FireServer({ action = "Exit" })
		elseif msg.context == "CanGlide" then
			gliderRemote:FireServer({ action = "Deploy" })
		elseif msg.context == "Gliding" then
			gliderRemote:FireServer({ action = "Stow" })
		elseif msg.context == "Sitting" then
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum then
				hum.Sit = false
			else
				warn("[SolsticeFjord][TraversalClient] Cannot stand up: Humanoid missing")
				clientBus:Fire({ type = "ShowToast", title = "Seat", subtitle = "Character not ready yet" })
			end
		end
	end
end)

InteractionRegistry.RegisterClientModule("TraversalClient")

RunService.Heartbeat:Connect(function(dt: number)
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or not hum or not root or hum.Health <= 0 then
		cleanupKayakMovers()
		cleanupGliderMovers()
		setContext("None")
		return
	end

	-- 1. Kayak active check
	local seat = hum.SeatPart
	if seat and seat:IsA("VehicleSeat") and seat.Parent and seat.Parent:GetAttribute("IsSolsticeKayak") == true then
		cleanupGliderMovers()
		if kayakSeat ~= seat then
			setupKayakMovers(seat)
		end
		local throttle = seat.ThrottleFloat
		local steer = seat.SteerFloat
		kayakYaw -= steer * dt * 1.45
		if math.abs(throttle) > 0.15 or math.abs(steer) > 0.15 then
			local now = os.clock()
			if now - lastPaddleSound >= 0.92 then
				lastPaddleSound = now
				clientBus:Fire({ type = "PlayKayakPaddle" })
			end
		end

		local forward = Vector3.new(-math.sin(kayakYaw), 0, -math.cos(kayakYaw))
		local speed = if throttle >= 0 then throttle * 26 else throttle * 14
		if kayakLinVel and kayakAlignPos and kayakAlignOri then
			kayakLinVel.PlaneVelocity = Vector2.new(forward.X * speed, forward.Z * speed)
			local waterY = TerrainMath.waterSurfaceAt(seat.Position.X, seat.Position.Z) or 0.0
			local bob = math.sin(os.clock() * 2.2) * 0.14
			kayakAlignPos.Position = Vector3.new(seat.Position.X, waterY + 0.35 + bob, seat.Position.Z)
			local pitch = throttle * math.rad(4)
			local bank = steer * math.rad(5)
			kayakAlignOri.CFrame = CFrame.Angles(0, kayakYaw, 0) * CFrame.Angles(pitch, 0, bank)
		end
		setContext("Kayak")
		return
	else
		cleanupKayakMovers()
	end

	-- 2. Hang-glider active check
	if char:GetAttribute("SolsticeGliding") == true then
		if gliderRoot ~= root then
			setupGliderMovers(root)
		end

		-- Steer smoothly with MoveDirection projected against camera/glide heading
		local moveDir = hum.MoveDirection
		local bankInput = 0.0
		if moveDir.Magnitude > 0.1 then
			local forward = Vector3.new(-math.sin(glideHeading), 0, -math.cos(glideHeading))
			local right = Vector3.new(math.cos(glideHeading), 0, -math.sin(glideHeading))
			local desiredSteer = moveDir:Dot(right)
			bankInput = math.clamp(desiredSteer, -1, 1)
			-- Also gently assist turning toward move direction
			if moveDir:Dot(forward) < -0.5 and math.abs(desiredSteer) < 0.2 then
				bankInput = 0.65
			end
		end
		glideHeading -= bankInput * dt * 1.25

		local flyFwd = Vector3.new(-math.sin(glideHeading), 0, -math.cos(glideHeading))
		-- Subtle warm canyon thermal lift when soaring above river gorge
		local pos = root.Position
		local riverLift = if math.abs(pos.Z) < 28 and pos.X > -80 and pos.X < 130 and pos.Y < 95 then 2.2 else 0.0
		local sinkRate = -3.8 + riverLift
		if gliderLinVel and gliderAlignOri then
			gliderLinVel.VectorVelocity = flyFwd * 36 + Vector3.new(0, sinkRate, 0)
			gliderAlignOri.CFrame = CFrame.Angles(0, glideHeading, 0) * CFrame.Angles(math.rad(-7), 0, math.rad(-bankInput * 22))
		end

		-- Auto-stow on terrain touch or ocean splash after brief launch grace
		if os.clock() - glideStartClock > 1.0 then
			local groundY = TerrainMath.heightAt(pos.X, pos.Z)
			local waterY = TerrainMath.waterSurfaceAt(pos.X, pos.Z)
			local floorY = if waterY and waterY > groundY then waterY else groundY
			if pos.Y <= floorY + 3.4 or hum.FloorMaterial ~= Enum.Material.Air then
				cleanupGliderMovers()
				gliderRemote:FireServer({ action = "Stow" })
				setContext("None")
				return
			end
		end

		setContext("Gliding")
		return
	else
		cleanupGliderMovers()
	end

	-- 3. Regular bench Seat context
	if seat and seat:IsA("Seat") then
		setContext("Sitting")
		return
	end

	-- 4. Airborne high enough -> offer 1-tap Deploy Glider pill!
	if hum.FloorMaterial == Enum.Material.Air then
		local pos = root.Position
		local groundY = TerrainMath.heightAt(pos.X, pos.Z)
		local waterY = TerrainMath.waterSurfaceAt(pos.X, pos.Z)
		local floorY = if waterY and waterY > groundY then waterY else groundY
		if pos.Y - floorY > 10.5 and root.AssemblyLinearVelocity.Y < -4 then
			setContext("CanGlide")
			return
		end
	end

	setContext("None")
end)
