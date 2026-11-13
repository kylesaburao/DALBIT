--!strict
-- Offline tests for walkers that pressed into standing bodies and stalled (brief 66's walk pass; Plays of 2026-11-13):
-- a body not in a walk stands still for the manners (NpcSense.isStill), a still body is rounded on the side with room
-- and waited for when neither side has it (NpcManners.avoid and pass, composed below as NpcSteer.target composes them),
-- and a walker leaving a row of stands steps out of the row first (PostSlots.out, LifePlaces.place's out). The manners'
-- values are the real Kit's (Kit.Npc.Manners); the places are Plan's, with the furniture's footprints typed here from
-- render_plan's walk obstacles (main and lower). Kit comes in as source text with the stubs' host (kitload.luau loads
-- it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/npc/tests/stalls.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Each test says the
-- failure it catches. Plan x is east and plan y north; a plan point (x, y) is the world point (x, -y) here (plan north
-- is world -Z), so a walker's right (NpcManners.right) is the game's.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("./kitload")
local Plan = require("../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local NpcManners = require("../NpcManners")
local NpcSense = require("../NpcSense")
local PostSlots = require("../PostSlots")
local HouseRules = require("../HouseRules")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local caught = table.pack(pcall(fn))
	local ok, err = caught[1], caught[2]
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local M = Kit.Npc.Manners
local C = Kit.Npc

-- ---------------------------------------------------------------- the place model
-- a plan rect { x0, y0, x1, y1 } and a walker or body as a plan point { x, y }
type Rect = { number }
type P = { number }

-- whether a box side wide about plan point p overlaps a rect (touching edges do not)
local function overlaps(p: P, side: number, r: Rect): boolean
	local h = side / 2
	return p[1] + h > r[1] and p[1] - h < r[3] and p[2] + h > r[2] and p[2] - h < r[4]
end

-- NpcCast.fits' room check: a steered target's box Manners.Room wide clear of every rect
local function fits(p: P, rects: { Rect }): boolean
	for _, r in rects do
		if overlaps(p, M.Room, r) then
			return false
		end
	end
	return true
end

-- NpcSense.probe across an east-going walker at p: the free distance north (its left) and south (its right) to the
-- first rect over its x within Manners.Probe, nil when none
local function probes(p: P, rects: { Rect }): (number?, number?)
	local left, right = nil, nil
	for _, r in rects do
		if p[1] >= r[1] and p[1] <= r[3] then
			if r[2] >= p[2] and r[2] - p[2] < M.Probe then
				left = math.min(left or math.huge, r[2] - p[2])
			elseif r[4] <= p[2] and p[2] - r[4] < M.Probe then
				right = math.min(right or math.huge, p[2] - r[4])
			end
		end
	end
	return left, right
end

-- a body near the walker as NpcSense reads it: still by isStill (seated, busy, or not walking), its velocity in plan
-- terms
type Body = { at: P, sat: boolean?, busy: boolean?, walking: boolean?, v: P? }

local function sensed(bodies: { Body }, isStill: (boolean, boolean, boolean) -> boolean): { any }
	local out = {}
	for _, b in bodies do
		local v = b.v or { 0, 0 }
		table.insert(out, {
			x = b.at[1],
			z = -b.at[2],
			vx = v[1],
			vz = -v[2],
			still = isStill(b.sat == true, b.busy == true, b.walking == true),
			carry = false,
		})
	end
	return out
end

-- one steered update as NpcSteer.target makes it, east along the path's line from `from` to waypoint wp (same plan y
-- or not), the walker at p: its target (a plan point; the waypoint itself when the steered one has no room, NpcCast.fits)
-- and its share of pace
local function steerNow(p: P, from: P, wp: P, bodies: { Body }, rects: { Rect }): (P, number, any)
	local dx, dz = wp[1] - from[1], -(wp[2] - from[2])
	local len = math.sqrt(dx * dx + dz * dz)
	dx, dz = dx / len, dz / len
	local rx, rz = NpcManners.right(dx, dz)
	local s = (p[1] - from[1]) * rx + -(p[2] - from[2]) * rz
	local left, right = probes(p, rects)
	local lane = NpcManners.lane(s, left, right, M, false, 0)
	local lo, hi = NpcManners.band(s, left, right, M, false, M.Room / 2)
	local me = { x = p[1], z = -p[2], dx = dx, dz = dz, speed = C.WalkSpeed, carry = false }
	local av = NpcManners.avoid(me, sensed(bodies, NpcSense.isStill), M, false)
	local t, slow = NpcManners.pass(s, lane, av, lo, hi, M)
	local cand = { wp[1] + rx * t, wp[2] - rz * t }
	if math.abs(t) > 1e-3 and fits(cand, rects) then
		return cand, slow, av
	end
	return wp, slow, av
end

-- the least distance from body b to the straight way from p to q (plan points)
local function gapTo(p: P, q: P, b: P): number
	local ex, ey = q[1] - p[1], q[2] - p[2]
	local len2 = ex * ex + ey * ey
	local u = if len2 > 0 then math.clamp(((b[1] - p[1]) * ex + (b[2] - p[2]) * ey) / len2, 0, 1) else 0
	local cx, cy = p[1] + ex * u, p[2] + ey * u
	return math.sqrt((b[1] - cx) ^ 2 + (b[2] - cy) ^ 2)
end

-- two standing bodies touch closer than their half-widths' sum
local TOUCH = 2 * M.Body

-- ---------------------------------------------------------------- the kitchen pass's station row (case 1)
-- MOONLIGHT's Play: "NpcWalk: Yejin Stuck at plan 24.8,172.0 to 229.9,160.0: waypoint 3 of 101 at plan 32.5,172.1, 2
-- bodies within 4.0 of it", Dongwook (28.2, 170.9) and Minho (26.3, 171.4) standing idle on their station slots. The
-- stations stand Kit.Npc.AisleGap north of Plan.KITCHEN_PASS's north face (LifePlaces' Station post), 2 apart; the north
-- dining tables' footprints (render_plan's main walk obstacles) close the aisle at y 176.7 (x 21.5 to 25.5) and 176.2
-- (x 31.5 to 43.5).
local PASS = Plan.KITCHEN_PASS
local MAIN_RECTS: { Rect } = { PASS, { 21.5, 176.7, 25.5, 187.3 }, { 31.5, 176.2, 43.5, 187.8 } }
local YEJIN, WAYPOINT = { 24.8, 172.0 }, { 32.5, 172.1 }
local MINHO, DONGWOOK = { 26.3, 171.4 }, { 28.2, 170.9 }
local IDLE: { Body } = { { at = MINHO }, { at = DONGWOOK } }
-- Yejin's own station slot (the row's y) and where it faces (the pass's face)
local SLOT = HouseRules.post(PASS, "N", C.AisleGap, (25 - PASS[1]) / (PASS[3] - PASS[1]))

test("isStill: a body not in a walk stands still; a walker in a walk does not unless seated or busy", function()
	-- catches: idle bodies (queuers, staff on their slots) read as walkers, so a shoved one was followed (below)
	eq(NpcSense.isStill(false, false, false), true, "an idle standing body")
	eq(NpcSense.isStill(true, false, true), true, "a seated body")
	eq(NpcSense.isStill(false, true, true), true, "a busy body")
	eq(NpcSense.isStill(false, false, true), false, "a walker in a walk")
end)

test("case 1: a shoved idle station body is rounded, not followed", function()
	-- catches: a walker pressing into Minho shoves him east at a stroll's fraction; read as a walker (only seated or
	-- busy was still) he was "a walker ahead, slower", so the walker slowed to his pace behind him (follow) and pushed
	-- him on: the shove-crawl that ran out StuckTime
	local shoved: { Body } = { { at = MINHO, v = { 2 * M.Moving, 0 } } }
	local me = { x = YEJIN[1], z = -YEJIN[2], dx = 1, dz = 0, speed = C.WalkSpeed, carry = false }
	local before = NpcManners.avoid(
		me,
		sensed(shoved, function(sat: boolean, busy: boolean): boolean
			return sat or busy
		end),
		M,
		false
	)
	eq(before.kind, "follow", "the rule before (seated or busy alone): follow")
	local after = NpcManners.avoid(me, sensed(shoved, NpcSense.isStill), M, false)
	eq(after.kind, "sidestep", "an idle body, shoved: rounded")
	eq(after.slow, 1, "no slowing behind it")
end)

test(
	"staff Stuck at the pass row: an idle body dead ahead on the row is rounded a pass off on the open aisle side",
	function()
		-- catches: the staff Stuck lines at the pass row (Jungwoo at (33, 171)): an eastbound walker's keep-right lane is the
		-- station row itself (Manners.Body and WallBuffer off the pass's face is AisleGap), so a body standing on it is dead
		-- ahead; keep-right sent the sidestep south, the band kept a body (Manners.Body) off the face while the room check
		-- needs Manners.Room, the target never fit, and the walker followed its plain waypoint into the body
		local walker, wp, jungwoo = { 29, SLOT.at[2] }, { 37, SLOT.at[2] }, { 33, SLOT.at[2] }
		local idle: { Body } = { { at = jungwoo } }
		local me = { x = walker[1], z = -walker[2], dx = 1, dz = 0, speed = C.WalkSpeed, carry = false }
		local av = NpcManners.avoid(me, sensed(idle, NpcSense.isStill), M, false)
		local left, right = probes(walker, MAIN_RECTS)
		local lane = NpcManners.lane(0, left, right, M, false, 0)
		local oldT = NpcManners.steer(lane, av.side, NpcManners.band(0, left, right, M, false))
		eq(fits({ wp[1], wp[2] - oldT }, MAIN_RECTS), false, "before: the keep-right target by the pass has no room")
		truthy(gapTo(walker, wp, jungwoo) < TOUCH, "before: the plain waypoint's way runs into the body")
		local target, slow = steerNow(walker, walker, wp, idle, MAIN_RECTS)
		eq(target[2], jungwoo[2] + M.Pass, "after: a pass north of the body, the open aisle side")
		truthy(fits(target, MAIN_RECTS), "after: it fits")
		eq(slow, 1, "after: walking on")
	end
)

test(
	"case 1: a walker leaving its station steps a pass out of the row, and the way on clears both neighbours",
	function()
		-- catches: from its slot the walk headed along the row straight into its idle neighbours (slots 2 apart), and a
		-- sidestep projected at a waypoint 7.7 ahead turns too little to clear a body 1.5 ahead; and, out of the row, a
		-- sidestep added to the keep-right lane (the row's line) drew the walker back to within 1.9 of Dongwook
		local out = PostSlots.out(SLOT.at, SLOT.toward, M.Pass)
		assert(out ~= nil, "a stand off its counter has an out point")
		eq(out[1], SLOT.at[1], "straight out across the row")
		eq(out[2], SLOT.at[2] + M.Pass, "a pass north of the row")
		truthy(fits(out, MAIN_RECTS), "the out point has a steered body's room, clear of the pass and the tables")
		truthy(gapTo(YEJIN, WAYPOINT, MINHO) < TOUCH, "before: from the slot the way runs into Minho")
		local target = steerNow(out, out, WAYPOINT, IDLE, MAIN_RECTS)
		truthy(gapTo(out, target, MINHO) >= TOUCH, "after: the way from the out point clears Minho")
		truthy(gapTo(out, target, DONGWOOK) >= TOUCH, "after: and Dongwook")
	end
)

test("PostSlots.out: nil for a stand on its counter's face (no way across the side)", function()
	eq(PostSlots.out({ 3, 4 }, { 3, 4 }, M.Pass), nil, "no direction")
end)

-- ---------------------------------------------------------------- a narrow aisle with an idle queuer (case 3)
-- UMBRA (lower), Seoa's Stuck: the aisle between the speakeasy booth's footprint (x 152 to 168, y 3 to 19) and the
-- cluster north of it (x 162.18 to 166.82 from y 22.38), render_plan's lower walk obstacles: 3.38 wide there.
local UMBRA_RECTS: { Rect } = { { 152, 3, 168, 19 }, { 162.18, 22.38, 166.82, 27.02 } }
local AISLE_Y = (19 + 22.38) / 2
local WALKER, AHEAD = { 163, AISLE_Y }, { 172, AISLE_Y }

test("case 3: a walker waits short of an idle queuer in a 3-wide aisle rather than pressing into it", function()
	-- catches: neither sidestep fits the aisle, so the walker followed its plain path at full pace into the queuer
	local queuer = { 163 + M.Pass / 2, AISLE_Y }
	local _, slow, av = steerNow(WALKER, WALKER, AHEAD, { { at = queuer } }, UMBRA_RECTS)
	truthy(av.round ~= nil and av.round.standing, "a body that does not walk: rounded by its place")
	eq(slow, 0, "within a pass of it, at a standstill")
	local me = { x = WALKER[1], z = -WALKER[2], dx = 1, dz = 0, speed = C.WalkSpeed, carry = false }
	local old = NpcManners.avoid(me, sensed({ { at = queuer } }, NpcSense.isStill), M, false)
	eq(old.slow, 1, "before (avoid's slow alone): full pace into it")
end)

test("case 3: farther than a pass ahead the walker walks on toward the queuer", function()
	-- catches: a wait from Look away (stopping 8 short of a body that may move off)
	local queuer = { 163 + 2 * M.Pass, AISLE_Y }
	local _, slow = steerNow(WALKER, WALKER, AHEAD, { { at = queuer } }, UMBRA_RECTS)
	eq(slow, 1, "walks on")
end)

test("two walkers meeting in the aisle yield as before, and never wait on each other", function()
	-- catches: walkers (in a walk) waiting on one another for good once both stop face to face
	local oncoming: { Body } = { { at = { 166, AISLE_Y }, walking = true, v = { -C.WalkSpeed, 0 } } }
	local _, slow, av = steerNow(WALKER, WALKER, AHEAD, oncoming, UMBRA_RECTS)
	eq(av.kind, "sidestep", "an oncoming walker: each steps right")
	eq(av.oncoming, true, "seen coming the other way")
	eq(av.round, nil, "a walker coming on: the oncoming rule")
	eq(slow, 1, "no wait")
	local stopped: { Body } = { { at = { 164.5, AISLE_Y }, walking = true } }
	local _, slow2, av2 = steerNow(WALKER, WALKER, AHEAD, stopped, UMBRA_RECTS)
	eq(av2.round ~= nil and av2.round.standing, false, "a stopped walker is not one that stands")
	eq(slow2, 1, "no wait")
end)

test("seated and busy bodies are still rounded, never pressed through", function()
	-- catches: the still rule losing seated or busy walkers (bodies in a walk that sat or work)
	local me = { x = YEJIN[1], z = -YEJIN[2], dx = 1, dz = 0, speed = C.WalkSpeed, carry = false }
	local bodies: { Body } = { { at = MINHO, walking = true, busy = true }, { at = MINHO, walking = true, sat = true } }
	for _, b in bodies do
		local av = NpcManners.avoid(me, sensed({ b }, NpcSense.isStill), M, false)
		eq(av.kind, "sidestep", "rounded")
		truthy(av.round ~= nil and av.round.standing, "waited for when no side has room")
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stalls: " .. table.concat(failed, ", "))
end
