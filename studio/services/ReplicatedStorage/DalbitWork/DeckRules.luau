--!strict
-- The hall DJ's deck as rules (6c-design.md decisions 12-13): HYPE's gap, the cheer's asset, a firing's age and the
-- shake's envelope, and the seat booked apart. Pure Luau on plain values, no game access and no requires, so the offline
-- tests drive it (studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau). decks is WorkConfig's Decks.
-- ModuleScript at ReplicatedStorage.DalbitWork.DeckRules.
--
--   DeckRules.new()                         -- a deck's state { hypeAt = nil }
--   DeckRules.hype(deck, now, decks)        -- true when HYPE may fire now (HypeGap since the last), and marks it
--   DeckRules.fired(at, now, seconds)       -- seconds since HYPE fired at server time `at`, while that is inside
--                                           -- `seconds` (a late joiner's old time is not a firing); else nil
--   DeckRules.cheer(key, assets)            -- the asset id of the HYPE cheer: assets[key].id when key names an entry with a
--                                           -- positive id; nil for no key (the place has no cheer) or an entry without one
--   DeckRules.hypeZone(name, prefix, zones) -- the zone a SoundSync attribute name is HYPE for (prefix .. zone, the zone one
--                                           -- of zones), else nil: the cheer plays to that zone only
--   DeckRules.shake(age, seconds)           -- HYPE's shake envelope, 1 at the press easing to 0 at `seconds`
--   DeckRules.apart(booking)                -- whether a deck's seat is booked apart (another venue's, DeckSeats'): its
--                                           -- venue holds no part of the chip's zone, so its HYPE is refused
-- Types: Deck, Booking.
local DeckRules = {}

-- a DJ seat the line booked (DeckSeats.seat): apart, another venue's seat (one whose zone is not the chip's)
export type Booking = { apart: boolean }
export type Deck = { hypeAt: number? }

function DeckRules.new(): Deck
	return { hypeAt = nil }
end

function DeckRules.hype(deck: Deck, now: number, decks: { HypeGap: number }): boolean
	local at = deck.hypeAt
	if at ~= nil and now - at < decks.HypeGap then
		return false
	end
	deck.hypeAt = now
	return true
end

function DeckRules.fired(at: unknown, now: number, seconds: number): number?
	if type(at) ~= "number" then
		return nil
	end
	local age = now - at
	return if age >= 0 and age < seconds then age else nil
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

function DeckRules.apart(booking: Booking?): boolean
	return booking ~= nil and booking.apart
end

return DeckRules
