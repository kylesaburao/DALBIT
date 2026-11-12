--!strict
-- Offline tests of the house hold's state machine (the pure module studio/club/DjHold.luau): each phase and event once,
-- the effects each step gives, and who speaks and what is frozen in each phase. Run from the repo root:
--     luau studio/club/tests/djhold.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local DjHold = require("../DjHold")

local Phase, Event = DjHold.Phase, DjHold.Event

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local success, err = pcall(function()
		fn()
	end)
	if success then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

-- the effect a step gives, by name ("none" for none)
local function effectOf(e: DjHold.Effects): string
	if e.gather then
		return "gather"
	elseif e.restore then
		return "restore"
	elseif e.rotate then
		return "rotate"
	end
	return "none"
end

-- every phase and event: the next phase and the effect
local TABLE: { { string } } = {
	{ Phase.Free, Event.Hold, Phase.Holding, "gather" },
	{ Phase.Free, Event.Arrived, Phase.Free, "none" },
	{ Phase.Free, Event.Release, Phase.Free, "none" },
	{ Phase.Free, Event.Track, Phase.Free, "rotate" },
	{ Phase.Holding, Event.Hold, Phase.Holding, "gather" },
	{ Phase.Holding, Event.Arrived, Phase.Held, "none" },
	{ Phase.Holding, Event.Release, Phase.Resuming, "restore" },
	{ Phase.Holding, Event.Track, Phase.Holding, "none" },
	{ Phase.Held, Event.Hold, Phase.Holding, "gather" },
	{ Phase.Held, Event.Arrived, Phase.Held, "none" },
	{ Phase.Held, Event.Release, Phase.Resuming, "restore" },
	{ Phase.Held, Event.Track, Phase.Held, "none" },
	{ Phase.Resuming, Event.Hold, Phase.Holding, "gather" },
	{ Phase.Resuming, Event.Arrived, Phase.Resuming, "none" },
	{ Phase.Resuming, Event.Release, Phase.Resuming, "none" },
	{ Phase.Resuming, Event.Track, Phase.Free, "rotate" },
}

test("each phase and event: the next phase and its effect", function()
	for _, row in TABLE do
		local to, effects = DjHold.step(row[1], row[2])
		eq(to, row[3], row[1] .. " on " .. row[2])
		eq(effectOf(effects), row[4], row[1] .. " on " .. row[2] .. "'s effect")
	end
end)

test("an unknown phase or event changes nothing", function()
	local to, effects = DjHold.step("Other", Event.Hold)
	eq(to, "Other", "an unknown phase stays")
	eq(effectOf(effects), "none", "with no effect")
	to, effects = DjHold.step(Phase.Free, "Other")
	eq(to, Phase.Free, "an unknown event leaves the phase")
	eq(effectOf(effects), "none", "with no effect")
end)

test("the DJs speak while free or resuming; the rotation is frozen while holding or held", function()
	local speaks = { [Phase.Free] = true, [Phase.Holding] = false, [Phase.Held] = false, [Phase.Resuming] = true }
	for phase, says in speaks do
		eq(DjHold.speaks(phase), says, phase .. " speaks")
		eq(DjHold.frozen(phase), not says, phase .. " frozen")
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " DjHold test(s) failed: " .. table.concat(failed, "; "))
end
