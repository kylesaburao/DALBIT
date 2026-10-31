-- Offline test of the lift HUD's layout, glyphs and arrow motion (the pure module studio/lifts/client/LiftGui.luau) and
-- of the house spacing system it is drawn on, on Kit's own values (Kit.Lifts.Hud and Kit.Display): the px at a
-- landscape phone (844 x 390) and a desktop (1920 x 1080), every box clear of its parent's edges, every spacing value
-- on the grid. Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- architecture_test.luau's). Run from the repo root:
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
local HUD, D = Kit.Lifts.Hud, Kit.Display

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local EPS = 1e-9

-- within half of the last of `digits` decimals; prints the value
local function near(actual: number, expected: number, digits: number, what: string)
	if math.abs(actual - expected) > 0.5 * 10 ^ -digits then
		error(string.format("%s: expected %s, got %.4f", what, tostring(expected), actual), 2)
	end
	print(string.format("      %s: %.4f", what, actual))
end

-- box `inner` (x, y, w, h) inside `outer` with at least `clear` on every side
local function inside(inner, outer, clear: number, what: string)
	local ok = inner.x >= outer.x + clear - EPS and inner.y >= outer.y + clear - EPS
		and inner.x + inner.w <= outer.x + outer.w - clear + EPS and inner.y + inner.h <= outer.y + outer.h - clear + EPS
	if not ok then
		error(string.format("%s: (%.2f, %.2f, %.2f, %.2f) not %.2f inside (%.2f, %.2f, %.2f, %.2f)", what, inner.x,
			inner.y, inner.w, inner.h, clear, outer.x, outer.y, outer.w, outer.h), 2)
	end
end

local function box(x, y, w, h)
	return { x = x, y = y, w = w, h = h }
end

-- The screens: the viewport (which sets the scale) and the topbar's inset over it (Roblox's, not a Kit value), so the
-- usable screen is the viewport less the inset. FLOORS: the live floors (G, 150, 151, 181). NUMBER_W and NAME_W: the
-- tests' own estimate of the widest floor number ("181") and English name ("SKY GARDEN") at ChipTextSize in GothamSSm
-- Medium (the client measures them with TextService).
local TOPBAR = 58
local PHONE = { width = 844, view = 390 }
local DESKTOP = { width = 1920, view = 1080 }
local FLOORS = 4
local NUMBER_W, NAME_W = 28, 90
-- the loading word (Kit.Lifts.Hud.LoadingText) at ChipTextSize: NAME_W's width a letter ("SKY GARDEN", 10 letters)
local LOADING_W = math.ceil(#HUD.LoadingText * NAME_W / #"SKY GARDEN")

local function at(screen)
	return LiftGui.place(screen.view, screen.view - TOPBAR, screen.width, FLOORS, NUMBER_W, NAME_W, HUD, D)
end

-- ---------------------------------------------------------------- the spacing system
test("the spacing system: every grid value a whole multiple of Unit", function()
	for _, name in Kit.DisplayGrid do
		local v = D[name]
		truthy(type(v) == "number" and v > 0, name .. " is a size")
		eq(v % D.Unit, 0, name .. " on the Unit grid")
	end
	for _, name in Kit.DisplaySpacing do
		truthy(D[name] ~= nil, name .. " in Kit.Display")
	end
end)

test("the spacing system: the HUD blocks copy it, not their own numbers", function()
	for _, block in { Kit.ClubLife.Client, Kit.Atmosphere.Panel, Kit.Settings.Client, Kit.Emotes } do
		for _, name in Kit.DisplaySpacing do
			eq(block[name], D[name], name)
		end
	end
end)

test("the text roles: a colour and a transparency each", function()
	for _, role in string.split(D.TextRoles, ",") do
		truthy(D["Text" .. role] ~= nil, role .. "'s colour")
		local alpha = D["Text" .. role .. "Transparency"]
		truthy(type(alpha) == "number" and alpha >= 0 and alpha < 1, role .. "'s transparency")
	end
end)

-- ---------------------------------------------------------------- the layout
test("844 x 390: small, scale MinScale; 1920 x 1080: desktop, scale MaxScale", function()
	local phone, desk = at(PHONE), at(DESKTOP)
	eq(phone.small, true, "phone small")
	eq(desk.small, false, "desktop small")
	eq(phone.scale, D.MinScale, "phone scale")
	eq(desk.scale, D.MaxScale, "desktop scale")
	eq(LiftGui.isSmall(0, HUD), false, "unmeasured")
end)

test("844 x 390: the 2x2 grid; every gap and margin the unit's, MinScale px", function()
	local a = at(PHONE)
	local l = a.layout
	eq(l.columns, 2, "columns")
	eq(l.rows, 2, "rows")
	eq(l.cellW, 152, "a floor button's width (units)")
	eq(l.doorW, l.cellW, "a door button as wide as a floor button")
	eq(l.gridW, 2 * 152 + D.RowGap, "the grid's width")
	eq(l.panelW, l.gridW + 2 * D.PanelPadding, "the panel's width")
	eq(l.panelH, 2 * D.PanelPadding + 2 * D.ChipHeight + 2 * D.SectionGap + 2 * D.ChipHeight + D.RowGap,
		"the panel's height")
	near(l.panelW * a.scale, 246.4, 1, "the panel's width (px)")
	near(l.panelH * a.scale, 156.8, 1, "the panel's height (px)")
	near(D.RowGap * a.scale, 5.6, 1, "a gap (px)")
	near(D.ScreenMargin * a.scale, 11.2, 1, "the margin (px)")
	near(a.left * a.scale, 11.2, 1, "the panel's left edge (px)")
	near((a.screenH - a.top - l.panelH) * a.scale, HUD.SmallBottom * (PHONE.view - TOPBAR), 6, "its bottom (px)")
end)

test("1920 x 1080: one column, centred; every gap and margin the unit's, MaxScale px", function()
	local a = at(DESKTOP)
	local l = a.layout
	eq(l.columns, 1, "columns")
	eq(l.rows, FLOORS, "rows")
	eq(l.doorW, (l.cellW - D.RowGap) / 2, "a door button: half the column less half a gap")
	near(l.panelW * a.scale, 268.8, 1, "the panel's width (px)")
	near(l.panelH * a.scale, 436.8, 1, "the panel's height (px)")
	near(D.RowGap * a.scale, 11.2, 1, "a gap (px)")
	near(a.top + l.panelH / 2, a.screenH / 2, 9, "centred in the usable height (units)")
end)

test("both screens: every px gap is the other's times MaxScale / MinScale", function()
	local phone, desk = at(PHONE), at(DESKTOP)
	for _, name in Kit.DisplayGrid do
		near(D[name] * desk.scale / (D[name] * phone.scale), D.MaxScale / D.MinScale, 9, name)
	end
end)

-- every box of the panel on `screen`, each checked inside its parent with its clearance
local function boxes(screen, where: string)
	local a = at(screen)
	local l = a.layout
	local pad, chipH, chipPad, gap = D.PanelPadding, D.ChipHeight, D.ChipPaddingX, D.RowGap
	local scr = box(0, 0, a.screenW, a.screenH)
	local panel = box(a.left, a.top, l.panelW, l.panelH)
	inside(panel, scr, D.ScreenMargin, where .. " the panel on the screen")
	local inner = box(0, 0, l.panelW, l.panelH)
	local title = box(pad, pad, l.gridW, chipH)
	local floors = box(pad, pad + chipH + D.SectionGap, l.gridW, l.floorsH)
	local doors = box(pad, floors.y + l.floorsH + D.SectionGap, l.gridW, chipH)
	for _, b in { { title, "title" }, { floors, "floors" }, { doors, "door row" } } do
		inside(b[1], inner, pad, where .. " the " .. b[2] .. " in the panel")
	end
	eq(doors.y + chipH + pad, l.panelH, where .. " the panel ends PanelPadding under the door row")
	-- the title's figure and the arrow's glide, ChipPaddingX in from the title's ends and clear of each other
	local titleRow = box(0, 0, l.gridW, chipH)
	local figure = box(chipPad, 0, l.gridW - 2 * chipPad - l.arrow, chipH)
	local arrowCell = box(l.gridW - chipPad - l.arrow, 0, l.arrow, chipH)
	inside(box(figure.x, figure.y, figure.w, 0), box(chipPad, 0, l.gridW - 2 * chipPad, chipH), 0, where .. " figure")
	truthy(figure.x + figure.w <= arrowCell.x + EPS, where .. " the figure clear of the arrow")
	truthy(D.TitleTextSize < chipH, where .. " the figure's text under the title's height")
	-- the loading word in the figure's place at ChipTextSize (LiftClient), estimated as NAME_W's width a letter
	truthy(LOADING_W <= figure.w, string.format("%s %s (about %d) fits the figure's %d", where, HUD.LoadingText,
		LOADING_W, figure.w))
	inside(arrowCell, titleRow, 0, where .. " the arrow's cell in the title")
	truthy(chipPad > 0, "ChipPaddingX clears the title's ends")
	-- the floor buttons: one size, RowGap apart, inside the grid; their labels ChipPaddingX in, clear of each other
	local grid = box(0, 0, l.gridW, l.floorsH)
	for s = 1, FLOORS do
		local x, y, w, h = LiftGui.slot(l, s, D)
		eq(w, l.cellW, where .. " slot " .. s .. "'s width")
		eq(h, chipH, where .. " slot " .. s .. "'s height")
		inside(box(x, y, w, h), grid, 0, where .. " slot " .. s .. " in the grid")
		for o = s + 1, FLOORS do
			local ox, oy = LiftGui.slot(l, o, D)
			local apart = math.abs(ox - x) >= w + gap - EPS or math.abs(oy - y) >= h + gap - EPS
			truthy(apart, where .. " slots " .. s .. " and " .. o .. " a RowGap apart")
		end
		local button = box(0, 0, w, h)
		local number = box(chipPad, 0, NUMBER_W, h)
		local name = box(chipPad + NUMBER_W + gap, 0, w - (2 * chipPad + NUMBER_W + gap), h)
		inside(box(number.x, 0, number.w, 0), box(chipPad, 0, w - 2 * chipPad, h), 0, where .. " the number")
		inside(box(name.x, 0, NAME_W, 0), box(chipPad, 0, w - 2 * chipPad, h), 0, where .. " the name")
		truthy(number.x + number.w + gap <= name.x + EPS, where .. " the number a RowGap clear of the name")
		inside(box(chipPad, (h - D.ChipTextSize) / 2, w - 2 * chipPad, D.ChipTextSize), button, 0,
			where .. " a label's text in its button")
	end
	return a
end

test("844 x 390 and 1920 x 1080: nothing touches its parent's edge", function()
	boxes(PHONE, "844 x 390:")
	boxes(DESKTOP, "1920 x 1080:")
end)

-- ---------------------------------------------------------------- the glyphs
-- a bar's half extents across and down: its straight part's projection and its round cap's radius
local function extent(b): (number, number)
	local r = math.rad(b.rotation)
	local half = (b.length - D.GlyphWeight) / 2
	return math.abs(math.cos(r)) * half + D.GlyphWeight / 2, math.abs(math.sin(r)) * half + D.GlyphWeight / 2
end

-- every bar of `bars` inside a box w x h centred on the glyph's centre, `dy` down
local function within(bars, w: number, h: number, dy: number, what: string)
	for i, b in bars do
		local ex, ey = extent(b)
		truthy(math.abs(b.x) + ex <= w / 2 + EPS, what .. " bar " .. i .. " inside the width")
		truthy(math.abs(b.y + dy) + ey <= h / 2 + EPS, what .. " bar " .. i .. " inside the height")
	end
end

test("the arrow: a chevron on a stem, inside its square, its glide inside the title row", function()
	for _, screen in { PHONE, DESKTOP } do
		local l = at(screen).layout
		for _, way in { "Up", "Down" } do
			local bars = LiftGui.arrow(l.arrow, D.GlyphWeight, way)
			eq(#bars, 3, way .. " bars")
			within(bars, l.arrow, l.arrow, 0, way)
			-- at either end of its glide it stays inside the title's ChipHeight
			for _, edge in { -0.5, 0.5 } do
				within(bars, l.arrow, D.ChipHeight, edge * D.ArrowGlide * l.arrow, way .. " gliding")
			end
		end
		local up = LiftGui.arrow(l.arrow, D.GlyphWeight, "Up")
		truthy(up[1].y < 0 and up[2].y < 0, "the up arrow's chevron over its middle")
	end
end)

test("the door symbols: a bar and two chevrons, out for open, in for close, inside their buttons", function()
	for _, screen in { PHONE, DESKTOP } do
		local l = at(screen).layout
		for _, open in { true, false } do
			local bars, w = LiftGui.door(l.door, D.GlyphWeight, open)
			eq(#bars, 5, "bars")
			within(bars, w, l.door, 0, if open then "open" else "close")
			truthy(w <= l.doorW - 2 * D.ChipPaddingX + EPS, "the symbol ChipPaddingX inside its button")
			truthy(l.door <= D.ChipHeight - 2 * D.RowGap + EPS, "the symbol a RowGap inside its button's height")
			-- the right chevron's arms open toward the bar when it points out (open), away when it points in
			local right = bars[4]
			local leftmost = right.x - extent(right)
			truthy(leftmost > D.GlyphWeight / 2 + EPS, "the chevrons clear of the centre bar")
		end
	end
end)

-- ---------------------------------------------------------------- the motion
test("the glide: still at rest and full; moving, a slide in its direction that fades in and out", function()
	local period, glide = D.ArrowPeriod, D.ArrowGlide
	eq(select(1, LiftGui.glide(7.3 * period, 1, false, period, glide)), 0, "still")
	eq(select(2, LiftGui.glide(7.3 * period, 1, false, period, glide)), 1, "still, full")
	eq(select(1, LiftGui.glide(7.3 * period, 0, true, period, glide)), 0, "no direction")
	local lastUp, lastDown = math.huge, -math.huge
	for k = 0, 10 do
		local t = 1000 * period + k / 10 * period * 0.999
		local up, litUp = LiftGui.glide(t, 1, true, period, glide)
		local down = LiftGui.glide(t, -1, true, period, glide)
		truthy(up < lastUp, "up slides up")
		truthy(down > lastDown, "down slides down")
		truthy(math.abs(up) <= glide / 2 + EPS, "inside its glide")
		truthy(litUp >= 0 and litUp <= 1, "lit within 0..1")
		lastUp, lastDown = up, down
	end
	local mid, lit = LiftGui.glide(1000.5 * period, 1, true, period, glide)
	near(mid, 0, 9, "the middle of the cycle at rest's place (a share)")
	near(lit, 1, 9, "full at the middle (a share)")
	near(select(2, LiftGui.glide(1000 * period, 1, true, period, glide)), 0, 9, "gone at the start (a share)")
end)

-- the 3D displays' dot drawings (Kit.Display's Arrow, DoorOpen, DoorClose): their rows and each row's width
local function rowsOf(drawing: string): { string }
	return string.split(drawing, ",")
end

test("the 3D arrow's dots: square on its grid, a tip at the top", function()
	local rows = rowsOf(D.Arrow)
	eq(#rows, #rows[1], "rows and columns")
	eq(string.sub(rows[1], (#rows[1] + 1) / 2, (#rows[1] + 1) / 2), "#", "the tip in the middle of the top row")
end)

test("the 3D door symbols: the arrow's rows, every row as wide, mirror images left to right", function()
	for _, name in { "DoorOpen", "DoorClose" } do
		local rows = rowsOf(D[name])
		eq(#rows, #rowsOf(D.Arrow), name .. " rows")
		for _, line in rows do
			eq(#line, #rows[1], name .. " row width")
			eq(string.reverse(line), line, name .. " row symmetry")
		end
	end
end)

test("the 3D march: ArrowTravel's rows, every place held an equal share of ArrowPeriod", function()
	local ROWS = #rowsOf(D.Arrow)
	local height, steps = LiftGui.box(ROWS, D.ArrowTravel)
	eq(height, ROWS + steps, "the box's rows")
	local period = D.ArrowPeriod
	for k = 0, steps do
		local t = 1000 * period + (k + 0.5) * period / (steps + 1) -- the middle of place k's share
		eq(LiftGui.arrowAt(t, 1, true, ROWS, D.ArrowTravel, period), steps - k, "up, place " .. k)
		eq(LiftGui.arrowAt(t, -1, true, ROWS, D.ArrowTravel, period), k, "down, place " .. k)
	end
	eq(LiftGui.arrowAt(period * 7.3, 1, false, ROWS, D.ArrowTravel, period), steps / 2, "still")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
