-- Offline tests for the drone light show (brief 34): the pure DroneShow (studio/sky/client/DroneShow.luau) on the real
-- DroneConfig (studio/sky/client/DroneConfig.luau): the shapes' point counts and colours, every drone inside its
-- swarm's stated box, the wordmark's glyphs inside their cells, the same points on every run, the timeline's order
-- and length, and the event nights' schedule.
-- The schedule's cycle is the tests' own (NightCount's shape, not Kit's values). Run from the repo root:
--     luau studio/sky/tests/drones.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local DroneShow = require("../client/DroneShow")
local DroneConfig = require("../client/DroneConfig")
local SkyNames = require("../client/SkyNames")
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

test("each shape is Count points, about 300 a swarm", function()
	eq(DroneConfig.Count <= 300, true, "Count at most 300")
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
	local halfH = DroneConfig.Height / 2
	eq(south.x, -20, "south x")
	eq(south.y, -720, "south y")
	eq(south.z - halfH, 300, "south box bottom")
	eq(south.z + halfH, 500, "south box top")
	eq(north.x, 170, "north x")
	eq(north.y, 900, "north y")
	eq(north.z - halfH >= 400, true, "north box at z 400 or higher")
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

test("the timeline: rise, each shape held, moves between, sink; about 90 s", function()
	local C = DroneConfig
	local n = #C.Sequence
	local holds = 0
	for _, name in C.Sequence do
		holds += if name == S.Stars then C.StarHold else C.Hold
	end
	near(timeline.length, holds + (n + 1) * C.Move, "length")
	eq(timeline.length >= 80 and timeline.length <= 100, true, "about 90 s")
	-- the rise: the stars, Rise below and dark, then up and lit
	local from, to, alpha, drop, lit = DroneShow.at(timeline, 0)
	eq(from, 1, "rise from")
	eq(to, 1, "rise to")
	eq(alpha, 0, "rise alpha")
	near(drop, C.Rise, "rise drop at 0")
	near(lit, 0, "dark at 0")
	from, to, alpha, drop, lit = DroneShow.at(timeline, C.Move + C.StarHold / 2)
	eq(from == 1 and to == 1, true, "the stars held")
	near(drop, 0, "held at height")
	near(lit, 1, "lit")
	-- halfway into the first move: from the stars to the moon
	from, to, alpha = DroneShow.at(timeline, C.Move + C.StarHold + C.Move / 2)
	eq(from, 1, "move from the stars")
	eq(to, 2, "move to the moon")
	near(alpha, 0.5, "halfway")
	-- the moon held
	from, to = DroneShow.at(timeline, 2 * C.Move + C.StarHold + C.Hold / 2)
	eq(C.Sequence[from], S.Moon, "the moon held")
	eq(to, from, "held")
	-- the end: sunk and dark
	from, to, alpha, drop, lit = DroneShow.at(timeline, timeline.length)
	eq(from, n, "ends on the last shape")
	near(drop, C.Rise, "sunk")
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
