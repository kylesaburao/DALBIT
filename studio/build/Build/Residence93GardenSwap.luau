--!strict
-- Single additive exchange in Edit. Check the installed waterline and
-- attachment points before attaching the staged garden to the retained room.
local N = require("./ResidenceNative")
local Frame = require("../BuildingFrame")
local OnFrame = require("./OnFrame")
local Survey = require("./Residence93FitoutSurvey")
local Detail = require("./Residence93DetailSwap")
local Garden = require("./Residence93EastGarden")
local Names = require("./Residence93Names")
local C = require("./Residence93CraftKit")
local K, M, NAME = N.Kit, N.MetresPerStud, Garden.names

local function garden(root: Instance): Instance
	local east = C.one(C.one(root, Survey.names.group), "East")
	return C.one(C.one(east, "Conservatory"), Names.Room.Garden)
end

local function hosts(room: Instance)
	local tray = C.one(room, NAME.tray)
	local water = C.part(tray, NAME.water)
	local pool = Garden.pool
	local frame = Frame.cframe(K.Building, K.Y0)
	local centre = frame * N.cf(pool.u, pool.v, (pool.bed + pool.waterline) / 2)
	local size = Vector3.new(pool.width - 2 * pool.jamb, pool.waterline - pool.bed, pool.depth - 2 * pool.jamb) / M
	assert(
		water:HasTag(Names.Tag.Water)
			and water:GetAttribute(Names.Attr.Room) == Names.Room.Garden
			and (water.Position - centre.Position).Magnitude <= K.Detail.JOINT_TOL
			and (water.CFrame.RightVector - centre.RightVector).Magnitude <= K.Detail.JOINT_TOL
			and (water.Size - size).Magnitude <= K.Detail.JOINT_TOL,
		"Residence93Garden: reflecting tray changed"
	)
	local knots = C.parts(C.one(tray, NAME.pine), NAME.knot)
	assert(#knots == Garden.knotCount, "Residence93Garden: altered pine")
	table.sort(knots, function(a, b)
		return a.Position.Y < b.Position.Y
	end)
	for i, part in knots do
		local u, v, h = Garden.treeKnot(i)
		local joint = frame * N.cf(u, v, h)
		assert((part.Position - joint.Position).Magnitude <= K.Detail.JOINT_TOL, "Residence93Garden: pine moved")
	end
end

local function plan(root: Instance): Detail.Plan
	local room = garden(root)
	local function validate()
		assert(garden(root) == room and not room:FindFirstChild(NAME.group), "Residence93Garden: changed room")
		hosts(room)
	end
	local holder = Instance.new("Folder")
	local item = Garden.overlook(holder)
	OnFrame.set(holder, K.Building, K.Y0)
	item.Parent = nil
	holder:Destroy()
	return {
		target = room,
		addition = NAME.group,
		removed = {},
		added = { { home = room, item = item } },
		validate = validate,
	}
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, plan)
end

local function restore(root: Instance, backup: Folder): string
	return Detail.restore(root, backup, garden(root), NAME.group)
end

return table.freeze({ prepare = prepare, restore = restore })
