--!strict
-- The names of ECLIPSE's player deck (the seat a player DJ takes while Hina steps aside): the attributes of the club's
-- Configuration (ReplicatedStorage.ClubLife) that carry the deck's state, each defined once here for the club's server
-- (ClubDeck, ClubLifeDeck), the shift server (DalbitWork) and the clients (ClubShake). Pure data, requires nothing, so the
-- offline test (studio/club/tests/clubdeck.luau) reads it.
--   ClubDeckNames.Attr.Holder  -- the user id of the player at the deck, absent while nobody is
--   ClubDeckNames.Attr.Open    -- true while the deck may be taken (the club publishes it: no event, no guest set)
--   ClubDeckNames.Attr.HypeAt  -- the server time of the player DJ's latest HYPE (every client's ClubShake jolts on it)
--   ClubDeckNames.Refusal.<r>  -- why ClubDeck.hold refuses: Closed (not open), Held (another player has it)
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubDeckNames. Mirror of studio/club/client/ClubDeckNames.luau in the
-- project folder.
local ClubDeckNames = table.freeze({
	Attr = table.freeze({ Holder = "DeckHolder", Open = "DeckOpen", HypeAt = "DeckHypeAt" }),
	Refusal = table.freeze({ Closed = "Closed", Held = "Held" }),
})

export type Names = typeof(ClubDeckNames)

return ClubDeckNames
