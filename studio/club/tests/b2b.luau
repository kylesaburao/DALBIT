-- Offline tests for ECLIPSE's B2B schedule (the pure module studio/club/B2B.luau): the tempo from a cue map's drops,
-- the phrase grid, the handovers in a track and across track changes, and the rotation. Run from the repo root:
--     luau studio/club/tests/b2b.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cfg is the tests'
-- own (Kit.ClubLife.B2B's shape, not its numbers), so the expectations don't move when Kit is tuned; the two maps are
-- copies of Kit.ClubLife.Cues' MusicEclipse and EclipseDarkTechno strings as measured, for real drop spacings.
local B2B = require("../B2B")
local ClubCues = require("../client/ClubCues")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local EPS = 1e-6 -- float tolerance for times built by repeated addition

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > EPS then
		error(string.format("%s: expected %.4f, got %.4f", what, b, a), 2)
	end
end

local function eq(a, b, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function list(actual: { number }, expected: { number }, what: string)
	eq(#actual, #expected, what .. " count")
	for i, v in expected do
		near(actual[i], v, what .. " [" .. i .. "]")
	end
end

local CFG = { PhraseBeats = 32, HandoverPhrases = 2, TempoRange = { 100, 200 }, NominalBpm = 120 }

local MUSIC_ECLIPSE = "11.65 break, 16.05 drop, 27.65 break, 32.05 drop, 60.00 break, 64.05 drop, 91.65 break, "
	.. "96.05 drop, 119.65 break, 160.05 drop, 187.65 break, 192.05 drop, 219.65 break, 224.05 break"
local DARK_TECHNO = "42.90 break, 47.25 drop, 74.35 break, 78.70 drop, 106.10 break, 110.20 drop, 133.35 break, "
	.. "141.65 drop, 164.85 break, 236.10 drop, 263.20 break, 267.55 drop, 290.75 break, 299.05 drop, 322.25 break, "
	.. "330.50 drop, 362.60 break"

local function cues(map)
	return (ClubCues.parse(map))
end

test("the tempo folds a map's median drop spacing into the range", function()
	-- MusicEclipse: drops 16 s apart mostly (32 and 64 too): 32 beats in 32 s is 60 BPM, doubled to 120
	near(B2B.tempo(cues(MUSIC_ECLIPSE), CFG) :: number, 120, "MusicEclipse")
	-- EclipseDarkTechno: median spacing 31.45 s: 61.05 BPM, doubled
	near(B2B.tempo(cues(DARK_TECHNO), CFG) :: number, 2 * 32 * 60 / 31.45, "EclipseDarkTechno")
	eq(B2B.tempo(cues("10 drop, 20 break"), CFG), nil, "one drop")
	eq(B2B.tempo(nil, CFG), nil, "no map")
	-- a spacing that reads too fast is halved
	near(B2B.tempo(cues("0 drop, 8 drop"), CFG) :: number, 120, "8 s spacing")
end)

test("a phrase is PhraseBeats beats", function()
	near(B2B.phrase(120, CFG), 16, "120 BPM")
	near(B2B.phrase(128, CFG), 15, "128 BPM")
end)

test("with no drops the grid runs from the start", function()
	list(B2B.boundaries(70, {}, 16), { 16, 32, 48, 64 }, "boundaries")
end)

test("drops anchor the grid: points run from each drop, giving way to the next", function()
	-- a drop off the grid (50) re-aligns it; the point at 46 (under half a phrase before 50) gives way, and the one at
	-- 4 (under half a phrase from the start) is left out
	list(B2B.boundaries(100, { 20, 50 }, 16), { 20, 36, 50, 66, 82, 98 }, "boundaries")
	list(B2B.boundaries(100, { 30 }, 16), { 14, 30, 46, 62, 78, 94 }, "back from the first drop")
	-- back from the first drop stops half a phrase from the start; a drop under half a phrase after another merges
	list(B2B.boundaries(60, { 10, 14, 26 }, 16), { 10, 26, 42, 58 }, "merged")
	-- a drop past the end is ignored
	list(B2B.boundaries(30, { 40 }, 16), { 16 }, "drop past the end")
end)

test("handovers fall on every second boundary, none with under a phrase left", function()
	local h, phrase = B2B.handovers(70, nil, nil, CFG)
	near(phrase, 16, "nominal phrase")
	-- boundaries 16, 32, 48, 64: 32 and 64, but 64 has 6 s left, so only 32
	list(h, { 32 }, "nominal")
	h = B2B.handovers(100, nil, nil, CFG)
	list(h, { 32, 64 }, "100 s")
end)

test("handovers on MusicEclipse land on its drops", function()
	local h = B2B.handovers(250, cues(MUSIC_ECLIPSE), nil, CFG)
	list(h, { 32.05, 64.05, 96.05, 128.05, 160.05, 192.05, 224.05 }, "handovers")
end)

test("a beat period, when known, sets the phrase", function()
	local h, phrase = B2B.handovers(100, cues(MUSIC_ECLIPSE), 0.5, CFG)
	near(phrase, 16, "phrase at 0.5 s a beat")
	eq(#h > 0, true, "some handovers")
	local _, fast = B2B.handovers(100, nil, 60 / 150, CFG)
	near(fast, 32 * 60 / 150, "150 BPM phrase")
end)

test("the schedule hands over at each track change, the count starting again", function()
	local times = B2B.schedule({
		{ start = 1000, length = 70 },
		{ start = 1070, length = 100 },
		{ start = 1170, length = 20 },
	}, CFG)
	list(times, { 1032, 1070, 1102, 1134, 1170 }, "times")
end)

test("the rotation is round-robin: nobody primary twice running", function()
	eq(B2B.nextPrimary(1, 3), 2, "1 of 3")
	eq(B2B.nextPrimary(3, 3), 1, "3 of 3")
	eq(B2B.nextPrimary(1, 1), 1, "alone")
	eq(B2B.nextPrimary(2, 2), 1, "2 of 2")
	local times = { 10, 20, 30, 40 }
	local seen = {}
	local last = nil
	for t = 0, 45, 5 do
		local p = B2B.primaryAt(times, t, 1, 3)
		if t == 0 then
			eq(p, 1, "before the first")
		end
		if last and p ~= last then
			eq(p, B2B.nextPrimary(last, 3), "at " .. t)
		end
		seen[p] = true
		last = p
	end
	eq(B2B.primaryAt(times, 10, 1, 3), 2, "at the first handover")
	eq(B2B.primaryAt(times, 40, 1, 3), 2, "after four")
	eq(B2B.primaryAt(times, 25, 3, 3), 2, "from 3")
	eq(seen[1] and seen[2] and seen[3], true, "each takes a turn")
end)

-- a plan with the fields B2B.route reads, and the B2B cfg's booth fields (the tests' own numbers, as Kit derives them
-- from Plan: the deck at x 232, y 170; bodies 4.8 by 1.2; the south gap y 156 to 158 across the console x 223 to 227)
local PLAN = {
	TARGETS = {
		{ name = "club flush door (outside)", points = { { 138, 170 } } },
		{ name = "club vestibule", points = { { 155, 170 } } },
		{ name = "club DJ (front)", points = { { 218.5, 170 } } },
	},
}
local BOOTH = {
	Wait = { { 232, 165.2 }, { 232, 174.8 } },
	EntrySide = 1,
	GapY = 157,
	Gap = { 222.4, 225, 227.6, 232 },
	Inward = { 0, 1 },
	Facing = { -1, 0 },
	Back = 234.4,
	TurnY = 158.47,
}
-- the south haze machine on the club floor in front of the south speaker stack (b2's move), and the path agent's
-- radius (Kit.ClubLife.AgentRadius)
local HAZE = { 221.2, 152.6, 222.9, 153.4 }
local AGENT_RADIUS = 2

test("the route: the service lift, the club's door, the vestibule, the DJ's front, the south gap, the waiting spot", function()
	local r = B2B.route({ 52, 167 }, 1, PLAN, BOOTH)
	eq(#r, 10, "points")
	near(r[1].x, 52, "start x")
	near(r[2].x, 138, "door x")
	near(r[5].x, 218.5, "the last walked point: in front of the booth")
	near(r[5].y, 157, "on the gap's line")
	for i = 1, 5 do
		eq(r[i].walk, true, "leg to " .. i)
	end
	for i, gx in BOOTH.Gap do
		local p = r[5 + i]
		eq(p.walk, false, "through the gap, scripted")
		near(p.x, gx, "the gap's point " .. i)
		near(p.y, 157, "on the gap's line")
		eq(p.face, BOOTH.Inward, "sidestepping, facing along the booth")
	end
	near(r[10].x, 232, "the south waiting spot")
	near(r[10].y, 165.2, "the south waiting spot")
	eq(r[10].face, nil, "walking along the DJs' line, facing the way it goes")
end)

test("the north DJ comes in by the same gap and along the back line", function()
	local r = B2B.route({ 52, 167 }, 2, PLAN, BOOTH)
	eq(#r, 13, "points")
	near(r[6].x, 222.4, "the gap's west mouth")
	near(r[6].y, 157, "the south gap")
	near(r[10].y, 158.47, "turns to the crowd clear of the stack")
	eq(r[10].face, nil, "walking up the line")
	for i = 11, 13 do
		eq(r[i].face, BOOTH.Facing, "facing the crowd from the turn on")
	end
	near(r[11].x, 234.4, "the back line")
	near(r[12].y, 174.8, "along the back line")
	near(r[13].x, 232, "the north waiting spot")
	near(r[13].y, 174.8, "the north waiting spot")
end)

test("the walk keeps the path agent's radius off the haze machine", function()
	local function dist(x, y)
		local dx = math.max(HAZE[1] - x, 0, x - HAZE[3])
		local dy = math.max(HAZE[2] - y, 0, y - HAZE[4])
		return math.sqrt(dx * dx + dy * dy)
	end
	for side = 1, 2 do
		local r = B2B.route({ 52, 167 }, side, PLAN, BOOTH)
		for i = 4, #r - 1 do
			local a, b = r[i], r[i + 1]
			for k = 0, 20 do
				local f = k / 20
				local d = dist(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f)
				eq(d >= AGENT_RADIUS, true, "leg " .. i .. " to " .. (i + 1) .. " passes " .. d .. " from the machine")
			end
		end
	end
end)

-- the entry end's booth monitor (Lower.Eclipse.DjPlatform.Monitor_1.Cabinet, collidable, as built): its plan footprint
local MONITOR = { 226.6, 157.85, 228.4, 159.55 }
local SPAN, DEPTH = 4.8, 1.2 -- a DJ's body at NpcScale (Kit.ClubLife.B2B.BodySpan, BodyDepth)

test("no scripted leg sweeps a DJ's body through the booth monitor", function()
	for side = 1, 2 do
		local r = B2B.route({ 52, 167 }, side, PLAN, BOOTH)
		for i = 6, #r do
			local a, b = r[i - 1], r[i]
			local f = b.face or { b.x - a.x, b.y - a.y }
			-- facing along x: depth along x, span along y; facing along y: the other way round
			local alongX = math.abs(f[1]) > math.abs(f[2])
			local hx, hy = if alongX then DEPTH / 2 else SPAN / 2, if alongX then SPAN / 2 else DEPTH / 2
			for k = 0, 40 do
				local u = k / 40
				local x, y = a.x + (b.x - a.x) * u, a.y + (b.y - a.y) * u
				local hit = x - hx < MONITOR[3] and x + hx > MONITOR[1] and y - hy < MONITOR[4] and y + hy > MONITOR[2]
				eq(hit, false, "side " .. side .. " leg " .. (i - 1) .. " to " .. i .. " at (" .. x .. ", " .. y .. ")")
			end
		end
	end
end)

test("a position past a rebuilt route's end walks out from that route's end", function()
	-- a handover can move a DJ to the other side's waiting spot; its route is rebuilt for that side and may be shorter
	local south, north = B2B.route({ 52, 167 }, 1, PLAN, BOOTH), B2B.route({ 52, 167 }, 2, PLAN, BOOTH)
	local long, short = if #north > #south then north else south, if #north > #south then south else north
	local to = B2B.leg(short, #long, false)
	eq(to, #short - 1, "out from the shorter route's waiting spot")
end)

test("legs in and out; turning round walks the same legs back", function()
	local r = B2B.route({ 52, 167 }, 1, PLAN, BOOTH)
	local to, walk, face = B2B.leg(r, 1, true)
	eq(to, 2, "in from the lift")
	eq(walk, true, "walked")
	to, walk, face = B2B.leg(r, 5, true)
	eq(to, 6, "into the gap")
	eq(walk, false, "scripted")
	eq(face, BOOTH.Inward, "sidestepping")
	eq(B2B.leg(r, 10, true), nil, "at the waiting spot")
	-- out: the leg 10 -> 9 is the one walked 9 -> 10, scripted; 7 -> 6 sidesteps as it came; 6 -> 5 off the plinth;
	-- 5 -> 4 walked
	to, walk = B2B.leg(r, 10, false)
	eq(to, 9, "out from the waiting spot")
	eq(walk, false, "scripted")
	to, walk, face = B2B.leg(r, 7, false)
	eq(to, 6, "back through the gap")
	eq(face, BOOTH.Inward, "sidestepping as it came")
	to, walk = B2B.leg(r, 6, false)
	eq(to, 5, "off the plinth")
	eq(walk, false, "scripted")
	to, walk = B2B.leg(r, 5, false)
	eq(walk, true, "walked")
	eq(B2B.leg(r, 1, false), nil, "at the lift")
	-- an event that ends on the way in (at 3): the way back is 2 then 1
	local pos, seen = 3, {}
	while true do
		local nxt = B2B.leg(r, pos, false)
		if not nxt then
			break
		end
		table.insert(seen, nxt)
		pos = nxt
	end
	eq(table.concat(seen, ","), "2,1", "turned round")
end)

-- the event ending: Hina is primary at once, whoever was, mid-handover too (the TestPlace3 Play: Yena primary when it
-- ended, the deck left empty)
test("the event ending: Hina is primary at once while each DJ is primary", function()
	for scheduled = 1, 3 do
		eq(B2B.primaryFor(false, scheduled, 3), 1, "event off with DJ " .. scheduled .. " primary")
		eq(B2B.primaryFor(true, scheduled, 3), scheduled, "event on: the schedule's")
	end
	eq(B2B.primaryFor(true, 2, 1), 1, "Hina alone")
	-- the slots: Hina, Yena, Riku; the deck's holder takes the waiting spot Hina leaves
	local D = "deck"
	eq(table.concat(B2B.eventOff({ D, 1, 2 }, D), ","), "deck,1,2", "Hina primary: unchanged")
	eq(table.concat(B2B.eventOff({ 1, D, 2 }, D), ","), "deck,1,2", "Yena primary: Hina to the deck, Yena south")
	eq(table.concat(B2B.eventOff({ 2, 1, D }, D), ","), "deck,1,2", "Riku primary: Hina to the deck, Riku north")
end)

test("the event ending mid-handover: Hina takes the deck, nobody else is primary", function()
	-- a handover from Yena (at the deck) to Riku (south) is under way: the slots change only when it completes
	local D = "deck"
	local slots = B2B.eventOff({ 2, D, 1 }, D)
	eq(slots[1], D, "Hina at the deck")
	eq(slots[2], 2, "Yena on the spot Hina left")
	eq(slots[3], 1, "Riku keeps his")
	eq(B2B.primaryFor(false, 3, 3), 1, "the handover's incoming DJ is not primary")
	-- a handover from Hina to Yena cut short: Hina back at the deck, Yena on her own spot
	slots = B2B.eventOff({ D, 1, 2 }, D)
	eq(table.concat(slots, ","), "deck,1,2", "the handover undone")
	-- the B2B DJs alone left (Hina's trip never leaves): the slots of whoever is still in
	eq(table.concat(B2B.eventOff({ 1, D }, D), ","), "deck,1", "one B2B DJ left")
end)

test("the hard target: HardSpeed during the event or on a hard track, else 1", function()
	local hard = { EclipseHardstyle = true, EclipseDarkMatter = true }
	eq(B2B.hardTarget(true, "EclipseDeepHouse", hard, 1.4), 1.4, "event on")
	eq(B2B.hardTarget(false, "EclipseHardstyle", hard, 1.4), 1.4, "a hard track")
	eq(B2B.hardTarget(true, "EclipseDarkMatter", hard, 1.4), 1.4, "both")
	eq(B2B.hardTarget(false, "EclipseDeepHouse", hard, 1.4), 1, "neither")
	eq(B2B.hardTarget(false, "NoSuchTrack", hard, 1.4), 1, "an unknown track")
	eq(B2B.hardTarget(false, nil, hard, 1.4), 1, "no track playing")
	eq(B2B.hardTarget(true, nil, hard, 1.4), 1.4, "no track, the event on")
end)

test("the gap: its legs, and two DJs arriving together take it in turn", function()
	local south, north = B2B.route({ 52, 167 }, 1, PLAN, BOOTH), B2B.route({ 52, 167 }, 2, PLAN, BOOTH)
	eq(B2B.inGap(south, 4, 5), false, "the walk to the last navmesh point")
	eq(B2B.inGap(south, 5, 6), true, "into the west mouth")
	eq(B2B.inGap(south, 7, 8), true, "to the east mouth")
	eq(B2B.inGap(south, 8, 9), false, "past the east mouth: cleared")
	eq(B2B.inGap(south, 6, 5), true, "out by the west mouth")
	-- both at the last navmesh point at once: the first to look takes the gap, the second holds until the first has
	-- reached the east mouth
	local using = {}
	local function try(route, from)
		if B2B.gapBusy(using) then
			return false
		end
		table.insert(using, { route, from, from + 1 })
		return true
	end
	eq(try(south, 5), true, "the first goes in")
	eq(try(north, 5), false, "the second holds")
	using[1][2], using[1][3] = 6, 7
	eq(try(north, 5), false, "still holding: the first is mid-gap")
	using[1][2], using[1][3] = 7, 8
	eq(try(north, 5), false, "still holding: the first is on its way to the east mouth")
	using[1][2], using[1][3] = 8, 9
	eq(try(north, 5), true, "the first is past the east mouth: the second goes in")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " B2B test(s) failed: " .. table.concat(failed, "; "))
end
