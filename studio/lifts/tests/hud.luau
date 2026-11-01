-- Offline test of the lift HUD's layout and glyphs, the one lift arrow's geometry and motion, the car number's pulse and
-- the displays' floor readout and the 3D displays' and call LEDs' one-row layouts (the pure module
-- studio/lifts/client/LiftGui.luau), and of the house spacing system it is drawn on, on Kit's own values (Kit.Lifts.Hud,
-- Kit.Lifts.Display and Kit.Display): the px at a landscape phone (844 x 390) and a desktop (1920 x 1080), every box
-- clear of its parent's edges, every spacing value on the grid; every display row and LED line, for every live floor,
-- every figure a ride passes and every car number, clear of the frame, the rule and every other text by the base unit. Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- architecture_test.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/lifts/tests/hud.luau studio/build/Plan.luau kit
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
-- the context plan (generated data, required as a file), so Kit's live floors include the street and the Sky Garden as
-- in the place: Kit finds it as script.Parent.Parent's DalbitContext.ContextPlan
modules.ContextPlan = require("../../context/ContextPlan")
local context = {
	FindFirstChild = function(_, name)
		return if name == "ContextPlan" then "ContextPlan" else nil
	end,
}
local up = {
	FindFirstChild = function(_, name)
		return if name == "DalbitContext" then context else nil
	end,
}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan", Parent = up } },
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
local HUD, D, DP = Kit.Lifts.Hud, Kit.Display, Kit.Lifts.Display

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
	return LiftGui.place(screen.view, screen.view - TOPBAR, screen.width, FLOORS, NUMBER_W, NAME_W, D.TitleTextSize, HUD, D)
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
	eq(l.titleH, math.max(D.ChipHeight, D.TitleTextSize), "the title row: the larger of ChipHeight and the title's size")
	eq(l.titleH % D.Unit, 0, "the title row on the Unit grid")
	eq(l.panelH, 2 * D.PanelPadding + l.titleH + 2 * D.SectionGap + 3 * D.ChipHeight + D.RowGap, "the panel's height")
	near(l.panelW * a.scale, 246.4, 1, "the panel's width (px)")
	near(l.panelH * a.scale, 170.8, 1, "the panel's height (px)")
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
	near(l.panelH * a.scale, 464.8, 1, "the panel's height (px)")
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
	local title = box(pad, pad, l.gridW, l.titleH)
	local floors = box(pad, pad + l.titleH + D.SectionGap, l.gridW, l.floorsH)
	local doors = box(pad, floors.y + l.floorsH + D.SectionGap, l.gridW, chipH)
	for _, b in { { title, "title" }, { floors, "floors" }, { doors, "door row" } } do
		inside(b[1], inner, pad, where .. " the " .. b[2] .. " in the panel")
	end
	eq(doors.y + chipH + pad, l.panelH, where .. " the panel ends PanelPadding under the door row")
	-- the title's figure and the arrow's glide, ChipPaddingX in from the title's ends and clear of each other
	local titleRow = box(0, 0, l.gridW, l.titleH)
	local figure = box(chipPad, 0, l.gridW - 2 * chipPad - l.arrowW, l.titleH)
	local arrowCell = box(l.gridW - chipPad - l.arrowW, 0, l.arrowW, l.titleH)
	inside(box(figure.x, figure.y, figure.w, 0), box(chipPad, 0, l.gridW - 2 * chipPad, l.titleH), 0, where .. " figure")
	truthy(figure.x + figure.w <= arrowCell.x + EPS, where .. " the figure clear of the arrow")
	truthy(D.TitleTextSize <= l.titleH, where .. " the figure's text within the title's height")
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

test("the HUD arrow: its box and its glide inside the title row", function()
	for _, screen in { PHONE, DESKTOP } do
		local l = at(screen).layout
		local tri = LiftGui.triangle(l.arrow, 1, D)
		eq(tri.w, l.arrowW, "the arrow's width is the layout's")
		near(l.arrow * (1 + D.ArrowGlide), D.ChipHeight, 9, "the arrow and its glide fill the title's height")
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

-- the 3D car panels' dot drawings (Kit.Display's DoorOpen, DoorClose): their rows and each row's width
local function rowsOf(drawing: string): { string }
	return string.split(drawing, ",")
end

test("the 3D door symbols: as many rows each, every row as wide, mirror images left to right", function()
	local rows = #rowsOf(D.DoorOpen)
	for _, name in { "DoorOpen", "DoorClose" } do
		local lines = rowsOf(D[name])
		eq(#lines, rows, name .. " rows")
		for _, line in lines do
			eq(#line, #lines[1], name .. " row width")
			eq(string.reverse(line), line, name .. " row symmetry")
		end
	end
end)

-- ---------------------------------------------------------------- the arrow
-- the distance from point (px, py) to the segment p..q
local function toSegment(px: number, py: number, p, q): number
	local dx, dy = q[1] - p[1], q[2] - p[2]
	local k = math.clamp(((px - p[1]) * dx + (py - p[2]) * dy) / (dx * dx + dy * dy), 0, 1)
	local ex, ey = px - (p[1] + k * dx), py - (p[2] + k * dy)
	return math.sqrt(ex * ex + ey * ey)
end
-- whether (px, py) is inside the triangle a, b, c (either winding), within eps
local function inTriangle(px: number, py: number, a, b, c, eps: number): boolean
	local function side(p, q)
		return (q[1] - p[1]) * (py - p[2]) - (q[2] - p[2]) * (px - p[1])
	end
	local s1, s2, s3 = side(a, b), side(b, c), side(c, a)
	return (s1 >= -eps and s2 >= -eps and s3 >= -eps) or (s1 <= eps and s2 <= eps and s3 <= eps)
end
-- a pill's straight part's ends (its round ends' centres)
local function pillEnds(p)
	local half = p.length / 2 - p.thickness / 2
	local c, s = math.cos(math.rad(p.rotation)), math.sin(math.rad(p.rotation))
	return { p.x - c * half, p.y - s * half }, { p.x + c * half, p.y + s * half }
end
-- whether the drawn frames cover (px, py): a pill (within its half thickness of its straight part) or a row
local function covered(tri, px: number, py: number, eps: number): boolean
	for _, p in tri.pills do
		local a, b = pillEnds(p)
		if toSegment(px, py, a, b) <= p.thickness / 2 + eps then
			return true
		end
	end
	for _, r in tri.rows do
		if px >= r.x - eps and px <= r.x + r.w + eps and py >= r.y - eps and py <= r.y + r.h + eps then
			return true
		end
	end
	return false
end
-- whether (px, py) is in the rounded triangle (within r of its sharp triangle): true or false, or nil within tol of
-- its outline, where sampling cannot tell
local function inShape(tri, px: number, py: number, tol: number): boolean?
	local c = tri.corners
	if inTriangle(px, py, c[1], c[2], c[3], 0) then
		return true
	end
	local d = math.min(toSegment(px, py, c[1], c[2]), toSegment(px, py, c[2], c[3]), toSegment(px, py, c[3], c[1]))
	if math.abs(d - tri.r) <= tol then
		return nil
	end
	return d < tri.r
end

-- the arrow at a few heights (GUI units and studs alike: the geometry is scale-free) each way
local HEIGHTS = { 1, 0.15, 24 }

test("the arrow: its box exactly, the corners' radius ArrowRound of its height, the sharp triangle ArrowAspect", function()
	for _, h in HEIGHTS do
		for _, dir in { 1, -1 } do
			local tri = LiftGui.triangle(h, dir, D)
			near(tri.r / h, D.ArrowRound, 9, "the corners' radius (a share of the height)")
			local c = tri.corners
			near((c[3][1] - c[2][1]) / math.abs(c[2][2] - c[1][2]), D.ArrowAspect, 9, "the sharp triangle's aspect")
			eq(tri.w, LiftGui.width(h, D), "its width")
			-- the extremes of the shape (the sharp corners grown by r) are the box's edges
			local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
			for _, p in c do
				x0, x1 = math.min(x0, p[1] - tri.r), math.max(x1, p[1] + tri.r)
				y0, y1 = math.min(y0, p[2] - tri.r), math.max(y1, p[2] + tri.r)
			end
			truthy(math.abs(x0 + tri.w / 2) < EPS and math.abs(x1 - tri.w / 2) < EPS, "the shape spans its width")
			truthy(math.abs(y0 + h / 2) < EPS and math.abs(y1 - h / 2) < EPS, "the shape spans its height")
			-- the tip on the way's side
			truthy(math.sign(-c[1][2]) == dir, "the tip points its way")
		end
	end
end)

test("the arrow: three pills 2r thick ending on the sharp corners, every frame inside the box", function()
	for _, h in HEIGHTS do
		for _, dir in { 1, -1 } do
			local tri = LiftGui.triangle(h, dir, D)
			eq(#tri.pills, 3, "pills")
			local ends = {}
			for _, p in tri.pills do
				near(p.thickness / 2, tri.r, 9, "a pill's half thickness (its ends' radius)")
				local a, b = pillEnds(p)
				for _, e in { a, b } do
					local hit = false
					for _, corner in tri.corners do
						hit = hit or (math.abs(e[1] - corner[1]) < 1e-9 * h and math.abs(e[2] - corner[2]) < 1e-9 * h)
					end
					truthy(hit, "a pill's end on a sharp corner")
					table.insert(ends, e)
				end
				-- its box: the straight part's projection and the round ends' radius
				local half = p.length / 2 - tri.r
				local ex = math.abs(math.cos(math.rad(p.rotation))) * half + tri.r
				local ey = math.abs(math.sin(math.rad(p.rotation))) * half + tri.r
				truthy(math.abs(p.x) + ex <= tri.w / 2 + EPS and math.abs(p.y) + ey <= h / 2 + EPS, "a pill inside the box")
			end
			eq(#ends, 6, "two ends a pill")
			for _, r in tri.rows do
				truthy(r.x >= -tri.w / 2 - EPS and r.x + r.w <= tri.w / 2 + EPS, "a row inside the width")
				truthy(r.y >= -h / 2 - EPS and r.y + r.h <= h / 2 + EPS, "a row inside the height")
			end
		end
	end
end)

test("the arrow: the rows inside the sharp triangle, their tops at most r apart", function()
	for _, h in HEIGHTS do
		for _, dir in { 1, -1 } do
			local tri = LiftGui.triangle(h, dir, D)
			truthy(#tri.rows >= 1, "rows")
			local c = tri.corners
			local hi = math.abs(c[2][2] - c[1][2])
			local last = 0 -- the depth from the tip of the last row's narrow end
			for _, r in tri.rows do
				for _, p in { { r.x, r.y }, { r.x + r.w, r.y }, { r.x, r.y + r.h }, { r.x + r.w, r.y + r.h } } do
					truthy(inTriangle(p[1], p[2], c[1], c[2], c[3], 1e-9 * h), "a row's corner in the sharp triangle")
				end
				local depth = if dir > 0 then r.y - c[1][2] else c[1][2] - (r.y + r.h)
				truthy(depth - last <= tri.r + 1e-9 * h, "a row's narrow end at most r past the last")
				last = depth
			end
			truthy(hi - last <= tri.r + 1e-9 * h, "the last row's narrow end at most r from the base")
		end
	end
end)

test("the arrow: the frames cover the rounded triangle and nothing else (sampled)", function()
	local N = 120
	for _, h in HEIGHTS do
		for _, dir in { 1, -1 } do
			local tri = LiftGui.triangle(h, dir, D)
			local tol = 1e-6 * h
			for i = 0, N do
				for j = 0, N do
					local px, py = (i / N - 0.5) * tri.w, (j / N - 0.5) * h
					local inside, drawn = inShape(tri, px, py, tol), covered(tri, px, py, 0)
					if inside ~= nil and inside ~= drawn then
						error(string.format("h %g dir %d: (%.4f, %.4f) in the shape %s, drawn %s", h, dir, px, py,
							tostring(inside), tostring(drawn)))
					end
				end
			end
		end
	end
end)

test("the arrow: symmetric left to right, and the down arrow the up one upside down", function()
	for _, h in HEIGHTS do
		local up, down = LiftGui.triangle(h, 1, D), LiftGui.triangle(h, -1, D)
		for _, tri in { up, down } do
			-- the pills: the base's on the axis, level; the sloping two each other's mirror
			local base, slopes = nil, {}
			for _, p in tri.pills do
				if math.abs(p.x) < EPS then
					base = p
				else
					table.insert(slopes, p)
				end
			end
			truthy(base and math.abs(math.sin(math.rad(base.rotation))) < EPS, "the base's pill level on the axis")
			eq(#slopes, 2, "two sloping pills")
			near(slopes[1].x + slopes[2].x, 0, 9, "the sloping pills mirrored across")
			near(slopes[1].y - slopes[2].y, 0, 9, "the sloping pills level with each other")
			near(slopes[1].length - slopes[2].length, 0, 9, "the sloping pills as long")
			for _, r in tri.rows do
				near(r.x + r.w / 2, 0, 9, "a row centred")
			end
		end
		eq(#up.rows, #down.rows, "as many rows each way")
		for k, r in up.rows do
			local m = down.rows[k]
			near(r.y + r.h + m.y, 0, 9, "row " .. k .. " mirrored top to bottom")
			near(r.w - m.w, 0, 9, "row " .. k .. " as wide")
		end
	end
end)

-- ---------------------------------------------------------------- the pulse and the readout
test("the car number's pulse: full, dimmed CarPulseDim at its middle, steady when calm", function()
	near(LiftGui.pulse(1000 * D.CarPulse, false, D), 1, 9, "full at a cycle's start")
	near(LiftGui.pulse(1000.5 * D.CarPulse, false, D), 1 - D.CarPulseDim, 9, "the dim end at its middle")
	for k = 0, 10 do
		local t = 1000 * D.CarPulse + k / 10 * D.CarPulse
		local v = LiftGui.pulse(t, false, D)
		truthy(v >= 1 - D.CarPulseDim - EPS and v <= 1 + EPS, "within its range")
		eq(LiftGui.pulse(t, true, D), 1, "calm: steady at full")
	end
end)

test("the floor readout: a numeral takes FloorUnit after it, G none", function()
	local unit = DP.FloorUnit
	for _, label in { "150", "151", "181", "160" } do
		local figure, u = LiftGui.floor(label, unit)
		eq(figure, label, label .. "'s figure")
		eq(u, unit, label .. "'s unit")
	end
	local figure, u = LiftGui.floor(Kit.Lifts.STREET, unit)
	eq(figure, Kit.Lifts.STREET, "G's figure")
	eq(u, "", "G's unit")
end)

-- ---------------------------------------------------------------- the 3D displays' rows
-- Offline the texts' widths come from Kit.Lifts.Display.estimate's model (LiftGui.estimate: wider than the face's own,
-- as LiftBuild uses it where TextService cannot measure); in the place LiftBuild measures them with TextService. The
-- live floors are all four (G, 150, 151, 181: the context plan loaded), so the longest names, 하늘정원 SKY GARDEN, are
-- in the row.
local L = Kit.Lifts
local KEYS = {}
for key in L.Floors do
	table.insert(KEYS, key)
end
table.sort(KEYS, function(a, b)
	return L.Floors[a].n < L.Floors[b].n
end)
local function widthOf(text: string): number
	return LiftGui.estimate(text, DP.estimate)
end
local NUMBERS = {}
for _, number in L.Numbers do
	table.insert(NUMBERS, number)
end
table.sort(NUMBERS)
local FIGURES = LiftGui.figures(KEYS, function(key)
	return L.Floors[key].n
end)

-- a display's screen (over a lift door, Plan.LIFT_DOOR wide, and in the car, as wide), its SurfaceGui's px
local SCREEN_W = (Kit.Plan.LIFT_DOOR - 2 * (L.Bezel + DP.inset)) * DP.pps
local SCREEN_H = (DP.h - 2 * (L.Bezel + DP.inset)) * DP.pps
local ROW = LiftGui.displayRow(LiftGui.rowWidths(KEYS, L.Floors, L.Numbers, DP, widthOf), SCREEN_W, SCREEN_H,
	DP.ruleW * DP.pps, D, DP)

-- a text's ink in piece (a label of a row whose baseline is `baseline`): across, the text's width at the piece's size
-- (rounded up to a px, as TextBounds is) from its alignment's side; down, a figure on the baseline to the cap height,
-- any other text its whole line
local function inkOf(piece, text: string, width: number, baseline: number)
	local w = LiftGui.textBox(width, piece.size) -- as the engine's TextBounds: rounded up to a whole px
	local x = if piece.align == "Right" then piece.x + piece.w - w else piece.x
	if LiftGui.isFigure(text) then
		return box(x, baseline - DP.cap * piece.size, w, DP.cap * piece.size)
	end
	return box(x, baseline - (1 - DP.descent) * piece.size, w, piece.size)
end

-- every ink of `inks` ({ name, box }) inside a frame W by H at least `edge` from its sides, and every two at least
-- `unit` apart across or down
local function clear(inks, W: number, H: number, edge: number, unit: number, what: string)
	for _, a in inks do
		local b = a[2]
		truthy(b.x >= edge - EPS and b.y >= edge - EPS and b.x + b.w <= W - edge + EPS and b.y + b.h <= H - edge + EPS,
			string.format("%s: %s %.2f, %.2f, %.2f x %.2f within %.2f of the frame (%.0f x %.0f)", what, a[1], b.x, b.y,
				b.w, b.h, edge, W, H))
	end
	for i = 1, #inks do
		for j = i + 1, #inks do
			local p, q = inks[i][2], inks[j][2]
			local across = math.max(q.x - (p.x + p.w), p.x - (q.x + q.w))
			local down = math.max(q.y - (p.y + p.h), p.y - (q.y + q.h))
			truthy(math.max(across, down) >= unit - EPS, string.format("%s: %s and %s %.2f apart, under the unit %d", what,
				inks[i][1], inks[j][1], math.max(across, down), unit))
		end
	end
end

test("the display's row: the sizes one scale, the car's number the largest, the units and names smaller", function()
	local z = ROW.sizes
	print(string.format("      the row on %.0f x %.0f px: car %d, figure %d, units %d, names %d px (the car's %.2f studs)",
		SCREEN_W, SCREEN_H, z.car, z.figure, z.unit, z.names, z.car / DP.pps))
	for name, share in DP.type do
		truthy(z[name] == math.floor(z.car / DP.type.car * share + EPS) or math.abs(z[name] / z.car - share / DP.type.car)
			< 1 / z.car, name .. ": its share of the car's size")
	end
	truthy(z.car > z.figure and z.figure > z.unit and z.figure > z.names, "the car's number the largest, then the figure")
	truthy(z.car <= DP.textMax, "within Roblox's largest TextSize")
	-- as large as fits: the row fills the width inside its margins, but for the sizes' rounding
	near(ROW.left, DP.margin, 9, "the row from the left margin")
	truthy(ROW.right <= SCREEN_W - DP.margin + EPS, "the row inside the right margin")
	local spare = SCREEN_W - 2 * DP.margin - (ROW.right - ROW.left)
	print(string.format("      the row %.1f px wide, %.1f px to spare (after the names)", ROW.right - ROW.left, spare))
end)

test("the display's row: one baseline, the sections' padding and an equal gap either side of the rule", function()
	for _, name in { "car", "carUnit", "number", "unit", "name" } do
		local p = ROW[name]
		near(p.y + p.h - DP.descent * p.size, ROW.baseline, 9, name .. "'s baseline")
	end
	local before = ROW.rule.x - (ROW.carUnit.x + ROW.carUnit.w)
	local after = ROW.arrowBox.x - (ROW.rule.x + ROW.rule.w)
	near(before, DP.pad + DP.ruleGap, 9, "the car's section to the rule")
	near(after, before, 9, "the rule to the floor's section, as far")
	near(ROW.car.x - ROW.left, DP.pad, 9, "the car's section's padding")
	near(ROW.right - (ROW.name.x + ROW.name.w), DP.pad, 9, "the floor's section's padding")
	for _, name in { "margin", "pad", "ruleGap", "space", "unitGap" } do
		truthy(DP[name] > 0 and DP[name] % D.Unit == 0, name .. ": a whole multiple of the unit")
	end
	-- the arrow: as tall as the figures, its glide box (1 + ArrowGlide) of it, as wide as LiftGui's triangle
	near(ROW.arrow, DP.cap * ROW.sizes.figure, 9, "the arrow as tall as the figures")
	near(ROW.arrowBox.h, ROW.arrow * (1 + D.ArrowGlide), 9, "its glide box")
	near(ROW.arrowBox.w, LiftGui.width(ROW.arrow, D), 9, "its width")
end)

test("the display's row: every car, every figure a ride passes, every floor's names clear of the frame, the rule and each other", function()
	local n = 0
	local B = ROW.baseline
	for _, number in NUMBERS do
		for _, text in FIGURES do
			local figure, unit = LiftGui.floor(text, DP.FloorUnit)
			for _, key in KEYS do
				local names = LiftGui.names(L.Floors[key].ko, L.Floors[key].en)
				local inks = {
					{ "the car's number " .. number, inkOf(ROW.car, number, widthOf(number), B) },
					{ "호기", inkOf(ROW.carUnit, DP.CarUnit, widthOf(DP.CarUnit), B) },
					{ "the rule", ROW.rule },
					{ "the arrow's glide", ROW.arrowBox },
					{ "the figure " .. figure, inkOf(ROW.number, figure, LiftGui.figureWidth(figure, widthOf), B) },
					{ "the names " .. names, inkOf(ROW.name, names, widthOf(names), B) },
				}
				if unit ~= "" then
					table.insert(inks, { "층", inkOf(ROW.unit, unit, widthOf(unit), B) })
				end
				-- each text inside its own column
				for _, pair in { { ROW.car, 1 }, { ROW.number, 5 }, { ROW.name, 6 } } do
					local p, ink = pair[1], inks[pair[2]][2]
					truthy(ink.x >= p.x - EPS and ink.x + ink.w <= p.x + p.w + EPS, inks[pair[2]][1] .. " in its column")
				end
				clear(inks, SCREEN_W, SCREEN_H, DP.margin, D.Unit, "car " .. number .. " at " .. text .. ", " .. key)
				n += 1
			end
		end
	end
	print(string.format("      %d rows: %d cars x %d figures (%s to %s) x %d floors' names", n, #NUMBERS, #FIGURES,
		FIGURES[1], FIGURES[#FIGURES], #KEYS))
end)

test("the call LED: each line one row, clear of the frame and of the other line, for every car", function()
	local led, cp = L.CallPanel.led, L.CallPanel
	local W, H = (cp.w - 2 * (L.Bezel + led.inset)) * led.pps, led.h * led.pps
	local px = led.pps / DP.pps
	local slots = 0
	for _ in L.Ways do
		slots += 1
	end
	local l = LiftGui.ledRows(LiftGui.rowWidths(KEYS, L.Floors, L.Numbers, DP, widthOf).car, W, H, slots, px, D, led, DP)
	print(string.format("      the LED on %.0f x %.0f px: its digits %d px (%.2f studs), the arrow %.1f px tall", W, H,
		l.size, l.size / led.pps, l.rowH))
	near(l.number.y + l.number.h - DP.descent * l.size, l.rowH, 9, "the digits' baseline the line's foot")
	near(l.rowH, DP.cap * l.size, 9, "the arrow as tall as the digits")
	for _, name in { "margin", "rowGap", "space" } do
		truthy(led[name] > 0 and led[name] % D.Unit == 0, name .. ": a whole multiple of the unit")
	end
	for n = 1, slots do
		for _, number in NUMBERS do
			local inks = {}
			for k = 1, n do
				local top = LiftGui.ledTop(l, k, n, H)
				local w = LiftGui.textBox(widthOf(number), l.size)
				local ax, nx = LiftGui.ledLine(l, widthOf(number), W)
				local a = l.arrow
				table.insert(inks, { "line " .. k .. "'s arrow", box(ax, top + a.y, a.w, a.h) })
				table.insert(inks, { "line " .. k .. "'s " .. number, box(nx, top + l.rowH - DP.cap * l.size, w,
					DP.cap * l.size) })
				truthy(w <= l.number.w + EPS, number .. " in its column")
				truthy(math.abs(ax - (W - (nx + w))) < EPS,
					"line " .. k .. " with " .. number .. ": as far from the left as the right")
				truthy(math.abs(nx - (ax + a.w) - led.space * px) < EPS, "the number space after the arrow")
			end
			clear(inks, W, H, led.margin * px, D.Unit * px, n .. " lines, car " .. number)
		end
	end
	-- a lit call with no car yet: the arrow alone, centred
	local ax = LiftGui.ledLine(l, 0, W)
	near(ax, W - (ax + l.arrow.w), 9, "the arrow alone, centred")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
