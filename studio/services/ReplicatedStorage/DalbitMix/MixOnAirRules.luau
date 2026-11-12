--!strict
-- MixOnAirRules: what a venue rig's lights follow while a player DJ holds the venue's music (brief 61 item 146; the user: lights
-- follow the deck carrying the bassline, switching on the incoming deck's next bar after the bass swap). The server publishes a
-- set switch ahead (MixVenueNames.Attr: ShowDeck the deck, ShowAt the server time it lands), and the deck lit from them is
-- MixShowDeck.litAt's (the one lit rule). Pure Luau, no Roblox API; requires nothing.
--   MixOnAirRules.pick(handed, bound, deck) -> Pick   the source: House while the venue's zone isn't handed to the decks;
--       Fallback (the house, warned) while handed and this client has no deck audio for the venue (it isn't bound to it); Dark
--       (no music) while handed and no deck is lit; else Deck, the lit deck's local player and its track
-- Types: Pick. ModuleScript at ReplicatedStorage.DalbitMix.MixOnAirRules. Tested by tests/mix_on_air_rules.luau.
export type Pick = "House" | "Fallback" | "Dark" | "Deck"

local Pick = table.freeze({
	House = "House" :: "House",
	Fallback = "Fallback" :: "Fallback",
	Dark = "Dark" :: "Dark",
	Deck = "Deck" :: "Deck",
})

local MixOnAirRules = { Pick = Pick }

function MixOnAirRules.pick(handed: boolean, bound: boolean, deck: string?): Pick
	if not handed then
		return Pick.House
	end
	if not bound then
		return Pick.Fallback
	end
	return if deck == nil then Pick.Dark else Pick.Deck
end

return table.freeze(MixOnAirRules)
