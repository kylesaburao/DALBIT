--!strict
-- MixLeaveAsk: the seam by which the console prompt (MixLineHud) asks the DJ panel (MixPanel) to open its LEAVE THE DECKS?
-- confirm. Both scripts run on this client, so one BindableEvent made on first use here is shared by both.
--   MixLeaveAsk.opens(action, leaveAction) -> boolean   whether a console prompt press under this MixLineNames.Mine action
--                                          asks to leave: true only when it is `leaveAction`, MixLineNames.Action.LeaveDecks
--                                          (the player holds the decks); passed in so the rule runs offline
--   MixLeaveAsk.event() -> BindableEvent   the shared event; MixLineHud fires it, MixPanel connects its Event (it opens the
--                                          panel when closed, then the confirm)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixLeaveAsk. Mirror of studio/player/client/MixLeaveAsk.luau in the project
-- folder. Offline test of opens: studio/player/tests/mix_leave_ask.luau.
local MixLeaveAsk = {}

local shared: BindableEvent? = nil

function MixLeaveAsk.opens(action: string, leaveAction: string): boolean
	return action == leaveAction
end

function MixLeaveAsk.event(): BindableEvent
	local made = shared
	if made == nil then
		made = Instance.new("BindableEvent")
		shared = made
	end
	return made :: BindableEvent
end

return MixLeaveAsk
