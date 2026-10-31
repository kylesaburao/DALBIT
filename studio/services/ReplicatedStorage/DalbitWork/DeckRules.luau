-- The DJ's DECKS as rules (phase 6c2; docs/detail-notes/6c/6c2-plan.md; 6c-design.md decisions 12-13): NOW PLAYING's
-- time, NEXT's queue and when it plays, the crossfade's range, the pads' and HYPE's gaps, and the staff's override.
-- Pure Luau on plain values, no game access and no requires, so the offline tests drive it
-- (studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau). D is Kit.Work.Decks.
--
--   DeckRules.new()                         -- a deck's state { next = nil, picked = nil, hypeAt, padAt = {} }
--   DeckRules.clock(start, length, now)     -- seconds played and left (left nil with no length), never below 0
--   DeckRules.queue(deck, key, list)        -- NEXT: key queued when it is on the zone's list; ok
--   DeckRules.due(deck, start, length, now, lead) -- the queued key to pick now (lead seconds before the track's end,
--                                           -- so it starts as the playing one ends), or nil; it leaves the queue
--   DeckRules.seen(deck, track)             -- a track change seen: true when it was not the deck's own pick (the
--                                           -- admin STAFF tools or the shuffle), which clears NEXT (the staff tools
--                                           -- override the deck)
--   DeckRules.fade(value, D)                -- CROSSFADE clamped to its range on its step
--   DeckRules.hype(deck, now, D)            -- true when HYPE may fire now (HypeGap since the last), and marks it
--   DeckRules.pad(deck, pad, now, D)        -- true when a pad may play now (not while it plays), and marks it
--   DeckRules.plan(deck, start, length, now, lead, within) -- the queued key and the seconds from now to pick it, when
--                                           -- its pick (lead before the track's end) falls within `within` seconds;
--                                           -- it leaves the queue as due's does; else nil
--   DeckRules.changed(seenTrack, seenStart, track, start, picked) -- whether a track change is to be told to seen: a
--                                           -- new key, or the deck's own pick of the key already playing starting
--                                           -- again (a seek or resume of the same key is not one)
--   DeckRules.running(deck, now, D)         -- { [pad] = the server time it ends } for the pads playing now
--   DeckRules.hypeReady(deck, D)            -- the time HYPE may fire again, or nil when it may now (never fired)
--   DeckRules.time(seconds)                 -- "M:SS" (whole seconds, never below 0)
--   DeckRules.share(value, D)               -- CROSSFADE's place along its range, 0 to 1 (the slider's fill)
--   DeckRules.slide(share, D)               -- the CROSSFADE at a place along the slider, on its step
--   DeckRules.fired(at, now, seconds)       -- seconds since a pad or HYPE fired at server time `at`, while that is
--                                           -- inside `seconds` (a late joiner's old time is not a firing); else nil
--   DeckRules.sweep(age, seconds, high, low) -- FILTER's cut-off `age` seconds in: high down to low at the middle and
--                                           -- back, even in pitch (geometric)
--   DeckRules.shake(age, seconds)           -- HYPE's shake envelope, 1 at the press easing to 0 at `seconds`
-- ModuleScript at ReplicatedStorage.DalbitWork.DeckRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitWork/DeckRules.luau in the project folder.
local DeckRules = {}

export type Deck = { next: string?, picked: string?, hypeAt: number?, padAt: { [string]: number } }

function DeckRules.new(): Deck
	return { next = nil, picked = nil, hypeAt = nil, padAt = {} }
end

function DeckRules.clock(start: number, length: number?, now: number): (number, number?)
	local played = math.max(0, now - start)
	if not length then
		return played, nil
	end
	return math.min(played, length), math.max(0, length - played)
end

function DeckRules.queue(deck: Deck, key: string, list: { string }): boolean
	if not table.find(list, key) then
		return false
	end
	deck.next = key
	return true
end

function DeckRules.due(deck: Deck, start: number, length: number?, now: number, lead: number): string?
	if not deck.next or not length then
		return nil
	end
	if now < start + length - lead then
		return nil
	end
	local key = deck.next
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

function DeckRules.fade(value: number, D): number
	local c = D.Crossfade
	local v = math.clamp(value, c.min, c.max)
	return c.min + math.round((v - c.min) / c.step) * c.step
end

function DeckRules.hype(deck: Deck, now: number, D): boolean
	if deck.hypeAt and now - deck.hypeAt < D.HypeGap then
		return false
	end
	deck.hypeAt = now
	return true
end

function DeckRules.pad(deck: Deck, pad: string, now: number, D): boolean
	if not table.find(D.Pads, pad) then
		return false
	end
	local at = deck.padAt[pad]
	if at and now - at < D.PadSeconds then
		return false
	end
	deck.padAt[pad] = now
	return true
end

function DeckRules.plan(deck: Deck, start: number, length: number?, now: number, lead: number, within: number):
	(string?, number?)
	if not deck.next or not length then
		return nil, nil
	end
	local at = start + length - lead
	if at - now > within then
		return nil, nil
	end
	local key = deck.next
	deck.next, deck.picked = nil, key
	return key, math.max(0, at - now)
end

function DeckRules.changed(seenTrack: string?, seenStart: number?, track: string?, start: number?,
	picked: string?): boolean
	if track ~= seenTrack then
		return true
	end
	return picked ~= nil and track == picked and start ~= seenStart
end

function DeckRules.running(deck: Deck, now: number, D): { [string]: number }
	local out = {}
	for pad, at in deck.padAt do
		if now - at < D.PadSeconds then
			out[pad] = at + D.PadSeconds
		end
	end
	return out
end

function DeckRules.hypeReady(deck: Deck, D): number?
	return if deck.hypeAt then deck.hypeAt + D.HypeGap else nil
end

function DeckRules.time(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

function DeckRules.share(value: number, D): number
	local c = D.Crossfade
	return math.clamp((value - c.min) / (c.max - c.min), 0, 1)
end

function DeckRules.slide(share: number, D): number
	local c = D.Crossfade
	return DeckRules.fade(c.min + math.clamp(share, 0, 1) * (c.max - c.min), D)
end

function DeckRules.fired(at: any, now: number, seconds: number): number?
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

function DeckRules.shake(age: number, seconds: number): number
	local left = 1 - math.clamp(age / seconds, 0, 1)
	return left * left
end

return DeckRules
