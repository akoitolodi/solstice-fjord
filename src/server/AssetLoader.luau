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

local function configureNormalizedParts(
	model: Model,
	slotName: string,
	slotDef: AssetCatalog.AssetSlotDef
): (number, boolean)
	local bbCF, bbSize = model:GetBoundingBox()
	local targetH = (slotDef.minHeight + slotDef.maxHeight) * 0.5
	local factor = targetH / math.max(0.5, bbSize.Y)
	pcall(function()
		model:ScaleTo(math.clamp(factor, 0.02, 40.0))
	end)

	bbCF, bbSize = model:GetBoundingBox()
	local bottomY = bbCF.Position.Y - bbSize.Y * 0.5
	model.WorldPivot = CFrame.new(bbCF.Position.X, bottomY, bbCF.Position.Z)

	local partCount = 0
	local hasTexturedCanopy = false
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
				local relY = (inst.Position.Y - bottomY) / math.max(0.5, bbSize.Y)
				if looksLikeCanopyName or relY >= 0.44 then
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
				end
			end
		end
	end
	if partCount > 0 and not model.PrimaryPart then
		local first = model:FindFirstChildWhichIsA("BasePart", true)
		if first then
			model.PrimaryPart = first
		end
	end
	return partCount, hasTexturedCanopy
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

	local normCount, texturedCanopy = configureNormalizedParts(model, slotName, slotDef)
	logAsset(
		string.format(
			"[SF-ASSET] OK | %s | %d | removed=%s texturedCanopy=%s | %d parts",
			slotName,
			slotDef.id,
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
						d.Color = if cIdx % 2 == 0 then Color3.fromRGB(252, 176, 206) else Color3.fromRGB(255, 214, 230)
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

	-- 2. Replace matching procedural Nature trees within budget
	local replacedNature = 0
	local replacedDetails = 0
	local nature = worldFolder:FindFirstChild("Nature")
	if nature then
		local natureList = nature:GetChildren()
		for i, ch in ipairs(natureList) do
			if addedParts >= AssetCatalog.MAX_ADDED_PARTS then
				break
			end
			if ch:IsA("Model") then
				local cname = ch.Name
				if string.find(cname, "^FjordDeciduous_") then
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
							local placed, ok = placeClone(tpl, loadedFolder, "Loaded_" .. cname, pos, sMul, yaw, tiltX, tiltZ, slotDef.embedDepth, true, grp, tintPink)
							if ok and placed then
								ch:Destroy()
								replacedNature += 1
							end
						end
					end
				elseif string.find(cname, "^FjordPine_") then
					local pos, _, approxH = getExistingTreeCenterAndGroup(ch)
					local tpl = if pos and pos.Y >= 72 and templates.PineTree_B then templates.PineTree_B else templates.PineTree_A
					local slotDef = if pos and pos.Y >= 72 and templates.PineTree_B then AssetCatalog.Slots.PineTree_B else AssetCatalog.Slots.PineTree_A
					if pos and tpl then
						local scaleMul = math.clamp((approxH / 13.5) * rng:NextNumber(0.82, 1.18), 0.72, 1.35)
						local yaw = rng:NextNumber(0, math.pi * 2)
						local tiltX = math.rad(rng:NextNumber(-3, 3))
						local tiltZ = math.rad(rng:NextNumber(-3, 3))
						local placed, ok = placeClone(tpl, loadedFolder, "Loaded_" .. cname, pos, scaleMul, yaw, tiltX, tiltZ, slotDef.embedDepth, true, "Evergreen", false)
						if ok and placed then
							ch:Destroy()
							replacedNature += 1
						end
					end
				elseif string.find(cname, "^FjordBoulder_") then
					local bp = ch:FindFirstChildWhichIsA("BasePart")
					local tpl = if templates.Rock_B and i % 3 == 0 then templates.Rock_B else templates.Rock_A
					local slotDef = if templates.Rock_B and i % 3 == 0 then AssetCatalog.Slots.Rock_B else AssetCatalog.Slots.Rock_A
					if bp and tpl then
						local sMul = rng:NextNumber(0.75, 1.25)
						local yaw = rng:NextNumber(0, math.pi * 2)
						local placed, ok = placeClone(tpl, loadedFolder, "Loaded_" .. cname, bp.Position, sMul, yaw, 0, 0, slotDef.embedDepth, false, nil, false)
						if ok and placed then
							ch:Destroy()
							replacedNature += 1
						end
					end
				end
			end
			if i % 24 == 0 then
				task.wait()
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

	logAsset(string.format("[SF-ASSET] SUMMARY | addedParts=%d/%d | replacedNature=%d | replacedDetails=%d", addedParts, AssetCatalog.MAX_ADDED_PARTS, replacedNature, replacedDetails))
	Workspace:SetAttribute("SolsticeAssetLog", table.concat(assetLogLines, "\n"))
	Workspace:SetAttribute("AssetsLoaded", true)
end

return AssetLoader
