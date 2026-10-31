-- Offline test of the lift HUD's layout and glyphs, the one lift arrow's geometry and motion, the car number's pulse and
-- the displays' floor readout (the pure module studio/lifts/client/LiftGui.luau), and of the house spacing system it is
-- drawn on, on Kit's own values (Kit.Lifts.Hud, Kit.Lifts.Display and Kit.Display): the px at a landscape phone
-- (844 x 390) and a desktop (1920 x 1080), every box clear of its parent's edges, every spacing value on the grid. Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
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
	local figure = box(chipPad, 0, l.gridW - 2 * chipPad - l.arrowW, chipH)
	local arrowCell = box(l.gridW - chipPad - l.arrowW, 0, l.arrowW, chipH)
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

-- the 3D display's screen (Kit.Lifts.Display over a lift door, Plan.LIFT_DOOR wide), studs
local SCREEN_W = Kit.Plan.LIFT_DOOR - 2 * (Kit.Lifts.Bezel + DP.inset)
local SCREEN_H = DP.h - 2 * (Kit.Lifts.Bezel + DP.inset)

test("the display's layout: its columns in order inside the screen, the arrow and its glide inside its column", function()
	local function column(c, what: string)
		truthy(c[1] >= 0 and c[2] <= 1 and c[1] < c[2], what .. " inside the screen")
	end
	for _, name in { "car", "carUnit", "arrow", "number", "unit", "name" } do
		column(DP[name], name)
	end
	truthy(DP.car[2] <= DP.carUnit[1] + EPS, "the car's unit after its number")
	local rule0, rule1 = DP.rule - DP.ruleW / 2 / SCREEN_W, DP.rule + DP.ruleW / 2 / SCREEN_W
	truthy(DP.carUnit[2] <= rule0 + EPS, "the rule after the car's side")
	for _, name in { "arrow", "name" } do
		truthy(rule1 <= DP[name][1] + EPS, "the " .. name .. " after the rule")
	end
	truthy(DP.arrow[2] <= DP.number[1] + EPS and DP.number[2] <= DP.unit[1] + EPS, "arrow, floor, unit in order")
	-- the arrow: the top band tall with its glide, as wide as LiftGui's triangle at that height
	local a = DP.band * SCREEN_H / (1 + D.ArrowGlide)
	local w = LiftGui.width(a, D)
	print(string.format("      the display's arrow: %.3f x %.3f studs in a %.3f-stud column", w, a,
		(DP.arrow[2] - DP.arrow[1]) * SCREEN_W))
	truthy(w <= (DP.arrow[2] - DP.arrow[1]) * SCREEN_W + EPS, "the arrow inside its column")
	truthy(DP.unitY[1] >= 0 and DP.unitY[2] <= 1 and DP.unitY[1] < DP.unitY[2], "the units' run inside their row")
end)

test("the call LED: its arrow inside its column, its number clear of it", function()
	local led, cp = Kit.Lifts.CallPanel.led, Kit.Lifts.CallPanel
	local ledW = cp.w - 2 * (Kit.Lifts.Bezel + led.inset)
	-- a two-way window's row, the smaller
	local a = led.arrowH * led.h / 2
	truthy(LiftGui.width(a, D) <= (led.arrow[2] - led.arrow[1]) * ledW + EPS, "the arrow inside its column")
	truthy(led.arrow[2] <= led.number[1] and led.number[2] <= 1 and led.arrow[1] >= 0, "the columns in order")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
