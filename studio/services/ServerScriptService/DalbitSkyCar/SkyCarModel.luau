--!strict
-- The sky car's recipes-to-Root map and a stand-in part list (brief 68; docs/detail-notes/68/runtime.md "The cars").
-- The map (fromRecipe, axisFromRecipe) is the one the car's template build applies (ServerStorage.DalbitBuild.Build.
-- SkyCar, which the runtime clones). The part list is a STAND-IN the tests use: plain boxes named as the accepted Lens
-- car's recipes name them (brief 68 item 76; docs/detail-notes/68/sky-car-lens-recipes.json), placed and rigged with
-- the recipes' numbers copied as test data, in Root's frame. Pure Luau with no Roblox API.
--   SkyCarModel.fromRecipe(p, ground) -> Vec   a recipes' point in Root's frame. Root faces the recipes' +x (CruiseA's
--                                              end, the +look end, lead +1), its right is their +z (Door1's side), its
--                                              up is theirs and its origin is their ground (the recipes' `ground`)
--                                              under the centre: (x, y, z) -> (z, y - ground, -x)
--   SkyCarModel.axisFromRecipe(a) -> Vec       a recipes' direction in Root's frame: (x, y, z) -> (z, y, -x)
--   SkyCarModel.turnFromRecipe(deg) -> number  a recipes' hinge openDeg or swivel rangeDeg as the rig's RigOpenDeg or
--                                              RigRangeDeg: -deg, by SkyCarNames' sign rule (the accepted artifact
--                                              turns a rig by -deg about the recipe's axis; the motion applies the
--                                              attribute right-handed as it is)
--   SkyCarModel.pieces() -> { Piece }          the car's pieces, each parent before its children:
--       Root           the PrimaryPart: invisible, not solid, on the car's ground under its centre, facing its +look end
--       ThrustAt       the thruster sound's Attachment, in Root at the centre at the cruise thrusters' height
--       SeatA1..SeatB3 Seats (tagged Kit.SkyCar.Names.SeatTag by the build), bench A at the +look end facing -look,
--                      bench B facing +look, each holding its Belt and Buckle
--       Door1, Door2   hinge rigs, each holding its hinge barrels and its lower Panel (a box at the panel's shell, at
--                      its cuts' mid-height); Door1.RideAt and Door2.RideAt, the boarding points, Attachments in Root on
--                      the ground outside each door; each door's gas struts (Door1.StrutA, Door1.StrutB) loose in the
--                      car at their two ends' middle, carrying their ends (strut: from, to) for the build's StrutFrom
--                      and StrutTo
--       PodAL..PodBR   swivel rigs, each holding its Nozzle and Glow
--       LegAL..LegBR   slide rigs, built down, each holding its Strut and Pad
--       CruiseA/B      each one's Nozzle, Line and Glow, loose in the car
--   SkyCarModel.missing(pieces, cfg) -> { string }
--       the names the runtime needs that the list lacks or holds twice, and a seat that is not a Seat, a rig that is not
--       a Rig or lacks its kind's values (a hinge's point, axis and OpenDeg; a swivel's point, axis and a RangeDeg of
--       either sign that is not 0; a slide's axis and Travel), a rig's piece outside it, a gas strut inside a rig or
--       without its two ends, a boarding point that is not an Attachment, and
--       a SkyCarNames.Part list whose length is not cfg's count (Kit.SkyCar: Seats, Legs, Nozzles, Thrusters); and the
--       trim (SkyCarNames.Trim: the plates, lamps and landing light) as one optional set: a list with none of it passes (a
--       template built before it), and a list with any of it needs every one of its names, each once; empty when the
--       list is whole
-- Piece: name; kind (a Kind: a Rig is a Model carrying its Rig's attributes); parent (the piece it sits in, nil for the
-- model itself); size (studs; nil for an Attachment or a Rig); at (its Place); rig (a Rig piece's values); hidden
-- (invisible); solid (collides and is hit by queries and touches); strut (a gas strut's two ends). A Place is a position
-- and a yaw in degrees about Root's up, both in Root's frame. A Rig is in Root's frame: point (a hinge's or swivel's),
-- axis, and openDeg, rangeDeg (each signed by SkyCarNames' rule) or travel by its kind. A Strut is in Root's frame:
-- from (its fixed end) and to (its end on the door, at the door's level 0).
-- Test: tests/skycar_model.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarModel. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarModel.luau.
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")

type Vec = SkyCarTypes.Vec

export type Kind = "Part" | "Seat" | "Attachment" | "Rig"
export type Place = { pos: Vec, yaw: number }
export type Rig = { point: Vec?, axis: Vec, openDeg: number?, rangeDeg: number?, travel: number? }
export type Strut = { from: Vec, to: Vec }
export type Piece = {
	name: string,
	kind: Kind,
	parent: string?,
	size: Vec?,
	at: Place,
	rig: Rig?,
	hidden: boolean,
	solid: boolean,
	strut: Strut?,
}
export type Counts = { Seats: number, Legs: number, Nozzles: number, Thrusters: number }

local Kind = table.freeze({
	Part = "Part" :: Kind,
	Seat = "Seat" :: Kind,
	Attachment = "Attachment" :: Kind,
	Rig = "Rig" :: Kind,
})

local P = SkyCarNames.Part
local v = SkyCarVec.new

-- The recipes' numbers the stand-in uses, copied as test data from docs/detail-notes/68/sky-car-lens-recipes.json
-- (brief 68 item 76), in the recipes' frame: their ground; each seat's cushion (the seat union's first block), belt and
-- buckle; each door's hinge rig, its hinge barrels, its lower panel's box (the shell between its cuts), its gas struts'
-- two ends (the recipes' strut a and b, by the strut's x side) and boarding point; each pod's swivel rig, its nozzle
-- ball and glow;
-- each leg's slide rig, strut and pad; each cruise thruster's nozzle, line and glow. Lists run in SkyCarNames.Part's
-- order. Every recipe cylinder is its bounding box here, and `upright` marks one the recipes turn 90 degrees about z.
local RECIPE = table.freeze({
	ground = -6.2,
	seats = {
		{ x = 3.8, z = -2.8 },
		{ x = 3.8, z = 0 },
		{ x = 3.8, z = 2.8 },
		{ x = -3.8, z = -2.8 },
		{ x = -3.8, z = 0 },
		{ x = -3.8, z = 2.8 },
	},
	cushion = { size = v(1.8, 0.45, 2.6), y = -1.475 },
	belt = { size = v(0.3, 0.03, 2.6), inX = 0.3, y = -1.23 },
	buckle = { size = v(0.34, 0.08, 0.24), inX = 0.3, y = -1.2100000000000002 },
	doors = {
		{
			point = v(0, 3.2649042864990694, 0.8),
			openDeg = 72,
			hinges = { v(1.7, 3.1649042864990693, 0.8500000000000001), v(-1.7, 3.1649042864990693, 0.8500000000000001) },
			panel = v(0, -0.74, 5.29),
			struts = {
				{ a = v(3.15, 0.9, 4.740919251945946), b = v(2.45, 2, 3.9748015828022285) },
				{ a = v(-3.15, 0.9, 4.740919251945946), b = v(-2.45, 2, 3.9748015828022285) },
			},
			rideAt = v(0, -6.2, 8),
		},
		{
			point = v(0, 3.2649042864990694, -0.8),
			openDeg = -72,
			hinges = {
				v(1.7, 3.1649042864990693, -0.8500000000000001),
				v(-1.7, 3.1649042864990693, -0.8500000000000001),
			},
			panel = v(0, -0.74, -5.29),
			struts = {
				{ a = v(3.15, 0.9, -4.740919251945946), b = v(2.45, 2, -3.9748015828022285) },
				{ a = v(-3.15, 0.9, -4.740919251945946), b = v(-2.45, 2, -3.9748015828022285) },
			},
			rideAt = v(0, -6.2, -8),
		},
	},
	-- the lower panel's box: the barrel's length, its cuts' height and the shell's skin
	panel = { size = v(5.32, 2.48, 0.3) },
	-- a gas strut's box as the recipes give it, its length along x: the strut keeps its length on its own X in Root's
	-- frame too (the motion re-aims it), so its size is not turned with the recipes' frame
	gasStrut = { size = v(1, 0.14, 0.14) },
	doorAxis = v(1, 0, 0),
	hinge = { size = v(0.7, 0.26, 0.26), names = { "HingeA", "HingeB" } },
	pods = { v(7.83, -4.2, -3.3), v(7.83, -4.2, 3.3), v(-7.83, -4.2, -3.3), v(-7.83, -4.2, 3.3) },
	podAxis = v(0, 0, 1),
	podRangeDeg = 30,
	ball = { size = v(3, 3, 3) },
	podGlow = { size = v(0.08, 2.1, 2.1), upright = true, y = -4.65 },
	legs = { { x = 4.4, z = -2.6 }, { x = 4.4, z = 2.6 }, { x = -4.4, z = -2.6 }, { x = -4.4, z = 2.6 } },
	legAxis = v(0, 1, 0),
	legTravel = 1.95,
	strut = { size = v(1.9, 0.4, 0.4), upright = true, y = -5.05 },
	pad = { size = v(0.2, 1.5, 1.5), upright = true, y = -6.1000000000000005 },
	cruise = { y = -1.95, ends = { 1, -1 } },
	cruiseNozzle = { size = v(0.9, 0.9, 0.9), x = 12.516710885000995 },
	cruiseLine = { size = v(0.05, 0.94, 0.94), x = 12.836710885000993 },
	cruiseGlow = { size = v(0.06, 0.6, 0.6), x = 12.956710885000994 },
})
-- the stand-in's own: the Root's box
local ROOT = table.freeze({ size = v(1, 1, 1) })
-- the seats' yaw in Root's frame: bench A (at the +look end, Root's -z) turns to face +z, toward the console; bench B
-- faces -z
local FACE_LOOK_BACK, FACE_LOOK = 180, 0

local SkyCarModel = {}
SkyCarModel.Kind = Kind

function SkyCarModel.fromRecipe(p: Vec, ground: number): Vec
	return v(p.z, p.y - ground, -p.x)
end

function SkyCarModel.axisFromRecipe(a: Vec): Vec
	return v(a.z, a.y, -a.x)
end

function SkyCarModel.turnFromRecipe(deg: number): number
	return -deg
end

-- a recipes' box size in Root's frame (its x and z extents swap); upright for a piece the recipes turn about z
local function sizeOf(size: Vec, upright: boolean?): Vec
	local s = if upright == true then v(size.y, size.x, size.z) else size
	return v(s.z, s.y, s.x)
end

local function place(recipePos: Vec, yaw: number?): Place
	return { pos = SkyCarModel.fromRecipe(recipePos, RECIPE.ground), yaw = if yaw ~= nil then yaw else 0 }
end

local function piece(name: string, kind: Kind, parent: string?, size: Vec?, at: Place): Piece
	return {
		name = name,
		kind = kind,
		parent = parent,
		size = size,
		at = at,
		rig = nil,
		hidden = false,
		solid = kind == Kind.Seat,
		strut = nil,
	}
end

local function rig(name: string, at: Vec, values: Rig): Piece
	local r = piece(name, Kind.Rig, nil, nil, place(at))
	r.rig = values
	return r
end

local function seats(out: { Piece })
	for i, names in P.Seats do
		local s = RECIPE.seats[i]
		local yaw = if s.x > 0 then FACE_LOOK_BACK else FACE_LOOK
		local inward = -math.sign(s.x)
		local c, b, k = RECIPE.cushion, RECIPE.belt, RECIPE.buckle
		table.insert(out, piece(names.name, Kind.Seat, nil, sizeOf(c.size), place(v(s.x, c.y, s.z), yaw)))
		table.insert(
			out,
			piece(names.Belt, Kind.Part, names.name, sizeOf(b.size), place(v(s.x + inward * b.inX, b.y, s.z)))
		)
		table.insert(
			out,
			piece(names.Buckle, Kind.Part, names.name, sizeOf(k.size), place(v(s.x + inward * k.inX, k.y, s.z)))
		)
	end
end

local function doors(out: { Piece })
	for i, names in P.Doors do
		local d = RECIPE.doors[i]
		local point = SkyCarModel.fromRecipe(d.point, RECIPE.ground)
		local axis = SkyCarModel.axisFromRecipe(RECIPE.doorAxis)
		local openDeg = SkyCarModel.turnFromRecipe(d.openDeg)
		table.insert(out, rig(names.name, d.point, { point = point, axis = axis, openDeg = openDeg }))
		for h, at in d.hinges do
			local barrel = SkyCarNames.piece(names.name, RECIPE.hinge.names[h])
			table.insert(out, piece(barrel, Kind.Part, names.name, sizeOf(RECIPE.hinge.size), place(at)))
		end
		table.insert(out, piece(names.Panel, Kind.Part, names.name, sizeOf(RECIPE.panel.size), place(d.panel)))
		for s, ends in d.struts do
			local mid = SkyCarVec.lerp(ends.a, ends.b, 0.5)
			local strut = piece(names.Struts[s], Kind.Part, nil, RECIPE.gasStrut.size, place(mid))
			strut.strut = {
				from = SkyCarModel.fromRecipe(ends.a, RECIPE.ground),
				to = SkyCarModel.fromRecipe(ends.b, RECIPE.ground),
			}
			table.insert(out, strut)
		end
		table.insert(out, piece(names.RideAt, Kind.Attachment, P.Root, nil, place(d.rideAt)))
	end
end

local function pods(out: { Piece })
	for i, names in P.Pods do
		local at = RECIPE.pods[i]
		local values: Rig = {
			point = SkyCarModel.fromRecipe(at, RECIPE.ground),
			axis = SkyCarModel.axisFromRecipe(RECIPE.podAxis),
			rangeDeg = SkyCarModel.turnFromRecipe(RECIPE.podRangeDeg),
		}
		table.insert(out, rig(names.name, at, values))
		table.insert(out, piece(names.Nozzle, Kind.Part, names.name, sizeOf(RECIPE.ball.size), place(at)))
		local g = RECIPE.podGlow
		table.insert(
			out,
			piece(names.Glow, Kind.Part, names.name, sizeOf(g.size, g.upright), place(v(at.x, g.y, at.z)))
		)
	end
end

local function legs(out: { Piece })
	for i, names in P.Legs do
		local l = RECIPE.legs[i]
		local st, pd = RECIPE.strut, RECIPE.pad
		local values: Rig = { axis = SkyCarModel.axisFromRecipe(RECIPE.legAxis), travel = RECIPE.legTravel }
		table.insert(out, rig(names.name, v(l.x, st.y, l.z), values))
		table.insert(
			out,
			piece(names.Strut, Kind.Part, names.name, sizeOf(st.size, st.upright), place(v(l.x, st.y, l.z)))
		)
		table.insert(
			out,
			piece(names.Pad, Kind.Part, names.name, sizeOf(pd.size, pd.upright), place(v(l.x, pd.y, l.z)))
		)
	end
end

local function cruise(out: { Piece })
	local y = RECIPE.cruise.y
	for i, names in P.Cruise do
		local sx = RECIPE.cruise.ends[i]
		local made = {
			{ name = names.Nozzle, part = RECIPE.cruiseNozzle },
			{ name = names.Line, part = RECIPE.cruiseLine },
			{ name = names.Glow, part = RECIPE.cruiseGlow },
		}
		for _, m in made do
			table.insert(out, piece(m.name, Kind.Part, nil, sizeOf(m.part.size), place(v(sx * m.part.x, y, 0))))
		end
	end
end

function SkyCarModel.pieces(): { Piece }
	local out: { Piece } = {}
	local root = piece(P.Root, Kind.Part, nil, ROOT.size, place(v(0, RECIPE.ground, 0)))
	root.hidden = true
	table.insert(out, root)
	table.insert(out, piece(P.ThrustAt, Kind.Attachment, P.Root, nil, place(v(0, RECIPE.cruise.y, 0))))
	seats(out)
	doors(out)
	pods(out)
	legs(out)
	cruise(out)
	return out
end

-- the names the runtime finds, each with the check its piece must pass
type Need = { name: string, check: ((Piece) -> boolean)?, why: string? }

local function kindIs(kind: Kind): (Piece) -> boolean
	return function(p: Piece): boolean
		return p.kind == kind
	end
end

local function inside(parent: string): (Piece) -> boolean
	return function(p: Piece): boolean
		return p.parent == parent
	end
end

local function hasAxis(r: Rig): boolean
	return SkyCarVec.unit(r.axis) ~= nil
end

local function hinge(p: Piece): boolean
	local r = p.rig
	return p.kind == Kind.Rig and r ~= nil and r.point ~= nil and hasAxis(r) and r.openDeg ~= nil
end

local function swivel(p: Piece): boolean
	local r = p.rig
	return p.kind == Kind.Rig and r ~= nil and r.point ~= nil and hasAxis(r) and r.rangeDeg ~= nil and r.rangeDeg ~= 0
end

local function slide(p: Piece): boolean
	local r = p.rig
	return p.kind == Kind.Rig and r ~= nil and hasAxis(r) and r.travel ~= nil
end

-- a door's gas strut: a part loose in the car with its two ends
local function gasStrut(p: Piece): boolean
	return p.kind == Kind.Part and p.parent == nil and p.strut ~= nil
end

local function needs(): { Need }
	local list: { Need } = {
		{ name = P.Root, check = kindIs(Kind.Part), why = "is not a part" },
		{ name = P.ThrustAt, check = kindIs(Kind.Attachment), why = "is not an Attachment" },
	}
	for _, s in P.Seats do
		table.insert(list, { name = s.name, check = kindIs(Kind.Seat), why = "is not a Seat" })
		table.insert(list, { name = s.Belt })
		table.insert(list, { name = s.Buckle })
	end
	for _, d in P.Doors do
		table.insert(list, { name = d.name, check = hinge, why = "is not a hinge rig" })
		table.insert(list, { name = d.RideAt, check = kindIs(Kind.Attachment), why = "is not an Attachment" })
		table.insert(list, { name = d.Panel, check = inside(d.name), why = "is not in " .. d.name })
		for _, strut in d.Struts do
			table.insert(list, { name = strut, check = gasStrut, why = "is not a gas strut loose in the car" })
		end
	end
	for _, pod in P.Pods do
		table.insert(list, { name = pod.name, check = swivel, why = "is not a swivel rig" })
		table.insert(list, { name = pod.Nozzle, check = inside(pod.name), why = "is not in " .. pod.name })
		table.insert(list, { name = pod.Glow, check = inside(pod.name), why = "is not in " .. pod.name })
	end
	for _, leg in P.Legs do
		table.insert(list, { name = leg.name, check = slide, why = "is not a slide rig" })
		table.insert(list, { name = leg.Strut, check = inside(leg.name), why = "is not in " .. leg.name })
		table.insert(list, { name = leg.Pad, check = inside(leg.name), why = "is not in " .. leg.name })
	end
	for _, c in P.Cruise do
		table.insert(list, { name = c.Nozzle })
		table.insert(list, { name = c.Glow })
	end
	return list
end

-- each SkyCarNames.Part list against its count in cfg
local function counts(cfg: Counts): { string }
	local out: { string } = {}
	local lists = {
		{ list = "Seats", length = #P.Seats, count = cfg.Seats },
		{ list = "Legs", length = #P.Legs, count = cfg.Legs },
		{ list = "Pods", length = #P.Pods, count = cfg.Nozzles },
		{ list = "Cruise", length = #P.Cruise, count = cfg.Thrusters },
	}
	for _, l in lists do
		if l.length ~= l.count then
			table.insert(out, "SkyCarNames.Part." .. l.list .. " holds " .. l.length .. ", not " .. l.count)
		end
	end
	return out
end

-- the trim's problems: none when the list holds none of it, else each name missing or there more than once
local function trim(byName: { [string]: { Piece } }, problems: { string })
	local any = false
	for _, name in SkyCarNames.Trim do
		any = any or byName[name] ~= nil
	end
	if not any then
		return
	end
	for _, name in SkyCarNames.Trim do
		local found = byName[name]
		if found == nil then
			table.insert(problems, name .. " is missing (the trim is there in part)")
		elseif #found > 1 then
			table.insert(problems, name .. " is there more than once")
		end
	end
end

function SkyCarModel.missing(pieces: { Piece }, cfg: Counts): { string }
	local byName: { [string]: { Piece } } = {}
	for _, p in pieces do
		local list = byName[p.name]
		if list == nil then
			list = {}
			byName[p.name] = list
		end
		table.insert(list, p)
	end
	local problems = counts(cfg)
	for _, need in needs() do
		local found = byName[need.name]
		if found == nil then
			table.insert(problems, need.name .. " is missing")
		elseif #found > 1 then
			table.insert(problems, need.name .. " is there more than once")
		elseif need.check ~= nil and not need.check(found[1]) then
			table.insert(problems, need.name .. " " .. tostring(need.why))
		end
	end
	trim(byName, problems)
	return problems
end

return table.freeze(SkyCarModel)
