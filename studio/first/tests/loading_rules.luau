--!strict
-- Offline tests for the loading screen's rules (studio/first/LoadingRules.luau), on the repo's Kit.Loading: the ready
-- rule (loaded and a Humanoid that stands on a floor or sits in a seat), the wordmark's box (its sizes from Kit at the
-- reference height, centred on a desktop, a phone's landscape and a phone's portrait screen, and inside MarkWidth of a
-- narrow one) and the glow's plates. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/first/tests/loading_rules.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by studio/player/tests/kit_arg.luau). It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../player/tests/kit_arg").load(...)
local LoadingRules = require("../LoadingRules")

local L = Kit.Loading
local MARKS: LoadingRules.Marks = {
	korean = L.KoreanTextSize,
	latin = L.LatinTextSize,
	gap = L.LineGap,
	aspect = L.MarkAspect,
	markWidth = L.MarkWidth,
	referenceHeight = L.ReferenceHeight,
	drawScale = L.DrawScale,
}
-- Screens, px: the Play window the look round measured, a desktop, a phone held sideways and held upright (the
-- devices' own sizes, not Kit values).
local PLAY, DESKTOP, PHONE_WIDE, PHONE_TALL = { 1115, 658 }, { 1920, 1080 }, { 844, 390 }, { 390, 844 }
local EPSILON = 1e-6 -- float slack in a comparison

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local err: string? = nil
	local ok = xpcall(fn, function(e: unknown)
		err = tostring(e)
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > EPSILON then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

local function ready(loaded: boolean, hasHumanoid: boolean, onFloor: boolean, seated: boolean): boolean
	return LoadingRules.ready({ loaded = loaded, hasHumanoid = hasHumanoid, onFloor = onFloor, seated = seated })
end

local function rectOn(screen: { number }): LoadingRules.Rect
	local r = LoadingRules.onScreen(MARKS, screen[1], screen[2])
	assert(r ~= nil, "no box on a laid-out screen")
	return r
end

test("standing on a floor: ready", function()
	eq(ready(true, true, true, false), true, "loaded, on a floor")
end)

test("seated in the air: ready", function()
	eq(ready(true, true, false, true), true, "loaded, seated, FloorMaterial Air")
	eq(ready(true, true, true, true), true, "loaded, seated, on a floor")
end)

test("in the air, not seated: not ready", function()
	eq(ready(true, true, false, false), false, "loaded, falling")
end)

test("not loaded: not ready", function()
	eq(ready(false, true, true, false), false, "on a floor")
	eq(ready(false, true, false, true), false, "seated")
end)

test("no humanoid: not ready", function()
	eq(ready(true, false, false, false), false, "no humanoid")
	eq(ready(true, false, true, true), false, "no humanoid, whatever the floor and seat say")
end)

test("the box holds the two lines and the gap, MarkAspect wide", function()
	local w, h = LoadingRules.box(MARKS)
	near(h, L.KoreanTextSize + L.LineGap + L.LatinTextSize, "box height")
	near(w, h * L.MarkAspect, "box width")
	local k, l = LoadingRules.lineCentres(MARKS)
	near(k - L.KoreanTextSize / 2, 0, "달빛's band at the box's top")
	near(l + L.LatinTextSize / 2, h, "MOONLIGHT's band at the box's bottom")
	near((l - L.LatinTextSize / 2) - (k + L.KoreanTextSize / 2), L.LineGap, "LineGap between the bands")
end)

test("at the reference height the lines are Kit's sizes", function()
	local r = rectOn({ L.ReferenceHeight * 2, L.ReferenceHeight })
	local _, h = LoadingRules.box(MARKS)
	near(r.height, h, "box height at ReferenceHeight on a wide screen")
	near(r.height * L.KoreanTextSize / h, L.KoreanTextSize, "달빛's band")
	near(r.height * L.LatinTextSize / h, L.LatinTextSize, "MOONLIGHT's band")
end)

test("the box is centred on every screen", function()
	for _, screen in { PLAY, DESKTOP, PHONE_WIDE, PHONE_TALL } do
		local r = rectOn(screen)
		local at = screen[1] .. "x" .. screen[2]
		near(r.left + r.width / 2, screen[1] / 2, "middle x on " .. at)
		near(r.top + r.height / 2, screen[2] / 2, "middle y on " .. at)
		truthy(r.left >= 0 and r.top >= 0, "inside the screen on " .. at)
	end
end)

test("the box takes the spec's share of a wide screen's height", function()
	for _, screen in { PLAY, DESKTOP, PHONE_WIDE } do
		local r = rectOn(screen)
		local _, h = LoadingRules.box(MARKS)
		near(r.height / screen[2], h / L.ReferenceHeight, "height share on " .. screen[1] .. "x" .. screen[2])
	end
end)

test("a narrow screen shrinks the box to MarkWidth of its width", function()
	local r = rectOn(PHONE_TALL)
	near(r.width, L.MarkWidth * PHONE_TALL[1], "box width on the upright phone")
	for _, screen in { PLAY, DESKTOP, PHONE_WIDE } do
		truthy(rectOn(screen).width <= L.MarkWidth * screen[1] + EPSILON, "within MarkWidth on " .. screen[1])
	end
end)

test("the scale makes up DrawScale", function()
	local s = LoadingRules.fit(MARKS, PLAY[1], PLAY[2])
	assert(s ~= nil, "a scale on a laid-out screen")
	near(s * L.DrawScale, PLAY[2] / L.ReferenceHeight, "drawn size times the scale")
end)

test("no size: no scale and no box", function()
	eq(LoadingRules.fit(MARKS, 0, 0), nil, "fit")
	eq(LoadingRules.onScreen(MARKS, PLAY[1], 0), nil, "onScreen")
end)

test("ink width from TextBounds, in either space", function()
	local band = L.LatinTextSize
	near(LoadingRules.inkWidth(300, 60, band), 5 * band, "a line five bands wide")
	near(LoadingRules.inkWidth(600, 120, band), 5 * band, "the same at twice the scale")
	eq(LoadingRules.inkWidth(0, 0, band), 0, "not laid out")
end)

test("the glow's plates step out to the reach round the ink", function()
	local ink, band, reach, layers = 200, L.KoreanTextSize, L.KoreanGlow, L.GlowLayers
	local lastW, lastH = ink, band
	for layer = 1, layers do
		local w, h = LoadingRules.glowPlate(ink, band, reach, layer, layers)
		truthy(w > lastW and h > lastH, "plate " .. layer .. " wider than the one inside it")
		near(w - ink, h - band, "plate " .. layer .. " as far past the ink on every side")
		lastW, lastH = w, h
	end
	near(lastW, ink + 2 * reach, "the outer plate at the reach")
end)

test("the glow's plates stack to the peak", function()
	for _, peak in { L.KoreanGlowPeak, L.LatinGlowPeak } do
		local t = LoadingRules.glowTransparency(peak, L.GlowLayers)
		near(1 - t ^ L.GlowLayers, peak, "stacked opacity")
		truthy(1 - t < peak, "each plate fainter than the stack")
	end
end)

test("arrival keeps the Kit dissolve unless reduced motion is on", function()
	eq(LoadingRules.fadeTime(L.FadeTime, false), L.FadeTime, "ordinary fade")
	eq(LoadingRules.fadeTime(L.FadeTime, true), 0, "no fade")
end)

test("bootstrap is the same Kit.Loading source", function()
	local bootstrap = require("../KitLoading")()
	for key, value in bootstrap do
		eq(L[key], value, tostring(key))
	end
end)

-- Each step resumes the real worker once. Timeouts run independently while
-- the worker is suspended in the HUD require, just as on the client.
local function lifecycle(block: string, reduced: boolean)
	local now, mounts, shows, fades, closes = 0, 0, 0, 0, 0
	local timers: { { at: number, fire: () -> () } } = {}
	local resume = function() end
	local duration = LoadingRules.fadeTime(L.FadeTime, reduced)
	LoadingRules.run({
		now = function()
			return now
		end,
		after = function(delay, fn)
			table.insert(timers, { at = now + delay, fire = fn })
		end,
		spawn = function(fn)
			local worker = coroutine.create(fn)
			resume = function()
				if coroutine.status(worker) == "suspended" then
					local ok, message = coroutine.resume(worker)
					if not ok then
						error(tostring(message))
					end
				end
			end
			resume()
		end,
		step = function()
			coroutine.yield()
		end,
		playerGui = function()
			return block ~= "gui" or now >= L.MaxWait
		end,
		mount = function()
			mounts += 1
		end,
		loaded = function()
			return block ~= "game" or now >= L.MaxWait
		end,
		load = function()
			if block == "require" then
				coroutine.yield()
			end
			if block == "error" then
				error("require failed")
			end
			return block ~= "missing"
		end,
		show = function()
			shows += 1
			return duration + L.HoldTime
		end,
		ready = function()
			return ready(true, true, block == "floor", block == "seat" or now >= L.MaxWait)
		end,
		fade = function()
			fades += 1
			return duration
		end,
		destroy = function()
			closes += 1
		end,
		report = function() end,
	}, L.MaxWait)
	local function advance(at: number)
		now = at
		for _, timer in timers do
			if timer.at <= now then
				timer.fire()
			end
		end
	end
	eq(mounts, if block == "gui" then 0 else 1, "mount")
	if block == "floor" or block == "seat" then
		resume()
		eq(fades, 0, "held")
		advance(duration + L.HoldTime)
		resume()
		eq(fades, 1, "fade starts")
		eq(closes, if reduced then 1 else 0, "reduced motion closes immediately")
		advance(duration + L.HoldTime + duration)
		eq(closes, 1, "fade deadline without a completion event")
	elseif block == "missing" or block == "error" then
		eq(closes, 1, "failed startup")
	end
	if block == "race" then
		now = L.MaxWait
		resume()
	end
	advance(L.MaxWait)
	eq(closes, 1, "independent timeout")
	resume()
	eq(closes, 1, "no duplicate teardown")
	eq(mounts, if block == "gui" then 0 else 1, "late GUI")
	eq(shows, if block == "seat" or block == "floor" or block == "race" then 1 else 0, "late wordmark")
	eq(fades, if block == "seat" or block == "floor" then 1 else 0, "late readiness")
end

for _, stage in { "gui", "game", "require", "error", "missing", "race", "seat", "floor" } do
	test("loading lifetime: " .. stage, function()
		lifecycle(stage, stage == "seat")
	end)
end

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("loading_rules: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
