--!strict
-- MixLineDecks: MixDecks' player-typed decks as the line's id-typed decks (MixLineTypes.Decks). Pure Luau, no Roblox API: P is the
-- player type and playerOf turns a user id into one. A call for a player who is no longer there is a warning (once per reason)
-- and does nothing (a take for one is not taken: false); apply maps the line's Holds (MixLineRules.decksOf) to players, a player who
-- has left owning nothing and locked in nothing; take, apply and the locks are MixDecks' own.
--   MixLineDecks.wrap(decks, playerOf, say) -> MixLineTypes.Decks
-- Types: Real<P> (the part of MixDecks' public API the line calls).
-- ModuleScript at ServerScriptService.DalbitMix.MixLineDecks. Tested through tests/mix_line.luau.
local MixLineRules = require("../../ReplicatedStorage/DalbitMix/MixLineRules")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixDecksTypes = require("./MixDecksTypes")
local MixLineTypes = require("./MixLineTypes")

type Hold<P> = MixDecksTypes.Hold<P>

export type Real<P> = {
	take: (self: Real<P>, owner: P) -> boolean,
	apply: (self: Real<P>, hold: Hold<P>) -> (),
	fadeToHouse: (self: Real<P>) -> (),
	release: (self: Real<P>, endsAt: number) -> (),
	endsAt: (self: Real<P>, deck: string) -> number?,
	louder: (self: Real<P>) -> string?,
	heldDeck: (self: Real<P>) -> string?,
	airDeck: (self: Real<P>) -> string,
	trackOf: (self: Real<P>, deck: string) -> string?,
	destroy: (self: Real<P>) -> (),
}

local MODULE = "DalbitMix.MixLineDecks: "

local MixLineDecks = {}

function MixLineDecks.wrap<P>(
	decks: Real<P>,
	playerOf: (id: number) -> P?,
	say: (reason: string, message: string) -> ()
): MixLineTypes.Decks
	local function with(call: string, id: number, act: (player: P) -> ())
		local player = playerOf(id)
		if player == nil then
			say("gone:" .. call, MODULE .. call .. " for a player who has left the server")
			return
		end
		act(player)
	end
	-- the line's Holds in players: a player who has left is warned of (once) and left out
	local function holdOf(holds: MixLineRules.Holds): Hold<P>
		local hold: Hold<P> = { owners = {}, locked = {}, capLocked = {} }
		for deck, id in holds.owners do
			with("apply", id, function(player)
				hold.owners[deck] = player
			end)
		end
		for id, lock: MixNames.LockName in holds.locked do
			with("apply", id, function(player)
				hold.locked[player] = lock
			end)
		end
		for id, capped in holds.capLocked do
			with("apply", id, function(player)
				hold.capLocked[player] = capped
			end)
		end
		return hold
	end
	local wrapped: MixLineTypes.Decks
	wrapped = {
		take = function(_self, owner)
			local taken = false
			with("take", owner, function(player)
				taken = decks:take(player)
			end)
			return taken
		end,
		apply = function(_self, holds)
			decks:apply(holdOf(holds))
		end,
		fadeToHouse = function(_self)
			decks:fadeToHouse()
		end,
		release = function(_self, endsAt)
			decks:release(endsAt)
		end,
		endsAt = function(_self, deckId)
			return decks:endsAt(deckId)
		end,
		louder = function(_self)
			return decks:louder()
		end,
		heldDeck = function(_self)
			return decks:heldDeck()
		end,
		airDeck = function(_self)
			return decks:airDeck()
		end,
		trackOf = function(_self, deckId)
			return decks:trackOf(deckId)
		end,
		destroy = function(_self)
			decks:destroy()
		end,
	}
	return wrapped
end

return table.freeze(MixLineDecks)
