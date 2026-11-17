--!strict
-- The template against SkyCarModel, SkyCarRig and the CSG calls, a chunk studio/build/tests/sky_car_harness.luau runs
-- on its mock once it has built the template (not a suite: studio/build/tests/sky_car.luau runs it, and passes this
-- file in its command). It gets the harness's context in one table and checks, each through the harness's check:
-- (h) the template read as a part list passes SkyCarModel.missing (each door's Panel in its rig, each gas strut loose
--     in the car with StrutFrom and StrutTo, every rig with its kind's values), and each rig's attributes are the
--     stand-in's (SkyCarModel.pieces), so the build, the stand-in and the runtime agree;
-- (o) SkyCarModel.missing takes the trim as one optional set: the template without any of it passes, and without one
--     piece of it fails naming that piece;
-- (i) Door1 opens outward by the runtime's maths: the stand-in's Door1.Panel point (the mock's CSG leaves a union at
--     its first block, the car's centre line), turned by SkyCarRig.turn about the template's RigPoint and RigAxis by
--     its RigOpenDeg as SkyCarMotion applies it, rises and moves away from the centre line;
-- (m) each union of the collision hull (SkyCarNames.Hull) is made by a CSG call given CollisionFidelity
--     PreciseConvexDecomposition, and every other union by one given Default (the argument the call takes, read from
--     the recorded calls; no union's CollisionFidelity property is written); the mock records the arguments only, so
--     the collision shape itself, and whether it seals an opening, is Play's to see.
-- Errors on the first failure.
local h = ...
local check = h.check
local descendants = h.descendants
local template = h.template
local SkyCarModel = h.SkyCarModel
local SkyCarNames = h.SkyCarNames
local SkyCarRig = h.SkyCarRig
local SkyCarVec = h.SkyCarVec
local Kit = h.Kit
local CLASS = h.CLASS
local ATTR = h.ATTR
local P = h.P
local one = h.one
local near = h.near
local made = h.made
local Enum = h.Enum
local Vector3 = h.Vector3

local function vecOfV3(v3)
	return if v3 ~= nil then SkyCarVec.new(v3.X, v3.Y, v3.Z) else nil
end
-- the template as SkyCarModel's part list: each descendant's kind, its parent's name (nil in the car itself), a rig
-- Model's values and a gas strut's ends from their attributes
local KIND_OF = { [CLASS.Seat] = "Seat", [CLASS.Attachment] = "Attachment", [CLASS.Model] = "Rig" }
local pieces: { any } = {}
for _, d in descendants do
	local parent = d.__props.Parent
	local attr = d.__attr
	local kind = KIND_OF[d.ClassName] or "Part"
	local from, to = vecOfV3(attr[ATTR.StrutFrom]), vecOfV3(attr[ATTR.StrutTo])
	local at = vecOfV3(if kind == "Rig" or d.CFrame == nil then Vector3.new(0, 0, 0) else d.CFrame.Position)
	table.insert(pieces, {
		name = d.Name,
		kind = kind,
		parent = if parent == template then nil else parent.Name,
		at = { pos = at, yaw = 0 },
		hidden = false,
		solid = false,
		rig = if kind == "Rig"
			then {
				point = vecOfV3(attr[ATTR.RigPoint]),
				axis = vecOfV3(attr[ATTR.RigAxis]),
				openDeg = attr[ATTR.RigOpenDeg],
				rangeDeg = attr[ATTR.RigRangeDeg],
				travel = attr[ATTR.RigTravel],
			}
			else nil,
		strut = if from ~= nil and to ~= nil then { from = from, to = to } else nil,
	})
end
local problems = SkyCarModel.missing(pieces, Kit.SkyCar)
check(#problems == 0, "(h) the template passes SkyCarModel.missing (" .. table.concat(problems, "; ") .. ")")

-- (o): the trim, one optional set
do
	local isTrim = {}
	for _, n in SkyCarNames.Trim do
		isTrim[n] = true
	end
	local dropped = SkyCarNames.Trim[1]
	local without, lessOne = {}, {}
	for _, p in pieces do
		if not isTrim[p.name] then
			table.insert(without, p)
		end
		if p.name ~= dropped then
			table.insert(lessOne, p)
		end
	end
	local none, partial = SkyCarModel.missing(without, Kit.SkyCar), SkyCarModel.missing(lessOne, Kit.SkyCar)
	check(
		#none == 0 and #partial == 1 and string.find(partial[1], dropped, 1, true) == 1,
		"(o) SkyCarModel.missing: no trim passes, the trim less "
			.. dropped
			.. " fails naming it ("
			.. table.concat(partial, "; ")
			.. ")"
	)
end

local function sameV(a, b)
	return (a == nil and b == nil) or (a ~= nil and b ~= nil and near(a.x, b.x) and near(a.y, b.y) and near(a.z, b.z))
end
local standIn: { [string]: any } = {}
for _, p in SkyCarModel.pieces() do
	standIn[p.name] = p
end
local agree, rigsSeen = true, 0
for _, p in pieces do
	if p.kind == "Rig" then
		rigsSeen += 1
		local want = standIn[p.name] and standIn[p.name].rig
		local got = p.rig
		agree = agree
			and want ~= nil
			and sameV(got.point, want.point)
			and sameV(got.axis, want.axis)
			and got.openDeg == want.openDeg
			and got.rangeDeg == want.rangeDeg
			and got.travel == want.travel
	end
end
check(rigsSeen == 10 and agree, "(h) the 10 rigs' attributes are the stand-in's (SkyCarModel.pieces)")

local door = P.Doors[1]
local rigAttr = one(door.name).__attr
local hingeAt, hingeAxis = rigAttr[ATTR.RigPoint], rigAttr[ATTR.RigAxis]
local panelAt = standIn[door.Panel].at.pos
local ox, oy = SkyCarRig.turn(
	hingeAt.X,
	hingeAt.Y,
	hingeAt.Z,
	hingeAxis.X,
	hingeAxis.Y,
	hingeAxis.Z,
	rigAttr[ATTR.RigOpenDeg],
	panelAt.x,
	panelAt.y,
	panelAt.z
)
check(
	oy > panelAt.y and math.abs(ox) > math.abs(panelAt.x) and panelAt.x > 0,
	"(i) Door1 opens up and out on its own side by SkyCarRig.turn and the template's rig ("
		.. string.format("%.3f, %.3f from %.3f, %.3f", ox, oy, panelAt.x, panelAt.y)
		.. ")"
)

-- ---------------------------------------------------------------- (m): the hull unions' collision fidelity
do
	local isHull, unions, hullUnions, wrong = {}, 0, 0, {}
	for _, name in SkyCarNames.Hull do
		isHull[name] = true
	end
	for _, d in descendants do
		if d.ClassName == CLASS.Union then
			unions += 1
			local call = made[d]
			local fidelity = if call ~= nil then call.fidelity else nil
			local want = if isHull[d.Name]
				then Enum.CollisionFidelity.PreciseConvexDecomposition
				else Enum.CollisionFidelity.Default
			if isHull[d.Name] then
				hullUnions += 1
			end
			if fidelity ~= want or d.__props.CollisionFidelity ~= nil then
				table.insert(wrong, d.Name)
			end
		end
	end
	check(
		#wrong == 0 and hullUnions > 0,
		string.format(
			"(m) the %d hull unions of %d are made PreciseConvexDecomposition, the rest Default (bad: %s)",
			hullUnions,
			unions,
			table.concat(wrong, ", ")
		)
	)
end
