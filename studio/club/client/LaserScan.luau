--!strict
-- The stadium lasers' scan (brief 46 item 39): where a beam points from a ray's x and y. A laser's pan centres on the
-- bearing from its lens to the bowl's centre, whatever way its lens was built facing; its class's window gives the pan's
-- half and the elevations y runs between. The lens never turns: the beam leaves it at this aim, so a lens built to face
-- out (Out, Down) or at a speaker (Speaker) fires inward. A Speaker laser has no aim at speakers while it runs. Pure Luau,
-- no Roblox API: values are passed in, angles in radians, and world terms are the Seoul data's: X = x, Z = -y.
--   LaserScan.window(classes, names, aim) -> Window?
--     the class's window for a plan row's Aim, by the plan's Names.LaserAim: Out classes.out, Down classes.down, Wall and
--     Speaker classes.inward; nil for any other aim
--   LaserScan.bearing(fromX, fromZ, centreX, centreY) -> number
--     the plan yaw from a world point to a plan point
--   LaserScan.pitch(window, y) -> number
--     the elevation at the ray's y: window.low at 0, window.high at 1, held there beyond them
--   LaserScan.direction(yaw, pitch) -> (x, y, z)
--     the world unit direction at a plan yaw and an elevation
-- Allocation: none. State: none. ModuleScript at ReplicatedStorage.DalbitClub.LaserScan. Mirror of
-- studio/club/client/LaserScan.luau. Test: studio/club/tests/show/laser_fan.luau.

-- a class's scan: the pan's half and the lowest and highest elevation
export type Window = { pan: number, low: number, high: number }
export type Classes = { out: Window, down: Window, inward: Window }
-- the plan's Names.LaserAim
export type Names = { Out: string, Wall: string, Speaker: string, Down: string }
local BeamLimit = require("./BeamLimit")

-- a truss tower in the plan (Production.Pylons): its ring Index and each column's top as a point
export type Column = { x: number, y: number, z: number }
export type Pylon = { Index: number, Columns: { Column } }
-- the plan's lowest stadium laser aim (Production.LaserWall); only Z is read here
export type Wall = { Z: number }
-- the plan fields a laser's scan, head clips and tower shapes read (the venue's SeoulShowPlan)
export type Plan = {
	Root: { z: number },
	Production: {
		Names: { LaserAim: Names },
		Fixtures: { { BindingKey: string, Aim: string?, Pylon: number } },
		Pylons: { Pylon },
		LaserWall: Wall?,
		Spots: { Floor: { Centre: { x: number, y: number } } },
		LaserMinZ: number,
		Landings: { BeamLimit.LandingRow },
	},
}

local LaserScan = {}

function LaserScan.window(classes: Classes, names: Names, aim: string): Window?
	if aim == names.Out then
		return classes.out
	elseif aim == names.Down then
		return classes.down
	elseif aim == names.Wall or aim == names.Speaker then
		return classes.inward
	end
	return nil
end

function LaserScan.bearing(fromX: number, fromZ: number, centreX: number, centreY: number): number
	return math.atan2(fromZ + centreY, centreX - fromX)
end

function LaserScan.pitch(window: Window, y: number): number
	return window.low + math.clamp(y, 0, 1) * (window.high - window.low)
end

function LaserScan.direction(yaw: number, pitch: number): (number, number, number)
	local level = math.cos(pitch)
	return level * math.cos(yaw), math.sin(pitch), -level * math.sin(yaw)
end

return table.freeze(LaserScan)
