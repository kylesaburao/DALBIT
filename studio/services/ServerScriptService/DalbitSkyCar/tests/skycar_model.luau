--!strict
-- Offline tests for the sky car's stand-in part list (ServerScriptService.DalbitSkyCar.SkyCarModel; brief 68). They
-- catch: a name the runtime finds missing or doubled, or a SkyCarNames.Part list off Kit.SkyCar's counts; a seat that is
-- not a Seat, a rig lacking its kind's values, a rig's piece outside it, or a boarding point that is not an Attachment,
-- each named by missing; a child listed before its parent; a recipes-to-Root map that mirrors, or puts the +look end,
-- the right or the ground anywhere but the recipes' +x, +z and ground; a cruise thruster, or its Glow, not at the end
-- thrusterEnd gives it (item 70: CruiseA, at the recipes' +x, is lead +1); a seat off its bench's end or facing away
-- from the console; a boarding point off its door's side or the ground; a visible or solid Root; a leg not built down;
-- a rig signed against the accepted artifact (SkyCarNames' sign rule: a door that opens into the cabin, not up and out;
-- legs that drop in flight), and a gas strut that does not span its fixed end and its door end at levels 0 and 1, each
-- by the runtime's own maths (SkyCarRig).
-- Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_model.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarModel = require("../SkyCarModel")
local SkyCarNames = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarRig = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarRig")
local SkyCarTypes = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")

type Piece = SkyCarModel.Piece
type Rig = SkyCarModel.Rig

local C = Kit.SkyCar
local P = SkyCarNames.Part
local v = SkyCarVec.new
-- the tests' own tolerance for a float's last bits
local EPS = 1e-9

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function find(pieces: { Piece }, name: string): (Piece?, number?)
	for i, p in pieces do
		if p.name == name then
			return p, i
		end
	end
	return nil, nil
end

local function without(pieces: { Piece }, name: string): { Piece }
	local out = {}
	for _, p in pieces do
		if p.name ~= name then
			table.insert(out, p)
		end
	end
	return out
end

-- ---------------------------------------------------------------- tests
test("the stand-in is whole with Kit.SkyCar's counts", function()
	local problems = SkyCarModel.missing(SkyCarModel.pieces(), C)
	check(#problems == 0, "missing: " .. table.concat(problems, "; "))
end)

test("missing names a lost or doubled name, each failed check and a count the names do not hold", function()
	local pieces = SkyCarModel.pieces()
	local leg = P.Legs[2].name
	local lost = SkyCarModel.missing(without(pieces, leg), C)
	check(#lost == 1 and string.find(lost[1], leg, 1, true) ~= nil, "a lost leg: " .. #lost)
	local doubled = table.clone(pieces)
	table.insert(doubled, (find(pieces, P.Doors[1].RideAt)) :: Piece)
	check(#SkyCarModel.missing(doubled, C) == 1, "a doubled RideAt is not named")
	local broken = table.clone(pieces)
	local function swap(name: string, change: (Piece) -> ())
		local p, i = find(pieces, name)
		local copy = table.clone(p :: Piece)
		change(copy)
		broken[i :: number] = copy
	end
	swap(P.Seats[1].name, function(p: Piece)
		p.kind = SkyCarModel.Kind.Part
	end)
	swap(P.Pods[3].name, function(p: Piece)
		p.rig = { point = (p.rig :: Rig).point, axis = (p.rig :: Rig).axis }
	end)
	swap(P.Doors[2].name, function(p: Piece)
		p.rig = { point = (p.rig :: Rig).point, axis = (p.rig :: Rig).axis }
	end)
	swap(P.Legs[1].Pad, function(p: Piece)
		p.parent = nil
	end)
	swap(P.Doors[1].RideAt, function(p: Piece)
		p.kind = SkyCarModel.Kind.Part
	end)
	swap(P.Doors[2].Struts[1], function(p: Piece)
		p.parent = P.Doors[2].name
	end)
	local problems = SkyCarModel.missing(broken, C)
	check(
		#problems == 6,
		"a non-Seat seat, a pod and a door with no range, a pad out of its leg, a RideAt part, a strut in a rig: "
			.. #problems
	)
	local fewer = table.clone(C)
	fewer.Seats = C.Seats - 1
	check(#SkyCarModel.missing(pieces, fewer) == 1, "a count the names do not hold is not named")
end)

test("every child comes after its parent", function()
	local seen: { [string]: boolean } = {}
	for _, p in SkyCarModel.pieces() do
		check(p.parent == nil or seen[p.parent] == true, p.name .. " before its parent")
		seen[p.name] = true
	end
end)

test("the recipes' frame turns a quarter into Root's: +x the +look end, +z the right, the ground at 0", function()
	local x, y, z =
		SkyCarModel.axisFromRecipe(v(1, 0, 0)),
		SkyCarModel.axisFromRecipe(v(0, 1, 0)),
		SkyCarModel.axisFromRecipe(v(0, 0, 1))
	check(x.z == -1 and x.x == 0 and x.y == 0, "the recipes' +x is not Root's -z (the +look end)")
	check(z.x == 1 and z.y == 0 and z.z == 0, "the recipes' +z is not Root's right")
	check(y.y == 1, "up is not up")
	-- a rotation, not a mirror: x cross y is z in both frames
	local c = SkyCarVec.cross(x, y)
	check(math.abs(c.x - z.x) + math.abs(c.y - z.y) + math.abs(c.z - z.z) < EPS, "the map mirrors")
	local ground = -1
	check(SkyCarModel.fromRecipe(v(0, ground, 0), ground).y == 0, "the recipes' ground is not Root's 0")
end)

test("CruiseA is the +look end's (lead +1), CruiseB the -look end's, each glow beyond its nozzle", function()
	local pieces = SkyCarModel.pieces()
	for i, names in P.Cruise do
		local nozzle = find(pieces, names.Nozzle) :: Piece
		local glow = find(pieces, names.Glow) :: Piece
		-- the +look end is Root's -z
		local endZ = -SkyCarNames.thrusterEnd(i)
		check(nozzle.at.pos.z * endZ > 0, names.name .. " is not at the end thrusterEnd gives it")
		check(glow.at.pos.z * endZ > nozzle.at.pos.z * endZ, names.Glow .. " is not beyond its nozzle")
	end
	check(SkyCarNames.thrusterEnd(1) == 1, "CruiseA is not lead +1")
end)

test("the benches face each other; the doors and their boarding points at the sides; the legs built down", function()
	local pieces = SkyCarModel.pieces()
	for i, names in P.Seats do
		local seat = find(pieces, names.name) :: Piece
		local benchA = i <= C.SeatsPerBench
		check((seat.at.pos.z < 0) == benchA, names.name .. " is off its bench's end")
		-- a yaw of 180 turns the look (-z) to +z, toward the console from bench A at the +look end
		check((math.abs(seat.at.yaw) == 180) == benchA, names.name .. " faces away from the console")
		for _, child in { names.Belt, names.Buckle } do
			check((find(pieces, child) :: Piece).parent == names.name, child .. " is not in its seat")
		end
	end
	for i, names in P.Doors do
		local rideAt = find(pieces, names.RideAt) :: Piece
		local side = if i == 1 then 1 else -1
		check(rideAt.at.pos.x * side > 0 and rideAt.parent == P.Root, names.RideAt .. " is not in Root on its side")
		check(math.abs(rideAt.at.pos.y) < EPS, names.RideAt .. " is not on the ground")
		local rig = (find(pieces, names.name) :: Piece).rig :: Rig
		check(math.abs(rig.axis.z) == 1, names.name .. "'s hinge does not run along the car")
	end
	local root = find(pieces, P.Root) :: Piece
	check(root.hidden and not root.solid and root.parent == nil, "the Root")
	for _, names in P.Legs do
		local pad = find(pieces, names.Pad) :: Piece
		local size = pad.size :: SkyCarTypes.Vec
		check(math.abs(pad.at.pos.y - size.y / 2) < EPS, names.Pad .. " is not on the ground")
		check(((find(pieces, names.name) :: Piece).rig :: Rig).axis.y > 0, names.name .. " does not fold up")
	end
end)

-- a point of a turning rig's part at level, by the runtime's maths (SkyCarRig.turn, as SkyCarMotion applies a rig)
local function turned(rig: Rig, deg: number, level: number, at: SkyCarTypes.Vec): SkyCarTypes.Vec
	local p, a = rig.point :: SkyCarTypes.Vec, rig.axis
	local x, y, z = SkyCarRig.turn(p.x, p.y, p.z, a.x, a.y, a.z, level * deg, at.x, at.y, at.z)
	return v(x, y, z)
end

test("each door opens up and out from the car's centre line (the artifact's -openDeg)", function()
	local pieces = SkyCarModel.pieces()
	for _, names in P.Doors do
		local rig = (find(pieces, names.name) :: Piece).rig :: Rig
		local panel = (find(pieces, names.Panel) :: Piece).at.pos
		local open = turned(rig, rig.openDeg :: number, 1, panel)
		-- Root's centre line is x = 0; each door's side is its panel's
		check(math.abs(open.x) > math.abs(panel.x), names.Panel .. " swings into the cabin: " .. open.x)
		check(open.y > panel.y, names.Panel .. " does not rise: " .. open.y)
		local half = turned(rig, rig.openDeg :: number, 0.5, panel)
		check(half.y > panel.y and half.y < open.y, names.Panel .. " does not rise through the swing")
	end
end)

test("each gas strut spans its fixed end and its door end at levels 0 and 1", function()
	local pieces = SkyCarModel.pieces()
	for _, names in P.Doors do
		local rig = (find(pieces, names.name) :: Piece).rig :: Rig
		for _, name in names.Struts do
			local strutPiece = find(pieces, name) :: Piece
			local ends = strutPiece.strut :: SkyCarModel.Strut
			local size = strutPiece.size :: SkyCarTypes.Vec
			-- its length on its own X (the motion re-sizes X alone), its thickness the same both ways across
			check(
				size.y == size.z and size.y < size.x,
				name .. " is not long along its X: " .. size.x .. ", " .. size.z
			)
			for _, level in { 0, 1 } do
				local to = turned(rig, rig.openDeg :: number, level, ends.to)
				local f = ends.from
				local cx, cy, cz, ux, uy, uz, length = SkyCarRig.span(f.x, f.y, f.z, to.x, to.y, to.z)
				local what = name .. " at level " .. level
				check(length > 0, what .. " has no length")
				local back = v(cx - ux * length / 2, cy - uy * length / 2, cz - uz * length / 2)
				local out = v(cx + ux * length / 2, cy + uy * length / 2, cz + uz * length / 2)
				check(SkyCarVec.len(SkyCarVec.sub(back, f)) < 1e-6, what .. " misses its fixed end")
				check(SkyCarVec.len(SkyCarVec.sub(out, to)) < 1e-6, what .. " misses its door end")
			end
			check(turned(rig, rig.openDeg :: number, 1, ends.to).y > ends.to.y, name .. "'s door end does not rise")
		end
	end
end)

test("the legs rise in flight (the artifact's +travel)", function()
	local pieces = SkyCarModel.pieces()
	for _, names in P.Legs do
		local rig = (find(pieces, names.name) :: Piece).rig :: Rig
		local pad = (find(pieces, names.Pad) :: Piece).at.pos
		local a = rig.axis
		local _, y = SkyCarRig.slide(a.x, a.y, a.z, 1 * (rig.travel :: number), pad.x, pad.y, pad.z)
		check(y > pad.y, names.Pad .. " drops in flight: " .. y)
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_model: " .. table.concat(failed, ", "))
end
