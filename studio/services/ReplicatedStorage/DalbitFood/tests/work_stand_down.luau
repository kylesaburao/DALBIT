-- Offline test of the food hand standing down for a work tool (brief 61): the module
-- studio/services/ReplicatedStorage/DalbitFood/WorkStandDown.luau on a stand-in character.
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/work_stand_down.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The gear attribute's
-- name is the test's own, so the expectations don't move when Kit's is renamed.
local ToolNames = require("../ToolNames")
local WorkStandDown = require("../WorkStandDown")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- the test's own attribute name
local GEAR = "TestGear"

-- a stand-in character holding `attrs` as its Tool out's attributes, or no Tool for nil
local function character(attrs: { [string]: any }?): any
	local tool = if attrs ~= nil
		then {
			GetAttribute = function(_, name: string)
				return attrs[name]
			end,
		}
		else nil
	return {
		FindFirstChildOfClass = function(_, class: string)
			return if class == "Tool" then tool else nil
		end,
	}
end

-- ---------------------------------------------------------------- tests
test("a work tool's gear value is a work tool", function()
	eq(WorkStandDown.isWork(ToolNames.GEAR.Work), true)
	eq(WorkStandDown.isWork("Dancey"), false, "other gear")
	eq(WorkStandDown.isWork(nil), false, "no gear")
	eq(WorkStandDown.isWork(1), false, "not a string")
end)

test("a work tool out stands the hand down", function()
	eq(WorkStandDown.out(character({ [GEAR] = ToolNames.GEAR.Work }), GEAR), true)
end)

test("a food tool, other gear, no Tool or no character: the hand stays", function()
	eq(WorkStandDown.out(character({ Kind = "Piece" }), GEAR), false, "food tool")
	eq(WorkStandDown.out(character({ [GEAR] = "Dancey" }), GEAR), false, "glowsticks")
	eq(WorkStandDown.out(character(nil), GEAR), false, "no Tool out")
	eq(WorkStandDown.out(nil, GEAR), false, "no character")
end)

test("the work value under another attribute name is not read", function()
	eq(WorkStandDown.out(character({ Other = ToolNames.GEAR.Work }), GEAR), false)
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("work_stand_down: " .. table.concat(failed, ", "))
end
