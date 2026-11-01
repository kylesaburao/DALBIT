-- Offline tests for the ground pedestrians' logic (pure modules: StreetSignal, StreetRoute, StreetStream; and the night's
-- clubber walkers, Clubbers'). Run from
-- the repo root:
--     luau studio/streets/tests/run.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The signal and
-- radius values below are the tests' own; the route tests read the real DistrictPlan, whose own checks
-- (district_plan.py's pedestrian check) these repeat from the walker's side.
local StreetSignal = require("../StreetSignal")
local StreetRoute = require("../StreetRoute")
local StreetStream = require("../StreetStream")
local DistrictPlan = require("../../context/DistrictPlan")
local StreetLookData = require("../StreetLookData")
local NpcWalk = require("../../npc/NpcWalk")
local Clubbers = require("../../npc/Clubbers")
local NightCount = require("../../sky/client/NightCount")
local SkyClock = require("../../sky/client/SkyClock")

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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- the tests' own schedule: A and B 16 + 3 + 1, the walk phase P 12 + 6 + 2, a 60 s cycle
local SIGNALS = {
	cycle = 60,
	phases = {
		{ name = "A", green = 16, amber = 3, allred = 1 },
		{ name = "B", green = 16, amber = 3, allred = 1 },
		{ name = "P", green = 12, amber = 6, allred = 2 },
	},
}
local CFG = { CrossLevel = "street", WalkPhase = "P" }

-- ---------------------------------------------------------------- StreetSignal
test("window: P starts after A and B, its walk, flash and clearance in order", function()
	local s, g, a, f = StreetSignal.window(SIGNALS, "P")
	eq(s, 40, "start")
	eq(g, 52, "green end")
	eq(a, 58, "amber end")
	eq(f, 60, "finish")
end)

test("walkLeft: the walk and flash left, 0 outside them, the same every cycle", function()
	near(StreetSignal.walkLeft(SIGNALS, "P", 40), 18, "at its start")
	near(StreetSignal.walkLeft(SIGNALS, "P", 50), 8, "into the walk")
	near(StreetSignal.walkLeft(SIGNALS, "P", 55), 3, "in the flash")
	near(StreetSignal.walkLeft(SIGNALS, "P", 58), 0, "at the all-red")
	near(StreetSignal.walkLeft(SIGNALS, "P", 39), 0, "in B's clearance")
	near(StreetSignal.walkLeft(SIGNALS, "P", 1000), 18, "1000 s is a P start")
end)

test("waitFor: start while the time left covers the crossing, else wait for the next walk", function()
	-- 60 studs at 6 st/s takes 10 s
	near(StreetSignal.waitFor(SIGNALS, "P", 40, 60, 6), 0, "at the walk's start")
	near(StreetSignal.waitFor(SIGNALS, "P", 48, 60, 6), 0, "exactly 10 s left")
	near(StreetSignal.waitFor(SIGNALS, "P", 49, 60, 6), 51, "9 s left: the next walk")
	near(StreetSignal.waitFor(SIGNALS, "P", 30, 60, 6), 10, "in B: until P")
	near(StreetSignal.waitFor(SIGNALS, "P", 0, 60, 6), 40, "in A")
end)

-- ---------------------------------------------------------------- StreetRoute on DistrictPlan
local ROUTES = StreetRoute.build(DistrictPlan, CFG)
local SPEED = DistrictPlan.WALK.speed

test("build: every DistrictPlan route, closed, with no empty leg", function()
	eq(#ROUTES, #DistrictPlan.WALK.routes, "routes")
	for i, r in ROUTES do
		truthy(#r.legs >= 2, r.name .. " has under two legs")
		local sum = 0
		for _, leg in r.legs do
			truthy(leg.len > 0, r.name .. " has an empty leg")
			sum += leg.len
		end
		near(sum, r.length, r.name .. " length")
		local first, last = r.legs[1], r.legs[#r.legs]
		eq(last.b[1] == first.a[1] and last.b[2] == first.a[2], true, r.name .. " closes on its first point")
		eq(r.name, DistrictPlan.WALK.routes[i].name, "route order")
	end
end)

test("build: the crossings are the plan's 14 (district_plan.py's pedestrian check), each within the walk + flash", function()
	local count = 0
	local s, _, a = StreetSignal.window(DistrictPlan.SIGNALS, CFG.WalkPhase)
	for _, r in ROUTES do
		for _, leg in r.legs do
			if leg.crossing then
				count += 1
				truthy(leg.len / SPEED <= a - s, string.format("%s: a %.0f-stud crossing outlasts the walk", r.name, leg.len))
				eq(leg.a[3], DistrictPlan.LEVELS[CFG.CrossLevel], r.name .. " crossing level")
			end
		end
	end
	-- the count district_plan.py printed on 2026-10-30 (its check 3b: "cross only on crosswalks (14 crossings)")
	eq(count, 14, "crossings")
end)

test("build: leg heights are the plan's levels", function()
	local heights = {}
	for _, z in DistrictPlan.LEVELS do
		heights[z] = true
	end
	for _, r in ROUTES do
		for _, leg in r.legs do
			truthy(heights[leg.a[3]] and heights[leg.b[3]], r.name .. " has a leg off the plan's levels")
		end
	end
end)

-- the tests' own lane step (a 2-stud body) and path agent radius; the lanes' margin inside a crosswalk's edges is that
-- radius plus the plan's bollard radius, as Streets sets it from Kit.Npc.AgentRadius
local STEP, AGENT = 2, 2
local BOLLARD = DistrictPlan.GROUND.D.bollard
local MARGIN = AGENT + BOLLARD.r

test("lanes: across a 10-wide crosswalk, 2 apart and margin inside both edges, centred, from the right of the way across; reversed, the other side", function()
	local north = { a = { 0, 0, 0 }, b = { 0, 20, 0 }, len = 20, crossing = true, crosswalk = { -5, 0, 5, 20 } }
	eq(table.concat(StreetRoute.lanes(north, STEP, MARGIN), ","), "2,0,-2", "north: offsets to the right (east)")
	eq(table.concat(StreetRoute.lanes(north, STEP, 1), ","), "4,2,0,-2,-4", "a body's half-width margin: the edges")
	eq(table.concat(StreetRoute.lanes(north, STEP, 3.5), ","), "1,-1", "two lanes, centred")
	eq(table.concat(StreetRoute.lanes(north, STEP, 4.5), ","), "0", "one lane: the centre")
	local p = StreetRoute.shift(north, north.a, 2)
	eq(p[1], 2, "north lane 1 x (east of the line)")
	eq(p[2], 0, "north lane 1 y (still on the curb line)")
	local south = { a = { 0, 20, 0 }, b = { 0, 0, 0 }, len = 20, crossing = true, crosswalk = { -5, 0, 5, 20 } }
	eq(table.concat(StreetRoute.lanes(south, STEP, MARGIN), ","), "2,0,-2", "south: the same offsets")
	p = StreetRoute.shift(south, south.a, 2)
	eq(p[1], -2, "south lane 1 x: the west half, so the two first lanes pass")
	eq(p[2], 20, "south lane 1 y")
	local narrow = { a = { 0, 0, 0 }, b = { 0, 20, 0 }, len = 20, crossing = true, crosswalk = { -2, 0, 2, 20 } }
	eq(table.concat(StreetRoute.lanes(narrow, STEP, MARGIN), ","), "0", "narrower than both margins: the centre line")
	local plain = { a = { 0, 0, 0 }, b = { 0, 20, 0 }, len = 20, crossing = false }
	eq(table.concat(StreetRoute.lanes(plain, STEP, MARGIN), ","), "0", "no crossing: the centre line")
end)

-- the plan's obstacles at the curbs: every bollard and every signal pole's footing collar, { x, y, radius }
local function curbObstacles()
	local out = {}
	for _, b in DistrictPlan.GROUND.furniture.bollard do
		table.insert(out, { b[1], b[2], BOLLARD.r })
	end
	for _, nd in DistrictPlan.GROUND.nodes do
		for _, pole in nd.poles do
			table.insert(out, { pole.at[1], pole.at[2], DistrictPlan.GROUND.D.base.r })
		end
	end
	return out
end

-- the curb spots of every plan crossing's lanes at margin, closer than AGENT to an obstacle's face
local function tightSpots(margin: number): { string }
	local obstacles, out = curbObstacles(), {}
	for _, r in ROUTES do
		for _, leg in r.legs do
			if leg.crossing then
				for _, off in StreetRoute.lanes(leg, STEP, margin) do
					for _, endAt in { leg.a, leg.b } do
						local p = StreetRoute.shift(leg, endAt, off)
						for _, o in obstacles do
							local gap = math.sqrt((p[1] - o[1]) ^ 2 + (p[2] - o[2]) ^ 2) - o[3]
							if gap < AGENT - 1e-6 then
								table.insert(out, string.format("%s (%.1f, %.1f) %.2f off (%g, %g)", r.name, p[1], p[2],
									gap, o[1], o[2]))
							end
						end
					end
				end
			end
		end
	end
	return out
end

test("lanes: every plan crossing's curb spots keep the path agent's radius off every bollard and signal pole", function()
	local tight = tightSpots(MARGIN)
	truthy(#tight == 0, "spots inside the agent's radius: " .. table.concat(tight, "; "))
	-- the clamp is what keeps them clear: lanes out to a body's half-width from the edges stand by the bollards
	truthy(#tightSpots(STEP / 2) > 0, "the unclamped lanes found no tight spot: the check is not testing the clamp")
end)

test("giveUp: a body in a lane is set onto its piece's end on the centre line and takes the centre lane; outside one, its lane stands", function()
	local leg = { a = { 0, 0, 0 }, b = { 0, 20, 0 }, len = 20, crossing = true, crosswalk = { -5, 0, 5, 20 } }
	local route = { name = "t", legs = { leg }, length = 20 }
	local w = { route = 1, leg = 1, s = 0 }
	local at, lane = StreetRoute.giveUp(route, w, 12, "k")
	eq(at[1], 0, "x on the centre line, whatever lane it walked")
	eq(at[2], 12, "y at the piece's end")
	eq(lane.key, "k", "the crossing's key")
	eq(lane.i, StreetRoute.CENTRE, "the centre lane")
	eq(lane.off, 0, "no offset: the rest of the crossing on the centre line")
	-- once on the centre line (or on no crossing) no key is given: its lane stands, so the next reset is no new lane
	local at2, lane2 = StreetRoute.giveUp(route, w, 20, nil)
	eq(at2[2], 20, "the leg's end")
	eq(lane2, nil, "no new lane")
	truthy(StreetRoute.CENTRE < 1, "the centre lane is no lane index another body can take")
end)

-- the tests' own path agent radius and body room (Kit.Npc's AgentRadius and StandRoom, as Streets passes them): a leg
-- is direct from 2 x (2 + 2) = 8 studs free
local DIRECT = { AgentRadius = AGENT, StandRoom = STEP }

-- the plan leg of the route named name from (ax, ay) to (bx, by)
local function legOf(name: string, ax: number, ay: number, bx: number, by: number)
	for _, r in ROUTES do
		if r.name == name then
			for _, leg in r.legs do
				if math.abs(leg.a[1] - ax) < 1 and math.abs(leg.a[2] - ay) < 1 and math.abs(leg.b[1] - bx) < 1
					and math.abs(leg.b[2] - by) < 1 then
					return leg
				end
			end
		end
	end
	error(string.format("%s has no leg (%g, %g) to (%g, %g)", name, ax, ay, bx, by), 2)
end

test("build: every leg carries the plan's free width (WALK.routes[].free, by its first point)", function()
	for i, r in ROUTES do
		local plan = DistrictPlan.WALK.routes[i]
		eq(#plan.free, #plan.pts, r.name .. " free widths")
		for _, leg in r.legs do
			truthy(type(leg.free) == "number" and leg.free >= 0, r.name .. " has a leg without a free width")
		end
	end
	-- a stair between levels is never free: its ends are on two levels
	eq(legOf("Deck south: SE and SW bases", 269, -12, 269, -60).free, 0, "the S-H1 stair")
end)

test("direct: the deck's and bridges' long legs yes; Avenue-east under the Jade columns, the 8-wide footways, stairs no", function()
	local yes = {
		{ "Deck north: NW and NE-a", 266, 567, -158.18, 567, "Gureum out" },
		{ "Deck north: NW and NE-a", -158.18, 567, 266, 567, "Gureum back" },
		{ "Deck north: NW and NE-a", 266, 548, 401.2, 548, "BR-NEa" },
		{ "Deck north: NW and NE-a", 253, -60, 253, 470, "the spine" },
		{ "Deck south: SE and SW bases", 348, -278, 348, -385.3, "BR-SE" },
		{ "Deck south: SE and SW bases", -153, -294, -153, -451, "BR-SW" },
		{ "Deck south: SE and SW bases", 348, -278, -137, -278, "the south deck" },
		{ "Deck east: the Jade Pagoda", 268, -72, 666.3, -72, "the Jade deck" },
	}
	for _, c in yes do
		local leg = legOf(c[1], c[2], c[3], c[4], c[5])
		truthy(StreetRoute.direct(leg, DIRECT), string.format("%s (%.2f free) is not direct", c[6], leg.free))
	end
	local no = {
		{ "Avenue-east circuit", 341, -67.5, 585, -67.5, "Ok alley under the Jade deck's columns" },
		{ "West blocks circuit", -397, 402, -65, 402, "an 8-wide footway" },
		{ "Deck south: SE and SW bases", 269, -12, 269, -60, "the S-H1 stair" },
	}
	for _, c in no do
		local leg = legOf(c[1], c[2], c[3], c[4], c[5])
		truthy(not StreetRoute.direct(leg, DIRECT), string.format("%s (%.2f free) is direct", c[6], leg.free))
	end
end)

test("direct: a hub turn only where it is clear (H5's turn yes; H1's past its stair head and the S-H1 head no)", function()
	truthy(StreetRoute.direct(legOf("Deck north: NW and NE-a", 253, 470, 266, 567), DIRECT), "H5's turn")
	truthy(StreetRoute.direct(legOf("Deck south: SE and SW bases", -137, -278, -153, -294), DIRECT), "H6's turn")
	truthy(not StreetRoute.direct(legOf("Deck east: the Jade Pagoda", 269, -60, 268, -72), DIRECT),
		"H1's turn past the S-H1 stair head")
	truthy(not StreetRoute.direct(legOf("Deck north: NW and NE-a", 269, -60, 253, -60), DIRECT),
		"along the S-H1 stair head")
end)

test("direct: the threshold is the path agent and a body's room each side, inclusive", function()
	local room = 2 * (DIRECT.AgentRadius + DIRECT.StandRoom)
	local leg = { a = { 0, 0, 0 }, b = { 0, 20, 0 }, len = 20, crossing = false, free = room }
	truthy(StreetRoute.direct(leg, DIRECT), "exactly the room")
	leg.free = room - 0.01
	truthy(not StreetRoute.direct(leg, DIRECT), "just under the room")
end)

test("unplanned: with no path, a direct walk walks straight to its goal alone; any other gives up", function()
	local goal = { X = 1, Y = 2, Z = 3 }
	local points = NpcWalk.unplanned(goal, true)
	eq(#points, 1, "one waypoint")
	eq(points[1].Position, goal, "the goal itself")
	eq(NpcWalk.unplanned(goal, false), nil, "not direct: no waypoints (NoPath)")
	eq(NpcWalk.unplanned(goal, nil), nil, "the house's walks (no direct): NoPath as before")
	-- the decision Streets makes per piece: straight on no path only on a direct leg
	local deck = legOf("Deck north: NW and NE-a", -158.18, 567, 266, 567)
	local alley = legOf("Avenue-east circuit", 341, -67.5, 585, -67.5)
	truthy(NpcWalk.unplanned(goal, StreetRoute.direct(deck, DIRECT)) ~= nil, "a Gureum piece walks straight")
	eq(NpcWalk.unplanned(goal, StreetRoute.direct(alley, DIRECT)), nil, "an Ok alley piece gives up and is reset")
end)

test("lane: the first free lane, else the first", function()
	local taken = { true, false, true }
	eq(StreetRoute.lane(function(i)
		return not taken[i]
	end, 3), 2, "first free")
	eq(StreetRoute.lane(function()
		return false
	end, 3), 1, "all held")
end)

test("lanes: every plan crossing has at least two curb spots, distinct, a body each, inside its crosswalk on the curb", function()
	local count = 0
	for _, r in ROUTES do
		for _, leg in r.legs do
			if leg.crossing then
				count += 1
				local cw = leg.crosswalk
				truthy(cw, r.name .. ": a crossing without its crosswalk")
				local lanes = StreetRoute.lanes(leg, STEP, MARGIN)
				truthy(#lanes >= 2, string.format("%s: %d lane(s) at %g,%g", r.name, #lanes, leg.a[1], leg.a[2]))
				local seen = {}
				for i, off in lanes do
					if i > 1 then
						near(lanes[i - 1] - off, STEP, r.name .. " lane spacing")
					end
					for _, endAt in { leg.a, leg.b } do
						local p = StreetRoute.shift(leg, endAt, off)
						local key = string.format("%.3f,%.3f", p[1], p[2])
						truthy(not seen[key], r.name .. ": two lanes on one spot " .. key)
						seen[key] = true
						-- the body (STEP wide, across the way) inside the crosswalk's width; moved along the curb, not
						-- off it (the coordinate along the way is the end's own)
						local alongX = math.abs(leg.b[1] - leg.a[1]) > math.abs(leg.b[2] - leg.a[2])
						if alongX then
							eq(p[1], endAt[1], r.name .. " along the way")
							truthy(p[2] - STEP / 2 >= cw[2] - 1e-6 and p[2] + STEP / 2 <= cw[4] + 1e-6,
								string.format("%s: lane %d at y %.2f outside the crosswalk %g..%g", r.name, i, p[2], cw[2], cw[4]))
						else
							eq(p[2], endAt[2], r.name .. " along the way")
							truthy(p[1] - STEP / 2 >= cw[1] - 1e-6 and p[1] + STEP / 2 <= cw[3] + 1e-6,
								string.format("%s: lane %d at x %.2f outside the crosswalk %g..%g", r.name, i, p[1], cw[1], cw[3]))
						end
						eq(p[3], endAt[3], r.name .. " height")
					end
				end
			end
		end
	end
	eq(count, 14, "crossings")
end)

test("spread: n walkers evenly along a route, on its legs", function()
	local r = ROUTES[1]
	local ws = StreetRoute.spread(r, 3, 1)
	eq(#ws, 3, "walkers")
	for k, w in ws do
		eq(w.route, 1, "route index")
		local d = w.s
		for j = 1, w.leg - 1 do
			d += r.legs[j].len
		end
		near(d, (k - 1) / 3 * r.length, "walker " .. k .. "'s distance")
	end
end)

test("advance: a walker never starts a crossing without the time to finish it, and waits at none for long", function()
	for i, r in ROUTES do
		local w = StreetRoute.spread(r, 1, i)[1]
		local t, dt = 0, 0.1
		local waitStart = nil
		for _ = 1, 36000 do -- an hour at 0.1 s
			local leg, s0 = w.leg, w.s
			StreetRoute.advance(r, w, t, dt, DistrictPlan.SIGNALS, CFG, SPEED)
			local L = r.legs[leg]
			if L.crossing and s0 == 0 then
				if w.leg == leg and w.s == 0 then
					waitStart = waitStart or t
					truthy(t - waitStart < DistrictPlan.SIGNALS.cycle, r.name .. ": a wait longer than a cycle")
				else
					-- it started within this step: the walk left then covered the crossing
					local startAt = t + dt - w.s / SPEED
					if w.leg ~= leg then
						startAt = t -- crossed a short leg whole within the step
					end
					truthy(StreetSignal.walkLeft(DistrictPlan.SIGNALS, CFG.WalkPhase, startAt) + dt >= L.len / SPEED,
						string.format("%s: started a %.0f-stud crossing at %.1f s without the time", r.name, L.len, startAt))
					waitStart = nil
				end
			end
			t += dt
		end
	end
end)

test("advance: one long step lands where many short steps do", function()
	local r = ROUTES[2]
	local a, b = StreetRoute.spread(r, 1, 2)[1], StreetRoute.spread(r, 1, 2)[1]
	StreetRoute.advance(r, a, 0, 300, DistrictPlan.SIGNALS, CFG, SPEED)
	for k = 0, 2999 do
		StreetRoute.advance(r, b, k * 0.1, 0.1, DistrictPlan.SIGNALS, CFG, SPEED)
	end
	eq(a.leg, b.leg, "leg")
	truthy(math.abs(a.s - b.s) < 1e-3, string.format("s %.4f vs %.4f", a.s, b.s))
end)

test("advance: a walker goes all the way round its route", function()
	local r = ROUTES[1]
	local w = StreetRoute.spread(r, 1, 1)[1]
	local seen = {}
	for k = 0, 1199 do
		StreetRoute.advance(r, w, k, 1, DistrictPlan.SIGNALS, CFG, SPEED)
		seen[w.leg] = true
	end
	for k = 1, #r.legs do
		truthy(seen[k], "never walked leg " .. k)
	end
end)

test("at and world: a walker's point lies on its leg; world Y is GROUND_Z + z and Z is -y", function()
	local r = ROUTES[3]
	local w = { route = 3, leg = 3, s = r.legs[3].len / 2 }
	local p = StreetRoute.at(r, w)
	local leg = r.legs[3]
	near(p[1], (leg.a[1] + leg.b[1]) / 2, "x")
	near(p[2], (leg.a[2] + leg.b[2]) / 2, "y")
	near(p[3], (leg.a[3] + leg.b[3]) / 2, "z")
	local x, y, z = StreetRoute.world(DistrictPlan, { 10, 20, 24 })
	eq(x, 10, "world x")
	eq(y, DistrictPlan.GROUND_Z + 24, "world y")
	eq(z, -20, "world z")
end)

test("exit: out of the street lift hall between its doors, onto the plaza route that starts there", function()
	local door, route = StreetRoute.exit(DistrictPlan, CFG)
	local hall, doors = DistrictPlan.PLAZAS.lobby_hall, DistrictPlan.PLAZAS.lobby_doors
	truthy(door[1] > doors[1] and door[1] < doors[2], "between the doors")
	eq(door[2], hall[2], "on the hall's front")
	eq(DistrictPlan.WALK.routes[route].name, "Dalbit plaza and market", "b1's route out (2026-10-30)")
	local p = DistrictPlan.WALK.routes[route].pts[1]
	truthy(p[2] < hall[2], "the route starts outside the hall, on the plaza side")
	truthy(math.abs(p[1] - door[1]) < (doors[2] - doors[1]) / 2, "in front of the doors")
end)

test("shopkeepers: every enterable shop has its keeper's spot and look, and every look a shop", function()
	local shops = {}
	for _, shop in DistrictPlan.SHOPS do
		shops[shop.kind] = true
		local k = DistrictPlan.KEEPERS[shop.kind]
		truthy(k, shop.kind .. " has no keeper spot")
		truthy(StreetLookData.SHOPKEEPERS[shop.kind], shop.kind .. " has no keeper look")
		local r = shop.rect
		truthy(k.at[1] >= r[1] and k.at[1] <= r[3] and k.at[2] >= r[2] and k.at[2] <= r[4], shop.kind .. "'s keeper is outside it")
	end
	for kind in StreetLookData.SHOPKEEPERS do
		truthy(shops[kind], "a keeper look for no shop: " .. kind)
	end
end)

test("stops: every step along the leg past s, then its end", function()
	local leg = { a = { 0, 0, 0 }, b = { 100, 0, 0 }, len = 100, crossing = false }
	local st = StreetRoute.stops(leg, 10, 40)
	eq(#st, 3, "stops")
	eq(st[1], 50, "first")
	eq(st[2], 90, "second")
	eq(st[3], 100, "the end")
	eq(#StreetRoute.stops(leg, 95, 40), 1, "near the end: just the end")
end)

test("kept: a piece's value found on its first call and kept, per route, leg and piece, nil included", function()
	local pieces, calls = {}, 0
	local function find()
		calls += 1
		return "path " .. calls
	end
	local w = { route = 2, leg = 3, s = 0 }
	eq(StreetRoute.kept(pieces, w, 1, find), "path 1", "first call")
	eq(StreetRoute.kept(pieces, w, 1, find), "path 1", "second call")
	eq(calls, 1, "finds after a miss and a hit")
	eq(StreetRoute.kept(pieces, w, 2, find), "path 2", "the next piece")
	eq(StreetRoute.kept(pieces, { route = 2, leg = 4, s = 0 }, 1, find), "path 3", "the next leg")
	eq(StreetRoute.kept(pieces, { route = 3, leg = 3, s = 0 }, 1, find), "path 4", "another route")
	eq(calls, 4, "finds for four pieces")
	local none = 0
	local function nothing()
		none += 1
		return nil
	end
	eq(StreetRoute.kept(pieces, w, 5, nothing), nil, "no path")
	eq(StreetRoute.kept(pieces, w, 5, nothing), nil, "no path, kept")
	eq(none, 1, "finds for a piece with none")
end)

test("forget: a forgotten piece is found again; the others stay kept", function()
	local pieces, calls = {}, 0
	local function find()
		calls += 1
		return "path " .. calls
	end
	local w = { route = 1, leg = 1, s = 0 }
	StreetRoute.kept(pieces, w, 1, find)
	StreetRoute.kept(pieces, w, 2, find)
	StreetRoute.forget(pieces, w, 1)
	eq(StreetRoute.kept(pieces, w, 1, find), "path 3", "found again")
	eq(StreetRoute.kept(pieces, w, 2, find), "path 2", "still kept")
	eq(calls, 3, "finds")
end)

-- ---------------------------------------------------------------- StreetStream
test("want: a body within inRadius, kept to outRadius, none beyond", function()
	local walkers = { { 0, 0, 0 }, { 150, 0, 0 }, { 250, 0, 0 }, { 0, 1000, 0 } }
	local players = { { 0, 0, 0 } }
	local w = StreetStream.want(walkers, players, {}, 200, 300)
	eq(w[1], true, "close")
	eq(w[2], true, "inside inRadius")
	eq(w[3], nil, "between the radii, no body yet")
	eq(w[4], nil, "far above")
	w = StreetStream.want(walkers, players, { [3] = true, [4] = true }, 200, 300)
	eq(w[3], true, "between the radii, kept")
	eq(w[4], nil, "far, dropped")
	eq(next(StreetStream.want(walkers, {}, { [1] = true }, 200, 300)), nil, "no players, no bodies")
end)

test("looks: a route's walkers fit in the street pool, so the k-th-look rule puts no twins on one route", function()
	eq(#ROUTES * DistrictPlan.WALK.per_route, 32, "walkers: 8 routes of 4 (brief 14 §5 item 8)")
	truthy(DistrictPlan.WALK.per_route <= #StreetLookData.PEDESTRIANS, "a route holds more walkers than there are looks")
end)


test("the night's clubber walkers: a fixed, even subset of the walker indices, with bodies only between dusk and dawn", function()
	-- the street's walkers, listed route by route as Streets lists them (8 routes of 4), at a share of 1/8
	local walkers = #DistrictPlan.WALK.routes * DistrictPlan.WALK.per_route
	local picked = {}
	for k = 1, walkers do
		if Clubbers.isClubber(k, 1 / 8) then
			table.insert(picked, k)
		end
	end
	eq(table.concat(picked, ","), "4,12,20,28", "one on every other route")
	-- night by the sky's clock (SkyClock.read's untilDawn, as Streets reads it): Blue (150 s into the cycle) to Dawn
	-- (570 s), the tests' own day of 1200 s; the seconds left agree with Clubbers.nightLeft on NightCount
	local atmosphere = {
		Segments = {
			{ from = "Golden", to = "Blue", seconds = 150 },
			{ from = "Blue", to = "Dawn", seconds = 420 },
			{ from = "Dawn", to = "Golden", seconds = 630 },
		},
		Night = { from = "Blue", to = "Dawn" },
		Event = { sky = "Night" },
		EventNights = { Cadence = 3 },
	}
	local function at(serverNow, attrs)
		local clock = SkyClock.read(attrs, atmosphere, serverNow)
		local left = if clock ~= nil then clock.untilDawn else nil
		eq(left, Clubbers.nightLeft(NightCount, attrs, serverNow, atmosphere), "SkyClock and Clubbers agree")
		return left ~= nil
	end
	eq(SkyClock.read({ CycleStart = 0 }, atmosphere, 300).untilDawn, 270, "the night's seconds left at 300 s")
	truthy(not at(100, { CycleStart = 0 }), "golden hour: no clubbers")
	truthy(at(300, { CycleStart = 0 }), "the night: clubbers")
	truthy(not at(1200 + 600, { CycleStart = 0 }), "the next morning: none")
	truthy(at(1200 + 600, { CycleStart = 0, HoldAt = 200 }), "a held Night jump: clubbers")
	truthy(not at(300, {}), "no sky running: none")
	truthy(Clubbers.nightLeft(nil, { CycleStart = 0 }, 300, atmosphere) == nil, "no NightCount: none")
end)

-- ---------------------------------------------------------------- totals
print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
