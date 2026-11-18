-- Offline tests for brief 24 items 3, 4, 5 and 7: NpcManners (keep right, the wall buffer, avoidance, crowd mode and
-- its zones, world boxes and plate boxes on the building frame),
-- NpcFormation (a walking party's slots), NpcParty's pace (the members' own speeds), NpcWalk's pure walking rules (the sight-gated lookahead, progress, the
-- room gate for a steered target) and its counts (WalkStats). Run from the repo root:
--     luau studio/npc/tests/steer.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's), and every expected value is worked by hand, so the expectations don't move when Kit
-- is tuned.
local NpcManners = require("../NpcManners")
local BuildingFrame = require("../../build/BuildingFrame")
local NpcFormation = require("../NpcFormation")
local NpcWalk = require("../NpcWalk")
local WalkStats = require("../WalkStats")
local NpcParty = require("../NpcParty")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local EPS = 1e-9

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- the manners' values: a body 2 wide, a 2-stud buffer, shoulders 1 apart passing (Pass 3, KeepRight 1.5), 8 ahead
local M = {
	Body = 1,
	WallBuffer = 2,
	KeepRight = 1.5,
	Pass = 3,
	Look = 8,
	Moving = 0.5,
	Cone = 0.5,
	YieldSlow = 0.5,
	Contact = 2.25,
}
-- the same with the path agent's half-width (2) as the body
local AGENT = table.clone(M)
AGENT.Body = 2

-- a walker at (0, 0) heading world -Z (plan north) at 8: its right is world +X
local function north(extra)
	local me = { x = 0, z = 0, dx = 0, dz = -1, speed = 8, carry = false }
	for k, v in extra or {} do
		me[k] = v
	end
	return me
end

-- ---------------------------------------------------------------- NpcManners: lanes and the buffer
test("right: facing north (world -Z) the right is east (+X); facing east it is south (+Z)", function()
	local rx, rz = NpcManners.right(0, -1)
	near(rx, 1, "north's right x")
	near(rz, 0, "north's right z")
	rx, rz = NpcManners.right(1, 0)
	near(rx, 0, "east's right x")
	near(rz, 1, "east's right z")
end)

test("lane: in the open KeepRight to the walker's right of the path's line (positive)", function()
	near(NpcManners.lane(0, nil, nil, M, false), 1.5, "open lane")
	-- one wall far on the left only: still the path's line plus KeepRight
	near(NpcManners.lane(0, 5, nil, M, false), 1.5, "one wall")
end)

test("lane: in a 12-wide hall KeepRight right of the hall's centre, wherever the walker stands", function()
	-- walls at -6 and +6 of the path's line
	near(NpcManners.lane(0, 6, 6, M, false), 1.5, "on the line")
	-- the walker 2 right of the line: left 8, right 4, the same walls
	near(NpcManners.lane(2, 8, 4, M, false), 1.5, "off the line")
	-- a hall off the path's line: walls at -2 and +10, centre 4
	near(NpcManners.lane(0, 2, 10, M, false), 5.5, "centre 4")
end)

test("lane: clamped by the clearance: an 8-wide way leaves 1 right of centre with the 2-stud buffer", function()
	-- walls at -4 and +4: a body's centre within -4 + 1 + 2 = -1 and 4 - 1 - 2 = 1
	near(NpcManners.lane(0, 4, 4, M, false), 1, "8 wide")
	local lo, hi = NpcManners.band(0, 4, 4, M, true)
	near(lo, -1, "lo")
	near(hi, 1, "hi")
end)

test("buffer: shrinks to fit a 6-wide aisle with the path agent, never closing the route", function()
	near(NpcManners.buffer(6, M), 2, "body 1: 3 - 1 = 2, the full buffer")
	near(NpcManners.buffer(6, AGENT), 1, "agent 2: 3 - 2 = 1")
	near(NpcManners.buffer(12, AGENT), 2, "a 12 route keeps the full buffer")
	-- the agent in the 6 aisle stands at its middle, 1 off each wall's buffer
	local lo, hi = NpcManners.band(0, 3, 3, AGENT, true)
	near(lo, 0, "lo")
	near(hi, 0, "hi")
	near(NpcManners.lane(0, 3, 3, AGENT, false), 0, "no keep-right in a 6 aisle with the agent")
	-- the body alone (no buffer: a sidestep's band) has 2 either way
	lo, hi = NpcManners.band(0, 3, 3, M, false)
	near(lo, -2, "unbuffered lo")
	near(hi, 2, "unbuffered hi")
end)

test("buffer: UMBRA's 3-wide aisles: the buffer and the lane go to 0, the walker on the aisle's middle", function()
	near(NpcManners.buffer(3, M), 0.5, "body 1: 1.5 - 1")
	local umbra = table.clone(M)
	umbra.Body = 1.5
	near(NpcManners.buffer(3, umbra), 0, "AgentRadiusUmbra 1.5: none left")
	near(NpcManners.lane(0, 1.5, 1.5, umbra, false), 0, "lane 0")
	-- narrower than the body: the middle, not an empty band
	local lo, hi = NpcManners.band(0.5, 1, 1, AGENT, false)
	near(lo, 0.5, "lo at the middle")
	near(hi, 0.5, "hi at the middle")
end)

test("lane: a party's span to the leader's left moves the leader right so the whole party keeps right", function()
	-- open: KeepRight + half of 2.5
	near(NpcManners.lane(0, nil, nil, M, false, 2.5), 2.75, "open")
	-- 8 wide: the leader at the band's right edge, 1
	near(NpcManners.lane(0, 4, 4, M, false, 2.5), 1, "8 wide")
end)

-- ---------------------------------------------------------------- NpcManners: avoidance
test("avoid: head-on pair each sidestep right by half a pass, left shoulder to left shoulder", function()
	-- A at (0, 0) north; B at (0, -5) coming south at 8
	local a = NpcManners.avoid(north(), { { x = 0, z = -5, vx = 0, vz = 8 } }, M)
	near(a.side, 1.5, "A steps right (world +X)")
	near(a.slow, 1, "A keeps its pace")
	eq(a.kind, "sidestep", "A's kind")
	eq(a.oncoming, true, "A sees B coming")
	-- B at (0, -5) heading south (world +Z): its right is world -X; A is 5 ahead of it
	local b = NpcManners.avoid(
		{ x = 0, z = -5, dx = 0, dz = 1, speed = 8, carry = false },
		{ { x = 0, z = 0, vx = 0, vz = -8 } },
		M
	)
	near(b.side, 1.5, "B steps its right (world -X)")
	-- A ends at x +1.5, B at x -1.5: 3 apart (Pass), B on A's left (west)
	local rx = NpcManners.right(0, 1)
	near(0 + 1.5 - (0 + b.side * rx), 3, "their centres a pass apart")
end)

test("avoid: overtaking a slower walker slows to its pace rather than shoving", function()
	-- C at (0, -4) going north at 4
	local a = NpcManners.avoid(north(), { { x = 0, z = -4, vx = 0, vz = -4 } }, M)
	near(a.slow, 0.5, "4 of 8")
	near(a.side, 0, "no sidestep")
	eq(a.kind, "follow", "kind")
	-- not when it is faster or out of the way
	near(NpcManners.avoid(north(), { { x = 0, z = -4, vx = 0, vz = -9 } }, M).slow, 1, "faster ahead")
	near(NpcManners.avoid(north(), { { x = 3, z = -4, vx = 0, vz = -4 } }, M).slow, 1, "a pass to the side")
	near(NpcManners.avoid(north(), { { x = 0, z = -9, vx = 0, vz = -4 } }, M).slow, 1, "past Look")
end)

test("avoid: a carrier keeps its pace and lane while the other yields", function()
	local carrier = NpcManners.avoid(north({ carry = true }), { { x = 0, z = -5, vx = 0, vz = 8 } }, M)
	near(carrier.side, 0, "the carrier keeps its lane")
	near(carrier.slow, 1, "the carrier keeps its pace")
	-- the other walker, facing the carrier coming at it
	local other = NpcManners.avoid(north(), { { x = 0, z = -5, vx = 0, vz = 8, carry = true } }, M)
	near(other.side, 3, "the whole pass to its right")
	near(other.slow, 0.5, "YieldSlow")
	eq(other.kind, "yield", "kind")
	-- a carrier never slows behind a slower walker
	near(NpcManners.avoid(north({ carry = true }), { { x = 0, z = -4, vx = 0, vz = -4 } }, M).slow, 1, "no follow")
	-- a carrier coming up behind: step right without slowing
	local ahead = NpcManners.avoid(north(), { { x = 0, z = 4, vx = 0, vz = -8, carry = true } }, M)
	near(ahead.side, 3, "aside for the carrier behind")
	near(ahead.slow, 1, "no slowing")
	eq(ahead.kind, "yield", "kind")
end)

test("avoid: seated and busy bodies are static obstacles: round them, keeping right unless they stand right", function()
	-- busy at 0.5 right, 4 ahead: pass on its left, to lat 0.5 - 3
	local a = NpcManners.avoid(north(), { { x = 0.5, z = -4, vx = 0, vz = 0, still = true } }, M)
	near(a.side, -2.5, "left of a body on the right")
	near(a.slow, 1, "no slowing for furniture")
	eq(a.kind, "sidestep", "kind")
	-- seated at 1 left: pass on its right
	near(NpcManners.avoid(north(), { { x = -1, z = -4, vx = 0, vz = 0, still = true } }, M).side, 2, "right")
	-- dead ahead: right (keep right)
	near(NpcManners.avoid(north(), { { x = 0, z = -4, vx = 0, vz = 0, still = true } }, M).side, 3, "ahead")
	-- a still flag wins over a body's drift (a seated body swaying): still, not a walker going the same way
	near(NpcManners.avoid(north(), { { x = 0, z = -4, vx = 0, vz = -3, still = true } }, M).slow, 1, "no follow")
	-- a carrier too goes round furniture
	near(NpcManners.avoid(north({ carry = true }), { { x = 0, z = -4, still = true } }, M).side, 3, "carrier")
end)

test("steer: a blocked sidestep falls back to the plain path; an open one is taken", function()
	-- a sidestep of 1.5 in a band of +-0.5: cut by 1, more than half: the path's line
	local t, blocked = NpcManners.steer(0, 1.5, -0.5, 0.5)
	near(t, 0, "plain path")
	eq(blocked, true, "blocked")
	t, blocked = NpcManners.steer(0, 1.5, -2, 2)
	near(t, 1.5, "taken")
	eq(blocked, false, "open")
	-- the lane alone is clamped, never blocked
	t, blocked = NpcManners.steer(1.5, 0, -1, 1)
	near(t, 1, "lane clamped")
	eq(blocked, false, "a lane is not a sidestep")
	-- a sidestep cut by under half is kept, clamped: 1 of 1.5
	t, blocked = NpcManners.steer(0, 1.5, -1, 1)
	near(t, 1, "cut by a third")
	eq(blocked, false, "kept")
end)

test("crowd mode: no keep-right, no wide buffer; avoidance only keeps bodies apart", function()
	near(NpcManners.lane(0, nil, nil, M, true), 0, "open: the path's line")
	near(NpcManners.lane(0, 6, 6, M, true), 0, "hall: the path's line, not right of centre")
	-- 1.5 off a wall on the left: the buffered lane would hold 1 + 2 off it; crowd mode keeps the line
	near(NpcManners.lane(0, 1.5, 10, M, true), 0, "close to a wall")
	near(NpcManners.lane(0, 1.5, 10, M, false), 5.75, "the same way out of crowd mode: centre 4.25 + 1.5")
	-- an oncoming walker 5 ahead: nothing (no keep-right pass)
	local a = NpcManners.avoid(north(), { { x = 0, z = -5, vx = 0, vz = 8 } }, M, true)
	near(a.side, 0, "no pass")
	near(a.slow, 1, "no slowing")
	-- a body 2 ahead and 0.5 right: just enough aside, to lat 0.5 - 2.25, never slowing (a carrier included)
	a = NpcManners.avoid(north(), { { x = 0.5, z = -2, vx = 0, vz = 8, carry = true } }, M, true)
	near(a.side, -1.75, "apart")
	near(a.slow, 1, "no yield in a crowd")
end)

test("inZone: a point in a crowd zone's world box names it; outside, nil", function()
	local zones = { { name = "Street", min = { X = 0, Y = -2, Z = -10 }, max = { X = 10, Y = 16, Z = 0 } } }
	local function at(x: number, y: number, z: number)
		return NpcManners.inZone(zones, { X = x, Y = y, Z = z }, function()
			return { X = 1e9, Y = 1e9, Z = 1e9 }
		end)
	end
	eq(at(5, 0, -5), "Street", "inside")
	eq(at(11, 0, -5), nil, "east of it")
	eq(at(5, 20, -5), nil, "above it")
	eq(
		NpcManners.inZone({}, { X = 5, Y = 0, Z = -5 }, function()
			return { X = 5, Y = 0, Z = -5 }
		end),
		nil,
		"no zones"
	)
end)

-- a plate box (plan x 0..10, y 0..10, z -2..16) on its zone's frame: a world point is taken into that frame's plate
-- (BuildingFrame.worldToPlate) and tested there, so the box turns and rises with the frame; two zones on two frames
-- (the Building's turn and the G hall's) each take the point into their own
local IDENTITY = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 }
local TURNED = { plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
local HALL = { plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -60.928, y0 = -1999.8 }
-- a world point's plate terms in each zone's frame, as NpcSense.crowdAt gives them
local function plateIn(wx: number, wy: number, wz: number)
	return function(frame)
		local px, py, pz = BuildingFrame.worldToPlate(frame, wx, wy, wz)
		return { X = px, Y = py, Z = pz }
	end
end
test(
	"inZone: a zone's plate box holds a point by its plate terms on the zone's frame, at the identity and turned frames",
	function()
		for _, frame in { IDENTITY, TURNED, HALL } do
			local zones = {
				{ name = "Eclipse", frame = frame, min = { X = 0, Y = 0, Z = -2 }, max = { X = 10, Y = 10, Z = 16 } },
			}
			local function zoneAt(x: number, y: number, z: number): string?
				local wx, wy, wz = BuildingFrame.plateToWorld(frame, x, y, z)
				return NpcManners.inZone(zones, { X = wx, Y = wy, Z = wz }, plateIn(wx, wy, wz))
			end
			eq(zoneAt(5, 5, 0), "Eclipse", "inside")
			eq(zoneAt(9.9, 0.1, 15.9), "Eclipse", "inside, near a corner")
			eq(zoneAt(11, 5, 0), nil, "east of it")
			eq(zoneAt(5, -1, 0), nil, "south of it")
			eq(zoneAt(5, 5, 17), nil, "above it")
		end
		-- at the identity the plate point is the world point's (x, -z) and its height: the world box Kit.world gave
		local wx, wy, wz = BuildingFrame.plateToWorld(IDENTITY, 5, 5, 0)
		eq(wx == 5 and wy == 0 and wz == -5, true, "the identity's world point")
		-- a point inside the G hall's box is outside the Building's: each zone reads it through its own frame
		local zones = {
			{ name = "Building", frame = TURNED, min = { X = 0, Y = 0, Z = -2 }, max = { X = 10, Y = 10, Z = 16 } },
			{ name = "Hall", frame = HALL, min = { X = 0, Y = 0, Z = -2 }, max = { X = 10, Y = 10, Z = 16 } },
		}
		local hx, hy, hz = BuildingFrame.plateToWorld(HALL, 5, 5, 0)
		eq(NpcManners.inZone(zones, { X = hx, Y = hy, Z = hz }, plateIn(hx, hy, hz)), "Hall", "the hall's point")
		local tx, ty, tz = BuildingFrame.plateToWorld(TURNED, 5, 5, 0)
		eq(
			NpcManners.inZone(zones, { X = tx, Y = ty, Z = tz }, plateIn(tx, ty, tz)),
			"Building",
			"the Building's point"
		)
		-- the turned frame's world point of the plate's (5, 5) lies outside the plate box's own numbers
		eq(
			NpcManners.inZone(zones, { X = tx, Y = 12, Z = tz }, function()
				return { X = tx, Y = 12, Z = tz }
			end),
			nil,
			"world numbers miss it"
		)
	end
)

-- ---------------------------------------------------------------- NpcFormation
local F = {
	Cols = 3,
	Pair = 2.5,
	RowGap = 3,
	Step = 2.5,
	Body = 2,
	Margin = 0.5,
	StaggerMin = 1,
	Staggered = 5,
	Jitter = { 0.3, 0.5 },
	LagMax = 0.4,
}
local OPEN = 12

local function sameSlots(slots, expected, what)
	eq(#slots, #expected, what .. ": count")
	for i, e in expected do
		near(slots[i].side, e[1], what .. ": slot " .. i .. " side")
		near(slots[i].back, e[2], what .. ": slot " .. i .. " back")
	end
end

test("rows: as even as they go, fuller first", function()
	eq(table.concat(NpcFormation.rows(5, 3), ","), "3,2", "5 by 3")
	eq(table.concat(NpcFormation.rows(4, 3), ","), "2,2", "4 by 3")
	eq(table.concat(NpcFormation.rows(7, 3), ","), "3,2,2", "7 by 3")
	eq(table.concat(NpcFormation.rows(6, 2), ","), "2,2,2", "6 by 2")
	eq(table.concat(NpcFormation.rows(3, 2), ","), "2,1", "3 by 2")
end)

test("layout in the open: 2 side by side, 3 abreast, 4 two pairs, 5 and 6 staggered rows", function()
	local slots, kind, cols = NpcFormation.layout(2, OPEN, F)
	sameSlots(slots, { { 0, 0 }, { -2.5, 0 } }, "2")
	eq(kind, "rows", "2's kind")
	eq(cols, 2, "2 abreast")
	slots, _, cols = NpcFormation.layout(3, OPEN, F)
	sameSlots(slots, { { 0, 0 }, { -2.5, 0 }, { -5, 0 } }, "3")
	eq(cols, 3, "3 abreast")
	slots, _, cols = NpcFormation.layout(4, OPEN, F)
	sameSlots(slots, { { 0, 0 }, { -2.5, 0 }, { 0, 3 }, { -2.5, 3 } }, "4")
	eq(cols, 2, "4: pairs")
	slots = NpcFormation.layout(5, OPEN, F)
	sameSlots(slots, { { 0, 0 }, { -2.5, 0 }, { -5, 0 }, { -1.25, 3 }, { -3.75, 3 } }, "5")
	slots = NpcFormation.layout(6, OPEN, F)
	sameSlots(slots, { { 0, 0 }, { -2.5, 0 }, { -5, 0 }, { -1.25, 3 }, { -3.75, 3 }, { -6.25, 3 } }, "6")
	near(NpcFormation.span(slots), 6.25, "6's span")
end)

test("layout narrows: 3 abreast, then a pair and a third a step behind, then a stagger, then single file", function()
	-- 7 wide: 3 abreast needs 5 + 2 + 1 = 8; a pair 2.5 + 2 + 1 = 5.5
	local slots, kind = NpcFormation.layout(3, 7, F)
	sameSlots(slots, { { 0, 0 }, { -2.5, 0 }, { -1.25, 3 } }, "3 in 7")
	eq(kind, "rows", "7's kind")
	-- 5 wide: a file shifted 5 - 2 - 1 = 2
	slots, kind = NpcFormation.layout(3, 5, F)
	sameSlots(slots, { { 0, 0 }, { -2, 2.5 }, { 0, 5 } }, "3 in 5")
	eq(kind, "file", "5's kind")
	-- 3.5 wide: a shift of 0.5 is under StaggerMin: single file
	slots = NpcFormation.layout(3, 3.5, F)
	sameSlots(slots, { { 0, 0 }, { 0, 2.5 }, { 0, 5 } }, "3 in 3.5")
	-- 6 in 7: rows of 2, the middle row staggered half a pair
	slots = NpcFormation.layout(6, 7, F)
	sameSlots(slots, { { 0, 0 }, { -2.5, 0 }, { -1.25, 3 }, { -3.75, 3 }, { 0, 6 }, { -2.5, 6 } }, "6 in 7")
	-- an aisle of 6 still holds two pairs; 5 does not hold a pair
	sameSlots(NpcFormation.layout(4, 6, F), { { 0, 0 }, { -2.5, 0 }, { 0, 3 }, { -2.5, 3 } }, "4 in 6")
	sameSlots(NpcFormation.layout(2, 5, F), { { 0, 0 }, { -2, 2.5 } }, "2 in 5")
end)

test("layout widens again after a narrow place: the same width gives the same layout", function()
	local before = NpcFormation.layout(4, OPEN, F)
	local narrow, kind = NpcFormation.layout(4, 3, F)
	eq(kind, "file", "narrow")
	near(NpcFormation.span(narrow), 0, "single file in 3")
	sameSlots(NpcFormation.layout(4, OPEN, F), { { 0, 0 }, { -2.5, 0 }, { 0, 3 }, { -2.5, 3 } }, "after")
	eq(#before, 4, "before")
end)

test("slots: the leader's is bare; each other's jitter is 0.3 to 0.5; no two closer than a body's width", function()
	for n = 2, 6 do
		for _, width in { OPEN, 7, 6, 5, 4, 3.5, 3 } do
			for seed = 1, 25 do
				local bare = NpcFormation.layout(n, width, F)
				local slots = NpcFormation.slots(n, width, seed, F)
				local what = string.format("n %d width %s seed %d", n, tostring(width), seed)
				near(slots[1].side, 0, what .. ": leader side")
				near(slots[1].back, 0, what .. ": leader back")
				near(slots[1].lag, 0, what .. ": leader lag")
				for i = 2, n do
					local j = math.sqrt((slots[i].side - bare[i].side) ^ 2 + (slots[i].back - bare[i].back) ^ 2)
					truthy(j >= 0.3 - EPS and j <= 0.5 + EPS, what .. ": jitter " .. j .. " of slot " .. i)
					truthy(slots[i].lag >= 0 and slots[i].lag <= 0.4, what .. ": lag " .. slots[i].lag)
					for k = 1, i - 1 do
						local d = math.sqrt((slots[i].side - slots[k].side) ^ 2 + (slots[i].back - slots[k].back) ^ 2)
						truthy(d >= 2 - EPS, what .. ": slots " .. k .. " and " .. i .. " only " .. d .. " apart")
					end
				end
			end
		end
	end
end)

test("slots: seeded: the same seed gives the same slots and lags, another seed others", function()
	local a = NpcFormation.slots(4, OPEN, 7, F)
	local b = NpcFormation.slots(4, OPEN, 7, F)
	local c = NpcFormation.slots(4, OPEN, 8, F)
	local differs = false
	for i = 1, 4 do
		eq(a[i].side, b[i].side, "side " .. i)
		eq(a[i].back, b[i].back, "back " .. i)
		eq(a[i].lag, b[i].lag, "lag " .. i)
		differs = differs or a[i].side ~= c[i].side or a[i].lag ~= c[i].lag
	end
	truthy(differs, "seed 8 differs from seed 7")
	-- the lags do not depend on the width (a member trails by the same lag as the party narrows)
	local narrow = NpcFormation.slots(4, 3, 7, F)
	for i = 1, 4 do
		eq(narrow[i].lag, a[i].lag, "lag " .. i .. " at 3 wide")
	end
end)

-- ---------------------------------------------------------------- NpcWalk: the sight-gated lookahead (item 3)
local WALK = { WaypointLookahead = 4, WaypointReach = 2, ProgressMin = 1, StandStep = 0.5, AgentRadius = 2 }

local function pt(x, z)
	return { Position = { X = x, Y = 0, Z = z } }
end

-- whether segment a-b crosses segment c-d (flat)
local function crosses(a, b, c, d)
	local function side(p, q, r)
		return (q.X - p.X) * (r.Z - p.Z) - (q.Z - p.Z) * (r.X - p.X)
	end
	return side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0
end

-- the stair's east outer guard: glass along world x 88.15 from z -99 to -90
local GUARD = { { X = 88.15, Z = -99 }, { X = 88.15, Z = -90 } }

local function seesFrom(at)
	return function(p)
		return not crosses(at, p, GUARD[1], GUARD[2])
	end
end

-- the stair foot's waypoint west of the guard and the aisle's east of it, 4.1 apart
local POINTS = { pt(86, -100), pt(86.5, -96), pt(90.5, -95), pt(94, -95) }

test("advance: a waypoint whose next is behind the guard is held while within the lookahead", function()
	local at = { X = 86.4, Z = -98.5 }
	local index, held = NpcWalk.advance(POINTS, 2, at, WALK, seesFrom(at))
	eq(index, 2, "held on the stair foot's waypoint")
	eq(held, true, "held for sight")
	-- the same walker with no guard moves on (the old rule, by distance alone)
	index, held = NpcWalk.advance(POINTS, 2, at, WALK, function()
		return true
	end)
	eq(index, 3, "moves on in sight")
	eq(held, false, "not held")
end)

test("advance: within WaypointReach of the held waypoint it moves on (round the guard's end, as planned)", function()
	local at = { X = 86.5, Z = -96.5 }
	local index, held = NpcWalk.advance(POINTS, 2, at, WALK, seesFrom(at))
	eq(index, 3, "moved on")
	eq(held, false, "not held")
end)

test("advance: past the lookahead nothing is cast and nothing moves on", function()
	local casts = 0
	local index = NpcWalk.advance(POINTS, 2, { X = 80, Z = -96 }, WALK, function()
		casts += 1
		return true
	end)
	eq(index, 2, "stays")
	eq(casts, 0, "no ray")
end)

-- ---------------------------------------------------------------- NpcWalk: progress
test("progress: a walker pressed on the guard whose waypoint moves on makes none, so it reaches StuckTime", function()
	local st, last = {}, 0
	local tick, stuckTime = 0.2, 8
	-- every third update the index moves on (at WaypointReach of the held one), the walker pressed in place:
	-- 2.5 from each new waypoint, 20 from its goal
	for k = 0, 60 do
		local index = 2 + k // 3
		if NpcWalk.progress(st, index, 2.5, 20, WALK) then
			last = k * tick
		end
	end
	eq(last, 0, "never progressed")
	truthy(60 * tick - last > stuckTime, "past StuckTime")
end)

test("progress: walking on gains (closer to its waypoint), and so does a detour away from the goal", function()
	local st = {}
	eq(NpcWalk.progress(st, 2, 8, 30, WALK), false, "a plan's first update sets the baselines")
	eq(NpcWalk.progress(st, 2, 6.4, 30, WALK), true, "1.6 closer to its waypoint")
	-- a path walking away from the goal round a wall: the waypoint nearer, the goal further
	eq(NpcWalk.progress(st, 2, 4.8, 31, WALK), true, "detour")
	-- a new waypoint alone: none
	eq(NpcWalk.progress(st, 3, 7, 31, WALK), false, "new waypoint")
	-- closer to the goal by ProgressMin since the last progress (30): none at 29.5, some at 28.9
	eq(NpcWalk.progress(st, 3, 7, 29.5, WALK), false, "half a stud")
	eq(NpcWalk.progress(st, 3, 7, 28.9, WALK), true, "1.1 nearer the goal")
end)

-- ---------------------------------------------------------------- NpcWalk: the room gate (item 4)
-- the main floor's vase plinths along the stair well's north edge: 2 wide at plan x 77-79, 81-83 and 85-87, y 94 to 96,
-- the 2.0 gaps between them (79-81, 83-85); the void's balustrade shoe (0.6 deep) on its north edge y 92 to 92.6 from x
-- 60 to its NE corner, and down its east edge x 88 to 88.6, so a 1.4 strip lies between the shoe and the plinths. The
-- well (no floor) south of y 92. World: X = plan x, Z = -plan y, the floor at Y 20
local FLOOR_Y = 20
local SOLIDS = {
	{ 77, 94, 79, 96 },
	{ 81, 94, 83, 96 },
	{ 85, 94, 87, 96 },
	{ 60, 92, 88.6, 92.6 },
	{ 88, 52, 88.6, 92.6 },
}
local TABLE = { 60, 100, 64, 104 } -- a table top 3 over the floor
-- a steered target's room with manners (a body 2 wide and a quarter stud each side) and without (the path agent's 4)
local STEER = table.clone(WALK)
STEER.Manners = { Room = 2.5 }

local function floorAt(x, _y, z)
	local py = -z
	if py < 92 and x < 88 then
		return nil
	end
	if x >= TABLE[1] and x <= TABLE[3] and py >= TABLE[2] and py <= TABLE[4] then
		return { X = x, Y = FLOOR_Y + 3, Z = z }
	end
	return { X = x, Y = FLOOR_Y, Z = z }
end

-- a box room wide at f clear of every solid (touching counts: a body cannot stand flush)
local function roomAt(f, room)
	local x0, x1 = f.X - room / 2, f.X + room / 2
	local y0, y1 = -f.Z - room / 2, -f.Z + room / 2
	for _, r in SOLIDS do
		if x0 <= r[3] and x1 >= r[1] and y0 <= r[4] and y1 >= r[2] then
			return false
		end
	end
	return true
end

local function fits(x, py, cfg)
	return NpcWalk.fitsWith({ X = x, Y = FLOOR_Y, Z = -py }, FLOOR_Y, cfg or STEER, floorAt, roomAt)
end

test(
	"fits: a step into a 2.0 gap between plinths, the strip behind them or the pocket by plinth 3 is refused",
	function()
		eq(fits(80, 95), false, "the gap 79-81")
		eq(fits(84, 95), false, "the gap 83-85")
		eq(fits(82, 93.3), false, "the 1.4 strip to the shoe")
		-- where the run's three stood still: 0.6 to 1 off plinth 3's east face, by the balustrade's corner
		eq(fits(88, 94.5), false, "east of plinth 3")
		eq(fits(89.5, 94.5), true, "1.25 east of plinth 3's face, clear of the shoe: open floor")
	end
)

test("fits: with manners a body's Room (2.5), not the path agent's 4: 1.3 off the plinths' face is taken", function()
	-- the plinths' north face y 96: a 2.5 box from 97.3 clears it by 0.05; the agent's 4 needs 98.1
	eq(fits(82, 97.3), true, "Room clears at 1.3")
	eq(fits(82, 97.2), false, "1.2 off: the box meets the face")
	eq(fits(82, 97.3, WALK), false, "without manners: the agent's box")
	eq(fits(82, 98.1, WALK), true, "the agent's box clears at 2.1")
end)

test("fits: no floor, a table top or a step off the level refuses it; open floor takes it", function()
	eq(fits(70, 90), false, "the well: no floor")
	eq(fits(62, 102), false, "a table top 3 up")
	eq(fits(50, 110), true, "open floor")
end)

test("pocket: a path through the strip behind the plinths needs a wider plan; one north of them does not", function()
	local function wp(x, py)
		return { Position = { X = x, Y = FLOOR_Y, Z = -py } }
	end
	local function fitsAt(p)
		return fits(p.X, -p.Z)
	end
	-- from the hall east of the void (95, 93.3) west along the 1.4 strip (y 93.3) to the stair head's side (70, 93.3)
	local strip = { wp(95, 93.3), wp(91, 93.3), wp(87.5, 93.6), wp(84, 93.3), wp(80, 93.3), wp(76, 93.3), wp(70, 93.3) }
	eq(NpcWalk.pocket(strip, strip[1].Position, strip[#strip].Position, STEER, fitsAt), true, "through the strip")
	-- the same way north of the plinths (y 98.5: the 2.5 box clears their north face, y 96, and the strip)
	local north = { wp(95, 98.5), wp(91, 98.5), wp(87, 98.5), wp(83, 98.5), wp(79, 98.5), wp(75, 98.5), wp(70, 98.5) }
	eq(NpcWalk.pocket(north, north[1].Position, north[#north].Position, STEER, fitsAt), false, "north of them")
	-- a walk that starts or ends in the pocket (a body pushed in, a goal there): those waypoints are its own
	local short = { wp(87.5, 93.6), wp(89, 96), wp(92, 98.5) }
	eq(NpcWalk.pocket(short, short[1].Position, short[#short].Position, STEER, fitsAt), false, "from the pocket")
end)

test(
	"progressLegacy: the rule before brief 24: a new waypoint counts, as does ProgressMin closer to this one",
	function()
		local st = {}
		eq(NpcWalk.progressLegacy(st, 2, 8, WALK), false, "the first update sets the baseline")
		eq(NpcWalk.progressLegacy(st, 3, 8, WALK), true, "a new waypoint")
		eq(NpcWalk.progressLegacy(st, 3, 7.5, WALK), false, "half a stud")
		eq(NpcWalk.progressLegacy(st, 3, 6.9, WALK), true, "1.1 closer")
	end
)

-- ---------------------------------------------------------------- NpcParty: the party's pace
-- a body whose Humanoid reads live (a walk's slow-down still set), its own speed cfg (and set, when own is given)
local function paced(live: number, cfg: number, own: number?)
	return { humanoid = { WalkSpeed = live }, cfg = { WalkSpeed = cfg }, walkSpeed = own }
end

test("pace: the members' own speeds, not a slowed Humanoid's: a leader reading 4.0 still gives 8", function()
	local p = NpcParty.party({ paced(4.0, 8), paced(7.2, 8) }, { formation = false })
	near(p.pace, 8, "pace from cfg WalkSpeed")
	p = NpcParty.party({ paced(4.0, 8), paced(3.6, 8, 6) }, { formation = false })
	near(p.pace, 6, "a set own speed (setWalkSpeed's) is the slowest")
end)

-- ---------------------------------------------------------------- NpcParty.apart: a leader gives way to no member
-- Catches F4-08: a member beside the leader (2.5 across, under Pass), a stud ahead and walking slower than the leader
-- (here 4, the formation's slow share of an 8 pace), was a body the leader followed at that speed, and since the member
-- stays ahead of its slot while the leader slows, both stayed at 4.
local function mate(model: any, ahead: number, across: number, speed: number)
	return { model = model, x = across, y = 0, z = -ahead, vx = 0, vz = -speed, still = false, carry = false }
end

local function withModel(model: any)
	return { model = model, humanoid = { WalkSpeed = 8 }, cfg = { WalkSpeed = 8 } }
end

test("apart: only the party's members go; a stranger and the order stay", function()
	local a, b, c, stranger = {}, {}, {}, {}
	local party = NpcParty.party({ withModel(a), withModel(b), withModel(c) } :: any, { formation = false })
	local bodies = { mate(b, 1, 2.5, 4), mate(stranger, 6, 0, 4), mate(c, 3, -2.5, 4), mate(a, 0, 0, 8) }
	local out = NpcParty.apart(party, bodies :: any)
	eq(#out, 1, "one body left")
	eq(out[1].model, stranger, "the stranger")
end)

test("apart: the leader does not follow a slower member slightly ahead, and still follows a stranger", function()
	local leader, member, stranger = {}, {}, {}
	local party = NpcParty.party({ withModel(leader), withModel(member) } :: any, { formation = false })
	local ahead = { mate(member, 1, 2.5, 4) }
	-- without the exclusion the leader takes the member's pace (the lock)
	near(NpcManners.avoid(north(), ahead :: any, M).slow, 0.5, "the failure: it follows the member down")
	near(NpcManners.avoid(north(), NpcParty.apart(party, ahead :: any) :: any, M).slow, 1, "no slow-down for a member")
	local both = { mate(member, 1, 2.5, 4), mate(stranger, 4, 0, 4) }
	near(NpcManners.avoid(north(), NpcParty.apart(party, both :: any) :: any, M).slow, 0.5, "a stranger is followed")
end)

-- ---------------------------------------------------------------- WalkStats: NpcWalk's counts
test("WalkStats: NpcWalk.stats is the one table; count bumps a name and its group's", function()
	eq(NpcWalk.stats == WalkStats.stats, true, "the same table")
	local before, grouped = NpcWalk.stats.stuck, NpcWalk.stats.stuck_house
	NpcWalk.count("stuck", "house")
	eq(WalkStats.stats.stuck, before + 1, "stuck")
	eq(WalkStats.stats.stuck_house, (if grouped ~= nil then grouped else 0) + 1, "stuck_house")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
