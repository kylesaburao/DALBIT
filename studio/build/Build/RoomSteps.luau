--!strict
-- The sitting steps of MOONLIGHT's room of GUST (brief 66 answers 21.18 and 21.23; docs/detail-notes/66/gust-room.html's
-- DATA, design sections 4 and 13: tier, corner, back, cheek, astep, sjoint, pad): five tiers on the west face, wrapping
-- onto the north face to the corridor, with walking aisles, riser joints and the players' seat pads. Built in the Room
-- system's Steps zone (Zones.Room.Steps). Values are Kit.Room.Steps' (its derived tiers, aisle lines, runs, cheeks,
-- backing and pad rule), names Kit.Room.Names', and the types, face helper, spans, keep-outs and writer Build/Room's.
-- The pieces are stone (Kit.Room.Finish's Stone role) and structure, but the joints (Joint, structure, no shadow) and
-- the pads (Oak, Seats, not structure):
--   tier     a box a tier in each segment between aisles, from its front to the plate's face line, on the tier below
--   corner   the NW corner square of each tier (element StepsNW), so a riser turns the corner as one block
--   back     the stone in the plate's set-back behind each face's tiers, under the cap
--   cheek    a stepped kerb the tiers' ends stop on, a block a tier, at the west's south end and the north's east end
--   astep    the walking aisles' steps at the house riser, the top one level with the top tier
--   sjoint   a strip on each riser on the joint lines (Kit.Room.Joint at Steps.JointPitch) that miss an aisle
--   pad      a Seat on each tier from Steps.PadTier up, facing the park (Room.PartSpec.facing): players' seats under
--            Kit.Seats.Roots' Dalbit.Building, in no NPC seat group
-- Keep-outs come first: the runs and depths are the steps' keep-out volumes' own (Kit.Room.KeepOut.StepsW and StepsN,
-- and the Plate for the backing), and steps() asserts every piece inside one of them and clear of every other
-- keep-out (Room.keepOuts). The one declared contact past them: the riser joints' COPLANAR_SET proud face on tier 1,
-- its foot in gust-hall's court floor.
--   RoomSteps.steps() -> {Room.PartSpec}   -- the steps' specs (pure): elements Kit.Room.Names.Model.StepsW, StepsN
--                                          -- and StepsNW
--   RoomSteps.build(f) -> {Instance}       -- Zones.Room.Steps: Room.write(f, RoomSteps.steps())
-- Allocation: each call builds its tables. State: none. ModuleScript at ServerStorage.DalbitBuild.Build.RoomSteps.
-- Mirror of studio/build/Build/RoomSteps.luau.
local Kit = require("../Kit")
local Room = require("./Room")

type PartSpec = Room.PartSpec
type Face = Room.Face
type Role = Room.Role
type Span = Room.Span
type Box = Room.Box

local D, R, Plan = Kit.Detail, Kit.Room, Kit.Plan
local ST, MODEL, PART = R.Steps, R.Names.Model, R.Names.Part
local FACE, ROLE = Room.Face, Room.Role

-- One face of the steps: its plate side, its element, the run its tiers fill, its aisles' centres, its cheek's span
-- along the face and its backing's run.
type Side = { face: Face, element: string, run: Span, aisles: { number }, cheek: Span, back: Span }

local RoomSteps = {}

local function sides(): { Side }
	return {
		{
			face = FACE.W,
			element = MODEL.StepsW,
			run = ST.WestRun,
			aisles = ST.WestAisles,
			cheek = { ST.WestRun[1] - ST.CheekW, ST.WestRun[1] },
			back = ST.BackW,
		},
		{
			face = FACE.N,
			element = MODEL.StepsN,
			run = ST.NorthRun,
			aisles = ST.NorthAisles,
			cheek = { ST.NorthRun[2], ST.NorthRun[2] + ST.CheekW },
			back = ST.BackN,
		},
	}
end

-- tier i's top (tier 0's is the steps' base, J's slab) and its front's depth outside the plate edge
local function top(i: number): number
	return ST.Base + ST.Rise * i
end
local function front(i: number): number
	return ST.Front0 - ST.Tread * i
end

local function piece(element: string, name: string, role: Role, b: Box, structural: boolean, shadow: boolean): PartSpec
	return { element = element, name = name, role = role, shadow = shadow, structural = structural, box = b }
end

-- the tier segments of one face: its run less each aisle
local function segments(s: Side): { Span }
	return Room.spans(s.run[1], s.run[2], s.aisles, ST.AisleW)
end

-- The tiers, cheek and backing of one face.
local function stone(out: { PartSpec }, s: Side)
	for i = 1, ST.Tiers do
		local f, z0, z1 = front(i), top(i - 1), top(i)
		for _, seg in segments(s) do
			local b = Room.faceBox(s.face, seg[1], seg[2], -f, 0, z0, z1)
			table.insert(out, piece(s.element, PART.Tier, ROLE.Stone, b, true, true))
		end
		local c0 = if i == 1 then ST.Base else z0 + ST.CheekUp
		local cheek = Room.faceBox(s.face, s.cheek[1], s.cheek[2], -f, 0, c0, z1 + ST.CheekUp)
		table.insert(out, piece(s.element, PART.Cheek, ROLE.Stone, cheek, true, true))
	end
	local back = Room.faceBox(s.face, s.back[1], s.back[2], ST.BackD[1], ST.BackD[2], ST.BackZ[1], ST.BackZ[2])
	table.insert(out, piece(s.element, PART.Back, ROLE.Stone, back, true, true))
end

-- The corner square of each tier, between the west and north face lines produced.
local function corners(out: { PartSpec })
	local p = Plan.PLATE
	for i = 1, ST.Tiers do
		local f = front(i)
		local b = Room.faceBox(FACE.W, p, p + f, -f, 0, top(i - 1), top(i))
		table.insert(out, piece(MODEL.StepsNW, PART.Corner, ROLE.Stone, b, true, true))
	end
end

-- The aisles' steps: step j's top at Base + AisleRise * j, its front AisleFront0 - AisleTread * j out, the aisle's sides
-- on the tier segments' ends (the gap Room.spans leaves about each centre).
local function aisles(out: { PartSpec }, s: Side)
	local h = ST.AisleW / 2
	for _, c in s.aisles do
		for j = 1, ST.AisleSteps do
			local f = ST.AisleFront0 - ST.AisleTread * j
			local b =
				Room.faceBox(s.face, c - h, c + h, -f, 0, ST.Base + ST.AisleRise * (j - 1), ST.Base + ST.AisleRise * j)
			table.insert(out, piece(s.element, PART.AisleStep, ROLE.Stone, b, true, true))
		end
	end
end

-- The riser joints: on each joint line whose whole strip lies in a tier segment, on every riser, the riser's height
-- less COPLANAR_SET at each end, COPLANAR_SET proud of it.
local function joints(out: { PartSpec }, s: Side)
	local h, set = R.JointW / 2, D.COPLANAR_SET
	for _, seg in segments(s) do
		for _, a in Room.lines(R.Joint.Origin, ST.JointPitch, seg[1] + h, seg[2] - h) do
			for i = 1, ST.Tiers do
				local f = front(i)
				local b = Room.faceBox(s.face, a - h, a + h, -f - set, -f, top(i - 1) + set, top(i) - set)
				table.insert(out, piece(s.element, PART.StepJoint, ROLE.Joint, b, true, false))
			end
		end
	end
end

-- The seat pads: in each tier segment of length L, floor((L - PadSpan) / PadPitch) + 1 at PadPitch centres, the row
-- centred; each PadSet back from the riser's edge, PadD across, on the tread, facing out of the face.
local function pads(out: { PartSpec }, s: Side)
	local h = ST.PadW / 2
	for _, seg in segments(s) do
		local n = math.floor((seg[2] - seg[1] - ST.PadSpan) / ST.PadPitch) + 1
		local mid = (seg[1] + seg[2]) / 2
		for k = 1, n do
			local c = mid + (k - (n + 1) / 2) * ST.PadPitch
			for i = ST.PadTier, ST.Tiers do
				local d0 = ST.PadSet - front(i)
				local b = Room.faceBox(s.face, c - h, c + h, d0, d0 + ST.PadD, top(i), top(i) + ST.PadT)
				local p = piece(s.element, PART.Pad, ROLE.Oak, b, false, true)
				p.seat = true
				p.facing = s.face
				table.insert(out, p)
			end
		end
	end
end

local function boxOf(v: Room.Volume): Box
	return { x0 = v.x0, y0 = v.y0, z0 = v.z0, x1 = v.x1, y1 = v.y1, z1 = v.z1 }
end

-- b lies within v. Exact: a piece's bound on a keep-out's face is that face's own Kit expression.
local function inside(b: Box, v: Box): boolean
	return b.x0 >= v.x0 and b.y0 >= v.y0 and b.z0 >= v.z0 and b.x1 <= v.x1 and b.y1 <= v.y1 and b.z1 <= v.z1
end

-- The declared contacts past the steps' keep-out faces (design section 4's contacts), by part: how far such a piece
-- may stand out of its face beyond the steps' volume. The riser joints stand COPLANAR_SET proud of the first riser,
-- which is the keep-out's outer face, so their feet on tier 1 sit in gust-hall's court floor (it butts the riser),
-- buried in solid mass.
local PAST: { [string]: number } = { [PART.StepJoint] = D.COPLANAR_SET }

-- b less `past` on the side it faces out of (its face's outward side; S and E for completeness)
local function trimOut(b: Box, face: Face, past: number): Box
	local t = table.clone(b)
	if face == FACE.W then
		t.x0 += past
	elseif face == FACE.N then
		t.y1 -= past
	elseif face == FACE.S then
		t.y0 += past
	else
		t.x1 -= past
	end
	return t
end

-- The keep-outs: each piece inside one of the steps' own volumes (less a declared contact's stand-out) and clear of
-- every other one.
local function assertClear(specs: { PartSpec }, faceOf: { [string]: Face })
	local K = R.KeepOut
	local own: { [unknown]: boolean } = { [K.StepsW] = true, [K.StepsN] = true, [K.Plate] = true }
	local mine: { Box } = {}
	local others: { Room.Volume } = {}
	for _, v in Room.keepOuts() do
		if own[K[v.id]] == true then
			table.insert(mine, boxOf(v))
		else
			table.insert(others, v)
		end
	end
	for _, s in specs do
		local b = s.box
		assert(b ~= nil, "RoomSteps: " .. s.name .. " is not a box")
		local where = s.element .. "/" .. s.name
		local past: number?, face: Face? = PAST[s.name], faceOf[s.element]
		local held = false
		local kept: Box = b
		if past ~= nil and face ~= nil then
			kept = trimOut(b, face, past)
		end
		for _, v in mine do
			held = held or inside(kept, v)
		end
		assert(held, "RoomSteps: " .. where .. " is outside the steps' keep-outs")
		for _, v in others do
			assert(not Room.overlaps(b, boxOf(v)), "RoomSteps: " .. where .. " is in the keep-out " .. v.id)
		end
	end
end

function RoomSteps.steps(): { PartSpec }
	local out: { PartSpec } = {}
	local all = sides()
	local faceOf: { [string]: Face } = {}
	for _, s in all do
		faceOf[s.element] = s.face
		stone(out, s)
	end
	corners(out)
	for _, s in all do
		aisles(out, s)
		joints(out, s)
		pads(out, s)
	end
	assertClear(out, faceOf)
	return out
end

function RoomSteps.build(f: Instance): { Instance }
	return Room.write(f, RoomSteps.steps())
end

return table.freeze(RoomSteps)
