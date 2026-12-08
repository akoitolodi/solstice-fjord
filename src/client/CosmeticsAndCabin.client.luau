--!strict
-- CosmeticsAndCabin.client.luau
-- Client listener for ProgressionAction & DataSync (expanded in Step 3 with Cabin Decor,
-- Living Fish Tank, Holdables, Emotes, and Northern Lights Finale).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))
local Remotes = InteractionRegistry.WaitForChildSafe(ReplicatedStorage, "Remotes", 15) :: Folder
local dataSyncRemote = Remotes:WaitForChild("DataSync") :: RemoteEvent
local progressionRemote = Remotes:WaitForChild("ProgressionAction") :: RemoteEvent

InteractionRegistry.RegisterClientRemote(dataSyncRemote, "CosmeticsAndCabin")
InteractionRegistry.RegisterClientRemote(progressionRemote, "CosmeticsAndCabin")

dataSyncRemote.OnClientEvent:Connect(function(profile: any)
	if type(profile) == "table" and type(profile.equipped) == "table" then
		InteractionRegistry.ClientState.equippedRod = profile.equipped.rod
	end
end)

progressionRemote.OnClientEvent:Connect(function(_msg: any)
	-- Handled in full CosmeticsAndCabin controller & GlassHUD Journal UI
end)

InteractionRegistry.RegisterClientModule("CosmeticsAndCabin")
