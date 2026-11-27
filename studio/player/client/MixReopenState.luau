--!strict
-- MixReopenState: whether the DJ panel is closed on a deck holder, the one state the two console prompts share (brief 86 item 7.8:
-- one console prompt per state). MixPanelReopenPrompt owns it and sets it from MixPanelReopen.shown; MixLineHud reads it and hides
-- its prompts while it holds (MixPanelReopen.lineShown). Both scripts run on this client, so this module's one value is shared.
--   MixReopenState.set(closed)     the holder's panel is closed (MixPanelReopen.shown); listeners run when it changes
--   MixReopenState.get() -> boolean
--   MixReopenState.onChange(listener) -> () -> ()   runs `listener` on each change; the returned function stops it
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixReopenState. Mirror of studio/player/client/MixReopenState.luau in the
-- project folder. Offline test: studio/player/tests/mix_reopen_state.luau.
local MixReopenState = {}

local current = false
local listeners: { [number]: () -> () } = {}
local nextId = 0

function MixReopenState.get(): boolean
	return current
end

function MixReopenState.set(closed: boolean)
	if closed == current then
		return
	end
	current = closed
	for _, listener in listeners do
		listener()
	end
end

function MixReopenState.onChange(listener: () -> ()): () -> ()
	nextId += 1
	local id = nextId
	listeners[id] = listener
	return function()
		listeners[id] = nil
	end
end

return table.freeze(MixReopenState)
