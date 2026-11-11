--!strict
-- MixLineTypes: the types the hall DJ line's server modules share (MixLine, MixLineApply, the wiring in Mix.server): the seams
-- the line calls (the decks, the shift book) and the state it keeps. Types only, no runtime values; requires the rules' and the
-- view's types. Every player is a user id; Mix.server maps a Player to its id and back.
--   Decks    -- MixDecks' interface as the line uses it (by user id: MixLineDecks wraps the real one): take(owner),
--               setOwners(aOwner, bOwner), lockHandover(outgoing), lockIdle(outgoing), capLock(owner),
--               fadeToHouse(), release(endsAt), louder() (the on-air deck's id, nil with none), destroy()
--   Hooks    -- DeckHooks' calls by user id: seat, unseat, job, busy, may
--   Outcomes -- DeckHooks.Outcome's values
--   Deps     -- what MixLine is built from: decks, hooks, outcomes, the chip's id and word, clocks, names, the stat bump, the Goals
--               and crowd buses, the track end, the distance to DJ_SPOT, the publisher and the one-time warning
--   Ctx      -- the line's state: the Line, who this module seated, who is paid, the turn's ratings and JOB counts, who is being
--               unseated (the stopped callback ignores them), the house hold, the last result and the notices
-- ModuleScript at ServerScriptService.DalbitMix.MixLineTypes.
local MixLineRules = require("../../ReplicatedStorage/DalbitMix/MixLineRules")
local MixLineView = require("../../ReplicatedStorage/DalbitMix/MixLineView")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")

export type Decks = {
	take: (self: Decks, owner: number) -> (),
	setOwners: (self: Decks, aOwner: number?, bOwner: number?) -> (),
	lockHandover: (self: Decks, outgoing: number) -> (),
	lockIdle: (self: Decks, outgoing: number) -> (),
	capLock: (self: Decks, owner: number) -> (),
	fadeToHouse: (self: Decks) -> (),
	release: (self: Decks, endsAt: number) -> (),
	louder: (self: Decks) -> string?,
	destroy: (self: Decks) -> (),
}
export type Hooks = {
	seat: (id: number, chipId: string, retireNpc: boolean) -> boolean,
	unseat: (id: number, line: string?, outcome: string) -> (),
	job: (id: number) -> boolean,
	busy: (id: number) -> boolean,
	may: (id: number) -> boolean,
}
export type Outcomes = { Completed: string, Forfeit: string, Left: string }
export type Deps = {
	decks: Decks,
	hooks: Hooks,
	outcomes: Outcomes,
	chipId: string,
	lineWord: string?,
	now: () -> number,
	nameOf: (id: number) -> string,
	bump: (id: number, stat: string) -> boolean,
	setRated: (id: number, setWord: string) -> (),
	crowd: (rating: string) -> (),
	trackEndsAt: (deckId: string?) -> number,
	distanceToSpot: (id: number) -> number?,
	publish: (strip: MixLineView.Strip, mine: { [number]: MixLineView.Mine }) -> (),
	say: (reason: string, message: string) -> (),
}
export type Ctx = {
	line: MixLineRules.Line,
	deps: Deps,
	seated: { [number]: boolean },
	earns: { [number]: boolean },
	ratings: { MixNames.RatingName },
	jobs: { [number]: number },
	ending: { [number]: boolean },
	houseHeld: boolean,
	heldDeck: string?,
	result: MixLineView.Result?,
	notices: { [number]: MixLineView.Result },
}

return {}
