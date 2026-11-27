--!strict
-- MixReopenState: where the DJ panel's reopen prompt shows now, the one state the two console prompts share (brief 86 item 7.8:
-- one console prompt per state). MixPanelReopenPrompt owns it and sets it; MixLineHud reads it and hides its own prompt on that
-- part (MixPanelReopen.lineShown). Both scripts run on this client, so this module's one table is shared by both.
--   MixReopenState.set(part)       the console part (a MixLineNames.Console part name) the reopen prompt is shown on, nil while
--                                  it shows nowhere; listeners run when it changes
--   MixReopenState.get() -> string?
--   MixReopenState.onChange(listener) -> () -> ()   runs `listener` on each change; the returned function stops it
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixReopenState. Mirror of studio/player/client/MixReopenState.luau in the
-- project folder. Offline test: studio/player/tests/mix_reopen_state.luau.
local MixReopenState = {}

local current: string? = nil
local listeners: { [number]: () -> () } = {}
local nextId = 0

function MixReopenState.get(): string?
	return current
end

function MixReopenState.set(part: string?)
	if part == current then
		return
	end
	current = part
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
