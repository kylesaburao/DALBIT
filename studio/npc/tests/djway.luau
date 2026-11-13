--!strict
-- Offline tests for the hall DJ booth's way on and off (DjWay, brief 66 answer 25), on the real Plan: the stand lies on
-- open hall floor north of the slot, the hops lie in the slot and on the plinth strip, every leg clears the speaker
-- slabs and the console, the slot is the one nearer the walk's other end, a post off the strip has no way, and the way
-- out is the way in reversed. Run from the repo root:
--     luau studio/npc/tests/djway.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The agent's radius
-- and the stand's inset below are the tests' own (not Kit's), so the expectations don't move when Kit is tuned.
local DjWay = require("../DjWay")
local Plan = require("../../build/Plan")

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local RADIUS = 2 -- the tests' agent radius
local INSET = 6 -- the tests' stand inset north of the slot's mouth
local BASE, CONSOLE, SPEAKERS = Plan.DJ_BASE, Plan.DJ_CONSOLE, Plan.DJ_SPEAKERS
local FLOOR, TOP = Plan.Z_MAIN, Plan.Z_MAIN + Plan.DJ_PLINTH
local POST = Plan.DJ_SPOT
-- the walk's other end: a point far west of the booth, and one far east
local WEST = { BASE[1] - 100, BASE[4] + 100 }
local EAST = { BASE[3] + 100, BASE[4] + 100 }

-- whether plan point x, y lies strictly inside rect r grown by pad
local function inside(r: { number }, x: number, y: number, pad: number): boolean
	return x > r[1] - pad and x < r[3] + pad and y > r[2] - pad and y < r[4] + pad
end

-- whether the leg from a to b enters rect r (sampled every tenth of a stud)
local function crosses(a: { number }, b: { number }, r: { number }): boolean
	local n = math.max(1, math.ceil(math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) * 10))
	for k = 0, n do
		local t = k / n
		if inside(r, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, 0) then
			return true
		end
	end
	return false
end

-- the slot beside the speaker a way runs through: its x span and the speaker
local function slotOf(way: DjWay.Way): (number, number, { number })
	local x = way.points[2][1]
	for _, s in SPEAKERS do
		local x0, x1 = if s[3] <= BASE[1] then s[3] else BASE[3], if s[3] <= BASE[1] then BASE[1] else s[1]
		if x > x0 and x < x1 then
			return x0, x1, s
		end
	end
	error("the way's mouth lies in no slot")
end

local function inwardOf(toward: { number }): DjWay.Way
	local way = DjWay.inward(Plan, POST, toward, INSET)
	assert(way ~= nil, "no way in to the DJ's post")
	return way
end

test("the stand is open hall floor north of the booth, the walk's one walked point", function()
	for _, toward in { WEST, EAST } do
		local p = inwardOf(toward).points[1]
		check(p[3] == FLOOR, "the stand is on the hall floor")
		check(
			p[2] >= math.max(BASE[4], SPEAKERS[1][4], SPEAKERS[2][4]) + INSET,
			"the stand is inset north of the booth"
		)
		for _, s in SPEAKERS do
			check(not inside(s, p[1], p[2], RADIUS), "the stand clears a speaker slab")
		end
		check(not inside(BASE, p[1], p[2], RADIUS), "the stand clears the plinth and the console")
		for _, ch in Plan.CHANNELS do
			check(not inside(ch, p[1], p[2], RADIUS), "the stand clears a water channel")
		end
		local half = Plan.STAND_TOP / 2
		for _, sx in Plan.STAND_X do
			for _, sy in Plan.STAND_Y do
				check(
					not inside({ sx - half, sy - half, sx + half, sy + half }, p[1], p[2], RADIUS),
					"the stand clears a table"
				)
			end
		end
	end
end)

test("the hops: the slot's mouth and middle on its centre line, onto the strip, then the post", function()
	local way = inwardOf(WEST)
	local pts = way.hops
	check(pts[1] == nil and pts[2] and pts[3] and pts[4] and pts[5] and #way.points == 5, "stand walked, four hops")
	local x0, x1, s = slotOf(way)
	local mouth, slot, onto, post = way.points[2], way.points[3], way.points[4], way.points[5]
	check(mouth[1] == (x0 + x1) / 2 and slot[1] == mouth[1], "the mouth and slot points on the slot's centre line")
	check(mouth[2] == math.max(s[4], BASE[4]) and mouth[3] == FLOOR, "the mouth where speaker and console both end")
	check(slot[2] >= s[2] and slot[2] <= s[4] and slot[3] == FLOOR, "the slot point within the slot, on the floor")
	check(slot[2] >= BASE[2] and slot[2] <= CONSOLE[2], "the slot point on the strip's row")
	check(onto[1] > BASE[1] and onto[1] < BASE[3], "onto the plinth past its end")
	check(onto[2] >= BASE[2] and onto[2] <= CONSOLE[2] and onto[3] == TOP, "on the strip, on the plinth's top")
	check(post[1] == POST[1] and post[2] == POST[2] and post[3] == TOP, "the last point is the post on the plinth")
	check(slot[2] == onto[2] and onto[2] == post[2], "across the slot and along the strip on the post's row")
end)

test("every leg clears the speaker slabs and the console; only the step up crosses the plinth's end", function()
	for _, toward in { WEST, EAST } do
		local way = inwardOf(toward)
		for i = 1, #way.points - 1 do
			local a, b = way.points[i], way.points[i + 1]
			for _, s in SPEAKERS do
				check(not crosses(a, b, s), "leg " .. i .. " clears a speaker slab")
			end
			check(not crosses(a, b, CONSOLE), "leg " .. i .. " clears the console")
			if i < 3 then
				check(not crosses(a, b, BASE), "leg " .. i .. " stays off the plinth")
			end
		end
	end
end)

test("the slot nearer the walk's other end; a tie takes the first speaker's", function()
	local _, _, west = slotOf(inwardOf(WEST))
	local _, _, east = slotOf(inwardOf(EAST))
	check(west[3] <= BASE[1] and east[1] >= BASE[3], "west from the west, east from the east")
	local _, _, tie = slotOf(inwardOf({ (BASE[1] + BASE[3]) / 2, BASE[4] + 100 }))
	check(tie == SPEAKERS[1], "a tie takes DJ_SPEAKERS' first")
end)

test("a post off the strip has no way", function()
	check(DjWay.inward(Plan, { POST[1], CONSOLE[2] + 1 }, WEST, INSET) == nil, "on the console")
	check(DjWay.inward(Plan, { BASE[1] - 1, POST[2] }, WEST, INSET) == nil, "west of the plinth")
	check(DjWay.inward(Plan, Plan.DJ_FRONT, WEST, INSET) == nil, "out on the hall")
end)

test("the way out is the way in reversed, from the point after the post, every point a hop", function()
	local way = inwardOf(WEST)
	local out = DjWay.outward(way)
	check(#out.points == #way.points - 1, "every point but the post")
	for i, p in out.points do
		check(p == way.points[#way.points - i], "point " .. i .. " is the way in's from the end")
		check(out.hops[i] == true, "point " .. i .. " a hop")
	end
	check(out.points[#out.points] == way.points[1], "it ends at the stand")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("djway: " .. table.concat(failed, ", "))
end
