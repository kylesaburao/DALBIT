--!strict
-- The street walkers in rain (brief 34; design note item 12): while it rains at the street (the rain level up top,
-- RainLevel's, at or over StreetLifeConfig.Rain.WetFrom) about two thirds of the walkers open an umbrella and walk with
-- it; the rest walk faster with a hand over the head. Pure Luau, so the offline tests (studio/streets/tests/
-- streetlife.luau) drive it; the Streets script (through StreetUmbrellas) applies it to the bodies.
--
--   StreetRain.carries(k, share)          -- whether the k-th walker carries an umbrella: an even spread by index, share
--                                         -- of every run of walkers (Clubbers.isClubber's shape), the same every time
--   StreetRain.wet(level, from)           -- whether it rains at the street: the level (0 to 1) at or over from
--   StreetRain.pace(base, wet, carries, hurry) -- a walker's walking speed: base, or base times hurry for a walker with
--                                         -- no umbrella in rain
--   StreetRain.missing(anims)             -- the names of the animation slots still 0 (not uploaded), sorted
-- Mirror of studio/streets/StreetRain.luau in the project folder.
local StreetRain = {}

function StreetRain.carries(k: number, share: number): boolean
	return math.round(k * share) > math.round((k - 1) * share)
end

function StreetRain.wet(level: number, from: number): boolean
	return level >= from
end

function StreetRain.pace(base: number, wet: boolean, carries: boolean, hurry: number): number
	if wet and not carries then
		return base * hurry
	end
	return base
end

function StreetRain.missing(anims: { [string]: number }): { string }
	local out = {}
	for name, id in anims do
		if id == 0 then
			table.insert(out, name)
		end
	end
	table.sort(out)
	return out
end

return table.freeze(StreetRain)
