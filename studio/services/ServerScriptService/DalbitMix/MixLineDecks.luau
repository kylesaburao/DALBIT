--!strict
-- MixLineDecks: MixDecks' player-typed decks as the line's id-typed decks (MixLineTypes.Decks). Pure Luau, no Roblox API: P is the
-- player type and playerOf turns a user id into one. A call for a player who is no longer there is a warning (once per reason)
-- and does nothing (a take for one is not taken: false); take, setOwners and the locks are MixDecks' own.
--   MixLineDecks.wrap(decks, playerOf, say) -> MixLineTypes.Decks
-- Types: Real<P> (the part of MixDecks' public API the line calls).
-- ModuleScript at ServerScriptService.DalbitMix.MixLineDecks. Tested through tests/mix_line.luau.
local MixLineTypes = require("./MixLineTypes")

export type Real<P> = {
	take: (self: Real<P>, owner: P) -> boolean,
	setOwners: (self: Real<P>, a: P?, b: P?) -> (),
	lockHandover: (self: Real<P>, outgoing: P) -> (),
	lockIdle: (self: Real<P>, outgoing: P) -> (),
	capLock: (self: Real<P>, owner: P) -> (),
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
	local wrapped: MixLineTypes.Decks
	wrapped = {
		take = function(_self, owner)
			local taken = false
			with("take", owner, function(player)
				taken = decks:take(player)
			end)
			return taken
		end,
		setOwners = function(_self, aOwner, bOwner)
			local a = if aOwner ~= nil then playerOf(aOwner) else nil
			local b = if bOwner ~= nil then playerOf(bOwner) else nil
			decks:setOwners(a, b)
		end,
		lockHandover = function(_self, outgoing)
			with("lockHandover", outgoing, function(player)
				decks:lockHandover(player)
			end)
		end,
		lockIdle = function(_self, outgoing)
			with("lockIdle", outgoing, function(player)
				decks:lockIdle(player)
			end)
		end,
		capLock = function(_self, owner)
			with("capLock", owner, function(player)
				decks:capLock(player)
			end)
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
