--!strict
-- WorldBuilder.luau
-- Runtime terrain-snapping for all trees, boulders, and trail lanterns + waterfall/rapids mist,
-- hot spring steam, campfires, fireflies, rotating lighthouse, and interactive ProximityPrompts.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))
local TerrainMath = require(Modules:WaitForChild("TerrainMath"))
local AssetLoader = require(script.Parent:WaitForChild("AssetLoader"))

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
	prompt.Enabled = true
	prompt.Style = Enum.ProximityPromptStyle.Default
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

-- Exact world bottom Y calculation across a part's oriented bounding box
local function partWorldBottomY(part: BasePart): number
	local cf = part.CFrame
	local hs = part.Size * 0.5
	local extentY = math.abs(cf.XVector.Y) * hs.X + math.abs(cf.YVector.Y) * hs.Y + math.abs(cf.ZVector.Y) * hs.Z
	return cf.Position.Y - extentY
end

local function snapModelToTerrain(inst: Instance, rayParams: RaycastParams, embedDepth: number, rejectWater: boolean)
	if inst:IsA("Model") then
		local basePart = inst:FindFirstChild("Trunk") or inst:FindFirstChild("PostBase") or inst:FindFirstChildWhichIsA("BasePart")
		if not basePart or not basePart:IsA("BasePart") then
			return
		end
		local pos = basePart.Position
		local result = Workspace:Raycast(Vector3.new(pos.X, 340, pos.Z), Vector3.new(0, -420, 0), rayParams)
		if not result then
			if rejectWater then
				inst:Destroy()
			end
			return
		end
		if rejectWater and (result.Material == Enum.Material.Water or result.Position.Y < 1.5) then
			inst:Destroy()
			return
		end

		local lowestY = math.huge
		if inst:FindFirstChild("Trunk") and basePart.Name == "Trunk" then
			lowestY = partWorldBottomY(basePart)
		elseif inst:FindFirstChild("PostBase") and basePart.Name == "PostBase" then
			lowestY = partWorldBottomY(basePart)
		else
			for _, d in ipairs(inst:GetDescendants()) do
				if d:IsA("BasePart") then
					local b = partWorldBottomY(d)
					if b < lowestY then
						lowestY = b
					end
				end
			end
		end

		if lowestY < math.huge then
			local deltaY = (result.Position.Y - embedDepth) - lowestY
			if math.abs(deltaY) > 0.05 then
				local offset = Vector3.new(0, deltaY, 0)
				for _, d in ipairs(inst:GetDescendants()) do
					if d:IsA("BasePart") then
						d.CFrame = d.CFrame + offset
					end
				end
			end
		end
	elseif inst:IsA("BasePart") then
		local pos = inst.Position
		local result = Workspace:Raycast(Vector3.new(pos.X, 340, pos.Z), Vector3.new(0, -420, 0), rayParams)
		if not result then
			return
		end
		if rejectWater and result.Material == Enum.Material.Water then
			inst:Destroy()
			return
		end
		local lowestY = partWorldBottomY(inst)
		local deltaY = (result.Position.Y - embedDepth) - lowestY
		if math.abs(deltaY) > 0.05 then
			inst.CFrame = inst.CFrame + Vector3.new(0, deltaY, 0)
		end
	end
end

local function snapPropsToTerrain(worldFolder: Instance)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { Workspace.Terrain }
	rayParams.IgnoreWater = false

	local nature = worldFolder:FindFirstChild("Nature")
	if nature then
		local children = nature:GetChildren()
		for i, child in ipairs(children) do
			local cname = child.Name
			if string.find(cname, "Pine") or string.find(cname, "Deciduous") then
				snapModelToTerrain(child, rayParams, 3.2, true)
			elseif string.find(cname, "Boulder") then
				snapModelToTerrain(child, rayParams, 1.4, false)
			end
			if i % 35 == 0 then
				task.wait()
			end
		end
	end

	local details = worldFolder:FindFirstChild("WorldDetails")
	if details then
		local children = details:GetChildren()
		for i, child in ipairs(children) do
			local cname = child.Name
			if string.find(cname, "Flower") or string.find(cname, "Grass") or string.find(cname, "Mushroom") or string.find(cname, "Shell") or string.find(cname, "Bush") then
				snapModelToTerrain(child, rayParams, 0.14, true)
			elseif string.find(cname, "StepStone") or string.find(cname, "Driftwood") or string.find(cname, "MossRock") then
				snapModelToTerrain(child, rayParams, 0.36, false)
			elseif string.find(cname, "TidePool") then
				snapModelToTerrain(child, rayParams, 0.25, false)
			end
			if i % 40 == 0 then
				task.wait()
			end
		end
	end

	local story = worldFolder:FindFirstChild("StoryProps")
	if story then
		for _, child in ipairs(story:GetChildren()) do
			local cname = child.Name
			if
				(string.find(cname, "^Signpost_") and cname ~= "Signpost_Bridge" and cname ~= "Signpost_SouthFork")
				or string.find(cname, "^BeachPole_")
				or string.find(cname, "^CampPole_")
			then
				snapModelToTerrain(child, rayParams, 0.45, false)
			elseif string.find(cname, "^CampBlanket") or cname == "CampTeaSet" then
				snapModelToTerrain(child, rayParams, 0.08, true)
			end
		end
	end

	local lanterns = worldFolder:FindFirstChild("TrailLanterns")
	if lanterns then
		for _, post in ipairs(lanterns:GetChildren()) do
			snapModelToTerrain(post, rayParams, 0.45, true)
		end
	end
end

local function setupSignpostGuis(worldFolder: Instance)
	for _, desc in ipairs(worldFolder:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name == "SignBoard" then
			local textVal = desc:FindFirstChild("SignText")
			if textVal and textVal:IsA("StringValue") and textVal.Value ~= "" then
				for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
					local sg = Instance.new("SurfaceGui")
					sg.Name = "SignGui_" .. face.Name
					sg.Face = face
					sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
					sg.PixelsPerStud = 36
					sg.LightInfluence = 0.55
					sg.Parent = desc

					local frame = Instance.new("Frame")
					frame.Size = UDim2.fromScale(0.92, 0.86)
					frame.Position = UDim2.fromScale(0.04, 0.07)
					frame.BackgroundColor3 = Color3.fromRGB(34, 24, 18)
					frame.BackgroundTransparency = 0.22
					frame.BorderSizePixel = 0
					frame.Parent = sg

					local corner = Instance.new("UICorner")
					corner.CornerRadius = UDim.new(0.08, 0)
					corner.Parent = frame

					local lbl = Instance.new("TextLabel")
					lbl.Size = UDim2.fromScale(1, 1)
					lbl.BackgroundTransparency = 1
					lbl.Font = Enum.Font.Nunito
					pcall(function()
						lbl.FontFace = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Bold)
					end)
					lbl.Text = textVal.Value
					lbl.TextColor3 = Color3.fromRGB(252, 244, 226)
					lbl.TextStrokeColor3 = Color3.fromRGB(20, 14, 10)
					lbl.TextStrokeTransparency = 0.55
					lbl.TextScaled = true
					lbl.TextWrapped = true
					lbl.Parent = frame

					local pad = Instance.new("UIPadding")
					pad.PaddingLeft = UDim.new(0.06, 0)
					pad.PaddingRight = UDim.new(0.06, 0)
					pad.PaddingTop = UDim.new(0.08, 0)
					pad.PaddingBottom = UDim.new(0.08, 0)
					pad.Parent = lbl
				end
			end
		end
	end
end

local function createWaterfallAndShoreFX(fxFolder: Instance)
	-- Multi-stream falling water curtains + mist at Emerald Waterfall (x=124.5, z=-10)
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
		strip.Transparency = 0.44
		strip.Parent = fxFolder

		local mist = Instance.new("ParticleEmitter")
		mist.Name = "FallsMist"
		mist.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255))
		mist.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.4),
			NumberSequenceKeypoint.new(0.5, 5.2),
			NumberSequenceKeypoint.new(1, 7.6),
		})
		mist.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.48),
			NumberSequenceKeypoint.new(0.6, 0.74),
			NumberSequenceKeypoint.new(1, 1),
		})
		mist.Lifetime = NumberRange.new(1.8, 3.0)
		mist.Rate = 20
		mist.Speed = NumberRange.new(6, 12)
		mist.SpreadAngle = Vector2.new(45, 35)
		mist.Acceleration = Vector3.new(-2, -14, 0)
		mist.Parent = strip
	end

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
		NumberSequenceKeypoint.new(0, 0.48),
		NumberSequenceKeypoint.new(1, 1),
	})
	foam.Lifetime = NumberRange.new(2.2, 3.8)
	foam.Rate = 24
	foam.Speed = NumberRange.new(4, 9)
	foam.SpreadAngle = Vector2.new(75, 45)
	foam.EmissionDirection = Enum.NormalId.Top
	foam.Parent = plunge

	-- Gentle River Gorge mist beneath Solstice Bridge
	local riverMist = makeAnchor(fxFolder, "RiverBridgeMistAnchor", Vector3.new(0, 0.6, 0))
	riverMist.Size = Vector3.new(36, 1, 24)
	local rm = Instance.new("ParticleEmitter")
	rm.Name = "CanyonSurfaceMist"
	rm.Color = ColorSequence.new(Color3.fromRGB(230, 242, 250))
	rm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.0), NumberSequenceKeypoint.new(1, 7.5) })
	rm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.88), NumberSequenceKeypoint.new(0.4, 0.78), NumberSequenceKeypoint.new(1, 1) })
	rm.Lifetime = NumberRange.new(3.5, 6.0)
	rm.Rate = 8
	rm.Speed = NumberRange.new(1.5, 3.0)
	rm.SpreadAngle = Vector2.new(35, 20)
	rm.EmissionDirection = Enum.NormalId.Top
	rm.Parent = riverMist

	-- Gentle Golden Cove surf spray along ocean sandbar
	local surfAnchor = makeAnchor(fxFolder, "GoldenCoveSurfSpray", Vector3.new(-110, 0.5, 56))
	surfAnchor.Size = Vector3.new(8, 1, 44)
	local surf = Instance.new("ParticleEmitter")
	surf.Name = "OceanSurfMist"
	surf.Color = ColorSequence.new(Color3.fromRGB(244, 248, 252))
	surf.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 4.8) })
	surf.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.78), NumberSequenceKeypoint.new(1, 1) })
	surf.Lifetime = NumberRange.new(1.8, 3.2)
	surf.Rate = 12
	surf.Speed = NumberRange.new(2, 4.5)
	surf.SpreadAngle = Vector2.new(30, 15)
	surf.EmissionDirection = Enum.NormalId.Top
	surf.Parent = surfAnchor

	-- Subtle shoreline foam strips hugging cove sandbar, river canyon banks & waterfall lagoon rim
	local foamFolder = Instance.new("Folder")
	foamFolder.Name = "ShorelineFoam"
	foamFolder.Parent = fxFolder

	local stripIdx = 0
	local function addFoamStrip(pos: Vector3, lenX: number, yaw: number, widthZ: number)
		stripIdx += 1
		local f = Instance.new("Part")
		f.Name = "FoamStrip_" .. tostring(stripIdx)
		f.Size = Vector3.new(lenX, 0.08, widthZ)
		f.CFrame = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
		f.Anchored = true
		f.CanCollide = false
		f.CanTouch = false
		f.CanQuery = false
		f.CastShadow = false
		f.Material = Enum.Material.SmoothPlastic
		f.Color = Color3.fromRGB(238, 244, 248)
		f.Transparency = 0.58
		f:SetAttribute("SmoothHide", (stripIdx % 2 == 0))
		f.Parent = foamFolder
	end

	-- 1) Golden Cove Beach shoreline points (scan x=-112..-74 across z=18..94)
	local covePts: { Vector3 } = {}
	for iz = 0, 12 do
		local z = 18 + iz * 6.4
		local edgeX: number? = nil
		for x = -112, -74, 1.5 do
			if TerrainMath.heightAt(x, z) >= 0 then
				edgeX = x
				break
			end
		end
		if edgeX then
			table.insert(covePts, Vector3.new(edgeX - 0.6, 0.08, z))
		end
	end
	for i = 1, #covePts - 1 do
		local a, b = covePts[i], covePts[i + 1]
		local mid = (a + b) * 0.5
		local d = b - a
		local yaw = math.atan2(-d.Z, d.X)
		addFoamStrip(mid, d.Magnitude + 0.6, yaw, 1.45)
	end

	-- 2) River canyon north & south banks
	for _, rx in ipairs({ -50, -30, -10, 10, 34, 58, 84 }) do
		local rcZ = TerrainMath.riverCenterZ(rx)
		local rHW = TerrainMath.riverHalfWidth(rx)
		local rcZNext = TerrainMath.riverCenterZ(rx + 6)
		local slopeYaw = math.atan2(-(rcZNext - rcZ), 6)
		for _, dirZ in ipairs({ -1, 1 }) do
			local startZ = rcZ + dirZ * (rHW - 5.0)
			local edgeZ: number? = nil
			for step = 0, 12 do
				local tz = startZ + dirZ * step * 1.4
				if TerrainMath.heightAt(rx, tz) >= 0 then
					edgeZ = tz - dirZ * 0.5
					break
				end
			end
			if edgeZ then
				addFoamStrip(Vector3.new(rx, 0.08, edgeZ), 13.5, slopeYaw, 1.25)
			end
		end
	end

	-- 3) Emerald Waterfall lagoon rim (158, 18.08, -10)
	for aIdx = 0, 7 do
		local ang = -0.35 + aIdx * 0.42
		local cosA, sinA = math.cos(ang), math.sin(ang)
		local edgeR: number? = nil
		for rad = 14, 28, 1.2 do
			local lx = 158 + cosA * rad
			local lz = -10 + sinA * rad
			if TerrainMath.heightAt(lx, lz) >= TerrainMath.WATERFALL_POOL_WATER_Y then
				edgeR = rad - 0.5
				break
			end
		end
		if edgeR then
			local lx = 158 + cosA * edgeR
			local lz = -10 + sinA * edgeR
			local yaw = math.atan2(-cosA, -sinA)
			addFoamStrip(Vector3.new(lx, TerrainMath.WATERFALL_POOL_WATER_Y + 0.08, lz), 7.2, yaw, 1.2)
		end
	end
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

local function setupCampfires(worldFolder: Instance?, fxFolder: Instance, onCampfireToggled: ((Player) -> ())?)
	local fireMeta: { [string]: { modelName: string, groundSnap: boolean, fxOffsetY: number } } = {
		PineCampFire = { modelName = "CampFirePit", groundSnap = true, fxOffsetY = 0.65 },
		CoveDriftwoodFire = { modelName = "CoveFirePit", groundSnap = true, fxOffsetY = 0.65 },
		TimberlineBrazier = { modelName = "TimberlineBrazierModel", groundSnap = false, fxOffsetY = 0.0 },
		FrostpeakHearth = { modelName = "FrostpeakHearthModel", groundSnap = false, fxOffsetY = 0.0 },
	}
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { Workspace.Terrain }
	rayParams.IgnoreWater = false

	local campfireLights: { { light: PointLight, isLit: () -> boolean, phase: number } } = {}

	for idx, cfDef in ipairs(WorldLayout.Campfires) do
		local meta = fireMeta[cfDef.id]
		local pitModel = if worldFolder and meta then worldFolder:FindFirstChild(meta.modelName, true) else nil
		local firePos = cfDef.position

		if meta and meta.groundSnap then
			local res = Workspace:Raycast(Vector3.new(cfDef.position.X, 340, cfDef.position.Z), Vector3.new(0, -420, 0), rayParams)
			if res then
				firePos = Vector3.new(cfDef.position.X, res.Position.Y + meta.fxOffsetY, cfDef.position.Z)
				if pitModel and pitModel:IsA("Model") then
					local lowestY = math.huge
					for _, d in ipairs(pitModel:GetDescendants()) do
						if d:IsA("BasePart") then
							local b = partWorldBottomY(d)
							if b < lowestY then
								lowestY = b
							end
						end
					end
					if lowestY < math.huge then
						local deltaY = (res.Position.Y - 0.18) - lowestY
						if math.abs(deltaY) > 0.05 then
							local offset = Vector3.new(0, deltaY, 0)
							for _, d in ipairs(pitModel:GetDescendants()) do
								if d:IsA("BasePart") then
									d.CFrame = d.CFrame + offset
								end
							end
						end
					end
				end
			end
		end

		local emberCoals: { { part: BasePart, litColor: Color3 } } = {}
		if pitModel then
			for _, d in ipairs(pitModel:GetDescendants()) do
				if d:IsA("BasePart") and string.find(d.Name, "^EmberCoal_") then
					table.insert(emberCoals, { part = d, litColor = d.Color })
				end
			end
		end

		local firePart = makeAnchor(fxFolder, cfDef.id .. "_FX", firePos)
		firePart.Size = Vector3.new(2.2, 1.4, 2.2)

		local fire = Instance.new("Fire")
		fire.Size = 2.1
		fire.Heat = 3.2
		fire.Color = Color3.fromRGB(255, 184, 82)
		fire.SecondaryColor = Color3.fromRGB(240, 88, 24)
		fire.Parent = firePart

		local flameTongues = Instance.new("ParticleEmitter")
		flameTongues.Name = "FlameTongues"
		flameTongues.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 224, 120)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 142, 46)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 52, 18)),
		})
		flameTongues.LightEmission = 0.95
		flameTongues.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(0.35, 1.15),
			NumberSequenceKeypoint.new(1, 0.15),
		})
		flameTongues.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.25, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		flameTongues.Lifetime = NumberRange.new(0.45, 0.85)
		flameTongues.Rate = 16
		flameTongues.Speed = NumberRange.new(1.6, 3.2)
		flameTongues.SpreadAngle = Vector2.new(14, 14)
		flameTongues.RotSpeed = NumberRange.new(-60, 60)
		flameTongues.EmissionDirection = Enum.NormalId.Top
		flameTongues.Parent = firePart

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "WarmEmbers"
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 196, 98))
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new(0.16, 0.02)
		sparks.Lifetime = NumberRange.new(1.4, 2.8)
		sparks.Rate = 7
		sparks.Speed = NumberRange.new(2.2, 4.2)
		sparks.SpreadAngle = Vector2.new(22, 22)
		sparks.EmissionDirection = Enum.NormalId.Top
		sparks.Parent = firePart

		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "WoodSmoke"
		smoke.Color = ColorSequence.new(Color3.fromRGB(168, 162, 158))
		smoke.Size = NumberSequence.new(0.8, 3.4)
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.92),
			NumberSequenceKeypoint.new(0.3, 0.80),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Lifetime = NumberRange.new(2.8, 4.6)
		smoke.Rate = 4
		smoke.Speed = NumberRange.new(1.8, 3.0)
		smoke.SpreadAngle = Vector2.new(16, 16)
		smoke.EmissionDirection = Enum.NormalId.Top
		smoke.Parent = firePart

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 174, 92)
		light.Range = 28
		light.Brightness = 2.0
		light.Shadows = true
		light.Parent = firePart

		local lit = true
		table.insert(campfireLights, {
			light = light,
			isLit = function()
				return lit
			end,
			phase = idx * 1.7,
		})

		local prompt = makePrompt(firePart, "Extinguish Fire", cfDef.name, 10, Enum.KeyCode.F)
		prompt.Triggered:Connect(function(player: Player)
			lit = not lit
			fire.Enabled = lit
			flameTongues.Enabled = lit
			sparks.Enabled = lit
			smoke.Enabled = lit
			light.Enabled = lit
			for _, coal in ipairs(emberCoals) do
				if lit then
					coal.part.Material = Enum.Material.Neon
					coal.part.Color = coal.litColor
				else
					coal.part.Material = Enum.Material.Slate
					coal.part.Color = Color3.fromRGB(58, 52, 50)
				end
			end
			prompt.ActionText = if lit then "Extinguish Fire" else "Kindle Fire"
			if onCampfireToggled then
				onCampfireToggled(player)
			end
		end)
	end

	if #campfireLights > 0 then
		RunService.Heartbeat:Connect(function()
			local t = os.clock()
			for _, entry in ipairs(campfireLights) do
				if entry.isLit() then
					entry.light.Brightness = 2.0 + 0.22 * math.sin(t * 7.2 + entry.phase) + 0.10 * math.sin(t * 13.1 + entry.phase)
				end
			end
		end)
	end
end

local function setupBenchPrompts(worldFolder: Instance, remotesFolder: Folder, onBenchSat: ((Player) -> ())?)
	local toastRemote = remotesFolder:WaitForChild("WorldToast") :: RemoteEvent
	for _, inst in ipairs(worldFolder:GetDescendants()) do
		if inst:IsA("Seat") and inst.Name == "BenchSeat" then
			local existing = inst:FindFirstChild("ActionPrompt")
			if not existing then
				local prompt = makePrompt(inst, "Sit", "Scenic Bench", 8, Enum.KeyCode.E)
				inst:GetPropertyChangedSignal("Occupant"):Connect(function()
					prompt.Enabled = (inst.Occupant == nil)
				end)
				prompt.Triggered:Connect(function(player: Player)
					local char = player.Character
					local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
					if not hum or hum.Health <= 0 then
						return
					end
					if inst.Occupant and inst.Occupant ~= hum then
						toastRemote:FireClient(player, {
							title = "Bench Occupied",
							subtitle = "Someone is resting here right now",
							chime = false,
						})
						return
					end
					if hum.Sit then
						hum.Sit = false
						task.wait(0.05)
					end
					inst:Sit(hum)
					if onBenchSat then
						onBenchSat(player)
					end
				end)
			end
		end
	end
end

function WorldBuilder.Setup(
	onBoatRequested: (Player, string) -> (),
	onGliderRequested: (Player) -> (),
	remotesFolder: Folder,
	onBenchSat: ((Player) -> ())?,
	onCampfireToggled: ((Player) -> ())?
)
	local worldFolder = Workspace:FindFirstChild("SolsticeWorld")
	if worldFolder then
		upgradeSnowMaterials(worldFolder)
		snapPropsToTerrain(worldFolder)
		xpcall(function()
			AssetLoader.LoadAndPlace(worldFolder)
		end, warn)
		setupSignpostGuis(worldFolder)
		setupBenchPrompts(worldFolder, remotesFolder, onBenchSat)
	end

	local fxFolder = Workspace:FindFirstChild("SolsticeDynamicFX")
	if not fxFolder then
		fxFolder = Instance.new("Folder")
		fxFolder.Name = "SolsticeDynamicFX"
		fxFolder.Parent = Workspace
	end

	createWaterfallAndShoreFX(fxFolder)
	createHotSpringSteam(fxFolder)
	createFireflies(fxFolder)
	setupCampfires(worldFolder, fxFolder, onCampfireToggled)

	for _, dock in ipairs(WorldLayout.BoatDocks) do
		local anchor = makeAnchor(fxFolder, dock.id .. "_Prompt", dock.promptPos)
		local prompt = makePrompt(anchor, "Launch Kayak", dock.name, 15, Enum.KeyCode.E)
		prompt.Triggered:Connect(function(player: Player)
			onBoatRequested(player, dock.id)
		end)
	end

	local fishingRemote = remotesFolder:WaitForChild("FishingAction") :: RemoteEvent
	for _, spot in ipairs(WorldLayout.FishingSpots) do
		local anchor = makeAnchor(fxFolder, spot.id .. "_Prompt", spot.position)
		local prompt = makePrompt(anchor, "Cast Fishing Line", spot.name, spot.promptRadius or 11, Enum.KeyCode.E)
		prompt.Triggered:Connect(function(player: Player)
			fishingRemote:FireClient(player, {
				action = "PromptCast",
				spotId = spot.id,
				biome = spot.biome,
				waterTarget = spot.waterTarget,
			})
		end)
	end

	local gliderAnchor = makeAnchor(fxFolder, "SummitGlider_Prompt", WorldLayout.GliderPad.position)
	local gliderPrompt = makePrompt(gliderAnchor, "Launch Hang-Glider", WorldLayout.GliderPad.name, 15, Enum.KeyCode.G)
	gliderPrompt.Triggered:Connect(function(player: Player)
		onGliderRequested(player)
	end)

	local progressionRemote = remotesFolder:WaitForChild("ProgressionAction") :: RemoteEvent
	local cabinAnchor = makeAnchor(fxFolder, "PineCampCabinDoor_Prompt", Vector3.new(91.0, 18.2, 124.0))
	local cabinPrompt = makePrompt(cabinAnchor, "Decorate Cabin", "Whispering Pine Cabin", 12, Enum.KeyCode.E)
	cabinPrompt.Triggered:Connect(function(player: Player)
		progressionRemote:FireClient(player, { ok = true, action = "OpenCabinDecor" })
	end)

	local lighthouseBeacon = if worldFolder then worldFolder:FindFirstChild("LighthouseBeaconPivot", true) else nil
	if lighthouseBeacon and lighthouseBeacon:IsA("BasePart") then
		RunService.Heartbeat:Connect(function(dt: number)
			lighthouseBeacon.CFrame = lighthouseBeacon.CFrame * CFrame.Angles(0, dt * 0.42, 0)
		end)
	end

	local lanternLights: { PointLight } = {}
	if worldFolder then
		for _, inst in ipairs(worldFolder:GetDescendants()) do
			if inst:IsA("PointLight") and inst.Name == "LanternGlow" then
				table.insert(lanternLights, inst)
			end
		end
	end
	for _, pl in ipairs(lanternLights) do
		pl.Brightness = 2.4
		pl.Range = 30
	end
end

return WorldBuilder
