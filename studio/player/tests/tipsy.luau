--!strict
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
local WINDOW, PERIOD, SETTLE = R.QuickWindow, R.DecayPeriod, R.SettlePeriod
local SLOW = WINDOW + 1 -- seconds between drinks outside the quick window
-- seconds between the sips of one round: under a period, so the round holds the decay off, and sharing one drink id,
-- so every sip keeps the round's first factor (1 from sober). The way to add shots at face value from TIPSY up: with
-- QuickWindow at DecayPeriod, separate drinks past the quick window come after a drop there
local STEADY = PERIOD / 2
local ROUND = "round" -- the drink id one round's sips share
local KIND = "Glass" -- the held kind on an event (not read by Tipsy)

local passed, failed = 0, {}

local function test(name: string, fn: () -> ...unknown)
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

-- `n` soju shots as one round's sips, STEADY apart from `t0` (at face value from sober); the time of the last
local function shotsSteady(s: Tipsy.State, n: number, t0: number): number
	local t = t0
	for i = 1, n do
		t = t0 + (i - 1) * STEADY
		drink(s, "Soju", t, nil, ROUND)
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
	eq(PERIOD, 30, "a level wears off in 30 s")
	eq(SETTLE, 90, "shots below TIPSY fade after about 90 s")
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
		local got = drink(s, "Soju", (i - 1) * STEADY, nil, ROUND)
		eq(got, level, "after " .. i .. " shots")
	end
	eq(Tipsy.name(R, 1), "TIPSY", "level 1's name")
	eq(Tipsy.name(R, 4), "SPINNING", "level 4's name")
end)

test("a beer or somaek counts 2 shots", function()
	local s = Tipsy.new()
	local level, counted = drink(s, "Beer", 0, nil, ROUND)
	eq(level, 0, "one beer: 2 shots")
	near(counted, 2, "a beer counts 2")
	eq(drink(s, "Soju", STEADY, nil, ROUND), 1, "a beer and a shot reach TIPSY")
	local t = Tipsy.new()
	drink(t, "Somaek", 0, nil, ROUND)
	eq(drink(t, "Somaek", STEADY, nil, ROUND), 1, "two somaek: 4 shots")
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
	local t = shotsSteady(s, 3, 0)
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

test("decay: one level per DecayPeriod, the shots left near the top of the new level, one drink back up", function()
	local s = Tipsy.new()
	local t = shotsSteady(s, 6, 0) -- 6 shots: MERRY, one toward WOBBLY
	eq(Tipsy.settle(s, R, t), 2, "MERRY")
	eq(Tipsy.nextDrop(s, R, t), t + PERIOD, "the next drop")
	eq(Tipsy.settle(s, R, t + PERIOD - 0.001), 2, "just before a period")
	eq(Tipsy.settle(s, R, t + PERIOD), 1, "one period: TIPSY")
	near(s.shots, Tipsy.threshold(R, 2) - R.DropMargin, "the shots just under MERRY's threshold")
	eq(Tipsy.nextDrop(s, R, t + PERIOD), t + 2 * PERIOD, "each drop starts the next period")
	eq(drink(s, "Soju", t + PERIOD + 1), 2, "one more shot: straight back to MERRY")
end)

test("the drop from TIPSY to sober clears the shots after a period", function()
	local s = Tipsy.new()
	local t = shotsSteady(s, Tipsy.threshold(R, 1), 0)
	eq(Tipsy.nextDrop(s, R, t), t + PERIOD, "TIPSY drops a period on")
	eq(Tipsy.settle(s, R, t + PERIOD), 0, "one period: sober")
	near(s.shots, 0, "cleared")
	eq(Tipsy.nextDrop(s, R, t + PERIOD), nil, "nothing left to drop")
end)

test("shots that never reached TIPSY clear at exactly SettlePeriod with no drinks, and not before", function()
	local u = Tipsy.new()
	local below = Tipsy.threshold(R, 1) - R.Shots.Soju
	local tu = shotsSteady(u, below, 0)
	eq(Tipsy.settle(u, R, tu), 0, "below TIPSY")
	eq(Tipsy.nextDrop(u, R, tu), tu + SETTLE, "they settle a SettlePeriod on")
	eq(Tipsy.settle(u, R, tu + PERIOD), 0, "still below TIPSY a period on")
	near(u.shots, below, "a period does not clear them")
	Tipsy.settle(u, R, tu + SETTLE - 0.001)
	near(u.shots, below, "just before SettlePeriod: still there")
	eq(Tipsy.nextDrop(u, R, tu + SETTLE - 0.001), tu + SETTLE, "the settle time holds")
	local level, changed = Tipsy.tick(u, R, tu + SETTLE)
	eq(level, 0, "sober")
	eq(changed, false, "level 0 throughout: nothing to report")
	near(u.shots, 0, "cleared at SettlePeriod")
	eq(Tipsy.nextDrop(u, R, tu + SETTLE), nil, "nothing left to settle")
	eq(u.clock, nil, "the clock stopped")
end)

test("one soju per DecayPeriod and a few seconds, past the quick window, reaches TIPSY on the third shot", function()
	local gap = math.max(WINDOW, PERIOD) + 5
	eq(gap > WINDOW, true, "past the quick window: each shot at face value")
	eq(gap >= PERIOD, true, "a reached level would drop between shots")
	eq(gap < SETTLE, true, "shots below TIPSY last from one to the next")
	local s = Tipsy.new()
	local want = Tipsy.threshold(R, 1) / R.Shots.Soju
	for i = 1, want do
		local level, counted = drink(s, "Soju", (i - 1) * gap)
		near(counted, R.Shots.Soju, "shot " .. i .. " is not quick")
		eq(level, if i < want then 0 else 1, "after shot " .. i)
	end
	eq(want, 3, "the third shot")
end)

test(
	"from TIPSY, with QuickWindow at DecayPeriod, a separate drink past the quick window comes after a drop",
	function()
		eq(WINDOW >= PERIOD, true, "the quick window reaches the decay period")
		local s = Tipsy.new()
		local t = shotsSteady(s, Tipsy.threshold(R, 1), 0)
		eq(Tipsy.settle(s, R, t), 1, "TIPSY")
		local level, counted = drink(s, "Soju", t + SLOW)
		near(counted, R.Shots.Soju, "past the window: not quick")
		eq(level, Tipsy.levelOf(R, R.Shots.Soju), "TIPSY wore off first: one shot from sober")
		eq(Tipsy.nextDrop(s, R, t + SLOW), t + SLOW + SETTLE, "that shot settles a SettlePeriod on")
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
	near(s.shots, 0, "sober and cleared")
	eq(Tipsy.nextDrop(s, R, t + 4 * PERIOD), nil, "no more drops")
	local late = Tipsy.new()
	for i = 0, 9 do
		drink(late, "Soju", i * 2)
	end
	eq(Tipsy.settle(late, R, t + 3 * PERIOD + 1), 1, "three periods in one settle: TIPSY")
	eq(Tipsy.settle(late, R, t + 60 * PERIOD), 0, "an hour later: sober")
end)

test("SPINNING with no drinks is sober at exactly 4 x DecayPeriod", function()
	local s = Tipsy.new()
	local top = Tipsy.maxLevel(R)
	local last = shotsSteady(s, Tipsy.threshold(R, top), 0)
	eq(Tipsy.settle(s, R, last), top, "SPINNING")
	local sober = last + top * PERIOD
	eq(Tipsy.tick(s, R, sober - 0.001), 1, "TIPSY just before")
	local level, changed = Tipsy.tick(s, R, sober)
	eq(level, 0, "sober at #Steps periods")
	eq(changed, true, "the drop to sober is reported")
	near(s.shots, 0, "no shots left")
	eq(Tipsy.nextDrop(s, R, sober), nil, "no drop to come")
	eq(s.clock, nil, "the decay clock stopped")
end)

test("a drink restarts the decay period", function()
	local s = Tipsy.new()
	local t = shotsSteady(s, 3, 0)
	drink(s, "Water", t + PERIOD / 3)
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
	local gap = STEADY -- sips well inside a period; one drink id, so they keep the first sip's factor
	local sips = 4 * #R.Steps * Kit.Food.Eat.Sips.BeerGlass -- far more sips than any glass gives
	local at = 0
	for i = 1, sips do
		at = (i - 1) * gap
		local level = Tipsy.feed(s, R, Tipsy.event(R, KIND, "Beer", at, share, "glass"))
		local period = if level > 0 then PERIOD else SETTLE -- below TIPSY the sips settle
		eq(Tipsy.nextDrop(s, R, at), at + period, "sip " .. i .. " restarts the period")
	end
	local top = Tipsy.maxLevel(R)
	eq(s.level, top, "held at the top while the sips come")
	local last = at
	for level = top - 1, 0, -1 do
		local due = last + (top - level) * PERIOD
		eq(Tipsy.tick(s, R, due - 0.001), level + 1, "no drop before " .. due)
		eq(Tipsy.tick(s, R, due), level, "one level down at " .. due)
	end
	eq(Tipsy.nextDrop(s, R, last + top * PERIOD), nil, "sober: nothing left to drop")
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
		local level, changed, counted = Tipsy.feed(s, R, Tipsy.event(R, KIND, "Soju", (i - 1) * STEADY, nil, ROUND))
		eq(counted, R.Shots.Soju, "a round's soju shot counts at face value")
		if changed then
			changes += 1
			eq(level, 1, "the change is to TIPSY")
		end
	end
	eq(changes, 1, "one change on the way to TIPSY")
	eq(s.level, 1, "the reported level")
	local level, changed, counted = Tipsy.feed(s, R, { kind = KIND, shots = -1, at = 3 * STEADY })
	eq(level, 1, "still TIPSY")
	eq(changed, false, "no change")
	eq(counted, 0, "ignored")
end)

test(
	"the tracker's drop timer: tick at each nextDrop walks WOBBLY down to sober, a margin under each next level, then none",
	function()
		local s = Tipsy.new()
		local t = 0
		for i = 1, Tipsy.threshold(R, 3) do
			t = (i - 1) * STEADY
			Tipsy.feed(s, R, Tipsy.event(R, KIND, "Soju", t, nil, ROUND))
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
			local left = if expected > 0 then Tipsy.threshold(R, expected + 1) - R.DropMargin else 0
			near(s.shots, left, "DropMargin under the next level; none once sober")
			at = Tipsy.nextDrop(s, R, at)
		end
		eq(at, nil, "sober: no timer left")
	end
)

test(
	"decayProgress: 1 just after a drink or a drop, draining to 0 at the drop; 0 when sober or with no drop",
	function()
		local s = Tipsy.new()
		local t = shotsSteady(s, Tipsy.threshold(R, 2), 0)
		local level = Tipsy.settle(s, R, t)
		local dropAt = Tipsy.nextDrop(s, R, t)
		assert(dropAt ~= nil, "a drop to come")
		near(Tipsy.decayProgress(R, level, dropAt, t), 1, "full just after the drink")
		near(Tipsy.decayProgress(R, level, dropAt, t + PERIOD / 4), 3 / 4, "a quarter of the period gone")
		near(Tipsy.decayProgress(R, level, dropAt, dropAt), 0, "empty at the drop")
		level = Tipsy.settle(s, R, dropAt)
		local following = Tipsy.nextDrop(s, R, dropAt)
		assert(following ~= nil, "a drop to come after the first")
		near(Tipsy.decayProgress(R, level, following, dropAt), 1, "full again just after the drop")
		near(Tipsy.decayProgress(R, level, following, dropAt - PERIOD), 1, "a clock behind: never past full")
		near(Tipsy.decayProgress(R, level, following, following + PERIOD), 0, "a clock ahead: never under empty")
		eq(Tipsy.decayProgress(R, 0, following, dropAt), 0, "sober: empty")
		eq(Tipsy.decayProgress(R, level, nil, dropAt), 0, "no drop to come: empty")
		eq(Tipsy.decayProgress(R, level, 0 / 0, dropAt), 0, "a NaN drop time: empty")
	end
)

-- the meter (Tipsy.amount) as the client reads it at `now`: the state's shots, level and next drop, the way the tracker
-- publishes them. Settles the state to `now`
local TOTAL = Tipsy.threshold(R, Tipsy.maxLevel(R))
local EPS = 1e-3 -- seconds either side of a drop to sample the meter's continuity
local function meter(s: Tipsy.State, now: number): number
	local level = Tipsy.settle(s, R, now)
	return Tipsy.amount(R, s.shots, level, Tipsy.nextDrop(s, R, now), now)
end

-- the meter at `now` on the shots, level and drop published at `at` (a client still reading the pre-drop attributes)
local function meterAsOf(s: Tipsy.State, at: number, now: number): number
	local copy = table.clone(s)
	local level = Tipsy.settle(copy, R, at)
	return Tipsy.amount(R, copy.shots, level, Tipsy.nextDrop(copy, R, at), now)
end

test("amount: 0 with no shots; rises at once by each counted drink's share of SPINNING's shots", function()
	local s = Tipsy.new()
	eq(meter(s, 0), 0, "sober, no shots: empty")
	eq(Tipsy.amount(R, 0, 0, nil, 0), 0, "no shots: empty")
	eq(Tipsy.amount(R, 0 / 0, 0, nil, 0), 0, "NaN shots: empty")
	local t = 0
	while s.shots < TOTAL do
		Tipsy.settle(s, R, t)
		local before = s.shots / TOTAL -- the undrained share: the drink restarts the clock
		assert(meter(s, t) <= before, "the meter never above the shots' share")
		local _, counted = drink(s, "Soju", t, nil, ROUND)
		assert(counted > 0, "the drink counted")
		near(meter(s, t), math.min(before + counted / TOTAL, 1), "up by the drink's share at " .. t)
		near(meter(s, t), s.shots / TOTAL, "the shots' share right after the drink")
		t += STEADY
	end
	near(meter(s, t - STEADY), 1, "full at SPINNING")
end)

test("amount: drains linearly to the shots the drop leaves, continuous across each drop", function()
	local s = Tipsy.new()
	local t = shotsSteady(s, Tipsy.threshold(R, 2), 0)
	local level = Tipsy.settle(s, R, t)
	local dropAt = Tipsy.nextDrop(s, R, t)
	assert(dropAt ~= nil, "a drop to come")
	local start = meter(s, t)
	local after = table.clone(s)
	Tipsy.settle(after, R, dropAt)
	local finish = after.shots / TOTAL
	assert(finish > 0 and finish < start, "the drop leaves shots under the level's")
	near(meterAsOf(s, t, t + PERIOD / 4), start + (finish - start) / 4, "a quarter of the way")
	near(meterAsOf(s, t, t + PERIOD / 2), (start + finish) / 2, "half way")
	near(meterAsOf(s, t, dropAt), finish, "at the drop: the shots it leaves")
	local beforeDrop = meterAsOf(s, t, dropAt - EPS)
	local afterDrop = meterAsOf(s, dropAt, dropAt + EPS)
	assert(math.abs(beforeDrop - afterDrop) < EPS / PERIOD, "no jump across the drop")
	near(Tipsy.amount(R, s.shots, level, dropAt, dropAt - 2 * PERIOD), start, "a clock behind: never past the shots")
	near(Tipsy.amount(R, s.shots, level, dropAt, dropAt + PERIOD), finish, "a clock ahead: never under the drop's")
	near(Tipsy.amount(R, s.shots, level, nil, t + PERIOD / 2), start, "no drop to come: undrained")
	near(Tipsy.amount(R, s.shots, level, 0 / 0, t + PERIOD / 2), start, "a NaN drop time: undrained")
	near(Tipsy.amount(R, s.shots, level, dropAt, math.huge), start, "an infinite clock: undrained")
end)

test("amount: shots below TIPSY drain to 0 over SettlePeriod", function()
	local s = Tipsy.new()
	local t = shotsSteady(s, Tipsy.threshold(R, 1) - 1, 0)
	eq(Tipsy.settle(s, R, t), 0, "below TIPSY")
	local start = meter(s, t)
	near(start, s.shots / TOTAL, "the shots' share")
	eq(Tipsy.nextDrop(s, R, t), t + SETTLE, "settles a SettlePeriod on")
	near(meterAsOf(s, t, t + SETTLE / 2), start / 2, "half drained half way")
	near(meterAsOf(s, t, t + SETTLE - EPS), start * EPS / SETTLE, "nearly empty just before")
	eq(meterAsOf(s, t, t + SETTLE), 0, "empty at the settle")
	eq(meter(s, t + SETTLE), 0, "and empty after it")
end)

test("amount: SPINNING drains to 0 at exactly #Steps x DecayPeriod, continuous at every drop", function()
	local s = Tipsy.new()
	local t = shotsSteady(s, TOTAL, 0)
	eq(Tipsy.settle(s, R, t), Tipsy.maxLevel(R), "SPINNING")
	near(meter(s, t), 1, "full")
	local at, drops, beforeDrop = t, 0, 1
	local dropAt = Tipsy.nextDrop(s, R, at)
	while dropAt ~= nil do
		beforeDrop = meterAsOf(s, at, dropAt - EPS)
		near(meterAsOf(s, at, dropAt), meterAsOf(s, dropAt, dropAt), "continuous at drop " .. drops + 1)
		assert(math.abs(beforeDrop - meterAsOf(s, dropAt, dropAt + EPS)) < EPS / PERIOD, "no jump at a drop")
		at = dropAt
		Tipsy.settle(s, R, at)
		drops += 1
		dropAt = Tipsy.nextDrop(s, R, at)
	end
	eq(drops, Tipsy.maxLevel(R), "one drop per level")
	eq(at, t + Tipsy.maxLevel(R) * PERIOD, "sober #Steps periods after the last drink")
	eq(meter(s, at), 0, "empty when sober")
	assert(beforeDrop > 0, "not empty just before")
end)

test("a drink between drops restarts the timer and is reported once", function()
	local s = Tipsy.new()
	local t = 0
	for i = 1, Tipsy.threshold(R, 2) do
		t = (i - 1) * STEADY
		Tipsy.feed(s, R, Tipsy.event(R, KIND, "Soju", t, nil, ROUND))
	end
	local half = t + PERIOD / 2
	local level, changed = Tipsy.feed(s, R, Tipsy.event(R, KIND, "Beer", half, nil, ROUND))
	eq(level, 3, "a beer on MERRY reaches WOBBLY")
	eq(changed, true, "reported")
	eq(Tipsy.nextDrop(s, R, half), half + PERIOD, "the period starts at the drink")
	level, changed = Tipsy.tick(s, R, t + PERIOD)
	eq(changed, false, "the old drop time passes with no drop")
end)

test("a late event: tick at now reports the drops already due before the next drop is timed", function()
	local s = Tipsy.new()
	for i = 1, Tipsy.threshold(R, 2) do
		Tipsy.feed(s, R, Tipsy.event(R, KIND, "Soju", (i - 1) * STEADY, nil, ROUND))
	end
	eq(s.level, 2, "MERRY")
	local now = (Tipsy.threshold(R, 2) - 1) * STEADY + PERIOD -- one period after the last drink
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
