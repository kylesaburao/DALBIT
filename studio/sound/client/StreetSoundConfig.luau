--!strict
-- The street soundscape's values (brief 34 item 3; docs/detail-notes/b3-features-design.md section 2 item 3; README
-- sections 14 and 23). Pure data, no Roblox API: the server (StreetAmbience), the district's StreetSound client script
-- and the offline tests (studio/sound/tests/streetsound.luau) read it.
--   Assets   the new Roblox library sounds: each one's id, its library name and why it is here. A zone's sound names
--            one of these or a Kit.Sound.Assets key, whose id is read from Kit.
--   Zones    per street zone (StreetSoundNames.Zone): its sounds (an asset key and its player volume, an optional
--            lowpass cut-off in Hz), the emitters' roll-off (near, far; far is also the spacing of its points, as the
--            district's own beds space theirs, so neighbouring reaches overlap) and, for a one-shot zone, `every`:
--            the least and most seconds between plays. None of these assets is in Kit.Settings.Groups, so the
--            AMBIENCE slider covers them all.
--   Order    the zones in the order StreetAmbience builds them.
--   Crossing the crossings' chime when a walk starts (the StreetSound client script plays it in place of the walk's
--            first tick); the flash's countdown is the existing beep, once per lamp change.
-- ModuleScript at ReplicatedStorage.DalbitSound.StreetSoundConfig. Mirror of studio/sound/client/StreetSoundConfig.luau
-- in the project folder.
local Names = require("./StreetSoundNames")

local Z = Names.Zone
local A = Names.Asset

export type Asset = { id: number, name: string, why: string }
export type Sound = { key: string, volume: number, lowpass: number? }
export type Zone = { sounds: { Sound }, near: number, far: number, oneShot: boolean?, every: { number }? }

local StreetSoundConfig = {}

StreetSoundConfig.Assets = table.freeze({
	[A.MarketChatter] = table.freeze({
		id = 9120112234,
		name = "Tokyo Fish Market 1 (PSE)",
		why = "the sunken market's crowd: a busy food market's calls and chatter, under the street's own walla",
	}),
	[A.Siren] = table.freeze({
		id = 9112871933,
		name = "Siren Composite 2 (PSE)",
		why = "a far siren now and then over the street, low-passed to read as blocks away",
	}),
	[A.CrossingChime] = table.freeze({
		id = 9114132512,
		name = "Door Chime 10 (PSE)",
		why = "a crossing's chime as its walk turns green",
	}),
	[A.StallSizzle] = table.freeze({
		id = 9114542867,
		name = "Fry Or Sizzle 1 (PSE)",
		why = "the stalls' pans: its own id, not the grill tables' loops in Kit.Settings.Groups.Effects, so AMBIENCE covers it",
	}),
} :: { [string]: Asset })

StreetSoundConfig.Zones = table.freeze({
	-- across the sunken market's floor: the stall street's crowd
	[Z.Market] = table.freeze({
		sounds = { table.freeze({ key = A.MarketChatter, volume = 0.25 }) },
		near = 8,
		far = 40,
	}),
	-- at each stall: the pans
	[Z.Stalls] = table.freeze({
		sounds = { table.freeze({ key = A.StallSizzle, volume = 0.2 }) },
		near = 3,
		far = 18,
	}),
	-- over the moon pool: its still water's spill (a Kit.Sound.Assets key)
	[Z.Pool] = table.freeze({
		sounds = { table.freeze({ key = "GardenWater", volume = 0.2 }) },
		near = 6,
		far = 40,
	}),
	-- along every street: soft electric hums and the wind between the towers (Kit.Sound.Assets keys)
	[Z.Street] = table.freeze({
		sounds = {
			table.freeze({ key = "TaxiHum", volume = 0.12 }),
			table.freeze({ key = "Gusts", volume = 0.15 }),
		},
		near = 20,
		far = 120,
	}),
	-- a far siren: one emitter set at a time, at random, now and then
	[Z.Siren] = table.freeze({
		sounds = { table.freeze({ key = A.Siren, volume = 0.15, lowpass = 900 }) },
		near = 100,
		far = 600,
		oneShot = true,
		every = table.freeze({ 90, 240 }),
	}),
} :: { [string]: Zone })

StreetSoundConfig.Order = table.freeze({ Z.Market, Z.Stalls, Z.Pool, Z.Street, Z.Siren })

StreetSoundConfig.Crossing = table.freeze({
	chime = table.freeze({ key = A.CrossingChime, volume = 0.4 }) :: Sound,
})

return table.freeze(StreetSoundConfig)
