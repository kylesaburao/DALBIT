--!strict
-- Storefront and review pages. All inputs come from the profile and existing
-- pane machines. Spending, recipient eligibility and guard time stay there.
local Sheet = require("./MoonSheet")
local Names = require("./HudNames")
local Tab = require("./MoonNames").Tab
local Directory = require("./MoonDirectory")
local Shop = require("./MoonShopRules")
local Store = require("./MoonStoreRules")
local Item = require("./MoonItemPaneView")
local Pane = require("./MoonPaneRules")
local Commerce = {}
local PAGE_SIZE = 4
function Commerce.pageFor(index: number): number
	return math.ceil(index / PAGE_SIZE)
end
export type Browse = { back: () -> (), open: (string) -> (), select: (number) -> (), selected: number }
function Commerce.shop(
	place: Shop.Place,
	sections: { Shop.Section },
	browse: Browse,
	index: number,
	turn: (number) -> (),
	empty: string
): Sheet.Page
	local page = Sheet.page(place, Directory.Title, browse.back)
	page.wide = true
	local section = sections[browse.selected]
	if section == nil then
		Sheet.grid(page.rows, { Sheet.label(empty) }, 1)
		return page
	end
	local labels = {}
	for _, s in sections do
		table.insert(labels, s.slot)
	end
	page.tabs = { labels = labels, selected = browse.selected, pick = browse.select }
	local count = math.max(1, math.ceil(#section.cards / PAGE_SIZE))
	local current = math.clamp(index, 1, count)
	page.header.tag = string.format("%d / %d", current, count)
	local cards: { Sheet.Cell } = {}
	for i = (current - 1) * PAGE_SIZE + 1, math.min(current * PAGE_SIZE, #section.cards) do
		local card = section.cards[i]
		local price = if card.price ~= nil and card.mark == nil
			then {
				value = card.price,
				currency = if card.robux then Names.Currency.Robux else Names.Currency.Moon,
				tier = Names.Tier.Meta,
			}
			else nil
		table.insert(cards, {
			card = {
				key = card.key,
				name = card.name,
				amount = price,
				tag = card.mark,
				onActivated = function()
					browse.open(card.key)
				end,
			},
		})
	end
	Sheet.grid(page.rows, cards, 2)
	for _, row in page.rows do
		row.targets = 2
	end
	Sheet.grid(page.footer, {
		Sheet.button("PREV", function()
			turn(current - 1)
		end, nil, current > 1),
		Sheet.button("NEXT", function()
			turn(current + 1)
		end, nil, current < count),
	}, 2)
	return page
end
function Commerce.store(
	canBuy: boolean,
	groups: { Store.Group },
	browse: Browse,
	notice: string?,
	free: Store.Free?,
	requestFree: () -> ()
): Sheet.Page?
	if not canBuy then
		return nil
	end
	local page = Sheet.page(Tab.Store, Directory.Title, browse.back)
	local labels = {}
	for _, group in groups do
		table.insert(labels, group.heading)
	end
	page.tabs = { labels = labels, selected = browse.selected, pick = browse.select }
	page.header.tag = notice
	local group = groups[browse.selected]
	if group.now ~= nil then
		Sheet.fact(page, group.tag or "", group.now)
	end
	for _, tile in group.tiles do
		local pick = Sheet.button(tile.name, function()
			browse.open(tile.key)
		end)
		table.insert(page.rows, { cells = { pick, Sheet.label(tile.mark or tile.chip, Names.Tier.Value, true) } })
		Sheet.grid(page.rows, { Sheet.label(tile.line, Names.Tier.Meta) }, 1)
	end
	if free ~= nil then
		Sheet.grid(
			page.footer,
			{ Sheet.button(free.status or "FREE CONFETTI", requestFree, Names.Role.Primary, free.ready) },
			1
		)
	end
	return page
end
export type Inputs = {
	goals: boolean?,
	itemName: string?,
	recipient: string?,
	press: (Pane.Act, number?) -> (),
	choose: (number) -> (),
	back: () -> (),
	turn: (() -> ())?,
}
local function action(spec: Item.Button, inputs: Inputs, focus: Item.Focus?): Sheet.Cell
	return {
		focus = focus ~= nil and focus.act == spec.act and focus.target == spec.target,
		button = {
			text = if inputs.goals and spec.act == Pane.Act.GetMoon then Tab.Goals else spec.text,
			role = spec.role,
			main = spec.main,
			price = spec.price,
			state = spec.state,
			onActivated = function()
				inputs.press(spec.act, spec.target)
			end,
		},
	}
end
local function stack(page: Sheet.Page, view: Item.View, inputs: Inputs)
	local focus = view.focus
	if view.phase == Pane.Phase.Confirm or view.phase == Pane.Phase.GiftConfirm then
		focus = { act = Pane.Act.Cancel }
	end
	for _, row in view.stack do
		if row.notice ~= nil then
			Sheet.grid(page.rows, { Sheet.label(row.notice.text) }, 1)
		elseif row.keep ~= nil and row.commit ~= nil then
			Sheet.grid(page.footer, { action(row.keep, inputs, focus), action(row.commit, inputs, focus) }, 2)
		elseif row.button ~= nil then
			Sheet.grid(page.footer, { action(row.button, inputs, focus) }, 1)
		end
	end
end
function Commerce.review(parent: string, key: string, view: Item.View, inputs: Inputs): Sheet.Page
	local page = Sheet.page(view.header.title, parent, inputs.back)
	page.wide = true
	page.header.tag = view.header.tag
	local asking = view.phase == Pane.Phase.Confirm or view.phase == Pane.Phase.GiftConfirm
	if asking then
		page.review = true
		page.header.title = if view.phase == Pane.Phase.GiftConfirm then "GIFT?" else "BUY?"
		page.header.tag = nil
		if inputs.itemName ~= nil then
			Sheet.grid(page.rows, { Sheet.label(inputs.itemName, Names.Tier.Meta) }, 1)
		end
		if view.phase == Pane.Phase.GiftConfirm then
			for _, name in { inputs.recipient or view.header.title, view.header.tag or "" } do
				local label = Sheet.label(name, Names.Tier.Meta)
				label.typed = true
				Sheet.grid(page.rows, { label }, 1)
			end
		end
	end
	local body = view.body
	if not asking and body.heading ~= nil then
		Sheet.grid(page.rows, { Sheet.label(body.heading) }, 1)
	end
	if not asking and body.kind == Item.BodyKind.Preview then
		page.lead = { art = key }
		if body.tag ~= nil then
			Sheet.grid(page.rows, { Sheet.label(body.tag) }, 1)
		end
	elseif not asking and body.empty ~= nil then
		Sheet.grid(page.rows, { Sheet.label(body.empty.text) }, 1)
	elseif not asking and body.rows ~= nil then
		for i, row in body.rows do
			if body.kind == Item.BodyKind.Queue then
				Sheet.fact(page, row.name, row.detail)
			else
				table.insert(page.rows, {
					cells = {
						{
							focus = view.focus ~= nil and view.focus.row == i,
							button = {
								role = Names.Role.Secondary,
								text = row.name,
								state = if row.state == Names.PickState.Selected
									then Names.ButtonState.Lit
									elseif row.state == Names.PickState.Unavailable then Names.ButtonState.Unavailable
									else Names.ButtonState.Rest,
								onActivated = function()
									inputs.choose(row.id)
								end,
							},
						},
						Sheet.label(row.detail, Names.Tier.Meta, true),
					},
				})
			end
		end
	end
	local price = view.price
	if price ~= nil then
		if price.price ~= nil then
			table.insert(page.rows, { cells = { Sheet.label("PRICE"), { amount = price.price } } })
		end
		local meta = price.meta
		if meta ~= nil then
			local cells = { Sheet.label(meta.word) }
			if meta.amount ~= nil then
				table.insert(cells, { amount = meta.amount })
			end
			table.insert(page.rows, { cells = cells })
		end
	end
	if asking or page.lead ~= nil then
		for _, row in page.rows do
			row.reading = true
			if page.lead ~= nil and #row.cells == 2 and row.cells[2].amount ~= nil then
				-- Reserve room for a coin and a grouped figure at phone width.
				row.cells[1].shares = 2
				row.cells[2].shares = 3
			end
			for _, cell in row.cells do
				if cell.label ~= nil then
					cell.label.tier = Names.Tier.Meta
				end
				if cell.amount ~= nil then
					local amount = table.clone(cell.amount)
					amount.tier = Names.Tier.Meta
					cell.amount = amount
				end
			end
		end
	end
	if page.lead ~= nil and inputs.turn ~= nil then
		Sheet.grid(page.rows, { Sheet.button("TURN", inputs.turn, Names.Role.Tertiary) }, 1)
	end
	stack(page, view, inputs)
	if page.lead ~= nil and #page.footer == 2 and #page.footer[1].cells == 1 and #page.footer[2].cells == 1 then
		page.footer = { { cells = { page.footer[2].cells[1], page.footer[1].cells[1] } } }
	end
	return page
end
return table.freeze(Commerce)
