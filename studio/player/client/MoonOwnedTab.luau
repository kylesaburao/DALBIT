--!strict
-- The MOON panel's OWNED tab (README section 30): the items the player may use by slot (MoonRules.owned: owned, or
-- every sold item for STAFF), each with its row action in the row actions' column (MoonRules.ownedAction, drawn
-- through MoonLook's seam): WORN lit on what's worn (a tap takes it off), EQUIP on the rest (a tap wears it), none in a
-- played slot (MOVE, EMOTE); a gift's tag under its name (GIFT FROM and the sender's DisplayName in its own case:
-- look.tag); NOTHING YET when empty. Until the catalogue and the action chips' width are here it shows PROFILE
-- UNAVAILABLE, Disabled.
--   MoonOwnedTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- EQUIP sends the profile server's Equip action (MoonRules.Request) (slot, item or nil to take it off) through draw.send.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonOwnedTab. Mirror of studio/player/client/MoonOwnedTab.luau in
-- the project folder.
local HudText = require("./HudText")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")

type Draw = MoonLook.Draw

local MoonOwnedTab = {}

local LEFT = Enum.TextXAlignment.Left
local ROLE = HudText.Role

local function itemRow(b: Frame, sec: Frame, r: MoonRules.OwnedItem, actionW: number, draw: Draw)
	local look = draw.look
	local f = look.row(sec, look.chipH)
	local a = MoonRules.ownedAction(r, draw.V)
	look.label(
		f,
		LEFT,
		if r.worn then ROLE.Primary else ROLE.Secondary,
		r.name,
		if a ~= nil then actionW + look.rowGap else 0
	)
	if a ~= nil then
		look.action(b, f, a, actionW, function()
			draw.send(MoonRules.Request.Equip, r.slot, if r.worn then nil else r.item)
		end)
	end
	if r.from ~= nil then
		look.tag(sec, r.from)
	end
end

function MoonOwnedTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local catalogue, view, actionW = state.catalogue, state.view, state.actionW
	if catalogue == nil or view == nil or actionW == nil then
		look.note(b, ROLE.Disabled, V.Unavailable)
		return
	end
	local rows = MoonRules.owned(catalogue, view, V)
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
		itemRow(b, into, row :: MoonRules.OwnedItem, actionW, draw)
	end
end

return table.freeze(MoonOwnedTab)
