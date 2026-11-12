--!strict
-- The hall DJ's DECKS as rules (6c-design.md decisions 12-13): NOW PLAYING's time, NEXT's queue and when it plays, the
-- pads' and HYPE's gaps, and the staff's override. Pure Luau on plain values, no game access and no requires, so the
-- offline tests drive it (studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau). decks is WorkConfig's Decks.
-- ModuleScript at ReplicatedStorage.DalbitWork.DeckRules.
--
--   DeckRules.new(fade)                     -- a deck's state { next = nil, picked = nil, hypeAt, padAt = {}, fade }: fade the
--                                           -- CROSSFADE seconds a deck with one starts at, nil for a deck with none
--   DeckRules.setFade(deck, seconds, fade)  -- CROSSFADE set: true (and the deck's fade now seconds) when the deck has one and
--                                           -- seconds is a finite number from fade.Least to fade.Most; else false, nothing
--                                           -- changed (NaN, infinity, out of range, or a deck with none)
--   DeckRules.clock(start, length, now)     -- seconds played and left (left nil with no length), never below 0
--   DeckRules.queue(deck, key, list)        -- NEXT: key queued when it is on the zone's list; ok
--   DeckRules.due(deck, start, length, now, lead) -- the queued key to pick now (lead seconds before the track's end,
--                                           -- so it starts as the playing one ends), or nil; it leaves the queue
--   DeckRules.seen(deck, track)             -- a track change seen: true when it was not the deck's own pick (the
--                                           -- admin STAFF tools or the shuffle), which clears NEXT (the staff tools
--                                           -- override the deck)
--   DeckRules.hype(deck, now, decks)        -- true when HYPE may fire now (HypeGap since the last), and marks it
--   DeckRules.pad(deck, pad, now, decks)    -- true when a pad may play now (not while it plays), and marks it; false
--                                           -- for a name that is no pad (a request's argument, refused)
--   DeckRules.plan(deck, start, length, now, lead, within) -- the queued key and the seconds from now to pick it, when
--                                           -- its pick (lead before the track's end) falls within `within` seconds;
--                                           -- it leaves the queue as due's does; else nil
--   DeckRules.changed(seenTrack, seenStart, track, start, picked) -- whether a track change is to be told to seen: a
--                                           -- new key, or the deck's own pick of the key already playing starting
--                                           -- again (a seek or resume of the same key is not one)
--   DeckRules.running(deck, now, decks)     -- { [pad] = the server time it ends } for the pads playing now
--   DeckRules.hypeReady(deck, decks)        -- the time HYPE may fire again, or nil when it may now (never fired)
--   DeckRules.view(deck, zone, music, list, titles, now, decks, line) -- State.deck as the server sends it: { zone, track,
--                                           -- title, start, length, paused (the music's: Music), list (the zone's track
--                                           -- keys), titles (by key), next, pads (running), hypeAt (HYPE's next time), fade
--                                           -- (CROSSFADE seconds, nil for a deck with none) },
--                                           -- plus line (a passing word for a refused press) when given
--   DeckRules.time(seconds)                 -- "M:SS" (whole seconds, never below 0)
--   DeckRules.fired(at, now, seconds)       -- seconds since a pad or HYPE fired at server time `at`, while that is
--                                           -- inside `seconds` (a late joiner's old time is not a firing); else nil
--   DeckRules.sweep(age, seconds, high, low) -- FILTER's cut-off `age` seconds in: high down to low at the middle and
--                                           -- back, even in pitch (geometric)
--   DeckRules.fadeShare(seconds, fade)      -- the slider's place (0 at fade.Least to 1 at fade.Most) for a CROSSFADE of seconds
--   DeckRules.fadeSeconds(share, fade)      -- the whole seconds a slider place stands for, from Least to Most
--   DeckRules.fadeSnaps(fade)               -- the slider's places for each whole second from Least to Most, in order
--   DeckRules.cheer(key, assets)            -- the asset id of the HYPE cheer: assets[key].id when key names an entry with a
--                                           -- positive id; nil for no key (the place has no cheer) or an entry without one
--   DeckRules.hypeZone(name, prefix, zones) -- the zone a SoundSync attribute name is HYPE for (prefix .. zone, the zone one
--                                           -- of zones), else nil: the cheer plays to that zone only
--   DeckRules.shake(age, seconds)           -- HYPE's shake envelope, 1 at the press easing to 0 at `seconds`
--   DeckRules.handed(line, claimed)         -- whether a deck is the DJ line's: the line chip's (WorkConfig.Chips' line)
--                                           -- while the hall is claimed (DeckHooks.claimHall)
--   DeckRules.handedRefuses(handed, verb, keep) -- whether a handed deck refuses verb: every verb but keep (HYPE, which
--                                           -- the mixer fires through DeckHooks.hype); a deck not handed refuses none
--   DeckRules.lineHeld(booking, line, claimed) -- whether the DJ line's mixer holds a deck's zone: a seat the line booked
--                                           -- (booking, DeckSeats') from its start, before any venue's claim, else
--                                           -- DeckRules.handed. So a deck never writes its zone before the claim marks it
--                                           -- handed
--   DeckRules.zoneRefuses(handed, booking, verb, keep) -- whether a deck refuses verb: handedRefuses, and every verb (HYPE
--                                           -- too) for a seat booked apart: its venue holds no part of the chip's zone
-- Types: Deck, Music, View, Booking.
local DeckRules = {}

-- a DJ seat the line booked (DeckSeats.seat): apart, another venue's seat (one whose zone is not the chip's)
export type Booking = { apart: boolean }
export type Deck = {
	next: string?,
	picked: string?,
	hypeAt: number?,
	padAt: { [string]: number },
	fade: number?,
}

export type Music = {
	track: string?,
	title: string?,
	start: number?,
	length: number?,
	paused: number?,
}
export type View = {
	zone: string,
	track: string?,
	title: string?,
	start: number?,
	length: number?,
	paused: number?,
	list: { string },
	titles: { [string]: string },
	next: string?,
	pads: { [string]: number },
	hypeAt: number?,
	fade: number?,
	line: string?,
}

local SECONDS_PER_MINUTE = 60

function DeckRules.new(fade: number?): Deck
	return { next = nil, picked = nil, hypeAt = nil, padAt = {}, fade = fade }
end

function DeckRules.setFade(deck: Deck, seconds: unknown, fade: { Least: number, Most: number }): boolean
	if deck.fade == nil or type(seconds) ~= "number" or seconds ~= seconds then
		return false
	end
	if seconds < fade.Least or seconds > fade.Most then
		return false -- also refuses infinity
	end
	deck.fade = seconds
	return true
end

function DeckRules.clock(start: number, length: number?, now: number): (number, number?)
	local played = math.max(0, now - start)
	if length == nil then
		return played, nil
	end
	return math.min(played, length), math.max(0, length - played)
end

function DeckRules.queue(deck: Deck, key: string, list: { string }): boolean
	if table.find(list, key) == nil then
		return false
	end
	deck.next = key
	return true
end

function DeckRules.due(deck: Deck, start: number, length: number?, now: number, lead: number): string?
	local key = deck.next
	if key == nil or length == nil then
		return nil
	end
	if now < start + length - lead then
		return nil
	end
	deck.next, deck.picked = nil, key
	return key
end

function DeckRules.seen(deck: Deck, track: string?): boolean
	if track ~= nil and track == deck.picked then
		deck.picked = nil
		return false
	end
	deck.next = nil
	return true
end

function DeckRules.hype(deck: Deck, now: number, decks: { HypeGap: number }): boolean
	local at = deck.hypeAt
	if at ~= nil and now - at < decks.HypeGap then
		return false
	end
	deck.hypeAt = now
	return true
end

function DeckRules.pad(deck: Deck, pad: string, now: number, decks: { Pads: { string }, PadSeconds: number }): boolean
	if table.find(decks.Pads, pad) == nil then
		return false
	end
	local at = deck.padAt[pad]
	if at ~= nil and now - at < decks.PadSeconds then
		return false
	end
	deck.padAt[pad] = now
	return true
end

function DeckRules.plan(
	deck: Deck,
	start: number,
	length: number?,
	now: number,
	lead: number,
	within: number
): (string?, number?)
	local key = deck.next
	if key == nil or length == nil then
		return nil, nil
	end
	local at = start + length - lead
	if at - now > within then
		return nil, nil
	end
	deck.next, deck.picked = nil, key
	return key, math.max(0, at - now)
end

function DeckRules.changed(
	seenTrack: string?,
	seenStart: number?,
	track: string?,
	start: number?,
	picked: string?
): boolean
	if track ~= seenTrack then
		return true
	end
	return picked ~= nil and track == picked and start ~= seenStart
end

function DeckRules.running(deck: Deck, now: number, decks: { PadSeconds: number }): { [string]: number }
	local out = {}
	for pad, at in deck.padAt do
		if now - at < decks.PadSeconds then
			out[pad] = at + decks.PadSeconds
		end
	end
	return out
end

function DeckRules.hypeReady(deck: Deck, decks: { HypeGap: number }): number?
	local at = deck.hypeAt
	return if at ~= nil then at + decks.HypeGap else nil
end

function DeckRules.view(
	deck: Deck,
	zone: string,
	music: Music,
	list: { string },
	titles: { [string]: string },
	now: number,
	decks: { PadSeconds: number, HypeGap: number },
	line: string?
): View
	return {
		zone = zone,
		track = music.track,
		title = music.title,
		start = music.start,
		length = music.length,
		paused = music.paused,
		list = list,
		titles = titles,
		next = deck.next,
		pads = DeckRules.running(deck, now, decks),
		hypeAt = DeckRules.hypeReady(deck, decks),
		fade = deck.fade,
		line = line,
	}
end

function DeckRules.time(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // SECONDS_PER_MINUTE, s % SECONDS_PER_MINUTE)
end

function DeckRules.fired(at: unknown, now: number, seconds: number): number?
	if type(at) ~= "number" then
		return nil
	end
	local age = now - at
	return if age >= 0 and age < seconds then age else nil
end

function DeckRules.sweep(age: number, seconds: number, high: number, low: number): number
	local t = math.clamp(age / seconds, 0, 1)
	local depth = 1 - math.abs(2 * t - 1)
	return high * (low / high) ^ depth
end

function DeckRules.fadeShare(seconds: number, fade: { Least: number, Most: number }): number
	return math.clamp((seconds - fade.Least) / (fade.Most - fade.Least), 0, 1)
end

function DeckRules.fadeSeconds(share: number, fade: { Least: number, Most: number }): number
	local span = fade.Most - fade.Least
	return math.clamp(math.floor(fade.Least + math.clamp(share, 0, 1) * span + 0.5), fade.Least, fade.Most)
end

function DeckRules.fadeSnaps(fade: { Least: number, Most: number }): { number }
	local out: { number } = {}
	for seconds = fade.Least, fade.Most do
		table.insert(out, DeckRules.fadeShare(seconds, fade))
	end
	return out
end

function DeckRules.cheer(key: string?, assets: { [string]: { id: number? } }): number?
	if key == nil then
		return nil
	end
	local entry = assets[key]
	local id = if entry ~= nil then entry.id else nil
	return if id ~= nil and id > 0 then id else nil
end

function DeckRules.hypeZone(name: string, prefix: string, zones: { string }): string?
	if string.sub(name, 1, #prefix) ~= prefix then
		return nil
	end
	local zone = string.sub(name, #prefix + 1)
	return if table.find(zones, zone) ~= nil then zone else nil
end

function DeckRules.shake(age: number, seconds: number): number
	local left = 1 - math.clamp(age / seconds, 0, 1)
	return left * left
end

function DeckRules.handed(line: boolean, claimed: boolean): boolean
	return line and claimed
end

function DeckRules.handedRefuses(handed: boolean, verb: string, keep: string): boolean
	return handed and verb ~= keep
end

function DeckRules.lineHeld(booking: Booking?, line: boolean, claimed: boolean): boolean
	return booking ~= nil or DeckRules.handed(line, claimed)
end

function DeckRules.zoneRefuses(handed: boolean, booking: Booking?, verb: string, keep: string): boolean
	return (booking ~= nil and booking.apart) or DeckRules.handedRefuses(handed, verb, keep)
end

return DeckRules
