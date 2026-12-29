--!strict
-- Inner arm bearings in GUST metres. The side arms and north return seat
-- in the rotated core. The south leg fits below the first stair tread,
-- the gallery cradle and the lobby bridge, leaving the public route above.
local N = require("./DataCentreNative")
local L = require("./DataCentrePartitionLayout")
local W = require("./DataCentrePartitionWallLayout")
local C = require("./DataCentrePartitionCrossings")
local Services = require("./DataCentrePartitionServiceLayout")
local Deck = require("./DataCentreDeckLayout")
local D = require("./DataCentreKitDecks")
local K, P, A = N.Kit, N.P, N.Plan
local DETAIL = table.freeze({ decor = true, CastShadow = false })
local SIDES = table.freeze({ -1, 1 })
local rect = W.rect
local walk = A.walkwayLevels.top
local IRON = K.Room.Finish.Fixing
local CORE, SKIRT, COVER = "Core", "Skirt", "Cassette"
type Site = { parent: Instance, alongU: boolean, line: number, back: number, face: number, trim: number }

local function site(parent: Instance, alongU: boolean, line: number): Site
	return { parent = parent, alongU = alongU, line = line, back = W.Back, face = W.Face, trim = L.HalfDepth }
end

-- Seat the whole trimmed end, including the uphill arris, inside the core
-- shell. The selected polygon edge is in the same frame as the wall.
local function bearing(s: Site, edge: number, side: number): number
	local p, q = A.corePolygon[edge], A.corePolygon[edge % #A.corePolygon + 1]
	local i = if s.alongU then 1 else 2
	local j = 3 - i
	local slope = (q[i] - p[i]) / (q[j] - p[j])
	return p[i] + (s.line - p[j]) * slope - side * s.trim * math.abs(slope)
end

local function block(s: Site, name: string, r: L.Cut, near: number, far: number, finish: N.Finish, solid: boolean)
	local a, b = s.line + near, s.line + far
	local u, v = if s.alongU then r.lo else a, if s.alongU then a else r.lo
	local x, y = if s.alongU then r.hi else b, if s.alongU then b else r.hi
	local part = N.box(s.parent, name, u, v, r.bottom, x, y, r.top, finish, if solid then nil else DETAIL)
	if not solid then
		part.CanQuery = false
	end
end

-- Solid skirting continues the footing of the arms. The face is folded
-- at each bay seam and butts its neighbour at the operator and sleeve.
local function facing(s: Site, r: L.Cut)
	local start = r.bottom
	if start == 0 then
		start = W.Kick
		block(s, SKIRT, rect(r.lo, r.hi, 0, start), -s.trim, s.trim, P.Grate, true)
	end
	block(s, CORE, rect(r.lo, r.hi, start, r.top), -s.back, s.back, P.Black, true)
	local cap = if r.top == L.Top then W.BottomRail else 0
	for _, side in SIDES do
		local back = side * s.back
		if cap > 0 then
			block(s, "Coping", rect(r.lo, r.hi, r.top - cap, r.top), back, side * s.trim, P.Grate, false)
		end
		block(s, COVER, rect(r.lo, r.hi, start, r.top - cap), back, side * s.face, IRON, false)
	end
end

-- The drive and sleeve jambs close the edges of their own bays.
-- Keep the field folds continuous between those framed openings.
local function course(s: Site, r: L.Cut, openings: { L.Cut }?)
	local cuts: { L.Cut } = openings or {}
	for _, piece in W.outside(r, cuts) do
		facing(s, piece)
	end
	local bays = math.ceil((r.hi - r.lo) / W.Pitch)
	local pitch = (r.hi - r.lo) / bays
	local cap = if r.top == L.Top then W.BottomRail else 0
	for i = 1, bays - 1 do
		local x = r.lo + i * pitch
		local fold = rect(x - W.Joint / 2, x + W.Joint / 2, math.max(r.bottom, W.Kick), r.top - cap)
		local framed = false
		for _, cut in cuts do
			if cut.lo < fold.hi and cut.hi > fold.lo then
				framed = true
				break
			end
		end
		if not framed then
			for _, side in SIDES do
				block(s, "Fold", fold, side * s.face, side * s.trim, P.Grate, false)
			end
		end
	end
end

local function flank(parent: Instance, run: L.Run)
	local east = run.lo > 0
	local edge, side = if east then 2 else 4, if east then 1 else -1
	local tip = if east then run.lo else run.hi
	local function span(s: Site, bottom: number, top: number): L.Cut
		local seat = bearing(s, edge, side)
		return rect(math.min(tip, seat), math.max(tip, seat), bottom, top)
	end
	local upper = site(parent, true, run.line)
	local lower = site(parent, true, run.line + L.HalfDepth)
	lower.back, lower.face, lower.trim = W.LowBack, W.LowFace, W.LowSkirt
	local joint = L.Soffit - W.BottomRail
	course(lower, span(lower, 0, joint))
	block(upper, "OffsetSeat", span(upper, joint, L.Soffit), -upper.trim, L.HalfDepth + lower.trim, P.Grate, true)
	course(upper, span(upper, L.Soffit, L.Top))
end

local function north(parent: Instance, arm: L.Run)
	local s = site(parent, false, arm.line)
	local openings = W.openings(arm, Services.cuts(C.north))
	course(s, rect(bearing(s, 2, 1), arm.lo, 0, L.Top), openings)
end

-- The landing posts begin below the first tread. Seat the wall against
-- the posts at either end and against the actual tread between them.
local function stair(s: Site, start: number)
	local scale = N.MetresPerStud
	local flights = Deck.flights(A.landing, A.stairs, walk, K.Plan.STAIR_RISER * scale, K.Plan.CLEAR_AISLE * scale)
	local upper = flights[3]
	local base = Deck.guardPath(upper, flights[4], D.Newel)[1][2] - D.Plate
	local tread = upper.top - 1.5 * (upper.top - upper.bottom) / upper.steps
	local margin = (A.landing[3] - A.landing[1] - A.walkwayLevels.net) / 2
	local lo, hi = A.stairs[2] + margin, A.stairs[4] - margin
	course(s, rect(start, A.stairs[4], 0, base))
	block(s, "TreadSeat", rect(lo, hi, base, tread), -s.back, s.back, P.Grate, true)
end

local function south(parent: Instance, arm: L.Run)
	local s = site(parent, false, arm.line)
	stair(s, arm.hi)
	local aisle = site(parent, false, C.south.line)
	local turn = C.south.lo - 4 * L.HalfDepth -- two full sections clear of the drive
	local head = walk - D.CrossFlangeDrop - D.CrossFlangeDepth / 2
	local bridge = A.room[4]
	local shoulder = A.room[2]
	course(s, rect(A.stairs[4], shoulder, 0, W.Deck))
	course(s, rect(shoulder, turn, 0, head))
	-- A solid folded corner bridges the offset, keeping the west side
	-- of the engineering pair as the uninterrupted longitudinal route.
	local corner = site(parent, true, turn + W.Back)
	block(corner, "Return", rect(aisle.line - W.Back, s.line + W.Back, 0, head), -W.Back, W.Back, P.Grate, true)
	local cuts = W.openings(C.south, {})
	course(aisle, rect(turn + 2 * W.Back, bridge, 0, head), cuts)
	course(aisle, rect(bridge, bearing(aisle, 1, -1), 0, W.Deck))
end

-- Align the pocket pier with the local shaft. Cantilever the final
-- shoulder over the rear rack aisle, keeping the full aisle open.
local function pocket(parent: Instance)
	local run = C.stair
	local gate = run.gates[1]
	local s = site(parent, false, run.line)
	local shaft = K.DataCentre.LocalShaft
	local stop = gate.station + L.HalfPortal + L.HalfClear
	local cap = gate.floor - W.BottomRail
	course(s, rect(shaft[2], shaft[4], 0, cap))
	block(s, "PocketSeat", rect(A.stairs[4], stop, cap, gate.floor), -W.Back, W.Back, P.Grate, true)
end

local function build(parent: Instance)
	local shell, flush = K.chunk("Inner")
	for _, arm in L.runs do
		if arm.alongU then
			flank(shell, arm)
		elseif arm.lo > 0 then
			north(shell, arm)
		else
			south(shell, arm)
		end
	end
	pocket(shell)
	K.structural(shell)
	flush(parent)
end

return table.freeze({ build = build })
