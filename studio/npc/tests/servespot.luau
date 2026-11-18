--!strict
-- Offline tests for where a server stands behind a seat at a table (studio/npc/ServeSpot.luau, LifeStaff.serverWant's
-- stand: Kit.Npc.ServeGap past ServeSpot.backOf): the pure reach rules over flat boxes. Run from the repo root:
--     luau studio/npc/tests/servespot.luau
-- It prints one line per check and ends "ALL PASS (<n> checks)"; it errors on a failure. Each check says the failure
-- it catches.
local ServeSpot = require("../ServeSpot")

local TOL = 1e-9 -- studs: float error on the sums below

-- ---------------------------------------------------------------- the pure rules
local passed = 0
local function check(ok: boolean, what: string)
	if not ok then
		error("FAIL " .. what, 2)
	end
	print("ok    " .. what)
	passed += 1
end

-- an unturned flat box centred on (x, z), sx across X and sz along Z
local function box(x: number, z: number, sx: number, sz: number): ServeSpot.Box
	return { x = x, z = z, axes = { { x = sx / 2, z = 0 }, { x = 0, z = 0 }, { x = 0, z = sz / 2 } } }
end
local BACK = { x = 0, z = 1 } -- behind a seat facing world -Z

-- catches: a stand measured from the Seat part's back face alone (the chair's back legs and crest behind it ignored)
local seat = box(0, 0, 2, 1.5)
check(
	math.abs(ServeSpot.reach(seat, BACK, { box(0, 0.8, 2, 0.4) }) - 1.0) < TOL,
	"reach: a back rail behind the seat sets the reach (its back face, 1.0, past the seat's 0.75)"
)
-- catches: a reach shorter than the seat's own (a chair whose parts all sit under the seat)
check(
	math.abs(ServeSpot.reach(seat, BACK, { box(0, 0, 1, 0.5) }) - 0.75) < TOL,
	"reach: never less than the seat's own back face"
)
-- catches: a part beside the seat (a neighbour's arm, another seat on one bench) taken as behind it
check(
	math.abs(ServeSpot.reach(seat, BACK, { box(3, 4, 2, 2) }) - 0.75) < TOL,
	"reach: a part clear of the seat's span across it does not count"
)
-- catches: the parts' extents taken along their own axes, not along the seat's back (a crest piece turned on the chair)
local s = math.sqrt(0.5)
local turned: ServeSpot.Box =
	{ x = 0, z = 1, axes = { { x = s, z = s }, { x = 0, z = 0 }, { x = -0.1 * s, z = 0.1 * s } } }
check(
	math.abs(ServeSpot.reach(seat, BACK, { turned }) - (1 + s + 0.1 * s)) < TOL,
	"reach: a turned part reaches its own extent along the seat's back"
)

print(string.format("ALL PASS (%d checks)", passed))
