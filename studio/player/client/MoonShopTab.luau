--!strict
-- The MOON panel's SHOP tab (README section 30): the priced items by slot (MoonRules.shop) as ordering cards
-- (ReplicatedStorage.DalbitFood.MenuCard, Kit.Food.Menu.Card.ShopColumns a row, one grid a slot under its heading):
-- the item's model as shown in the boutique (ProfileParts.display; a move, emote or title has none: the card's mark),
-- turning while the pointer is over it, its name, its MOON price and OWNED or WORN when true; ring Lit while tapped,
-- Disabled when it can be neither bought nor gifted. A tapped card shows, under its slot's grid, BUY and GIFT (each
-- Disabled when it can't be done), and for STAFF (State's staff: every sold item usable without buying) EQUIP, lit
-- while worn; GIFT opens a picker of the other players in this server (MoonRules.giftTargets; each its DisplayName in
-- its own case, HudText.Keep.Typed), a tap on one sending the gift. The card of the item a shop request asked for
-- (state.scrollItem) is recorded in state.scrollRow for MoonScroll. Until the catalogue and the action chips' width are
-- here it shows PROFILE UNAVAILABLE, Disabled.
--   MoonShopTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- The requests are the profile server's actions, sent through draw.send: "Buy" (item), "Gift" (item, user id) and
-- "Equip" (slot, item or nil to take it off).
-- State: this module owns one MenuCard set per panel body (the ScrollingFrame holding tab box b; weak keys), made at
-- the first render so each item's model template is built once; each render ends its cards' connections and pending
-- pictures (cards.clear) before the cards are drawn anew.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonShopTab. Mirror of studio/player/client/MoonShopTab.luau in the
-- project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")

type Draw = MoonLook.Draw
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type CatalogueT = typeof(require(ReplicatedStorage.DalbitShared.Catalogue))
type ProfilePartsT = typeof(require(ReplicatedStorage.DalbitProfile.ProfileParts))
type MenuCardT = typeof(require(ReplicatedStorage.DalbitFood.MenuCard))

-- the modules this tab finds by name: the shared folder's names module, the profile's parts, the shared card
local NAMES = table.freeze({
	Shared = "DalbitShared",
	PlaceNames = "PlaceNames",
	ProfileParts = "ProfileParts",
	MenuCard = "MenuCard",
})

local shared = ReplicatedStorage:WaitForChild(NAMES.Shared)
local PlaceNames = require(shared:WaitForChild(NAMES.PlaceNames) :: ModuleScript) :: PlaceNamesT
local Kit = require(shared:WaitForChild(PlaceNames.Kit) :: ModuleScript) :: KitT
type Display = typeof(Kit.Display)
local Catalogue = require(shared:WaitForChild(PlaceNames.Catalogue) :: ModuleScript) :: CatalogueT
local profileFolder = ReplicatedStorage:WaitForChild(Kit.Profile.Client.Folder)
local ProfileParts = require(profileFolder:WaitForChild(NAMES.ProfileParts) :: ModuleScript) :: ProfilePartsT
local foodFolder = ReplicatedStorage:WaitForChild(Kit.Food.Menu.Folder)
local MenuCard = require(foodFolder:WaitForChild(NAMES.MenuCard) :: ModuleScript) :: MenuCardT

local MoonShopTab = {}

local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local COLUMNS: number = Kit.Food.Menu.Card.ShopColumns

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

-- an item's model on show, built when its card first scrolls into view
local function builder(id: string): () -> Model?
	return function(): Model?
		return ProfileParts.display(id, Kit, Catalogue)
	end
end

-- the gift picker under the tapped item: the other players, each a chip sending the gift
local function giftPicker(b: Frame, sec: Frame, r: MoonRules.ShopItem, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	look.note(sec, "Secondary", V.GiftHeading)
	local people = {}
	for _, p in Players:GetPlayers() do
		table.insert(people, { id = p.UserId, name = p.DisplayName })
	end
	local targets = MoonRules.giftTargets(people, Players.LocalPlayer.UserId)
	if #targets == 0 then
		look.note(sec, "Disabled", V.NoPlayers)
	end
	for _, p in targets do
		local c, ring = look.chip(nil, p.name, 0, HudText.Keep.Typed) -- a DisplayName, as its player typed it
		c.Size = UDim2.new(1, 0, 0, look.chipH)
		look.chipState(c, ring, "Rest")
		look.place(c, sec)
		look.connect(
			b,
			c.Activated:Connect(function()
				draw.send("Gift", r.item, p.id)
				state.giftFor = nil
				draw.render()
			end)
		)
	end
end

-- the tapped item's BUY and GIFT (and EQUIP for STAFF, lit while worn) in a row under its slot's grid, and the gift
-- picker while open
local function actions(b: Frame, sec: Frame, r: MoonRules.ShopItem, actionW: number, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local gap = look.rowGap
	local act = look.row(sec, look.chipH)
	if r.equip then
		local equip = look.rightChip(act, V.Equip, actionW, if r.worn then "Lit" else "Rest", 2 * (actionW + gap))
		look.connect(
			b,
			equip.Activated:Connect(function()
				draw.send("Equip", r.slot, if r.worn then nil else r.item)
			end)
		)
	end
	local buy = look.rightChip(act, V.Buy, actionW, if r.buy then "Rest" else "Disabled", actionW + gap)
	look.connect(
		b,
		buy.Activated:Connect(function()
			if r.buy then
				draw.send("Buy", r.item)
			end
		end)
	)
	local giftState = if not r.gift then "Disabled" elseif state.giftFor == r.item then "Lit" else "Rest"
	local gift = look.rightChip(act, V.Gift, actionW, giftState)
	look.connect(
		b,
		gift.Activated:Connect(function()
			if r.gift then
				MoonHudState.toggleGift(state, r.item)
				draw.render()
			end
		end)
	)
	if state.giftFor == r.item then
		giftPicker(b, sec, r, draw)
	end
end

-- an item's card in its slot's grid: its model, name, price and OWNED or WORN; a tap anywhere on it taps the item.
-- Returns whether it is the tapped item, and its frame.
local function itemCard(cards: Cards, grid: Frame, cardBox: CardBox, order: number, r: MoonRules.ShopItem, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local picked = state.pickedItem == r.item
	local card = cards.card(grid, cardBox, {
		key = r.item,
		name = r.name,
		order = order,
		wholeCard = true,
		build = builder(r.item),
		tap = function()
			MoonHudState.pickItem(state, r.item)
			draw.render()
		end,
	})
	card.ring(if picked then "Lit" elseif r.buy or r.gift then "Rest" else "Disabled")
	HudText.role(card.name, if picked then "Primary" elseif r.gift then "Secondary" else "Disabled")
	look.label(card.footer, LEFT, "Secondary", MoonRules.price(r.price, V))
	if r.worn or r.owned then
		look.label(card.footer, RIGHT, "Primary", if r.worn then V.Worn else V.Owned)
	end
	return picked, card.frame
end

function MoonShopTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local body = b.Parent
	if body == nil or not body:IsA("ScrollingFrame") then
		warn("MoonShopTab: the SHOP tab box is not in the panel's scrolling body; the shop is not drawn")
		look.note(b, "Disabled", V.Unavailable)
		return
	end
	local cards = cardsFor(body, draw)
	cards.clear()
	local catalogue, view, actionW = state.catalogue, state.view, state.actionW
	if catalogue == nil or view == nil or actionW == nil then
		look.note(b, "Disabled", V.Unavailable)
		return
	end
	local cardBox = cards.box(state.panelW - 2 * look.panelPad, COLUMNS, look.labelH)
	local nextSection = look.sections(b)
	local sec: Frame?, grid: Frame?, pickedSec: Frame?, pickedRow: MoonRules.ShopItem? = nil, nil, nil, nil
	for i, row in MoonRules.shop(catalogue, view, V) do
		local heading = (row :: MoonRules.Heading).heading
		if heading ~= nil then
			local into = nextSection()
			look.note(into, "Primary", heading)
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
		local picked, frame = itemCard(cards, grid, cardBox, i, r, draw)
		if picked then
			pickedSec, pickedRow = sec, r
			if state.scrollItem == r.item then
				state.scrollRow = frame
			end
		end
	end
	if pickedSec ~= nil and pickedRow ~= nil then
		actions(b, pickedSec, pickedRow, actionW, draw)
	end
end

return table.freeze(MoonShopTab)
