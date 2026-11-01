--!strict
-- The sky system's names (README section 15): every string the DalbitSky scripts use as a name for something the
-- system owns (its folder and modules, SkySync and its attributes, the staff requests, the instances it makes) or finds
-- by name in another system, so no sky script writes one as a literal. Pure Luau, no Roblox API: the server
-- (ServerScriptService.DalbitSky), the clients, other systems that read SkySync and the offline tests
-- (studio/sky/tests/skynames.luau) read one table.
--   SkyNames.Folder         -- DalbitSky: the folder in ReplicatedStorage and in ServerScriptService
--   SkyNames.Module.<m>     -- the sky's modules, by their names in that folder (RainLevel among them)
--   SkyNames.Inst.<i>       -- instances the sky makes or finds by name: ReplicatedStorage.SkySync, its child
--                           -- Configurations Rain, Banner, Panel and Drones, Panel's TrackTitles, the GUIs the
--                           -- clients make, a cloud carrier and the drones' folder
--   SkyNames.Attr.<a>       -- SkySync's attributes the server writes (Kit.Atmosphere.Attributes' keys and
--                           -- Kit.Atmosphere.EventNights' CountAttribute, DarkAttribute and LockAttribute) and the Rain
--                           -- Configuration's inS and outS (Kit.Atmosphere.Rain's); the drone show's DronesStart and
--                           -- DronesEnd, and its Drones Configuration's (DroneConfig.Attributes)
--   SkyNames.Request.<r>    -- the staff requests on SkySync's RemoteEvent (Kit.Atmosphere.Staff.remote): the first
--                           -- argument a client fires, and Fade and VisitAnswer, the ones the server fires back
--   SkyNames.Fade.<f>       -- the teleport fade's ways (Out, In), Fade's second argument
--   SkyNames.Kind.<k>       -- the rain carriers' kinds (Drop, Streak, Portal), also their parts' names
--   SkyNames.Command.<c>    -- each staff chat command (a key of Kit.Atmosphere.Staff.commands, or of
--                           -- DroneConfig.Commands) and the request it makes
--   SkyNames.Shape.<s>      -- the drone show's shapes (DroneConfig.Sequence, DroneShow)
--   SkyNames.CommandPrefix  -- what a TextChatCommand's name starts with: CommandPrefix .. its key
--   SkyNames.DaySound.<s>   -- a DayNight AudioFader's Kit.Atmosphere.DayNight.sound values: when it plays
--   SkyNames.Class.<c>      -- Roblox class names the scripts find children by (FindFirstChildOfClass) or ask
--                           -- ReplicatedStorage.DalbitPlayer.HudText to make
--   SkyNames.Role.<r>       -- the HudText text roles the sky's screens use (Kit.Display's TextRoles)
--   SkyNames.Size.<s>   -- the HudText text sizes they use (Kit.Display's <size>TextSize)
--   SkyNames.Other.<o>      -- other systems' folders and modules the sky finds by name (the build data, the context,
--                           -- the house UI kit, the player's HUD helpers, the sound's playlists and the celebrity
--                           -- visits), until their owners export them
-- A script finds this module by its own name, written once in that script.
-- ModuleScript at ReplicatedStorage.DalbitSky.SkyNames. Mirror of studio/sky/client/SkyNames.luau in the project
-- folder.
local SkyNames = {}

SkyNames.Folder = "DalbitSky"

SkyNames.Module = table.freeze({
	SkyNames = "SkyNames",
	SkyRead = "SkyRead",
	SkyLit = "SkyLit",
	RainLevel = "RainLevel",
	Interior = "Interior",
	NightCount = "NightCount",
	CrowdRow = "CrowdRow",
	VisitRow = "VisitRow",
	StaffRules = "StaffRules",
	SkyValues = "SkyValues",
	SkyCarriers = "SkyCarriers",
	SkyStaff = "SkyStaff",
	DroneConfig = "DroneConfig",
	DroneShow = "DroneShow",
	SkyDrones = "SkyDrones",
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
	inS = "inS",
	outS = "outS",
})

SkyNames.Request = table.freeze({
	Cue = "Cue",
	RainCue = "RainCue",
	Teleport = "Teleport",
	Music = "Music",
	Crowd = "Crowd",
	Banner = "Banner",
	Event = "Event",
	Visit = "Visit",
	Drones = "Drones",
	Fade = "Fade",
	VisitAnswer = "VisitAnswer",
})

SkyNames.Fade = table.freeze({
	Out = "Out",
	In = "In",
})

SkyNames.Kind = table.freeze({
	Drop = "Drop",
	Streak = "Streak",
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
})

SkyNames.Shape = table.freeze({
	Stars = "Stars",
	Moon = "Moon",
	Wordmark = "Wordmark",
	Grill = "Grill",
	Heart = "Heart",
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
	DalbitCeleb = "DalbitCeleb",
	Celeb = "Celeb",
})

return table.freeze(SkyNames)
