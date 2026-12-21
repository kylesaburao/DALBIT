--!strict
-- Offline tests for the top-centre toast stack (studio/player/client/HudToastStack.luau) on Kit's own values, over the
-- screen-size matrix (studio/player/tests/screen_matrix.luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_toast_stack.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The failures it catches: a toast
-- and the pilot's pill (or the staff banner) overlapping, one leaving the safe area, and the order not holding.
local Kit = require("./kit_arg").load(...)
local EdgeSlot = require("../client/EdgeSlot")
local HudRegions = require("../client/HudRegions")
local HudToastStack = require("../client/HudToastStack")
local SettingsRules = require("../client/SettingsRules")
local TopStackRules = require("../client/TopStackRules")
local ScreenMatrix = require("./screen_matrix")

type Rect = HudRegions.Rect
type Screen = HudRegions.Screen

local D = Kit.Display
local MOON = Kit.MoonPanel
local NAME = HudToastStack.Name
local SPACING: HudRegions.Spacing =
	{ ScreenMargin = D.ScreenMargin, ButtonGap = D.ButtonGap, RowGap = D.RowGap, TargetSpacing = D.TargetSpacing }
-- the screens the brief names, by matrix name
local NAMED = { "1280x600", "1366x768", "1920x1080", "1024x768", "844x390 phone", "667x375 phone" }
-- a pill's width in reference px: wide enough that a phone's room is the limit
local PILL_W = 16 * D.ButtonHeight

local passed, failed = 0, 0
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function need(box: Rect?, what: string): Rect
	if box == nil then
		error(what, 3)
	end
	return box
end

local function screenOf(m: ScreenMatrix.Screen): Screen
	return {
		w = m.w,
		h = m.h,
		scale = SettingsRules.scale(m.h, D),
		touch = m.touch,
		safe = ScreenMatrix.insets(m, D, MOON.TopbarReference),
		phone = EdgeSlot.phone(m.w, m.h, D.PhoneShortSide),
	}
end

local function sizeOf(screen: Screen, h: number): HudRegions.Size
	return { w = math.min(PILL_W * screen.scale, screen.w / 2), h = h * screen.scale }
end

local function eachNamed(fn: (m: ScreenMatrix.Screen, screen: Screen) -> ())
	local seen = 0
	for _, m in ScreenMatrix.Screens do
		if table.find(NAMED, m.name) ~= nil then
			seen += 1
			fn(m, screenOf(m))
		end
	end
	expect(seen == #NAMED, "every named screen is in the matrix")
end

-- the band's bottom as the glue gives it
local function bandOf(screen: Screen): number
	return TopStackRules.firstTop(D, screen.scale)
end

local function stackOn(screen: Screen)
	local stack = HudToastStack.new()
	stack.setScreen(screen, SPACING, bandOf(screen))
	return stack
end

test("a toast alone stands at the top of the area", function()
	eachNamed(function(m, screen)
		local stack = stackOn(screen)
		local toast = stack.claim(NAME.Toast, { w = 0, h = 0 })
		toast.show(sizeOf(screen, D.PillToastHeight))
		local box = need(toast.box(), m.name .. ": the toast has a place")
		local area = HudRegions.area(screen, SPACING)
		expect(box.y == area.y, m.name .. ": at the area's top")
		expect(math.abs(box.x + box.w / 2 - screen.w / 2) < 1e-6, m.name .. ": centred")
	end)
end)

test("a toast and the pilot's pill stack without overlap inside the safe area", function()
	eachNamed(function(m, screen)
		local stack = stackOn(screen)
		local toast = stack.claim(NAME.Toast, { w = 0, h = 0 })
		local pill = stack.claim(NAME.Pilot, { w = 0, h = 0 })
		toast.show(sizeOf(screen, D.PillToastHeight))
		pill.show(sizeOf(screen, D.PillToastHeight))
		local area = HudRegions.area(screen, SPACING)
		local a, b = need(pill.box(), m.name .. ": the pill has a place"), toast.box()
		expect(HudRegions.inside(a, area), m.name .. ": the pill is in the area")
		expect(a.y == area.y, m.name .. ": the pilot's pill is on top")
		if b ~= nil then
			expect(HudRegions.inside(b, area), m.name .. ": the toast is in the area")
			expect(not HudRegions.overlaps(a, b, 0), m.name .. ": no overlap")
			expect(b.y >= a.y + a.h, m.name .. ": the toast under the pill")
		end
	end)
end)

test("the staff banner wins the top, then the pill, then the toast", function()
	eachNamed(function(m, screen)
		local stack = stackOn(screen)
		local handles = {}
		for _, name in { NAME.Toast, NAME.Pilot, NAME.Banner } do
			local h = stack.claim(name, { w = 0, h = 0 })
			h.show(sizeOf(screen, D.PillToastHeight))
			handles[name] = h
		end
		local banner = need(handles[NAME.Banner].box(), m.name .. ": the banner has a place")
		expect(banner.y == HudRegions.area(screen, SPACING).y, m.name .. ": the banner on top")
		local last = banner.y + banner.h
		for _, name in { NAME.Pilot, NAME.Toast } do
			local b = handles[name].box()
			if b ~= nil then
				expect(b.y >= last, m.name .. ": " .. name .. " below the one above")
				last = b.y + b.h
			end
		end
	end)
end)

test("a pinned readout stays and the pill and toast stack under it", function()
	eachNamed(function(m, screen)
		local stack = stackOn(screen)
		local area = HudRegions.area(screen, SPACING)
		local readout: Rect = { x = area.x + area.w / 2 - 50, y = area.y, w = 100, h = 20 * screen.scale }
		local r = stack.claim(NAME.Readout, readout)
		r.show(readout, readout)
		local pill = stack.claim(NAME.Pilot, { w = 0, h = 0 })
		pill.show(sizeOf(screen, D.PillToastHeight))
		local box = need(r.box(), m.name .. ": the readout has a place")
		expect(box.y == readout.y, m.name .. ": the readout keeps its box")
		local p = pill.box()
		if p ~= nil then
			expect(not HudRegions.overlaps(p, readout, 0), m.name .. ": the pill clear of the readout")
		end
	end)
end)

test("hiding the pill lets the toast back up; the listener hears the change", function()
	local screen = screenOf(ScreenMatrix.Screens[1])
	local stack = stackOn(screen)
	local toast = stack.claim(NAME.Toast, { w = 0, h = 0 })
	local pill = stack.claim(NAME.Pilot, { w = 0, h = 0 })
	local heard: { Rect? } = {}
	toast.onBox(function(box)
		table.insert(heard, box)
	end)
	toast.show(sizeOf(screen, D.PillToastHeight))
	local top = need(toast.box(), "the toast has a place")
	pill.show(sizeOf(screen, D.PillToastHeight))
	local down = need(toast.box(), "the toast stays under the pill")
	expect(down.y > top.y, "the toast slides under the pill")
	pill.hide()
	local back = need(toast.box(), "the toast comes back")
	expect(back.y == top.y, "the toast returns to the top")
	expect(#heard == 3, "heard three changes, got " .. #heard)
end)

test("a claim hides when the screen has no room for it", function()
	local screen = screenOf(ScreenMatrix.Screens[1])
	local stack = stackOn(screen)
	local pill = stack.claim(NAME.Pilot, { w = 0, h = 0 })
	local toast = stack.claim(NAME.Toast, { w = 0, h = 0 })
	local area = HudRegions.area(screen, SPACING)
	pill.show({ w = 100, h = area.h })
	toast.show({ w = 100, h = 40 })
	need(pill.box(), "the pill stays")
	expect(toast.box() == nil, "the lower toast hides")
end)

-- the status pills' block as TopStack claims it: ON SHIFT, the work line and FIRST NIGHT stacked, each a pill high
local function statusSize(screen: Screen): HudRegions.Size
	local rows = 3
	return {
		w = math.min(PILL_W * screen.scale, screen.w / 2),
		h = (rows * D.PillToastHeight + (rows - 1) * D.RowGap) * screen.scale,
	}
end

local function gapOf(screen: Screen): number
	return math.max(D.RowGap * screen.scale, D.TargetSpacing)
end

test("the status block alone stands at the band's bottom (TopStackRules.firstTop), centred", function()
	eachNamed(function(m, screen)
		local stack = stackOn(screen)
		local status = stack.claim(NAME.Status, { w = 0, h = 0 })
		status.show(statusSize(screen))
		local box = need(status.box(), m.name .. ": the status block has a place")
		expect(box.y == bandOf(screen), m.name .. ": at the band's bottom")
		expect(math.abs(box.x + box.w / 2 - screen.w / 2) < 1e-6, m.name .. ": centred")
	end)
end)

test("passing messages inside the band leave the status block where it is", function()
	local tested = 0
	eachNamed(function(m, screen)
		local area = HudRegions.area(screen, SPACING)
		local room = bandOf(screen) - gapOf(screen) - area.y
		if room > 1 then
			tested += 1
			local stack = stackOn(screen)
			local status = stack.claim(NAME.Status, { w = 0, h = 0 })
			status.show(statusSize(screen))
			local before = need(status.box(), m.name .. ": the status block has a place")
			local toast = stack.claim(NAME.Toast, { w = 0, h = 0 })
			toast.show({ w = 100, h = room })
			need(toast.box(), m.name .. ": the toast has a place")
			local after = need(status.box(), m.name .. ": the status block stays")
			expect(after.y == before.y, m.name .. ": the status block did not move")
		end
	end)
	expect(tested > 0, "a named screen has a band with room for a message")
end)

test("passing messages past the band slide the status block down by the excess, a gap under the lowest", function()
	eachNamed(function(m, screen)
		local stack = stackOn(screen)
		local status = stack.claim(NAME.Status, { w = 0, h = 0 })
		local pill = stack.claim(NAME.Pilot, { w = 0, h = 0 })
		status.show({ w = 100, h = 10 })
		pill.show({ w = 100, h = bandOf(screen) })
		local p = need(pill.box(), m.name .. ": the pilot's pill has a place")
		local box = status.box()
		if box ~= nil then
			expect(box.y == p.y + p.h + gapOf(screen), m.name .. ": a gap under the pilot's pill")
			expect(box.y > bandOf(screen), m.name .. ": lower than at rest")
		end
	end)
end)

test("the status pills, the pilot's pill and a MOON toast at once stack without overlap inside the area", function()
	local seen = 0
	for _, m in ScreenMatrix.Screens do
		local screen = screenOf(m)
		local area = HudRegions.area(screen, SPACING)
		local stack = stackOn(screen)
		local status = stack.claim(NAME.Status, { w = 0, h = 0 })
		local pill = stack.claim(NAME.Pilot, { w = 0, h = 0 })
		local toast = stack.claim(NAME.Toast, { w = 0, h = 0 })
		status.show(statusSize(screen))
		pill.show(sizeOf(screen, D.PillToastHeight))
		toast.show(sizeOf(screen, D.PillToastHeight))
		local p = need(pill.box(), m.name .. ": the pilot's pill is never hidden by a status pill")
		expect(p.y == area.y, m.name .. ": the pilot's pill on top")
		local placed: { Rect } = { p }
		for _, h in { toast, status } do
			local b = h.box()
			if b ~= nil then
				table.insert(placed, b)
			end
		end
		for i, a in placed do
			expect(HudRegions.inside(a, area), m.name .. ": box " .. i .. " in the area")
			for j = i + 1, #placed do
				expect(
					not HudRegions.overlaps(a, placed[j], 0),
					m.name .. ": boxes " .. i .. " and " .. j .. " overlap"
				)
			end
		end
		-- the lower give way first: the status block never stands while the toast above it hides
		expect(status.box() == nil or toast.box() ~= nil, m.name .. ": the toast hides before the status block")
		seen += 1
	end
	expect(seen == #ScreenMatrix.Screens and seen > 0, "every matrix screen")
end)

test("the status block hides when no room is left, and comes back when the pill leaves", function()
	local screen = screenOf(ScreenMatrix.Screens[1])
	local stack = stackOn(screen)
	local area = HudRegions.area(screen, SPACING)
	local status = stack.claim(NAME.Status, { w = 0, h = 0 })
	local pill = stack.claim(NAME.Pilot, { w = 0, h = 0 })
	status.show({ w = 100, h = 40 })
	pill.show({ w = 100, h = area.h })
	need(pill.box(), "the pill stays")
	expect(status.box() == nil, "the status block hides")
	pill.hide()
	expect(status.box() ~= nil, "the status block returns")
end)

test("a bound stack accepts only the host result and restores a suppressed toast", function()
	local stack = HudToastStack.new()
	local updates = 0
	stack.bind(function()
		updates += 1
	end)
	local size = { w = D.ButtonSize, h = D.ChipHeight }
	local toast = stack.claim(NAME.Toast, size)
	toast.show(size)
	local claim = assert(stack.measure(NAME.Toast, 1, nil))
	expect(toast.box() == nil and claim.size.w == size.w, "waiting for host")
	local box = { x = 0, y = D.ScreenMargin, w = size.w, h = size.h }
	stack.apply(NAME.Toast, box)
	expect(toast.box() == box, "host placement")
	stack.apply(NAME.Toast, nil)
	expect(toast.box() == nil and stack.measure(NAME.Toast, 1, nil) ~= nil, "hidden still measured")
	stack.apply(NAME.Toast, box)
	expect(toast.box() == box, "restored")
	toast.hide()
	expect(stack.measure(NAME.Toast, 1, nil) == nil and updates == 3, "release invalidates")
end)
test("an unknown claim name is refused", function()
	local stack = HudToastStack.new()
	expect(not pcall(stack.claim, "Nope", { w = 1, h = 1 }), "refused")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`hud_toast_stack: {failed} failed`)
end
