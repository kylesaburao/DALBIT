--!strict
-- luau studio/services/ReplicatedStorage/DalbitFood/tests/carryview.luau
local View = require("../CarryView")
local Rules = require("../HotbarRules")
local v = {
	Slot = 52,
	Gap = 8,
	ObstacleGap = 8,
	Margin = 8,
	NameSeconds = 3,
	Keys = { "A", "B" },
	Gamepad = { Prev = "L", Next = "R", Use = "U", PutAway = "P" },
	Corner = 8,
	SegmentGap = 2,
	LitTransparency = 0,
	RestTransparency = 0.5,
	EatenTransparency = 0.8,
	EmptyScale = 0.4,
	EmptyText = "DRY",
}
local s: View.Snapshot<string> = {
	slots = { [1] = "a", [3] = "b" },
	equipped = "b",
	device = Rules.DEVICE.Keyboard,
	photo = false,
	decks = false,
	covered = false,
	compact = false,
	switchedAt = 3,
	now = 4,
	full = false,
}
local function plan()
	return View.plan(v, s)
end
assert(
	plan().preview == 3 and plan().name == 3 and plan().keys[3] == nil and plan().keys[1] == "1",
	"holes and key count"
)
s.hovered = "a"
assert(plan().preview == 1 and plan().focus == 3, "one hover preview")
local item = { bites = 3, left = 1, vessel = true, gear = false, dance = false, work = false }
local ring = View.ring(v, plan(), 3, item)
assert(ring.segments[1].eaten and ring.segments[3].transparency == v.LitTransparency, "clockwise")
item.left = 0
assert(View.ring(v, plan(), 3, item).emptyText == v.EmptyText, "empty vessel")
s.slots = Rules.remove(s.slots, "a")
s.now += v.NameSeconds
assert(plan().name == nil and plan().preview == 3, "lost hover and timeout")
s.full = true
s.equipped = "a"
assert(plan().full and plan().preview == nil and plan().focus == nil, "stale held item")
s.equipped = "b"
s.device = Rules.DEVICE.Touch
assert(plan().preview == nil and next(plan().keys) == nil, "touch")
s.photo = true
assert(not plan().visible, "photo")
s.decks = true
s.photo = false
assert(not plan().visible, "decks")
s.decks = false
s.covered = true
assert(not plan().visible, "no room")
s.covered = false
assert(plan().visible and plan().focus == 3, "restore")
local scale = 2
local l = Rules.layout(v, 3, (v.Slot + 2 * v.Margin) * scale, 4 * v.Slot * scale, scale, {})
local pitch = v.Slot + v.Gap
assert(
	l.scrolls and View.hit(v, l, v.Slot * scale / 2, v.Slot * scale / 2, scale, 2 * pitch) == 3,
	"scrolled scaled slot"
)
assert(
	View.hit(v, l, 0, -1, scale, 0) == nil and View.hit(v, l, 0, v.Slot * scale + 1, scale, 0) == nil,
	"outside track"
)
assert(View.hit(v, l, 0, 0, scale, v.Slot + v.Gap / 2) == nil, "gap")
s.compact = true
s.device = Rules.DEVICE.Keyboard
assert(plan().preview == nil, "compact keyboard")
print("PASS carryview")
