--!strict
-- Settings presentation at the live Kit values. From the repository root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/settings_view.luau kit studio/npc/tests/kit.luau
local Kit = require("./kit_arg").load(...)
local TextWidth = require("./text_width")
local Controls = require("../client/HudControlRules")
local Matrix = require("./screen_matrix")
local EdgeSlot = require("../client/EdgeSlot")
local HudLayout = require("../client/HudLayout")
local HudRegions = require("../client/HudRegions")
local SettingsRules = require("../client/SettingsRules")
local SettingsView = require("../client/SettingsView")
local Scale = require("../../services/ReplicatedStorage/DalbitShared/HudLayout")

local D, C = Kit.Display, Kit.Settings.Client
local rules = SettingsRules.fromConfig(function(name)
	return C[name]
end)
local function metrics(phone: boolean): SettingsView.Metrics
	return {
		Target = D.ScreenTarget,
		MeterLabel = D.ScreenMeterLabel,
		MeterValue = D.ScreenMeterValue,
		Action = if phone then D.ScreenCompactAction else D.ScreenAction,
		Gap = D.ScreenGap,
		Pad = if phone then D.ScreenCompactPad else D.ScreenPad,
		SectionGap = if phone then D.ScreenCompactSectionGap else D.ScreenSectionGap,
		Meta = if phone then D.ScreenCompactMeta else D.ScreenMeta,
		Inner = if phone then D.ScreenCompactInner else D.ScreenInner,
	}
end
local tab = SettingsView.Tab
-- A short body exposes the difference between a fresh tab and a clamped
-- shared scroll. Return to each page restores only that page's position.
local soundKey = SettingsView.scrollKey(true, tab.Sound)
local controlsKey = SettingsView.scrollKey(true, tab.Controls)
local desktopKey = SettingsView.scrollKey(false, tab.Controls)
local offsets: { [number]: number } = {}
local soundHeight = SettingsView.page(rules, true, tab.Sound, metrics(true), D.SwitchWidth).body
local controlsHeight = SettingsView.page(rules, true, tab.Controls, metrics(true), D.SwitchWidth).body
local viewport = controlsHeight - D.ScreenGap
offsets[soundKey] = SettingsView.scrollY(soundHeight, soundHeight, viewport)
assert(SettingsView.scrollY(offsets[controlsKey], controlsHeight, viewport) == 0, "first Controls visit starts at top")
offsets[controlsKey] = SettingsView.scrollY(controlsHeight, controlsHeight, viewport)
assert(SettingsView.scrollY(offsets[soundKey], soundHeight, viewport) == soundHeight - viewport, "restore Sound")
assert(SettingsView.scrollY(offsets[controlsKey], controlsHeight, viewport) == D.ScreenGap, "restore Controls")
assert(SettingsView.scrollY(offsets[controlsKey], controlsHeight, controlsHeight) == 0, "resize clamps old position")
assert(SettingsView.scrollY(-D.ScreenGap, soundHeight, viewport) == 0, "elastic overscroll")
assert(
	offsets[desktopKey] == nil and desktopKey == SettingsView.scrollKey(false, tab.Sound),
	"desktop has its own scroll"
)

local function checkRows(phone: boolean, selected: number, page: SettingsView.Page)
	local last = -D.ScreenGap
	for _, name in rules.order do
		local sound = rules.kinds[name] == SettingsRules.KIND.Slider
		local visible = not phone or sound == (selected == tab.Sound)
		local y = page.rows[name]
		assert((y ~= nil) == visible, name)
		if visible then
			assert(y >= last + D.ScreenGap, name)
			last = y + D.ScreenTarget
		end
	end
	assert(last == page.body, "canvas ends at the last visible row")
	assert(#page.headings == (if phone then 0 else #SettingsView.Labels), "headings only on desktop")
end
local function checkLabels(width: number, phone: boolean)
	local inset = Controls.rowInset(D.RingWidth, D.ButtonFocusGap)
	assert(inset - D.RingWidth >= D.ButtonFocusGap, "selection line clears the words and switch")
	local detailWidth = D.ScreenTarget - 2 * inset
	local action = if phone then D.ScreenCompactAction else D.ScreenAction
	for _, name in rules.order do
		local sound = rules.kinds[name] == SettingsRules.KIND.Slider
		local room = if sound
			then D.ScreenMeterLabel - inset
			else width - D.SwitchWidth - 2 * (D.ScreenGap + inset) - detailWidth
		local label = SettingsRules.labelOf(rules, name)
		assert(TextWidth.width(label, action) <= room, label)
	end
	for _, on in { true, false } do
		local text = SettingsView.detail(on)
		assert(text == (if on then "ON" else "OFF"), "toggle state")
		assert(TextWidth.width(text, if phone then D.ScreenCompactMeta else D.ScreenMeta) <= detailWidth, text)
	end
	local figure = if phone then D.ScreenCompactFigure else D.ScreenFigure
	assert(
		TextWidth.width(SettingsRules.readout(rules, rules.max, C.ReadoutFormat), figure) <= D.ScreenMeterValue - inset,
		"volume at maximum"
	)
	assert(width - D.ScreenMeterLabel - D.ScreenMeterValue - 2 * D.ScreenGap >= D.ScreenTarget, "slider travel")
	if phone then
		for _, label in SettingsView.Labels do
			assert(TextWidth.width(label, action) <= (width - D.ScreenGap) / #SettingsView.Labels, label)
		end
	end
end

for _, device in Matrix.Screens do
	local w, h = device.w, device.h
	local phone = EdgeSlot.phone(w, h, D.PhoneShortSide)
	local m = metrics(phone)
	local movement: { [string]: HudRegions.Rect } = {}
	if device.touch then
		local jump = EdgeSlot.jumpRule(w, h, Kit.Player)
		movement.Jump = { x = jump.x, y = jump.y, w = jump.size, h = jump.size }
		local stick = h * D.ThumbstickHeightShare
		movement.Stick = { x = 0, y = h - stick, w = w * D.ThumbstickWidthShare, h = stick }
	end
	local screen = {
		w = w,
		h = h,
		phone = phone,
		safe = Matrix.insets(device, D, Kit.MoonPanel.TopbarReference),
		movement = movement,
		scale = Scale.scale(h, D),
	}
	local shown = if phone then EdgeSlot.alone(D.EdgeButtons, C.EdgeSelf) else {}
	local disc, right = SettingsView.rail(screen, D.EdgeButtons, C.EdgeSelf, shown, D)
	assert(disc ~= nil, device.name)
	local railRight = w - screen.safe.right - math.floor(math.max(0, D.ScreenMargin * screen.scale - screen.safe.right))
	local center = railRight - math.floor(D.ButtonSize * screen.scale) / 2
	assert(disc.x == math.ceil(center - disc.w / 2), device.name .. " right inset counted once")
	local anchor = HudLayout.anchor()
	local safe = screen.safe
	local spans: { EdgeSlot.Span } = {}
	for _, name in string.split(D.EdgeButtons, ",") do
		local before = SettingsView.rail(screen, D.EdgeButtons, name, {}, D)
		assert(before ~= nil, name)
		table.insert(spans, { y = before.y, h = before.h })
	end
	local midpoint = assert(EdgeSlot.midpoint(spans))
	assert(SettingsView.midpoint(screen, D.EdgeButtons, {}, D) == midpoint, device.name .. " full rail")
	local single = SettingsView.midpoint(screen, D.EdgeButtons, EdgeSlot.alone(D.EdgeButtons, C.EdgeSelf), D)
	if phone then
		assert(single == disc.y + disc.h / 2, device.name .. " return disc")
	end
	local opening: number? = nil
	for _, selected in { tab.Controls, tab.Sound, tab.Controls } do
		local page = SettingsView.page(rules, phone, selected, m, D.SwitchWidth)
		checkRows(phone, selected, page)
		local function panel(height: number)
			return HudLayout.panel(screen, right, page.width, height, m.Gap, anchor, midpoint, page.minimum)
		end
		local box = panel(page.height)
		checkLabels(page.minimum.w - 2 * m.Pad, phone)
		local crowded = table.clone(screen) :: HudLayout.PanelScreen
		crowded.chat = { x = 0, y = 0, w = right - page.minimum.w, h = h }
		local hidden = HudLayout.panel(crowded, right, page.width, page.height, m.Gap, anchor, midpoint, page.minimum)
		assert(hidden.w == 0 and hidden.h == 0, device.name .. " narrow chat")
		assert(panel(page.height).y == box.y, device.name .. " restore after chat")
		checkLabels(box.w - 2 * m.Pad, phone)
		local _, room = Controls.body(box.h, m.Pad, if phone then 2 else 1, m.Target, m.Gap)
		assert(room == math.min(page.body, box.h - (page.height - page.body)), device.name)
		local tall = panel(page.height + h)
		local short = panel(page.minimum.h)
		if opening == nil then
			local bottom = h - safe.bottom - m.Gap
			for _, control in movement do
				if control.x < box.x + box.w + m.Gap and control.x + control.w + m.Gap > box.x then
					bottom = math.min(bottom, control.y - m.Gap)
				end
			end
			local expected = math.max(safe.top + m.Gap, math.min(midpoint - page.height / 2, bottom - page.height))
			assert(math.round(box.y) == math.round(expected), device.name .. " centered on opening")
			opening = box.y
			-- Changing disc presence while open must not restart centering.
			midpoint = disc.y + disc.h
		end
		assert(box.y == opening and box.y == tall.y and short.y == box.y, device.name)
		assert(box.h <= page.height and tall.y + tall.h <= h - screen.safe.bottom, device.name)
		assert(box.h - (page.height - page.body) >= m.Target, device.name .. " needs at least one full scroll row")
		assert(not HudRegions.overlaps(disc, tall, m.Gap), device.name .. " disc")
		for key, control in movement do
			assert(not HudRegions.overlaps(control, tall, m.Gap), device.name .. " " .. key)
		end
	end
	print("PASS Settings sections, top and body cap on " .. device.name)
end
