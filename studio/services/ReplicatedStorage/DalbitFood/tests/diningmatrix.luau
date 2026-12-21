--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/diningmatrix.luau kit studio/npc/tests/kit.luau
-- Real target and movement reserves, sharing an anchor as pages change.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local Screens = require("../../../../player/tests/screen_matrix")
local Edge = require("../../../../player/client/EdgeSlot")
local Disc = require("../../../../player/client/EdgeDiscRules")
local Hud = require("../../../../player/client/HudLayout")
local Fonts = require("../../../../player/client/HudFontMetrics")
local TypeRules = require("../../../../player/client/HudTypeRules")
local function measure(text: string, size: number): number
	return TypeRules.box(text, size, Fonts.width)
end
local Prompt = require("../../../../player/client/HousePromptRules")
local Data = require("../MenuData")
local Page = require("../DiningPage")
local Layout = require("../DiningLayout")
local D = Kit.Display
local V = Kit.Food.Menu
local function noop() end
local menu = Page.new(V.Title)
menu.grid = true
menu.feature = true
for _, text in { V.JoinText, V.SendText, "ORDERS", V.CheckText } do
	local button = Page.action(menu, text, noop)
	if text == V.SendText or text == V.JoinText then
		button.icon = text
	end
end
for _, text in { "GRILL", "DRINKS", "SIDES" } do
	table.insert(menu.tabs, { text = text, run = noop })
end
for _, item in Data.items do
	if item.category == Data.items[1].category then
		Page.row(menu, item.name, item.english).art = item.key
	end
end
local quantity = Page.new("QUANTITY")
local dish = Page.row(quantity, Data.items[1].name, Data.items[1].english)
dish.art, dish.hero = Data.items[1].key, true
dish.step = {
	less = { text = V.MinusText, run = noop },
	more = { text = V.PlusText, run = noop },
	count = string.format(V.CountFormat, 1, V.MaxPerItem),
}
Page.action(quantity, "REMOVE", noop).danger = true
Page.action(quantity, "REVIEW ORDER", noop, true)
local picker = Page.new("INVITE")
Page.row(picker, "DINER")
Page.action(picker, "SEND INVITE", noop)
Page.action(picker, V.CancelText, noop)
local desk = Page.new("PRIVATE ROOMS")
for i = 1, 3 do
	Page.row(desk, "ROOM " .. i, "BOOKED").action = { text = "RELEASE", run = noop }
end
local total = 0
for _, device in Screens.Screens do
	local w, h = device.w, device.h
	local safe = Screens.insets(device, D, Kit.MoonPanel.TopbarReference)
	local phone = Edge.phone(w, h, D.PhoneShortSide)
	local prefix = if phone then "ScreenCompact" else "Screen"
	local m = {
		Pad = D[prefix .. "Pad"],
		Target = D.ScreenTarget,
		Gap = D.ScreenGap,
		SectionGap = D[prefix .. "SectionGap"],
		Support = D[prefix .. "Support"],
		Name = D[prefix .. "Name"],
		Feature = D[prefix .. "Feature"],
		Action = D[prefix .. "Action"],
		Meta = D[prefix .. "Meta"],
	}
	local movement: { [string]: { x: number, y: number, w: number, h: number } } = {}
	if device.touch then
		local jump = Edge.jumpRule(w - safe.right, h - safe.bottom, Kit.Player)
		movement.Jump = { x = jump.x, y = jump.y, w = jump.size, h = jump.size }
		local stick = h * D.ThumbstickHeightShare
		movement.Stick = { x = 0, y = h - stick, w = w * D.ThumbstickWidthShare, h = stick }
	end
	local screen: Hud.PanelScreen = { w = w, h = h, movement = movement, safe = safe }
	local anchor = Hud.anchor()
	local design = Kit.Food.Place.AwayScreenSize
	local diameter = D[prefix .. "Disc"]
	local size = D.ButtonSize
	local scale = Disc.artScale(size, size, design, diameter)
	assert(math.abs(scale * design - diameter) < 1e-5, device.name .. " incorrect away diameter")
	local right = w - safe.right - m.Gap - (if phone then 0 else D.ButtonSize + D.ButtonGap)
	if phone then
		right = Layout.menuRight(screen, right, m)
	end
	for _, page in { menu, quantity, picker, desk, menu } do
		local wanted = D[prefix .. "Inner"] * (if page.grid then 2 else 1) + 2 * m.Pad
		local minimum = { w = 4 * m.Target + 2 * m.Pad, h = 2 * (m.Target + m.Pad) + m.Gap }
		local probe = Hud.panel(screen, right, wanted, h, m.Gap, table.clone(anchor), nil, minimum)
		assert(probe.w > 0, device.name)
		local width = probe.w - 2 * m.Pad
		local prompt = Prompt.layout(V.Title, "", width, {
			Prompt = D[prefix .. "Prompt"],
			PromptText = D[prefix .. "PromptText"],
			PromptPad = D[prefix .. "PromptPad"],
			PromptGap = D.ScreenPromptGap,
			Meta = m.Meta,
		})
		local titleWidth, exit = Layout.menuHeader(width, m, prompt)
		assert(
			prompt.action == V.Title
				and exit.x + exit.w <= width
				and exit.w >= m.Target
				and exit.h >= m.Target
				and m.Pad + exit.y >= 0
				and exit.y + exit.h < m.Target
				and titleWidth >= m.Target,
			device.name .. " visible MENU exit"
		)
		local plan = Layout.plan(page, m, width, phone, measure, D.IconSmall + D.RowGap, probe.h)
		Layout.fit(plan, m, probe.h)
		minimum.h = plan.fixed + m.Target
		local prior = anchor.top
		local box = Hud.panel(screen, right, probe.w, plan.height, m.Gap, anchor, nil, minimum)
		assert(box.w > 0 and box.h >= minimum.h, device.name .. " lost panel")
		assert(prior == nil or box.y == prior, device.name .. " shifted")
		assert(plan.fixed + plan.canvas == plan.height, device.name .. " missing content")
		local body = box.h - plan.fixed
		if page == menu and not phone and plan.rows[1].vertical then
			assert(plan.rows[1].h <= body, device.name .. " full desktop feature")
		end
		if page == menu and device.notch then
			assert(
				plan.rows[4].y + plan.rows[4].h <= body and plan.rows[4].x > 0 and plan.footer == m.Target,
				device.name .. " first four dishes"
			)
		elseif page == quantity then
			local row = plan.rows[1]
			local controlsBottom = 2 * row.line + m.Gap + m.Target
			assert(controlsBottom <= body, device.name .. " both quantity controls above footer")
			assert(not row.vertical and row.h <= body and row.art > 0, device.name .. " quantity stepper")
			assert(
				row.w - row.art - m.SectionGap >= 2 * m.Target + measure(assert(dish.step).count, m.Name),
				device.name .. " stepper width"
			)
		end
		for _, action in plan.actions do
			assert(
				action.w >= m.Target
					and action.h >= m.Target
					and action.x + action.w <= width
					and action.y + action.h <= (if plan.scrollActions then plan.canvas else plan.footer),
				device.name .. " action"
			)
		end
		for _, row in plan.rows do
			assert(row.x + row.w + m.Gap <= width, device.name .. " thumb gutter")
			if row.detailWidth > 0 then
				assert(row.detailWidth + m.Gap + row.action < row.w, device.name .. " overlapping text columns")
			end
			assert(row.y + row.h <= plan.canvas and row.h >= m.Target, device.name .. " clipped row")
		end
		total += 1
	end
end
print("PASS diningmatrix", total)
