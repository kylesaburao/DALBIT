-- Offline tests for the tipsy level machine (6b3-D: the pure module studio/player/client/Tipsy.luau on the repo's
-- Kit.Food.Tipsy; contract C5, docs/detail-notes/6b/6b3-c5-tipsy.md). Kit comes in as source text with the stubs'
-- host (studio/npc/tests/kitload.luau loads it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/tipsy.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. Time is driven exactly: every
-- `at` is a number of seconds, the window and the period Kit's. The shot counts the user gave (3, 2, 2, 1; a soju shot 1, a beer or somaek 2) are written out here on
-- purpose: they are the spec the Kit values must keep.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../build/Plan"))
local Tipsy = require("../client/Tipsy")
local MenuData = require("../../services/ReplicatedStorage/DalbitFood/MenuData")

local R: Tipsy.Rules = Kit.Food.Tipsy
local WINDOW, PERIOD = R.QuickWindow, R.DecayPeriod
local SLOW = WINDOW + 1 -- seconds between drinks outside the quick window
local KIND = "Glass" -- the held kind on an event (not read by Tipsy)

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

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- one whole drink of `item` at `at` (no drink id: a swig or a glass in one event)
local function drink(s: Tipsy.State, item: string, at: number, servings: number?, id: string?): (number, number)
	return Tipsy.drink(s, R, Tipsy.event(R, KIND, item, at, servings, id))
end

-- `n` soju shots, SLOW apart from `t0`; the time of the last
local function shotsSlow(s: Tipsy.State, n: number, t0: number): number
	local t = t0
	for i = 1, n do
		t = t0 + (i - 1) * SLOW
		drink(s, "Soju", t)
	end
	return t
end

test("Kit.Food.Tipsy keeps the user's numbers", function()
	eq(#R.Steps, 4, "four levels")
	eq(Tipsy.threshold(R, 1), 3, "level 1 at 3 shots")
	eq(Tipsy.threshold(R, 2), 5, "level 2 two more")
	eq(Tipsy.threshold(R, 3), 7, "level 3 two more")
	eq(Tipsy.threshold(R, 4), 8, "level 4 one more")
	eq(R.Shots.Soju, 1, "a soju shot counts 1")
	eq(R.Shots.Beer, 2, "a beer counts 2")
	eq(R.Shots.Somaek, 2, "a somaek counts 2")
	eq(WINDOW, 30, "the quick window is 30 s")
	eq(R.QuickFactor, 1.5, "a quick drink counts 1.5")
	eq(PERIOD, 180, "a level fades in 3 min")
	eq(R.DropMargin, 0.5, "a drop leaves the shots half a shot under the next level")
	for item, shots in R.Shots do
		if R.DropMargin >= shots then
			error("DropMargin is not under " .. item .. "'s shots")
		end
	end
	eq(table.concat(R.Names, ","), "TIPSY,MERRY,WOBBLY,SPINNING", "the level names")
	eq(R.ReduceMotion, Kit.Motion.ReduceMotion, "REDUCE MOTION is the settings' attribute")
	if R.LevelAttribute == Kit.Food.Eat.LevelAttribute then
		error("the level attribute must not be the food models' Level")
	end
	for name in R.MotionEffects do
		if (R.Effects :: any)[name] == nil then
			error("MotionEffects names an effect Effects has no gate for: " .. name)
		end
	end
end)

test("every Shots item is a menu drink, and the menu's non-alcoholic drinks are not listed", function()
	local drinks = {}
	for _, it in MenuData.items do
		if it.class == "Drink" then
			drinks[it.key] = true
		end
	end
	for item in R.Shots do
		eq(drinks[item], true, item .. " is a menu drink")
	end
	for _, soft in { "BarleyTea", "Halo", "Moonwater", "LightstickSoda" } do
		eq(drinks[soft], true, soft .. " is on the menu")
		eq(Tipsy.shotsFor(R, soft), 0, soft .. " counts nothing")
	end
end)

test("a new drinker is sober, with no effects and no drop to come", function()
	local s = Tipsy.new()
	eq(Tipsy.settle(s, R, 0), 0, "level")
	eq(Tipsy.nextDrop(s, R, 0), nil, "no drop")
	eq(Tipsy.name(R, 0), nil, "no name at 0")
	for name, on in Tipsy.effects(R, 0, false) :: any do
		eq(on, false, name .. " off when sober")
	end
end)

test("thresholds: 3, 5, 7 and 8 soju shots reach levels 1 to 4", function()
	local s = Tipsy.new()
	local want = { 0, 0, 1, 1, 2, 2, 3, 4 }
	for i, level in want do
		local got = drink(s, "Soju", (i - 1) * SLOW)
		eq(got, level, "after " .. i .. " shots")
	end
	eq(Tipsy.name(R, 1), "TIPSY", "level 1's name")
	eq(Tipsy.name(R, 4), "SPINNING", "level 4's name")
end)

test("a beer or somaek counts 2 shots", function()
	local s = Tipsy.new()
	local level, counted = drink(s, "Beer", 0)
	eq(level, 0, "one beer: 2 shots")
	near(counted, 2, "a beer counts 2")
	eq(drink(s, "Soju", SLOW), 1, "a beer and a shot reach TIPSY")
	local t = Tipsy.new()
	drink(t, "Somaek", 0)
	eq(drink(t, "Somaek", SLOW), 1, "two somaek: 4 shots")
	near(t.shots, 4, "two somaek's shots")
end)

test("the quick window: a drink within 30 s counts 1.5, at exactly 30 s too, past it 1", function()
	local s = Tipsy.new()
	local _, first = drink(s, "Soju", 0)
	near(first, 1, "the first drink is never quick")
	local _, quick = drink(s, "Soju", WINDOW)
	near(quick, 1.5, "at the window's end")
	local _, slow = drink(s, "Soju", 2 * WINDOW + 1)
	near(slow, 1, "just past the window")
	local b = Tipsy.new()
	drink(b, "Soju", 0)
	local level, beer = drink(b, "Beer", 10)
	near(beer, 3, "a quick beer counts 3")
	eq(level, 1, "a shot and a quick beer: 4 shots, TIPSY")
	local fast = Tipsy.new()
	drink(fast, "Soju", 0)
	drink(fast, "Soju", 5)
	eq(drink(fast, "Soju", 10), 1, "a fast round of three: 1 + 1.5 + 1.5 = 4 shots")
	near(fast.shots, 4, "the fast round's shots")
end)

test("sips of one drink share its factor, and only its first sip is measured", function()
	-- a beer in five sips 1 s apart: 2 shots, not quick; then a soju glass in two sips 10 s later: quick, 1.5
	local s = Tipsy.new()
	local per = R.Shots.Beer / 5
	for i = 0, 4 do
		local _, c = Tipsy.drink(s, R, { kind = KIND, shots = per, at = i, drink = "beer#1" })
		near(c, per, "beer sip " .. i .. " is not quick")
	end
	near(s.shots, 2, "the beer counts 2")
	local half = R.Shots.Soju / 2
	for i = 0, 1 do
		local _, c = Tipsy.drink(s, R, { kind = KIND, shots = half, at = 14 + i, drink = "glass#1" })
		near(c, half * R.QuickFactor, "soju sip " .. i .. " is quick")
	end
	near(s.shots, 3.5, "a beer and a quick shot")
	-- a slow glass: its first sip past the window, its second sip 2 s later is still not quick
	for i = 0, 1 do
		local _, c = Tipsy.drink(s, R, { kind = KIND, shots = half, at = 15 + SLOW + 2 * i, drink = "glass#2" })
		near(c, half, "slow sip " .. i)
	end
end)

test("non-alcoholic drinks count nothing and touch neither clock", function()
	local s = Tipsy.new()
	local t = shotsSlow(s, 3, 0)
	eq(Tipsy.settle(s, R, t), 1, "TIPSY")
	for _, item in { "Water", "Halo", "BarleyTea", "Moonwater" } do
		local level, counted = drink(s, item, t + PERIOD - 10)
		eq(level, 1, item .. " leaves the level")
		eq(counted, 0, item .. " counts nothing")
	end
	eq(Tipsy.settle(s, R, t + PERIOD), 0, "a chaser does not hold the decay off")
	local q = Tipsy.new()
	drink(q, "Soju", 0)
	drink(q, "Water", WINDOW)
	local _, c = drink(q, "Soju", WINDOW + 10)
	near(c, 1, "water does not start the quick window")
end)

test("bad events are ignored", function()
	local s = Tipsy.new()
	for _, e in
		{ { shots = 0 / 0, at = 0 }, { shots = -1, at = 0 }, { shots = math.huge, at = 0 }, { shots = 1, at = 0 / 0 } }
	do
		local level, counted = Tipsy.drink(s, R, { kind = KIND, shots = e.shots, at = e.at })
		eq(level, 0, "level")
		eq(counted, 0, "counted")
	end
	eq(Tipsy.shotsFor(R, "Soju", 0), 0, "no servings")
	eq(Tipsy.shotsFor(R, "Soju", 0 / 0), 0, "NaN servings")
	near(Tipsy.shotsFor(R, "Beer", 0.5), 1, "half a beer")
end)

test("decay: one level per 3 min, the shots left near the top of the new level, one drink back up", function()
	local s = Tipsy.new()
	local t = shotsSlow(s, 6, 0) -- 6 shots: MERRY, one toward WOBBLY
	eq(Tipsy.settle(s, R, t), 2, "MERRY")
	eq(Tipsy.nextDrop(s, R, t), t + PERIOD, "the next drop")
	eq(Tipsy.settle(s, R, t + PERIOD - 0.001), 2, "just before a period")
	eq(Tipsy.settle(s, R, t + PERIOD), 1, "one period: TIPSY")
	near(s.shots, Tipsy.threshold(R, 2) - R.DropMargin, "the shots just under MERRY's threshold")
	eq(Tipsy.nextDrop(s, R, t + PERIOD), t + 2 * PERIOD, "each drop starts the next period")
	eq(drink(s, "Soju", t + PERIOD + 1), 2, "one more shot: straight back to MERRY")
end)

test(
	"the drop from TIPSY to sober leaves shots under TIPSY; one drink is back up, one more period clears them",
	function()
		local s = Tipsy.new()
		local t = shotsSlow(s, 3, 0)
		eq(Tipsy.settle(s, R, t + PERIOD), 0, "one period: sober")
		near(s.shots, Tipsy.threshold(R, 1) - R.DropMargin, "the shots just under TIPSY's threshold")
		eq(Tipsy.nextDrop(s, R, t + PERIOD), t + 2 * PERIOD, "a drop still to come")
		local back = Tipsy.new()
		local tb = shotsSlow(back, 3, 0)
		Tipsy.settle(back, R, tb + PERIOD)
		eq(drink(back, "Soju", tb + PERIOD + 1), 1, "one shot after the drop: TIPSY again")
		eq(Tipsy.settle(s, R, t + 2 * PERIOD), 0, "another period sober")
		near(s.shots, 0, "cleared")
		eq(Tipsy.nextDrop(s, R, t + 2 * PERIOD), nil, "nothing left to drop")
		local u = Tipsy.new()
		shotsSlow(u, 2, 0)
		Tipsy.settle(u, R, SLOW + PERIOD)
		near(u.shots, 0, "shots below TIPSY clear after a period")
		eq(Tipsy.nextDrop(u, R, SLOW + PERIOD), nil, "sober again")
	end
)

test("reaching SPINNING and decaying all the way down, stepwise and in one late settle", function()
	local s = Tipsy.new()
	local t = 0
	for i = 0, 9 do -- ten quick shots: far past the top
		t = i * 2
		drink(s, "Soju", t)
	end
	eq(Tipsy.settle(s, R, t), 4, "SPINNING")
	near(s.shots, Tipsy.threshold(R, 4), "shots stop at the top threshold")
	for level = 3, 0, -1 do
		local at = t + (4 - level) * PERIOD
		eq(Tipsy.settle(s, R, at - 0.001), level + 1, "before drop to " .. level)
		eq(Tipsy.settle(s, R, at), level, "drop to " .. level)
	end
	eq(Tipsy.nextDrop(s, R, t + 4 * PERIOD), t + 5 * PERIOD, "sober, the shots under TIPSY still to clear")
	eq(Tipsy.settle(s, R, t + 5 * PERIOD), 0, "still sober")
	eq(Tipsy.nextDrop(s, R, t + 5 * PERIOD), nil, "cleared: no more drops")
	local late = Tipsy.new()
	for i = 0, 9 do
		drink(late, "Soju", i * 2)
	end
	eq(Tipsy.settle(late, R, t + 3 * PERIOD + 1), 1, "three periods in one settle: TIPSY")
	eq(Tipsy.settle(late, R, t + 60 * PERIOD), 0, "an hour later: sober")
end)

test("a drink restarts the decay period", function()
	local s = Tipsy.new()
	local t = shotsSlow(s, 3, 0)
	drink(s, "Water", t + 100)
	drink(s, "Soju", t + PERIOD - 1)
	eq(Tipsy.settle(s, R, t + PERIOD), 1, "the clock restarted at the shot")
	eq(Tipsy.nextDrop(s, R, t + PERIOD), t + 2 * PERIOD - 1, "from the last shot")
end)

-- A glass the sender never empties (each sip still a counted share of a beer glass under one drink id) holds the level
-- for as long as the sips come under a period apart: each counted sip restarts the decay clock (the user's rule, a
-- period "without a counted drink"). Once the sips stop, the level walks to sober one level per period from the last.
test("sips of one glass under a period apart hold the level; after the last, one level per period to sober", function()
	local s = Tipsy.new()
	local share = 1 / Kit.Food.Eat.Sips.BeerGlass -- one sip's share of a full beer glass
	local gap = PERIOD / 2 -- sips well inside a period, well outside the quick window
	local sips = 4 * #R.Steps * Kit.Food.Eat.Sips.BeerGlass -- far more sips than any glass gives
	local at = 0
	for i = 1, sips do
		at = (i - 1) * gap
		Tipsy.feed(s, R, Tipsy.event(R, KIND, "Beer", at, share, "glass"))
		eq(Tipsy.nextDrop(s, R, at), at + PERIOD, "sip " .. i .. " restarts the period")
	end
	local top = Tipsy.maxLevel(R)
	eq(s.level, top, "held at the top while the sips come")
	local last = at
	for level = top - 1, 0, -1 do
		local due = last + (top - level) * PERIOD
		eq(Tipsy.tick(s, R, due - 0.001), level + 1, "no drop before " .. due)
		eq(Tipsy.tick(s, R, due), level, "one level down at " .. due)
	end
	local cleared = last + (top + 1) * PERIOD
	eq(Tipsy.nextDrop(s, R, last + top * PERIOD), cleared, "the sober remainder clears a period later")
	Tipsy.tick(s, R, cleared)
	eq(Tipsy.nextDrop(s, R, cleared), nil, "nothing left to drop")
end)

test("effects: each at its level gate", function()
	local want = {
		[0] = {},
		[1] = { Cheeks = true },
		[2] = { Cheeks = true, Hiccups = true, Sway = true },
		[3] = { Cheeks = true, Hiccups = true, Sway = true, Blur = true, Walk = true },
		[4] = { Cheeks = true, Hiccups = true, Sway = true, Blur = true, Walk = true, Swirl = true },
	}
	for level, on in want do
		local fx = Tipsy.effects(R, level, false) :: any
		for name in R.Effects :: any do
			eq(fx[name], on[name] == true, "level " .. level .. " " .. name)
		end
	end
end)

test("REDUCE MOTION turns off the sway, blur and swirl; the cheeks, hiccups and walk stay", function()
	local fx = Tipsy.effects(R, 4, true)
	eq(fx.Sway, false, "sway off")
	eq(fx.Blur, false, "blur off")
	eq(fx.Swirl, false, "swirl off")
	eq(fx.Cheeks, true, "cheeks stay")
	eq(fx.Hiccups, true, "hiccups stay")
	eq(fx.Walk, true, "the walk stays")
	local two = Tipsy.effects(R, 2, true)
	eq(two.Sway, false, "no sway at MERRY either")
	eq(two.Hiccups, true, "MERRY's hiccups stay")
end)

test("feed reports a change only when the level moves, and an ignored event changes nothing", function()
	local s = Tipsy.new()
	local changes = 0
	for i = 1, Tipsy.threshold(R, 1) do
		local level, changed, counted = Tipsy.feed(s, R, Tipsy.event(R, KIND, "Soju", (i - 1) * SLOW))
		eq(counted, 1, "a slow soju shot counts 1")
		if changed then
			changes += 1
			eq(level, 1, "the change is to TIPSY")
		end
	end
	eq(changes, 1, "one change on the way to TIPSY")
	eq(s.level, 1, "the reported level")
	local level, changed, counted = Tipsy.feed(s, R, { kind = KIND, shots = -1, at = 3 * SLOW })
	eq(level, 1, "still TIPSY")
	eq(changed, false, "no change")
	eq(counted, 0, "ignored")
end)

test(
	"the tracker's drop timer: tick at each nextDrop walks WOBBLY down to sober, a margin under each next level",
	function()
		local s = Tipsy.new()
		local t = 0
		for i = 1, Tipsy.threshold(R, 3) do
			t = (i - 1) * SLOW
			Tipsy.feed(s, R, Tipsy.event(R, KIND, "Soju", t))
		end
		eq(s.level, 3, "WOBBLY")
		local at = Tipsy.nextDrop(s, R, t)
		for expected = 2, 0, -1 do
			assert(at ~= nil, "a drop to come at level " .. (expected + 1))
			local level, changed = Tipsy.tick(s, R, at - 0.001)
			eq(changed, false, "nothing before the drop")
			eq(level, expected + 1, "the level before the drop")
			level, changed = Tipsy.tick(s, R, at)
			eq(changed, true, "the drop is a change")
			eq(level, expected, "one level down")
			near(s.shots, Tipsy.threshold(R, expected + 1) - R.DropMargin, "DropMargin under the next level")
			at = Tipsy.nextDrop(s, R, at)
		end
		assert(at ~= nil, "the sober remainder still clears")
		local level, changed = Tipsy.tick(s, R, at)
		eq(level, 0, "sober")
		eq(changed, false, "clearing the remainder is no change of level")
		eq(Tipsy.nextDrop(s, R, at), nil, "no timer left")
	end
)

test("a drink between drops restarts the timer and is reported once", function()
	local s = Tipsy.new()
	local t = 0
	for i = 1, Tipsy.threshold(R, 2) do
		t = (i - 1) * SLOW
		Tipsy.feed(s, R, Tipsy.event(R, KIND, "Soju", t))
	end
	local half = t + PERIOD / 2
	local level, changed = Tipsy.feed(s, R, Tipsy.event(R, KIND, "Beer", half))
	eq(level, 3, "a beer on MERRY reaches WOBBLY")
	eq(changed, true, "reported")
	eq(Tipsy.nextDrop(s, R, half), half + PERIOD, "the period starts at the drink")
	level, changed = Tipsy.tick(s, R, t + PERIOD)
	eq(changed, false, "the old drop time passes with no drop")
end)

test("a late event: tick at now reports the drops already due before the next drop is timed", function()
	local s = Tipsy.new()
	for i = 1, Tipsy.threshold(R, 2) do
		Tipsy.feed(s, R, Tipsy.event(R, KIND, "Soju", (i - 1) * SLOW))
	end
	eq(s.level, 2, "MERRY")
	local now = (Tipsy.threshold(R, 2) - 1) * SLOW + PERIOD -- one period after the last drink
	local level, changed = Tipsy.tick(s, R, now)
	eq(changed, true, "the due drop is reported")
	eq(level, 1, "TIPSY")
	eq(Tipsy.nextDrop(s, R, now), now + PERIOD, "the next drop a period on")
end)

test(
	"the wobbly walk's speed is its stride over its cycle, the default walk's stride speed, scaled by the rig",
	function()
		local W = R.Walk
		near(W.Stride, Kit.ClubLife.WalkStride * W.Cycle, "Stride is WalkStride x Cycle (build_anims' WALK_STRIDE)")
		near(Tipsy.walkSpeed(R), W.Stride / W.Cycle, "stride / cycle")
		near(Tipsy.walkSpeed(R), Kit.ClubLife.WalkStride, "the default walk's stride speed at rate 1")
		near(Tipsy.walkSpeed(R, 2), 2 * W.Stride / W.Cycle, "a rig twice as tall walks twice as fast")
		near(Tipsy.walkSpeed(R, 0), Tipsy.walkSpeed(R), "a bad scale is 1")
		near(Tipsy.walkSpeed(R, 0 / 0), Tipsy.walkSpeed(R), "a NaN scale is 1")
		eq(Tipsy.heightScale(R, W.Hip), 1, "a rig of Hip is scale 1")
		near(Tipsy.heightScale(R, 2 * W.Hip), 2, "twice the hip height")
		eq(Tipsy.heightScale(R, 0), 1, "no hip height: 1")
		near(Tipsy.walkRate(R, Tipsy.walkSpeed(R, 1.5), 1.5), 1, "rate 1 at the tipsy speed")
		near(Tipsy.walkRate(R, Tipsy.walkSpeed(R) * Kit.Player.SprintScale), Kit.Player.SprintScale, "sprint's rate")
		eq(Tipsy.walkRate(R, 0), 0, "standing still: rate 0")
	end
)

test("hiccups come every MinGap to MaxGap seconds", function()
	local H = R.Hiccup
	assert(H.MinGap > 0 and H.MinGap <= H.MaxGap, "Kit: 0 < MinGap <= MaxGap")
	near(Tipsy.hiccupGap(R, 0), H.MinGap, "u 0")
	near(Tipsy.hiccupGap(R, 1), H.MaxGap, "u 1")
	near(Tipsy.hiccupGap(R, 0.5), (H.MinGap + H.MaxGap) / 2, "u 0.5")
	near(Tipsy.hiccupGap(R, 2), H.MaxGap, "clamped above")
	near(Tipsy.hiccupGap(R, 0 / 0), H.MinGap, "NaN is the shortest gap")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tipsy tests failed: " .. table.concat(failed, "; "))
end
