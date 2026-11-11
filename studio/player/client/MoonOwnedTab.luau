--!strict
-- The MOON panel's OWNED tab (README section 30): the items the player may use by slot (MoonRules.owned: owned, the VIP set
-- while the VIP pass is held, or every sold item for STAFF), each with its row action in the row actions' column (MoonRules.ownedAction, a
-- HudChips row action through look.action): WORN lit on what's worn (a tap takes it off), EQUIP on the rest (a tap wears it), none in a
-- played slot (MOVE, EMOTE); a gift's tag under its name (GIFT FROM and the sender's name in look.nameKeep's case:
-- a HudChips tag through look.tag); NOTHING YET when empty. Until the catalogue is here it shows
-- PROFILE UNAVAILABLE, Disabled.
--   MoonOwnedTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- EQUIP sends the profile server's Equip action (Kit.Profile.Actions) (slot, item or nil to take it off) through draw.send.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonOwnedTab. Mirror of studio/player/client/MoonOwnedTab.luau in
-- the project folder.
local Catalogue = require("../DalbitShared/Catalogue")
local Kit = require("../DalbitShared/Kit")

local HudText = require("./HudText")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")
local MoonStoreRules = require("./MoonStoreRules")

type Draw = MoonLook.Draw

local MoonOwnedTab = {}

local LEFT = Enum.TextXAlignment.Left
local ROLE = HudText.Role
local STORE = MoonStoreRules.shopStore(Kit.Store, Catalogue.Sale)

local function itemRow(sec: Frame, r: MoonRules.OwnedItem, draw: Draw)
	local look = draw.look
	local f = look.row(sec, look.chipH)
	local a = MoonRules.ownedAction(r, draw.V)
	look.label(
		f,
		LEFT,
		if r.worn then ROLE.Primary else ROLE.Secondary,
		r.name,
		if a ~= nil then look.actionW + look.rowGap else 0
	)
	if a ~= nil then
		look.action(f, a, function()
			draw.send(Kit.Profile.Actions.Equip, r.slot, if r.worn then nil else r.item)
		end)
	end
	if r.from ~= nil then
		look.tag(sec, r.from, look.nameKeep)
	end
end

function MoonOwnedTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local catalogue, view = state.catalogue, state.view
	if catalogue == nil or view == nil then
		look.note(b, ROLE.Disabled, V.Unavailable)
		return
	end
	local rows = MoonRules.owned(catalogue, view, V, STORE)
	if #rows == 0 then
		look.note(b, ROLE.Secondary, V.NothingOwned)
		return
	end
	local nextSection = look.sections(b)
	local sec: Frame? = nil
	for _, row in rows do
		local heading = (row :: MoonRules.Heading).heading
		if heading ~= nil then
			sec = nextSection()
			look.note(sec :: Frame, ROLE.Primary, heading)
			continue
		end
		local into = if sec ~= nil then sec else nextSection() -- MoonRules.owned heads every slot, so sec is there
		sec = into
		itemRow(into, row :: MoonRules.OwnedItem, draw)
	end
end

return table.freeze(MoonOwnedTab)
