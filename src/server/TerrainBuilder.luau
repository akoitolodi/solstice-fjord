--!strict
-- TerrainBuilder.luau
-- Sculpts the 1024x1024 Coastal-to-Alpine Fjord via safe ReadVoxels-aligned chunked WriteVoxels
-- plus a 360-degree 512-stud-tiled Endless Horizon Ocean extending to +-2048 (no >2048 FillBlock crash).

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local TerrainMath = require(Modules:WaitForChild("TerrainMath"))

local TerrainBuilder = {}

local WORLD_HALF = 512
local CHUNK_SIZE = 64
local VOXEL = 4

local function configurePalette(terrain: Terrain)
	pcall(function()
		terrain.Decoration = true
		terrain.GrassLength = 0.78
		terrain.WaterColor = Color3.fromRGB(24, 92, 110)
		terrain.WaterReflectance = 0.90
		terrain.WaterTransparency = 0.24
		terrain.WaterWaveSize = 0.30
		terrain.WaterWaveSpeed = 11

		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(92, 114, 68))
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(74, 96, 58))
		terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(116, 96, 74))
		terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(92, 76, 56))
		terrain:SetMaterialColor(Enum.Material.Pebble, Color3.fromRGB(152, 140, 122))
		terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(214, 194, 162))
		terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(110, 112, 116))
		terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(84, 88, 96))
		terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(54, 58, 66))
		terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(238, 238, 234))
		terrain:SetMaterialColor(Enum.Material.Glacier, Color3.fromRGB(196, 224, 236))
	end)
end

local function buildChunk(terrain: Terrain, x0: number, z0: number)
	local nx = CHUNK_SIZE / VOXEL -- 16
	local nz = CHUNK_SIZE / VOXEL -- 16

	local minH = math.huge
	local maxSurf = -math.huge
	local hGrid: { { number } } = {}
	for ix = 0, nx + 1 do
		hGrid[ix] = {}
		local wx = x0 + (ix - 0.5) * VOXEL
		for iz = 0, nz + 1 do
			local wz = z0 + (iz - 0.5) * VOXEL
			local h = TerrainMath.heightAt(wx, wz)
			hGrid[ix][iz] = h
			if ix >= 1 and ix <= nx and iz >= 1 and iz <= nz then
				local wy = TerrainMath.waterSurfaceAt(wx, wz)
				if h < minH then
					minH = h
				end
				local top = h
				if wy and wy > top then
					top = wy
				end
				if top > maxSurf then
					maxSurf = top
				end
			end
		end
	end

	local y0 = math.floor((minH - 12) / VOXEL) * VOXEL
	local y1 = math.ceil((maxSurf + 8) / VOXEL) * VOXEL
	if y1 <= y0 then
		y1 = y0 + VOXEL * 2
	end

	local rawRegion = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x0 + CHUNK_SIZE, y1, z0 + CHUNK_SIZE))
	local region = rawRegion:ExpandToGrid(VOXEL)
	local mats, occs = terrain:ReadVoxels(region, VOXEL)
	local size = mats.Size
	local origin = region.CFrame.Position - region.Size * 0.5

	for ix = 1, size.X do
		local wx = origin.X + (ix - 0.5) * VOXEL
		local gx = math.clamp(ix, 1, nx)
		mats[ix] = mats[ix] or {}
		occs[ix] = occs[ix] or {}
		for iz = 1, size.Z do
			local wz = origin.Z + (iz - 0.5) * VOXEL
			local gz = math.clamp(iz, 1, nz)
			local surfY = hGrid[gx][gz]
			local hx = (hGrid[gx + 1][gz] - hGrid[gx - 1][gz]) / (2 * VOXEL)
			local hz = (hGrid[gx][gz + 1] - hGrid[gx][gz - 1]) / (2 * VOXEL)
			local slope = math.sqrt(hx * hx + hz * hz)
			local waterY = TerrainMath.waterSurfaceAt(wx, wz)
			local surfMat = TerrainMath.surfaceMaterialAt(wx, surfY, wz, slope)

			for iy = 1, size.Y do
				local cellBottom = origin.Y + (iy - 1) * VOXEL
				local cellTop = cellBottom + VOXEL
				mats[ix][iy] = mats[ix][iy] or {}
				occs[ix][iy] = occs[ix][iy] or {}

				local solidOcc = math.clamp((surfY - cellBottom) / VOXEL, 0, 1)
				local waterOcc = if waterY ~= nil then math.clamp((waterY - cellBottom) / VOXEL, 0, 1) else 0

				if solidOcc >= 0.999 then
					occs[ix][iy][iz] = 1
					mats[ix][iy][iz] = if cellTop < surfY - 8 then Enum.Material.Rock else surfMat
				elseif solidOcc > 0.001 then
					if waterY ~= nil and surfY < waterY - 0.6 and waterOcc > solidOcc and solidOcc < 0.5 then
						occs[ix][iy][iz] = waterOcc
						mats[ix][iy][iz] = Enum.Material.Water
					else
						occs[ix][iy][iz] = solidOcc
						mats[ix][iy][iz] = surfMat
					end
				elseif waterOcc > 0.001 then
					occs[ix][iy][iz] = waterOcc
					mats[ix][iy][iz] = Enum.Material.Water
				else
					occs[ix][iy][iz] = 0
					mats[ix][iy][iz] = Enum.Material.Air
				end
			end
		end
	end

	terrain:WriteVoxels(region, VOXEL, mats, occs)
end

local function buildEndlessHorizonOcean(terrain: Terrain)
	-- Safe 512x512 tiled ocean covering 360 degrees outside [-512, 512] out to [-2048, 2048].
	-- Strictly keeps every FillBlock axis <= 512 studs (well under Roblox's 2048 FillBlock cap).
	local coords = { -1792, -1280, -768, -256, 256, 768, 1280, 1792 }
	local tileCount = 0
	for _, cx in ipairs(coords) do
		for _, cz in ipairs(coords) do
			local insideCore = (math.abs(cx) < 512 and math.abs(cz) < 512)
			if not insideCore then
				terrain:FillBlock(CFrame.new(cx, -12, cz), Vector3.new(512, 24, 512), Enum.Material.Water)
				terrain:FillBlock(CFrame.new(cx, -28, cz), Vector3.new(512, 8, 512), Enum.Material.Sand)
				tileCount += 1
				if tileCount % 8 == 0 then
					task.wait()
				end
			end
		end
	end
end

function TerrainBuilder.Build()
	local terrain = Workspace.Terrain
	if terrain:GetAttribute("SolsticeSculpted") then
		configurePalette(terrain)
		Workspace:SetAttribute("WorldReady", true)
		return
	end

	configurePalette(terrain)

	local count = 0
	for x0 = -WORLD_HALF, WORLD_HALF - CHUNK_SIZE, CHUNK_SIZE do
		for z0 = -WORLD_HALF, WORLD_HALF - CHUNK_SIZE, CHUNK_SIZE do
			buildChunk(terrain, x0, z0)
			count += 1
			if count % 4 == 0 then
				task.wait()
			end
		end
	end

	buildEndlessHorizonOcean(terrain)
	terrain:SetAttribute("SolsticeSculpted", true)
	Workspace:SetAttribute("WorldReady", true)
end

return TerrainBuilder
