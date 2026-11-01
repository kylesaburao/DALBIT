--!strict
-- The MOON panel's state on this client: one record, owned by MoonHud (the client script), which makes it with new() and
-- hands it to the panel's modules (the tabs, the ring, the toast, the scroll); each reads it and changes it only
-- through the transitions here or the fields its own header names. Pure Luau: no Roblox API, so the offline tests
-- drive it (studio/player/tests/moon.luau).
--   MoonHudState.new(panelW) -> State        the panel closed, nothing picked, no profile yet, PanelWidth wide
--   MoonHudState.setOpen(s, on)              the panel shown or hidden; hiding it drops a shop request's scroll
--   MoonHudState.chooseTab(s, name, always) -> boolean
--                                            a tap on tab `name` (`always` the tab shown without a profile, EVENTS):
--                                            true when it changes the tab shown (it is enabled and not shown)
--   MoonHudState.askShop(s, item, shopTab)   a shop request (ProfileState.openShop): SHOP with `item` tapped and
--                                            scrolled to, the gift picker closed
--   MoonHudState.pickItem(s, item)           a tap on a SHOP item: tapped, or untapped when it was; the gift picker
--                                            and the request's scroll dropped
--   MoonHudState.toggleGift(s, item)         GIFT on `item`: its picker opens, or closes when open
--   MoonHudState.flipCard(s, id)             a tap on a collected ALBUM card: it flips and is the tapped card
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonHudState. Mirror of studio/player/client/MoonHudState.luau in the
-- project folder.
local MoonRules = require("./MoonRules")

local MoonHudState = {}

export type State = {
	-- the profile's data (MoonHud's profile wiring writes these)
	view: MoonRules.View?,
	catalogue: MoonRules.Catalogue?,
	catalogueJson: any, -- the catalogue's JSON as last read: decoded and its price chips measured once a change
	stars: { [string]: MoonRules.Star },
	-- the panel's own state
	open: boolean,
	chosen: string?, -- the tab the player picked
	shown: string?, -- the tab shown (MoonRules.tab)
	pickedItem: string?, -- SHOP's tapped item
	scrollItem: string?, -- the item a shop request asked for: SHOP scrolls to its row once its place settles
	scrollRow: any, -- that row (a Frame), as SHOP last drew it; nil when not drawn
	giftFor: string?, -- the item the gift picker is open for
	pickedCard: string?, -- ALBUM's tapped card
	flipped: { [string]: boolean }, -- the ALBUM cards turned to their back
	-- the measured widths (HudText.width yields, so they arrive a moment after the GUI): every action chip's (BUY,
	-- GIFT, EQUIP, WORN, SEND, OWNED, HOLD) and every price chip's (the catalogue's widest)
	actionW: number?,
	priceW: number?,
	panelW: number, -- the panel's width at ReferenceHeight
	hudScale: number, -- the HUD scale the layout last set
}

function MoonHudState.new(panelW: number): State
	return {
		view = nil,
		catalogue = nil,
		catalogueJson = nil,
		stars = {},
		open = false,
		chosen = nil,
		shown = nil,
		pickedItem = nil,
		scrollItem = nil,
		scrollRow = nil,
		giftFor = nil,
		pickedCard = nil,
		flipped = {},
		actionW = nil,
		priceW = nil,
		panelW = panelW,
		hudScale = 1,
	}
end

function MoonHudState.setOpen(s: State, on: boolean)
	s.open = on
	if not on then
		s.scrollItem = nil
	end
end

function MoonHudState.chooseTab(s: State, name: string, always: string): boolean
	local enabled = s.view ~= nil or name == always
	if not enabled or name == s.shown then
		return false
	end
	s.chosen = name
	s.scrollItem = nil
	return true
end

function MoonHudState.askShop(s: State, item: string?, shopTab: string)
	s.chosen = shopTab
	s.pickedItem, s.scrollItem, s.giftFor = item, item, nil
end

function MoonHudState.pickItem(s: State, item: string)
	s.pickedItem = if s.pickedItem == item then nil else item
	s.giftFor, s.scrollItem = nil, nil
end

function MoonHudState.toggleGift(s: State, item: string)
	s.giftFor = if s.giftFor == item then nil else item
end

function MoonHudState.flipCard(s: State, id: string)
	s.flipped[id] = not s.flipped[id]
	s.pickedCard = id
end

return table.freeze(MoonHudState)
