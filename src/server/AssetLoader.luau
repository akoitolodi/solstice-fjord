--!strict
-- AssetLoader.luau
-- Server-side Creator Store model loader for Solstice Fjord (Part 1):
-- Loads each non-blank AssetCatalog ID once via InsertService:LoadAsset inside pcall,
-- strips all scripts/sounds/hazards strictly, normalizes base pivot/scale/collision,
-- enforces the 1,500 added-part runtime budget, places Hero Props safely, and prints [SF-ASSET] lines.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local AssetCatalog = require(Modules:WaitForChild("AssetCatalog"))

local AssetLoader = {}

local assetLogLines: { string } = {}

local function logAsset(line: string)
	print(line)
	table.insert(assetLogLines, line)
end

type TemplateInfo = {
	slot: string,
	model: Model,
	partCount: number,
	lightCount: number,
	hasTexturedCanopy: boolean,
}

local ALLOWED_CLASSES: { [string]: boolean } = {
	Model = true,
	Folder = true,
	Part = true,
	MeshPart = true,
	WedgePart = true,
	CornerWedgePart = true,
	TrussPart = true,
	UnionOperation = true,
	IntersectOperation = true,
	SpecialMesh = true,
	SurfaceAppearance = true,
	Decal = true,
	Texture = true,
	Attachment = true,
}

local function formatRemoved(counts: { [string]: number }): string
	local parts: { string } = {}
	for cls, cnt in pairs(counts) do
		table.insert(parts, string.format("%s(%d)", cls, cnt))
	end
	if #parts == 0 then
		return "none"
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

local function isLightClass(cls: string): boolean
	return cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight"
end

local function sanitizeModel(root: Model, slotName: string, slotDef: AssetCatalog.AssetSlotDef): (number, number, string)
	local removedCounts: { [string]: number } = {}
	local keptLights = 0
	local isHero = (slotName == "TreeHouse_A" or slotName == "ChristmasTree_A")

	for _, inst in ipairs(root:GetDescendants()) do
		if inst.Parent then
			local cls = inst.ClassName
			if isLightClass(cls) then
				if slotDef.maxLights > 0 and keptLights < slotDef.maxLights then
					keptLights += 1
					local lightAny = inst :: any
					lightAny.Name = "LanternGlow"
					lightAny.Color = Color3.fromRGB(255, 192, 110)
					lightAny.Enabled = true
					pcall(function()
						lightAny.Shadows = false
					end)
					pcall(function()
						lightAny.Range = math.min(tonumber(lightAny.Range) or slotDef.maxLightRange, slotDef.maxLightRange)
						lightAny.Brightness = math.min(tonumber(lightAny.Brightness) or slotDef.maxLightBrightness, slotDef.maxLightBrightness)
					end)
				else
					removedCounts[cls] = (removedCounts[cls] or 0) + 1
					inst:Destroy()
				end
			elseif cls == "ParticleEmitter" then
				if isHero then
					removedCounts[cls] = (removedCounts[cls] or 0) + 1
					inst:Destroy()
				end
			elseif not ALLOWED_CLASSES[cls] then
				removedCounts[cls] = (removedCounts[cls] or 0) + 1
				inst:Destroy()
			end
		end
	end

	local partCount = 0
	for _, inst in ipairs(root:GetDescendants()) do
		if inst:IsA("BasePart") then
			partCount += 1
		end
	end
	return partCount, keptLights, formatRemoved(removedCounts)
end

local function computeModelWorldAABB(model: Model): (Vector3, Vector3, boolean)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local found = false

	local function includePart(inst: BasePart)
		found = true
		local cf = inst.CFrame
		local hs = inst.Size * 0.5
		local ex = math.abs(cf.XVector.X) * hs.X + math.abs(cf.YVector.X) * hs.Y + math.abs(cf.ZVector.X) * hs.Z
		local ey = math.abs(cf.XVector.Y) * hs.X + math.abs(cf.YVector.Y) * hs.Y + math.abs(cf.ZVector.Y) * hs.Z
		local ez = math.abs(cf.XVector.Z) * hs.X + math.abs(cf.YVector.Z) * hs.Y + math.abs(cf.ZVector.Z) * hs.Z
		local p = cf.Position
		if p.X - ex < minX then minX = p.X - ex end
		if p.Y - ey < minY then minY = p.Y - ey end
		if p.Z - ez < minZ then minZ = p.Z - ez end
		if p.X + ex > maxX then maxX = p.X + ex end
		if p.Y + ey > maxY then maxY = p.Y + ey end
		if p.Z + ez > maxZ then maxZ = p.Z + ez end
	end

	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("BasePart") and inst.Transparency < 0.99 then
			includePart(inst)
		end
	end
	if not found then
		for _, inst in ipairs(model:GetDescendants()) do
			if inst:IsA("BasePart") then
				includePart(inst)
			end
		end
	end
	if not found then
		return Vector3.zero, Vector3.zero, false
	end
	return Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ), true
end

local function ensureTreeUpright(model: Model): (boolean, Vector3)
	local trunkSum = Vector3.zero
	local trunkWeight = 0
	local canopySum = Vector3.zero
	local canopyWeight = 0

	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("BasePart") and inst.Transparency < 0.99 then
			local lowerName = string.lower(inst.Name)
			local w = math.max(0.1, inst.Size.X * inst.Size.Y * inst.Size.Z)
			local isCanopy = string.find(lowerName, "leaf") ~= nil
				or string.find(lowerName, "leaves") ~= nil
				or string.find(lowerName, "foliage") ~= nil
				or string.find(lowerName, "canopy") ~= nil
				or string.find(lowerName, "blossom") ~= nil
				or string.find(lowerName, "crown") ~= nil
				or string.find(lowerName, "bough") ~= nil
				or string.find(lowerName, "bush") ~= nil
				or inst.Material == Enum.Material.LeafyGrass
				or (inst.Color.G > inst.Color.R * 1.08 and inst.Color.G > inst.Color.B * 1.08)

			if isCanopy then
				canopySum += inst.Position * w
				canopyWeight += w
			else
				local isTrunk = string.find(lowerName, "trunk") ~= nil
					or string.find(lowerName, "bark") ~= nil
					or string.find(lowerName, "wood") ~= nil
					or string.find(lowerName, "branch") ~= nil
					or string.find(lowerName, "stem") ~= nil
					or string.find(lowerName, "log") ~= nil
					or string.find(lowerName, "root") ~= nil
					or inst.Material == Enum.Material.Wood
					or inst.Material == Enum.Material.WoodPlanks
					or (inst.Color.R > inst.Color.G * 1.05 and inst.Color.G > inst.Color.B * 1.05)
				if isTrunk then
					trunkSum += inst.Position * w
					trunkWeight += w
				end
			end
		end
	end

	if trunkWeight <= 0 or canopyWeight <= 0 then
		return false, Vector3.yAxis
	end

	local trunkCenter = trunkSum / trunkWeight
	local canopyCenter = canopySum / canopyWeight
	local diff = canopyCenter - trunkCenter
	if diff.Magnitude < 1.0 then
		return false, Vector3.yAxis
	end

	local upDir = diff.Unit
	if upDir.Y >= 0.55 then
		return false, upDir
	end

	local rotCF: CFrame
	if upDir:Dot(Vector3.new(1, 0, 0)) >= 0.78 then
		rotCF = CFrame.Angles(0, 0, math.pi * 0.5)
	elseif upDir:Dot(Vector3.new(-1, 0, 0)) >= 0.78 then
		rotCF = CFrame.Angles(0, 0, -math.pi * 0.5)
	elseif upDir:Dot(Vector3.new(0, 0, 1)) >= 0.78 then
		rotCF = CFrame.Angles(-math.pi * 0.5, 0, 0)
	elseif upDir:Dot(Vector3.new(0, 0, -1)) >= 0.78 then
		rotCF = CFrame.Angles(math.pi * 0.5, 0, 0)
	elseif upDir:Dot(Vector3.new(0, -1, 0)) >= 0.78 then
		rotCF = CFrame.Angles(math.pi, 0, 0)
	else
		local axis = upDir:Cross(Vector3.yAxis)
		if axis.Magnitude > 1e-4 then
			rotCF = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(upDir.Y, -1, 1)))
		else
			rotCF = CFrame.Angles(math.pi, 0, 0)
		end
	end

	local origin = (trunkCenter + canopyCenter) * 0.5
	local transform = CFrame.new(origin) * rotCF * CFrame.new(-origin)
	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("BasePart") then
			inst.CFrame = transform * inst.CFrame
		end
	end
	return true, upDir
end

local function configureNormalizedParts(
	model: Model,
	slotName: string,
	slotDef: AssetCatalog.AssetSlotDef
): (number, boolean, Vector3, Vector3, boolean)
	model.PrimaryPart = nil

	local uprightFixed = false
	local rawUp = Vector3.yAxis
	if slotDef.category == "Tree" then
		uprightFixed, rawUp = ensureTreeUpright(model)
	end

	local rawMin, rawMax, okBB = computeModelWorldAABB(model)
	if not okBB then
		return 0, false, Vector3.zero, rawUp, uprightFixed
	end

	local rawSize = rawMax - rawMin
	model.WorldPivot = CFrame.new((rawMin.X + rawMax.X) * 0.5, rawMin.Y, (rawMin.Z + rawMax.Z) * 0.5)

	local targetH = (slotDef.minHeight + slotDef.maxHeight) * 0.5
	local factor = math.clamp(targetH / math.max(0.5, rawSize.Y), 0.02, 40.0)
	pcall(function()
		model:ScaleTo(factor)
	end)

	local normMin, normMax = computeModelWorldAABB(model)
	local normSize = normMax - normMin
	local bottomY = normMin.Y

	local partCount = 0
	local hasTexturedCanopy = false
	local baseXSum = 0
	local baseZSum = 0
	local baseW = 0

	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("BasePart") then
			partCount += 1
			inst.Anchored = true
			inst.CastShadow = slotDef.castShadow
			if slotDef.collision == "None" then
				inst.CanCollide = false
				inst.CanTouch = false
				inst.CanQuery = false
			elseif slotDef.collision == "Solid" then
				inst.CanCollide = true
			elseif slotDef.collision == "TrunkOnly" then
				local lowerName = string.lower(inst.Name)
				local looksLikeCanopyName = string.find(lowerName, "leaf") ~= nil
					or string.find(lowerName, "leaves") ~= nil
					or string.find(lowerName, "foliage") ~= nil
					or string.find(lowerName, "canopy") ~= nil
					or string.find(lowerName, "blossom") ~= nil
					or string.find(lowerName, "crown") ~= nil
					or string.find(lowerName, "bough") ~= nil
				local relY = (inst.Position.Y - bottomY) / math.max(0.5, normSize.Y)
				if looksLikeCanopyName or relY >= 0.44 then
					inst.CastShadow = false
					inst.CanCollide = false
					inst.CanTouch = false
					inst.CanQuery = false
					inst:SetAttribute("SolsticePartRole", "Canopy")
					if inst:FindFirstChildOfClass("SurfaceAppearance") ~= nil then
						hasTexturedCanopy = true
					elseif inst:IsA("MeshPart") and inst.TextureID ~= "" then
						hasTexturedCanopy = true
					else
						local sm = inst:FindFirstChildOfClass("SpecialMesh")
						if sm and sm.TextureId ~= "" then
							hasTexturedCanopy = true
						end
					end
				else
					inst.CanCollide = true
					inst:SetAttribute("SolsticePartRole", "Trunk")
					if relY < 0.25 then
						local w = math.max(0.1, inst.Size.X * inst.Size.Y * inst.Size.Z)
						baseXSum += inst.Position.X * w
						baseZSum += inst.Position.Z * w
						baseW += w
					end
				end
			end
		end
	end

	local pivX = if baseW > 0 then baseXSum / baseW else (normMin.X + normMax.X) * 0.5
	local pivZ = if baseW > 0 then baseZSum / baseW else (normMin.Z + normMax.Z) * 0.5
	model.WorldPivot = CFrame.new(pivX, bottomY, pivZ)

	return partCount, hasTexturedCanopy, normSize, rawUp, uprightFixed
end

local function loadSlotTemplate(slotName: string, slotDef: AssetCatalog.AssetSlotDef): TemplateInfo?
	if slotDef.id <= 0 then
		logAsset(string.format("[SF-ASSET] FALLBACK | %s | 0 | blank slot (using procedural fallback) | 0 parts", slotName))
		return nil
	end

	local ok, containerOrErr = pcall(function()
		return InsertService:LoadAsset(slotDef.id)
	end)
	if not ok or not containerOrErr or typeof(containerOrErr) ~= "Instance" then
		logAsset(string.format("[SF-ASSET] FAIL | %s | %d | %s | 0 parts", slotName, slotDef.id, tostring(containerOrErr)))
		return nil
	end

	local container = containerOrErr :: Instance
	local model = Instance.new("Model")
	model.Name = "AssetTemplate_" .. slotName

	local children = container:GetChildren()
	if #children == 1 and children[1]:IsA("Model") then
		for _, ch in ipairs(children[1]:GetChildren()) do
			ch.Parent = model
		end
	else
		for _, ch in ipairs(children) do
			ch.Parent = model
		end
	end
	container:Destroy()

	local sanCount, keptLights, removedStr = sanitizeModel(model, slotName, slotDef)
	if sanCount == 0 then
		model:Destroy()
		logAsset(string.format("[SF-ASSET] FAIL | %s | %d | 0 parts after sanitize (removed=%s) | 0 parts", slotName, slotDef.id, removedStr))
		return nil
	end

	local normCount, texturedCanopy, normSize, rawUp, uprightFixed = configureNormalizedParts(model, slotName, slotDef)
	logAsset(
		string.format(
			"[SF-ASSET] OK | %s | %d | size=%.0fx%.0fx%.0f up=%.2f,%.2f,%.2f fix=%s | removed=%s texturedCanopy=%s | %d parts",
			slotName,
			slotDef.id,
			normSize.X,
			normSize.Y,
			normSize.Z,
			rawUp.X,
			rawUp.Y,
			rawUp.Z,
			if uprightFixed then "yes" else "no",
			removedStr,
			tostring(texturedCanopy),
			normCount
		)
	)

	return {
		slot = slotName,
		model = model,
		partCount = normCount,
		lightCount = keptLights,
		hasTexturedCanopy = texturedCanopy,
	}
end

local function getExistingTreeCenterAndGroup(treeModel: Model): (Vector3?, string?, number)
	local trunk = treeModel:FindFirstChild("Trunk")
	local pos: Vector3? = if trunk and trunk:IsA("BasePart") then trunk.Position else nil
	if not pos then
		local bp = treeModel:FindFirstChildWhichIsA("BasePart")
		pos = if bp then bp.Position else nil
	end
	local group = "Deciduous"
	local approxH = 12
	for _, d in ipairs(treeModel:GetChildren()) do
		if d:IsA("BasePart") then
			if string.find(d.Name, "^SpringLeaf_") then
				group = "SpringZone"
				break
			elseif string.find(d.Name, "^AutumnLeaf_") then
				group = "AutumnZone"
				break
			elseif string.find(d.Name, "^EvergreenBough_") then
				group = "Evergreen"
				break
			end
		end
	end
	if trunk and trunk:IsA("BasePart") then
		approxH = trunk.Size.Y
	end
	return pos, group, approxH
end

function AssetLoader.LoadAndPlace(worldFolder: Instance)
	table.clear(assetLogLines)
	local templates: { [string]: TemplateInfo } = {}
	for _, slotName in ipairs(AssetCatalog.SlotOrder) do
		local def = AssetCatalog.Slots[slotName]
		if def then
			local info = loadSlotTemplate(slotName, def)
			if info then
				templates[slotName] = info
			end
		end
	end

	local loadedFolder = worldFolder:FindFirstChild("LoadedAssets") :: Folder?
	if not loadedFolder then
		loadedFolder = Instance.new("Folder")
		loadedFolder.Name = "LoadedAssets"
		loadedFolder.Parent = worldFolder
	end
	local winterFolder = worldFolder:FindFirstChild("WinterHeroProps") :: Folder?
	if not winterFolder then
		winterFolder = Instance.new("Folder")
		winterFolder.Name = "WinterHeroProps"
		winterFolder.Parent = worldFolder
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { Workspace.Terrain }
	rayParams.IgnoreWater = false

	local addedParts = 0
	local rng = Random.new(20261208)

	local function placeClone(
		tpl: TemplateInfo,
		parent: Instance,
		instName: string,
		pos: Vector3,
		scaleMul: number,
		yawRad: number,
		tiltX: number,
		tiltZ: number,
		embedDepth: number,
		rejectWater: boolean,
		foliageGroup: string?,
		cherryTint: boolean?
	): (Model?, boolean)
		if addedParts + tpl.partCount > AssetCatalog.MAX_ADDED_PARTS then
			return nil, false
		end
		local res = Workspace:Raycast(Vector3.new(pos.X, 340, pos.Z), Vector3.new(0, -420, 0), rayParams)
		if not res then
			return nil, false
		end
		if rejectWater and (res.Material == Enum.Material.Water or res.Position.Y < 1.5) then
			return nil, false
		end

		local clone = tpl.model:Clone()
		clone.Name = instName
		clone.PrimaryPart = nil
		pcall(function()
			clone:ScaleTo(math.clamp(clone:GetScale() * scaleMul, 0.02, 40.0))
		end)
		clone:PivotTo(CFrame.new(res.Position.X, res.Position.Y - embedDepth, res.Position.Z) * CFrame.Angles(tiltX, yawRad, tiltZ))

		local cIdx = 0
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				if foliageGroup and d:GetAttribute("SolsticePartRole") == "Canopy" then
					cIdx += 1
					d:SetAttribute("SolsticeFoliageGroup", foliageGroup)
					if cherryTint then
						d.Color = if cIdx % 2 == 0 then Color3.fromRGB(236, 152, 186) else Color3.fromRGB(246, 186, 208)
						local sm = d:FindFirstChildOfClass("SpecialMesh")
						if sm then
							sm.VertexColor = Vector3.new(1, 0.72, 0.84)
						end
					end
				end
			end
		end

		clone.Parent = parent
		addedParts += tpl.partCount
		return clone, true
	end

	-- 1. Place Hero Props FIRST (1 TreeHouse + 2 Winter-only ChristmasTrees)
	local thTpl = templates.TreeHouse_A
	if thTpl then
		local thClone, okPlace = placeClone(
			thTpl,
			loadedFolder,
			"PineCampTreeHouse",
			Vector3.new(64.0, 16.0, 130.0),
			1.0,
			math.rad(-25),
			0,
			0,
			0.8,
			true,
			nil,
			false
		)
		if okPlace and thClone then
			logAsset(string.format("[SF-ASSET] HERO | TreeHouse_A | count=1 | parts=%d | lights=%d", thTpl.partCount, thTpl.lightCount))
		else
			logAsset("[SF-ASSET] HERO | TreeHouse_A | skipped (budget/raycast)")
		end
	end

	local ctTpl = templates.ChristmasTree_A
	if ctTpl then
		local winterSpots = {
			{ name = "ChristmasTree_Campfire", pos = Vector3.new(86.5, 16.0, 110.5), yaw = math.rad(15) },
			{ name = "ChristmasTree_Cabin", pos = Vector3.new(89.5, 16.0, 129.8), yaw = math.rad(-28) },
		}
		local placedHeroTrees = 0
		for _, spot in ipairs(winterSpots) do
			local cClone, okPlace = placeClone(ctTpl, winterFolder, spot.name, spot.pos, 1.0, spot.yaw, 0, 0, 0.4, true, nil, false)
			if okPlace and cClone then
				placedHeroTrees += 1
				for _, d in ipairs(cClone:GetDescendants()) do
					if d:IsA("BasePart") then
						d:SetAttribute("OrigTransparency", d.Transparency)
						d:SetAttribute("OrigCanCollide", d.CanCollide)
						d.Transparency = 1
						d.CanCollide = false
					elseif isLightClass(d.ClassName) then
						local lAny = d :: any
						d:SetAttribute("OrigBrightness", tonumber(lAny.Brightness) or 1.0)
						lAny.Enabled = false
						lAny.Brightness = 0
					end
				end
			end
		end
		logAsset(string.format("[SF-ASSET] HERO | ChristmasTree_A | count=%d | parts=%d | lights=%d", placedHeroTrees, ctTpl.partCount * placedHeroTrees, ctTpl.lightCount * placedHeroTrees))
	end

	-- 2. Replace matching procedural Nature trees evenly across 6 geographic zones
	local ZONE_ANCHORS: { Vector3 } = {
		Vector3.new(-110, 0, 112),
		Vector3.new(0, 0, 30),
		Vector3.new(82, 0, 114),
		Vector3.new(148, 0, 12),
		Vector3.new(-38, 0, -148),
		Vector3.new(80, 0, -230),
	}

	local function getModelXZ(m: Model): Vector3?
		local trunk = m:FindFirstChild("Trunk")
		if trunk and trunk:IsA("BasePart") then
			return trunk.Position
		end
		local bp = m:FindFirstChildWhichIsA("BasePart")
		if bp then
			return bp.Position
		end
		return nil
	end

	local function interleaveNatureByZone(models: { Model }): { Model }
		local buckets: { { { model: Model, distSq: number } } } = {}
		for zIdx = 1, #ZONE_ANCHORS do
			buckets[zIdx] = {}
		end
		for _, m in ipairs(models) do
			local pos = getModelXZ(m)
			if pos then
				local bestZone = 1
				local bestDistSq = math.huge
				for zIdx, anchor in ipairs(ZONE_ANCHORS) do
					local dx = pos.X - anchor.X
					local dz = pos.Z - anchor.Z
					local d2 = dx * dx + dz * dz
					if d2 < bestDistSq then
						bestDistSq = d2
						bestZone = zIdx
					end
				end
				table.insert(buckets[bestZone], { model = m, distSq = bestDistSq })
			end
		end
		for zIdx = 1, #buckets do
			table.sort(buckets[zIdx], function(a, b)
				return a.distSq < b.distSq
			end)
		end
		local ordered: { Model } = {}
		local cursor = 1
		local remaining = true
		while remaining do
			remaining = false
			for zIdx = 1, #buckets do
				local item = buckets[zIdx][cursor]
				if item then
					table.insert(ordered, item.model)
					remaining = true
				end
			end
			cursor += 1
		end
		return ordered
	end

	local replacedBroadleaf = 0
	local replacedPine = 0
	local replacedDetails = 0
	local nature = worldFolder:FindFirstChild("Nature")
	if nature then
		local deciduousRaw: { Model } = {}
		local pineRaw: { Model } = {}
		local boulderRaw: { Model } = {}
		for _, ch in ipairs(nature:GetChildren()) do
			if ch:IsA("Model") then
				local cname = ch.Name
				if string.find(cname, "^FjordDeciduous_") then
					table.insert(deciduousRaw, ch)
				elseif string.find(cname, "^FjordPine_") then
					table.insert(pineRaw, ch)
				elseif string.find(cname, "^FjordBoulder_") then
					table.insert(boulderRaw, ch)
				end
			end
		end

		local deciduousList = interleaveNatureByZone(deciduousRaw)
		local pineList = interleaveNatureByZone(pineRaw)

		local broadleafCap = addedParts + 2300
		local stepCount = 0
		for _, ch in ipairs(deciduousList) do
			if addedParts >= broadleafCap or addedParts >= AssetCatalog.MAX_ADDED_PARTS then
				break
			end
			local pos, grp = getExistingTreeCenterAndGroup(ch)
			if pos then
				local tpl: TemplateInfo? = nil
				local slotDef = AssetCatalog.Slots.BroadleafTree_A
				local tintPink = false
				if grp == "SpringZone" then
					if templates.CherryTree_A then
						tpl = templates.CherryTree_A
						slotDef = AssetCatalog.Slots.CherryTree_A
					elseif templates.BroadleafTree_A and not templates.BroadleafTree_A.hasTexturedCanopy then
						tpl = templates.BroadleafTree_A
						slotDef = AssetCatalog.Slots.BroadleafTree_A
						tintPink = true
					end
				else
					tpl = templates.BroadleafTree_A
					slotDef = AssetCatalog.Slots.BroadleafTree_A
				end
				if tpl then
					local sMul = rng:NextNumber(0.80, 1.20)
					local yaw = rng:NextNumber(0, math.pi * 2)
					local tiltX = math.rad(rng:NextNumber(-4, 4))
					local tiltZ = math.rad(rng:NextNumber(-4, 4))
					local placed, ok = placeClone(tpl, loadedFolder, "Loaded_" .. ch.Name, pos, sMul, yaw, tiltX, tiltZ, slotDef.embedDepth, true, grp, tintPink)
					if ok and placed then
						ch:Destroy()
						replacedBroadleaf += 1
					end
				end
			end
			stepCount += 1
			if stepCount % 24 == 0 then
				task.wait()
			end
		end

		for _, ch in ipairs(pineList) do
			if addedParts >= AssetCatalog.MAX_ADDED_PARTS then
				break
			end
			local pos, _, approxH = getExistingTreeCenterAndGroup(ch)
			local tpl = if pos and pos.Y >= 72 and templates.PineTree_B then templates.PineTree_B else templates.PineTree_A
			local slotDef = if pos and pos.Y >= 72 and templates.PineTree_B then AssetCatalog.Slots.PineTree_B else AssetCatalog.Slots.PineTree_A
			if pos and tpl then
				local scaleMul = math.clamp((approxH / 16.5) * rng:NextNumber(0.82, 1.18), 0.72, 1.32)
				local yaw = rng:NextNumber(0, math.pi * 2)
				local tiltX = math.rad(rng:NextNumber(-3, 3))
				local tiltZ = math.rad(rng:NextNumber(-3, 3))
				local placed, ok = placeClone(tpl, loadedFolder, "Loaded_" .. ch.Name, pos, scaleMul, yaw, tiltX, tiltZ, slotDef.embedDepth, true, "Evergreen", false)
				if ok and placed then
					ch:Destroy()
					replacedPine += 1
				end
			end
			stepCount += 1
			if stepCount % 24 == 0 then
				task.wait()
			end
		end

		for idx, ch in ipairs(boulderRaw) do
			if addedParts >= AssetCatalog.MAX_ADDED_PARTS then
				break
			end
			local bp = ch:FindFirstChildWhichIsA("BasePart")
			local tpl = if templates.Rock_B and idx % 3 == 0 then templates.Rock_B else templates.Rock_A
			local slotDef = if templates.Rock_B and idx % 3 == 0 then AssetCatalog.Slots.Rock_B else AssetCatalog.Slots.Rock_A
			if bp and tpl then
				local sMul = rng:NextNumber(0.75, 1.25)
				local yaw = rng:NextNumber(0, math.pi * 2)
				local placed, ok = placeClone(tpl, loadedFolder, "Loaded_" .. ch.Name, bp.Position, sMul, yaw, 0, 0, slotDef.embedDepth, false, nil, false)
				if ok and placed then
					ch:Destroy()
				end
			end
		end
	end

	-- 3. Replace matching WorldDetails when any ground prop slots are filled
	local details = worldFolder:FindFirstChild("WorldDetails")
	if details then
		for i, ch in ipairs(details:GetChildren()) do
			if addedParts >= AssetCatalog.MAX_ADDED_PARTS then
				break
			end
			if ch:IsA("Model") then
				local bp = ch:FindFirstChildWhichIsA("BasePart")
				if bp then
					local cname = ch.Name
					local tpl: TemplateInfo? = nil
					local def: AssetCatalog.AssetSlotDef? = nil
					local rejectWater = true
					if string.find(cname, "^FlowerPatch_") then
						local pool: { TemplateInfo } = {}
						if templates.Flower_A then table.insert(pool, templates.Flower_A) end
						if templates.Flower_B then table.insert(pool, templates.Flower_B) end
						if templates.Flower_C then table.insert(pool, templates.Flower_C) end
						if #pool > 0 then
							tpl = pool[((i - 1) % #pool) + 1]
							def = AssetCatalog.Slots[tpl.slot]
						end
					elseif string.find(cname, "^GrassTuft_") and templates.GrassTuft_A then
						tpl = templates.GrassTuft_A
						def = AssetCatalog.Slots.GrassTuft_A
					elseif string.find(cname, "^MushroomCluster_") and templates.Mushroom_A then
						tpl = templates.Mushroom_A
						def = AssetCatalog.Slots.Mushroom_A
					elseif string.find(cname, "^Bush_") and templates.Bush_A then
						tpl = templates.Bush_A
						def = AssetCatalog.Slots.Bush_A
					elseif string.find(cname, "^Driftwood_") and templates.Driftwood_A then
						tpl = templates.Driftwood_A
						def = AssetCatalog.Slots.Driftwood_A
						rejectWater = false
					elseif string.find(cname, "^Shell_") and templates.Shell_A then
						tpl = templates.Shell_A
						def = AssetCatalog.Slots.Shell_A
					elseif string.find(cname, "^MossRock_") and templates.Rock_B then
						tpl = templates.Rock_B
						def = AssetCatalog.Slots.Rock_B
						rejectWater = false
					end
					if tpl and def then
						local placed, ok = placeClone(
							tpl,
							loadedFolder,
							"Loaded_" .. cname,
							bp.Position,
							rng:NextNumber(0.80, 1.20),
							rng:NextNumber(0, math.pi * 2),
							0,
							0,
							def.embedDepth,
							rejectWater,
							nil,
							false
						)
						if ok and placed then
							ch:Destroy()
							replacedDetails += 1
						end
					end
				end
			end
			if i % 30 == 0 then
				task.wait()
			end
		end
	end

	-- Discard cached unplaced templates cleanly
	for _, info in pairs(templates) do
		info.model:Destroy()
	end

	logAsset(
		string.format(
			"[SF-ASSET] SUMMARY | addedParts=%d/%d | replacedBroadleaf=%d | replacedPine=%d | replacedDetails=%d",
			addedParts,
			AssetCatalog.MAX_ADDED_PARTS,
			replacedBroadleaf,
			replacedPine,
			replacedDetails
		)
	)
	Workspace:SetAttribute("SolsticeAssetLog", table.concat(assetLogLines, "\n"))
	Workspace:SetAttribute("AssetsLoaded", true)
end

return AssetLoader
