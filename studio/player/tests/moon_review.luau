--!strict
-- python3 studio/gates/luau_bundle.py studio/player/tests/moon_review.luau kit studio/npc/tests/kit.luau
local Kit = require("./kit_arg").load(...)
local Matrix = require("./screen_matrix")
local Edge = require("../client/EdgeSlot")
local Rail = require("../client/HudRailLayout")
local Scale = require("../../services/ReplicatedStorage/DalbitShared/HudLayout")
local Layout = require("../client/HudLayout")
local Sheet = require("../client/MoonSheet")
local Directory = require("../client/MoonDirectory")
local Rules = require("../client/MoonRules")
local Tab = require("../client/MoonNames").Tab
local Commerce = require("../client/MoonCommerce")
local Pane = require("../client/MoonPaneRules")
local Item = require("../client/MoonItemPaneView")
local Names = require("../client/HudNames")
local Font = require("../client/HudFontMetrics")
local Amount = require("../client/HudAmountRules")
local D, V = Kit.Display, Kit.MoonPanel
local function noop() end
local function action(act: Pane.Act): Item.Button
	return { act = act, role = Names.Role.Secondary, main = false, text = act, state = Names.ButtonState.Rest }
end
local name = string.rep("W", 20)
local user = "@" .. name
local page = Commerce.review("SHOP", "gift", {
	phase = Pane.Phase.GiftConfirm,
	header = { title = "GIFT TO " .. name .. "?", tag = user, tagTyped = true },
	body = { kind = Item.BodyKind.Preview },
	price = {
		price = { currency = Names.Currency.Moon, tier = Names.Tier.Value, value = 12500 },
		meta = {
			kind = Item.MetaKind.Left,
			word = V.BalanceLeft,
			amount = { currency = Names.Currency.Moon, tier = Names.Tier.Meta, value = 7654321 },
		},
	},
	stack = { { kind = Item.RowKind.Pair, keep = action(Pane.Act.Cancel), commit = action(Pane.Act.Confirm) } },
}, { press = noop, choose = noop, back = noop, itemName = "CELADON MAKGEOLLI BOWL", recipient = name })
local m = {
	Pad = D.ScreenCompactPad,
	Inner = D.ScreenCompactInner,
	Gap = D.ScreenGap,
	Target = D.ScreenTarget,
	Meta = D.ScreenCompactMeta,
}
local p = Sheet.plan(page, m)
local tested = 0
for _, device in Matrix.Screens do
	if not device.phone or device.w ~= 640 and device.w ~= 844 and device.w ~= 667 then
		continue
	end
	local safe = Matrix.insets(device, D, V.TopbarReference)
	local w, h = device.w, device.h
	local jump = Edge.jumpRule(w - safe.right, h - safe.bottom, Kit.Player)
	local stick = h * D.ThumbstickHeightShare
	local movement = {
		Jump = { x = jump.x, y = jump.y, w = jump.size, h = jump.size },
		Stick = { x = safe.left, y = h - stick, w = w * D.ThumbstickWidthShare - safe.left, h = stick },
	}
	local screen = { w = w, h = h, phone = true, safe = safe, movement = movement, scale = Scale.scale(h, D) }
	local right = Rail.panelRight(screen, D.EdgeButtons, V.EdgeSelf, Edge.alone(D.EdgeButtons, V.EdgeSelf), V)
	for _, canBuy in { true, false } do
		local home = Directory.home({
			registered = {
				Tab.Shop,
				Tab.Owned,
				Tab.Album,
				Tab.Stats,
				Tab.Wraps,
				Tab.Events,
				Tab.Vip,
				Tab.Store,
				Tab.Goals,
			},
			profile = Rules.state({ canBuy = canBuy }),
			status = "SAVING OFF",
			open = noop,
		})
		local hp = Sheet.plan(home, m)
		local edge = Sheet.right(home, screen, right, m)
		local box = Layout.panel(screen, edge, hp.width, hp.height, m.Gap, Layout.anchor(), nil, hp.minimum)
		local fitted = Sheet.fit(home, m, box.h, box.w)
		local count = 0
		local wallet = false
		local rows = Sheet.body(fitted, m, box.w - 2 * m.Pad, function(cell, b)
			if cell.wallet then
				wallet = true
				local pad = if b.w < 164 then m.Gap else D.ScreenControlRadius
				local room = b.w - 2 * pad
				local px, fw, unit, stacked =
					Sheet.figureFit("8,888,888", room, true, m.Meta, D.ScreenCompactSupport, D.ScreenCompactName, m.Gap)
				assert(fw + (if stacked then 0 else unit + m.Gap) <= room and unit <= room, "seven digit wallet")
				print("wallet", b.w, room, px, fw, unit, stacked)
				assert(cell.wallet.mission and cell.wallet.progress == nil, "no false goal count")
			end
			if cell.button then
				count += 1

				assert(
					b.w >= Font.width(string.upper(cell.button.text or ""), m.Meta) and b.h >= m.Target,
					"tile target"
				)
			end
		end)
		print(device.name, "directory", box.w, box.h, rows, count)
		assert(
			home.header.tag == "SAVING OFF" and wallet and count == (if canBuy then 8 else 7),
			"eligible destinations"
		)
		assert(rows <= box.h - 2 * m.Pad - m.Target - m.Gap, "all rows fit")
	end
	local wraps = Sheet.page(Tab.Wraps, "MOON", noop)
	wraps.innerScroll = true
	wraps.wide = true
	table.insert(wraps.rows, { cells = { { art = Tab.Wraps } }, targets = 6 })
	local wp = Sheet.plan(wraps, m)
	local wb = Layout.panel(
		screen,
		Sheet.right(wraps, screen, right, m),
		wp.width,
		wp.height,
		m.Gap,
		Layout.anchor(),
		nil,
		wp.minimum
	)
	local capped = Sheet.fit(wraps, m, wb.h, wb.w)
	assert(Sheet.body(capped, m, wb.w - 2 * m.Pad, nil) <= wb.h - 2 * m.Pad - m.Target - m.Gap, "wraps owns scrolling")
	local detail = Sheet.page("NAJEON", Tab.Shop, noop)
	detail.wide = true
	detail.lead = { art = "item" }
	for _, word in { "PRICE", "NEED" } do
		local label = Sheet.label(word, Names.Tier.Meta)
		label.shares = 2
		table.insert(detail.rows, {
			reading = true,
			cells = {
				label,
				{ shares = 3, amount = { value = 150, currency = Names.Currency.Moon, tier = Names.Tier.Meta } },
			},
		})
	end
	Sheet.grid(detail.rows, { Sheet.button("TURN", noop) }, 1)
	Sheet.grid(detail.footer, { Sheet.button("GIFT", noop, nil, false), Sheet.button("GOALS", noop) }, 2)
	local dp = Sheet.plan(detail, m)
	local db = Layout.panel(
		screen,
		Sheet.right(detail, screen, right, m),
		dp.width,
		dp.height,
		m.Gap,
		Layout.anchor(),
		nil,
		dp.minimum
	)
	local dh = Sheet.body(Sheet.fit(detail, m, db.h, db.w), m, db.w - 2 * m.Pad, function(cell, b)
		if cell.label then
			assert(Font.width(cell.label.text, m.Meta) <= b.w, "price label")
		end
		if cell.amount then
			for _, icon in { true, false } do
				local aw = Amount.width(cell.amount, V, m.Meta, icon, Font.width, D)
				assert(aw <= b.w, "price fit " .. aw .. " > " .. b.w)
			end
		end
	end)
	assert(dh <= db.h - 2 * (m.Pad + m.Target + m.Gap), "item with decision")
	local anchor = Layout.anchor()
	local opening = Layout.panel(screen, right, p.width, h, m.Gap, anchor, nil, p.minimum)
	local box = Layout.panel(screen, right, p.width, p.height, m.Gap, anchor, nil, p.minimum)
	local body = box.h - 2 * m.Pad - 2 * (m.Target + m.Gap)
	local inner = box.w - 2 * m.Pad
	local fitted = Sheet.fit(page, m, box.h, box.w)
	assert(
		#fitted.footer == 1 and #fitted.footer[1].cells == 2 and fitted.footer[1].cells[1].focus,
		"safe fixed choice"
	)
	assert(#fitted.rows == 5 and p.body <= body, device.name .. " summary clipped")
	local crowded = Sheet.fit(page, m, box.h - 1, box.w)
	assert(#crowded.footer[1].cells == 1 and crowded.footer[1].cells[1].focus, "crowded review only permits cancel")
	local lines = {}
	Sheet.body(fitted, m, inner, function(cell, b)
		assert(b.y + b.h <= body and b.h >= Font.Sizes[m.Meta].Height, "line height")
		if cell.label ~= nil then
			local text = cell.label.text
			lines[text] = true
			assert(Font.width(text, m.Meta) + 1 <= b.w, "clipped " .. text)
		elseif cell.amount ~= nil then
			for _, icon in { true, false } do
				assert(Amount.width(cell.amount, V, m.Meta, icon, Font.width, D) <= b.w, "clipped price or balance")
			end
		end
	end)
	assert(lines[user] and lines[name] and lines["CELADON MAKGEOLLI BOWL"], "full identity")
	print(device.name, opening.h, inner, body, p.body, Font.width(user, m.Meta))
	tested += 1
end
assert(tested >= 3, "phone matrix")
print("PASS spend summary")
