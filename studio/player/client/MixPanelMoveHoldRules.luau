--!strict
-- When the hall DJ panel holds the player's movement still (MixPanelMoveHold's pure part; brief 61 item 212): while the
-- panel is open (MixPanel's open state: the player holds a deck or reads one after a handover, and the panel shows) and
-- the character is alive. Closing the panel, leaving the decks and a death all end it. The second function turns the
-- wanted state into the one call the hold needs, so it is switched only when it changes and only by this owner. Pure Luau, no Roblox API.
--   MixPanelMoveHoldRules.Action.<a>              Hold and Release: the hold's two switches
--   MixPanelMoveHoldRules.held(open, alive)       true while movement is held still
--   MixPanelMoveHoldRules.action(wanted, held)     the switch to throw to make the hold match `wanted`, given that
--                                                 this owner holds now (held); nil when they match
-- Test: studio/player/tests/mix_panel_move_hold.luau. ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelMoveHoldRules.
-- Mirror of studio/player/client/MixPanelMoveHoldRules.luau in the project folder.
export type Action = "Hold" | "Release"

local ACTION = table.freeze({
	Hold = "Hold" :: "Hold",
	Release = "Release" :: "Release",
})

local MixPanelMoveHoldRules = {}

MixPanelMoveHoldRules.Action = ACTION

function MixPanelMoveHoldRules.held(open: boolean, alive: boolean): boolean
	return open and alive
end

function MixPanelMoveHoldRules.action(wanted: boolean, holding: boolean): Action?
	if wanted and not holding then
		return ACTION.Hold
	elseif holding and not wanted then
		return ACTION.Release
	end
	return nil
end

return table.freeze(MixPanelMoveHoldRules)
