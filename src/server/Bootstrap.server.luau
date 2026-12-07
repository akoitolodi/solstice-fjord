--!strict
-- Bootstrap.server.luau
-- Initializes Solstice Fjord terrain, Remotes, dynamic world effects, DataStore persistence, activities, and sky cycle.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))

-- Ensure Remotes folder and all expected RemoteEvents exist cleanly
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

-- Gentle coastal sunset breeze for dynamic clouds & foliage
pcall(function()
	Workspace.GlobalWind = Vector3.new(10, 0, -4)
end)

local TerrainBuilder = require(script.Parent:WaitForChild("TerrainBuilder"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local ActivityService = require(script.Parent:WaitForChild("ActivityService"))
local CycleDirector = require(script.Parent:WaitForChild("CycleDirector"))

TerrainBuilder.Build()
PlayerDataService.Init(remotesFolder)
ActivityService.Init(remotesFolder)
WorldBuilder.Setup(ActivityService.LaunchKayakForPlayer, ActivityService.LaunchGliderFromPad, remotesFolder)
CycleDirector.Start()
