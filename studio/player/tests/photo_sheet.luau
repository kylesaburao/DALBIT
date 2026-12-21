--!strict
-- luau studio/player/tests/photo_sheet.luau
local Photo = require("../client/PhotoSheet")
local Rules = require("../client/PhotoRules")
local Status = require("../client/MoonStatus")
local function noop() end
local value = 0
local step: Photo.Stepper = {
	name = "SPEED",
	min = 3,
	max = 10,
	value = 9,
	step = 3,
	set = function(n)
		value = n
	end,
}
local input: Photo.Controls = {
	shown = true,
	speed = step,
	fov = step,
	hints = {},
	exit = noop,
	touch = true,
	pass = false,
	staff = false,
	filter = noop,
	frame = noop,
	stamp = noop,
	stamped = false,
}
local overlay = assert(Photo.overlay(input), "camera visible")
assert(#overlay.altitude == 2 and #overlay.controls[3].cells == 1, "touch and policy-hidden extras")
assert(overlay.controls[1].cells[4].button, "speed plus").onActivated()
assert(value == step.max, "step clamped")
input.staff = true
assert(#assert(Photo.overlay(input), "staff").controls[3].cells == 4, "staff extras")
input.shown = false
assert(Photo.overlay(input) == nil, "clean frame")
local held = {}
local before, added, off = { Enabled = true }, { Enabled = true }, { Enabled = false }
Rules.holdOne(held, before)
Rules.holdOne(held, off)
Rules.holdOne(held, added)
assert(not before.Enabled and not added.Enabled, "camera hold")
Rules.release(held)
assert(before.Enabled and added.Enabled and not off.Enabled, "restore only originally visible")
local delivered = 0
local sight = Status.exposure(3, function(counted)
	if counted then
		delivered += 1
	end
end)
sight.note(true, false, true, 0)
sight.note(true, true, true, 10)
sight.note(false, true, true, 11)
sight.note(true, true, true, 24)
assert(delivered == 0, "hidden time does not count")
sight.note(true, true, true, 26)
sight.finish()
assert(delivered == 1, "one delivery")
assert(Status.flash(nil, false) == nil, "no fit")
assert(Status.goal("", "HIDE", noop) == nil, "no goal")
local Toast = require("../client/MoonToastRules")
local formats = { PointsToast = "+%d TOKEN %s", DebitToast = "-%d TOKEN %s", GiftToast = "GIFT %s" }
local patterns = Toast.patterns(formats)
local debit = Status.toast("-40 TOKEN SPILL", patterns, formats)
local amount = debit.words[1]
local reason = debit.words[2]
assert(
	amount.kind == "Amount" and amount.amount.value == -40 and reason.kind == "Heading" and reason.text == "SPILL",
	"signed amount and reason"
)
assert(
	Status.toast("GIFT MINJI", patterns, formats).icon == require("../client/HudIconShapes").Name.gift,
	"drawn gift glyph"
)
local missed = 0
local hidden = Status.exposure(3, function(ok)
	assert(not ok, "hidden notice counted")
	missed += 1
end)
hidden.note(true, true, false, 0)
hidden.note(false, true, true, 8)
hidden.finish()
hidden.finish()
assert(missed == 1, "one retry after expiry")
local m = { Support = 13, Target = 40, Gap = 8, Pad = 12, Inner = 400 }
local wide = Photo.arrange(overlay, 600, m, 12)
assert(#wide == 1 and #wide[1].cells == 9, "exit sits beside both steppers on desktop")
assert(#Photo.arrange(overlay, 270, m, 12) == 3, "narrow steppers stack")
assert(#overlay.controls == 3, "resize leaves source intact")
local lines = Photo.lines("[Z][X] SPEED|DRAG TO LOOK", { open = "[", close = "]", line = "\n", unit = "|" })
assert(lines[1] == "Z/X SPEED    DRAG TO LOOK", "key and gesture hint")
local Regions = require("../client/HudRegions")
local function rect(x: number, y: number, w: number, h: number): Regions.Rect
	return { x = x, y = y, w = w, h = h }
end
local area = rect(10, 50, 640, 290)
local stick = rect(0, 120, 250, 240)
local jump = rect(560, 260, 70, 70)
local room = Photo.room(area, stick, jump, m.Gap, 2 * m.Target + m.Gap, m.Inner)
assert(
	Regions.inside(room, area) and not Regions.overlaps(room, stick, m.Gap) and not Regions.overlaps(room, jump, m.Gap),
	"landscape controls clear touch zones"
)
local portrait = rect(0, 30, 340, 650)
local thumb = rect(0, 240, 150, 450)
local narrow = Photo.room(portrait, thumb, nil, m.Gap, 0, m.Inner)
assert(
	narrow.w == portrait.w and narrow.y == portrait.y and not Regions.overlaps(narrow, thumb, m.Gap),
	"portrait uses the space above movement"
)
local applied: string? = "start"
local choices = Photo.choices("FILTER", { { id = "one", word = "FIRST" } }, "one", function(id)
	applied = id
end, noop)
assert(choices.rows[1].cells[1].button, "choice").onActivated()
assert(applied == nil, "tap selected look again to clear")
local Sheet = require("../client/MoonSheet")
local style = { Support = 13, Target = 44, Meta = 12, Gap = 8, Pad = 12, Inner = 400 }
input.shown = true
input.hints = { "WASD FLY    E/Q UP DOWN    DRAG TO LOOK    WHEEL FOV", "Z/X SPEED    CLICK TO HIDE    P EXIT" }
local panel = assert(Photo.overlay(input), "visible staff panel")
local desktop = Photo.arrange(panel, 520, style, 12)
assert(#desktop == 4 and #desktop[1].cells == 9 and #desktop[4].cells == 3, "staff controls and two hints")
local detail = style.Meta + 2
local height = Sheet.layout(desktop, style, 520, function(cell, box)
	if cell.art ~= nil and cell.art ~= Photo.Exit then
		assert(box.h == detail and box.w == 520 and cell.button == nil, "compact, full-width reading line")
	elseif cell.button ~= nil then
		assert(box.h == style.Target and box.w >= style.Target, "preserve button targets")
	end
end)
assert(height == 2 * style.Target + style.Gap + 2 * detail, "no button-sized gap between hints")
local phone = Photo.arrange(panel, 210, style, 12)
local cues = {}
for _, row in phone do
	if row.reading then
		local cue = assert(row.cells[1].art, "hint text")
		table.insert(cues, cue)
	end
end
assert(
	#cues > #input.hints and table.concat(cues, "    ") == table.concat(input.hints, "    "),
	"wrap whole assignments"
)
assert(
	phone[#phone].cells[#phone[#phone].cells].art == Photo.Exit and #panel.altitude == 2,
	"narrow exit and altitude controls remain"
)
print("PASS camera and social status")
