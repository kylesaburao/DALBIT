--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/tower_sound.luau kit studio/services/ReplicatedStorage/DalbitShared/TowerSound.luau
local kit, source = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Kit = Mock.kit(kit)
local Frame = require("../BuildingFrame")
local Layout = require("../ResidenceLayout")
local Rooms = require("../ResidenceRooms")
local Tower = require("../DataCentreLayout")
local Sound = Mock.load(
	source,
	"TowerSound",
	{ Kit = Kit, BuildingFrame = Frame, ResidenceLayout = Layout, ResidenceRooms = Rooms, DataCentreLayout = Tower }
)
local home, data = Kit.Residence, Kit.DataCentre
local scale = data.MetresPerStud
local plan = Layout.make(Kit.Plan, scale, home)
local function at(u: number, v: number, h: number, machine: boolean?)
	local x, _, z = Frame.plateVectorToWorld(Kit.GroundHall, u / scale, v / scale, 0)
	local p = {
		X = Kit.Building.siteX + x,
		Y = (if machine then data.MachineY else home.GroundY) + h / scale,
		Z = -Kit.Building.siteY + z,
	}
	local zone = Sound.at(p)
	local east, north = Sound.residence(p)
	if zone.residence then
		local tolerance = Kit.Detail.JOINT_TOL * scale
		assert(math.abs(east - u) <= tolerance and math.abs(north - v) <= tolerance, "signed residence coordinates")
	else
		assert(east == nil and north == nil, "outside listener acquired room coordinates")
	end
	return zone
end
local function verify(path: { { number } }, machine: boolean)
	for i, a in path do
		local b = path[i % #path + 1]
		local u, v = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local inside = at(u * 0.999, v * 0.999, 1, machine)
		assert(inside.noThunder and inside.residence ~= machine, "inside face")
		assert(not at(u * 1.001, v * 1.001, 1, machine).noThunder, "outside face")
		assert(at(a[1], a[2], 1, machine).noThunder, "face joint")
	end
end
verify(Rooms.innerGlass, false)
verify(Tower.liner, true)
assert(at(0, -46, 1).residence, "rear listening room")
assert(at(0, 0, plan.Arrival + 1).residence, "lift landing")
assert(at(plan.Stair.footU, 0, plan.Stair.landingH).residence, "stair")
assert(at(plan.Pool.u0, plan.Pool.v1, -plan.PoolDepth).residence, "pool floor")
assert(at(0, 0, plan.Ceiling).residence and not at(0, 0, plan.RoofTop).residence, "hall roof")
assert(not at(plan.Hall[3][1] + 1, 0, home.ShellTop + 1).residence, "lower roof exterior")
assert(not at(0, 0, -plan.PoolDepth - 1).noThunder, "below residence")
assert(at(0, 0, (data.WalkY - data.MachineY) * scale, true).noThunder, "machine upper walk")
assert(not at(0, 0, plan.DeckheadOffset + 1, true).noThunder, "above machine room")
print("PASS tower acoustic occupancy on both rotated outlines, window recesses, hall, lobby, pool and stairs")
