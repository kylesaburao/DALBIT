-- The Sky Garden's sound (phase 5o; docs/detail-notes/5o-atmos/design.md): Kit.Sound.Outdoor's garden zones placed
-- from SkyGardenPlan. SkyGarden.build calls SkyGardenSound.build(garden) last, when this module is present.
--   Wind    along the west observation deck (SG.DECK), at ear height over its boards
--   Water   along the reflecting pool (SG.POOL) and at the stepping stones' middle (SG.STONES)
--   Garden  over the gardens east of the deck (SG.GUARD less the deck): birds by day, insects at night
-- Points sit `far` apart (Kit.Audio.spread), SOUND_Z above their floor. Per zone a Model Sound_<zone> (Atomic, so
-- each player streams in with the emitters it feeds) holds a hidden carrier per point and one player per sound wired
-- to every emitter of the zone, as Systems.Sound does (Kit.Audio). The garden's birds and insects run through their
-- own faders, tagged for ReplicatedStorage.DalbitSky.DayNight with the day or night they play in and the seconds
-- they ease over (Kit.Atmosphere.DayNight's sound and fade); each client sets them by the hour.
-- Mirror of studio/context/SkyGardenSound.luau in the project folder (ServerStorage.DalbitContext.SkyGardenSound).
local CollectionService = game:GetService("CollectionService")
local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit)
local SG = require(script.Parent.SkyGardenPlan)

local O = Kit.Sound.Outdoor
local DN = Kit.Atmosphere.DayNight
local D = Kit.Detail

local SkyGardenSound = {}
SkyGardenSound.ZONES = { "Wind", "Water", "Garden" } -- built in this order

-- Each zone's plan points {x, y, z}.
function SkyGardenSound.points()
	local ear = SG.Z + D.SOUND_Z
	local deck, pool, guard = SG.DECK.rect, SG.POOL.rect, SG.GUARD.rect
	local water = Kit.Audio.spread(pool, O.Water.far, ear)
	local sx, sy = 0, 0
	for _, s in SG.STONES do
		sx += s.c[1]
		sy += s.c[2]
	end
	table.insert(water, { sx / #SG.STONES, sy / #SG.STONES, ear })
	return {
		Wind = Kit.Audio.spread(deck, O.Wind.far, ear + SG.DECK.rise),
		Water = water,
		Garden = Kit.Audio.spread({ deck[3], guard[2], guard[3], guard[4] }, O.Garden.far, ear),
	}
end

-- The zones into garden (the SkyGarden model). Returns the models built, by zone.
function SkyGardenSound.build(garden)
	local points = SkyGardenSound.points()
	local built = {}
	for _, name in SkyGardenSound.ZONES do
		local zone = O[name]
		local m, flush = Kit.chunk("Sound_" .. name)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local emitters = {}
		for i, p in points[name] do
			local _, e = Kit.Audio.carrier(m, name .. "_" .. i, p, p[3], zone)
			table.insert(emitters, e)
		end
		for _, key in zone.sounds do
			local _, out = Kit.Audio.chain(m, key, zone)
			if key == zone.day or key == zone.night then
				out:SetAttribute(DN.sound, if key == zone.day then "day" else "night")
				out:SetAttribute(DN.fade, zone.fade)
				CollectionService:AddTag(out, DN.tag)
			end
			for _, e in emitters do
				Kit.Audio.wire(m, out, e)
			end
		end
		built[name] = flush(garden)
	end
	return built
end

return SkyGardenSound
