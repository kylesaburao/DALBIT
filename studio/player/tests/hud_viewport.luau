-- Offline test of the Studio-only screen override's maths (studio/player/client/HudViewportRules.luau): the override a
-- Kit.Display.ViewportOverrideAttribute value gives, the screen the HUD lays out for (the override only in Studio) and
-- a GUI's area under it. HudViewport, the Roblox glue, is not run here. Run from the repo root:
--     luau studio/player/tests/hud_viewport.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HudViewportRules = require("../client/HudViewportRules")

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

test("screen coordinates pay the GUI inset exactly once", function()
	local x, y = HudViewportRules.translate(100, 70, -20, -50, 0, 0)
	eq(x, 80, "inset GUI left")
	eq(y, 20, "inset GUI top")
	local fullX, fullY = HudViewportRules.translate(100, 70, -20, -50, -20, -50)
	eq(fullX, 100, "full width")
	eq(fullY, 70, "full height")
end)
-- a Studio window's viewport with a mouse, and a phone's landscape viewport with touch
local REAL = { width = 1600, height = 900, touch = false }
local PHONE_W, PHONE_H = 844, 390

test("a size and a positive third component give a touch override", function()
	local o = HudViewportRules.override(PHONE_W, PHONE_H, 1)
	assert(o ~= nil, "no override")
	eq(o.width, PHONE_W, "width")
	eq(o.height, PHONE_H, "height")
	eq(o.touch, true, "touch")
end)

test("a third component of 0 gives an override without touch", function()
	local o = HudViewportRules.override(PHONE_W, PHONE_H, 0)
	assert(o ~= nil, "no override")
	eq(o.touch, false, "touch")
end)

test("a size that is not positive gives no override", function()
	eq(HudViewportRules.override(0, PHONE_H, 1), nil, "zero width")
	eq(HudViewportRules.override(PHONE_W, -1, 1), nil, "negative height")
	eq(HudViewportRules.override(0 / 0, PHONE_H, 1), nil, "NaN width")
end)

test("outside Studio the override is ignored", function()
	local s = HudViewportRules.screen(REAL, HudViewportRules.override(PHONE_W, PHONE_H, 1), false)
	eq(s.width, REAL.width, "width")
	eq(s.height, REAL.height, "height")
	eq(s.touch, REAL.touch, "touch")
end)

test("in Studio the override gives the screen", function()
	local s = HudViewportRules.screen(REAL, HudViewportRules.override(PHONE_W, PHONE_H, 1), true)
	eq(s.width, PHONE_W, "width")
	eq(s.height, PHONE_H, "height")
	eq(s.touch, true, "touch")
end)

test("in Studio with no override the screen is the real one", function()
	local s = HudViewportRules.screen(REAL, nil, true)
	eq(s.width, REAL.width, "width")
	eq(s.height, REAL.height, "height")
	eq(s.touch, REAL.touch, "touch")
end)

test("a GUI's area keeps its own insets under the override", function()
	local inset = 58 -- a topbar inset the GUI keeps (IgnoreGuiInset false)
	local phone = HudViewportRules.screen(REAL, HudViewportRules.override(PHONE_W, PHONE_H, 1), true)
	local w, h = HudViewportRules.area(REAL.width, REAL.height - inset, REAL, phone)
	eq(w, PHONE_W, "width")
	eq(h, PHONE_H - inset, "height")
end)

test("with the real screen a GUI's area is its own", function()
	local w, h = HudViewportRules.area(REAL.width, REAL.height, REAL, REAL)
	eq(w, REAL.width, "width")
	eq(h, REAL.height, "height")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_viewport: " .. table.concat(failed, ", "))
end
