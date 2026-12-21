--!strict
-- Run: python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/travel_matrix.luau kit studio/npc/tests/kit.luau
local Kit = require("../../../../player/tests/kit_arg").load(...)
local Matrix = require("../../../../player/tests/screen_matrix")
local Edge = require("../../../../player/client/EdgeSlot")
local Hud = require("../../../../player/client/HudLayout")
local Regions = require("../../../../player/client/HudRegions")
local Scale = require("../../DalbitShared/HudLayout")
local Layout = require("../TravelLayout")
local D = Kit.Display
local R = Regions.Region
local Chat = require("../../DalbitMix/MixPanelConfig").Chat
local function check(screen: Matrix.Screen, chatOpen: boolean)
	local safe = Matrix.insets(screen, D, Kit.MoonPanel.TopbarReference)
	local movement: { [string]: Layout.Box } = {}
	local w, h = screen.w, screen.h
	local phone = Edge.phone(w, h, D.PhoneShortSide)
	local m = { Gap = D.ScreenGap, Target = D.ScreenTarget, Pad = if phone then D.ScreenCompactPad else D.ScreenPad }
	local claims: { [string]: Regions.Claim } = {}
	if screen.touch then
		local jump = Edge.jumpRule(w - safe.right, h - safe.bottom, Kit.Player)
		movement.Jump = { x = jump.x, y = jump.y, w = jump.size, h = jump.size }
		local height = h * D.ThumbstickHeightShare
		movement.Stick = { x = 0, y = h - height, w = w * D.ThumbstickWidthShare, h = height }
		for key, box in movement do
			claims[key] = {
				region = R.Touch,
				size = { w = box.w, h = box.h },
				at = box,
				priority = 3,
				visible = true,
				reservation = true,
			}
		end
	end
	local chat = if chatOpen then { x = safe.left, y = safe.top, w = Chat.Width, h = h / 3 } else nil
	local view = { w = w, h = h, movement = movement, safe = safe, chat = chat }
	local device = { w = w, h = h, safe = safe, touch = screen.touch, phone = phone, scale = Scale.scale(h, D) }
	local anchor = Hud.anchor()
	local function show(rows: number, route: boolean)
		local bounds = Layout.bounds(view, phone, m, anchor.top)
		local wanted = Layout.rows(rows, m)
			+ 2 * Layout.padding(m, phone)
			+ (if route then Layout.RouteHeight + m.Gap else 0)
		local top = Hud.openingTop(view, bounds.top, bounds.bottom, wanted, anchor, h / 2)
		local box =
			{ x = bounds.left, y = top, w = bounds.right - bounds.left, h = Hud.expand(top, wanted, bounds.bottom) }
		if view.chat then
			assert(not Regions.overlaps(box, view.chat, 0), screen.name .. " chat")
		end
		assert(box.h >= m.Target + 2 * Layout.padding(m, phone), screen.name .. " scroll viewport")
		assert(box.w >= 3 * m.Target + 2 * m.Gap + 2 * Layout.padding(m, phone), screen.name .. " pilot hold targets")
		claims.Travel =
			{ region = R.LeftStack, priority = 2, visible = true, at = box, size = { w = box.w, h = box.h } }
		claims.Notice = { region = R.Band, priority = 1, visible = true, size = { w = box.w, h = m.Target } }
		local boxes = Regions.solve(device, claims, D)
		assert(boxes.Travel ~= nil, screen.name .. " transit hidden")
		for name, other in boxes do
			if name ~= "Travel" then
				assert(not Regions.overlaps(box, other, 0), screen.name .. " overlap " .. name)
			end
		end
		return top
	end
	-- MoonBrowser allocates six target heights for a registered tab.
	assert(Layout.vipHeight(m.Target, m.Gap) <= 6 * m.Target, screen.name .. " VIP actions")
	local top = show(3, false)
	assert(show(4, true) == top, screen.name .. " picker to ride")
	assert(show(5, false) == top, screen.name .. " flight controls")
	assert(show(8, false) == top, screen.name .. " additional stops")
	view.chat = if chatOpen then nil else { x = safe.left, y = safe.top, w = Chat.Width, h = h / 3 }
	show(8, false)
	view.chat = chat
	assert(show(8, false) == top, screen.name .. " restore after chat")
end
for _, screen in Matrix.Screens do
	check(screen, false)
	check(screen, true)
end
print("PASS transit on " .. #Matrix.Screens .. " screens")
