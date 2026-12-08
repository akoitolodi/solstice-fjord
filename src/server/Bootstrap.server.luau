--!strict
-- Bootstrap.server.luau
-- Initializes Remotes, ClientBus, DataStore, Activities, and Sky/Season Cycle IMMEDIATELY so buttons
-- never stall, then builds sculpted Terrain and runs runtime Terrain-Snapping & Dynamic World FX.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes") :: Folder?
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end
assert(remotesFolder ~= nil, "Remotes folder creation failed")

for _, remoteName in ipairs(GameConfig.RemoteNames) do
	if not remotesFolder:FindFirstChild(remoteName) then
		local re = Instance.new("RemoteEvent")
		re.Name = remoteName
		re.Parent = remotesFolder
	end
end

if not ReplicatedStorage:FindFirstChild("ClientBus") then
	local bus = Instance.new("BindableEvent")
	bus.Name = "ClientBus"
	bus.Parent = ReplicatedStorage
end

pcall(function()
	Workspace.GlobalWind = Vector3.new(10, 0, -4)
end)

local TerrainBuilder = require(script.Parent:WaitForChild("TerrainBuilder"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local ActivityService = require(script.Parent:WaitForChild("ActivityService"))
local CycleDirector = require(script.Parent:WaitForChild("CycleDirector"))

-- 1. Bring up interactive services & Remotes FIRST so UI, Fast Travel, Fishing & Audio are always live
xpcall(function()
	PlayerDataService.Init(remotesFolder)
end, warn)
xpcall(function()
	ActivityService.Init(remotesFolder)
end, warn)
xpcall(function()
	CycleDirector.Start()
end, warn)

-- 2. Sculpt smooth fjord terrain & 360 ocean horizon
local okTerrain = xpcall(function()
	TerrainBuilder.Build()
end, warn)
if not okTerrain then
	Workspace:SetAttribute("WorldReady", true)
end

-- 3. Raycast-snap trees/boulders/lanterns flush to terrain & activate waterfall/steam/prompts
xpcall(function()
	WorldBuilder.Setup(
		ActivityService.LaunchKayakForPlayer,
		ActivityService.LaunchGliderFromPad,
		remotesFolder,
		ActivityService.OnBenchSat,
		ActivityService.OnCampfireToggled
	)
end, warn)
