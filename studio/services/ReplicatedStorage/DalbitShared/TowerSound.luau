--!strict
-- Local acoustic boundaries in upper GUST metres. Use the same survey
-- and octagons as ResidenceNative and DataCentreNative, even while the
-- corresponding geometry streams out or a lift crosses the floor.
local Kit = require("./Kit")
local Frame = require("./BuildingFrame")
local Layout = require("./ResidenceLayout")
local Rooms = require("./ResidenceRooms")
local Tower = require("./DataCentreLayout")
local home, data = Kit.Residence, Kit.DataCentre
local origin = Kit.GroundHall
local scale = data.MetresPerStud
local plan = Layout.make(Kit.Plan, scale, home)
local tolerance = Kit.Detail.JOINT_TOL * scale

export type Zone = { residence: boolean, noThunder: boolean }
local HOME = table.freeze({ residence = true, noThunder = true })
local DATA = table.freeze({ residence = false, noThunder = true })
local OPEN = table.freeze({ residence = false, noThunder = false })
local function within(path: { { number } }, u: number, v: number): boolean
	-- Both plans run counterclockwise from the start of the south edge.
	-- Their corner cuts are 45 degrees, so the diagonal sum is constant.
	return u <= path[3][1] + tolerance and v <= path[5][2] + tolerance and u + v <= path[4][1] + path[4][2] + tolerance
end

local function locate(point: Vector3): (Zone, number?, number?)
	local above = (point.Y - home.GroundY) * scale
	local machine = (point.Y - data.MachineY) * scale
	local upstairs = home.Enabled and above >= -plan.PoolDepth - tolerance and above <= plan.Ceiling + tolerance
	local downstairs = machine >= -tolerance and machine <= plan.DeckheadOffset + tolerance
	if not upstairs and not downstairs then
		return OPEN, nil, nil
	end
	local x, y = Frame.worldVectorToPlate(origin, point.X - origin.siteX, 0, point.Z + origin.siteY)
	local u, v = math.abs(x * scale), math.abs(y * scale)
	-- The occupied window recesses extend past the nominal design plate.
	if downstairs then
		return if within(Tower.liner, u, v) then DATA else OPEN, nil, nil
	end
	local outline = if above > home.ShellTop + tolerance then plan.Hall else Rooms.innerGlass
	if within(outline, u, v) then
		return HOME, x * scale, y * scale
	end
	return OPEN, nil, nil
end

local function at(point: Vector3): Zone
	return (locate(point))
end

-- Signed U,V for local sound only inside the residence, in the same
-- listener frame as the exterior cutoff.
local function residence(point: Vector3): (number?, number?)
	local _, u, v = locate(point)
	return u, v
end

return table.freeze({ at = at, residence = residence })
