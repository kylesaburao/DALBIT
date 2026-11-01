--!strict
-- Offline tests for the booking trail's rules (TrailRules, brief 38): chevrons along a path and their facing, the
-- stray distance, when to redraw, why a trail ends, the floors it shows on, and the flow wave held still under reduce
-- motion. Run from the repo root:
--     luau studio/npc/tests/trail.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below are
-- the tests' own (not Kit's), so the expectations don't move when Kit is tuned.
local TrailRules = require("../client/TrailRules")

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

local function eq(got: any, want: any, what: string)
	if got ~= want then
		error(string.format("%s: got %s, want %s", what, tostring(got), tostring(want)), 2)
	end
end

local function near(got: number, want: number, what: string)
	if math.abs(got - want) > 1e-6 then
		error(string.format("%s: got %s, want %s", what, tostring(got), tostring(want)), 2)
	end
end

local function pt(x: number, y: number, z: number): TrailRules.Point
	return { x = x, y = y, z = z }
end

local CFG: TrailRules.Cfg = {
	Spacing = 2,
	First = 2,
	MaxChevrons = 100,
	RedrawDistance = 6,
	RedrawInterval = 1,
	StrayDistance = 4,
	Wavelength = 8,
	FlowSpeed = 2,
	RestTransparency = 0.6,
	PeakTransparency = 0.2,
	StillTransparency = 0.4,
}

local R = TrailRules.Reason

test("chevrons: every Spacing from First along a straight path, facing along it", function()
	local list, cut = TrailRules.chevrons({ pt(0, 0, 0), pt(10, 0, 0) }, CFG)
	eq(#list, 5, "count (2, 4, 6, 8, 10)")
	eq(cut, false, "not cut")
	for i, c in list do
		near(c.x, 2 * i, "x " .. i)
		near(c.along, 2 * i, "along " .. i)
		near(c.dx, 1, "dx " .. i)
		near(c.dz, 0, "dz " .. i)
	end
end)

test("chevrons: round a corner each faces its own segment", function()
	local list = TrailRules.chevrons({ pt(0, 0, 0), pt(3, 0, 0), pt(3, 0, 5) }, CFG)
	eq(#list, 4, "count (2, 4, 6, 8)")
	near(list[1].dx, 1, "first along x")
	near(list[2].x, 3, "second past the corner: x")
	near(list[2].z, 1, "second past the corner: z")
	near(list[2].dz, 1, "second along z")
	near(list[2].dx, 0, "second dx")
end)

test("chevrons: a stair's climb keeps its flat facing and its height", function()
	local list = TrailRules.chevrons({ pt(0, 20, 0), pt(0, 0, -20) }, CFG)
	local c = list[1]
	near(c.dz, -1, "faces down the run")
	eq(c.y < 20 and c.y > 0, true, "height between the ends")
end)

test("chevrons: a straight drop takes the next segment's way", function()
	local list = TrailRules.chevrons({ pt(0, 4, 0), pt(0, 0, 0), pt(6, 0, 0) }, CFG)
	near(list[1].dx, 1, "the drop's chevron faces the way on")
	near(list[1].y, 2, "half way down")
end)

test("chevrons: capped at MaxChevrons, the cut reported", function()
	local cfg = table.clone(CFG)
	cfg.MaxChevrons = 3
	local list, cut = TrailRules.chevrons({ pt(0, 0, 0), pt(100, 0, 0) }, cfg)
	eq(#list, 3, "count")
	eq(cut, true, "cut")
end)

test("chevrons: no path, a single point or a path shorter than First draws none", function()
	eq(#(TrailRules.chevrons({}, CFG)), 0, "empty")
	eq(#(TrailRules.chevrons({ pt(1, 0, 1) }, CFG)), 0, "one point")
	eq(#(TrailRules.chevrons({ pt(0, 0, 0), pt(1, 0, 0) }, CFG)), 0, "short")
end)

test("offTrail: the flat distance to the nearest segment", function()
	local path = { pt(0, 0, 0), pt(10, 0, 0), pt(10, 0, 10) }
	near(TrailRules.offTrail(path, pt(5, 0, 3)), 3, "beside the first")
	near(TrailRules.offTrail(path, pt(13, 0, 5)), 3, "beside the second")
	near(TrailRules.offTrail(path, pt(5, 20, 0)), 0, "height ignored")
	near(TrailRules.offTrail(path, pt(-3, 0, -4)), 5, "past the start")
	eq(TrailRules.offTrail({}, pt(0, 0, 0)), math.huge, "no points")
end)

test("redraw: first draw at once, then not within RedrawInterval", function()
	local trail: TrailRules.Trail = { start = nil, points = {}, at = -math.huge }
	eq(TrailRules.redraw(trail, pt(0, 0, 0), 0, CFG), true, "none drawn")
	trail.at = 10
	eq(TrailRules.redraw(trail, pt(0, 0, 0), 10.5, CFG), false, "a failed attempt waits the interval")
	eq(TrailRules.redraw(trail, pt(0, 0, 0), 11, CFG), true, "then tries again")
end)

test("redraw: walking along it past RedrawDistance, or straying past StrayDistance", function()
	local trail: TrailRules.Trail = { start = pt(0, 0, 0), points = { pt(0, 0, 0), pt(20, 0, 0) }, at = 0 }
	eq(TrailRules.redraw(trail, pt(5, 0, 0), 5, CFG), false, "on it, within RedrawDistance")
	eq(TrailRules.redraw(trail, pt(7, 0, 0), 5, CFG), true, "on it, past RedrawDistance")
	eq(TrailRules.redraw(trail, pt(3, 0, 3), 5, CFG), false, "a little off it")
	eq(TrailRules.redraw(trail, pt(1, 0, 4.5), 5, CFG), true, "strayed past StrayDistance, near the start")
	eq(TrailRules.redraw(trail, pt(2, 0, 4.5), 0.5, CFG), false, "never within the interval")
end)

test("endReason: leave, release, party, seated, check, in that order; none while walking", function()
	local function facts(over: { [string]: boolean }): TrailRules.Facts
		local function pick(key: string, default: boolean): boolean
			local v = over[key]
			return if v ~= nil then v else default
		end
		return {
			present = pick("present", true),
			booked = pick("booked", true),
			member = pick("member", true),
			seated = pick("seated", false),
			checked = pick("checked", false),
		}
	end
	eq(TrailRules.endReason(facts({})), nil, "walking")
	eq(TrailRules.endReason(facts({ present = false, booked = false })), R.Leave, "left")
	eq(TrailRules.endReason(facts({ booked = false, seated = true })), R.Release, "released")
	eq(TrailRules.endReason(facts({ member = false })), R.Party, "out of the party")
	eq(TrailRules.endReason(facts({ seated = true, checked = true })), R.Seated, "sat")
	eq(TrailRules.endReason(facts({ checked = true })), R.Check, "checked")
end)

test("onFloors: between the room's floor and the desk's, with slack", function()
	eq(TrailRules.onFloors(0, 0, 20, 5), true, "the room's floor")
	eq(TrailRules.onFloors(24, 0, 20, 5), true, "on a table on the desk's floor")
	eq(TrailRules.onFloors(26, 0, 20, 5), false, "a floor up")
	eq(TrailRules.onFloors(-6, 0, 20, 5), false, "below")
end)

test("transparency: a wave moving toward the room; steady when still", function()
	near(TrailRules.transparency(0, 0, CFG, false), CFG.PeakTransparency, "a crest at the start")
	near(TrailRules.transparency(4, 0, CFG, false), CFG.RestTransparency, "a trough half a wave on")
	-- one second later the crest has moved FlowSpeed toward the room
	near(TrailRules.transparency(2, 1, CFG, false), CFG.PeakTransparency, "the crest moved on")
	near(TrailRules.transparency(0, 1, CFG, false), 0.4, "behind the crest, half way")
	near(TrailRules.transparency(0, 0, CFG, true), CFG.StillTransparency, "still")
	near(TrailRules.transparency(3, 7, CFG, true), CFG.StillTransparency, "still at any time")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
