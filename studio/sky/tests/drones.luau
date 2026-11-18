-- Offline tests for the drone light show (brief 34): the pure DroneShow (studio/sky/client/DroneShow.luau) and
-- DroneFlight (studio/sky/client/DroneFlight.luau) on the real DroneConfig (studio/sky/client/DroneConfig.luau): the
-- shapes' point counts, sizes and colours, every drone inside its swarm's stated box, the wordmark's glyphs inside
-- their cells, the wordmark inside the box with its Hangul taller than the Latin cap height, denser along its strokes
-- than the Latin and with open sky between its strokes, the same points on every run, the timeline's order and length, the event nights' schedule, and each
-- drone's flight (no snap, a move inside Move, an overshoot that settles, arrival at its place) and drift (a small
-- share of the gap between drones, gusts that sweep across, a twinkle only in a gust), and each swarm's whole flight
-- clear of the skyline's towers and the air-taxi routes (studio/context/ContextPlan.luau, the context plan's export).
-- The schedule's cycle is the tests' own (NightCount's shape, not Kit's values). Run from the repo root:
--     luau studio/sky/tests/drones.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The frame-by-frame
-- tests (no snap, the drift's crispness, the flight's clearance) check a sample of drones, gust times or frames.
local DroneShow = require("../client/DroneShow")
local DroneFlight = require("../client/DroneFlight")
local DroneConfig = require("../client/DroneConfig")
local SkyNames = require("../client/SkyNames")
local ContextPlan = require("../../context/ContextPlan")
local S = SkyNames.Shape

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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local shapes = DroneShow.shapes(DroneConfig)
local timeline = DroneShow.timeline(DroneConfig)

test("each shape is Count points, 600 a swarm", function()
	eq(DroneConfig.Count, 600, "Count")
	eq(#shapes, #DroneConfig.Sequence, "a point list per shape in the sequence")
	for i, points in shapes do
		eq(#points, DroneConfig.Count, DroneConfig.Sequence[i] .. "'s points")
	end
end)

test("the sequence: stars, moon, wordmark, grill table, heart, stars", function()
	local want = { S.Stars, S.Moon, S.Wordmark, S.Grill, S.Heart, S.Stars }
	eq(#DroneConfig.Sequence, #want, "length")
	for i, name in want do
		eq(DroneConfig.Sequence[i], name, "shape " .. i)
	end
end)

test("the moon and the embers are warm, the rest cool", function()
	local function warmCount(name: string): number
		local n = 0
		for _, p in DroneShow.shape(DroneConfig, name) do
			if p.warm then
				n += 1
			end
		end
		return n
	end
	eq(warmCount(S.Moon), DroneConfig.Count, "the moon all warm")
	local embers = warmCount(S.Grill)
	eq(embers > 0 and embers < DroneConfig.Count, true, "the grill's embers warm, its table and wisps cool")
	eq(warmCount(S.Stars), 0, "the stars cool")
	eq(warmCount(S.Wordmark), 0, "the wordmark cool")
	eq(warmCount(S.Heart), 0, "the heart cool")
end)

test("the same points on every run (every client)", function()
	for _, name in { S.Stars, S.Moon, S.Wordmark, S.Grill, S.Heart } do
		local a, b = DroneShow.shape(DroneConfig, name), DroneShow.shape(DroneConfig, name)
		for i = 1, #a do
			eq(a[i].u == b[i].u and a[i].v == b[i].v and a[i].w == b[i].w, true, name .. " point " .. i)
		end
	end
end)

test("every drone inside its swarm's box, rise and sink included", function()
	local halfW, halfH = DroneConfig.Width / 2, DroneConfig.Height / 2
	for name, swarm in DroneConfig.Swarms do
		for i, points in shapes do
			for k, p in points do
				for _, drop in { 0, DroneConfig.Rise } do
					local x, y, z = DroneShow.place(swarm, p, drop)
					local where = name .. " " .. DroneConfig.Sequence[i] .. " " .. k
					eq(math.abs(x - swarm.x) <= halfW + 1e-6, true, where .. " x")
					eq(math.abs(y - swarm.y) <= DroneConfig.Depth + 1e-6, true, where .. " y")
					eq(z <= swarm.z + halfH + 1e-6, true, where .. " z top")
					eq(z >= swarm.z - halfH - drop - 1e-6, true, where .. " z bottom")
				end
			end
		end
	end
end)

test("the swarms where the design puts them", function()
	local south, north = DroneConfig.Swarms.South, DroneConfig.Swarms.North
	eq(south.x, -70, "south x")
	eq(south.y, -920, "south y")
	eq(south.z, 400, "south centre z")
	eq(north.x, 170, "north x")
	eq(north.y, 900, "north y")
	eq(north.z, 800, "north centre z")
	-- the viewers face each swarm from the tower: the south's toward the north, the north's toward the south
	eq(south.toward, 1, "south faces north")
	eq(north.toward, -1, "north faces south")
end)

test("the wordmark reads left to right for each swarm's viewers", function()
	local word = DroneShow.shape(DroneConfig, S.Wordmark)
	local first, last = word[1], word[#word]
	eq(first.u < last.u, true, "sorted across")
	-- a viewer facing the south swarm looks south: their right is plan west (-x)
	local fx = DroneShow.place(DroneConfig.Swarms.South, first, 0)
	local lx = DroneShow.place(DroneConfig.Swarms.South, last, 0)
	eq(fx > lx, true, "south: the word's start east of its end")
	fx = DroneShow.place(DroneConfig.Swarms.North, first, 0)
	lx = DroneShow.place(DroneConfig.Swarms.North, last, 0)
	eq(fx < lx, true, "north: the word's start west of its end")
end)

test("the wordmark is 달빛 MOONLIGHT: two Hangul glyphs, a space, nine letters, each inside its cell", function()
	local glyphs = DroneConfig.Wordmark.glyphs
	local hangul, letters = 2, #"MOONLIGHT"
	eq(#glyphs, hangul + 1 + letters, "glyphs")
	eq(#glyphs[hangul + 1].strokes, 0, "the space draws nothing")
	eq(glyphs[hangul + 4], glyphs[hangul + 3], "both O's one glyph") -- after the space and the M
	for g, glyph in glyphs do
		for s, stroke in glyph.strokes do
			eq(#stroke >= 2, true, "glyph " .. g .. " stroke " .. s .. " a line")
			for k, p in stroke do
				local where = "glyph " .. g .. " stroke " .. s .. " point " .. k
				eq(p[1] >= 0 and p[1] <= glyph.advance, true, where .. " u inside the advance")
				eq(p[2] >= 0 and p[2] <= 1, true, where .. " v inside the cell")
			end
		end
	end
end)

test("the timeline: rise, each shape held, moves of Move between, sink", function()
	local C = DroneConfig
	local n = #C.Sequence
	local holds = 0
	for _, name in C.Sequence do
		holds += if name == S.Stars then C.StarHold else C.Hold
	end
	eq(C.Move, 6, "a move takes 6 s")
	near(timeline.length, holds + (n + 1) * C.Move, "length")
	-- the rise: the stars, from Rise below to height, dark then lit
	local from, to, f, dropFrom, dropTo, lit = DroneShow.at(timeline, 0)
	eq(from, 1, "rise from")
	eq(to, 1, "rise to")
	eq(f, 0, "rise starts")
	near(dropFrom, C.Rise, "rise from Rise below")
	near(dropTo, 0, "rise to height")
	near(lit, 0, "dark at 0")
	from, to, f, dropFrom, dropTo, lit = DroneShow.at(timeline, C.Move + C.StarHold / 2)
	eq(from == 1 and to == 1, true, "the stars held")
	near(dropFrom, 0, "held at height")
	near(dropTo, 0, "held at height, to")
	near(lit, 1, "lit")
	-- halfway into the first move: from the stars to the moon
	from, to, f = DroneShow.at(timeline, C.Move + C.StarHold + C.Move / 2)
	eq(from, 1, "move from the stars")
	eq(to, 2, "move to the moon")
	near(f, 0.5, "halfway")
	-- the moon held
	from, to = DroneShow.at(timeline, 2 * C.Move + C.StarHold + C.Hold / 2)
	eq(C.Sequence[from], S.Moon, "the moon held")
	eq(to, from, "held")
	-- the end: sinking done and dark
	from, to, f, dropFrom, dropTo, lit = DroneShow.at(timeline, timeline.length)
	eq(from, n, "ends on the last shape")
	near(f, 1, "the sink done")
	near(dropTo, C.Rise, "sunk")
	near(lit, 0, "dark at the end")
end)

test("the schedule: the show's middle at the night's middle", function()
	local period, dusk, dawn = 100, 30, 70
	near(DroneShow.slot(period, dusk, dawn, 10), 45, "middle 50, starts 45")
	-- a night across the cycle's end: dusk 80, dawn 20, its middle at 0
	near(DroneShow.slot(period, 80, 20, 10), 95, "wraps")
end)

test("an event night's show starts once, in its window", function()
	local period, slot, length = 100, 45, 10
	local event = { number = 3, event = true, dark = true }
	eq(DroneShow.due(event, 45, nil, slot, length, period), true, "at the slot")
	eq(DroneShow.due(event, 54, nil, slot, length, period), true, "inside the window")
	eq(DroneShow.due(event, 55, nil, slot, length, period), false, "past the window")
	eq(DroneShow.due(event, 44, nil, slot, length, period), false, "before it")
	eq(DroneShow.due(event, 45, 3, slot, length, period), false, "this night already shown")
	eq(DroneShow.due(event, 45, 0, slot, length, period), true, "a past night shown")
	eq(DroneShow.due({ number = 2, event = false, dark = true }, 45, nil, slot, length, period), false, "not an event")
	eq(DroneShow.due({ number = 3, event = true, dark = false }, 45, nil, slot, length, period), false, "by day")
	eq(DroneShow.due(event, 2, nil, 95, length, period), true, "a window across the cycle's end")
end)

test("live while DronesStart <= now < DronesEnd", function()
	eq(DroneShow.live(10, 10, 20), true, "at the start")
	eq(DroneShow.live(19.9, 10, 20), true, "before the end")
	eq(DroneShow.live(20, 10, 20), false, "at the end")
	eq(DroneShow.live(9, 10, 20), false, "before the start")
	eq(DroneShow.live(15, nil, 20), false, "no start")
	eq(DroneShow.live(15, 10, nil), false, "no end")
end)

test("a stop ends the live show now: DronesEnd to now, nothing when none is live", function()
	eq(DroneShow.cut(15, 10, 20), 15, "live: ends now")
	eq(DroneShow.live(15, 10, DroneShow.cut(15, 10, 20)), false, "no longer live")
	eq(DroneShow.cut(20, 10, 20), nil, "already over")
	eq(DroneShow.cut(9, 10, 20), nil, "not started")
	eq(DroneShow.cut(15, nil, 20), nil, "no show")
end)

test("the request's two values differ: On starts, Off stops", function()
	eq(type(DroneConfig.On), "string", "On")
	eq(type(DroneConfig.Off), "string", "Off")
	eq(DroneConfig.On ~= DroneConfig.Off, true, "they differ")
end)

test("the show's own SkySync attributes and command are named", function()
	eq(type(DroneConfig.Attributes[SkyNames.Attr.DronesStart]), "string", "DronesStart")
	eq(type(DroneConfig.Attributes[SkyNames.Attr.DronesEnd]), "string", "DronesEnd")
	eq(SkyNames.Command.drones, SkyNames.Request.Drones, "/drones makes the Drones request")
	eq(DroneConfig.Commands.drones, "/drones", "the alias")
end)

-- each drone's flight and drift (DroneFlight)
local drones = DroneFlight.drones(DroneConfig)
local gusts = DroneFlight.gusts(DroneConfig, timeline.length)
local Flight, Wind = DroneConfig.Flight, DroneConfig.Wind
local FRAME = 1 / 60 -- seconds: one frame at 60 a second

local function dist(au: number, av: number, aw: number, bu: number, bv: number, bw: number): number
	return math.sqrt((au - bu) ^ 2 + (av - bv) ^ 2 + (aw - bw) ^ 2)
end

-- each drone's nearest neighbour in a shape, and the median of those gaps
local function neighbours(points: { DroneShow.Point }): ({ number }, { number }, number)
	local nearest, gap, sorted = {}, {}, {}
	for i, p in points do
		local best, at = math.huge, i
		for j, q in points do
			local d = dist(p.u, p.v, p.w, q.u, q.v, q.w)
			if j ~= i and d < best then
				best, at = d, j
			end
		end
		nearest[i], gap[i] = at, best
		table.insert(sorted, best)
	end
	table.sort(sorted)
	return nearest, gap, sorted[#sorted // 2 + 1]
end

-- the most the wind moves a drone: its wobble on each axis, the breeze and a gust's push across and up
local WOBBLE = Wind.wobble * math.sqrt(3)
local DRIFT = WOBBLE + (Wind.breeze + Wind.gust) * math.sqrt(1 + Wind.lift ^ 2)

-- the moves between two shapes: the steps whose shapes differ
local moves = {}
for _, step in timeline.steps do
	if step.from ~= step.to then
		table.insert(moves, step)
	end
end

test("every shape stands Scale (4) times as wide and tall as the base box", function()
	eq(DroneConfig.Scale, 4, "Scale")
	local base = table.clone(DroneConfig)
	base.Width = DroneConfig.Width / DroneConfig.Scale
	base.Height = DroneConfig.Height / DroneConfig.Scale
	local function extent(points: { DroneShow.Point }): (number, number)
		local lowU, highU, lowV, highV = math.huge, -math.huge, math.huge, -math.huge
		for _, p in points do
			lowU, highU = math.min(lowU, p.u), math.max(highU, p.u)
			lowV, highV = math.min(lowV, p.v), math.max(highV, p.v)
		end
		return highU - lowU, highV - lowV
	end
	for _, name in { S.Stars, S.Moon, S.Wordmark, S.Grill, S.Heart } do
		local w, h = extent(DroneShow.shape(DroneConfig, name))
		local w0, h0 = extent(DroneShow.shape(base, name))
		near(w / w0, DroneConfig.Scale, name .. " across")
		near(h / h0, DroneConfig.Scale, name .. " tall")
	end
end)

test("each drone's light is 8 studs with a glow wider than it", function()
	eq(DroneConfig.Size, 8, "Size")
	eq(DroneConfig.Glow.size > 1, true, "the glow wider than the sphere")
	eq(DroneConfig.Glow.alpha > 0 and DroneConfig.Glow.alpha + Wind.twinkle <= 1, true, "the glow's alpha in range")
end)

test("the same drones and gusts on every run (every client)", function()
	local again, gustsAgain = DroneFlight.drones(DroneConfig), DroneFlight.gusts(DroneConfig, timeline.length)
	eq(#drones, DroneConfig.Count, "a drone for each place")
	for k, d in drones do
		local e = again[k]
		eq(d.delay == e.delay and d.bow == e.bow and d.glint == e.glint, true, "drone " .. k)
		for axis = 1, 3 do
			eq(d.rate[axis] == e.rate[axis] and d.phase[axis] == e.phase[axis], true, "drone " .. k .. " wobble")
		end
	end
	for i, g in gusts do
		eq(g.start == gustsAgain[i].start and g.dir == gustsAgain[i].dir, true, "gust " .. i)
	end
end)

test("a move takes Move from the first take-off to the last arrival", function()
	local low, high = math.huge, -math.huge
	for _, d in drones do
		low, high = math.min(low, d.delay), math.max(high, d.delay)
	end
	eq(low, 0, "the first takes off at the move's start")
	eq(high, Flight.spread, "the last takes off at spread")
	local tiny = FRAME / DroneConfig.Move
	local leftAtOnce, landedLate = false, false
	for _, d in drones do
		local q0 = DroneFlight.progress(DroneConfig, d, 0)
		local q1, p1 = DroneFlight.progress(DroneConfig, d, 1)
		eq(q0, 0, "nobody has left at the start")
		eq(q1 == 1 and p1 == 1, true, "everybody landed at the end")
		leftAtOnce = leftAtOnce or DroneFlight.progress(DroneConfig, d, tiny) > 0
		landedLate = landedLate or DroneFlight.progress(DroneConfig, d, 1 - tiny) < 1
	end
	eq(leftAtOnce, true, "one takes off in the move's first frame")
	eq(landedLate, true, "one still flying in its last frame")
end)

test("a drone eases out, passes its place a little and brakes back", function()
	near(DroneFlight.ease(DroneConfig, 0), 0, "starts at 0")
	eq(DroneFlight.ease(DroneConfig, 1), 1, "ends at 1")
	local most, last = 0, 0
	for i = 1, 999 do
		local e = DroneFlight.ease(DroneConfig, i / 1000)
		most = math.max(most, e)
		if i / 1000 < 1 - Flight.settle then
			eq(e >= last, true, "flies forward until it brakes")
		end
		last = e
	end
	eq(most > 1, true, "an overshoot")
	eq(most <= 1 + Flight.overshoot + 1e-9, true, "a small one")
	eq(Flight.overshoot <= 0.05, true, "overshoot a small share of the travel")
end)

-- the no-snap test walks every this-many-th drone frame by frame, a sample of the swarm
local NO_SNAP_EVERY = 5

test("no snap: a sample of drones starts a move at its last place and moves a little a frame", function()
	local tiny = FRAME / DroneConfig.Move
	for _, step in moves do
		local a, b = shapes[step.from], shapes[step.to]
		for k, d in drones do
			if k % NO_SNAP_EVERY ~= 0 then
				continue
			end
			local u, v, w = DroneFlight.travel(DroneConfig, d, 0, a[k], b[k], 0, 0)
			near(dist(u, v, w, a[k].u, a[k].v, a[k].w), 0, "drone " .. k .. " at its last place")
			local travel = dist(a[k].u, a[k].v, a[k].w, b[k].u, b[k].v, b[k].w)
			if travel > DRIFT then
				eq(dist(u, v, w, b[k].u, b[k].v, b[k].w) > DRIFT, true, "drone " .. k .. " not at its target")
			end
			-- frame by frame through the move, never more than a small share of its travel at once
			local lu, lv, lw = u, v, w
			for f = tiny, 1, tiny do
				local nu, nv, nw = DroneFlight.travel(DroneConfig, d, f, a[k], b[k], 0, 0)
				eq(dist(nu, nv, nw, lu, lv, lw) <= travel * 0.02 + 1e-9, true, "drone " .. k .. " jumps")
				lu, lv, lw = nu, nv, nw
			end
		end
	end
end)

test("after a move every drone is at its place, within the drift", function()
	for _, step in moves do
		local a, b = shapes[step.from], shapes[step.to]
		local t = step.start + step.seconds
		for k, d in drones do
			local u, v, w = DroneFlight.travel(DroneConfig, d, 1, a[k], b[k], 0, 0)
			near(dist(u, v, w, b[k].u, b[k].v, b[k].w), 0, "drone " .. k .. " on its place")
			local du, dv, dw = DroneFlight.drift(DroneConfig, d, gusts, t, u)
			eq(dist(u + du, v + dv, w + dw, b[k].u, b[k].v, b[k].w) <= DRIFT + 1e-9, true, "drone " .. k .. " drifts")
		end
	end
	-- the rise lands at height and the sink at Rise below
	local first, last = timeline.steps[1], timeline.steps[#timeline.steps]
	for k, d in drones do
		local _, v = DroneFlight.travel(DroneConfig, d, 1, shapes[1][k], shapes[1][k], first.dropFrom, first.dropTo)
		near(v, shapes[1][k].v, "risen " .. k)
		_, v = DroneFlight.travel(DroneConfig, d, 1, shapes[1][k], shapes[1][k], last.dropFrom, last.dropTo)
		near(v, shapes[1][k].v - DroneConfig.Rise, "sunk " .. k)
	end
end)

test("drift is a small share of the gap between drones: the shape stays crisp", function()
	for i, points in shapes do
		local nearest, gap, median = neighbours(points)
		local name = DroneConfig.Sequence[i]
		eq(WOBBLE <= 0.4 * median, true, name .. ": each drone's own wobble under 0.4 of the gap")
		-- the breeze moves every drone together and a gust's wave neighbours nearly together
		for t = 0, timeline.length, 1 do
			for k, p in points do
				local push = Wind.gust * math.sqrt(1 + Wind.lift ^ 2)
				local q = points[nearest[k]]
				local apart = math.abs(
					DroneFlight.gust(DroneConfig, gusts, t, p.u) - DroneFlight.gust(DroneConfig, gusts, t, q.u)
				) * push
				eq(apart <= 0.05 * gap[k] + 1e-9, true, name .. " drone " .. k .. " pulled apart at " .. t)
			end
		end
	end
	eq(Wind.jitter + Wind.cross + Wind.seconds < Wind.every, true, "a gust is over before the next one blows")
end)

test("a gust sweeps across the shape as a wave", function()
	local half = DroneConfig.Width / 2
	local blew = 0
	for _, g in gusts do
		local upwind, downwind = -g.dir * half, g.dir * half
		local peak = g.start + Wind.seconds / 2
		if peak < timeline.length then
			blew += 1
			near(DroneFlight.gust(DroneConfig, gusts, peak, upwind), g.dir, "full at the upwind edge first")
			eq(DroneFlight.gust(DroneConfig, gusts, peak, downwind), 0, "not yet at the far edge")
			near(DroneFlight.gust(DroneConfig, gusts, peak + Wind.cross, downwind), g.dir, "full at the far edge later")
			eq(DroneFlight.gust(DroneConfig, gusts, peak + Wind.cross, upwind), 0, "passed the upwind edge")
		end
	end
	eq(blew >= 2, true, "gusts during a show")
end)

test("the twinkle rises only in a gust", function()
	local rose = false
	for t = 0, timeline.length, 0.1 do
		for u = -DroneConfig.Width / 2, DroneConfig.Width / 2, DroneConfig.Width / 16 do
			local level = DroneFlight.gust(DroneConfig, gusts, t, u)
			for k = 1, #drones, 37 do
				local twinkle = DroneFlight.twinkle(DroneConfig, drones[k], t, level)
				if level == 0 then
					eq(twinkle, 0, "steady without a gust")
				end
				eq(twinkle >= 0 and twinkle <= Wind.twinkle, true, "faint")
				rose = rose or twinkle > 0
			end
		end
	end
	eq(rose, true, "a twinkle in a gust")
end)

-- the wordmark laid out in studs as DroneShow lays it (each glyph at its style's scale about the Latin's middle, the
-- line fit to Width and centred), each style's stroke length, and the drones' spacing along each style's strokes
type Segment = { a: { number }, b: { number }, style: DroneConfig.Style }
local function wordmarkLayout(): ({ { Segment } }, number, { [DroneConfig.Style]: number }, number)
	local W = DroneConfig.Wordmark
	local cursor = 0
	for i, g in W.glyphs do
		cursor += (g.advance + (if i < #W.glyphs then W.gap else 0)) * g.style.scale
	end
	local fit = DroneConfig.Width / cursor
	local strokes, length, at, weighted = {}, {}, 0, 0
	for i, g in W.glyphs do
		local s = g.style.scale
		for _, stroke in g.strokes do
			local segments: { Segment } = {}
			for k = 2, #stroke do
				local a = { (at + stroke[k - 1][1] * s - cursor / 2) * fit, (stroke[k - 1][2] - 0.5) * s * fit }
				local b = { (at + stroke[k][1] * s - cursor / 2) * fit, (stroke[k][2] - 0.5) * s * fit }
				local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
				length[g.style] = (length[g.style] or 0) + len
				weighted += len * g.style.weight
				table.insert(segments, { a = a, b = b, style = g.style })
			end
			table.insert(strokes, segments)
		end
		at += (g.advance + (if i < #W.glyphs then W.gap else 0)) * s
	end
	return strokes, fit, length, weighted / DroneConfig.Count
end

-- the least distance between two segments in the plane (0 where they touch or cross)
local function segmentGap(p: Segment, q: Segment): number
	local function toSegment(x: { number }, s: Segment): number
		local du, dv = s.b[1] - s.a[1], s.b[2] - s.a[2]
		local f = math.clamp(((x[1] - s.a[1]) * du + (x[2] - s.a[2]) * dv) / (du * du + dv * dv), 0, 1)
		return math.sqrt((x[1] - s.a[1] - du * f) ^ 2 + (x[2] - s.a[2] - dv * f) ^ 2)
	end
	local function side(o: { number }, x: { number }, y: { number }): number
		return (x[1] - o[1]) * (y[2] - o[2]) - (x[2] - o[2]) * (y[1] - o[1])
	end
	local crosses = side(p.a, p.b, q.a) * side(p.a, p.b, q.b) < 0 and side(q.a, q.b, p.a) * side(q.a, q.b, p.b) < 0
	if crosses then
		return 0
	end
	return math.min(toSegment(p.a, q), toSegment(p.b, q), toSegment(q.a, p), toSegment(q.b, p))
end

-- the design's floor for the Hangul's height in Latin cap heights, so 달빛 reads as clearly as MOONLIGHT: the tests' own
-- guard, apart from DroneConfig's scale, so a smaller Hangul fails here rather than passing by its own value
local HANGUL_RATIO = 1.3
-- the drones along a Hangul stroke at most this share of the gap to the nearest other stroke apart (two drone
-- spacings of open sky between strokes at the least)
local SPACING_SHARE = 0.5
-- studs where two segments touch (a joint) rather than stand apart
local TOUCH = 1e-6
-- the Latin's drones at most this many sphere widths apart, so MOONLIGHT reads about as it did with spheres touching
local LATIN_LOOSEST = 9 / 8

local strokes, fit, length, wordStep = wordmarkLayout()
local Hangul, Latin = DroneConfig.Wordmark.hangul, DroneConfig.Wordmark.latin
local hangulSpacing, latinSpacing = wordStep / Hangul.weight, wordStep / Latin.weight

test("the wordmark fits the box: Width across, its tallest glyphs inside Height", function()
	local lowU, highU, lowV, highV = math.huge, -math.huge, math.huge, -math.huge
	for _, p in DroneShow.shape(DroneConfig, S.Wordmark) do
		lowU, highU = math.min(lowU, p.u), math.max(highU, p.u)
		lowV, highV = math.min(lowV, p.v), math.max(highV, p.v)
	end
	eq(lowU >= -DroneConfig.Width / 2 - 1e-6 and highU <= DroneConfig.Width / 2 + 1e-6, true, "inside Width")
	eq(lowV >= -DroneConfig.Height / 2 and highV <= DroneConfig.Height / 2, true, "inside Height")
	near(highV - lowV, Hangul.scale * fit, "the word as tall as its Hangul")
end)

test("the Hangul stands taller than the Latin cap height", function()
	eq(Latin.scale, 1, "the Latin sets the cap height")
	eq(Hangul.scale >= HANGUL_RATIO, true, "the Hangul's scale")
	local glyphs = DroneConfig.Wordmark.glyphs
	for g = 1, 2 do
		eq(glyphs[g].style, Hangul, "glyph " .. g .. " Hangul")
	end
	for g = 3, #glyphs do
		eq(glyphs[g].style, Latin, "glyph " .. g .. " Latin")
	end
	-- measured on the laid-out strokes: the Hangul's height against the Latin's
	local tall: { [DroneConfig.Style]: { number } } = {}
	for _, segments in strokes do
		for _, seg in segments do
			local span = tall[seg.style] or { math.huge, -math.huge }
			span[1] = math.min(span[1], seg.a[2], seg.b[2])
			span[2] = math.max(span[2], seg.a[2], seg.b[2])
			tall[seg.style] = span
		end
	end
	local ratio = (tall[Hangul][2] - tall[Hangul][1]) / (tall[Latin][2] - tall[Latin][1])
	eq(ratio >= HANGUL_RATIO - 1e-9, true, string.format("Hangul %.2f of the Latin's height", ratio))
end)

test("the Hangul's strokes are lines of drones, denser than the Latin's, with open sky between them", function()
	-- the least gap between two Hangul strokes, or two parts of one stroke that do not meet (ㄹ's bars), that do not
	-- touch
	local least = math.huge
	local hangulSegments: { { seg: Segment, stroke: number, index: number } } = {}
	for s, segments in strokes do
		for k, seg in segments do
			if seg.style == Hangul then
				table.insert(hangulSegments, { seg = seg, stroke = s, index = k })
			end
		end
	end
	for i, p in hangulSegments do
		for j = i + 1, #hangulSegments do
			local q = hangulSegments[j]
			if p.stroke ~= q.stroke or math.abs(p.index - q.index) >= 2 then
				local d = segmentGap(p.seg, q.seg)
				if d > TOUCH then
					least = math.min(least, d)
				end
			end
		end
	end
	eq(least >= 2 * DroneConfig.Size, true, string.format("the strokes %.1f studs apart at the least", least))
	eq(
		hangulSpacing <= SPACING_SHARE * least,
		true,
		string.format("Hangul drones %.2f studs apart, gap %.1f", hangulSpacing, least)
	)
	eq(hangulSpacing < DroneConfig.Size, true, "the Hangul's spheres overlap along a stroke")
	eq(hangulSpacing < latinSpacing, true, "the Hangul denser than the Latin")
	eq(
		latinSpacing <= LATIN_LOOSEST * DroneConfig.Size,
		true,
		string.format("Latin drones %.2f studs apart", latinSpacing)
	)
	eq(WOBBLE <= 0.4 * hangulSpacing, true, "each drone's own wobble under 0.4 of the Hangul's spacing")
	print(
		string.format(
			"      Hangul strokes %.1f studs apart at the least (%.1f spacings), wobble %.2f of a spacing",
			least,
			least / hangulSpacing,
			WOBBLE / hangulSpacing
		)
	)
end)

test("the sampler gives the Hangul its weighted share of the drones", function()
	local word = DroneShow.shape(DroneConfig, S.Wordmark)
	-- the Hangul ends left of the space's middle
	local W = DroneConfig.Wordmark
	local at, cursor = 0, 0
	for i, g in W.glyphs do
		cursor += (g.advance + (if i < #W.glyphs then W.gap else 0)) * g.style.scale
	end
	for g = 1, 2 do
		at += (W.glyphs[g].advance + W.gap) * Hangul.scale
	end
	local split = (at + W.glyphs[3].advance / 2 - cursor / 2) * fit
	local hangul = {}
	for _, p in word do
		if p.u < split then
			table.insert(hangul, p)
		end
	end
	local want = length[Hangul] / hangulSpacing
	eq(math.abs(#hangul - want) <= 1, true, string.format("%d Hangul drones, %.1f wanted", #hangul, want))
	local _, _, median = neighbours(hangul)
	eq(math.abs(median - hangulSpacing) <= 0.05 * hangulSpacing, true, "the Hangul's drones at its spacing")
	print(
		string.format(
			"      wordmark: Latin cap %.0f studs, drones %.2f apart (%d); Hangul %.0f tall, drones %.2f apart (%d)",
			fit,
			latinSpacing,
			#word - #hangul,
			Hangul.scale * fit,
			hangulSpacing,
			#hangul
		)
	)
end)

-- studs: the least open sky kept between a swarm's flight (its drift included) and a tower or an air taxi, so the
-- shapes read against the sky with a gap round them and no taxi flies through a drone
local CLEAR = 40
-- the flight's extent is read every this many frames, a sample: the clearance is tens of studs wide
local SAMPLE_FRAMES = 6

-- the gap between two boxes, each its low and high corners: 0 where they meet
local function apart(lo: { number }, hi: { number }, lo2: { number }, hi2: { number }): number
	local sum = 0
	for axis = 1, 3 do
		sum += math.max(lo2[axis] - hi[axis], lo[axis] - hi2[axis], 0) ^ 2
	end
	return math.sqrt(sum)
end

test("each swarm's whole flight stays clear of the towers and the air-taxi routes", function()
	-- the farthest any drone gets from its swarm's centre over the show, frame by frame, its drift added
	local lowU, highU, lowV, highV, farW = math.huge, -math.huge, math.huge, -math.huge, 0
	for _, step in timeline.steps do
		local a, b = shapes[step.from], shapes[step.to]
		for f = 0, 1, SAMPLE_FRAMES * FRAME / step.seconds do
			for k, d in drones do
				local u, v, w = DroneFlight.travel(DroneConfig, d, f, a[k], b[k], step.dropFrom, step.dropTo)
				lowU, highU = math.min(lowU, u), math.max(highU, u)
				lowV, highV = math.min(lowV, v), math.max(highV, v)
				farW = math.max(farW, math.abs(w))
			end
		end
	end
	local across = math.max(-lowU, highU) + DRIFT
	local deep = farW + DRIFT
	-- a craft about its route point: its length either way level (it turns), its body and bob up and down
	local T = ContextPlan.TAXI
	local reach, rise = T.length / 2, T.dia / 2 + T.bob
	for name, swarm in DroneConfig.Swarms do
		local lo = { swarm.x - across, swarm.y - deep, swarm.z + lowV - DRIFT }
		local hi = { swarm.x + across, swarm.y + deep, swarm.z + highV + DRIFT }
		for _, tower in ContextPlan.TOWERS do
			local half = { tower.s[1] / 2, tower.s[2] / 2 }
			local gap = apart(
				lo,
				hi,
				{ tower.c[1] - half[1], tower.c[2] - half[2], ContextPlan.GROUND_Z },
				{ tower.c[1] + half[1], tower.c[2] + half[2], tower.top }
			)
			eq(gap >= CLEAR, true, string.format("%s swarm %.0f studs from tower %s", name, gap, tower.name))
		end
		for _, route in ContextPlan.ROUTES do
			local pts = route.pts
			for i, p in pts do
				local q = pts[i % #pts + 1]
				for f = 0, 1, 0.01 do
					local x, y = p[1] + (q[1] - p[1]) * f, p[2] + (q[2] - p[2]) * f
					local z = p[3] + (q[3] - p[3]) * f
					local gap = apart(lo, hi, { x - reach, y - reach, z - rise }, { x + reach, y + reach, z + rise })
					eq(
						gap >= CLEAR,
						true,
						string.format("%s swarm %.0f studs from the %s route", name, gap, route.name)
					)
				end
			end
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
