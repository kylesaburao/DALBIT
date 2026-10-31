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

return DeckRules
