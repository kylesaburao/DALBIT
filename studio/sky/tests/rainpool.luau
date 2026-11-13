--!strict
-- Offline tests for the rain's carrier pool (brief 66 answers 21.5 and 21.15: the pure module
-- studio/sky/client/RainPool.luau). Run from the repo root:
--     luau studio/sky/tests/rainpool.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The boxes, faces,
-- lean and wind are the tests' own, so the expectations come from their definitions and don't move when Kit or
-- WeatherConfig is tuned. The last test plans the real WeatherConfig.Street (RainPlan) for a camera over open, flat
-- ground and prints the carriers it holds per look, and what a replan one step away makes and hides (a number to
-- read; only the pool's rules are asserted).
local RainPlan = require("../client/RainPlan")
local RainPool = require("../client/RainPool")
local WeatherConfig = require("../client/WeatherConfig")
local WetGlass = require("../client/WetGlass")

local TOL = 1e-9 -- float slack in the comparisons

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

type Vec3 = RainPool.Vec3
type Carrier = RainPool.Carrier
local LOOK = RainPool.Look

local function nearV(a: Vec3, b: Vec3, what: string)
	near(a.X, b.X, what .. " X")
	near(a.Y, b.Y, what .. " Y")
	near(a.Z, b.Z, what .. " Z")
end

local function cross(a: Vec3, b: Vec3): Vec3
	return { X = a.Y * b.Z - a.Z * b.Y, Y = a.Z * b.X - a.X * b.Z, Z = a.X * b.Y - a.Y * b.X }
end

local LEAN = 10 -- degrees: the tests' lean
local BEARING = 30 -- degrees from +X toward +Z: the tests' wind
local WIND: Vec3 = { X = math.cos(math.rad(BEARING)), Y = 0, Z = math.sin(math.rad(BEARING)) }

-- a carrier of `look` with a distinct centre, for the pool's own tests
local function carrierOf(look: RainPool.Look, k: number): Carrier
	local zero = { X = 0, Y = 0, Z = 0 }
	return {
		look = look,
		center = { X = k, Y = 0, Z = 0 },
		right = zero,
		up = zero,
		size = zero,
		rate = k,
		life = { min = 1, max = 1 },
	}
end

local function carriers(streaks: number, splashes: number, drops: number): { Carrier }
	local out: { Carrier } = {}
	for k = 1, streaks do
		table.insert(out, carrierOf(LOOK.Streak, k))
	end
	for k = 1, splashes do
		table.insert(out, carrierOf(LOOK.Splash, k))
	end
	for k = 1, drops do
		table.insert(out, carrierOf(LOOK.Drop, k))
	end
	return out
end

-- the slots of `look` in a list of slots, and in a list of shows
local function count(slots: { RainPool.Slot }, look: RainPool.Look): number
	local n = 0
	for _, s in slots do
		n += if s.look == look then 1 else 0
	end
	return n
end
local function countShown(shows: { RainPool.Show }, look: RainPool.Look): number
	local n = 0
	for _, s in shows do
		n += if s.look == look then 1 else 0
	end
	return n
end

test("fall: straight down with no lean, leaning toward the wind by the lean, a unit vector", function()
	nearV(RainPool.fall(WIND, 0), { X = 0, Y = -1, Z = 0 }, "no lean")
	local f = RainPool.fall(WIND, LEAN)
	near(f.X * f.X + f.Y * f.Y + f.Z * f.Z, 1, "unit")
	near(math.deg(math.acos(-f.Y)), LEAN, "the lean from the vertical")
	local level = math.sqrt(f.X * f.X + f.Z * f.Z)
	near(f.X / level, WIND.X, "toward the wind, X")
	near(f.Z / level, WIND.Z, "toward the wind, Z")
end)

test("fromBox: a streak keeps its box and lives its lifetime; a splash lives the config's splash range", function()
	local cfg = WeatherConfig.Street
	local streak: RainPlan.Box = {
		kind = RainPlan.Kind.Streak,
		center = { X = 1, Y = 2, Z = 3 },
		right = { X = 0, Y = 0, Z = 1 },
		up = { X = 1, Y = 0, Z = 0 },
		size = { X = 8, Y = 4, Z = 0 },
		rate = 5,
		lifetime = 1.5,
	}
	local c = RainPool.fromBox(streak, cfg)
	truthy(c.look == LOOK.Streak, "a streak")
	truthy(c.center == streak.center and c.right == streak.right and c.up == streak.up, "the box's frame")
	truthy(c.size == streak.size and c.rate == streak.rate, "the box's size and rate")
	near(c.life.min, streak.lifetime, "life min")
	near(c.life.max, streak.lifetime, "life max")
	local splash = table.clone(streak)
	splash.kind = RainPlan.Kind.Splash
	splash.lifetime = cfg.splashLife.max
	local s = RainPool.fromBox(splash, cfg)
	truthy(s.look == LOOK.Splash, "a splash")
	truthy(s.life == cfg.splashLife, "the splash range")
end)

test("fromFace: a drop carrier off the glass along its normal, looking out, as big as the face", function()
	local drop: RainPool.DropFit = { off = 0.1, depth = 0.2, rate = 0.5, life = { min = 3, max = 6 } }
	local heading = math.rad(BEARING)
	local nx, nz = math.cos(heading), math.sin(heading)
	local face: WetGlass.Face = {
		center = { x = 10, y = 20, z = 30 },
		right = { x = nz, y = 0, z = -nx },
		normal = { x = nx, y = 0, z = nz },
		width = 6,
		height = 4,
	}
	local c = RainPool.fromFace(face, drop)
	local out = drop.off + drop.depth / 2
	truthy(c.look == LOOK.Drop, "a drop")
	nearV(c.center, { X = 10 + nx * out, Y = 20, Z = 30 + nz * out }, "centre")
	nearV(c.up, { X = 0, Y = 1, Z = 0 }, "up")
	local look = cross(c.right, c.up)
	nearV({ X = -look.X, Y = -look.Y, Z = -look.Z }, { X = nx, Y = 0, Z = nz }, "the look vector is the normal")
	nearV(c.size, { X = face.width, Y = face.height, Z = drop.depth }, "size")
	near(c.rate, drop.rate * face.width * face.height, "rate")
	truthy(c.life == drop.life, "life")
end)

test("reconcile: the first makes and shows a slot per carrier, per look in order", function()
	local pool = RainPool.new()
	local ch = RainPool.reconcile(pool, carriers(3, 2, 1))
	truthy(#ch.make == 6 and #ch.show == 6 and #ch.hide == 0, "six made and shown, none hidden")
	truthy(count(ch.make, LOOK.Streak) == 3 and count(ch.make, LOOK.Splash) == 2, "streaks and splashes")
	truthy(count(ch.make, LOOK.Drop) == 1, "a drop")
	local next: { [RainPool.Look]: number } = { [LOOK.Streak] = 0, [LOOK.Splash] = 0, [LOOK.Drop] = 0 }
	for _, s in ch.show do
		next[s.look] += 1
		truthy(s.index == next[s.look], `{s.look} slots in order`)
		truthy(s.carrier.look == s.look and s.carrier.rate == s.index, `{s.look} {s.index} takes its carrier`)
	end
end)

test("reconcile: fewer hides the rest and makes nothing; more makes only past the most so far", function()
	local pool = RainPool.new()
	RainPool.reconcile(pool, carriers(5, 4, 3))
	local fewer = RainPool.reconcile(pool, carriers(2, 4, 0))
	truthy(#fewer.make == 0, "nothing made")
	truthy(count(fewer.hide, LOOK.Streak) == 3 and count(fewer.hide, LOOK.Drop) == 3, "the extra streaks and drops")
	truthy(count(fewer.hide, LOOK.Splash) == 0, "no splash hidden")
	for _, s in fewer.hide do
		truthy(s.index > (if s.look == LOOK.Streak then 2 else 0), "only the slots past those shown")
	end
	local same = RainPool.reconcile(pool, carriers(2, 4, 0))
	truthy(#same.make == 0 and #same.hide == 0 and #same.show == 6, "the same again: shown, nothing made or hidden")
	local more = RainPool.reconcile(pool, carriers(7, 1, 2))
	truthy(count(more.make, LOOK.Streak) == 2, "streaks 6 and 7 made, 3 to 5 reused")
	truthy(count(more.make, LOOK.Drop) == 0, "the drops reused")
	truthy(count(more.hide, LOOK.Splash) == 3, "splashes 2 to 4 hidden")
	truthy(pool.made[LOOK.Streak] == 7 and pool.made[LOOK.Splash] == 4 and pool.made[LOOK.Drop] == 3, "the counts")
	local none = RainPool.reconcile(pool, {})
	truthy(#none.make == 0 and #none.show == 0 and #none.hide == 10, "none: every shown slot hidden")
end)

-- the real config over open, flat ground: every rect's highest surface is the ground
local GROUND = 0 -- the tests' ground height
local EYE = 5 -- studs: the tests' camera above it

test("WeatherConfig.Street over open ground: the carriers a camera holds, and a replan's changes", function()
	local cfg = WeatherConfig.Street
	local function flat(_x0: number, _z0: number, _x1: number, _z1: number): number?
		return GROUND
	end
	local fall = RainPool.fall(WIND, LEAN)
	local function plan(camera: Vec3): { Carrier }
		local boxes, dropped = RainPlan.plan(camera, flat, fall, cfg)
		truthy(dropped == 0, "nothing dropped over open ground")
		local out: { Carrier } = {}
		for _, b in boxes do
			table.insert(out, RainPool.fromBox(b, cfg))
		end
		return out
	end
	local pool = RainPool.new()
	local camera = { X = 0, Y = GROUND + EYE, Z = 0 }
	local first = RainPool.reconcile(pool, plan(camera))
	local shown = #first.show
	truthy(shown > 0 and shown <= cfg.maxBoxes, "within the cap")
	truthy(#first.make == shown and count(first.make, LOOK.Drop) == 0, "a fresh pool makes every one, no drops")
	local moved = { X = camera.X + cfg.replan, Y = camera.Y, Z = camera.Z }
	truthy(RainPlan.moved(camera, moved, cfg), "a replan step away replans")
	local second = RainPool.reconcile(pool, plan(moved))
	local nearStreaks = 0 -- a near streak is near.cell * cos(lean) wide along up
	for _, s in first.show do
		local isNear = math.abs(s.carrier.size.Y - cfg.near.cell * math.cos(math.rad(LEAN))) < TOL
		nearStreaks += if s.look == LOOK.Streak and isNear then 1 else 0
	end
	print(
		string.format(
			"      open ground: %d near and %d far streaks, %d splashes, %d drops (%d carriers);"
				.. " a replan %g studs on makes %d, hides %d",
			nearStreaks,
			countShown(first.show, LOOK.Streak) - nearStreaks,
			countShown(first.show, LOOK.Splash),
			countShown(first.show, LOOK.Drop),
			shown,
			cfg.replan,
			#second.make,
			#second.hide
		)
	)
	for _, look in { LOOK.Streak, LOOK.Splash, LOOK.Drop } do
		local was, now = countShown(first.show, look), countShown(second.show, look)
		truthy(count(second.make, look) == math.max(0, now - was), `{look}: a replan makes only past those it had`)
		truthy(count(second.hide, look) == math.max(0, was - now), `{look}: and hides only those past what it needs`)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("rainpool: " .. table.concat(failed, ", "))
end
