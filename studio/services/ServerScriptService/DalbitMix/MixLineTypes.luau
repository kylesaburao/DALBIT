--!strict
-- MixLineTypes: the types the hall DJ line's server modules share (MixLine, MixLineApply, the wiring in Mix.server): the seams
-- the line calls (the decks, the shift book) and the state it keeps. Binds a server booking API to one zone and the current Player resolver; requires the rules' and the
-- view's types. Every player is a user id; Mix.server maps a Player to its id and back.
--   Decks    -- MixDecks' interface as the line uses it (by user id: MixLineDecks wraps the real one): take(owner),
--               apply(holds) (who owns each deck and who is locked: MixLineRules.decksOf, applied after every change),
--               fadeToHouse(), release(endsAt), endsAt(deckId) (the deck's track end, nil when it has none), louder() (the on-air deck's id, nil with none),
--               heldDeck() (the deck the house holds since fadeToHouse, nil with none), airDeck() (the held-deck rule: the
--               louder deck; with none, A when it plays, else B), destroy()
--   Hooks    -- DeckHooks' calls by user id: seat, unseat, job, busy, may, and renew (optional: a rollover's fresh shift on the same
--               chip; absent, the line unseats and seats again)
--   Outcomes -- DeckHooks.Outcome's values
--   Pay      -- the MOON one SHIFT and one JOB pay a player as the profile credits them, the play multiplier applied
--               (MixLinePay), for the turn-end card
--   Deps     -- what MixLine is built from: decks, hooks, outcomes, pay, the chip's id and word, clocks, names, the stat bump, the
--               Goals and crowd buses, the distance to DJ_SPOT, the publisher and the one-time warning, the longest hall track's
--               length for the turn cap (nil: MixConfig.Turn.CapFallbackTrackSeconds stands in), place (optional: stands a
--               player who took the decks, joined back to back or steps back at a handover), retiresNpc (optional: false, every
--               DJ books beside the chip's NPC DJ; nil or true, a turn's first DJ retires it) and carryOff (optional: carries a
--               player whose seat ended off the booth)
--   Ctx      -- the line's state: the Line (whose seat record says who is seated, where they stand and who is paid), the turn's
--               ratings, JOB counts and the MOON of the JOBs paid, the house hold, the last result, the notices, the turn-end cards, and for the DJ LINE panel each
--               player's own turn result (its Outcome name, until endsAt) and the disc's marks (MixLineDisc.marks)
-- ModuleScript at ServerScriptService.DalbitMix.MixLineTypes.
local MixLinePanel = require("../../ReplicatedStorage/DalbitMix/MixLinePanel")
local MixLineRules = require("../../ReplicatedStorage/DalbitMix/MixLineRules")
local MixLineSpot = require("../../ReplicatedStorage/DalbitMix/MixLineSpot")
local MixLineView = require("../../ReplicatedStorage/DalbitMix/MixLineView")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")

-- stands a player at one of MixLineSpot.stand's places (Deps.place)
export type Place = (id: number, side: MixLineSpot.SideName) -> ()

export type Decks = {
	take: (self: Decks, owner: number) -> boolean, -- false: nothing was taken
	apply: (self: Decks, holds: MixLineRules.Holds) -> (),
	fadeToHouse: (self: Decks) -> (),
	release: (self: Decks, endsAt: number) -> (),
	endsAt: (self: Decks, deckId: string) -> number?,
	louder: (self: Decks) -> string?,
	heldDeck: (self: Decks) -> string?, -- the deck the house holds since fadeToHouse, nil with none
	airDeck: (self: Decks) -> string, -- the held-deck rule: the louder deck; with none, A when it plays, else B
	trackOf: (self: Decks, deckId: string) -> string?, -- the track key loaded on a deck, nil when empty
	destroy: (self: Decks) -> (),
}
export type Hooks = {
	seat: (id: number, chipId: string, retireNpc: boolean, apart: boolean) -> boolean,
	unseat: (id: number, line: string?, outcome: string) -> (),
	job: (id: number) -> boolean,
	busy: (id: number) -> boolean,
	may: (id: number) -> boolean,
	renew: ((id: number) -> boolean)?,
}
export type Outcomes = { Completed: string, Forfeit: string, Left: string }
export type Pay = { shift: (id: number) -> number, job: (id: number) -> number }
export type Candidate = {
	zone: string,
	seat: (number, string, boolean, boolean, boolean) -> (string?, boolean),
	job: (string) -> number?,
	busy: (string) -> boolean,
	hold: ({ string }, number, () -> ()) -> boolean,
	detach: (string, string, boolean) -> (string?, boolean),
	resolve: (string, boolean, string?, string, number) -> number,
	release: (string) -> (),
	present: (string) -> boolean,
	active: (string) -> boolean,
}
export type Source = { token: string, at: number }
export type Deps = {
	candidate: Candidate?,
	mint: (() -> string)?,

	decks: Decks,
	hooks: Hooks,
	outcomes: Outcomes,
	pay: Pay,
	chipId: string,
	lineWord: string?,
	now: () -> number,
	nameOf: (id: number) -> string,
	bump: (id: number, stat: string, source: Source) -> boolean,
	setRated: (id: number, setWord: string, source: Source) -> (),
	crowd: (rating: string) -> (),
	distanceToSpot: (id: number) -> number?,
	-- panel: the DJ LINE panel's part (MixLinePanel.Published)
	publish: (strip: MixLineView.Strip, mine: { [number]: MixLineView.Mine }, panel: MixLinePanel.Published) -> (),
	say: (reason: string, message: string) -> (),
	longestTrackSeconds: number?, -- the longest hall track's length in seconds, for the turn cap
	-- stands a player who took the decks (side MixLineSpot.Side.Spot), joined back to back (Left or Right: their deck's side) or
	-- steps back at a handover (Rear, RearLeft or RearRight) at MixLineSpot.stand's place; nil (offline rigs): nobody is moved
	place: Place?,
	-- false: every DJ books beside the line chip's NPC DJ (a venue whose NPC DJs stay); nil or true: a turn's first DJ retires it
	retiresNpc: boolean?,
	-- carries a player whose seat ended (any way: MixLine's one rule) off the booth; nil: nobody is moved (the hall)
	carryOff: ((id: number) -> ())?,
}
export type Score = {
	sources: { [number]: Source }?,
	ratings: { MixNames.RatingName },
	jobsMoon: { [number]: number },
}

export type LiveScore = {
	ratings: { MixNames.RatingName },
	jobs: { [number]: number },
	jobsMoon: { [number]: number },
}
export type Receipt = {
	id: number,
	at: number,
	count: number,
	outcome: string,
	earns: boolean,
	score: Score,
	show: boolean,
	goodSet: boolean,
}
export type Ctx = {
	candidate: Candidate?,
	receipts: { [string]: Receipt },
	scores: { [string]: LiveScore }, -- incoming bookings and all candidate seats, B2B partners share one score
	shutdown: boolean?,
	serial: number,

	pending: Score?, -- outgoing set awaiting its vote
	line: MixLineRules.Line,
	deps: Deps,
	ratings: { MixNames.RatingName },
	jobs: { [number]: number }, -- the JOBs offered to each player this turn (at most Turn.Songs)
	jobsMoon: { [number]: number }, -- the MOON of those the shift book paid (DeckHooks.job true), for the turn-end card
	houseHeld: boolean,
	result: MixLineView.Result?,
	notices: { [number]: MixLineView.Result },
	answered: { [number]: number }, -- each player's count of console prompt presses handled (MixLine.pressed), published as Mine.answered
	played: { string }, -- the track keys that were on air this turn, in order (the strip's Played)
	sets: { [number]: MixLineView.SetCard }, -- a finished turn's card by player, until its endsAt
	results: { [number]: MixLineView.Result }, -- a player's own last turn's Outcome name, until its endsAt
	kept: { [number]: number }, -- the server time until which a player the line told of a miss or a drop stays in the view
	marks: { [number]: MixLinePanel.PublishedMark }, -- the player's DJ LINE disc mark, kept while they are in the server
}

export type Book<P> = {
	matches: (string, P) -> boolean,
	seat: (P, string, boolean, boolean, boolean) -> (string?, boolean),
	job: (string) -> number?,
	busy: (string) -> boolean,
	hold: ({ string }, number, () -> ()) -> boolean,
	detach: (string, string, boolean) -> (string?, boolean),
	resolve: (string, boolean, string?, string, number) -> number,
	release: (string) -> (),
	present: (string) -> boolean,
	active: (string) -> boolean,
}

local function bind<P>(book: Book<P>, zone: string, playerOf: (number) -> P?): Candidate
	return {
		zone = zone,
		seat = function(id, chip, retire, apart, guest)
			local player = playerOf(id)
			if player == nil then
				return nil, false
			end
			return book.seat(player, chip, retire, apart, guest)
		end,
		job = book.job,
		busy = book.busy,
		hold = book.hold,
		detach = book.detach,
		resolve = book.resolve,
		release = book.release,
		present = book.present,
		active = book.active,
	}
end
return table.freeze({ bind = bind })
