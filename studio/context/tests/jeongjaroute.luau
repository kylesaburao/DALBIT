-- Offline tests for the tray server's way to the jeongja (the pure module studio/context/JeongjaRoute.luau) on the
-- generated SkyGardenPlan: the route's ends, its navmesh and scripted legs, the stones in order, the legs back, and the
-- stand at the tea table clear of the cushions and facing the table. Run from the repo root:
--     luau studio/context/tests/jeongjaroute.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local JeongjaRoute = require("../JeongjaRoute")
local SG = require("../SkyGardenPlan")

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

local EPS = 1e-3 -- the export rounds plan values to 3 decimals

local function eq(a, b, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > EPS then
		error(string.format("%s: expected %.3f, got %.3f", what, b, a), 2)
	end
end

local function inside(x: number, y: number, r: { number }): boolean
	return x > r[1] and x < r[3] and y > r[2] and y < r[4]
end

local route = JeongjaRoute.route(SG)
local pv = SG.PAVILION
local first = JeongjaRoute.firstScripted(route) :: number

test("the route runs from the service door's pad to the tea table", function()
	eq(route[1].name, "service door", "first point")
	local svc = SG.CORE181.service
	near(route[1].y, (svc[1] + svc[2]) / 2, "the door's middle")
	local pad
	for _, piece in SG.PAVING.pieces do
		if piece.name == "service door" then
			pad = piece.rect
		end
	end
	assert(pad, "no service door paving")
	assert(inside(route[1].x, route[1].y, pad), "the first point stands on the pad")
	eq(route[#route].name, "tea table", "last point")
end)

test("navmesh over the deck and the garden walk to the pool landing, scripted from the first stone on", function()
	eq(route[first].name, "stone 1", "the first scripted point")
	eq(route[first - 1].name, "pool landing", "the last walked point")
	assert(inside(route[first - 1].x, route[first - 1].y, SG.POOL.landing), "the landing's point is on the landing")
	for i, p in route do
		eq(p.walk, i < first, p.name .. "'s walk")
	end
	local deck = SG.DECK.rect
	local onDeck = 0
	for i = 1, first - 1 do
		if inside(route[i].x, route[i].y, deck) then
			onDeck += 1
			eq(route[i].level, SG.DECK.rise, route[i].name .. "'s level")
		end
	end
	eq(onDeck, 2, "points on the deck")
end)

test("every stepping stone's centre in order, then the plinth, the maru's entry and the stand", function()
	for k, st in SG.STONES do
		local p = route[first + k - 1]
		eq(p.name, "stone " .. k, "stone " .. k .. "'s point")
		near(p.x, st.c[1], p.name .. " x")
		near(p.y, st.c[2], p.name .. " y")
		eq(p.level, SG.POOL.rim_h, p.name .. "'s level")
	end
	local rest = { "plinth", "maru entry", "tea table" }
	eq(#route, first + #SG.STONES - 1 + #rest, "points")
	for k, name in rest do
		eq(route[first + #SG.STONES - 1 + k].name, name, "point " .. k .. " after the stones")
	end
	local plinth = route[first + #SG.STONES]
	assert(inside(plinth.x, plinth.y, pv.plinth) and not inside(plinth.x, plinth.y, pv.maru), "the plinth's point")
	eq(plinth.level, pv.plinth_z, "the plinth's level")
	for _, p in { route[#route - 1], route[#route] } do
		assert(inside(p.x, p.y, pv.maru), p.name .. " on the maru")
		eq(p.level, pv.maru_z, p.name .. "'s level")
	end
end)

test("the legs in: navmesh then scripted, the entry sidestepped facing north", function()
	local legs = JeongjaRoute.legs(route)
	eq(#legs, #route - 1, "legs")
	local walked, scripted = 0, 0
	for _, l in legs do
		eq(l.to, l.from + 1, "a leg's end")
		if l.walk then
			walked += 1
		else
			scripted += 1
		end
	end
	eq(walked, first - 2, "navmesh legs")
	eq(scripted, #route - first + 1, "scripted legs")
	local entry = legs[#legs - 1]
	eq(route[entry.to].name, "maru entry", "the entry's leg")
	local n = pv.sides.N
	assert(entry.face and entry.face[1] == n[1] and entry.face[2] == n[2], "the entry's leg faces north")
end)

test("the legs back are the legs in, each walked and faced as it was walked in", function()
	eq(JeongjaRoute.leg(route, #route, true), nil, "nothing past the stand")
	eq(JeongjaRoute.leg(route, 1, false), nil, "nothing before the service door")
	for pos = 2, #route do
		local to, walk, face = JeongjaRoute.leg(route, pos, false)
		eq(to, pos - 1, "back from " .. pos)
		eq(walk, route[pos].walk, "back from " .. route[pos].name .. ": walk")
		eq(face, route[pos].face, "back from " .. route[pos].name .. ": face")
	end
	eq(JeongjaRoute.leg(route, #route + 3, false), #route - 1, "a position past the end reads as the end")
end)

test("the stand at the tea table: clear of the table and every cushion, facing the table's centre", function()
	local st = route[#route]
	local cx, cy = pv.c[1], pv.c[2]
	local th = pv.tea.s / 2
	assert(not inside(st.x, st.y, { cx - th, cy - th, cx + th, cy + th }), "off the table")
	local off = th + pv.cushion.gap + pv.cushion.s / 2
	local h = pv.cushion.s / 2
	for side, v in pv.sides do
		local ux, uy = cx + v[1] * off, cy + v[2] * off
		assert(not inside(st.x, st.y, { ux - h, uy - h, ux + h, uy + h }), "off the " .. side .. " cushion")
	end
	local f = st.face :: { number }
	local dx, dy = cx - st.x, cy - st.y
	local d = math.sqrt(dx * dx + dy * dy)
	near(f[1], dx / d, "face x")
	near(f[2], dy / d, "face y")
end)

test("a point's plan z is the garden's floor plus its level", function()
	near(JeongjaRoute.planZ(SG, route[1]), SG.Z, "the pad")
	near(JeongjaRoute.planZ(SG, route[#route]), SG.Z + pv.maru_z, "the maru")
end)

test("path: in from the service door to a cushion's point, out the same way back, nil off the water", function()
	local last = #route
	local door = { x = route[1].x + 0.5, y = route[1].y, z = SG.Z }
	-- a point on the maru beside the stand (the walk's goal at the table)
	local cushion = { x = route[last].x + 0.5, y = route[last].y - 0.5, z = SG.Z + pv.maru_z }
	local inn, innHops = JeongjaRoute.path(route, SG, door, cushion)
	assert(inn and innHops, "a way in")
	eq(#inn, last + 1, "every route point, then to (from is the walker's place)")
	eq(inn[#inn].x, cushion.x, "ends at to")
	for i, p in route do
		near(inn[i].x, p.x, p.name .. " x")
		near(inn[i].y, p.y, p.name .. " y")
		near(inn[i].z, JeongjaRoute.planZ(SG, p), p.name .. " z")
		eq(innHops[i] == true, not p.walk, p.name .. ": a hop in when its leg in is scripted")
	end
	eq(innHops[last + 1], true, "to on the maru: stepped onto, as the stand")
	local out, outHops = JeongjaRoute.path(route, SG, cushion, door)
	assert(out and outHops, "a way out")
	eq(#out, last + 1, "every route point back, then to")
	eq(out[#out].x, door.x, "ends at to")
	for i, p in route do
		local k = last + 1 - i
		near(out[k].x, p.x, p.name .. " back")
		-- the leg back into route[i] is the leg in out of it, so route[i + 1]'s (the stand's own from to)
		local scripted = not route[math.min(i + 1, last)].walk
		eq(outHops[k] == true, scripted, p.name .. ": a hop back when its leg back is scripted")
	end
	eq(outHops[last + 1], nil, "to off the plinth: walked from the navmesh")
	eq(outHops[last + 1 - (first - 1)], true, "the pool landing back: stepped onto from the first stone")
	eq(outHops[last + 1 - (first - 2)], nil, "the garden walk back: walked from the pool landing")
	-- from the garden walk the way in starts at its nearest navmesh point, not back at the door
	local walk = route[first - 2]
	local mid, midHops = JeongjaRoute.path(route, SG, { x = walk.x, y = walk.y + 0.3, z = SG.Z }, cushion)
	assert(mid and midHops, "a way in from the garden walk")
	eq(#mid, last - (first - 2) + 2, "from the garden walk on")
	near(mid[1].x, walk.x, "its nearest point first")
	eq(midHops[1], nil, "its nearest point walked")
	eq(midHops[3], true, "the first stone stepped onto")
	eq(JeongjaRoute.path(route, SG, door, { x = route[first - 1].x, y = route[first - 1].y, z = SG.Z }), nil,
		"off the plinth both ways: pathfinding")
	eq(JeongjaRoute.path(route, SG, cushion, { x = pv.c[1], y = pv.c[2], z = SG.Z + pv.maru_z }), nil,
		"on the plinth both ways: pathfinding")
end)

test("the route is read-only", function()
	assert(not pcall(function()
		(route :: any)[1] = nil
	end), "the list is frozen")
	assert(not pcall(function()
		(route[1] :: any).x = 0
	end), "a point is frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " JeongjaRoute test(s) failed: " .. table.concat(failed, "; "))
end
