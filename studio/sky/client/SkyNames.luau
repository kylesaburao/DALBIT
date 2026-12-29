--!strict
-- The sky system's names (README section 15): every string the DalbitSky scripts use as a name for something the
-- system owns (its folder and modules, SkySync and its attributes, the staff requests, the instances it makes) or finds
-- by name in another system, so no sky script writes one as a literal. Pure Luau, no Roblox API: the server
-- (ServerScriptService.DalbitSky), the clients, other systems that read SkySync and the offline tests
-- (studio/sky/tests/skynames.luau) read one table.
--   SkyNames.Folder         -- DalbitSky: the folder in ReplicatedStorage and in ServerScriptService
--   SkyNames.Module.<m>     -- the sky's modules, by their names in that folder (RainLevel among them, and the staff
--                           -- panel's parts: PanelUi, PanelFrame, PanelRail, PanelControls, StaffLayout, a
--                           -- Panel<category> module per category, and PanelVersion and VersionText for the rail's
--                           -- build version)
--   SkyNames.Inst.<i>       -- instances the sky makes or finds by name: ReplicatedStorage.SkySync, its child
--                           -- Configurations Rain, Banner, Panel and Drones, Panel's TrackTitles, the GUIs the
--                           -- clients make, a cloud carrier, the drones' folder and a city screen's SurfaceGui;
--                           -- WeatherWorld (the weather's world heights and frame), a bolt's piece, StreetDrop and
--                           -- StreetSplash (read by nothing); BuildVersion, the StringValue Rojo syncs into the sky's
--                           -- ReplicatedStorage folder from the director's gitignored BuildVersion.txt (the STAFF
--                           -- header's build version);
--                           -- DalbitSkyMask, the sky mask's folder in ReplicatedStorage that the skymask build makes, its
--                           -- ModuleScript Header, the prefix Tiles of its tiles modules (Tiles<n>; SkyMaskLive),
--                           -- the prefix Glass of its wet-glass modules (Glass<n>; WetGlass) and the prefix Sums of
--                           -- its tile sums' modules (Sums<n>, which only the build reads back)
--   SkyNames.Attr.<a>       -- SkySync's attributes the server writes (Kit.Atmosphere.Attributes' keys and
--                           -- Kit.Atmosphere.EventNights' CountAttribute, DarkAttribute and LockAttribute) and the Rain
--                           -- Configuration's inS and outS (Kit.Atmosphere.Rain's); the drone show's DronesStart and
--                           -- DronesEnd, and its Drones Configuration's (DroneConfig.Attributes); and the weather's
--                           -- own (WeatherConfig.Attributes: Storm, FlashStrength, FlashAt, MistNight)
--   SkyNames.PanelAttr.<a>  -- the STAFF panel's own attributes on its SkyPanel ScreenGui: ForcePhone, the phone-mode
--                           -- override (PanelFrame)
--   SkyNames.Request.<r>    -- the staff requests on SkySync's RemoteEvent (Kit.Atmosphere.Staff.remote): the first
--                           -- argument a client fires (VenueCrowd and VenueEvent: a show venue's CROWD row,
--                           -- VenueCrowdRules; Dj: REMOVE DJ and REMOVE AND BAR, HallDj), and Fade, VisitAnswer and
--                           -- BannerAnswer, the ones the server fires back
--   SkyNames.BannerAnswer.<b> -- BannerAnswer's second argument: Taken (the banner is up) or Refused (its filter failed)
--   SkyNames.ListSeparator  -- what joins the entries of a list the sky publishes as one attribute (the Panel's)
--   SkyNames.Fade.<f>       -- the teleport fade's ways (Out, In), Fade's second argument
--   SkyNames.Kind.<k>       -- the rain carriers' kinds (Drop, Streak, Splash: RainPool's looks), also their parts'
--                           -- names; Portal is read by nothing
--   SkyNames.Command.<c>    -- each staff chat command (a key of Kit.Atmosphere.Staff.commands, of
--                           -- DroneConfig.Commands, LightsRow.Commands or HallDj.Commands) and the request it makes
--   SkyNames.Shape.<s>      -- the drone show's shapes (DroneConfig.Sequence, DroneShow)
--   SkyNames.Slot.<s>       -- what a city screen's slot shows (ScreenConfig.Rotation, ScreenContent): the time and
--                           -- the weather, the next event night, the drone show, an ad
--   SkyNames.CommandPrefix  -- what a TextChatCommand's name starts with: CommandPrefix .. its key
--   SkyNames.DaySound.<s>   -- a DayNight AudioFader's Kit.Atmosphere.DayNight.sound values: when it plays
--   SkyNames.Class.<c>      -- Roblox class names the scripts find children by (FindFirstChildOfClass), check with
--                           -- IsA or ask ReplicatedStorage.DalbitPlayer.HudText to make
--   SkyNames.Role.<r>       -- the HudText text roles the sky's screens use (Kit.Display's TextRoles)
--   SkyNames.Size.<s>   -- the HudText text sizes they use (Kit.Display's <size>TextSize)
--   SkyNames.Other.<o>      -- other systems' folders and modules the sky finds by name (the build data, the context,
--                           -- the house UI kit and the shared HudLayout and Scope, the player's HUD helpers and the
--                           -- shared HUD components the staff panel draws with (HudNames, HudChips, HudInputs,
--                           -- HudLines, HudPulse), and the EVENTS tab's words, the sound's playlists, the DJ decks'
--                           -- hooks (DalbitWork.DeckHooks), the celebrity visits, the club's folder with its LIGHTS names, client names, LIGHTS values and blasts'
--                           -- values, the clients' copies of the build's data and names, and the clients' Seoul
--                           -- plan SeoulShowPlan),
--                           -- until their owners export them
-- A script finds this module by its own name, written once in that script.
-- ModuleScript at ReplicatedStorage.DalbitSky.SkyNames. Mirror of studio/sky/client/SkyNames.luau in the project
-- folder.
local SkyNames = {}

SkyNames.Folder = "DalbitSky"

SkyNames.Module = table.freeze({
	SkyNames = "SkyNames",
	SkyRead = "SkyRead",
	SkyLit = "SkyLit",
	CityRoots = "CityRoots",
	RainLevel = "RainLevel",
	Interior = "Interior",
	NightCount = "NightCount",
	SkyClock = "SkyClock",
	SkyEvent = "SkyEvent",
	CrowdRow = "CrowdRow",
	VisitRow = "VisitRow",
	StaffRules = "StaffRules",
	SkyValues = "SkyValues",
	SkyCarriers = "SkyCarriers",
	SkyStaff = "SkyStaff",
	DroneConfig = "DroneConfig",
	DroneShow = "DroneShow",
	SkyDrones = "SkyDrones",
	ScreenConfig = "ScreenConfig",
	ScreenContent = "ScreenContent",
	SkyStorm = "SkyStorm",
	WeatherConfig = "WeatherConfig",
	StormPlan = "StormPlan",
	DawnMist = "DawnMist",
	Outdoors = "Outdoors",
	RainParts = "RainParts",
	BowlRoof = "BowlRoof",
	RainPool = "RainPool",
	SkyMaskGrid = "SkyMaskGrid",
	SkyMaskLive = "SkyMaskLive",
	WetGlass = "WetGlass",
	PanelUi = "PanelUi",
	PanelControls = "PanelControls",
	PanelRail = "PanelRail",
	PanelCrowds = "PanelCrowds",
	StaffLayout = "StaffLayout",
	SkyShowLights = "SkyShowLights",
	PanelFrame = "PanelFrame",
	PanelTime = "PanelTime",
	PanelRain = "PanelRain",
	PanelDrones = "PanelDrones",
	PanelLights = "PanelLights",
	LightsRow = "LightsRow",
	PanelLasers = "PanelLasers",
	PanelVenues = "PanelVenues",
	PanelMusic = "PanelMusic",
	PanelCrowd = "PanelCrowd",
	VenueCrowdRules = "VenueCrowdRules",
	VenueCrowdRow = "VenueCrowdRow",
	PanelVenueCrowd = "PanelVenueCrowd",
	SkyVenueCrowd = "SkyVenueCrowd",
	SkyVisit = "SkyVisit",
	PanelBanner = "PanelBanner",
	PanelVisit = "PanelVisit",
	PanelTeleport = "PanelTeleport",
	PanelVersion = "PanelVersion",
	VersionText = "VersionText",
})

SkyNames.Inst = table.freeze({
	SkySync = "SkySync",
	Rain = "Rain",
	Banner = "Banner",
	Panel = "Panel",
	TrackTitles = "TrackTitles",
	DalbitBanner = "DalbitBanner",
	SkyPanel = "SkyPanel",
	TeleportFade = "TeleportFade",
	Cloud = "Cloud",
	Drones = "Drones",
	CityScreen = "CityScreen",
	WeatherWorld = "WeatherWorld",
	Bolt = "Bolt",
	StreetDrop = "StreetDrop",
	StreetSplash = "StreetSplash",
	BuildVersion = "BuildVersion",
	DalbitSkyMask = "DalbitSkyMask",
	Header = "Header",
	Tiles = "Tiles",
	Glass = "Glass",
	Sums = "Sums",
})

SkyNames.Attr = table.freeze({
	CycleStart = "CycleStart",
	Cue = "Cue",
	HoldAt = "HoldAt",
	CueAt = "CueAt",
	CueFrom = "CueFrom",
	LowerTop = "LowerTop",
	MainEye = "MainEye",
	RainStart = "RainStart",
	RainEnd = "RainEnd",
	RainCue = "RainCue",
	BannerText = "BannerText",
	BannerAt = "BannerAt",
	Event = "Event",
	NightCount = "NightCount",
	NightDark = "NightDark",
	EventLocked = "EventLocked",
	DronesStart = "DronesStart",
	DronesEnd = "DronesEnd",
	Cool = "Cool",
	Warm = "Warm",
	Origin = "Origin",
	PlanX = "PlanX",
	PlanY = "PlanY",
	PlanZ = "PlanZ",
	Storm = "Storm",
	FlashStrength = "FlashStrength",
	FlashAt = "FlashAt",
	MistNight = "MistNight",
	inS = "inS",
	outS = "outS",
})

SkyNames.PanelAttr = table.freeze({
	ForcePhone = "ForcePhone",
})

SkyNames.Request = table.freeze({
	Cue = "Cue",
	RainCue = "RainCue",
	Teleport = "Teleport",
	Music = "Music",
	Crowd = "Crowd",
	VenueCrowd = "VenueCrowd",
	VenueEvent = "VenueEvent",
	Banner = "Banner",
	Event = "Event",
	Visit = "Visit",
	Drones = "Drones",
	Lights = "Lights",
	Lasers = "Lasers",
	Dj = "Dj",
	Fade = "Fade",
	VisitAnswer = "VisitAnswer",
	BannerAnswer = "BannerAnswer",
})

SkyNames.BannerAnswer = table.freeze({
	Taken = "Taken",
	Refused = "Refused",
})

SkyNames.ListSeparator = ","

SkyNames.Fade = table.freeze({
	Out = "Out",
	In = "In",
})

SkyNames.Kind = table.freeze({
	Drop = "Drop",
	Streak = "Streak",
	Splash = "Splash",
	Portal = "Portal",
})

SkyNames.Command = table.freeze({
	sky = SkyNames.Request.Cue,
	rain = SkyNames.Request.RainCue,
	tp = SkyNames.Request.Teleport,
	music = SkyNames.Request.Music,
	crowd = SkyNames.Request.Crowd,
	banner = SkyNames.Request.Banner,
	event = SkyNames.Request.Event,
	visit = SkyNames.Request.Visit,
	drones = SkyNames.Request.Drones,
	lights = SkyNames.Request.Lights,
	dj = SkyNames.Request.Dj,
})

SkyNames.Shape = table.freeze({
	Stars = "Stars",
	Moon = "Moon",
	Wordmark = "Wordmark",
	Grill = "Grill",
	Heart = "Heart",
})

SkyNames.Slot = table.freeze({
	Clock = "Clock",
	Event = "Event",
	Drones = "Drones",
	Ad = "Ad",
})

SkyNames.CommandPrefix = "Dalbit_"

SkyNames.DaySound = table.freeze({
	day = "day",
	night = "night",
})

SkyNames.Class = table.freeze({
	Humanoid = "Humanoid",
	Clouds = "Clouds",
	TextLabel = "TextLabel",
	TextButton = "TextButton",
	TextBox = "TextBox",
	StringValue = "StringValue",
	ModuleScript = "ModuleScript",
})

SkyNames.Role = table.freeze({
	Primary = "Primary",
	Secondary = "Secondary",
	Disabled = "Disabled",
})

SkyNames.Size = table.freeze({
	Label = "Label",
	Chip = "Chip",
	Message = "Message",
})

SkyNames.Other = table.freeze({
	DalbitBuild = "DalbitBuild",
	Kit = "Kit",
	FloorLanding = "FloorLanding",
	Plan = "Plan",
	DalbitContext = "DalbitContext",
	ContextPlan = "ContextPlan",
	Context = "Context",
	DalbitDisplay = "DalbitDisplay",
	DalbitPlayer = "DalbitPlayer",
	HudText = "HudText",
	EdgeSlot = "EdgeSlot",
	PlayerGui = "PlayerGui",
	DalbitSound = "DalbitSound",
	SoundNames = "SoundNames",
	Playlists = "Playlists",
	DalbitWork = "DalbitWork",
	DeckHooks = "DeckHooks",
	DalbitCeleb = "DalbitCeleb",
	Celeb = "Celeb",
	DalbitLifts = "DalbitLifts",
	LiftBanks = "LiftBanks",
	SeoulBanks = "SeoulBanks",
	DalbitShared = "DalbitShared",
	HudLayout = "HudLayout",
	Scope = "Scope",
	BuildNames = "BuildNames",
	EventsRules = "EventsRules",
	DalbitClub = "DalbitClub",
	ClubLightsNames = "ClubLightsNames",
	ClubClientNames = "ClubClientNames",
	ClubLightsConfig = "ClubLightsConfig",
	ClubBlastsConfig = "ClubBlastsConfig",
	HudNames = "HudNames",
	HudChips = "HudChips",
	HudPulse = "HudPulse",
	HudInputs = "HudInputs",
	HudLines = "HudLines",
	EdgeDisc = "EdgeDisc",
	HudIcons = "HudIcons",
	EdgeBox = "EdgeBox",
	HudViewport = "HudViewport",
	SeoulShowPlan = "SeoulShowPlan",
})

return table.freeze(SkyNames)
