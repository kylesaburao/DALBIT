--!strict
-- The weather sounds' values (brief 34 items 4 to 6; README section 14): the thunder after each lightning flash, the
-- drone show's swarm hum, the busker's guitar and the wet footsteps in rain. Roblox audio-library assets only (no
-- uploads), each with its library name and why it is used. Pure data, no Roblox API: the clients and the offline
-- tests (studio/sound/tests/weathersound.luau) read it. Place keys are ProfileAreas' area names (WeatherSoundNames
-- .Area); a point in no area is `outside` (the open air round the tower).
-- ModuleScript at ReplicatedStorage.DalbitSound.WeatherSoundConfig. Mirror of
-- studio/sound/client/WeatherSoundConfig.luau in the project folder.
local N = require("./WeatherSoundNames")

local AREA, REACH = N.Area, N.Reach

-- a place's thunder: the share of the thunder's volume it hears and the low-pass cut-off (Hz) it hears it through,
-- nil for none
export type Reach = { volume: number, cutoff: number? }

-- an emitter's roll-off: full volume within `near` studs, nothing past `far`
export type Roll = { near: number, far: number }

export type Thunder = {
	near: number, -- asset id: a close roll, for a strong flash heard in the open
	far: number, -- asset id: a far, muffled roll, for a weak flash or a place that muffles it
	fallback: number, -- asset id played in place of either one that hasn't loaded after loadTimeout
	loadTimeout: number, -- seconds an asset has to load before the fallback takes its place
	volume: number, -- the thunder's volume at strength 1 in the open
	nearStrength: number, -- the flash strength from which the close roll plays (in a Full place)
	delayNear: number, -- seconds from a flash of strength 1 to its thunder: the storm overhead
	delayFar: number, -- seconds from a flash of strength 0: the storm farther off
	late: number, -- seconds past its time a thunder may still start (a late join or a hitch plays none)
	reach: { [string]: Reach }, -- by WeatherSoundNames.Reach
	places: { [string]: string }, -- each area's reach
	roofed: string, -- the loudest reach under cover, whatever the area (WeatherPlace.roofedAt)
	outside: string, -- the reach outside every area
}

export type Drones = {
	asset: number,
	volume: number,
	fade: number, -- seconds the hum takes to swell in at the show's start and die away at its end
	roll: Roll,
}

export type Busker = {
	asset: number,
	volume: number,
	roll: Roll,
}

export type Wet = {
	volume: number, -- the wet group: a multiple of the engine footstep's volume, as SoundSync.Footsteps' groups
	speed: number, -- and of its speed
	places: { [string]: boolean }, -- the areas whose floors are outdoor
	outside: boolean, -- whether a floor outside every area is outdoor
	roof: number, -- studs a ray reaches up from a character's root for a roof over it (a roofed floor stays dry; a roof
	-- far above it, as the stadium's, is the sky mask's instead: WeatherPlace.roofedAt)
	roofEvery: number, -- seconds between one character's roof checks
	layer: { asset: number, volume: number, roll: Roll }, -- the splash bed that plays under a wet step
	reach: number, -- studs from the listener within which a character's splash bed plays at all
}

export type Config = {
	AssetPrefix: string,
	PublishWait: number,
	Thunder: Thunder,
	Drones: Drones,
	Busker: Busker,
	Wet: Wet,
}

local Config: Config = {
	-- an asset id's content form
	AssetPrefix = "rbxassetid://",
	-- seconds a client waits for the server's Weather values before it warns (it then keeps waiting)
	PublishWait = 10,

	-- Thunder (b5 note item 9, "Club stays sealed"): after each flash, full in the main floor's open areas (the wind
	-- portal, the terrace), the Sky Garden, the street and the stadium's open air; muffled inside the main floor and
	-- anywhere else under cover (the stadium's roof, an awning); faint on the lower floor; not heard in the club
	Thunder = {
		near = 72113341430811, -- WX_Thunder_Rolling_01: a long close roll
		far = 138412364654043, -- WX_Thunder_Muffled_02: thunder through walls, for a far or muffled roll
		fallback = 9113169432, -- the brief's Pro Sound Effects library thunder, in case either take fails to load
		loadTimeout = 10,
		volume = 1,
		nearStrength = 0.5,
		delayNear = 1,
		delayFar = 2,
		late = 0.5,
		reach = {
			[REACH.Full] = { volume = 1 },
			[REACH.Muffled] = { volume = 0.5, cutoff = 800 },
			[REACH.Faint] = { volume = 0.2, cutoff = 400 },
			[REACH.None] = { volume = 0 },
		},
		places = {
			[AREA.Terrace] = REACH.Full,
			[AREA.SkyGarden] = REACH.Full,
			[AREA.Stadium] = REACH.Full,
			[AREA.Street] = REACH.Full,
			[AREA.HwaMain] = REACH.Muffled,
			[AREA.HwaLower] = REACH.Faint,
			[AREA.Umbra] = REACH.Faint,
			[AREA.Eclipse] = REACH.None,
		},
		outside = REACH.Full,
		roofed = REACH.Muffled,
	},

	-- The drone show's swarm hum (b5 note item 4): soft, at the portal's two open ends and on the Sky Garden's south and
	-- north guard lines, the sides the two shows are seen from
	Drones = {
		asset = 9119390903, -- Space Pod Exterior Constant Buzz 3: an even electric buzz, a swarm of small rotors
		volume = 0.4,
		fade = 4,
		roll = { near = 30, far = 140 },
	},

	-- The busker's guitar (b5 note item 14): heard within about 40 studs
	Busker = {
		asset = 1842181512, -- Lakeside Reflection: the brief's library guitar track for the busker
		volume = 0.6,
		roll = { near = 10, far = 40 },
	},

	-- Wet footsteps (b5 note item 11): while it rains, steps on outdoor floors (the portal, the Sky Garden, the street, the stadium's site)
	-- are a little softer and slower, over a quiet splash bed. The roof ray stops below the portal's soffit and the
	-- garden's ceiling, so a cabana or a street awning keeps its floor dry; the stadium's bowl under its roof is dry too
	Wet = {
		volume = 0.9,
		speed = 0.85,
		places = {
			[AREA.Terrace] = true,
			[AREA.SkyGarden] = true,
			[AREA.Stadium] = true,
			[AREA.Street] = true,
		},
		outside = true,
		roof = 30,
		roofEvery = 0.5,
		layer = {
			asset = 9112857612, -- the library's rain splat bed: drops on a wet hard floor
			volume = 0.12,
			roll = { near = 5, far = 40 },
		},
		reach = 60,
	},
}

-- frozen all the way down: nothing reads a value another script changed
local function freeze(t: { [any]: any })
	for _, v in t do
		if type(v) == "table" and not table.isfrozen(v) then
			freeze(v)
		end
	end
	table.freeze(t)
end
freeze(Config)

return Config
