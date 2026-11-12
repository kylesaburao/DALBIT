--!strict
-- MixDecksTypes: the types the hall mixer's authoritative server shares across its modules (MixDecks, MixDecksCore,
-- MixDecksRequests, MixDecksWatch, MixDecksFade). Types only, no values; requires the pure DalbitMix modules for their types.
--   Env<P>      what the server needs from outside, injected so offline tests drive it: the clock, the ticker, the state's
--               publish and unpublish, the request remote, the rating event, the hall tracks, the playlists seam, the hall claim and
--               HYPE. P is the player type (a Roblox Player at runtime); idOf turns one into its UserId.
--   Deps<P>     Env plus MixLine's callbacks: onRated, onLouder, onFilled, onRequest, an optional judge step (tests) and an optional
--               sampled (the mix each tick until a release and after each accepted request: MixVenue's show deck feed).
--   Core<P>     the mutable state one MixDecks owns, passed to its helper modules.
--   Decks<P>    the public API MixLine calls.
--   Hold<P>     who owns each deck and how the players of an outgoing turn are locked (MixLineRules.decksOf, in players), which
--               decks:apply sets.
-- Types: TrackInfo, Handed, Playlists, Env, Deps, Core, Decks, Hold, Arm, Pending, Ramp, FadePlan.
local MixBeat = require("../../ReplicatedStorage/DalbitMix/MixBeat")
local MixJudge = require("../../ReplicatedStorage/DalbitMix/MixJudge")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../ReplicatedStorage/DalbitMix/MixState")
local Limiter = require("../../ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")

export type TrackInfo = { analysis: MixBeat.Track, duration: number } -- a hall track's beat analysis and length in seconds
-- Playlists.hand(at): the hall zone's player stops, and the playing track's key and the server time it started come back (Handed),
-- with true; deck A takes it over at server time `at` at the position the track has reached. A zone still handed (a release
-- pending) comes back as nil and true: the release is called off and the decks keep what they hold. Nothing to hand: nil and
-- false. Playlists.release(endsAt): the house starts its next drawn track at the on-air deck's end, overlapped by the decks'
-- own fade.
export type Handed = { key: string, start: number } -- the track the house was playing and the server time it started
export type Playlists = {
	hand: (at: number) -> (Handed?, boolean), -- the track handed, and whether the zone is the decks' after the call
	release: (endsAt: number) -> (),
}
export type Env<P> = {
	now: () -> number, -- the server clock (GetServerTimeNow)
	idOf: (player: P) -> number,
	every: (seconds: number, fn: () -> ()) -> () -> (), -- the ticker; returns its stop
	publish: (changed: { [string]: MixState.AttrValue }) -> (), -- sets these attributes on the published state
	unpublish: (keys: { string }) -> (), -- removes these attributes from the published state
	connect: (handler: (player: P, raw: unknown) -> ()) -> () -> (), -- the request remote's server event; returns its disconnect
	tell: (player: P, deck: MixNames.DeckId, rating: MixNames.RatingName) -> (), -- the rating word, to a DJ's client
	track: (key: string) -> TrackInfo?, -- a hall track's analysis, nil for a key that is not one
	nextTrack: () -> string?, -- the next shuffle track's key, for the house fill
	playlists: Playlists?, -- nil: take and release warn once and do nothing
	claimHall: () -> () -> (), -- DeckHooks.claimHall; returns the unclaim
	hype: (player: P) -> boolean, -- DeckHooks.hype
	warn: (message: string) -> (),
	close: () -> (), -- the state and the remotes are no longer this server's
}
export type Deps<P> = {
	env: Env<P>,
	onRated: (deck: MixNames.DeckId, rating: MixNames.RatingName, owners: { P }) -> (),
	onLouder: (deck: MixNames.DeckId?) -> (),
	onFilled: (deck: MixNames.DeckId) -> (),
	onRequest: (player: P) -> (),
	step: ((judge: MixJudge.Judge, sample: MixJudge.Sample) -> MixJudge.Event?)?, -- defaults to MixJudge.step
	-- each tick until a release, after the judge, and after each accepted request while the players hold the hall: the mix as
	-- the server holds it and the server time
	sampled: ((mix: MixState.MixState, now: number) -> ())?,
}
export type Arm = { track: string, expires: number } -- a LOAD onto an audible deck waiting for its second press
-- a refused continuous value, applied on the next tick; seq is its press sequence number (MixNames.Field.Seq), nil with none
export type Pending<P> = { player: P, userId: number, request: MixState.Request, seq: number? }
-- One value moving over time when the decks are handed back: a channel knob or fader of a deck, or the crossfader.
export type Ramp = {
	deck: MixNames.DeckId,
	control: MixNames.ControlName?, -- nil: the crossfader
	from: number,
	to: number,
	startAt: number,
	seconds: number,
}
export type FadePlan = { ramps: { Ramp }, loopExitAt: number, loopDeck: MixNames.DeckId }
export type Core<P> = {
	env: Env<P>,
	say: SayOnce.Say,
	limiter: Limiter.Limiter<P>,
	state: MixState.MixState,
	sent: { [string]: MixState.AttrValue }, -- every attribute last published
	armed: { [string]: Arm },
	loadAgainUntil: { [string]: number },
	syncRefusedAt: { [string]: number },
	loadSerial: { [string]: number }, -- per deck: loads so far
	blendedLoad: { [string]: number }, -- per deck: the load serial a rated blend last went into or out of (nil: none yet)
	people: { [number]: P },
	locked: { [number]: boolean }, -- players locked ReadOnly (MixNames.Lock): every request refused
	pending: { [string]: Pending<P> }, -- by MixNames.controlKey
	acks: { [number]: number }, -- per player: the Seq of the latest request handled (published in MixNames.Attr.ack's echo)
	rev: number, -- the state's revision (MixNames.Attr.Rev): raised by each flush that changes a state or flag key, never lowered
	judge: MixJudge.Judge,
	louderNext: MixNames.DeckId?, -- the louder deck the levels read now, while it differs from state.louder (nil: none audible)
	louderSince: number?, -- since when the levels have read louderNext; nil while they read state.louder
	silentSince: number?,
	pausedAt: number?, -- a DJ's PAUSE, or a CUE that stopped it, of a deck the hall heard: the fill waits Silence.PauseGraceSeconds from it
	active: boolean, -- the players hold the hall
	houseHeld: boolean, -- the decks are handed back: no rating; a fill is the house's
	heldDeck: MixNames.DeckId?, -- the deck the house hands back from (fadeToHouse's target, or the house's fill), nil with none
	unclaim: (() -> ())?,
	stopTick: (() -> ())?,
	fade: FadePlan?,
	warnedHand: boolean,
	idleOwners: { [number]: boolean }, -- players locked Idle (MixNames.Lock): their inaudible deck that is not on air locks
	nextDj: { [string]: boolean }, -- per deck: locked and reading NEXT DJ, while its owner is locked Idle
	capLocked: { [number]: boolean }, -- owners whose transport and loop-in are locked
}
export type Hold<P> = {
	owners: { [MixNames.DeckId]: P }, -- by MixNames.Deck id (absent: nobody)
	locked: { [P]: MixNames.LockName },
	capLocked: { [P]: boolean },
}
export type Decks<P> = {
	take: (self: Decks<P>, owner: P) -> boolean, -- true when `owner` holds the decks after it
	apply: (self: Decks<P>, hold: Hold<P>) -> (),
	fadeToHouse: (self: Decks<P>) -> (),
	release: (self: Decks<P>, endsAt: number) -> (),
	louder: (self: Decks<P>) -> MixNames.DeckId?,
	heldDeck: (self: Decks<P>) -> MixNames.DeckId?,
	airDeck: (self: Decks<P>) -> MixNames.DeckId, -- the held-deck rule: the louder deck; with none, A when it plays, else B
	endsAt: (self: Decks<P>, deck: MixNames.DeckId) -> number?,
	trackOf: (self: Decks<P>, deck: MixNames.DeckId) -> string?,
	forget: (self: Decks<P>, player: P) -> (),
	destroy: (self: Decks<P>) -> (),
}

return table.freeze({})
