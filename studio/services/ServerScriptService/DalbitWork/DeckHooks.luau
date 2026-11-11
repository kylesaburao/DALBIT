--!strict
-- The one place another system binds to the DJ decks (Decks): ServerScriptService.DalbitMix's MixSession binds it, so
-- Work.server and Decks need nothing of the MIX minigame. Work.server attaches the Decks it made and forwards Decks'
-- played, padFired and stopped hooks to the bound handlers; a system without a bound handler loses nothing.
--
--   DeckHooks.bind(h: Handlers) -> () -> ()   the handlers (Decks.Ctx.played, padFired and stopped) take over, replacing any bound
--                                 before; returns the unbind, which clears them only while they are still the bound ones
--   DeckHooks.hype(player) -> boolean   the player's deck HYPE (Decks.hype, HypeGap included); false when no decks are
--                                 attached (a warn, once until they attach) or when the deck refuses or isn't held
--   DeckHooks.attach(decks: HypeSeam) -> () -> ()   Work.server: the decks now running; returns the detach, which the script's
--                                 Scope runs (a stale detach leaves a newer attach alone)
--   DeckHooks.played(player, zone, key, start, mixed) / DeckHooks.padFired(player, zone, pad, at) / DeckHooks.stopped(player)   Work.server's
--                                 forwards into the bound handlers (nil-safe)
-- Types: Handlers, HypeSeam.
-- State (the bound handlers, the attached decks, the warn flag) lives in this module; its owner is Work.server for the
-- attach and detach, and the binding system (MixSession) for bind and unbind.
-- ModuleScript at ServerScriptService.DalbitWork.DeckHooks.
export type Handlers = {
	played: ((player: Player, zone: string, key: string, start: number, mixed: boolean) -> ())?,
	padFired: ((player: Player, zone: string, pad: string, at: number) -> ())?,
	stopped: ((player: Player) -> ())?,
}
export type HypeSeam = { hype: (player: Player) -> boolean }

local DeckHooks = {
	warn = function(message: string) -- where a refusal is said; a test swaps it
		warn(message)
	end,
}

local bound: Handlers? = nil
local attached: HypeSeam? = nil
local warned = false

function DeckHooks.bind(h: Handlers): () -> ()
	bound = h
	return function()
		if bound == h then
			bound = nil
		end
	end
end

function DeckHooks.attach(decks: HypeSeam): () -> ()
	attached = decks
	warned = false
	return function()
		if attached == decks then
			attached = nil
		end
	end
end

function DeckHooks.hype(player: Player): boolean
	local decks = attached
	if decks == nil then
		if not warned then
			warned = true
			DeckHooks.warn("DalbitWork.DeckHooks: hype asked before the decks are attached; refused")
		end
		return false
	end
	return decks.hype(player)
end

function DeckHooks.played(player: Player, zone: string, key: string, start: number, mixed: boolean)
	local h = bound
	if h ~= nil and h.played ~= nil then
		h.played(player, zone, key, start, mixed)
	end
end

function DeckHooks.padFired(player: Player, zone: string, pad: string, at: number)
	local h = bound
	if h ~= nil and h.padFired ~= nil then
		h.padFired(player, zone, pad, at)
	end
end

function DeckHooks.stopped(player: Player)
	local h = bound
	if h ~= nil and h.stopped ~= nil then
		h.stopped(player)
	end
end

return DeckHooks
