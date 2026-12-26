--!strict
-- ListenerClock: the one clock every listener's music follows (brief 61 items 219c, 220, 221). A listener plays
-- MixConfig.Listener.BufferSeconds behind the server's clock, so a late update becomes a bend rather than a skip; the DJ's own
-- client plays at the server's clock, instant. Everything that follows the music on a client reads this clock, never the raw
-- server time: the deck's AudioPlayer is placed by it (MixEngine), and the lights, lasers, rig, screens, hall pulse and the
-- zone music's own sync compare the published stamps against it, so what a listener sees is what it hears. Pure rules plus a
-- thin reader; the compiled shows never read it. Requires MixConfig only.
--   ListenerClock.shifted(serverNow, holdsDeck, bufferSeconds) -> number   serverNow less the buffer, serverNow itself for the DJ
--   ListenerClock.setHoldsDeck(holds)    the flag's one writer (MixEngine): whether this client's player holds a deck of the
--                                        venue it is bound to; false until set and again when the chain is torn down
--   ListenerClock.onChange(callback) -> cleanup   reschedule a house handoff when the clock changes mode
--   ListenerClock.holdsDeck() -> boolean   the flag
--   ListenerClock.isListener() -> boolean   not holdsDeck()
--   ListenerClock.now() -> number        workspace:GetServerTimeNow() shifted by the flag and MixConfig.Listener.BufferSeconds
--   ListenerClock.floorAtAnchor(t, anchor, listener) -> number   the time to place a deck's playhead at: t, but a listener's
--                                        never earlier than the deck's anchor, so a state that arrives before the listener's
--                                        clock reaches its stamp holds at the anchor's position instead of playing pre-roll
-- ModuleScript at ReplicatedStorage.DalbitMix.ListenerClock. Tested by tests/listener_clock.luau.
local MixConfig = require("./MixConfig")

local ListenerClock = {}

-- the shared state of the clock (owner: MixEngine, its only writer, through setHoldsDeck)
local holds = false
local callbacks: { [() -> ()]: boolean } = {}

function ListenerClock.shifted(serverNow: number, holdsDeck: boolean, bufferSeconds: number): number
	return if holdsDeck then serverNow else serverNow - bufferSeconds
end

function ListenerClock.setHoldsDeck(value: boolean)
	if holds == value then
		return
	end
	holds = value
	for callback in callbacks do
		callback()
	end
end

function ListenerClock.onChange(callback: () -> ()): () -> ()
	callbacks[callback] = true
	return function()
		callbacks[callback] = nil
	end
end

function ListenerClock.holdsDeck(): boolean
	return holds
end

function ListenerClock.isListener(): boolean
	return not holds
end

function ListenerClock.now(): number
	return ListenerClock.shifted(workspace:GetServerTimeNow(), holds, MixConfig.Listener.BufferSeconds)
end

function ListenerClock.floorAtAnchor(t: number, anchor: number, listener: boolean): number
	return if listener then math.max(t, anchor) else t
end

return table.freeze(ListenerClock)
