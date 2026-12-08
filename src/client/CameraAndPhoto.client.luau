--!strict
-- CameraAndPhoto.client.luau
-- Manages Third-Person / First-Person camera toggle, smooth glide FOV, and full-featured Photo Mode
-- (free touch/mouse orbit, pinch/scroll zoom, FOV & blur sliders, HUD hide).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))
local clientBus = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "ClientBus", 15) :: BindableEvent

local cameraMode: "Third" | "First" = "Third"
local photoActive = false
local photoFOV = 64
local photoYaw = math.rad(-55)
local photoPitch = math.rad(12)
local photoDist = 14
local targetFOV = 68

local glideActive = false
local glidePlayed = false
local glideStart = 0.0
local GLIDE_DURATION = 2.6

local activeTouches: { [InputObject]: Vector2 } = {}
local lastPinchDist: number? = nil
local isMouseDragging = false

local function applyViewDistances()
	if photoActive then
		return
	end
	if cameraMode == "First" then
		localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
		localPlayer.CameraMinZoomDistance = 0.5
		localPlayer.CameraMaxZoomDistance = 0.5
	else
		localPlayer.CameraMode = Enum.CameraMode.Classic
		localPlayer.CameraMinZoomDistance = 4
		localPlayer.CameraMaxZoomDistance = 32
	end
end

local function stopArrivalGlide()
	if not glideActive then
		return
	end
	glideActive = false
	local cam = Workspace.CurrentCamera
	if cam and not photoActive then
		cam.CameraType = Enum.CameraType.Custom
	end
	if not photoActive then
		applyViewDistances()
	end
end

local function enterPhotoMode()
	stopArrivalGlide()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if photoActive then
		clientBus:Fire({ type = "PhotoModeState", active = true, fov = photoFOV })
		return
	end
	photoActive = true
	local look = cam.CFrame.LookVector
	photoYaw = math.atan2(-look.X, -look.Z)
	photoPitch = math.clamp(math.asin(math.clamp(-look.Y, -0.8, 0.8)), math.rad(-35), math.rad(65))
	photoDist = 14
	photoFOV = 64
	cam.CameraType = Enum.CameraType.Scriptable

	-- Freeze character gently while composing shot
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
	end
	clientBus:Fire({ type = "PhotoModeState", active = true, fov = photoFOV })
end

local function exitPhotoMode()
	stopArrivalGlide()
	if not photoActive then
		clientBus:Fire({ type = "PhotoModeState", active = false })
		return
	end
	photoActive = false
	table.clear(activeTouches)
	lastPinchDist = nil
	isMouseDragging = false

	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
	end
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		hum.WalkSpeed = 18
		hum.JumpPower = 50
	end
	applyViewDistances()
	clientBus:Fire({ type = "PhotoModeState", active = false })
end

clientBus.Event:Connect(function(msg: any)
	if type(msg) ~= "table" then
		return
	end
	if msg.type == "ToggleCameraView" then
		stopArrivalGlide()
		if photoActive then
			exitPhotoMode()
		end
		cameraMode = if cameraMode == "Third" then "First" else "Third"
		applyViewDistances()
		clientBus:Fire({ type = "CameraViewChanged", mode = cameraMode })
	elseif msg.type == "StartArrivalGlide" then
		if not glidePlayed and not photoActive and not InteractionRegistry.TestMode then
			glidePlayed = true
			glideActive = true
			glideStart = os.clock()
			local cam = Workspace.CurrentCamera
			if cam then
				cam.CameraType = Enum.CameraType.Scriptable
			end
		end
	elseif msg.type == "EnterPhotoMode" then
		enterPhotoMode()
	elseif msg.type == "ExitPhotoMode" then
		exitPhotoMode()
	elseif msg.type == "SetPhotoFOV" and type(msg.value) == "number" then
		photoFOV = math.clamp(msg.value, 35, 85)
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if glideActive and not gameProcessed then
		if input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.Keyboard then
			stopArrivalGlide()
		end
	end
	if not photoActive or gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		isMouseDragging = true
	elseif input.UserInputType == Enum.UserInputType.Touch then
		activeTouches[input] = Vector2.new(input.Position.X, input.Position.Y)
		lastPinchDist = nil
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		isMouseDragging = false
	elseif input.UserInputType == Enum.UserInputType.Touch then
		activeTouches[input] = nil
		lastPinchDist = nil
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
	if not photoActive then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement and isMouseDragging then
		photoYaw -= input.Delta.X * 0.0055
		photoPitch = math.clamp(photoPitch - input.Delta.Y * 0.0055, math.rad(-35), math.rad(72))
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not gameProcessed then
		photoDist = math.clamp(photoDist - input.Position.Z * 2.2, 4, 48)
	elseif input.UserInputType == Enum.UserInputType.Touch then
		activeTouches[input] = Vector2.new(input.Position.X, input.Position.Y)
		local touchList: { Vector2 } = {}
		for _, pos in pairs(activeTouches) do
			table.insert(touchList, pos)
		end
		if #touchList == 1 and not gameProcessed then
			photoYaw -= input.Delta.X * 0.0065
			photoPitch = math.clamp(photoPitch - input.Delta.Y * 0.0065, math.rad(-35), math.rad(72))
		elseif #touchList >= 2 then
			local dist = (touchList[1] - touchList[2]).Magnitude
			if lastPinchDist then
				local delta = dist - lastPinchDist
				photoDist = math.clamp(photoDist - delta * 0.06, 4, 48)
			end
			lastPinchDist = dist
		end
	end
end)

localPlayer.CharacterAdded:Connect(function()
	if photoActive then
		exitPhotoMode()
	else
		applyViewDistances()
	end
end)

applyViewDistances()
InteractionRegistry.RegisterClientModule("CameraAndPhoto")

RunService.RenderStepped:Connect(function(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil

	if glideActive and not photoActive then
		if (hum and hum.MoveDirection.Magnitude > 0.05) or InteractionRegistry.TestMode then
			stopArrivalGlide()
		else
			local t = math.clamp((os.clock() - glideStart) / GLIDE_DURATION, 0, 1)
			local u = 1 - (1 - t) ^ 3
			local eyeStart = Vector3.new(14, 46, 74)
			local eyeEnd = Vector3.new(2, 39.5, 69)
			local lookStart = Vector3.new(-18, 35.5, 2)
			local lookEnd = Vector3.new(-10, 35.5, 10)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = CFrame.lookAt(eyeStart:Lerp(eyeEnd, u), lookStart:Lerp(lookEnd, u))
			cam.FieldOfView = 68
			if t >= 1 then
				stopArrivalGlide()
			end
			return
		end
	end

	if photoActive and root then
		local focus = root.Position + Vector3.new(0, 2.2, 0)
		local offset = CFrame.Angles(0, photoYaw, 0) * CFrame.Angles(photoPitch, 0, 0) * Vector3.new(0, 0, photoDist)
		cam.CFrame = CFrame.lookAt(focus + offset, focus)
		cam.FieldOfView = cam.FieldOfView + (photoFOV - cam.FieldOfView) * math.clamp(dt * 8, 0.05, 0.4)
		return
	end

	local gliding = char and char:GetAttribute("SolsticeGliding") == true
	local goalFOV = if gliding then 75 else 68
	targetFOV = targetFOV + (goalFOV - targetFOV) * math.clamp(dt * 4, 0.02, 0.25)
	cam.FieldOfView = targetFOV
end)
