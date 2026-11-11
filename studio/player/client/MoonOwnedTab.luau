--!strict
-- The MOON panel's OWNED tab (README section 30; brief 61 items 108 and 123; the boards Owned, States N and PhoneOwned):
-- the items the player may use by slot (MoonShopRules.owned: owned, the VIP set while the VIP pass is held, every sold
-- item for STAFF) in SHOP's lanes (MoonShopTab.lanes: the slot index, the grid of cards, the pane), a played slot's
-- count reading PLAYED, NOT WORN. The pane shows the picked item with no price: its gift tag (GIFT FROM and the
-- sender's name) beside its name, and EQUIP (the PRIMARY) or WORN (a lit SECONDARY that takes it off) for what can be
-- worn; a move or an emote has no action. With nothing yet (States N): NOTHING YET with OPEN SHOP, the PRIMARY, which
-- shows SHOP. Until the catalogue is here it shows PROFILE UNAVAILABLE, Disabled.
--   MoonOwnedTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- EQUIP sends the profile server's Equip action (Kit.Profile.Actions: slot, item or nil to take it off) through the pane.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonOwnedTab. Mirror of studio/player/client/MoonOwnedTab.luau in
-- the project folder.
local Catalogue = require("../DalbitShared/Catalogue")
local Kit = require("../DalbitShared/Kit")

local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonShopRules = require("./MoonShopRules")
local MoonShopTab = require("./MoonShopTab")
local MoonStoreRules = require("./MoonStoreRules")
local MoonType = require("./MoonType")

type Draw = MoonLook.Draw

local MoonOwnedTab = {}

local STORE = MoonStoreRules.shopStore(Kit.Store, Catalogue.Sale)

-- NOTHING YET with OPEN SHOP at the row's right end
local function nothingYet(b: Frame, draw: Draw)
	local look, D, V = draw.look, draw.D, draw.V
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
	local f = look.row(b, math.max(open.root.Size.Y.Offset, D.LabelHeight))
	open.root.AnchorPoint, open.root.Position = Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5)
	open.root.Parent = f
	local words = look.text(f, MoonType.Tier.Item, V.NothingOwned, { strength = MoonType.Strength.Rest })
	words.AnchorPoint, words.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	local focus = draw.focus
	if focus ~= nil then
		focus.first = open.root
	end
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
