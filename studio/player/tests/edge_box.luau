-- Offline test of an open edge panel's published box (studio/player/client/EdgeBox.luau): the attribute names and the
-- box in a reader's px. publish and read are Roblox glue (Rect attributes, property signals), not run here. The test
-- uses its own prefix and panel names. Run from the repo root:
--     luau studio/player/tests/edge_box.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local EdgeBox = require("../client/EdgeBox")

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

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local PREFIX = "Box"

test("each panel's box has its own attribute", function()
	eq(EdgeBox.name(PREFIX, "Left"), "BoxLeft")
	eq(EdgeBox.name(PREFIX, "Right") ~= EdgeBox.name(PREFIX, "Left"), true, "two panels, two attributes")
end)

test("a reader tells a panel's box from any other attribute", function()
	eq(EdgeBox.isName(PREFIX, EdgeBox.name(PREFIX, "Left")), true)
	eq(EdgeBox.isName(PREFIX, PREFIX), false, "the prefix alone names no panel")
	eq(EdgeBox.isName(PREFIX, "Open"), false)
	eq(EdgeBox.isName(PREFIX, "XBoxLeft"), false, "the prefix only at the start")
end)

test("the box in the reader's px, from its GUI's origin", function()
	local b = EdgeBox.box(100, 40, 300, 240, 0, -36)
	assert(b ~= nil, "a box")
	eq(b.x, 100)
	eq(b.y, 76, "moved down by the reader's origin above")
	eq(b.w, 200)
	eq(b.h, 200)
end)

test("an empty box is none", function()
	eq(EdgeBox.box(100, 40, 100, 240, 0, 0), nil, "no width")
	eq(EdgeBox.box(100, 40, 300, 40, 0, 0), nil, "no height")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("edge_box: " .. table.concat(failed, ", "))
end
