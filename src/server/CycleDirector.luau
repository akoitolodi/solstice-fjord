--!strict
-- CycleDirector.luau
-- Gently advances shared ServerClockTime attribute (used by players in Live Sky Cycle mode),
-- starting at Golden Hour Sunset (17.65).

local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local CycleDirector = {}

-- 1 full 24h cycle every ~24 real minutes (0.01667 game-hours / sec)
local HOURS_PER_SECOND = 24 / (24 * 60)

function CycleDirector.Start()
	local clock = 17.65
	Workspace:SetAttribute("ServerClockTime", clock)

	local accum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		clock = (clock + dt * HOURS_PER_SECOND) % 24
		accum += dt
		if accum >= 0.25 then
			accum = 0
			Workspace:SetAttribute("ServerClockTime", clock)
		end
	end)
end

return CycleDirector
