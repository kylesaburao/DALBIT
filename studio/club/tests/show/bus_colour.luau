--!strict
-- Offline tests for the bus's colour rule (studio/club/client/BusColour.luau): each role picks its colour, a nil colour
-- is nil but known, an unknown role is reported; the wash blends from's colour to to's by mix held to 0..1, is nil when an
-- end has no colour, and reports each unknown end. The colours are the test's own numbers. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/bus_colour.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, unread here. It
-- prints one line per test and ends with the totals; it exits with an error when a test fails.
local BusColour = require("../../client/BusColour")
local RaveBuses = require("../../client/RaveBuses")

local ROLE = RaveBuses.new().ROLE
local UNKNOWN = "NoSuchRole"
local WHITE, BLUE, ACCENT, OWN = 10, 20, 30, 40

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

-- the blend for numbers: a lerp
local function lerp(from: number, to: number, mix: number): number
	return from + (to - from) * mix
end

test("each role picks its own colour", function()
	local cases: { { role: string, colour: number } } = {
		{ role = ROLE.White, colour = WHITE },
		{ role = ROLE.Blue, colour = BLUE },
		{ role = ROLE.Accent, colour = ACCENT },
		{ role = ROLE.Wash, colour = OWN },
	}
	for _, case in cases do
		local colour, known = BusColour.pick(ROLE, case.role, WHITE, BLUE, ACCENT, OWN)
		eq(colour, case.colour, case.role)
		eq(known, true, case.role .. " known")
	end
end)

test("a nil colour is nil but known; an unknown role is not known", function()
	local colour, known = BusColour.pick(ROLE, ROLE.Accent, WHITE, BLUE, nil, OWN)
	eq(colour, nil, "no accent")
	eq(known, true, "accent known")
	colour, known = BusColour.pick(ROLE, UNKNOWN, WHITE, BLUE, ACCENT, OWN)
	eq(colour, nil, "unknown")
	eq(known, false, "unknown not known")
end)

test("the wash blends from to to by mix held to 0..1", function()
	local wash = { from = ROLE.Wash, to = ROLE.Blue, mix = 0.25 }
	eq(BusColour.wash(ROLE, wash, WHITE, BLUE, ACCENT, OWN, lerp), lerp(OWN, BLUE, 0.25), "a quarter")
	wash.mix = 5
	eq(BusColour.wash(ROLE, wash, WHITE, BLUE, ACCENT, OWN, lerp), BLUE, "held to 1")
	wash.mix = -5
	eq(BusColour.wash(ROLE, wash, WHITE, BLUE, ACCENT, OWN, lerp), OWN, "held to 0")
end)

test("a venue maps Wash by the own colour it passes", function()
	local wash = { from = ROLE.Wash, to = ROLE.White, mix = 0.5 }
	eq(BusColour.wash(ROLE, wash, WHITE, BLUE, ACCENT, ACCENT, lerp), lerp(ACCENT, WHITE, 0.5), "own as the accent")
end)

test("an end with no colour gives nil; each unknown end is reported", function()
	local colour, badFrom, badTo =
		BusColour.wash(ROLE, { from = ROLE.Accent, to = ROLE.White, mix = 1 }, WHITE, BLUE, nil, OWN, lerp)
	eq(colour, nil, "no accent")
	eq(badFrom, nil, "accent is known")
	eq(badTo, nil, "white is known")
	colour, badFrom, badTo =
		BusColour.wash(ROLE, { from = UNKNOWN, to = UNKNOWN .. "2", mix = 1 }, WHITE, BLUE, ACCENT, OWN, lerp)
	eq(colour, nil, "unknown ends")
	eq(badFrom, UNKNOWN, "from reported")
	eq(badTo, UNKNOWN .. "2", "to reported")
	colour, badFrom, badTo =
		BusColour.wash(ROLE, { from = ROLE.White, to = UNKNOWN, mix = 1 }, WHITE, BLUE, ACCENT, OWN, lerp)
	eq(colour, nil, "unknown to")
	eq(badFrom, nil, "white is known")
	eq(badTo, UNKNOWN, "to reported")
end)

test("the module is frozen", function()
	eq(table.isfrozen(BusColour), true, "BusColour frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " bus colour test(s) failed: " .. table.concat(failed, "; "))
end
