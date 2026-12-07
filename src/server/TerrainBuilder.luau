--!strict
-- TerrainBuilder.luau
-- Sculpts the 1024x1024 Coastal-to-Alpine Fjord via chunked Terrain:WriteVoxels + endless sunset ocean apron.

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
		terrain.GrassLength = 0.72
		terrain.WaterColor = Color3.fromRGB(20, 96, 118)
		terrain.WaterReflectance = 0.92
		terrain.WaterTransparency = 0.24
		terrain.WaterWaveSize = 0.26
		terrain.WaterWaveSpeed = 12

		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(64, 112, 62))
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(54, 96, 52))
		terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(112, 92, 68))
		terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(218, 198, 162))
		terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(108, 112, 118))
		terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(82, 88, 98))
		terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(56, 60, 68))
		terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(242, 248, 255))
		terrain:SetMaterialColor(Enum.Material.Glacier, Color3.fromRGB(196, 232, 248))
	end)
end

local function buildChunk(terrain: Terrain, x0: number, z0: number)
	local nx = CHUNK_SIZE / VOXEL -- 16
	local nz = CHUNK_SIZE / VOXEL -- 16

	local hGrid = table.create(nx)
	local wGrid = table.create(nx)
	local minH = math.huge
	local maxSurf = -math.huge

	for ix = 1, nx do
		local hCol = table.create(nz)
		local wCol = table.create(nz)
		local wx = x0 + (ix - 0.5) * VOXEL
		for iz = 1, nz do
			local wz = z0 + (iz - 0.5) * VOXEL
			local h = TerrainMath.heightAt(wx, wz)
			local wy = TerrainMath.waterSurfaceAt(wx, wz)
			hCol[iz] = h
			wCol[iz] = wy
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
		hGrid[ix] = hCol
		wGrid[ix] = wCol
	end

	local y0 = math.floor((minH - 12) / VOXEL) * VOXEL
	local y1 = math.ceil((maxSurf + 8) / VOXEL) * VOXEL
	if y1 <= y0 then
		y1 = y0 + VOXEL * 2
	end
	local ny = math.round((y1 - y0) / VOXEL)

	local mats = table.create(nx)
	local occs = table.create(nx)

	for ix = 1, nx do
		local mX = table.create(ny)
		local oX = table.create(ny)
		local wx = x0 + (ix - 0.5) * VOXEL
		for iy = 1, ny do
			local mY = table.create(nz, Enum.Material.Air)
			local oY = table.create(nz, 0)
			local cellBottom = y0 + (iy - 1) * VOXEL
			local cellTop = cellBottom + VOXEL
			for iz = 1, nz do
				local wz = z0 + (iz - 0.5) * VOXEL
				local surfY = hGrid[ix][iz]
				local waterY = wGrid[ix][iz]

				local solidOcc = math.clamp((surfY - cellBottom) / VOXEL, 0, 1)
				local waterOcc = if waterY ~= nil then math.clamp((waterY - cellBottom) / VOXEL, 0, 1) else 0

				if solidOcc >= 0.999 then
					oY[iz] = 1
					if cellTop < surfY - 8 then
						mY[iz] = Enum.Material.Rock
					else
						mY[iz] = TerrainMath.surfaceMaterialAt(wx, surfY, wz)
					end
				elseif solidOcc > 0.001 then
					if waterY ~= nil and surfY < waterY - 0.6 and waterOcc > solidOcc and solidOcc < 0.5 then
						oY[iz] = waterOcc
						mY[iz] = Enum.Material.Water
					else
						oY[iz] = solidOcc
						mY[iz] = TerrainMath.surfaceMaterialAt(wx, surfY, wz)
					end
				elseif waterOcc > 0.001 then
					oY[iz] = waterOcc
					mY[iz] = Enum.Material.Water
				end
			end
			mX[iy] = mY
			oX[iy] = oY
		end
		mats[ix] = mX
		occs[ix] = oX
	end

	local region = Region3.new(
		Vector3.new(x0, y0, z0),
		Vector3.new(x0 + CHUNK_SIZE, y1, z0 + CHUNK_SIZE)
	)
	terrain:WriteVoxels(region, VOXEL, mats, occs)
end

local function buildEndlessHorizonOcean(terrain: Terrain)
	-- Extend seamless sunset water apron outward to +-1536 around West, South-West, and North-West horizons
	local strips = {
		-- Far Western horizon ocean
		{ cx = -1024, cz = 0, sx = 1024, sz = 3072 },
		-- Southern sunset bay extension
		{ cx = 0, cz = 1024, sx = 1024, sz = 1024 },
		-- South-Eastern bay wing
		{ cx = 1024, cz = 1024, sx = 1024, sz = 1024 },
		-- Northern sunset horizon wing
		{ cx = 0, cz = -1024, sx = 1024, sz = 1024 },
	}
	for _, s in ipairs(strips) do
		terrain:FillBlock(CFrame.new(s.cx, -10, s.cz), Vector3.new(s.sx, 20, s.sz), Enum.Material.Water)
		terrain:FillBlock(CFrame.new(s.cx, -24, s.cz), Vector3.new(s.sx, 8, s.sz), Enum.Material.Sand)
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
			if count % 8 == 0 then
				task.wait()
			end
		end
	end

	buildEndlessHorizonOcean(terrain)
	terrain:SetAttribute("SolsticeSculpted", true)
	Workspace:SetAttribute("WorldReady", true)
end

return TerrainBuilder
