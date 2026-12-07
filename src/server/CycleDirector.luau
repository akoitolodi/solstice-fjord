--!strict
-- CycleDirector.luau
-- Gently advances shared ServerClockTime and ServerSeasonIndex attributes,
-- starting at Golden Hour Sunset (17.55) and Golden Summer (index 2).

local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local CycleDirector = {}

-- 1 full 24h cycle every ~24 real minutes (0.01667 game-hours / sec)
local HOURS_PER_SECOND = 24 / (24 * 60)
-- 1 full 4-season cycle every ~3 real minutes (45 seconds per season)
local SEASONS_PER_SECOND = 4 / 180

function CycleDirector.Start()
	local clock = 17.55
	local seasonPos = 1.0 -- 0..1 Spring, 1..2 Summer, 2..3 Autumn, 3..4 Winter
	Workspace:SetAttribute("ServerClockTime", clock)
	Workspace:SetAttribute("ServerSeasonIndex", seasonPos)

	local accum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		clock = (clock + dt * HOURS_PER_SECOND) % 24
		seasonPos = (seasonPos + dt * SEASONS_PER_SECOND) % 4
		accum += dt
		if accum >= 0.25 then
			accum = 0
			Workspace:SetAttribute("ServerClockTime", clock)
			Workspace:SetAttribute("ServerSeasonIndex", seasonPos)
		end
	end)
end

return CycleDirector
