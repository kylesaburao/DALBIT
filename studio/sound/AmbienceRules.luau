--!strict
-- The ambience's pure rules (phase 5d, README section 14; Kit.Sound.Rain and Kit.Sound.Zones): the rain's level and
-- the portal's wind on it (DECISIONS 5d-15), and the one-shots' zones, waits and picks (DECISIONS 5d-17). Pure Luau, no
-- Roblox API: Ambience (the server's ambience owner) passes Kit.Sound's values and its random draws in, and the offline
-- tests (studio/sound/tests/ambiencerules.luau) drive it. The rain faders sit at the rain level itself; the walla's
-- level and volume are WallaRules'.
--   AmbienceRules.rainLevel(level)          -- the rain level while SkySync is there (level, a number) or not (nil): 0
--   AmbienceRules.wind(dry, level, lift)    -- the wind fader's volume at a rain level: its built (dry) volume, up by
--                                           -- level * lift (Kit.Sound.Rain.windLift)
--   AmbienceRules.isOneShot(zone)           -- true when a Kit.Sound.Zones entry is a one-shot zone with an `every`
--   AmbienceRules.oneShotWait(every, draw)  -- the seconds before the next play: every[1]..every[2], at a draw in 0..1
--   AmbienceRules.oneShotPick(sounds, draw) -- the sound key a draw in 0..1 picks from sounds, each equally likely
-- Types: Zone (the fields of a Kit.Sound.Zones entry these rules read).
-- ModuleScript at ServerScriptService.DalbitSound.AmbienceRules. Mirror of studio/sound/AmbienceRules.luau in the
-- project folder.

local AmbienceRules = {}

-- the fields of a Kit.Sound.Zones entry the one-shots read
export type Zone = { oneShot: boolean?, every: { number }?, sounds: { string } }

function AmbienceRules.rainLevel(level: number?): number
	return if level ~= nil then level else 0
end

function AmbienceRules.wind(dry: number, level: number, lift: number): number
	return dry + level * lift
end

function AmbienceRules.isOneShot(zone: Zone): boolean
	return zone.oneShot == true and zone.every ~= nil
end

function AmbienceRules.oneShotWait(every: { number }, draw: number): number
	return every[1] + draw * (every[2] - every[1])
end

function AmbienceRules.oneShotPick(sounds: { string }, draw: number): string
	return sounds[math.clamp(math.floor(draw * #sounds) + 1, 1, #sounds)]
end

return table.freeze(AmbienceRules)
