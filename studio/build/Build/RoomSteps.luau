--!strict
-- The sitting steps of MOONLIGHT's room of GUST (brief 66 answers 21.18 and 21.23; docs/detail-notes/66/gust-room.html's
-- DATA, design sections 4 and 13: tier, corner, back, cheek, astep, sjoint, pad; and their near-view detail, design
-- section 15 and DATA.detail, brief 66 21.30): five tiers on the west face, wrapping onto the north face to the
-- corridor, with walking aisles, riser joints and the players' seat pads, and the lines, joints and cleats a close look
-- needs. Built in the Room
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
-- The near-view detail (Kit.Room.Detail's values; elements Kit.Room.Names.Model.StepsDetailW, StepsDetailN and
-- StepsDetailNW), each standing Kit.Room.Proud on its host, structure with no shadow, but the pads' cleats and lines
-- (not structure, decor: no collision or touch):
--   anose      a steel nosing line on each aisle step's tread, NoseBack from its edge, the aisle less Proud each end
--   tnose      a steel edge line on each tier segment's tread, NoseBack from its edge, the segment less Proud each end;
--              on each NW corner block a Kit.run of two round the corner (StepsDetailNW)
--   tjoint     a joint strip on the tread behind each riser joint, from behind the edge line (or behind the pad, where a
--              pad or its cleats stand on the line) to 2 Proud short of the riser behind
--   cheekjoint the bed joint between two cheek blocks on the cheek's outer face (the steps' open end)
--   padcleat   a steel cleat at each end of each pad, CleatIn inside its front and back, CleatH high
--   padline    the pad's board lines (Detail.Boards boards), Kit.Detail.SEAM_W wide on its top
-- Keep-outs come first: the runs and depths are the steps' keep-out volumes' own (Kit.Room.KeepOut.StepsW and StepsN,
-- and the Plate for the backing), and steps() asserts every piece inside one of them and clear of every other
-- keep-out (Room.keepOuts). The declared contacts past them (PAST): the riser joints' Proud face on tier 1, its foot in
-- gust-hall's court floor, and the cheek joints' Proud face past the steps' open end.
--   RoomSteps.steps() -> {Room.PartSpec}   -- the steps' specs (pure): elements Kit.Room.Names.Model.StepsW, StepsN,
--                                          -- StepsNW and the three StepsDetail ones
--   RoomSteps.Declared: {[string]: {by: number, open: boolean}}   -- the declared contacts (PAST), by part name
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

-- One face of the steps: its plate side, its element and its detail's, the run its tiers fill, its aisles' centres, its
-- cheek's span along the face, the plate side its cheek's outer face faces (the steps' open end) and that face's
-- joints' span along the face (Proud out of it), and its backing's run.
type Side = {
	face: Face,
	element: string,
	detail: string,
	run: Span,
	aisles: { number },
	cheek: Span,
	open: Face,
	cheekOut: Span,
	back: Span,
}

local RoomSteps = {}

local function sides(): { Side }
	return {
		{
			face = FACE.W,
			element = MODEL.StepsW,
			detail = MODEL.StepsDetailW,
			run = ST.WestRun,
			aisles = ST.WestAisles,
			cheek = { ST.WestRun[1] - ST.CheekW, ST.WestRun[1] },
			open = FACE.S,
			cheekOut = { ST.WestRun[1] - ST.CheekW - R.Proud, ST.WestRun[1] - ST.CheekW },
			back = ST.BackW,
		},
		{
			face = FACE.N,
			element = MODEL.StepsN,
			detail = MODEL.StepsDetailN,
			run = ST.NorthRun,
			aisles = ST.NorthAisles,
			cheek = { ST.NorthRun[2], ST.NorthRun[2] + ST.CheekW },
			open = FACE.E,
			cheekOut = { ST.NorthRun[2] + ST.CheekW, ST.NorthRun[2] + ST.CheekW + R.Proud },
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

-- a detail piece: structure with no shadow, or a decor one (the pads' cleats and lines: not structure, no collision)
local function detail(element: string, name: string, role: Role, b: Box): PartSpec
	return piece(element, name, role, b, true, false)
end
local function decor(element: string, name: string, b: Box): PartSpec
	local p = piece(element, name, ROLE.Steel, b, false, false)
	p.decor = true
	return p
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
-- less Proud at each end, Proud of it.
local function joints(out: { PartSpec }, s: Side)
	local h, set = R.JointW / 2, R.Proud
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

-- The pads' centres in a tier segment of length L: floor((L - PadSpan) / PadPitch) + 1 at PadPitch centres, the row
-- centred.
local function padCentres(seg: Span): { number }
	local n = math.floor((seg[2] - seg[1] - ST.PadSpan) / ST.PadPitch) + 1
	local mid = (seg[1] + seg[2]) / 2
	local out: { number } = {}
	for k = 1, n do
		table.insert(out, mid + (k - (n + 1) / 2) * ST.PadPitch)
	end
	return out
end

-- The seat pads: in each tier segment at padCentres; each PadSet back from the riser's edge, PadD across, on the tread,
-- facing out of the face.
local function pads(out: { PartSpec }, s: Side)
	local h = ST.PadW / 2
	for _, seg in segments(s) do
		for _, c in padCentres(seg) do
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

-- anose: on each aisle step's tread, NoseBack back from its edge, JointW wide, the aisle's width less Proud each end.
local function aisleNoses(out: { PartSpec }, s: Side)
	local h, set, w, back = ST.AisleW / 2, R.Proud, R.JointW, R.Detail.NoseBack
	for _, c in s.aisles do
		for j = 1, ST.AisleSteps do
			local d0, z = back - (ST.AisleFront0 - ST.AisleTread * j), ST.Base + ST.AisleRise * j
			local b = Room.faceBox(s.face, c - h + set, c + h - set, d0, d0 + w, z, z + set)
			table.insert(out, detail(s.detail, PART.AisleNose, ROLE.Steel, b))
		end
	end
end

-- tnose: on each tier segment's tread, NoseBack back from its edge, JointW wide, the segment less Proud each end.
local function tierNoses(out: { PartSpec }, s: Side)
	local set, w, back = R.Proud, R.JointW, R.Detail.NoseBack
	for i = 1, ST.Tiers do
		local d0, z = back - front(i), top(i)
		for _, seg in segments(s) do
			local b = Room.faceBox(s.face, seg[1] + set, seg[2] - set, d0, d0 + w, z, z + set)
			table.insert(out, detail(s.detail, PART.TierNose, ROLE.Steel, b))
		end
	end
end

-- tnose on each NW corner block: a Kit.run of two round the corner, on the west and north edge lines produced, from
-- Proud past the west segments' end to Proud short of the north segments' start; the west member runs through.
local function cornerNoses(out: { PartSpec })
	local p, set, w = Plan.PLATE, R.Proud, R.JointW
	for i = 1, ST.Tiers do
		local d, z = R.Detail.NoseBack + w / 2 - front(i), top(i)
		local turn = Room.facePoint(FACE.N, d, d)
		table.insert(out, {
			element = MODEL.StepsDetailNW,
			name = PART.TierNose,
			role = ROLE.Steel,
			shadow = false,
			structural = true,
			run = {
				points = { Room.facePoint(FACE.W, p + set, d), turn, Room.facePoint(FACE.N, -set, d) },
				section = { across = w, z0 = z, z1 = z + set },
				opts = {},
			},
		})
	end
end

-- tjoint: on each riser joint's line, a strip on the tread behind it, from Proud behind the edge line (or behind the
-- pad, on a tier with pads where a pad or its cleats stand on the line) to 2 Proud short of the riser behind (its
-- joint's Proud face).
local function treadJoints(out: { PartSpec }, s: Side)
	local h, set = R.JointW / 2, R.Proud
	local nose = R.Detail.NoseBack + R.JointW + set
	local behindPad = ST.PadSet + ST.PadD + set
	local reach = ST.PadW / 2 + R.Detail.CleatT
	for _, seg in segments(s) do
		local centres = padCentres(seg)
		for _, a in Room.lines(R.Joint.Origin, ST.JointPitch, seg[1] + h, seg[2] - h) do
			local onPad = false
			for _, c in centres do
				onPad = onPad or (a + h > c - reach and a - h < c + reach)
			end
			for i = 1, ST.Tiers do
				local back = if onPad and i >= ST.PadTier then behindPad else nose
				local b =
					Room.faceBox(s.face, a - h, a + h, back - front(i), -front(i + 1) - 2 * set, top(i), top(i) + set)
				table.insert(out, detail(s.detail, PART.TreadJoint, ROLE.Joint, b))
			end
		end
	end
end

-- cheekjoint: the bed joint on each cheek block's top but the last, JointW high, on the cheek's outer face from Proud
-- behind the upper block's front to Proud short of the plate edge.
local function cheekJoints(out: { PartSpec }, s: Side)
	local h, set = R.JointW / 2, R.Proud
	for i = 1, ST.Tiers - 1 do
		local z = top(i) + ST.CheekUp
		local b = Room.faceBox(s.face, s.cheekOut[1], s.cheekOut[2], set - front(i + 1), -set, z - h, z + h)
		table.insert(out, detail(s.detail, PART.CheekJoint, ROLE.Joint, b))
	end
end

-- padcleat and padline: a cleat against each end of each pad, and the lines between its boards on its top, the pad's
-- length less Proud each end.
local function padDetail(out: { PartSpec }, s: Side)
	local h, set, DT, seam = ST.PadW / 2, R.Proud, R.Detail, D.SEAM_W / 2
	for _, seg in segments(s) do
		for _, c in padCentres(seg) do
			for i = ST.PadTier, ST.Tiers do
				local d0 = ST.PadSet - front(i)
				for _, a in { { c - h - DT.CleatT, c - h }, { c + h, c + h + DT.CleatT } } do
					local d1 = d0 + ST.PadD - DT.CleatIn
					local b = Room.faceBox(s.face, a[1], a[2], d0 + DT.CleatIn, d1, top(i), top(i) + DT.CleatH)
					table.insert(out, decor(s.detail, PART.PadCleat, b))
				end
				local z = top(i) + ST.PadT
				for k = 1, DT.Boards - 1 do
					local d = d0 + ST.PadD * k / DT.Boards
					local b = Room.faceBox(s.face, c - h + set, c + h - set, d - seam, d + seam, z, z + set)
					table.insert(out, decor(s.detail, PART.PadLine, b))
				end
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

-- The declared contacts past the steps' keep-out faces (design sections 4 and 15's contacts), by part: how far such a
-- piece may stand out beyond the steps' volume, and whether out of its side's face (false) or its open end (true). The
-- riser joints stand Proud of the first riser, which is the keep-out's outer face, so their feet on tier 1 sit in
-- gust-hall's court floor (it butts the riser), buried in solid mass; the cheek joints stand Proud of the cheek's outer
-- face, the keep-out's end face, above gust-hall's paving.
type Past = { by: number, open: boolean }
local PAST: { [string]: Past } = {
	[PART.StepJoint] = { by = R.Proud, open = false },
	[PART.CheekJoint] = { by = R.Proud, open = true },
}
RoomSteps.Declared = table.freeze(PAST)

-- The keep-outs: each piece inside one of the steps' own volumes (less a declared contact's stand-out) and clear of
-- every other one.
local function assertClear(specs: { PartSpec }, sideOf: { [string]: Side })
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
		local where = s.element .. "/" .. s.name
		local past: Past?, side: Side? = PAST[s.name], sideOf[s.element]
		for _, b in Room.bounds(s) do
			local held = false
			local kept: Box = b
			if past ~= nil and side ~= nil then
				kept = Room.outward(b, if past.open then side.open else side.face, -past.by)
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
end

function RoomSteps.steps(): { PartSpec }
	local out: { PartSpec } = {}
	local all = sides()
	local sideOf: { [string]: Side } = {}
	for _, s in all do
		sideOf[s.element] = s
		sideOf[s.detail] = s
		stone(out, s)
	end
	corners(out)
	for _, s in all do
		aisles(out, s)
		joints(out, s)
		pads(out, s)
	end
	for _, s in all do
		aisleNoses(out, s)
		tierNoses(out, s)
		treadJoints(out, s)
		cheekJoints(out, s)
		padDetail(out, s)
	end
	cornerNoses(out)
	assertClear(out, sideOf)
	return out
end

function RoomSteps.build(f: Instance): { Instance }
	return Room.write(f, RoomSteps.steps())
end

return table.freeze(RoomSteps)
