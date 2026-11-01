--!strict
-- The drone light show's rules (brief 34, docs/detail-notes/b5-features-design.md section 1): pure Luau, no Roblox API,
-- the values passed in (a DroneConfig), so the server (ServerScriptService.DalbitSky.SkyDrones), the client
-- (ReplicatedStorage.DalbitSky.Drones) and the offline tests (studio/sky/tests/drones.luau) share one rule. Every
-- result is deterministic, so every client shows the same swarm from the server's clock.
-- Shapes are points in studs about a swarm's centre: u across (the viewers' right), v up, w toward the viewers.
--   DroneShow.shape(config, name)   -- a shape (SkyNames.Shape) as config.Count points, sorted by u then v then w, so
--                                   -- drone k moves between neighbouring places from shape to shape. Stars: a scatter
--                                   -- over the box (Width by Height, Depth either side) from config.Seed; Moon: a
--                                   -- filled disc, warm; Wordmark: config.Wordmark's strokes, each glyph at its
--                                   -- style's scale, fit to Width; Grill: the table, its ember domes (warm) and three
--                                   -- wisps; Heart: two outlines. A stroked shape is sampled evenly along its strokes'
--                                   -- whole length, a wordmark stroke at its style's weight (weight 2 has its drones
--                                   -- half as far apart).
--   DroneShow.shapes(config)        -- config.Sequence's shapes, in its order (a shape listed twice is one list)
--   DroneShow.place(swarm, point, drop)
--                                   -- a point's plan position (x, y, z) in a swarm (DroneConfig.Swarms), drop studs
--                                   -- below its place
--   DroneShow.timeline(config)      -- the show's steps and its length: the rise (from Rise below, fading in over
--                                   -- Move), each shape held (Hold; the stars StarHold), Move between shapes, and the
--                                   -- sink (Rise down, fading out over Move)
--   DroneShow.at(timeline, t)       -- the swarm t seconds into the show: the shapes it moves from and to (indices of
--                                   -- config.Sequence), how far into the step (0 to 1, not eased: each drone eases its
--                                   -- own flight, DroneFlight.progress), the step's drop from and to, and how lit (0
--                                   -- to 1, eased)
--   DroneShow.slot(period, dusk, dawn, length)
--                                   -- seconds into the cycle a show starts so its middle is the night's middle
--   DroneShow.due(night, at, shown, slot, length, period)
--                                   -- whether an event night's own show starts now: the night (NightCount.night) an
--                                   -- event night in the dark, not the night already shown, and the count's place
--                                   -- `at` inside the show's window (slot to slot + length)
--   DroneShow.live(now, start, finish)
--                                   -- whether a show is live at server time `now`: start <= now < finish, both numbers
--                                   -- (SkySync's DronesStart and DronesEnd)
--   DroneShow.cut(now, start, finish) -> number?
--                                   -- the DronesEnd that ends the live show at `now` (now itself), nil when no show
--                                   -- is live (nothing to end)
-- ModuleScript at ReplicatedStorage.DalbitSky.DroneShow. Mirror of studio/sky/client/DroneShow.luau in the project
-- folder.
local N = require("./SkyNames")
local S = N.Shape

type Config = typeof(require("./DroneConfig"))
type Stroke = { { number } }

export type Point = { u: number, v: number, w: number, warm: boolean }
export type Step = {
	from: number,
	to: number,
	start: number,
	seconds: number,
	dropFrom: number,
	dropTo: number,
	litFrom: number,
	litTo: number,
}
export type Timeline = { steps: { Step }, length: number }
export type Night = { number: number, event: boolean, dark: boolean }
export type Swarm = { x: number, y: number, z: number, toward: number }

local DroneShow = {}

local TAU = 2 * math.pi
local GOLDEN = math.pi * (3 - math.sqrt(5)) -- the golden angle: a sunflower's even fill of a disc
-- the stars' generator (Park and Miller's): every step exact in a double, so every client draws the same
local MODULUS, MULTIPLIER = 2147483647, 16807

-- a stroke, whether it is warm, and its weight: its drones per unit of length against a weight-1 line's
type Line = { points: Stroke, warm: boolean, weight: number }

-- n points evenly along the lines' whole weighted length (each line's length times its weight; the gaps between lines
-- not counted), in the lines' own units: a line's points stand step / weight apart
local function sample(lines: { Line }, n: number): { Point }
	local total = 0
	for _, line in lines do
		for i = 2, #line.points do
			local a, b = line.points[i - 1], line.points[i]
			total += math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) * line.weight
		end
	end
	local out: { Point } = {}
	local step = total / n
	local nextAt = step / 2
	local walked = 0
	for _, line in lines do
		for i = 2, #line.points do
			local a, b = line.points[i - 1], line.points[i]
			local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) * line.weight
			while #out < n and nextAt <= walked + len and len > 0 do
				local f = (nextAt - walked) / len
				table.insert(
					out,
					{ u = a[1] + (b[1] - a[1]) * f, v = a[2] + (b[2] - a[2]) * f, w = 0, warm = line.warm }
				)
				nextAt += step
			end
			walked += len
		end
	end
	-- rounding may leave the last short: it takes the last line's end
	local lastLine = lines[#lines]
	local tail = lastLine.points[#lastLine.points]
	while #out < n do
		table.insert(out, { u = tail[1], v = tail[2], w = 0, warm = lastLine.warm })
	end
	return out
end

-- points scaled from half-heights to studs
local function scaled(points: { Point }, by: number): { Point }
	for _, p in points do
		p.u *= by
		p.v *= by
	end
	return points
end

local function stars(config: Config): { Point }
	local state = config.Seed % MODULUS
	local function draw(): number
		state = (state * MULTIPLIER) % MODULUS
		return state / MODULUS * 2 - 1 -- -1 to 1
	end
	local out: { Point } = {}
	for _ = 1, config.Count do
		local u, v, w = draw() * config.Width / 2, draw() * config.Height / 2, draw() * config.Depth
		table.insert(out, { u = u, v = v, w = w, warm = false })
	end
	return out
end

local function moon(config: Config, unit: number): { Point }
	local r, n = config.Moon.r * unit, config.Count
	local out: { Point } = {}
	for i = 0, n - 1 do
		local d, a = r * math.sqrt((i + 0.5) / n), i * GOLDEN
		table.insert(out, { u = d * math.cos(a), v = d * math.sin(a), w = 0, warm = true })
	end
	return out
end

-- the wordmark's strokes laid out glyph after glyph, each at its style's scale about the Latin cell's middle, centred
-- on 0 across and on that middle up
local function wordmark(config: Config, unit: number): { Point }
	local W = config.Wordmark
	local lines: { Line } = {}
	local cursor, tallest = 0, 0
	for i, g in W.glyphs do
		local scale = g.style.scale
		for _, stroke in g.strokes do
			local points: Stroke = {}
			for _, p in stroke do
				table.insert(points, { cursor + p[1] * scale, (p[2] - 0.5) * scale })
			end
			table.insert(lines, { points = points, warm = false, weight = g.style.weight })
		end
		cursor += (g.advance + (if i < #W.glyphs then W.gap else 0)) * scale
		tallest = math.max(tallest, scale)
	end
	local fit = config.Width / cursor -- studs per Latin cap height: the word as wide as Width
	local points = sample(lines, config.Count)
	for _, p in points do
		p.u = (p.u - cursor / 2) * fit
		p.v *= fit
	end
	assert(fit * tallest <= unit * 2, "DroneConfig.Wordmark: the word fit to Width stands taller than Height")
	return points
end

-- a half-ellipse above (0, base), rx across and ry high
local function dome(rx: number, ry: number, base: number, steps: number): Stroke
	local points: Stroke = {}
	for i = 0, steps do
		local a = math.pi * i / steps
		table.insert(points, { rx * math.cos(a), base + ry * math.sin(a) })
	end
	return points
end

local function grill(config: Config, unit: number): { Point }
	local G, steps = config.Grill, config.CurveSteps
	local lines: { Line } = {
		{ points = { { -G.half, G.topV }, { G.half, G.topV } }, warm = false, weight = 1 },
		{ points = { { -G.legU, G.topV }, { -G.legU, G.footV } }, warm = false, weight = 1 },
		{ points = { { G.legU, G.topV }, { G.legU, G.footV } }, warm = false, weight = 1 },
		{ points = dome(G.rx, G.ry, G.topV, steps // 2), warm = true, weight = 1 },
		{ points = dome(G.rx * G.inner, G.ry * G.inner, G.topV, steps // 2), warm = true, weight = 1 },
	}
	for i, u0 in G.wispU do
		local points: Stroke = {}
		for s = 0, steps do
			local f = s / steps
			local v = G.wispFrom + (G.wispTo - G.wispFrom) * f
			table.insert(points, { u0 + G.sway * math.sin(TAU * G.waves * f + i), v })
		end
		table.insert(lines, { points = points, warm = false, weight = 1 })
	end
	return scaled(sample(lines, config.Count), unit)
end

local function heart(config: Config, unit: number): { Point }
	local H, steps = config.Heart, config.CurveSteps
	local lines: { Line } = {}
	for _, size in { 1, H.inner } do
		local points: Stroke = {}
		for s = 0, steps do
			local t = TAU * s / steps
			local x = 16 * math.sin(t) ^ 3
			local y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
			table.insert(points, { x * H.scale * size, y * H.scale * size + H.lift })
		end
		table.insert(lines, { points = points, warm = false, weight = 1 })
	end
	return scaled(sample(lines, config.Count), unit)
end

local function before(a: Point, b: Point): boolean
	if a.u ~= b.u then
		return a.u < b.u
	elseif a.v ~= b.v then
		return a.v < b.v
	end
	return a.w < b.w
end

function DroneShow.shape(config: Config, name: string): { Point }
	local unit = config.Height / 2
	local points: { Point }
	if name == S.Stars then
		points = stars(config)
	elseif name == S.Moon then
		points = moon(config, unit)
	elseif name == S.Wordmark then
		points = wordmark(config, unit)
	elseif name == S.Grill then
		points = grill(config, unit)
	elseif name == S.Heart then
		points = heart(config, unit)
	else
		error("DroneShow: no shape " .. name)
	end
	table.sort(points, before)
	return points
end

function DroneShow.shapes(config: Config): { { Point } }
	local made: { [string]: { Point } } = {}
	local out: { { Point } } = {}
	for i, name in config.Sequence do
		local points = made[name]
		if points == nil then
			points = DroneShow.shape(config, name)
			made[name] = points
		end
		out[i] = points
	end
	return out
end

function DroneShow.place(swarm: Swarm, point: Point, drop: number): (number, number, number)
	-- the viewers stand toward +y (toward 1) or -y (-1): their right is plan -x or +x
	return swarm.x - swarm.toward * point.u, swarm.y + swarm.toward * point.w, swarm.z + point.v - drop
end

function DroneShow.timeline(config: Config): Timeline
	local steps: { Step } = {}
	local at = 0
	local function add(from: number, to: number, seconds: number, drop: { number }, lit: { number })
		table.insert(steps, {
			from = from,
			to = to,
			start = at,
			seconds = seconds,
			dropFrom = drop[1],
			dropTo = drop[2],
			litFrom = lit[1],
			litTo = lit[2],
		})
		at += seconds
	end
	local rise, still, on = config.Rise, { 0, 0 }, { 1, 1 }
	local function hold(i: number)
		add(i, i, if config.Sequence[i] == S.Stars then config.StarHold else config.Hold, still, on)
	end
	local n = #config.Sequence
	add(1, 1, config.Move, { rise, 0 }, { 0, 1 })
	hold(1)
	for i = 2, n do
		add(i - 1, i, config.Move, still, on)
		hold(i)
	end
	add(n, n, config.Move, { 0, rise }, { 1, 0 })
	return { steps = steps, length = at }
end

-- 0 to 1, easing in and out
local function ease(f: number): number
	local x = math.clamp(f, 0, 1)
	return x * x * (3 - 2 * x)
end

function DroneShow.at(timeline: Timeline, t: number): (number, number, number, number, number, number)
	local steps = timeline.steps
	local step = steps[#steps]
	for _, s in steps do
		if t < s.start + s.seconds then
			step = s
			break
		end
	end
	local f = math.clamp((t - step.start) / step.seconds, 0, 1)
	return step.from, step.to, f, step.dropFrom, step.dropTo, step.litFrom + (step.litTo - step.litFrom) * ease(f)
end

function DroneShow.slot(period: number, dusk: number, dawn: number, length: number): number
	return (dusk + ((dawn - dusk) % period) / 2 - length / 2) % period
end

function DroneShow.due(night: Night, at: number, shown: number?, slot: number, length: number, period: number): boolean
	return night.event and night.dark and night.number ~= shown and (at - slot) % period < length
end

function DroneShow.live(now: number, start: unknown, finish: unknown): boolean
	return type(start) == "number" and type(finish) == "number" and start <= now and now < finish
end

function DroneShow.cut(now: number, start: unknown, finish: unknown): number?
	return if DroneShow.live(now, start, finish) then now else nil
end

return table.freeze(DroneShow)
