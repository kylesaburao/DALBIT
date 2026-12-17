--!strict
-- Offline tests for the rain's emitter plan (brief 66 answer 21.5: the pure module studio/sky/client/RainPlan.luau).
-- Run from the repo root:
--     luau studio/sky/tests/rainplan.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The config, the
-- lean and the scenes are the tests' own, so the expectations come from the scenes' definitions and don't move when
-- WeatherConfig is tuned. Each scene is a mask like the real one: a height per SAMPLE-stud cell on world multiples of
-- SAMPLE (its rectangles' edges on that grid), read at the cell holding a point, and its heightMax is the brute-force
-- highest over every cell a rect touches by the mask's floor rule. Every probe is built from a box's centre, axes and
-- size alone, at its real tilted spawn points. The last test plans the real WeatherConfig.Street over a busy street in
-- a real SkyMaskGrid mask and prints its box counts, lookups and timing (offline luau, not a client: a number to read,
-- never asserted). The key test samples three cameras and three falls over one scene.
local RainPlan = require("../client/RainPlan")
local SkyMaskGrid = require("../client/SkyMaskGrid")
local WeatherConfig = require("../client/WeatherConfig")

local TOL = 1e-6 -- studs: float slack in the comparisons

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > TOL then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

type Vec3 = RainPlan.Vec3
type Box = RainPlan.Box
type HeightMax = RainPlan.HeightMax
local KIND = RainPlan.Kind

local INSET = 1e-3 -- studs: probe points sit this far inside a box's edges, so none is on a mask cell's boundary
local SAMPLE = 2
local CFG: RainPlan.Config = {
	near = { cell = 4, radius = 16, rate = 0.05 },
	far = { cell = 16, radius = 48, rate = 0.01 },
	above = 40,
	below = 30,
	minDrop = 2,
	step = 1,
	topBand = 4,
	maxBoxes = math.huge, -- no cap: the cap's own test sets one
	replan = 4,
	speed = 50,
	splashRate = 0.1,
	splashLift = 0.1,
	splashLife = { min = 0.2, max = 0.4 },
}
local LEAN = 10 -- degrees: the tests' lean

local function add(a: Vec3, b: Vec3, k: number): Vec3
	return { X = a.X + b.X * k, Y = a.Y + b.Y * k, Z = a.Z + b.Z * k }
end
local function dot(a: Vec3, b: Vec3): number
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
local function cross(a: Vec3, b: Vec3): Vec3
	return { X = a.Y * b.Z - a.Z * b.Y, Y = a.Z * b.X - a.X * b.Z, Z = a.X * b.Y - a.Y * b.X }
end

-- the unit fall leaning `lean` degrees from the vertical toward `bearing` degrees (from +X toward +Z)
local function fallOf(lean: number, bearing: number): Vec3
	local l, b = math.rad(lean), math.rad(bearing)
	return { X = math.sin(l) * math.cos(b), Y = -math.cos(l), Z = math.sin(l) * math.sin(b) }
end
local FALL = fallOf(LEAN, 20)

test("cached geometry reranks for the camera and invalidates on plate, height, weather or cell", function()
	local cache: RainPlan.Cache = {}
	local cfg = table.clone(CFG)
	cfg.maxBoxes = 1
	local calls = 0
	local function flat(): number
		calls += 1
		return 0
	end
	local function plan(x: number, y: number, fall: Vec3)
		return RainPlan.plan({ X = x, Y = y, Z = 1 }, flat, fall, cfg, cache)
	end
	local down = fallOf(0, 0)
	plan(1, 1, down)
	local function refresh(why: string)
		truthy(calls > 0, why)
		calls = 0
	end
	refresh("cold")
	local x = cfg.far.cell - 1
	local boxes = plan(x, 1, down)
	near(calls, 0, "same cell")
	local expected = RainPlan.plan({ X = x, Y = 1, Z = 1 }, function()
		return 0
	end, down, cfg)
	near(boxes[1].center.X, expected[1].center.X, "nearest box reranked")
	plan(x, 2, down)
	refresh("height")
	plan(x + cfg.far.cell, 2, down)
	refresh("cell")
	plan(x + cfg.far.cell, 2, FALL)
	refresh("wind")
	cfg = table.clone(cfg)
	plan(x + cfg.far.cell, 2, FALL)
	refresh("new config")
	RainPlan.plan({ X = x + cfg.far.cell, Y = 2, Z = 1 }, function()
		calls += 1
		return 1
	end, FALL, cfg, cache)
	refresh("new grid")
end)

type Rect = { x0: number, x1: number, z0: number, z1: number, h: number }
type Scene = { ground: number?, rects: { Rect } }

-- the scene's height in mask cell (gx, gz): the highest rectangle over it, else the ground
local function cellHeight(s: Scene, gx: number, gz: number): number?
	local h = s.ground
	for _, r in s.rects do
		local inside = gx >= r.x0 / SAMPLE and gx < r.x1 / SAMPLE and gz >= r.z0 / SAMPLE and gz < r.z1 / SAMPLE
		if inside and (h == nil or r.h > h) then
			h = r.h
		end
	end
	return h
end

local function pointHeight(s: Scene, x: number, z: number): number?
	return cellHeight(s, math.floor(x / SAMPLE), math.floor(z / SAMPLE))
end

-- the brute-force heightMax: the cells the rect touches by the floor rule, each rectangle that meets them and the
-- ground under them
local function heightMaxOf(s: Scene): HeightMax
	return function(x0: number, z0: number, x1: number, z1: number): number?
		local gx0, gx1 = math.floor(x0 / SAMPLE), math.floor(x1 / SAMPLE)
		local gz0, gz1 = math.floor(z0 / SAMPLE), math.floor(z1 / SAMPLE)
		local h = s.ground
		for _, r in s.rects do
			local meets = gx0 < r.x1 / SAMPLE and gx1 >= r.x0 / SAMPLE and gz0 < r.z1 / SAMPLE and gz1 >= r.z0 / SAMPLE
			if meets and (h == nil or r.h > h) then
				h = r.h
			end
		end
		return h
	end
end

local function plan(cam: Vec3, s: Scene, fall: Vec3?, cfg: RainPlan.Config?): { Box }
	local boxes = RainPlan.plan(cam, heightMaxOf(s), fall or FALL, cfg or CFG)
	return boxes
end

local function ofKind(boxes: { Box }, kind: RainPlan.Kind): { Box }
	local out = {}
	for _, b in boxes do
		if b.kind == kind then
			table.insert(out, b)
		end
	end
	return out
end

local function leanOf(fall: Vec3): number
	return math.acos(-fall.Y)
end

-- a streak's plan cell, from its width along `up` (cell * cos(lean)); near or far by the config
local function cellOf(b: Box, fall: Vec3): number
	return b.size.Y / math.cos(leanOf(fall))
end
local function isNear(b: Box, fall: Vec3): boolean
	return math.abs(cellOf(b, fall) - CFG.near.cell) < TOL
end

-- a streak's probe spawn points: across `up` its two edges and middle, along `right` every cell's edges and middle
local function probes(b: Box, fall: Vec3): { Vec3 }
	local out = {}
	local c = cellOf(b, fall)
	local hy = b.size.Y / 2 - INSET
	local cells = math.round(b.size.X / c)
	for k = 0, 2 * cells do
		local a = math.clamp(-b.size.X / 2 + k * c / 2, -b.size.X / 2 + INSET, b.size.X / 2 - INSET)
		for _, s in { -hy, 0, hy } do
			table.insert(out, add(add(b.center, b.right, a), b.up, s))
		end
	end
	return out
end

-- every streak's every probe path, walked along `fall` in steps far finer than a mask cell until its lifetime ends,
-- stays on or above the mask
local STEPS_PER_SAMPLE = 2 -- path steps per mask cell
local function pathsClear(boxes: { Box }, s: Scene, fall: Vec3)
	local step = SAMPLE / STEPS_PER_SAMPLE
	for _, b in ofKind(boxes, KIND.Streak) do
		local dist = b.lifetime * CFG.speed
		for _, p in probes(b, fall) do
			for i = 0, math.ceil(dist / step) do
				local q = add(p, fall, math.min(i * step, dist))
				local h = pointHeight(s, q.X, q.Z)
				if h ~= nil and h > q.Y + TOL then
					error(
						string.format(
							"a streak passes through a surface at (%.3f, %.3f, %.3f), height %.3f",
							q.X,
							q.Y,
							q.Z,
							h
						)
					)
				end
			end
		end
	end
end

-- every streak's probe ends lie from `floor` (where its path ends) up to its cell * tan(lean) above it
local function endsAt(boxes: { Box }, fall: Vec3, floor: number)
	for _, b in ofKind(boxes, KIND.Streak) do
		local slack = cellOf(b, fall) * math.tan(leanOf(fall))
		for _, p in probes(b, fall) do
			local y = add(p, fall, b.lifetime * CFG.speed).Y
			truthy(
				y >= floor - TOL and y <= floor + slack + TOL,
				string.format("a streak ends at %.4f, floor %.4f", y, floor)
			)
		end
	end
end

-- whether some streak's particles pass over (x, floor, z) and end at or just above it there
local function rainsOn(boxes: { Box }, fall: Vec3, x: number, floor: number, z: number): boolean
	local g: Vec3 = { X = x, Y = floor, Z = z }
	for _, b in boxes do
		if b.kind == KIND.Streak then
			local d = add(g, b.center, -1)
			local s, t = dot(d, b.up), dot(d, b.right)
			if math.abs(s) <= b.size.Y / 2 + TOL and math.abs(t) <= b.size.X / 2 + TOL then
				local e = add(add(add(b.center, b.up, s), b.right, t), fall, b.lifetime * CFG.speed)
				if e.Y >= floor - TOL and e.Y <= floor + cellOf(b, fall) * math.tan(leanOf(fall)) + TOL then
					return true
				end
			end
		end
	end
	return false
end

local function splashesOn(boxes: { Box }, x: number, y: number, z: number): boolean
	for _, b in ofKind(boxes, KIND.Splash) do
		local d = add({ X = x, Y = y, Z = z }, b.center, -1)
		if math.abs(d.Y) < TOL and math.abs(dot(d, b.right)) <= b.size.X / 2 + TOL then
			if math.abs(dot(d, b.up)) <= b.size.Y / 2 + TOL then
				return true
			end
		end
	end
	return false
end

-- the near streaks only
local function nearOnly(boxes: { Box }, fall: Vec3): { Box }
	local out = {}
	for _, b in ofKind(boxes, KIND.Streak) do
		if isNear(b, fall) then
			table.insert(out, b)
		end
	end
	return out
end

local GROUND = 0
local OPEN: Scene = { ground = GROUND, rects = {} }
local OPEN_CAM: Vec3 = { X = 3, Y = 10, Z = 5 }

-- catches: a ring that leaves gaps, rain ending below the ground or far above it, or splashes missing
test("open ground: near.radius and far.radius are covered, streaks end at the ground, splashes on it", function()
	local boxes = plan(OPEN_CAM, OPEN)
	local nearStreaks = nearOnly(boxes, FALL)
	local r = CFG.far.radius
	for x = OPEN_CAM.X - r, OPEN_CAM.X + r, SAMPLE / 2 do
		for z = OPEN_CAM.Z - r, OPEN_CAM.Z + r, SAMPLE / 2 do
			local d = math.sqrt((x - OPEN_CAM.X) ^ 2 + (z - OPEN_CAM.Z) ^ 2)
			if d <= CFG.near.radius then
				truthy(rainsOn(nearStreaks, FALL, x, GROUND, z), `no near rain at {x}, {z}`)
				truthy(splashesOn(boxes, x, GROUND + CFG.splashLift, z), `no splash at {x}, {z}`)
			elseif d <= r then
				truthy(rainsOn(boxes, FALL, x, GROUND, z), `no rain at {x}, {z}`)
			end
		end
	end
	endsAt(boxes, FALL, GROUND)
end)

-- catches: rain falling to the street far below a high camera, or splashes at that cutoff
test("open ground below the cutoff: streaks end at camera.Y - below, no splashes", function()
	local cam: Vec3 = { X = 3, Y = 100, Z = 5 }
	local boxes = plan(cam, OPEN)
	truthy(#boxes > 0, "no boxes")
	truthy(#ofKind(boxes, KIND.Splash) == 0, "a splash at the cutoff")
	endsAt(boxes, FALL, cam.Y - CFG.below)
end)

-- catches: carriers not square to the fall, splashes not facing up, or a carrier with depth
test("every carrier: unit axes square to each other, a streak's look is the fall, a splash's is up", function()
	for _, fall in { FALL, fallOf(0, 0), fallOf(30, 250) } do
		for _, b in plan(OPEN_CAM, OPEN, fall) do
			near(dot(b.right, b.right), 1, "right is a unit")
			near(dot(b.up, b.up), 1, "up is a unit")
			near(dot(b.right, b.up), 0, "right square to up")
			near(b.size.Z, 0, "no depth")
			local look = cross(b.right, b.up)
			local want = if b.kind == KIND.Streak then fall else { X = 0, Y = 1, Z = 0 }
			near(dot(look, want), -1, "right x up is the look vector negated")
		end
	end
end)

-- catches: rain under a roof the camera stands beneath
test("under a tall roof: no rain under it, rain outside, no splash on it", function()
	local roof: Rect = { x0 = -10, x1 = 10, z0 = -10, z1 = 10, h = 60 } -- above the camera's T (10 + 40)
	local s: Scene = { ground = GROUND, rects = { roof } }
	local boxes = plan({ X = 0, Y = 10, Z = 0 }, s)
	truthy(#ofKind(boxes, KIND.Streak) > 0, "no rain outside")
	for x = roof.x0 + 1, roof.x1 - 1 do
		for z = roof.z0 + 1, roof.z1 - 1 do
			truthy(not splashesOn(boxes, x, roof.h + CFG.splashLift, z), "a splash on the roof")
		end
	end
	pathsClear(boxes, s, FALL)
end)

-- catches: rain through a low roof (one below T) into the room under it
test("under a low roof: rain over it lands on it, never below", function()
	local roof: Rect = { x0 = -10, x1 = 10, z0 = -10, z1 = 10, h = 20 }
	local s: Scene = { ground = GROUND, rects = { roof } }
	local boxes = plan({ X = 0, Y = 10, Z = 0 }, s)
	truthy(splashesOn(boxes, 0, roof.h + CFG.splashLift, 0), "no splash on the roof's middle")
	truthy(rainsOn(boxes, FALL, 0, roof.h, 0), "no rain on the roof's middle")
	pathsClear(boxes, s, FALL)
end)

-- catches: rain on a balcony under a canopy higher than T
test("a balcony under an overhang gets no rain; the street in front does", function()
	local tower: Rect = { x0 = 20, x1 = 60, z0 = -40, z1 = 40, h = 200 }
	local canopy: Rect = { x0 = 12, x1 = 20, z0 = -8, z1 = 8, h = 120 } -- over the balcony, above T (52 + 40)
	local balconyY = 50 -- the floor under the canopy, hidden from the mask
	local cam: Vec3 = { X = 16, Y = balconyY + 2, Z = 0 }
	local s: Scene = { ground = GROUND, rects = { tower, canopy } }
	local boxes = plan(cam, s)
	local cut = cam.Y - CFG.below
	truthy(rainsOn(boxes, FALL, canopy.x0 - 6, cut, 0), "no rain over the street in front")
	for x = canopy.x0 + 1, canopy.x1 - 1 do
		truthy(not splashesOn(boxes, x, balconyY + CFG.splashLift, 0), "a splash on the balcony")
	end
	pathsClear(boxes, s, FALL)
end)

-- catches: rain outside a tall room's glass falling on to the distant street, or splashing at the cutoff
test("a camera high in a tall room: rain outside stops at camera.Y - below, no splashes", function()
	local tower: Rect = { x0 = -30, x1 = 30, z0 = -30, z1 = 30, h = 400 }
	local cam: Vec3 = { X = 0, Y = 300, Z = 0 }
	local s: Scene = { ground = GROUND, rects = { tower } }
	local boxes = plan(cam, s)
	truthy(#boxes > 0, "no rain outside")
	truthy(#ofKind(boxes, KIND.Splash) == 0, "a splash")
	endsAt(boxes, FALL, cam.Y - CFG.below)
	pathsClear(boxes, s, FALL)
end)

-- the key test. catches: a streak drifting with the lean through a roof, glass or a wall, upwind or down, from any of
-- its tilted spawn points
test("every streak's leaning paths stay above the mask, for a sample of cameras and falls", function()
	local s: Scene = {
		ground = GROUND,
		rects = {
			{ x0 = -40, x1 = -20, z0 = 0, z1 = 30, h = 80 }, -- a tower
			{ x0 = 0, x1 = 24, z0 = -24, z1 = 0, h = 30 }, -- a glass hall's roof
			{ x0 = 30, x1 = 32, z0 = -40, z1 = 40, h = 50 }, -- a thin wall
			{ x0 = -10, x1 = -4, z0 = 10, z1 = 20, h = 25 }, -- a canopy
			{ x0 = -60, x1 = 60, z0 = 44, z1 = 46, h = 120 }, -- a tall fin
			{ x0 = -20, x1 = 20, z0 = -40, z1 = -30, h = 0.5 }, -- a kerb
		},
	}
	local cams: { Vec3 } = {
		{ X = 8, Y = 5, Z = -8 }, -- in the hall
		{ X = -10, Y = 2, Z = 10 }, -- on the street
		{ X = 17.5, Y = 33, Z = -3.25 }, -- on the hall's roof, off the grid
	}
	local falls: { Vec3 } = { FALL, fallOf(25, 135), fallOf(0, 0) }
	local count = 0
	for _, cam in cams do
		for _, fall in falls do
			local boxes = plan(cam, s, fall)
			count += #boxes
			pathsClear(boxes, s, fall)
		end
	end
	truthy(count > 0, "no boxes at all")
end)

-- catches: a low step just upwind of a cell erasing the cell's rain (the lee of every kerb dry)
test("the cell behind a 0.5-stud kerb gets rain that lands at or above the kerb", function()
	local kerbEdge = 8 -- on a near cell's upwind edge: the fall leans along +X, so the grid is the world's
	local kerb: Rect = { x0 = -60, x1 = kerbEdge, z0 = -60, z1 = 60, h = 0.5 }
	local s: Scene = { ground = GROUND, rects = { kerb } }
	local fall = fallOf(LEAN, 0)
	local boxes = plan(OPEN_CAM, s, fall)
	local x = kerbEdge + CFG.near.cell / 2
	for z = OPEN_CAM.Z - CFG.near.radius / 2, OPEN_CAM.Z + CFG.near.radius / 2, CFG.near.cell do
		truthy(rainsOn(boxes, fall, x, kerb.h, z), `no rain behind the kerb at {x}, {z}`)
	end
	pathsClear(boxes, s, fall)
end)

-- catches: a nil mask (nothing anywhere) read as a surface, or rain left out
test("a mask with nothing in it rains down to the cutoff everywhere", function()
	local boxes = plan(OPEN_CAM, { ground = nil, rects = {} })
	truthy(#ofKind(boxes, KIND.Streak) > 0, "no rain")
	truthy(#ofKind(boxes, KIND.Splash) == 0, "a splash on nothing")
	endsAt(boxes, FALL, OPEN_CAM.Y - CFG.below)
end)

-- catches: merging that leaves one box per cell
test("merging gives far fewer boxes than cells on open ground", function()
	local boxes = plan(OPEN_CAM, OPEN)
	local cells = 0
	for _, b in ofKind(boxes, KIND.Streak) do
		cells += math.round(b.size.X / cellOf(b, FALL))
	end
	truthy(#ofKind(boxes, KIND.Streak) * CFG.near.cell <= cells, "fewer than near.cell cells per streak")
end)

-- catches: rate and lifetime off their definitions
test("a box's rate is its area times its rate; a streak's lifetime is its low edge's fall over speed", function()
	local cosL, sinL = math.cos(math.rad(LEAN)), math.sin(math.rad(LEAN))
	for _, b in plan(OPEN_CAM, OPEN) do
		if b.kind == KIND.Splash then
			near(b.rate, b.size.X * b.size.Y * CFG.splashRate, "splash rate")
			near(b.lifetime, CFG.splashLife.max, "splash lifetime")
		else
			local c = cellOf(b, FALL)
			local ring = if isNear(b, FALL) then CFG.near else CFG.far
			near(b.rate, b.size.X * c * ring.rate, "streak rate")
			local top = math.floor((OPEN_CAM.Y + CFG.above) / CFG.topBand) * CFG.topBand
			local drop = top - c * cosL * sinL - GROUND
			near(b.lifetime, drop / cosL / CFG.speed, "streak lifetime")
		end
	end
end)

-- a streak's top T, its high edge's height
local function topOf(b: Box, fall: Vec3): number
	return b.center.Y + b.size.Y / 2 * math.sin(leanOf(fall))
end

-- a tall wall oblique to the wind (FALL leans 20 degrees off it), so its distance upwind of the cells in its lee, and
-- so their lowered tops, change a little along each crosswind row
local OBLIQUE: Scene = { ground = GROUND, rects = { { x0 = -2, x1 = 0, z0 = -80, z1 = 80, h = 60 } } }

-- catches: tops not rounded to topBand (so near-equal tops don't merge), or rounded up past the path rule
test(
	"tops round down to world multiples of topBand, merge across small differences, and keep their paths clear",
	function()
		local fall = FALL
		local cam: Vec3 = { X = 6, Y = 10, Z = 2 }
		local boxes = plan(cam, OBLIQUE, fall)
		for _, b in ofKind(boxes, KIND.Streak) do
			local t = topOf(b, fall)
			near(t / CFG.topBand, math.round(t / CFG.topBand), "a top off the band")
			truthy(t <= cam.Y + CFG.above + TOL, "a top above camera.Y + above")
		end
		pathsClear(boxes, OBLIQUE, fall)
		local fine = table.clone(CFG)
		fine.topBand = TOL
		truthy(#boxes < #plan(cam, OBLIQUE, fall, fine), "no fewer boxes than with unrounded tops")
	end
)

local function distance(b: Box, cam: Vec3): number
	local c = b.center
	return math.sqrt((c.X - cam.X) ^ 2 + (c.Y - cam.Y) ^ 2 + (c.Z - cam.Z) ^ 2)
end

-- whether `boxes` holds a box with b's kind and centre
local function holds(boxes: { Box }, b: Box): boolean
	for _, k in boxes do
		local p, q = k.center, b.center
		if k.kind == b.kind and p.X == q.X and p.Y == q.Y and p.Z == q.Z then
			return true
		end
	end
	return false
end

-- a box's place in the cap's order: far streaks, then splashes, then near streaks
local CLASSES = { "far", "splash", "near" }
local function classOf(b: Box): string
	if b.kind == KIND.Splash then
		return "splash"
	end
	return if isNear(b, FALL) then "near" else "far"
end

-- the uncapped plan `all` split by class into the boxes `kept` holds and those it doesn't
local function split(all: { Box }, kept: { Box }): { [string]: { kept: { Box }, dropped: { Box } } }
	local out: { [string]: { kept: { Box }, dropped: { Box } } } = {}
	for _, class in CLASSES do
		out[class] = { kept = {}, dropped = {} }
	end
	for _, b in all do
		local part = out[classOf(b)]
		table.insert(if holds(kept, b) then part.kept else part.dropped, b)
	end
	return out
end

local function noneNearer(kept: { Box }, dropped: { Box }, cam: Vec3, what: string)
	for _, k in kept do
		for _, d in dropped do
			truthy(distance(k, cam) <= distance(d, cam) + TOL, what)
		end
	end
end

-- catches: a cap that keeps too many, drops a class before the one ahead of it is gone, or drops nearer boxes first
test(
	"maxBoxes drops far streaks first, then splashes, then near streaks, each farthest first, and says how many",
	function()
		local all = plan(OPEN_CAM, OPEN)
		local count: { [string]: number } = { far = 0, splash = 0, near = 0 }
		for _, b in all do
			count[classOf(b)] += 1
		end
		local caps = { #all - 3, #all - count.far - 2, count.near - 2 } -- into the far streaks, the splashes, the near
		for _, cap in caps do
			local cfg = table.clone(CFG)
			cfg.maxBoxes = cap
			local kept, dropped = RainPlan.plan(OPEN_CAM, heightMaxOf(OPEN), FALL, cfg)
			truthy(#kept == cap, `{#kept} boxes kept under a cap of {cap}`)
			truthy(dropped == #all - cap, "the dropped count")
			local parts = split(all, kept)
			for i, class in CLASSES do
				local later = CLASSES[i + 1]
				if later ~= nil and #parts[later].dropped > 0 then
					truthy(#parts[class].kept == 0, `a {class} box kept while {later} boxes went`)
				end
				noneNearer(
					parts[class].kept,
					parts[class].dropped,
					OPEN_CAM,
					`a {class} box dropped before a farther one`
				)
			end
		end
	end
)

-- catches: splashes split wherever the streaks' tops differ, or merged across a change of landing height
test("splashes merge along a row on their landing height alone, whatever the tops", function()
	local fall = FALL
	local cam: Vec3 = { X = 6, Y = 10, Z = 2 }
	local boxes = plan(cam, OBLIQUE, fall)
	local splashes, nearStreaks = ofKind(boxes, KIND.Splash), nearOnly(boxes, fall)
	truthy(#splashes < #nearStreaks, "no fewer splashes than near streaks where the tops vary")
	for i, a in splashes do
		for j, b in splashes do
			local d = add(b.center, a.center, -1)
			local sameRow = i ~= j and math.abs(dot(d, a.right)) < TOL
			local touching = math.abs(math.abs(dot(d, a.up)) - (a.size.Y + b.size.Y) / 2) < TOL
			truthy(not (sameRow and touching) or math.abs(d.Y) > TOL, "two touching splashes in a row at one height")
		end
		for t = -a.size.Y / 2 + INSET, a.size.Y / 2, CFG.near.cell do
			local p = add(a.center, a.up, t)
			truthy(rainsOn(nearStreaks, fall, p.X, p.Y - CFG.splashLift, p.Z), "a splash where no rain lands")
		end
	end
end)

-- catches: replanning on every small move, or never
test("moved: no plan yet, under replan in every axis, replan in any one axis", function()
	local a: Vec3 = { X = 1, Y = 2, Z = 3 }
	local r = CFG.replan
	truthy(RainPlan.moved(nil, a, CFG), "no plan yet")
	truthy(not RainPlan.moved(a, a, CFG), "not moved")
	truthy(not RainPlan.moved(a, { X = a.X + r / 2, Y = a.Y - r / 2, Z = a.Z + r / 2 }, CFG), "under replan")
	truthy(RainPlan.moved(a, { X = a.X + r, Y = a.Y, Z = a.Z }, CFG), "X")
	truthy(RainPlan.moved(a, { X = a.X, Y = a.Y - r, Z = a.Z }, CFG), "Y")
	truthy(RainPlan.moved(a, { X = a.X, Y = a.Y, Z = a.Z - r * 2 }, CFG), "Z")
end)

-- catches: output that depends on table order or hidden state
test("the same input gives the same boxes", function()
	local s: Scene = { ground = GROUND, rects = { { x0 = 0, x1 = 24, z0 = -24, z1 = 0, h = 30 } } }
	local a, b = plan(OPEN_CAM, s), plan(OPEN_CAM, s)
	truthy(#a == #b, "box counts differ")
	local function same(p: Vec3, q: Vec3): boolean
		return p.X == q.X and p.Y == q.Y and p.Z == q.Z
	end
	for i, x in a do
		local y = b[i]
		truthy(x.kind == y.kind and x.rate == y.rate and x.lifetime == y.lifetime, "box " .. i .. " differs")
		truthy(same(x.center, y.center) and same(x.size, y.size), "box " .. i .. " placed differently")
		truthy(same(x.right, y.right) and same(x.up, y.up), "box " .. i .. " turned differently")
	end
end)

-- catches: a fall that points up, or rings that can't tile, taken silently
test("a fall that doesn't point down, or a far cell not a multiple of the near, is an error", function()
	truthy(not pcall(RainPlan.plan, OPEN_CAM, heightMaxOf(OPEN), { X = 0, Y = 0, Z = 1 }, CFG), "flat fall")
	local bad = table.clone(CFG)
	bad.far = { cell = 18, radius = 48, rate = 0.01 }
	truthy(not pcall(RainPlan.plan, OPEN_CAM, heightMaxOf(OPEN), FALL, bad), "far.cell not a multiple of near.cell")
end)

-- a busy street for the real config, in a real SkyMaskGrid mask: blocks of towers between streets, with canopies
local BLOCK, STREET_W = 40, 16 -- studs: a block's side and a street's width
local function busy(x: number, z: number): number?
	local pitch = BLOCK + STREET_W
	local bx, bz = math.floor(x / pitch), math.floor(z / pitch)
	local ox, oz = x - bx * pitch, z - bz * pitch
	if ox < BLOCK and oz < BLOCK then
		return 20 + ((bx * 7 + bz * 13) % 10) * 20 -- a tower, 20 to 200 studs
	elseif ox < BLOCK and oz < BLOCK + 3 then
		return 6 -- a canopy over the pavement
	end
	return GROUND
end

local function busyMask(): SkyMaskGrid.Mask
	local M = WeatherConfig.Mask
	local span = M.Cell * M.Tile
	local tiles = 4 -- tiles per side, centred on the origin
	local h = SkyMaskGrid.header(-span * tiles / 2, -span * tiles / 2, M.Cell, M.Tile, tiles, tiles, -10, M.Quantum, "")
	local encoded: { [number]: string } = {}
	for tz = 0, tiles - 1 do
		for tx = 0, tiles - 1 do
			encoded[tz * tiles + tx + 1] = SkyMaskGrid.buildTile(h, tx, tz, busy)
		end
	end
	return SkyMaskGrid.new(h, encoded)
end

-- plans the busy street with cfg on a fresh mask and prints its boxes, lookups and times, and its near cells
local function measure(name: string, cfg: RainPlan.Config)
	local mask = busyMask()
	local lookups = 0
	local function heightMax(x0: number, z0: number, x1: number, z1: number): number?
		lookups += 1
		return SkyMaskGrid.maxIn(mask, x0, z0, x1, z1)
	end
	local cam: Vec3 = { X = BLOCK + STREET_W / 2, Y = GROUND + 5, Z = 20 } -- on a street between towers
	local t0 = os.clock()
	local boxes, dropped = RainPlan.plan(cam, heightMax, FALL, cfg)
	local cold, coldLookups = os.clock() - t0, lookups
	local runs = 10
	lookups = 0
	t0 = os.clock()
	for i = 1, runs do
		RainPlan.plan({ X = cam.X, Y = cam.Y, Z = cam.Z + i * cfg.replan }, heightMax, FALL, cfg)
	end
	local warm = (os.clock() - t0) / runs
	local fc, nc = cfg.far.cell, cfg.near.cell
	local side = (2 * math.ceil(cfg.near.radius / fc) + 1) * fc / nc
	local open = math.floor((cam.Y + cfg.above) / cfg.topBand) * cfg.topBand -- an unlowered top
	local boxed, lowered = 0, 0
	local cosL = math.cos(math.rad(LEAN))
	for _, b in ofKind(boxes, KIND.Streak) do
		if math.abs(b.size.Y / cosL - nc) < TOL then
			local n = math.round(b.size.X / nc)
			boxed += n
			lowered += if topOf(b, FALL) < open - TOL then n else 0
		end
	end
	print(
		string.format(
			"      busy street, %s: %d boxes (%d dropped); %d lookups cold, %d warm; plan %.1f ms cold, %.1f ms warm",
			name,
			#boxes,
			dropped,
			coldLookups,
			lookups // runs,
			cold * 1000,
			warm * 1000
		)
	)
	print(
		string.format("      near cells: %d of %d with no box, %d lowered", side * side - boxed, side * side, lowered)
	)
	truthy(#boxes > 0, "no boxes")
end

-- the real config: it types as a Config; prints its open-ground counts, and over the busy street its lookups, the
-- share of near cells with no box or a lowered top, and the time (cold: the first plan, decoding tiles and maxima)
test("WeatherConfig.Street plans open ground and a busy street", function()
	local street: RainPlan.Config = WeatherConfig.Street
	local open = RainPlan.plan(OPEN_CAM, heightMaxOf(OPEN), FALL, street)
	local nearN, farN = 0, 0
	for _, b in ofKind(open, KIND.Streak) do
		if math.abs(b.size.Y / math.cos(math.rad(LEAN)) - street.near.cell) < TOL then
			nearN += 1
		else
			farN += 1
		end
	end
	print(
		string.format(
			"      open ground: %d near streaks, %d splashes, %d far streaks",
			nearN,
			#ofKind(open, KIND.Splash),
			farN
		)
	)
	local uncapped = table.clone(street)
	uncapped.maxBoxes = math.huge
	for _, case in { { name = "topBand alone", cfg = uncapped }, { name = "with maxBoxes", cfg = street } } do
		measure(case.name, case.cfg)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("rainplan: " .. table.concat(failed, ", "))
end
