-- The experienced clubbers' rules (brief 18 item 25): who is a clubber, where in the pit a clubber dances, how long
-- one stays, and when the street's clubbers walk. Pure Luau: no Roblox API; values come from cfg (Kit.ClubLife's
-- Clubber keys, or Kit.Npc's copies of them) and the sky's segments (Kit.Atmosphere.Segments), passed in, so the
-- offline tests drive it. ClubLife, Life, Population and Streets use it.
--
--   Clubbers.isClubber(k, share)       -- whether slot k (1, 2, ...) of a run is a clubber's: an even spread, so the
--       first n slots hold Clubbers.count(n, share) clubbers for every n
--   Clubbers.count(n, share)           -- math.round(n * share)
--   Clubbers.clubLeg(itinerary, venues) -- the index of the itinerary's first club venue (venues[name].club), or nil
--   Clubbers.prefer(free, near)        -- the indices of free (a list) that are in near (a set), in free's order; free
--       itself when none is
--   Clubbers.umbraClubber(itinerary, roll, umbra) -- whether a guest of a party on itinerary wears a clubber look:
--       the itinerary takes in umbra.venue and roll (0..1) falls under umbra.chance
--   Clubbers.sky(segments)             -- { keys = { [key] = seconds into the cycle where it starts }, period } of the
--       sky's looping segments (the first segment's `from` at 0)
--   Clubbers.skyTime(now, attrs, sky)  -- seconds into the cycle at server time now, from SkySync's attributes
--       (attrs.CycleStart, attrs.HoldAt: a held jump's place); nil without a CycleStart (no sky running)
--   Clubbers.nightLeft(t, sky, night)  -- the seconds left of the night (night.from to night.to, key names, wrapping
--       round the period) at cycle time t; nil outside it or when t is nil
--   Clubbers.stay(usual, left)         -- a clubber's stay: through the night (at least left, the seconds left of
--       it) and never shorter than the usual stay; the usual stay by day (left nil)
-- Mirror of studio/npc/Clubbers.luau in the project folder.
local Clubbers = {}

function Clubbers.count(n: number, share: number): number
	return math.round(n * share)
end

function Clubbers.isClubber(k: number, share: number): boolean
	return Clubbers.count(k, share) > Clubbers.count(k - 1, share)
end

function Clubbers.clubLeg(itinerary: { string }, venues): number?
	for i, name in itinerary do
		local v = venues[name]
		if v and v.club then
			return i
		end
	end
	return nil
end

function Clubbers.prefer(free: { number }, near: { [number]: boolean }): { number }
	local out = {}
	for _, i in free do
		if near[i] then
			table.insert(out, i)
		end
	end
	return if #out > 0 then out else free
end

function Clubbers.umbraClubber(itinerary: { string }, roll: number, umbra): boolean
	return table.find(itinerary, umbra.venue) ~= nil and roll < umbra.chance
end

function Clubbers.sky(segments): { keys: { [string]: number }, period: number }
	local keys, period = {}, 0
	for _, seg in segments do
		keys[seg.from] = period
		period += seg.seconds
	end
	return { keys = keys, period = period }
end

function Clubbers.skyTime(now: number, attrs, sky): number?
	local hold, start = attrs.HoldAt, attrs.CycleStart
	if type(hold) == "number" then
		return hold
	end
	if type(start) ~= "number" then
		return nil
	end
	return (now - start) % sky.period
end

function Clubbers.nightLeft(t: number?, sky, night): number?
	if t == nil then
		return nil
	end
	local from = assert(sky.keys[night.from], "Clubbers: no sky key " .. tostring(night.from))
	local to = assert(sky.keys[night.to], "Clubbers: no sky key " .. tostring(night.to))
	local into, length = (t - from) % sky.period, (to - from) % sky.period
	if into >= length then
		return nil
	end
	return length - into
end

function Clubbers.stay(usual: number, left: number?): number
	return if left then math.max(usual, left) else usual
end

return table.freeze(Clubbers)
