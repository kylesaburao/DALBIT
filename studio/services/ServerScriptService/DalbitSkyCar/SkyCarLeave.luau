--!strict
-- A character's walk out of a sky car seat (brief 75), pure Luau with no Roblox API so the offline test drives it: for
-- Config.LeaveWindow seconds after it leaves a seat it passes through the cabin's interior, and after that it goes back
-- to its own group only once it is clear of the interior, checked again every LeaveRecheck seconds until then, so it
-- never snaps back inside a solid part. SkyCarLeavers runs it in the world.
-- The clear check is geometric, not a spatial query (the car's parts are built with CanQuery off): the character's box
-- against each interior part's box, both in the part's frame, separated along one of the part's axes.
--   SkyCarLeave.inside(at, half, reach) -> boolean   whether a character's box overlaps a part's: at is the box's
--                                         centre in the part's frame, half the part's half size, reach the character
--                                         box's half extent along each of the part's axes
--   SkyCarLeave.after(elapsed, clear, cfg) -> number?   seconds until the next check of a character elapsed seconds out
--                                         of its seat and clear (or not) of the interior: the rest of the window while
--                                         it lasts, then nil (back now) once clear, else LeaveRecheck
-- Types: Config.
-- Test: tests/skycar_bodies.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarLeave. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarLeave.luau.
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")

type Vec = SkyCarTypes.Vec

-- Kit.SkyCar.Bodies' two times
export type Config = { LeaveWindow: number, LeaveRecheck: number }

local SkyCarLeave = {}

function SkyCarLeave.inside(at: Vec, half: Vec, reach: Vec): boolean
	return math.abs(at.x) < half.x + reach.x and math.abs(at.y) < half.y + reach.y and math.abs(at.z) < half.z + reach.z
end

function SkyCarLeave.after(elapsed: number, clear: boolean, cfg: Config): number?
	if elapsed < cfg.LeaveWindow then
		return cfg.LeaveWindow - elapsed
	end
	return if clear then nil else cfg.LeaveRecheck
end

return table.freeze(SkyCarLeave)
