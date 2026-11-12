--!strict
-- The MOON panel's OWNED tab (README section 30; brief 61 items 108 and 123; the boards Owned, States N and PhoneOwned):
-- the items the player may use by slot (MoonShopRules.owned: owned, the VIP set while the VIP pass is held, every sold
-- item for STAFF) in SHOP's lanes (MoonShopTab.lanes: the slot index, the grid of cards, the pane), a played slot's
-- count reading PLAYED, NOT WORN. The pane shows the picked item with no price: its gift tag (GIFT FROM and the
-- sender's name) beside its name, and EQUIP (the PRIMARY) or WORN (a lit SECONDARY that takes it off) for what can be
-- worn; a move or an emote has no action. With nothing yet (States N): NOTHING YET on its own line and OPEN SHOP, the
-- PRIMARY, across under it, which shows SHOP; the panel sizes to that. Until the catalogue is here it shows PROFILE UNAVAILABLE, Disabled.
--   MoonOwnedTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
--   MoonOwnedTab.sizingNow(state) -> MoonLayout.Sizing?   Content while there is nothing yet (MoonTabs' opts.now)
-- EQUIP sends the profile server's Equip action (Kit.Profile.Actions: slot, item or nil to take it off) through the pane.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonOwnedTab. Mirror of studio/player/client/MoonOwnedTab.luau in
-- the project folder.
local Catalogue = require("../DalbitShared/Catalogue")
local Kit = require("../DalbitShared/Kit")

local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonShopRules = require("./MoonShopRules")
local MoonShopTab = require("./MoonShopTab")
local MoonStoreRules = require("./MoonStoreRules")
local MoonType = require("./MoonType")

type Draw = MoonLook.Draw

local MoonOwnedTab = {}

local STORE = MoonStoreRules.shopStore(Kit.Store, Catalogue.Sale)

-- NOTHING YET on its own line, OPEN SHOP (the PRIMARY, its own height) across the tab under it
local function nothingYet(b: Frame, draw: Draw)
	local look, D, V = draw.look, draw.D, draw.V
	local words = look.row(b, D.LabelHeight)
	look.text(words, MoonType.Tier.Item, V.NothingOwned, { strength = MoonType.Strength.Rest })
	local open = HudChips.chip(nil, {
		text = V.OpenShop,
		kind = HudNames.ChipKind.RowAction,
		role = HudNames.ButtonRole.Primary,
		width = V.MainButtonWidth,
		onActivated = function()
			if MoonHudState.chooseTab(draw.state, MoonNames.Tab.Shop, V.EventsTab) then
				draw.render()
			end
		end,
	})
	open.root.Size = UDim2.new(1, 0, 0, open.root.Size.Y.Offset)
	look.place(open.root, b)
	local focus = draw.focus
	if focus ~= nil then
		focus.first = open.root
	end
end

-- the tab's sizing now (MoonTabs' opts.now): Content with nothing yet (States N: the panel sizes to it), else its
-- registered Full
function MoonOwnedTab.sizingNow(state: MoonHudState.State): MoonLayout.Sizing?
	local catalogue, view = state.catalogue, state.view
	if catalogue == nil or view == nil or #MoonShopRules.owned(catalogue, view, Kit.MoonPanel, STORE) > 0 then
		return nil
	end
	return MoonLayout.Sizing.Content
end

function MoonOwnedTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local catalogue, view = state.catalogue, state.view
	if catalogue == nil or view == nil then
		look.note(b, HudText.Role.Disabled, V.Unavailable)
		return
	end
	local list = MoonShopRules.owned(catalogue, view, V, STORE)
	if #list == 0 then
		nothingYet(b, draw)
		return
	end
	MoonShopTab.lanes(b, draw, list, MoonShopRules.Place.Owned)
end

return table.freeze(MoonOwnedTab)
