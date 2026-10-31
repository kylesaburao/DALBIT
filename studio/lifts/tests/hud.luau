-- Offline test of the lift HUD's layout and arrow (the pure module studio/lifts/client/LiftGui.luau), on Kit's own values
-- (Kit.Lifts.Hud and Kit.Display), against the px Kit.Lifts.Hud's comments state. Plan.luau and Kit.luau are passed
-- in as source text and loaded in a shim environment (as architecture_test.luau's). Run from the repo root:
--     luau studio/lifts/tests/hud.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LiftGui = require("../client/LiftGui")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
local HUD, DISPLAY = Kit.Lifts.Hud, Kit.Display

-- ---------------------------------------------------------------- harness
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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- within half of the last of `digits` decimals, as Kit's comments state their px; a what ending "(a share)" is a
-- share, not px
local function near(actual: number, expected: number, digits: number, what: string)
	local tolerance = 0.5 * 10 ^ -digits
	local unit = if string.find(what, "(a share)", 1, true) then "" else " px"
	if math.abs(actual - expected) > tolerance then
		error(string.format("%s: expected %s%s, got %.4f%s", what, tostring(expected), unit, actual, unit), 2)
	end
	print(string.format("      %s: %.4f%s", what, actual, unit))
end

-- The screens Kit.Lifts.Hud's comments measure. FLOORS: the live floors (G, 150, 151 and 181; offline Kit has no
-- context plan, so only 150 and 151 load). Widths: a 16:9 desktop viewport and a phone's landscape width, neither of
-- which holds the panel's width back.
local FLOORS = 4
local DESKTOP = { usable = 600, width = 600 * 16 / 9 } -- the Play viewport
local PHONE = { usable = 324, width = 800 } -- a 360-px phone height less a 36-px topbar inset

-- ---------------------------------------------------------------- the layout
test("the comments' screens fall on their sides of SmallBelow", function()
	eq(LiftGui.isSmall(DESKTOP.usable, HUD), false, "600 px")
	eq(LiftGui.isSmall(PHONE.usable, HUD), true, "324 px")
	eq(LiftGui.isSmall(0, HUD), false, "unmeasured")
end)

test("desktop at 600 px: one column, a 270 x 148.5 panel, 31.9-px buttons", function()
	local px = LiftGui.pixels(DESKTOP.usable, DESKTOP.width, FLOORS, HUD)
	eq(px.layout.columns, 1, "columns")
	eq(px.layout.floorRows, 4, "floor rows")
	near(px.layout.unit, 0.1286, 4, "U (a share)")
	near(px.panelH, 270, 1, "panel height")
	near(px.panelW, 148.5, 1, "panel width")
	near(px.buttonH, 31.9, 1, "button height")
	near(px.buttonW, 136.6, 1, "button width")
end)

test("small at 324 px: the 2x2 grid, a 178 x 196 panel, 30.8 x 87 buttons", function()
	local px = LiftGui.pixels(PHONE.usable, PHONE.width, FLOORS, HUD)
	eq(px.layout.columns, 2, "columns")
	eq(px.layout.floorRows, 2, "floor rows")
	near(px.layout.unit, 0.188, 3, "U (a share)")
	near(px.panelH, 178, 0, "panel height")
	near(px.panelW, 196, 0, "panel width")
	near(px.buttonH, 30.8, 1, "button height")
	near(px.buttonW, 87, 0, "button width")
	near((1 - 2 * HUD.Pad) * px.panelW, 180, 0, "inside width")
end)

test("small at 324 px: 113 px up from the bottom, 32 px under the inset", function()
	near(HUD.SmallBottom * PHONE.usable, 113, 0, "bottom edge")
	near((1 - HUD.SmallHeight - HUD.SmallBottom) * PHONE.usable, 32, 0, "top gap")
end)

test("the rows fill the panel's inside height exactly", function()
	for _, small in { false, true } do
		local l = LiftGui.layout(small, FLOORS, HUD)
		local total = HUD.TitleRows * l.unit + l.floorsHeight + l.unit + 2 * HUD.Gap
		near(total, 1, 9, (if small then "small" else "desktop") .. " rows and gaps (a share)")
	end
end)

test("the grid's slots: highest first, row by row, inside the floors' frame", function()
	local l = LiftGui.layout(true, FLOORS, HUD)
	local x1, y1 = LiftGui.slot(l, 1, HUD)
	local x2, y2 = LiftGui.slot(l, 2, HUD)
	local x3, y3, w, h = LiftGui.slot(l, 3, HUD)
	eq(x1, 0, "slot 1 x")
	eq(y1, 0, "slot 1 y")
	eq(y2, 0, "slot 2 shares the first row")
	eq(x3, 0, "slot 3 starts the second row")
	near(x2 + w, 1, 9, "slot 2's right edge (a share)")
	near(y3 + h, 1, 9, "slot 3's bottom edge (a share)")
end)

-- ---------------------------------------------------------------- the arrow
local ROWS, COLUMNS, LIT = LiftGui.dots(DISPLAY.Arrow)

test("the arrow's dots: square on its grid, a tip at the top", function()
	eq(ROWS, COLUMNS, "rows and columns")
	eq(LIT[1][1], 1, "the first lit dot's row")
	eq(LIT[1][2], (COLUMNS + 1) / 2, "the tip's column (the middle)")
end)

test("the door symbols: the arrow's rows, every row as wide, mirror images left to right", function()
	for _, name in { "DoorOpen", "DoorClose" } do
		local rows, columns = LiftGui.dots(DISPLAY[name])
		eq(rows, ROWS, name .. " rows")
		for _, line in string.split(DISPLAY[name], ",") do
			eq(#line, columns, name .. " row width")
			eq(string.reverse(line), line, name .. " row symmetry")
		end
	end
end)

test("the march: ArrowTravel's rows, every place held an equal share of ArrowPeriod", function()
	local height, steps = LiftGui.box(ROWS, DISPLAY.ArrowTravel)
	eq(height, ROWS + steps, "the box's rows")
	local period = DISPLAY.ArrowPeriod
	local up, down = {}, {}
	for k = 0, steps do
		local t = 1000 * period + (k + 0.5) * period / (steps + 1) -- the middle of place k's share
		table.insert(up, LiftGui.arrowAt(t, 1, true, ROWS, DISPLAY.ArrowTravel, period))
		table.insert(down, LiftGui.arrowAt(t, -1, true, ROWS, DISPLAY.ArrowTravel, period))
	end
	for k = 0, steps do
		eq(up[k + 1], steps - k, "up, place " .. k)
		eq(down[k + 1], k, "down, place " .. k)
	end
	eq(LiftGui.arrowAt(period * 0.999, 1, true, ROWS, DISPLAY.ArrowTravel, period), 0, "up, the period's end")
	eq(LiftGui.arrowAt(period * 7.3, 1, false, ROWS, DISPLAY.ArrowTravel, period), steps / 2, "still")
	eq(LiftGui.arrowAt(period * 7.3, 0, true, ROWS, DISPLAY.ArrowTravel, period), steps / 2, "no direction")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
