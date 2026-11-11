--!strict
-- The MOON panel's SHOP tab (README section 30): the priced items by slot (MoonRules.shop) as ordering cards
-- (ReplicatedStorage.DalbitFood.MenuCard, Kit.Food.Menu.Card.ShopColumns a row, one grid a slot under its heading):
-- the item's model as shown in the boutique (ProfileParts.display; a move, emote or title has none: the card's mark),
-- turning while the pointer is over it, its name, its MOON price and OWNED or WORN when true; ring Lit while tapped,
-- Disabled when it can be neither bought nor gifted. An item new in this month (Catalogue.isNew) carries a small NEW
-- chip (HudChips.pill, Kit.MoonPanel.New) at its picture's top left, RowGap in. A tapped card opens its item as a highlight row under its slot's
-- grid (MoonRules.opened; HudLines' highlight row and HudChips row actions through look.highlight and look.action): its name with its price lit (a
-- tap closes it; OWNED as status when owned), FOR YOU with BUY, FOR SOMEONE HERE with GIFT (lit while open), for STAFF
-- (State's staff: every sold item usable without buying) FOR STAFF with EQUIP or WORN (lit); while GIFT is open GIFT TO
-- with each other player in this server (MoonRules.giftTargets; each its DisplayName as plain Primary words through
-- look.nameText, in look.nameKeep's case, cut short at the row's width less SEND's column) beside SEND, which sends
-- the gift, or NO ONE ELSE HERE. Every action sits in the row actions' one
-- column at the row's right end. The card of the item a shop request asked for (state.scrollItem) is recorded in
-- state.scrollRow for MoonScroll. Until the catalogue is here it shows PROFILE UNAVAILABLE, Disabled.
--   MoonShopTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- The requests are the profile server's actions (Kit.Profile.Actions), sent through draw.send: Buy (item), Gift (item,
-- user id) and Equip (slot, item or nil to take it off).
-- State: this module owns one MenuCard set per panel body (the ScrollingFrame holding tab box b; weak keys), made at
-- the first render so each item's model template is built once; each render ends its cards' connections and pending
-- pictures (cards.clear) before the cards are drawn anew.
-- A premium item (Catalogue.Sale.Robux, Kit.Store.Items) is listed by its slot beside the MOON items with its Robux
-- price chip ("R$ 49"); its BUY and SEND carry the price ("BUY R$ 49") at their own fitted width (look.spendW at its
-- price, never under the column's); BUY sends BuyRobux (Item, id) and SEND BuyRobux (Item, id, user id); GIFT shows
-- only with the GIFT PASS held (or STAFF) and the player's own gifting policy on (State's canGift). The VIP set
-- (Catalogue.Sale.Vip) is not here: OWNED lists it for VIP holders.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonShopTab. Mirror of studio/player/client/MoonShopTab.luau in the
-- project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")
local MoonStoreRules = require("./MoonStoreRules")

type Draw = MoonLook.Draw
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type CatalogueT = typeof(require(ReplicatedStorage.DalbitShared.Catalogue))
type ProfilePartsT = typeof(require(ReplicatedStorage.DalbitProfile.ProfileParts))
type ProfileMeshesT = typeof(require(ReplicatedStorage.DalbitProfile.ProfileMeshes))
type DisplayRulesT = typeof(require(ReplicatedStorage.DalbitProfile.DisplayRules))
type MenuCardT = typeof(require(ReplicatedStorage.DalbitFood.MenuCard))

-- the modules this tab finds by name: the shared folder's names module, the profile's parts, the shared card
local NAMES = table.freeze({
	Shared = "DalbitShared",
	PlaceNames = "PlaceNames",
	ProfileParts = "ProfileParts",
	ProfileMeshes = "ProfileMeshes",
	DisplayRules = "DisplayRules",
	MenuCard = "MenuCard",
})

-- the card template key's format for an item built from meshes
local KEY = table.freeze({ Meshed = "%s.meshes" })

local shared = ReplicatedStorage:WaitForChild(NAMES.Shared)
local PlaceNames = require(shared:WaitForChild(NAMES.PlaceNames) :: ModuleScript) :: PlaceNamesT
local Kit = require(shared:WaitForChild(PlaceNames.Kit) :: ModuleScript) :: KitT
type Display = typeof(Kit.Display)
local Catalogue = require(shared:WaitForChild(PlaceNames.Catalogue) :: ModuleScript) :: CatalogueT
local profileFolder = ReplicatedStorage:WaitForChild(Kit.Profile.Client.Folder)
local ProfileParts = require(profileFolder:WaitForChild(NAMES.ProfileParts) :: ModuleScript) :: ProfilePartsT
local ProfileMeshes = require(profileFolder:WaitForChild(NAMES.ProfileMeshes) :: ModuleScript) :: ProfileMeshesT
local DisplayRules = require(profileFolder:WaitForChild(NAMES.DisplayRules) :: ModuleScript) :: DisplayRulesT
local foodFolder = ReplicatedStorage:WaitForChild(Kit.Food.Menu.Folder)
local MenuCard = require(foodFolder:WaitForChild(NAMES.MenuCard) :: ModuleScript) :: MenuCardT

local MoonShopTab = {}

local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local ROLE, RING = HudText.Role, HudText.RingRole
local ACT, REQUEST = MoonRules.Act, Kit.Profile.Actions
local COLUMNS: number = Kit.Food.Menu.Card.ShopColumns
local STORE = MoonStoreRules.shopStore(Kit.Store, Catalogue.Sale)
local BOUGHT = Kit.Store.Kinds.Item -- what a premium item is, in a BuyRobux request

-- a card set scrolling in `body`, its looks read from Kit.Display by name (D)
local function newCards(body: ScrollingFrame, D: Display)
	return MenuCard.new({
		HudText = HudText,
		look = function(name: string): any
			return D[name]
		end,
		Kit = Kit,
		scroller = body,
		player = Players.LocalPlayer,
	})
end
type Cards = typeof(newCards(Instance.new("ScrollingFrame"), Kit.Display))
type CardBox = typeof(newCards(Instance.new("ScrollingFrame"), Kit.Display).box(0, 0, 0))

-- each panel body's card set (see State in the header)
local cardSets: { [ScrollingFrame]: Cards } = {}
setmetatable(cardSets, { __mode = "k" })

-- the card set scrolling in `body`, made at its first use
local function cardsFor(body: ScrollingFrame, draw: Draw): Cards
	local cards = cardSets[body]
	if cards == nil then
		local made = newCards(body, draw.D)
		cardSets[body] = made
		return made
	end
	return cards
end

-- a card's template key: the item's id, with the meshes' mark once its mesh template is ready (so a card drawn after
-- that builds its preview from the meshes, and the parts template, if cached, is not reused)
local function cardKey(id: string): string
	if ProfileMeshes.session().get(id) ~= nil then
		return string.format(KEY.Meshed, id)
	end
	return id
end

-- an item's model on show, built when its card first scrolls into view
local function builder(id: string): () -> Model?
	return function(): Model?
		return ProfileParts.display(id, Kit, Catalogue, ProfileMeshes.session())
	end
end

-- what a tap on an opened row's action does (nil: nothing, as OWNED's status)
local function tapFor(a: MoonRules.Action, r: MoonRules.ShopItem, draw: Draw): (() -> ())?
	local state, act = draw.state, a.act
	if act == ACT.Buy then
		return function()
			if r.robux then
				draw.send(REQUEST.BuyRobux, BOUGHT, r.item)
			else
				draw.send(REQUEST.Buy, r.item)
			end
		end
	elseif act == ACT.Gift then
		return function()
			MoonHudState.toggleGift(state, r.item)
			draw.render()
		end
	elseif act == ACT.Equip then
		return function()
			draw.send(REQUEST.Equip, r.slot, if r.worn then nil else r.item)
		end
	elseif act == ACT.Send then
		local target = a.target
		return function()
			if r.robux then
				draw.send(REQUEST.BuyRobux, BOUGHT, r.item, target)
			else
				draw.send(REQUEST.Gift, r.item, target)
			end
			state.giftFor = nil
			draw.render()
		end
	elseif act == ACT.Close then
		return function()
			MoonHudState.pickItem(state, r.item)
			draw.render()
		end
	end
	return nil
end

-- a row of the opened item: its words at the left in `role` (typed: a player's name through look.nameText, cut short at
-- the row's width less the row actions' column), its action in the row actions' column
local function openedRow(
	into: Frame,
	words: string,
	role: string,
	typed: boolean,
	a: MoonRules.Action,
	r: MoonRules.ShopItem,
	draw: Draw
)
	local look = draw.look
	local f = look.row(into, look.chipH)
	-- a Robux spend's button fits its own price (look.spendW); every other action the column's width
	local w = if a.robux == true then look.spendW(r.price) else look.actionW
	local room = w + look.rowGap
	if typed then
		look.nameText(f, words, draw.state.panelW - 2 * look.panelPad - room, look.nameKeep)
	else
		look.label(f, LEFT, role, words, room)
	end
	look.action(f, a, tapFor(a, r, draw), w)
end

-- the opened item as a highlight row under its slot's cards (MoonRules.opened): its name and price, then FOR YOU with
-- BUY, FOR SOMEONE HERE with GIFT (and FOR STAFF with EQUIP), and while GIFT is open GIFT TO with SEND per player
local function opened(sec: Frame, r: MoonRules.ShopItem, draw: Draw)
	local look, state = draw.look, draw.state
	local people = {}
	for _, p in Players:GetPlayers() do
		table.insert(people, { id = p.UserId, name = p.DisplayName })
	end
	local o =
		MoonRules.opened(r, state.giftFor == r.item, MoonRules.giftTargets(people, Players.LocalPlayer.UserId), draw.V)
	local row = look.highlight(sec)
	openedRow(row, o.title, ROLE.Primary, false, o.price, r, draw)
	look.rule(row)
	for _, l in o.lines do
		openedRow(row, l.label, ROLE.Secondary, l.typed, l.action, r, draw)
	end
	local to = o.giftTo
	if to == nil then
		return
	end
	look.rule(row)
	look.note(row, ROLE.Secondary, to.heading)
	for _, l in to.lines do
		openedRow(row, l.label, ROLE.Primary, l.typed, l.action, r, draw)
	end
	if to.empty ~= nil then
		look.note(row, ROLE.Disabled, to.empty)
	end
end

-- this month's key (UTC, the day the vitrine's rules use), what an item's `new` is compared with
local function thisMonth(): string
	return DisplayRules.monthKey(math.floor(workspace:GetServerTimeNow() / Kit.Profile.DaySeconds))
end

-- the NEW chip (a small pill, one row) at the picture's top left corner, RowGap in from the card's edges
local function newChip(frame: Frame, x: number, y: number, draw: Draw)
	local gap = draw.D.RowGap
	local pill = HudChips.pill(frame, { text = draw.V.New, size = HudNames.PillSize.Small })
	pill.root.Position = UDim2.fromOffset(x + gap, y + gap)
end

-- an item's card in its slot's grid: its model, name, price and OWNED or WORN; a tap anywhere on it taps the item.
-- Returns whether it is the tapped item, and its frame.
local function itemCard(
	cards: Cards,
	grid: Frame,
	cardBox: CardBox,
	order: number,
	r: MoonRules.ShopItem,
	draw: Draw,
	month: string
)
	local look, state, V = draw.look, draw.state, draw.V
	local picked = state.pickedItem == r.item
	local card = cards.card(grid, cardBox, {
		key = cardKey(r.item),
		name = r.name,
		order = order,
		wholeCard = true,
		build = builder(r.item),
		tap = function()
			MoonHudState.pickItem(state, r.item)
			draw.render()
		end,
	})
	card.ring(if picked then RING.Lit elseif r.buy or r.gift then RING.Rest else RING.Disabled)
	HudText.role(card.name, if picked then ROLE.Primary elseif r.gift then ROLE.Secondary else ROLE.Disabled)
	if Catalogue.isNew(Catalogue.Items[r.item], month) then
		newChip(card.frame, card.box.pad, card.box.pictureY, draw)
	end
	look.label(card.footer, LEFT, ROLE.Secondary, r.priceText)
	if r.worn or r.owned then
		look.label(card.footer, RIGHT, ROLE.Primary, if r.worn then V.Worn else V.Owned)
	end
	return picked, card.frame
end

function MoonShopTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local body = b.Parent
	if body == nil or not body:IsA("ScrollingFrame") then
		warn("MoonShopTab: the SHOP tab box is not in the panel's scrolling body; the shop is not drawn")
		look.note(b, ROLE.Disabled, V.Unavailable)
		return
	end
	local cards = cardsFor(body, draw)
	cards.clear()
	local catalogue, view = state.catalogue, state.view
	if catalogue == nil or view == nil then
		look.note(b, ROLE.Disabled, V.Unavailable)
		return
	end
	local month = thisMonth()
	local cardBox = cards.box(state.panelW - 2 * look.panelPad, COLUMNS, look.labelH)
	local nextSection = look.sections(b)
	local sec: Frame?, grid: Frame?, pickedSec: Frame?, pickedRow: MoonRules.ShopItem? = nil, nil, nil, nil
	for i, row in MoonRules.shop(catalogue, view, V, STORE) do
		local heading = (row :: MoonRules.Heading).heading
		if heading ~= nil then
			local into = nextSection()
			look.note(into, ROLE.Primary, heading)
			local g = cards.grid(cardBox, COLUMNS)
			look.place(g, into)
			sec, grid = into, g
			continue
		end
		if sec == nil or grid == nil then -- MoonRules.shop heads every slot, so a grid is there
			warn("MoonShopTab: a shop item came before its slot's heading; the item is not drawn")
			continue
		end
		local r = row :: MoonRules.ShopItem
		local picked, frame = itemCard(cards, grid, cardBox, i, r, draw, month)
		if picked then
			pickedSec, pickedRow = sec, r
			if state.scrollItem == r.item then
				state.scrollRow = frame
			end
		end
	end
	if pickedSec ~= nil and pickedRow ~= nil then
		opened(pickedSec, pickedRow, draw)
	end
end

return table.freeze(MoonShopTab)
