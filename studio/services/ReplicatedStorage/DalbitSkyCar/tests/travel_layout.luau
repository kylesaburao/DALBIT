--!strict
-- Run: luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/travel_layout.luau
local Layout = require("../TravelLayout")
local m = { Target = 50, Gap = 10, Pad = 14 }
local screen: Layout.Screen = {
	w = 667,
	h = 375,
	safe = { left = 45, top = 44, right = 45, bottom = 20 },
	movement = { Stick = { x = 0, y = 225, w = 222, h = 150 }, Jump = { x = 505, y = 220, w = 100, h = 100 } },
	chat = nil,
}
local b = Layout.bounds(screen, true, m, nil)
assert(b.left >= screen.movement.Stick.w + m.Gap and b.right + m.Gap <= screen.movement.Jump.x, "clear thumb and jump")
assert(b.bottom == screen.h - screen.safe.bottom - m.Gap, "safe bottom")
local window = { x = 0, y = 0, w = 320, h = 122 }
screen.chat = window
local chat = Layout.bounds(screen, true, m, nil)
assert(chat.left >= window.w + m.Gap and chat.bottom <= screen.movement.Jump.y - m.Gap, "move beside chat")
screen.w, screen.h = 375, 667
screen.movement = { Stick = { x = 0, y = 420, w = 125, h = 247 } }
local tall = Layout.bounds(screen, true, m, nil)
assert(
	tall.top == window.h + m.Gap and tall.bottom == screen.movement.Stick.y - m.Gap,
	"portrait between chat and stick"
)
assert(Layout.rows(3, m) == 3 * m.Target + 2 * m.Gap, "row gaps")
local start, y = Layout.point(0, 300)
local finish, last = Layout.point(1, 300)
local middle, peak = Layout.point(0.5, 300)
assert(start < middle and middle < finish and y == last and peak < y and middle == 150, "route arch")
print("PASS travel layout")
