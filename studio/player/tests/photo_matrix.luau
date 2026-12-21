--!strict
-- Run: python3 studio/gates/luau_bundle.py studio/player/tests/photo_matrix.luau kit studio/npc/tests/kit.luau
local Kit = require("./kit_arg").load(...)
local Matrix = require("./screen_matrix")
local Edge = require("../client/EdgeSlot")
local Regions = require("../client/HudRegions")
local Layout = require("../../services/ReplicatedStorage/DalbitShared/HudLayout")
local Type = require("../client/HudTypeRules")
local Font = require("../client/HudFontMetrics")
local Photo = require("../client/PhotoSheet")
local Sheet = require("../client/MoonSheet")
local D = Kit.Display
local m = {
	Support = D.ScreenCompactSupport,
	Target = D.ScreenTarget,
	Gap = D.ScreenGap,
	Meta = D.ScreenCompactMeta,
	Pad = D.ScreenCompactPad,
	Inner = D.ScreenCompactInner,
}
local function noop() end
local step = { name = "SPEED", min = 2, max = 24, step = 2, value = 8, set = noop }
local overlay = assert(
	Photo.overlay({
		shown = true,
		touch = true,
		speed = step,
		fov = step,
		hints = {},
		exit = noop,
		filter = noop,
		frame = noop,
		stamp = noop,
		stamped = false,
		pass = true,
		staff = false,
	}),
	"visible photo panel"
)
local function textWidth(words: string): number
	return Type.box(words, m.Support, Font.width)
end
local fly = Photo.flyWidth(m, D.ChipPaddingX)
local insets = 2 * D.ChipPaddingX
for _, s in Matrix.Screens do
	if not s.touch or not Edge.phone(s.w, s.h, D.PhoneShortSide) then
		continue
	end
	local safe = Matrix.insets(s, D, Kit.MoonPanel.TopbarReference)
	local scale = Layout.scale(s.h, D)
	local screen = { w = s.w, h = s.h, scale = scale, safe = safe, touch = true, phone = true }
	local area = Regions.area(screen, D)
	local height = s.h * D.ThumbstickHeightShare
	local stick = { x = 0, y = s.h - height, w = s.w * D.ThumbstickWidthShare, h = height }
	local rule = Edge.jumpRule(s.w - safe.right, s.h - safe.bottom, Kit.Player)
	local jump = { x = rule.x, y = rule.y, w = rule.size, h = rule.size }
	local keys = Sheet.layout(overlay.altitude, m, fly, function(cell, box)
		local word = assert(cell.art, "altitude control")
		assert(box.w - insets >= textWidth(word), s.name .. " " .. word)
	end)
	local room =
		Photo.room(area, stick, jump, math.max(m.Gap, D.RowGap * scale), keys, m.Inner + 3 * m.Target + 2 * m.Gap)
	local width = room.w - 2 * m.Gap
	local exit = 0
	for _ = 1, 2 do
		local rows = Photo.arrange(overlay, width, m, D.ChipPaddingX)
		Sheet.layout(rows, m, width, function(cell, box)
			if cell.art == Photo.Exit then
				exit += 1
				assert(box.w - insets >= textWidth(Photo.Exit), s.name .. " exit")
			end
			if cell.button or cell.art == Photo.Exit then
				assert(box.w >= m.Target and box.h >= m.Target, s.name .. " target")
			end
		end)
	end
	assert(exit == 2, s.name .. " one EXIT before and after restore")
	local claims: { [string]: Regions.Claim } = {}
	local movement: { [string]: Regions.Rect } = { Stick = stick, Jump = jump }
	for name, box in movement do
		claims[name] = {
			region = Regions.Region.Touch,
			at = box,
			size = { w = box.w, h = box.h },
			priority = 3,
			visible = true,
			reservation = true,
		}
	end
	claims.Top = {
		region = Regions.Region.Band,
		startX = room.x,
		size = { w = room.w, h = room.h },
		priority = 2,
		visible = true,
	}
	claims.Fly = { region = Regions.Region.Touch, size = { w = fly, h = keys }, priority = 1, visible = true }
	local solved = Regions.solve(screen, claims, D)
	assert(solved.Top and solved.Fly, s.name .. " camera claims")
end
print("PASS photo phone matrix", textWidth(Photo.Exit), textWidth(Photo.Down), fly)
