--!strict
-- Offline tests for the local player's WalkSpeed rule (the pure module studio/player/client/SprintRules.luau, with the
-- tipsy walk speed from studio/player/client/Tipsy.luau on the repo's Kit; contract C5,
-- docs/detail-notes/6b/6b3-c5-tipsy.md), and that every Config attribute name Sprint.client reads
-- (studio/player/client/SprintNames.luau's Attr) is a Kit.Player key, and when the touch RUN disc shows: a panel's
-- cover over the rail and a Humanoid with jumping off (a sky car's locked seat, R9) each hide it. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/sprint.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file). It prints one line
-- per test and the totals; it exits with an error when a test fails. Every expectation is derived from Kit's values.
local Kit = require("./kit_arg").load(...)
local Tipsy = require("../client/Tipsy")
local SprintRules = require("../client/SprintRules")
local SprintNames = require("../client/SprintNames")
local EdgeSlot = require("../client/EdgeSlot")

local R = Kit.Food.Tipsy
local SCALE = Kit.Player.SprintScale
local SPAWN = 2 * Tipsy.walkSpeed(R) -- a spawn base faster than the tipsy walk, as Roblox's default is
local TIPSY = Tipsy.walkSpeed(R)

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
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

test("sober: the spawn base, times SprintScale while sprinting (sprint unchanged)", function()
	eq(SprintRules.target(SPAWN, nil, false, SCALE), SPAWN, "walking")
	near(SprintRules.target(SPAWN, nil, true, SCALE), SPAWN * SCALE, "sprinting")
end)

test("wobbly: the tipsy walk speed is the base, and sprint scales it", function()
	eq(SprintRules.base(SPAWN, TIPSY), TIPSY, "the slower tipsy speed")
	eq(SprintRules.target(SPAWN, TIPSY, false, SCALE), TIPSY, "walking: rate 1's speed")
	near(SprintRules.target(SPAWN, TIPSY, true, SCALE), TIPSY * SCALE, "sprinting: scaled")
	near(Tipsy.walkRate(R, SprintRules.target(SPAWN, TIPSY, true, SCALE)), SCALE, "the walk's rate scales alike")
	eq(SprintRules.base(TIPSY / 2, TIPSY), TIPSY / 2, "a spawn base already slower stays")
end)

test("the gate: only the levels that show the walk slow it", function()
	for level = 0, Tipsy.maxLevel(R) do
		local walks = Tipsy.effects(R, level, false).Walk
		eq(walks, level >= R.Effects.Walk, "level " .. level .. " walk gate")
		local tipsy = if walks then TIPSY else nil
		eq(SprintRules.target(SPAWN, tipsy, false, SCALE) < SPAWN, walks, "level " .. level .. " slower")
	end
	eq(Tipsy.effects(R, R.Effects.Walk, true).Walk, true, "REDUCE MOTION keeps the walk (and its speed)")
end)

test("write: only while the WalkSpeed is sprint's own, and only a change", function()
	eq(SprintRules.write(SPAWN, SPAWN, SPAWN, SPAWN * SCALE), SPAWN * SCALE, "from the spawn base")
	eq(SprintRules.write(SPAWN * SCALE, SPAWN * SCALE, SPAWN, SPAWN), SPAWN, "back from sprint's own value")
	eq(SprintRules.write(TIPSY, TIPSY, SPAWN, SPAWN), SPAWN, "the level drops: restored")
	eq(SprintRules.write(0, TIPSY, SPAWN, SPAWN), nil, "a lift's 0 is kept")
	eq(SprintRules.write(SPAWN / 3, SPAWN, SPAWN, SPAWN * SCALE), nil, "a cutscene's value is kept")
	eq(SprintRules.write(TIPSY, TIPSY, SPAWN, TIPSY), nil, "no change, no write")
	eq(SprintRules.write(SPAWN, TIPSY, SPAWN, TIPSY), TIPSY, "a system putting the spawn base back hands it over")
end)

test("SprintNames.Attr: each name is a Kit.Player key, as Sprint.server publishes it", function()
	for key, name in SprintNames.Attr do
		assert(type(key) == "string" and type(name) == "string", "Sprint attribute names are strings")
		eq(key, name, "Attr." .. key .. " is its own key")
		assert(Kit.Player[name] ~= nil, "Kit.Player has no " .. name)
	end
end)

test("the RUN disc: the rail's cover and a Humanoid with jumping off each hide it, by one rule", function()
	local disc, decks = SprintNames.Gui.Disc, Kit.Display.EdgeDecks
	local function clear(cover: string?, open: string?): boolean
		return EdgeSlot.clear(disc, cover, open, decks)
	end
	local other = decks .. "Other" -- a panel covering the rail that keeps a disc other than RUN (test data)
	eq(SprintRules.disc(true, clear(nil, nil), true), true, "touch, nothing covering it, jumping on: shown")
	eq(SprintRules.disc(true, clear(other, nil), true), false, "a panel's cover over the rail hides it")
	eq(SprintRules.disc(true, clear(disc, nil), true), true, "a cover that keeps RUN leaves it")
	eq(SprintRules.disc(true, clear(nil, decks), true), false, "the hall DJ panel open hides it")
	eq(SprintRules.disc(true, clear(nil, nil), false), false, "jumping off (a locked sky car seat) hides it")
	eq(SprintRules.disc(true, clear(other, nil), false), false, "both: hidden")
	eq(SprintRules.disc(false, clear(nil, nil), true), false, "off touch: hidden")
end)

test("RUN shares the measured jump centre and leaves a thumb gap at either diameter", function()
	local size = Kit.Player.SprintJumpSize
	local jump = { x = 3 * size, y = size, w = size, h = size }
	for _, diameter in { Kit.Display.ScreenDisc, Kit.Display.ScreenCompactDisc } do
		local box = SprintRules.beside(jump, diameter, Kit.Player.SprintDiscGap)
		eq(box.w, diameter, "full width")
		eq(box.h, diameter, "full height")
		eq(box.y + box.h / 2, jump.y + jump.h / 2, "centre")
		eq(box.x + box.w, jump.x - size * Kit.Player.SprintDiscGap, "right edge")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("sprint tests failed: " .. table.concat(failed, "; "))
end
