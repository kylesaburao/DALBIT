--!strict
-- The open MOON sheet. Owns navigation and page-local selection. ProfileState
-- supplies inventory and MoonPane remains the only transaction machine.
local Players = game:GetService("Players")
local Kit = require("../DalbitShared/Kit")
local Props = require("./HudProps")
local Sheet = require("./MoonSheet")
local Directory = require("./MoonDirectory")
local Commerce = require("./MoonCommerce")
local Tabs = require("./MoonTabs")
local Names = require("./MoonNames")
local Rules = require("./MoonRules")
local Content = require("./MoonContentRules")
local Shop = require("./MoonShopTab")
local Store = require("./MoonStoreTab")
local ShopRules = require("./MoonShopRules")
local StoreRules = require("./MoonStoreRules")
local Album = require("./MoonAlbumTab")
local Events = require("./MoonEventsTab")
local Look = require("./MoonLook")
local Pane = require("./MoonPane")
local Machine = require("./MoonPaneRules")
local Preview = require("./MoonPreview")
local PreviewRules = require("./MoonPreviewRules")
local Extras = require("./MoonPaneExtras")
local Item = require("./MoonItemPaneView")
local HudNames = require("./HudNames")
local Browser = {}
local TAB = Names.Tab
export type Browser = {
	refresh: () -> (),
	close: () -> (),
	shop: (string?) -> (),
	store: (string) -> (),
	turn: () -> boolean,
	art: (Props.Scope, string, Frame) -> (),
}
function Browser.new(
	draw: Look.Draw,
	pane: Pane.Pane,
	preview: Preview.Preview,
	events: Events.Events,
	order: { string },
	set: (Sheet.Page) -> ()
): Browser
	local state, V = draw.state, draw.V
	local current: Machine.PaneItem? = nil
	local section = 1
	local index = 1
	local handle: Preview.Handle? = nil
	local viewAt = 1
	local piece: string? = nil
	local tint: string? = nil
	local cards: { [string]: Rules.Card } = {}
	local updates: RBXScriptConnection? = nil
	local generation = 0
	local free = false
	local waiting = false
	local function close()
		generation += 1
		if updates ~= nil then
			updates:Disconnect()
			updates = nil
		end
		if state.shown ~= nil then
			Tabs.reset(state.shown)
		end
		events.setShown(false)
		state.shown, state.chosen, state.pickedItem, state.pickedCard = nil, nil, nil, nil
		current = nil
		waiting = false
		piece, tint = nil, nil
		section, index, viewAt = 1, 1, 1
		free = false
		if pane.state().action == nil then
			pane.clear()
		end
	end
	local function open(tab: string?, key: string?)
		close()
		state.shown, state.chosen, state.pickedItem = tab, tab, key
		if tab ~= nil then
			local signal = Tabs.updates(tab)
			if signal ~= nil then
				updates = signal:Connect(draw.render)
			end
		end
		draw.render()
	end
	local function home()
		open(nil, nil)
	end
	local function grid()
		current = nil
		waiting = false
		piece, tint = nil, nil
		state.pickedItem = nil
		viewAt = 1
		free = false
		if pane.state().action == nil then
			pane.clear()
		end
		draw.render()
	end
	local function selected(): PreviewRules.Spec?
		if piece ~= nil then
			return Shop.specOf(piece)
		end
		return if current ~= nil then current.preview else nil
	end
	local function turn(): boolean
		local spec = selected()
		if handle == nil or spec == nil or #spec.views < 2 then
			return false
		end
		viewAt = viewAt % #spec.views + 1
		handle.setView(spec.views[viewAt])
		return true
	end
	local function choice(key: string)
		state.pickedItem = key
		draw.render()
	end
	local function selectSection(i: number)
		section, index = i, 1
		grid()
	end
	local function browse(): Commerce.Browse
		return { selected = section, select = selectSection, open = choice, back = home }
	end
	local function confirmFree()
		local page = Sheet.page("CONFETTI?", TAB.Store, grid)
		Sheet.fact(page, "VIP DAILY CONFETTI", V.StoreFree)
		Sheet.grid(page.footer, {
			Sheet.button(V.Cancel, grid),
			Sheet.button(V.Confirm, function()
				if free then
					free = false
					draw.send(Kit.Profile.Actions.FreeMoment)
					grid()
				end
			end, HudNames.Role.Primary),
		}, 2)
		set(page)
	end
	local function review(parent: string, item: Machine.PaneItem)
		local session = generation
		local m = pane.state()
		if m.action ~= nil and m.key ~= item.key then
			waiting = true
			local waitPage = Sheet.page(parent, Directory.Title, home)
			Sheet.grid(waitPage.rows, { Sheet.label(V.Waiting) }, 1)
			set(waitPage)
			return
		end
		waiting = false
		current = item
		pane.present(item, function(view, press, choose)
			if waiting and pane.state().action == nil and state.open then
				waiting = false
				draw.render()
				return
			end
			if current ~= item or generation ~= session or not state.open then
				return
			end
			local spec = selected()
			local restricted = state.view == nil or not state.view.canBuy
			local page = Commerce.review(parent, item.key, view, {
				goals = restricted,
				itemName = item.name,
				recipient = if m.recipient ~= nil then m.recipient.name else nil,
				back = function()
					if not pane.back() then
						grid()
					end
				end,
				turn = if spec ~= nil
						and #spec.views > 1
						and view.phase == Machine.Phase.Browse
					then function()
						turn()
					end
					else nil,
				press = function(act, target)
					if current ~= item or generation ~= session or not state.open then
						return
					end
					if restricted and act == Machine.Act.GetMoon then
						open(TAB.Goals, nil)
					elseif act == Machine.Act.Free then
						free = true
						confirmFree()
					else
						press(act, target)
					end
				end,
				choose = choose,
			})
			if view.body.kind == Item.BodyKind.Preview and view.phase == Machine.Phase.Browse then
				local extra = Extras.of(item)
				if extra ~= nil then
					local cells: { Sheet.Cell } = {}
					for _, part in (extra.set or {} :: { StoreRules.VipPiece }) do
						table.insert(
							cells,
							Sheet.button(part.slot, function()
								piece = part.key
								viewAt = 1
								draw.render()
							end)
						)
					end
					for _, filter in (extra.filters or {} :: { StoreRules.Filter }) do
						table.insert(
							cells,
							Sheet.button(filter.word, function()
								tint = filter.id
								if handle ~= nil then
									handle.filter(tint)
								end
							end)
						)
					end
					Sheet.grid(page.rows, cells, V.FilterColumns)
				end
				if item.line ~= nil then
					Sheet.grid(page.rows, { Sheet.label(item.line, HudNames.Tier.Meta) }, 1)
				end
				if item.perks ~= nil then
					for _, perk in item.perks do
						Sheet.grid(page.rows, { Sheet.label(perk) }, 1)
					end
				end
			end
			set(page)
		end)
	end
	local function shop(place: ShopRules.Place)
		local list = Shop.sections(draw, place)
		local key = state.pickedItem
		if key ~= nil then
			for i, s in list do
				for j, c in s.cards do
					if c.key == key then
						section = i
						index = Commerce.pageFor(j)
						review(place, Shop.paneItem(c, draw, place))
						return
					end
				end
			end
		end
		section = math.clamp(section, 1, math.max(#list, 1))
		local page = Commerce.shop(place, list, browse(), index, function(i)
			index = i
			draw.render()
		end, if place == ShopRules.Place.Owned then V.NothingOwned else V.Unavailable)
		if state.view ~= nil then
			page.header.balance = state.view.balance
		end
		if #list == 0 and place == ShopRules.Place.Owned then
			Sheet.grid(
				page.footer,
				{ Sheet.button(TAB.Shop, function()
					open(TAB.Shop, nil)
				end, HudNames.Role.Primary) },
				1
			)
		end
		set(page)
	end
	local function store(view: Rules.View)
		if not view.canBuy then
			home()
			return
		end
		local s = StoreRules.sections(
			view,
			Kit.Store,
			V,
			StoreRules.orderOf(Kit.Store),
			Players.LocalPlayer:GetAttribute(Store.InEclipse) == true
		)
		local groups = StoreRules.groups(s, V)
		if free and s.free ~= nil and s.free.ready then
			confirmFree()
			return
		end
		free = false
		for i, group in groups do
			for _, tile in group.tiles do
				if tile.key == state.pickedItem then
					section = i
					review(TAB.Store, Store.item(draw, s, tile))
					return
				end
			end
		end
		local moments = groups[section].tiles == s.moments
		local page = Commerce.store(
			view.canBuy,
			groups,
			browse(),
			if s.offSale then V.StoreOffSale else nil,
			if moments then s.free else nil,
			function()
				free = true
				confirmFree()
			end
		)
		if page ~= nil then
			if moments then
				for _, entry in s.queue do
					Sheet.fact(page, entry.name, entry.buyer)
				end
			end
			set(page)
		end
	end
	local function album(view: Rules.View)
		local list = Rules.album(state.stars, view, Album.held(V), V)
		table.clear(cards)
		for _, group in list do
			for _, card in group.cards do
				cards[card.id] = card
			end
		end
		local card = if state.pickedCard ~= nil then cards[state.pickedCard] else nil
		if card ~= nil then
			set(Directory.card(card, state.flipped[card.id] == true, function()
				state.flipped[card.id] = not state.flipped[card.id]
				draw.render()
			end, function(id)
				draw.send(Kit.Profile.Actions.Hold, if card.held then nil else id)
			end, function()
				state.pickedCard = nil
				draw.render()
			end))
		else
			local page = Directory.album(list, function(id)
				state.pickedCard = id
				draw.render()
			end, home)
			if #list == 0 then
				Sheet.grid(page.rows, { Sheet.label(V.NothingOwned) }, 1)
			end
			set(page)
		end
	end
	local function refresh()
		if not state.open then
			return
		end
		local tab, view = state.shown, state.view
		events.setShown(tab == TAB.Events)
		if tab == nil or (view == nil and tab ~= TAB.Events and tab ~= TAB.Goals) then
			if updates == nil then
				local signal = Tabs.updates(TAB.Goals)
				if signal ~= nil then
					updates = signal:Connect(draw.render)
				end
			end
			local goal, progress, nextGoal = Tabs.mission()
			local header = Rules.header(view, V)
			set(Directory.home({
				registered = Tabs.names(order),
				figure = header.figure,
				goal = goal,
				nextGoal = nextGoal,
				progress = progress,
				profile = view,
				status = header.unavailable or header.savingOff or events.night(),
				open = function(name)
					open(name, nil)
				end,
			}))
		elseif tab == TAB.Events then
			set(Directory.facts(tab, events.groups(), home))
		elseif tab == TAB.Shop then
			shop(ShopRules.Place.Shop)
		elseif tab == TAB.Owned then
			shop(ShopRules.Place.Owned)
		elseif tab == TAB.Stats and view ~= nil then
			set(Directory.facts(tab, Content.groups(Rules.stats(view.statRows, V)), home))
		elseif tab == TAB.Album and view ~= nil then
			album(view)
		elseif tab == TAB.Store and view ~= nil then
			store(view)
		else
			local provider = Tabs.page(tab)
			if provider ~= nil then
				set(provider(home, draw.render))
				return
			end
			local page = Sheet.page(tab, Directory.Title, home)
			page.wide = true
			page.innerScroll = tab == TAB.Wraps
			table.insert(page.rows, { cells = { { art = tab } }, targets = 6 })
			set(page)
		end
	end
	local function art(scope: Props.Scope, key: string, frame: Frame)
		local tab = state.shown
		if tab == TAB.Album then
			local card = cards[key]
			if card ~= nil and card.collected and Kit.Celeb.Stars[key] ~= nil then
				table.insert(scope, Album.portrait(Players.LocalPlayer, frame, card, state.flipped[key] == true))
			end
		elseif tab == TAB.Shop or tab == TAB.Owned or tab == TAB.Store then
			local detail = current ~= nil and current.key == key
			local spec = if detail and current ~= nil then selected() else Shop.specOf(key)
			if spec ~= nil then
				local h = preview.mount(frame, spec, if detail then PreviewRules.Role.Pane else PreviewRules.Role.Card)
				if detail then
					handle = h
					if spec.views[viewAt] ~= nil then
						h.setView(spec.views[viewAt])
					end
					if tint ~= nil then
						h.filter(tint)
					end
					h.live(not state.phone)
				end
				table.insert(scope, function()
					if handle == h then
						handle = nil
					end
					h.destroy()
				end)
			end
		elseif tab ~= nil then
			local renderer = Tabs.get(tab)
			if renderer ~= nil then
				state.bodyH = frame.Size.Y.Offset
				state.roomH = state.bodyH
				state.panelW = frame.Size.X.Offset
				draw.mode = state.mode
				draw.focus = { first = nil }
				renderer(frame, draw)
				table.insert(scope, function()
					draw.look.clear(frame)
				end)
			end
		end
	end
	events.invalidate = draw.render
	pane.setStore(function(target)
		open(TAB.Store, StoreRules.targetKey(target, Kit.Store))
	end)
	return {
		refresh = refresh,
		close = close,
		shop = function(key)
			open(TAB.Shop, key)
		end,
		store = function(key)
			open(TAB.Store, key)
		end,
		turn = turn,
		art = art,
	}
end
return table.freeze(Browser)
