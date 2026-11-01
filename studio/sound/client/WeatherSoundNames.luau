--!strict
-- The weather sounds' names (brief 34 items 4 to 6; README section 14): every string the weather sound scripts use as a
-- name, so none writes one as a literal. Pure Luau, no Roblox API: the server publisher (ServerScriptService.DalbitSound
-- .WeatherSound), the clients (WeatherSound, Footsteps) and the offline tests (studio/sound/tests/weathersound.luau)
-- read one table.
--   Module.<m>  this system's modules the server reaches by name in ReplicatedStorage.DalbitSound
--   Inst.<i>    instances this system makes: SoundSync's Weather Configuration (Areas, one Configuration per area;
--               Hum, one Configuration per hum point), the client's local folder, players, filter, fader and output
--   Attr.<a>    attributes this system publishes: an area's Order, Min and Max, a hum point's At
--   Hum.<h>     the drone hum's points (the portal's two open ends, the Sky Garden's south and north guard lines)
--   Reach.<r>   how far the thunder reaches a place: Full, Muffled, Faint or None
--   Wet         the wet footstep group's key, beside SoundSync.Footsteps' groups
-- Names other systems own, held here until their owners publish them (each switch is one line):
--   Sky.<s>     the sky's (ServerScriptService.DalbitSky, b5): its client folder, SkySync, the RainLevel module and
--               b5's storm and drone attributes on SkySync. studio/sky/client/SkyNames.luau will own them.
--   Busker.<b>  b5's busker (studio/streets): the tag on the busker's root part and its boolean Playing attribute.
--   Profile.<p> the profile system's client folder and its ProfileAreas module (the place helper reused here).
--   Area.<a>    ProfileAreas' area names (the boxes it builds; Kit.Profile.VisitAreas lists them).
--   ContextPlan the context plan module in ServerStorage.DalbitContext (PlaceNames names the folder, not the module).
--   Shared.<s>  the shared folder in ReplicatedStorage and PlaceNames in it: PlaceNames' own names, needed to reach it.
-- ModuleScript at ReplicatedStorage.DalbitSound.WeatherSoundNames. Mirror of
-- studio/sound/client/WeatherSoundNames.luau in the project folder.
local WeatherSoundNames = {}

WeatherSoundNames.Module = table.freeze({
	Names = "WeatherSoundNames",
})

WeatherSoundNames.Inst = table.freeze({
	Weather = "Weather",
	Areas = "Areas",
	Hum = "Hum",
	ClientFolder = "WeatherSound",
	ThunderNear = "ThunderNear",
	ThunderFar = "ThunderFar",
	ThunderFilter = "ThunderFilter",
	ThunderOut = "ThunderOut",
	DroneHum = "DroneHum",
	DroneFader = "DroneFader",
	BuskerGuitar = "BuskerGuitar",
	WetStep = "WetStep",
})

WeatherSoundNames.Attr = table.freeze({
	Order = "Order",
	Min = "Min",
	Max = "Max",
	At = "At",
})

WeatherSoundNames.Hum = table.freeze({
	PortalSouth = "PortalSouth",
	PortalNorth = "PortalNorth",
	GardenSouth = "GardenSouth",
	GardenNorth = "GardenNorth",
})

WeatherSoundNames.Reach = table.freeze({
	Full = "Full",
	Muffled = "Muffled",
	Faint = "Faint",
	None = "None",
})

WeatherSoundNames.Wet = "Wet"

-- the sky's names (SkyNames will own them)
WeatherSoundNames.Sky = table.freeze({
	Folder = "DalbitSky",
	Sync = "SkySync",
	RainLevel = "RainLevel",
	FlashAt = "FlashAt", -- number: the server time of the latest lightning flash
	FlashStrength = "FlashStrength", -- number 0..1: that flash's strength
	DronesStart = "DronesStart", -- number: the server time a drone show starts
	DronesEnd = "DronesEnd", -- number: the server time it ends
})

-- b5's busker (studio/streets owns them)
WeatherSoundNames.Busker = table.freeze({
	Tag = "DalbitBusker",
	Playing = "Playing",
})

-- the profile system's (ReplicatedStorage.DalbitProfile)
WeatherSoundNames.Profile = table.freeze({
	Folder = "DalbitProfile",
	Areas = "ProfileAreas",
})

-- ProfileAreas' areas, as its boxes name them
WeatherSoundNames.Area = table.freeze({
	Eclipse = "Eclipse",
	Umbra = "Umbra",
	Terrace = "Terrace",
	HwaMain = "HwaMain",
	HwaLower = "HwaLower",
	SkyGarden = "SkyGarden",
	Street = "Street",
})

WeatherSoundNames.ContextPlan = "ContextPlan"

WeatherSoundNames.Shared = table.freeze({
	Folder = "DalbitShared",
	PlaceNames = "PlaceNames",
})

return table.freeze(WeatherSoundNames)
