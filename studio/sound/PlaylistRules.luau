--!strict
-- The zone playlists' transport state machine (README section 14): pure Luau, plain values, so the server's Playlists
-- applies its answers to the player and the offline tests (studio/sound/tests/playlistrules.luau) drive it. It holds no
-- state: each call takes a zone's deck (the key playing, its TrackStart, its length, PausedAt, whether a player DJ's
-- decks have it) and returns what to do.
-- The arithmetic is DalbitSound.Transport's, handed in once (PlaylistRules.new), since this module sits on the server
-- and Transport in ReplicatedStorage.
--   PlaylistRules.Act.<a>          -- what a staff call does: None (nothing, silently), Warn (skipped, with a warning),
--                                  -- Hold (move the held place; for a hand, the zone is handed), Play (play on from an
--                                  -- offset), Carry (the track playing carries on, its next drawn again), Advance (the
--                                  -- next starts now; for a release, the next drawn starts at the hand-back), Refuse
--                                  -- (a player DJ's decks have the zone: refused, with a warning), Wait (a list
--                                  -- change while handed: the list is taken, and nothing starts until the release) or
--                                  -- Keep (a hand while handed: the zone stays the decks', a release pending called off)
--   rules.volumeKey(own, key)      -- the Kit.Sound.Assets entry `key` plays at in a zone whose own list is `own`: its
--                                  -- own on that list, else the zone's built track's (own[1])
--   rules.resuming(deck, key, offset) -- whether a start of `key` `offset` seconds in carries on the track playing, so
--                                  -- the player keeps its asset (a resume or a seek)
--   rules.play(length, offset, at, now) -- a track starting `offset` seconds in (0 for a new track; a resume's or
--                                  -- seek's place), at server time `at` when given (a timed start) else now: its start
--                                  -- (TrackStart), the player's TimePosition and its NextStart
--   rules.carry(start, length, hasNext, now, pressLead) -- the next track's start once it has loaded, near the end of
--                                  -- the one that started at `start`: at the end, else (loaded late) one reach on; and
--                                  -- whether NextStart is published again (a loaded next that moved)
--   rules.pause(deck, now)         -- Refuse while handed, None while already paused, Warn with nothing playing, else
--                                  -- Hold and PausedAt
--   rules.resume(deck)             -- Refuse while handed, None unless paused, else Play from PausedAt
--   rules.seek(deck, seconds)      -- Refuse while handed, Warn with nothing playing or no number, else the place
--                                  -- (Transport.seek) and Hold while paused, Play otherwise
--   rules.setList(deck, keys)      -- Warn for an empty list; Wait while handed; Carry while the track playing is on the
--                                  -- new list and not paused; else Advance
--   rules.refuses(deck)            -- whether a player DJ's decks have the zone, so a skip, pick or staff verb is refused
--   rules.hand(deck, now)          -- Keep while already handed (the decks hold their own tracks, so none is handed
--                                  -- again); Warn while nothing of its list plays (the built
--                                  -- track looping): nothing to hand, so the zone plays on; else Hold with the track the
--                                  -- zone had on, for the decks to take over: its key and its TrackStart (a paused
--                                  -- track's start as a resume would set it now)
--   rules.release(deck, endsAt)    -- Warn unless handed with a finite end time (server seconds), else Advance
--   rules.redraw(pending, keys)            -- preserve a pending release deadline when its draw needs replacing
--   rules.releaseAt(endsAt, fade, now, pressLead) -- the server time the house's next track starts once loaded on a
--                                  -- release: `fade` seconds before the decks' end, under its last seconds; one reach
--                                  -- on when that has passed (Transport.nextAt)
-- ModuleScript at ServerScriptService.DalbitSound.PlaylistRules. Mirror of studio/sound/PlaylistRules.luau in the
-- project folder.
local PlaylistRules = {}

-- the arithmetic Transport provides (a type only: the module itself is handed to new)
type Transport = typeof(require(game.ReplicatedStorage.DalbitSound.Transport))

export type ActName = "None" | "Warn" | "Hold" | "Play" | "Carry" | "Advance" | "Refuse" | "Wait" | "Keep"

PlaylistRules.Act = table.freeze({
	None = "None" :: ActName,
	Warn = "Warn" :: ActName,
	Hold = "Hold" :: ActName,
	Play = "Play" :: ActName,
	Carry = "Carry" :: ActName,
	Advance = "Advance" :: ActName,
	Refuse = "Refuse" :: ActName,
	Wait = "Wait" :: ActName,
	Keep = "Keep" :: ActName,
})
local Act = PlaylistRules.Act

-- a zone's transport: the key playing (now), its TrackStart (start), its length (nil while the built track loops) and
-- PausedAt (paused, nil while playing) and whether a player DJ's decks have it (handed: true, else nil)
export type Deck = {
	now: string?,
	start: number?,
	length: number?,
	paused: number?,
	handed: boolean?,
}

-- a track starting (rules.play)
export type Start = {
	start: number,
	position: number,
	nextStart: number,
}

export type Pending = { endsAt: number, key: string? }
export type Rules = {
	redraw: (pending: Pending?, keys: { string }) -> number?,
	volumeKey: (own: { string }, key: string) -> string,
	resuming: (deck: Deck, key: string, offset: number) -> boolean,
	play: (length: number, offset: number, at: number?, now: number) -> Start,
	carry: (start: number, length: number, hasNext: boolean, now: number, pressLead: number) -> (number, boolean),
	pause: (deck: Deck, now: number) -> (ActName, number?),
	resume: (deck: Deck) -> (ActName, number?),
	seek: (deck: Deck, seconds: unknown) -> (ActName, number?),
	setList: (deck: Deck, keys: { string }) -> ActName,
	refuses: (deck: Deck) -> boolean,
	hand: (deck: Deck, now: number) -> (ActName, string?, number?),
	release: (deck: Deck, endsAt: unknown) -> ActName,
	releaseAt: (endsAt: number, fade: number, now: number, pressLead: number) -> number,
}

function PlaylistRules.new(transport: Transport): Rules
	local function volumeKey(own: { string }, key: string): string
		return if table.find(own, key) ~= nil then key else own[1]
	end

	local function resuming(deck: Deck, key: string, offset: number): boolean
		return offset > 0 and deck.now == key
	end

	local function play(length: number, offset: number, at: number?, now: number): Start
		local start = if at ~= nil then at else transport.resume(offset, now)
		return {
			start = start,
			position = if at ~= nil then transport.offset(at, now) else offset,
			nextStart = transport.nextStart(start, length),
		}
	end

	local function carry(
		start: number,
		length: number,
		hasNext: boolean,
		now: number,
		pressLead: number
	): (number, boolean)
		local planned = transport.nextStart(start, length)
		local at = transport.nextAt(planned, now, pressLead)
		return at, hasNext and at ~= planned
	end

	local function refuses(deck: Deck): boolean
		return deck.handed == true
	end

	local function pause(deck: Deck, now: number): (ActName, number?)
		if refuses(deck) then
			return Act.Refuse, nil
		end
		if deck.paused ~= nil then
			return Act.None, nil
		end
		local start, length = deck.start, deck.length
		if deck.now == nil or start == nil or length == nil then
			return Act.Warn, nil
		end
		return Act.Hold, transport.pause(start, now, length)
	end

	local function resume(deck: Deck): (ActName, number?)
		if refuses(deck) then
			return Act.Refuse, nil
		end
		if deck.paused == nil then
			return Act.None, nil
		end
		return Act.Play, deck.paused
	end

	local function seek(deck: Deck, seconds: unknown): (ActName, number?)
		if refuses(deck) then
			return Act.Refuse, nil
		end
		local length = deck.length
		if deck.now == nil or length == nil or type(seconds) ~= "number" then
			return Act.Warn, nil
		end
		local offset = transport.seek(seconds, length)
		return if deck.paused ~= nil then Act.Hold else Act.Play, offset
	end

	local function setList(deck: Deck, keys: { string }): ActName
		if #keys == 0 then
			return Act.Warn
		end
		if refuses(deck) then
			return Act.Wait
		end
		local now = deck.now
		if
			now ~= nil
			and deck.start ~= nil
			and deck.length ~= nil
			and deck.paused == nil
			and table.find(keys, now) ~= nil
		then
			return Act.Carry
		end
		return Act.Advance
	end

	local function hand(deck: Deck, now: number): (ActName, string?, number?)
		if refuses(deck) then
			return Act.Keep, nil, nil
		end
		local key, start, paused = deck.now, deck.start, deck.paused
		if key == nil or start == nil or deck.length == nil then
			return Act.Warn, nil, nil
		end
		return Act.Hold, key, if paused ~= nil then transport.resume(paused, now) else start
	end

	local function release(deck: Deck, endsAt: unknown): ActName
		local finite = type(endsAt) == "number" and endsAt == endsAt and math.abs(endsAt) ~= math.huge
		return if refuses(deck) and finite then Act.Advance else Act.Warn
	end

	local function redraw(pending: Pending?, keys: { string }): number?
		if pending ~= nil and (pending.key == nil or table.find(keys, pending.key) == nil) then
			return pending.endsAt
		end
		return nil
	end

	local function releaseAt(endsAt: number, fade: number, now: number, pressLead: number): number
		return transport.nextAt(endsAt - fade, now, pressLead)
	end

	return table.freeze({
		volumeKey = volumeKey,
		resuming = resuming,
		play = play,
		carry = carry,
		pause = pause,
		resume = resume,
		seek = seek,
		setList = setList,
		refuses = refuses,
		hand = hand,
		release = release,
		releaseAt = releaseAt,
		redraw = redraw,
	})
end

return table.freeze(PlaylistRules)
