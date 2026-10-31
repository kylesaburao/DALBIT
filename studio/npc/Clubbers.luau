-- The experienced clubbers' rules (brief 18 item 25): who is a clubber, which looks the club's clubber dancers and the
-- house's clubber guests wear, where in the pit a clubber dances, how long one stays, and when the street's clubbers
-- walk. Pure Luau: no Roblox API; values come from cfg (Kit.ClubLife's
-- Clubber keys, or Kit.Npc's copies of them), and the night is the sky's own rule (NightCount, passed in), so the
-- offline tests drive it. ClubLife, Life, Population and Streets use it.
--
--   Clubbers.isClubber(k, share)       -- whether slot k (1, 2, ...) of a run is a clubber's: an even spread, so the
--       first n slots hold Clubbers.count(n, share) clubbers for every n
--   Clubbers.count(n, share)           -- math.round(n * share)
--   Clubbers.clubLeg(itinerary, venues) -- the index of the itinerary's first club venue (venues[name].club), or nil
--   Clubbers.prefer(free, near)        -- the indices of free (a list) that are in near (a set), in free's order; free
--       itself when none is
--   Clubbers.umbraClubber(itinerary, roll, umbra) -- whether a guest of a party on itinerary wears a clubber look:
--       the itinerary starts at umbra.venue (clubbers skip dinner: a party that dines at HWA first never wears one)
--       and roll (0..1) falls under umbra.chance
--   Clubbers.partition(looks, k) -- the clubbers' looks split in two with no look in both: dancers, k of them for
--       ClubLife's clubber dancers (HouseRules.roster with no rng: each gender keeps its share of k, largest
--       remainders, the first of each gender in the pool's order), and guests, the rest in the pool's order, for
--       Life's clubber guests and UMBRA's few; so a dancer and a guest in the club never wear the same look
--   Clubbers.untilDawn(at, period, dark, dawn) -- the seconds left of the night with the sky at `at` (NightCount's
--       place in the cycle, period, dark and dawn): to dawn while dark, round the cycle; nil by day
--   Clubbers.nightLeft(nightCount, attrs, now, atmosphere) -- the seconds left of the night at server time now: the
--       night is NightCount's (ReplicatedStorage.DalbitSky.NightCount, passed in: cycle, at, dark over
--       Kit.Atmosphere), the sky's place from SkySync's attributes (attrs.CycleStart, attrs.HoldAt); nil by day, with
--       no NightCount, or with no CycleStart (no sky running), so a missing sky reads as never night
--   Clubbers.stay(usual, left)         -- a clubber's stay: through the night (at least left, the seconds left of
--       it) and never shorter than the usual stay; the usual stay by day (left nil)
-- Mirror of studio/npc/Clubbers.luau in the project folder.
local Clubbers = {}

-- the roster split: by instance in the place, by path in the offline tests
local HouseRules = require(if script then script.Parent.HouseRules else "./HouseRules")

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
	return itinerary[1] == umbra.venue and roll < umbra.chance
end

local function gender(look)
	return look.gender
end

function Clubbers.partition(looks: { any }, k: number): ({ any }, { any })
	local dancers = HouseRules.roster(looks, math.min(k, #looks), gender, nil)
	local taken = {}
	for _, look in dancers do
		taken[look] = true
	end
	local guests = {}
	for _, look in looks do
		if not taken[look] then
			table.insert(guests, look)
		end
	end
	return dancers, guests
end

function Clubbers.untilDawn(at: number, period: number, dark: boolean, dawn: number): number?
	if not dark then
		return nil
	end
	return (dawn - at) % period
end

function Clubbers.nightLeft(nightCount, attrs, now: number, atmosphere): number?
	local start, hold = attrs.CycleStart, attrs.HoldAt
	if nightCount == nil or type(start) ~= "number" then
		return nil
	end
	local period, dusk, dawn = nightCount.cycle(atmosphere)
	local at = nightCount.at(if type(hold) == "number" then hold else nil, start, now, period)
	return Clubbers.untilDawn(at, period, nightCount.dark(at, period, dusk, dawn), dawn)
end

function Clubbers.stay(usual: number, left: number?): number
	return if left then math.max(usual, left) else usual
end

return table.freeze(Clubbers)
