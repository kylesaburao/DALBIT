--!strict
-- Offline tests for the updraft's court round the plate (brief 66 answer 21.34, the user: "Catch falls only"): with the
-- walls built (Kit.Room.Built) the portal ends take a body on the court (J's interior, Kit.Updraft.Court, outside the
-- plate) only in a fall that began with its feet at or above the court's level (its fz: midway between the steps' top
-- tier and the house's lowest floor, Plan.Z_LOWER): the pure modules
-- studio/player/client/UpdraftRules.luau and UpdraftFall.luau on the repo's Plan and Kit. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/updraft_court.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file). It prints one line per
-- test and the totals, and exits with an error when a test fails. studio/player/tests/updraft.luau has the rest of the
-- updraft (the band, the net, the decks, the steps, the request's timing, the release).
-- A body's run is sampled as the scripts sample it: the client every FRAME (its Heartbeat), stepping its fall
-- (UpdraftFall) and asking UpdraftRules.zoneOf; the server every Kit.Updraft.Scan, stepping its own fall, asking
-- pastGuard, atRow and zoneOf and settling a request (UpdraftRules.settle), at several phases of its scan.
-- The avatar's numbers are the tests' own, as updraft.luau's: Roblox's R15 defaults (the root 3 over the feet, a
-- 7.2-stud jump under 196.2 gravity, a 16 walk) and a 240 Hz frame.
local Kit = require("./kit_arg").load(...)
local SkyGardenPlan = require("../../context/SkyGardenPlan")
local DistrictPlan = require("../../context/DistrictPlan")
local Rules = require("../client/UpdraftRules")
local Fall = require("../client/UpdraftFall")
local BuildingFrame = require("../../build/BuildingFrame")

local Plan = Kit.Plan
local K = Kit.Updraft
local R = Kit.Room
local ST = R.Steps
local ROOT_UP = 3
local GRAVITY = 196.2
local JUMP_V = math.sqrt(2 * GRAVITY * 7.2)
local WALK = 16
local FRAME = 1 / 240
local OWNER = Rules.Owner
local KIND = Rules.Kind
local VERDICT = Rules.Verdict
local NET_BOTTOM = DistrictPlan.GROUND_Z + DistrictPlan.REACH -- the server's: the district's reach over the street
local NET_BOTTOMS = { [OWNER.Building] = NET_BOTTOM, [OWNER.SkyGarden] = NET_BOTTOM }
-- the court's floor: J's slab, the steps' tier 0 (tier 1 stands on it)
local FLOOR = ST.Base
-- the steps' top tier's top: the highest a body stands on the court (Kit.Room's own derivation)
local TOP_TIER = ST.Base + ST.Tiers * ST.Rise
local J = K.Court
local PLATE = Plan.PLATE
-- a root's place in both owners' terms (the building frame at the identity, as updraft.luau's tests give it)
local function both(x: number, y: number, z: number): Rules.Places
	return { [OWNER.Building] = { x, y, z }, [OWNER.SkyGarden] = { x, y, z } }
end

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end
local function near(a: number, b: number, what: string, tol: number?)
	if math.abs(a - b) > (tol or 1e-9) then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local room = table.clone(R)
room.Built = true
local walled = Rules.edges(Plan, Kit.Detail, SkyGardenPlan, K, room)
local byName: { [string]: Rules.Edge } = {}
for _, e in walled do
	byName[e.name] = e
end
-- the portal ends alone: the tests give one plan point to both owners, so a point by the portal also stands under the
-- Sky Garden, whose net is not the portal's
local wSouth, wNorth = byName.PortalSouth, byName.PortalNorth
local ENDS = { wSouth, wNorth }
-- a point beside the plate nearer each end, along plan y, and that end
local ENDS_BY_Y: { { y: number, want: Rules.Edge } } = { { y = 40, want = wSouth }, { y = PLATE - 40, want = wNorth } }

-- ---------------------------------------------------------------- a body's run, as the scripts sample it
type Sample = { x: number, y: number, z: number, airborne: boolean }
type Run = {
	zone: Rules.Zone?, -- the client's catch, if any
	at: number?, -- its time
	serverZone: boolean, -- whether any scan's zoneOf took the body (the server would announce or set it down)
	seen: boolean, -- whether any scan saw it out (pastGuard)
	verdict: string?, -- the request's verdict, when the client set the body down
}

-- The client's frames over [0, duration] until a zone takes the body, then the server's scans from `phase` on, the
-- body standing on its set-down point after the catch; the client's request lands `latency` after the catch.
local function run(path: (number) -> Sample, duration: number, phase: number, latency: number): Run
	local cf = Fall.new()
	local out: Run = { serverZone = false, seen = false }
	local t = 0
	while t <= duration do
		local p = path(t)
		local at = both(p.x, p.y, p.z)
		Fall.step(cf, p.airborne, at, ROOT_UP)
		local z = Rules.zoneOf(ENDS, K, at, NET_BOTTOMS, ROOT_UP, cf)
		if z ~= nil then
			out.zone, out.at = z, t
			break
		end
		t += FRAME
	end
	local caught = out.at
	local zone = out.zone
	local setDown: Sample? = nil
	if zone ~= nil then
		local sx, sy, sz = Rules.toPlan(zone.edge, zone.ra, zone.ro, zone.rh + ROOT_UP)
		setDown = { x = sx, y = sy, z = sz, airborne = false }
	end
	local sf = Fall.new()
	local s: Rules.Announcements = { busyUntil = 0 }
	local stop = if caught ~= nil then caught + 3 * K.NetLatency else duration
	local ts = phase
	while ts <= stop do
		local p = if caught ~= nil and ts >= caught then setDown :: Sample else path(ts)
		local at = both(p.x, p.y, p.z)
		Fall.step(sf, p.airborne, at, ROOT_UP)
		if caught ~= nil and s.requested == nil and out.verdict == nil and ts >= caught + latency then
			s.requested = caught + latency
		end
		local seen = Rules.pastGuard(ENDS, K, at, NET_BOTTOMS, ROOT_UP, sf)
		out.seen = out.seen or seen
		out.serverZone = out.serverZone or Rules.zoneOf(ENDS, K, at, NET_BOTTOMS, ROOT_UP, sf) ~= nil
		local v = Rules.settle(s, seen, Rules.atRow(ENDS, K, at, ROOT_UP), ts, K)
		if v ~= nil and out.verdict == nil then
			out.verdict = v
		end
		ts += K.Scan
	end
	return out
end

-- the server's scan phases and the request's latencies each run is tried at
local PHASES = { 0, K.Scan / 4, K.Scan / 2, 3 * K.Scan / 4 }
local LATENCIES = { 0, K.NetLatency / 2 }

-- a body standing still at (x, y), its feet at `feet`
local function still(x: number, y: number, feet: number): (number) -> Sample
	return function(_: number): Sample
		return { x = x, y = y, z = feet + ROOT_UP, airborne = false }
	end
end
-- a body walking at (vx, vy) from (x, y) on a floor at `feet`
local function walk(x: number, y: number, vx: number, vy: number, feet: number): (number) -> Sample
	return function(t: number): Sample
		return { x = x + vx * t, y = y + vy * t, z = feet + ROOT_UP, airborne = false }
	end
end
-- A body moving at (vx, vy) from (x, y) with its feet at `feet`, standing until `leave`, then airborne from there with
-- upward speed vz (0: a step off, JUMP_V: a jump), until its feet are back down at `land`, where it stands.
local function flight(
	x: number,
	y: number,
	vx: number,
	vy: number,
	feet: number,
	leave: number,
	vz: number,
	land: number
): (number) -> Sample
	return function(t: number): Sample
		local px, py = x + vx * t, y + vy * t
		if t <= leave then
			return { x = px, y = py, z = feet + ROOT_UP, airborne = false }
		end
		local tau = t - leave
		local f = feet + vz * tau - GRAVITY * tau * tau / 2
		if f <= land and vz - GRAVITY * tau <= 0 then
			return { x = px, y = py, z = land + ROOT_UP, airborne = false }
		end
		return { x = px, y = py, z = f + ROOT_UP, airborne = true }
	end
end

-- every phase and latency of a run: none caught by the client or the server, none seen out
local function neverCaught(path: (number) -> Sample, duration: number, what: string)
	for _, phase in PHASES do
		local r = run(path, duration, phase, 0)
		truthy(r.zone == nil, what .. ": caught by the client (" .. (if r.zone then r.zone.kind else "") .. ")")
		truthy(not r.serverZone, what .. ": the server would catch it (phase " .. phase .. ")")
		truthy(not r.seen, what .. ": the server sees it out (phase " .. phase .. ")")
	end
end
-- every phase and latency of a run: caught Direct at `want` by the client, its request played by the server
local function caughtDirect(path: (number) -> Sample, duration: number, want: Rules.Edge, what: string)
	for _, phase in PHASES do
		for _, latency in LATENCIES do
			local r = run(path, duration, phase, latency)
			local z = r.zone
			truthy(z ~= nil, what .. ": not caught")
			local zz = z :: Rules.Zone
			truthy(zz.kind == KIND.Direct and zz.edge == want, what .. ": " .. zz.kind .. " at " .. zz.edge.name)
			local ra, ro, rh = Rules.returnPoint(want, K, zz.a)
			near(zz.ra, ra, what .. " set-down along")
			near(zz.ro, ro, what .. " set-down in")
			near(zz.rh, rh, what .. " set-down floor")
			local when = " (phase " .. phase .. ", latency " .. latency .. ")"
			truthy(r.seen, what .. ": no scan saw it out" .. when)
			truthy(r.verdict == VERDICT.Play, what .. ": its gust not announced, " .. tostring(r.verdict) .. when)
		end
	end
end

-- ---------------------------------------------------------------- the court
-- Catches the court's bounds or its level drifting from their homes: J's interior about Kit.Building's plate point,
-- the plate inside it, and the level a fall onto it must begin at: midway between the steps' top tier's top and the
-- house's lowest floor, half the cap's height (Kit.Room.CapH) from each.
test("each walled end's court: J's interior, the plate inside it, its level midway under the lowest floor", function()
	near((J[1] + J[3]) / 2, Kit.Building.plateX, "J's middle along x: GUST's axis")
	near((J[2] + J[4]) / 2, Kit.Building.plateY, "J's middle along y: GUST's axis")
	near(J[3] - J[1], K.CourtBlock[1] - 2 * K.CourtOffset, "J's length along x")
	near(J[4] - J[2], K.CourtBlock[2] - 2 * K.CourtOffset, "J's depth along y")
	truthy(J[1] < 0 and J[2] < 0 and J[3] > PLATE and J[4] > PLATE, "J stands round the plate")
	local box = R.KeepOut.Plate
	for _, e in ENDS do
		near(#e.courts, 1, e.name .. " has the court")
		local c = e.courts[1]
		for i, v in { c.x0, c.y0, c.x1, c.y1 } do
			near(v, J[i], e.name .. " court bound " .. i)
		end
		for i, v in { [1] = c.px0, [2] = c.py0, [4] = c.px1, [5] = c.py1 } do
			near(v, box[i], e.name .. " court plate " .. i .. ": the plate's")
		end
		near(Plan.Z_LOWER - c.fz, R.CapH / 2, e.name .. " court fz: half the cap under the lowest floor")
		near(c.fz - TOP_TIER, R.CapH / 2, e.name .. " court fz: half the cap over the top tier")
	end
end)

-- Catches a body that only stands or walks on the court being carried off it (the user's park: "players walk the park
-- freely, benches included"): beside the plate west of the W steps and east, in the portal ends' lines north and
-- south (the net's reach), every scan phase, client and server.
test("walking on the court floor: never caught, never seen out, a walker's request refused", function()
	type Walk = { x: number, y: number, vx: number, vy: number, what: string }
	local walks: { Walk } = {
		{ x = -39, y = 200, vx = 0, vy = -WALK, what = "west of the W steps" },
		{ x = PLATE + 1, y = 20, vx = 0, vy = WALK, what = "east of the plate" },
		{ x = 150, y = 265, vx = WALK, vy = 0, what = "in the north opening's line" },
		{ x = 150, y = -25, vx = WALK, vy = 0, what = "in the south opening's line" },
		{ x = J[1] + 1, y = PLATE / 2, vx = 0, vy = WALK, what = "along J's west face" },
	}
	for _, w in walks do
		neverCaught(walk(w.x, w.y, w.vx, w.vy, FLOOR), 2, w.what)
	end
	-- a client that asks anyway, walking: no scan saw it out, so its request is refused
	local s: Rules.Announcements = { busyUntil = 0 }
	local walker = Fall.new()
	local at = both(-39, 200, FLOOR + ROOT_UP)
	Fall.step(walker, false, at, ROOT_UP)
	s.requested = 10
	local v: string? = nil
	local t = 10
	while v == nil and t <= 10 + 3 * K.NetLatency do
		v = Rules.settle(s, Rules.pastGuard(ENDS, K, at, NET_BOTTOMS, ROOT_UP, walker), false, t, K)
		t += K.Scan
	end
	truthy(v == VERDICT.Unseen, "a walker's request: " .. tostring(v))
end)

-- Catches furniture on the court read as a fall: a body standing on a bench's seat (Plan.SEAT_Z over the floor) or on
-- the highest piece the court has (the top tier's height), still or walking along it, is left where it stands.
test("standing on a bench top on the court: never caught, never seen out", function()
	for _, top in { Plan.SEAT_Z, ST.Tiers * ST.Rise } do
		neverCaught(still(PLATE + 5, 120, FLOOR + top), 1, "on a piece " .. top .. " high, east of the plate")
		neverCaught(walk(150, 265, WALK, 0, FLOOR + top), 1, "along a piece " .. top .. " high, north")
	end
end)

-- Catches a jump on the court taken for a fall: a jump on the court floor or off a bench top is airborne but began
-- under the court's level, so neither the client nor the server takes it, standing or moving (the fall record's own test
-- below catches a level read at a jump's peak).
test("jumping on the court and off a bench: never caught, never seen out", function()
	for _, base in { 0, Plan.SEAT_Z } do
		for _, v in { 0, WALK } do
			for _, p in { { PLATE + 5, 120 }, { 150, 265 }, { -39, 200 } } do
				local what = "a jump at " .. p[1] .. ", " .. p[2] .. " from " .. base .. " moving " .. v
				neverCaught(flight(p[1], p[2], v, 0, FLOOR + base, 0.1, JUMP_V, FLOOR), 1.5, what)
			end
		end
	end
end)

-- Catches a hop off the W steps onto the court read as a fall: every tier's top is under the court's level, so a step
-- or a jump off any tier, the top one included, westward down onto the court, is left alone (dir1's TestPlace
-- walk-off at x -39 is one of them).
test("a hop off the W steps' tiers onto the court: never caught, never seen out", function()
	for i = 1, ST.Tiers do
		local feet = ST.Base + ST.Rise * i
		local x = -(ST.Tiers + 0.5 - i) * ST.Tread
		for _, vz in { 0, JUMP_V } do
			local what = "off tier " .. i .. (if vz > 0 then ", jumping" else ", stepping")
			neverCaught(flight(x, PLATE / 2, -WALK, 0, feet, 0.1, vz, FLOOR), 2, what)
		end
	end
end)

-- Catches a fall from the main floor's level onto the court left uncaught, or caught with no gust: a body walking off
-- the plate's east edge at Z_MAIN falls past the deck's top over the court; the client sets it down directly at the
-- nearer end, and every scan phase sees the fall in the air over the court before the catch, so the server plays its
-- Direct gust whether the request lands at once or half a round trip late.
test("a fall from the main floor's edge onto the court: Direct at the nearer end, its gust announced", function()
	for _, c in ENDS_BY_Y do
		local y, want = c.y, c.want
		local leave = 3 * K.Scan -- walking a few scans' way to the edge, so every phase has seen it standing
		local path = flight(PLATE - WALK * leave, y, WALK, 0, Plan.Z_MAIN, leave, 0, FLOOR)
		caughtDirect(path, 2, want, "off the main floor's east edge at y " .. y)
	end
end)

-- Catches a fall from the lower floor's level left uncaught: a body standing at Z_LOWER over the court (a ledge past
-- the plate's east edge) steps off; under the deck's top from the start, it is set down directly on its first frame
-- in the air, and the scans that saw it standing there at that level play its gust.
test("a fall from the lower floor's level onto the court: Direct at the nearer end, its gust announced", function()
	for _, c in ENDS_BY_Y do
		local y, want = c.y, c.want
		local leave = 3 * K.Scan -- standing over the court for a few scans first
		local path = flight(PLATE + 0.5, y, 0, 0, Plan.Z_LOWER, leave, 0, FLOOR)
		caughtDirect(path, 2, want, "off a ledge at the lower floor's level at y " .. y)
		local r = run(path, 2, 0, 0)
		near(r.at :: number, leave + FRAME, "set down on its first frame in the air", FRAME)
	end
end)

-- Catches the court's level read on a knife edge: in the game a body's feet come from its world position through the
-- building frame, a few ulps off the plan's level. Through the move's turned, raised frame (updraft.luau's MOVE), a
-- body standing on the lower floor's level over the court and stepping off is caught, and one on the top tier is not,
-- however the round trip rounds, with the frame's noise far under the half cap each side keeps.
test(
	"the court's level through a turned frame's round trip: the lower floor's fall caught, the top tier's not",
	function()
		local frame: BuildingFrame.Frame =
			{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
		local function turned(x: number, y: number, z: number): Rules.Places
			local bx, by, bz = BuildingFrame.worldToPlate(frame, BuildingFrame.plateToWorld(frame, x, y, z))
			return { [OWNER.Building] = { bx, by, bz }, [OWNER.SkyGarden] = { bx, by, bz } }
		end
		local fz = wSouth.courts[1].fz
		type Case = { feet: number, caught: boolean, what: string }
		local cases: { Case } = {
			{ feet = Plan.Z_LOWER, caught = true, what = "the lower floor's level" },
			{ feet = TOP_TIER, caught = false, what = "the top tier" },
		}
		for _, c in cases do
			for _, x in { PLATE + 0.5, PLATE + 7.3, PLATE + 2 / 3 } do
				for _, y in { 40 + 1 / 3, PLATE - 40 - 1 / 7 } do
					local f = Fall.new()
					local stand = turned(x, y, c.feet + ROOT_UP)
					Fall.step(f, false, stand, ROOT_UP)
					local level = f.from[OWNER.Building]
					truthy(math.abs(level - c.feet) < R.CapH / 4, c.what .. ": the round trip moved the feet far")
					local air = turned(x, y, c.feet + ROOT_UP - 1 / 9)
					Fall.step(f, true, air, ROOT_UP)
					local z = Rules.zoneOf(ENDS, K, air, NET_BOTTOMS, ROOT_UP, f)
					local what = c.what .. " at " .. x .. ", " .. y .. " (level " .. level .. ", fz " .. fz .. ")"
					truthy((z ~= nil) == c.caught, what .. (if c.caught then ": not caught" else ": caught"))
				end
			end
		end
	end
)

-- The court's bounds keep their meaning in a fall: inside the plate (the lower and main floors) is not the court, the
-- deck stands over the deck's top, and outside J there is no court; feet at the street's reach are never caught. The
-- deck is seen out once the feet stand on it: a fall onto the court begins there.
test("the court's bounds in a fall: not inside the plate, not on the deck, not outside J", function()
	local falling: Rules.Fall = { airborne = true, from = { [OWNER.Building] = Plan.Z_MAIN } }
	local gate = (R.Gate[1] + R.Gate[2]) / 2
	local deckTop = R.Deck.Boards[2]
	type Spot = { x: number, y: number, z: number, what: string }
	local spots: { Spot } = {
		{ x = 82, y = 100, z = Plan.Z_LOWER + ROOT_UP, what = "the lower floor inside the plate" },
		{ x = 1, y = 1, z = Plan.Z_LOWER + ROOT_UP, what = "the lower floor's corner" },
		{ x = 68, y = 138, z = Plan.Z_MAIN + ROOT_UP, what = "the main floor" },
		{ x = J[1] - 1, y = PLATE / 2, z = FLOOR + ROOT_UP, what = "west of J" },
		{ x = 170, y = J[4] + 1, z = FLOOR + ROOT_UP, what = "north of J, at the court's level" },
		{ x = 170, y = J[2] - 1, z = FLOOR + ROOT_UP - 50, what = "south of J, under the court" },
		{ x = 170, y = -500, z = FLOOR + ROOT_UP, what = "the city" },
	}
	for _, p in spots do
		local at = both(p.x, p.y, p.z)
		truthy(Rules.zoneOf(ENDS, K, at, NET_BOTTOMS, ROOT_UP, falling) == nil, p.what .. ": caught")
		truthy(not Rules.pastGuard(ENDS, K, at, NET_BOTTOMS, ROOT_UP, falling), p.what .. ": seen out")
	end
	for _, y in { PLATE + R.Deck.Out / 2, -R.Deck.Out / 2 } do
		local at = both(gate, y, deckTop + ROOT_UP)
		local onDeck = Fall.new()
		Fall.step(onDeck, false, at, ROOT_UP)
		truthy(Rules.zoneOf(ENDS, K, at, NET_BOTTOMS, ROOT_UP, onDeck) == nil, "the deck at y " .. y .. ": caught")
		truthy(Rules.pastGuard(ENDS, K, at, NET_BOTTOMS, ROOT_UP, onDeck), "the deck at y " .. y .. ": not seen out")
	end
	local low = both(-39, 120, NET_BOTTOM + ROOT_UP)
	truthy(Rules.zoneOf(ENDS, K, low, NET_BOTTOMS, ROOT_UP, falling) == nil, "feet at the street's reach")
end)

-- dir1's case (a body teleported to rest on the court at plate (190, 265), in the north opening's line, beside one at
-- x 148): at rest it is not a fall, so neither is caught (the north end's net covers the court there). The same
-- points in a fall from the lower floor's level are the north end's Net gust: it rises under the soffit,
-- over the guard and the pieces, and ends on its set-down row on the floor, the same at both.
test("dir1's (190, 265) and (148, 265): at rest not caught; in a fall the same Net gust, under the soffit", function()
	local z0 = Plan.Z_DECK_BOT + ROOT_UP
	local head = Plan.AVATAR_H - ROOT_UP
	local falling: Rules.Fall = { airborne = true, from = { [OWNER.Building] = Plan.Z_LOWER } }
	local peaks: { [number]: number } = {}
	for _, x in { 190, 148 } do
		local at = both(x, 265, z0)
		local resting = Fall.new()
		Fall.step(resting, false, at, ROOT_UP)
		truthy(Rules.zoneOf(ENDS, K, at, NET_BOTTOMS, ROOT_UP, resting) == nil, "x " .. x .. ": caught at rest")
		truthy(Rules.zoneOf(ENDS, K, at, NET_BOTTOMS, ROOT_UP) == nil, "x " .. x .. ": caught with no fall known")
		truthy(not Rules.pastGuard(ENDS, K, at, NET_BOTTOMS, ROOT_UP, resting), "x " .. x .. ": seen out at rest")
		local z = Rules.zoneOf(ENDS, K, at, NET_BOTTOMS, ROOT_UP, falling) :: Rules.Zone
		truthy(z ~= nil and z.kind == KIND.Net and z.edge == wNorth, "x " .. x .. ": in a fall, not the north net")
		near(z.ra, x, "x " .. x .. ": set down in its line")
		local path = Rules.carry(z, K, ROOT_UP, 0, 0, 0)
		local peak = -math.huge
		local t = 0
		while t <= path.duration do
			local _, _, h = Rules.sample(path, t)
			peak = math.max(peak, h)
			t += FRAME
		end
		truthy(wNorth.floor + peak + head < wNorth.ceil, "x " .. x .. ": the head over the soffit")
		local a, o, h = Rules.sample(path, path.duration)
		near(a, x, "x " .. x .. ": ends along")
		near(o, -K.ReturnInset, "x " .. x .. ": ends inside")
		near(h, ROOT_UP + K.SetDrop, "x " .. x .. ": ends over the floor")
		peaks[x] = peak
	end
	near(peaks[190], peaks[148], "the same rise")
end)

-- Catches the fall record keeping a jump's peak or a stale body's level: it holds the feet's last standing level
-- through the air, and a reset forgets it.
test("UpdraftFall: the level is where the feet last stood; airborne by Jumping and Freefall only", function()
	local f = Fall.new()
	truthy(not Fall.takes(f, OWNER.Building, Plan.Z_LOWER), "a new record takes nothing")
	Fall.step(f, false, both(0, 0, Plan.Z_MAIN + ROOT_UP), ROOT_UP)
	truthy(Fall.from(f, OWNER.Building, Plan.Z_LOWER), "standing on the main floor: from above the lowest floor")
	truthy(not Fall.takes(f, OWNER.Building, Plan.Z_LOWER), "standing is no fall")
	Fall.step(f, true, both(0, 0, FLOOR + ROOT_UP), ROOT_UP)
	truthy(Fall.takes(f, OWNER.Building, Plan.Z_LOWER), "in the air, under the lowest floor: still the main floor's")
	Fall.step(f, false, both(0, 0, FLOOR + ROOT_UP), ROOT_UP)
	Fall.step(f, true, both(0, 0, Plan.Z_LOWER + 10), ROOT_UP)
	truthy(not Fall.takes(f, OWNER.Building, Plan.Z_LOWER), "a jump's peak is not its level")
	Fall.reset(f)
	truthy(not Fall.from(f, OWNER.Building, -math.huge), "reset forgets the level")
	truthy(Fall.isAirborne("Jumping") and Fall.isAirborne("Freefall"), "Jumping and Freefall are airborne")
	for _, state in { "Running", "Landed", "Seated", "Climbing", "Swimming" } do
		truthy(not Fall.isAirborne(state), state .. " stands on something")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("updraft_court: " .. table.concat(failed, ", "))
end
