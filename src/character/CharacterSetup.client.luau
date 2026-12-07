--!strict
-- CharacterSetup.client.luau
-- Ensures clean movement defaults and resets transient traversal attributes on spawn.

local character = script.Parent :: Model
local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
if hum then
	hum.WalkSpeed = 18
	hum.JumpPower = 50
end
character:SetAttribute("SolsticeGliding", false)
