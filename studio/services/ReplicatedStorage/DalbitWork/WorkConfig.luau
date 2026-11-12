--!strict
-- WorkConfig: every value of player shifts (6c-design.md decisions 1-15), each with its reason: the WORK panel's
-- chips and groups, the time clocks, the idle clock-out, the hold and cover timers, the uniforms, each role's jobs on
-- the NPC job queue (the cook's methods, the pass, the bar's back bar and recipes), the hall DJ's DECKS and the HUDs'
-- contract. These values are DalbitWork's own, not Kit's. ModuleScript at ReplicatedStorage.DalbitWork.WorkConfig.
-- Owners: WorkRules, JobRules and DeckRules (pure, ReplicatedStorage.DalbitWork) read it; the server's Work, Jobs,
-- Uniform and Decks and the HUDs follow. Requires FrontConfig, WorkNames and DalbitLine.LineRules (a held cook step's
-- hold, Cook.Holds, is LineRules.holdCap: the seconds the prompt completes on its own), so offline tests drive it.
--
--   WorkConfig.build(kit, plan) -> Config   the frozen config. kit is the Kit values it derives from (the real Kit at
--       runtime, the offline test's Kit) and plan the Plan values (KitView and PlanView below); nothing else is read,
--       so a value Kit or Plan owns is never copied here.
-- Types: Config and its parts, KitView, PlanView.
local FrontConfig = require("./FrontConfig")
local LineRules = require("../DalbitLine/LineRules")
local WorkNames = require("./WorkNames")

local Verb, Kind, Look, Prefix = WorkNames.Verb, WorkNames.Kind, WorkNames.Look, WorkNames.Prefix
local Offer = WorkNames.Offer

export type Finish = unknown
export type Chip = {
	id: string,
	group: string,
	word: string,
	names: { string },
	jobs: { string },
	uniform: string,
	deck: string?,
	role: string?,
	fade: boolean?, -- a deck with CROSSFADE (the hall's: its music overlaps its tracks; ECLIPSE's saved shows follow one track at a time)
	seat: boolean?, -- a seat chip: no roster entry stands behind it (the player takes a seat the club clears); its role is given
	line: boolean?, -- the chip a DJ line takes over (the hall's: DeckHooks.claimHall); it reads Line from server start, its press joins the line
}
export type VerbEntry = { kind: string?, word: string, deliver: string?, stat: string? }
export type Clock = {
	Folder: string,
	Width: number,
	Height: number,
	Depth: number,
	Jamb: number,
	Mount: number,
	Face: number,
	DialDepth: number,
	Lift: number,
	Finish: Finish,
	DialFinish: Finish,
	Prompt: string,
	PromptOnShift: string,
	PromptReach: number,
	Model: string,
	PromptName: string,
}
export type Uniform = { garments: { string }?, jacket: string?, headset: string?, parts: { string }? }
export type UniformPart = { part: string, finish: Finish, [string]: unknown }
export type CookMethod = { station: string, steps: { string } }
export type Recipe = { taps: { string }, method: string, ordered: boolean? }
export type CookSection = {
	Methods: { [string]: CookMethod },
	Holds: { [string]: number },
	Words: { [string]: string },
	Stations: { [string]: string },
	Items: { [string]: string },
	Classes: { [string]: string },
}
export type BarSection = {
	BackBar: { string },
	Methods: { string },
	Words: { [string]: string },
	Recipes: { [string]: Recipe },
	Looks: { Right: string, Off: string, Cloudy: string },
	LookKey: string,
	MaxTaps: number,
}
export type Decks = {
	Pads: { string },
	PadWords: { [string]: string },
	PadSeconds: number,
	HypeGap: number,
	ShakeSeconds: number,
	ShakeAmplitude: number,
	NextLoad: number,
	NextLead: number,
	PadAttribute: string,
	HypeAttribute: string,
	HypeCheer: string?, -- the Kit.Sound.Assets key of the crowd's cheer on HYPE, nil for none
	Fade: { Least: number, Most: number, Default: number },
	Fx: { [string]: string | number },
	Words: { [string]: string },
	RefusalWords: { [string]: string },
}
export type ClientValue = string | number | boolean
export type Config = {
	Groups: { string },
	GroupWords: { [string]: string },
	Chips: { Chip },
	Open: string,
	Full: string,
	JoinLine: string,
	Verbs: { [string]: VerbEntry },
	OfferWords: { [string]: string },
	HoldSeconds: number,
	CoverSeconds: number,
	IdleSeconds: number,
	IdleMove: number,
	Tick: number,
	StationReach: number,
	ReachSlack: number,
	Clock: Clock,
	OfferHeight: number,
	Hooks: {
		HostDesk: string,
		Tables: string,
		Setting: string,
		ClubFront: string,
		StaffSpeech: string,
		NpcBody: string,
		Celeb: string,
		Tower: string,
		Claims: string,
		ClubDeck: string,
		ClubDeckNames: string,
		ClubConfig: string,
	},
	Uniforms: { [string]: Uniform },
	UniformParts: { Model: string, [string]: unknown },
	Piping: { Name: string, Part: string, Grow: number, Height: number, Rise: number },
	Cook: CookSection,
	Pass: { Bell: string, CallGlow: number },
	Bar: BarSection,
	Decks: Decks,
	Front: FrontConfig.Front,
	Client: { [string]: ClientValue },
	ClassWords: { [string]: string },
	LookWords: { [string]: string },
	LockWords: { [string]: string },
}

-- the Kit values read, by the names Kit gives them
export type KitView = {
	Palette: { Brass: Finish, Ceramic: Finish, Hood: Finish },
	Display: { [string]: any },
	DisplaySpacing: { string },
	Settings: { Client: { ChangeGap: number, PanelWidth: number, RailHeight: number } },
	Sound: { Sync: { PressLead: number }, Playlists: { [string]: { string } }, Assets: { [string]: unknown } },
	Detail: { WASH_BPM: number },
	Profile: { Client: { ToastSeconds: number, ServerGapShare: number } },
	Atmosphere: { Banner: { Fade: number } },
	ClubLife: { SoundZone: string, Client: { DisplayOrder: number, ReduceMotion: string, ShakeFreq: number } },
}
export type PlanView = { AVATAR_H: number }

local WorkConfig = {}

local SHOULDER_SHARE = 2 / 3 -- an avatar's shoulder, as a share of Plan.AVATAR_H: where a punch clock's slot and a station prompt read
local SECONDS_PER_MINUTE = 60

local function freezeAll(t: { [any]: any })
	for _, v in t do
		if type(v) == "table" and not table.isfrozen(v) then
			freezeAll(v)
		end
	end
	table.freeze(t)
end

local function chips(kit: KitView): { Chip }
	return {
		{
			id = "Cook",
			group = "Kitchen",
			word = "COOK",
			names = { "CookA", "CookB" },
			jobs = { Verb.Cook, Verb.Grill },
			uniform = "Chef",
		},
		{
			id = "Pass",
			group = "Kitchen",
			word = "PASS",
			names = { "PassCook" },
			jobs = { Verb.Plate, Verb.Run },
			uniform = "Chef",
		},
		{
			id = "Server",
			group = "Floor",
			word = "SERVER",
			names = { "ServerSouth", "ServerNorth", "ServerTerrace", "ServerEastWing" },
			jobs = { Verb.Carry, Verb.Grill },
			uniform = "Apron",
		},
		{
			id = "LowerServer",
			group = "Floor",
			word = "LOWER SERVER",
			names = { "ServerLowerA", "ServerLowerB", "ServerLowerC", "ServerLowerD" },
			jobs = { Verb.Carry, Verb.Grill },
			uniform = "Apron",
		},
		{
			id = "Runner",
			group = "Floor",
			word = "RUNNER",
			names = { "ServerFloater", "ServerDining" },
			jobs = { Verb.Run, Verb.Carry, Verb.Grill },
			uniform = "Apron",
		},
		{
			id = "GlassBar",
			group = "Bars",
			word = "GLASS BAR",
			names = { "GlassBartender", "GlassBartenderB" },
			jobs = { Verb.Mix, Verb.Carry },
			uniform = "Waistcoat",
		},
		{
			id = "UmbraBar",
			group = "Bars",
			word = "UMBRA BAR",
			names = { "UmbraBartender" },
			jobs = { Verb.Mix, Verb.Carry },
			uniform = "Waistcoat",
		},
		{
			id = "Cart",
			group = "Bars",
			word = "CART",
			names = { "CartBartender" },
			jobs = { Verb.Mix, Verb.Carry },
			uniform = "Cart",
		},
		{
			id = "EclipseBar",
			group = "Club",
			word = "ECLIPSE BAR",
			names = { "ClubBartender", "ClubBartenderB" },
			jobs = { Verb.Mix, Verb.Carry },
			uniform = "Vest",
		},
		{
			id = "HallDj",
			group = "Club",
			word = "HALL DJ",
			names = { "HallDj" },
			jobs = { Verb.Decks },
			uniform = "Dj",
			deck = "Dj",
			fade = true,
			line = true,
		},
		{
			id = "EclipseDj",
			group = "Club",
			word = "ECLIPSE DJ",
			names = {},
			jobs = { Verb.Decks },
			uniform = "Dj",
			deck = kit.ClubLife.SoundZone,
			role = WorkNames.Role.Dj,
			seat = true,
		},
		{
			id = "Host",
			group = "Front",
			word = "HOST",
			names = { "Host" },
			jobs = { Verb.Greet, Verb.Seat },
			uniform = "Blazer",
		},
		{
			id = "VipHost",
			group = "Front",
			word = "VIP HOST",
			names = { "VipHost" },
			jobs = { Verb.Welcome, Verb.SeatVip, Verb.PourTower },
			uniform = "Blazer",
		},
		{
			id = "Security",
			group = "Front",
			word = "SECURITY",
			names = { "Security" },
			jobs = { Verb.WaveIn, Verb.HoldBack },
			uniform = "Security",
		},
		{
			id = "CoatCheck",
			group = "Front",
			word = "COAT CHECK",
			names = { "CoatCheck" },
			jobs = { Verb.TakeCoat, Verb.ReturnCoat },
			uniform = "Vest",
		},
	}
end

-- the prompts a chip's player is offered: the job kind each takes on the NPC queue (Kit.Npc.JobRoles says which roles
-- may), its words, and the profile stat a finished one counts (Kit.Profile's Counters; none: the job's MOON only)
local function verbs(): { [string]: VerbEntry }
	return {
		[Verb.Cook] = { kind = Kind.Cook, word = "COOK" },
		[Verb.Plate] = { kind = Kind.Plate, word = "PLATE" },
		[Verb.Run] = { kind = Kind.Lift, word = "RUN" },
		[Verb.Carry] = { kind = Kind.Carry, word = "TAKE TRAY", deliver = "DELIVER", stat = "traysCarried" },
		[Verb.Mix] = { kind = Kind.Plate, word = "MIX", stat = "drinksMixed" },
		[Verb.Greet] = { word = "GREET", stat = "guestsSeated" },
		[Verb.Seat] = { word = "SEAT", stat = "guestsSeated" },
		[Verb.Decks] = { word = "DECKS", stat = "tracksPlayed" },
		[Verb.Grill] = { kind = Kind.GrillFor, word = "GRILL FOR GUESTS" },
	}
end

-- the front roles' prompts (FrontConfig's words): no profile stat, a finished job pays its MOON only
local FRONT_VERBS = {
	Verb.TakeCoat,
	Verb.ReturnCoat,
	Verb.GiveCoat,
	Verb.WaveIn,
	Verb.HoldBack,
	Verb.Welcome,
	Verb.SeatVip,
	Verb.PourTower,
	Verb.Drop,
}
local function frontVerbs(into: { [string]: VerbEntry }, front: FrontConfig.Front)
	for _, verb in FRONT_VERBS do
		into[verb] = { word = front.Words[verb] }
	end
end

local function clock(kit: KitView, plan: PlanView): Clock
	return {
		Folder = "DalbitWork",
		Width = 1.2,
		Height = 1.6,
		Depth = 0.4,
		Jamb = 0.75,
		Mount = plan.AVATAR_H * SHOULDER_SHARE,
		Face = 0.9, -- the dial's diameter, a share of the width: a brass rim round it
		DialDepth = 0.05, -- the dial's porcelain standing proud of the brass: a lip that reads, no depth to bump
		Lift = 0.15, -- the dial's centre over the body's, a share of the height: the dial inside the top edge
		Finish = kit.Palette.Brass,
		DialFinish = kit.Palette.Ceramic, -- the house's white porcelain, read across the corridor
		Prompt = "CLOCK IN",
		PromptOnShift = "WORK", -- on shift the clock opens the panel with the chip lit: the HUD sets it on its own copy
		PromptReach = 8, -- as a station's: walk up to it
		Model = "TimeClock_%s", -- a clock's Model under Folder, by its floor's key (Kit.Lifts.Floors)
		PromptName = "ClockPrompt", -- its ProximityPrompt, which the HUD finds by name
	}
end

local function uniforms(): { [string]: Uniform }
	return {
		Apron = { garments = { "Apron" } }, -- servers and the runner: the long charcoal apron
		Chef = { garments = { "ChefFront" } }, -- the cooks and the pass: the chef's jacket front
		Waistcoat = { garments = { "Waistcoat" } }, -- the glass bar's and UMBRA's bartenders
		Vest = { garments = { "Waistcoat" } }, -- the ECLIPSE bartender's and coat check's vest: the one black vest Garments makes
		Blazer = { jacket = "HwaHost" }, -- the host and the VIP host: the black blazer
		Security = { jacket = "EclipseSecurity", parts = { "Earpiece" } }, -- a black suit jacket and an earpiece
		Cart = { parts = { "Towel", "Headband" } }, -- the cart's towel and headband
		Dj = { headset = "head_dj_headset" }, -- the DJ's headset
	}
end

-- Uniform's part pieces: sizes as shares of the rig part they sit on, so they fit any body as Garments' do
local function uniformParts(kit: KitView): { Model: string, [string]: unknown }
	local P = kit.Palette
	return {
		Model = "WorkUniform", -- the Model under the character holding the part pieces and the headset
		Earpiece = { part = "Head", bud = 0.12, coil = 0.025, drop = 0.7, finish = P.Hood },
		Headband = { part = "Head", band = 0.14, standoff = 0.03, brow = 0.2, finish = P.Ceramic },
		Towel = { part = "UpperTorso", width = 0.3, length = 0.9, thick = 0.04, finish = P.Ceramic },
	}
end

-- a step's hold in seconds for every cook step THE LINE holds (LineRules.holdCap); a step it does not hold is a tap
local function cookHolds(methods: { [string]: CookMethod }): { [string]: number }
	local holds: { [string]: number } = {}
	for _, method in methods do
		for _, step in method.steps do
			local cap = LineRules.holdCap(step)
			if cap ~= nil then
				holds[step] = cap
			end
		end
	end
	return holds
end

-- the cook's methods (decision 8): each a station and its steps in order; a step's hold in seconds, else a tap. The
-- stations are found in the built kitchen by their parts' names (Stations)
local function cook(): CookSection
	local methods: { [string]: CookMethod } = {
		Meat = { station = "Butcher", steps = { "Slice", "Plate" } },
		Stew = { station = "Range", steps = { "Add", "Simmer", "Ladle" } },
		Fry = { station = "Griddle", steps = { "Fry", "Flip", "Plate" } },
		Cold = { station = "Cold", steps = { "Assemble" } },
		Rice = { station = "Range", steps = { "Scoop" } },
		Egg = { station = "Range", steps = { "Whisk", "Steam" } },
		Tea = { station = "Range", steps = { "Brew" } },
	}
	return {
		Methods = methods,
		Holds = cookHolds(methods),
		Words = {
			Slice = "SLICE",
			Plate = "PLATE",
			Add = "ADD",
			Simmer = "SIMMER",
			Ladle = "LADLE",
			Fry = "FRY",
			Flip = "FLIP",
			Assemble = "ASSEMBLE",
			Scoop = "SCOOP",
			Whisk = "WHISK",
			Steam = "STEAM",
			Brew = "BREW",
		},
		Stations = { Butcher = "ButcherBlock", Range = "Burner", Griddle = "GreaseLip", Cold = "FridgeDisplay" },
		-- a menu item's method: stews and jjigae, pajeon, corn dogs and hotteok, naengmyeon, japchae, bingsu and the
		-- desserts, rice, gyeran-jjim, the pine cloud tea. Kimchi fried rice is fried on the griddle
		Items = {
			DoenjangJjigae = "Stew",
			KimchiJjigae = "Stew",
			GyeranJjim = "Egg",
			HaemulPajeon = "Fry",
			StageCornDogs = "Fry",
			Hotteok = "Fry",
			KimchiFriedRice = "Fry",
			MidnightNaengmyeon = "Cold",
			Japchae = "Cold",
			CloudlineBingsu = "Cold",
			BlackSesameMoon = "Cold",
			BlackoutChocolate = "Cold",
			SteamedRice = "Rice",
			PineCloudTeaSet = "Tea",
		},
		-- a ticket with no basket (an NPC party's, by kitchen class only): its slowest cooked class's method
		Classes = { MeatSet = "Meat", Stew = "Stew", Plate = "Fry" },
	}
end

local function bar(): BarSection
	return {
		BackBar = {
			"Soju",
			"Beer",
			"Makgeolli",
			"Bourbon",
			"Gin",
			"DarkRum",
			"Campari",
			"WalnutLiqueur",
			"Champagne",
			"Soda",
			"Citrus",
			"Grapefruit",
			"Yuja",
			"Omija",
			"Pear",
			"ButterflyPea",
			"Honey",
			"BlackSugar",
			"Jujube",
			"BlackSesame",
			"Cream",
			"Charcoal",
			"BarleyTea",
			"Ice",
			"Garnish",
			"Stack",
		},
		Methods = { "Shake", "Stir", "Pour" },
		Words = {
			Soju = "SOJU",
			Beer = "BEER",
			Makgeolli = "MAKGEOLLI",
			Bourbon = "BOURBON",
			Gin = "GIN",
			DarkRum = "DARK RUM",
			Campari = "CAMPARI",
			WalnutLiqueur = "WALNUT LIQUEUR",
			Champagne = "CHAMPAGNE",
			Soda = "SODA",
			Citrus = "CITRUS",
			Grapefruit = "GRAPEFRUIT",
			Yuja = "YUJA",
			Omija = "OMIJA",
			Pear = "PEAR",
			ButterflyPea = "BUTTERFLY PEA",
			Honey = "HONEY",
			BlackSugar = "BLACK SUGAR",
			Jujube = "JUJUBE",
			BlackSesame = "BLACK SESAME",
			Cream = "CREAM",
			Charcoal = "CHARCOAL",
			BarleyTea = "BARLEY TEA",
			Ice = "ICE",
			Garnish = "GARNISH",
			Stack = "STACK",
			Shake = "SHAKE",
			Stir = "STIR",
			Pour = "POUR",
		},
		-- each drink's taps and method by menu item; ordered: the taps must come in that order (MOONWATER's butterfly
		-- pea last, turning it violet; the tower's STACK first); else any order
		Recipes = {
			Soju = { taps = { "Soju" }, method = "Pour" },
			GrapefruitSoju = { taps = { "Soju", "Grapefruit" }, method = "Pour" },
			YujaSoju = { taps = { "Soju", "Yuja" }, method = "Pour" },
			Beer = { taps = { "Beer" }, method = "Pour" },
			Somaek = { taps = { "Beer", "Soju" }, method = "Stir" },
			Makgeolli = { taps = { "Makgeolli" }, method = "Pour" },
			BarleyTea = { taps = { "BarleyTea" }, method = "Pour" },
			Eclipse = { taps = { "Soju", "Charcoal", "Citrus", "Soda" }, method = "Stir" },
			FullMoon = { taps = { "Soju", "Yuja", "Honey", "Soda" }, method = "Stir" },
			Halo = { taps = { "Omija", "Pear", "Soda" }, method = "Stir" },
			Moonwater = { taps = { "Yuja", "Soda", "ButterflyPea" }, method = "Pour", ordered = true },
			LightstickSoda = { taps = { "Grapefruit", "Soda", "Ice", "Garnish" }, method = "Pour" },
			UmbraOldFashioned = { taps = { "Bourbon", "Jujube", "BlackSugar", "Ice" }, method = "Stir" },
			OxbloodNegroni = { taps = { "Gin", "Campari", "Omija", "Ice" }, method = "Stir" },
			WalnutSmoke = { taps = { "Bourbon", "WalnutLiqueur", "Ice", "Garnish" }, method = "Stir" },
			Gramophone = { taps = { "DarkRum", "BlackSesame", "Cream", "Ice" }, method = "Shake" },
			BlueHour = { taps = { "Gin", "Yuja", "ButterflyPea", "Ice" }, method = "Shake" },
			ChampagneTower = { taps = { "Stack", "Champagne" }, method = "Pour", ordered = true },
		},
		-- a drink made wrong still goes out (no failing) and looks off: Off, the wrong colour, when the taps are
		-- wrong; Cloudy when only the method is
		Looks = { Right = Look.Right, Off = Look.Off, Cloudy = Look.Cloudy },
		LookKey = "workLook", -- a player-mixed drink's look, kept on its ticket's payload under this key
		MaxTaps = 6, -- taps the mixer holds before SHAKE, STIR or POUR: the longest recipe and a slip or two
	}
end

-- the hall DJ's DECKS (decision 12): the pads, HYPE's least gap between presses (a cheer every few seconds reads as
-- spam; ten is a phrase of a club track) and its camera shake (a short jolt, Amplitude studs of camera offset over
-- ShakeSeconds). NEXT plays through Playlists.pick, which starts its track one reach (Kit.Sound.Sync.PressLead) after
-- the track has loaded, so NextLead is the reach and NextLoad (the time the server takes to load a library track it
-- has played before: a little of the old track's tail is cut rather than a gap of silence left)
local function decks(kit: KitView): Decks
	local nextLoad = 0.5
	return {
		Pads = { "Filter", "Echo", "Riser" },
		PadWords = { Filter = "FILTER", Echo = "ECHO", Riser = "RISER" },
		PadSeconds = 4, -- a pad's effect runs this long: two bars at the club set's nominal tempo (Kit.Detail.WASH_BPM)
		HypeGap = 10,
		ShakeSeconds = 0.6,
		ShakeAmplitude = 0.3,
		NextLoad = nextLoad,
		NextLead = kit.Sound.Sync.PressLead + nextLoad,
		-- SoundSync's per-zone attributes every client reads, each the server time it fired: PadAttribute .. zone ..
		-- "_" .. pad (FILTER and ECHO play on each client's copy of the zone's music; RISER has no sound yet) and
		-- HypeAttribute .. zone
		-- CROSSFADE (decision 12, the user's 4 to 16 s; the hall deck only): the overlap of one track's end and the next's
		-- start the DJ sets, and the one a DJ starts at
		Fade = { Least = 4, Most = 16, Default = 8 },
		-- the crowd's cheer on HYPE at both decks (an Effects sound through the deck zone's own emitters; in ECLIPSE it comes
		-- with the dancers' drop moment and the shake): a Kit.Sound.Assets key, nil while the place has no such asset
		HypeCheer = if kit.Sound.Assets.HypeCheer ~= nil then "HypeCheer" else nil,
		PadAttribute = "DeckPad_",
		HypeAttribute = "Hype_",
		-- the pads' sounds on each client, laid on the zone's music: FILTER a low-pass sweep from FilterHigh (the
		-- music untouched) down to FilterLow (the bass and the kick alone) at the pad's middle and back; ECHO repeats
		-- each EchoDelay (one beat at Kit.Detail.WASH_BPM), each repeat EchoFeedback of the one before, EchoWet dB
		-- against the music
		Fx = {
			FilterType = "Lowpass24dB", -- an Enum.AudioFilterType name: a DJ mixer's steep sweep
			FilterHigh = 20000,
			FilterLow = 300,
			EchoDelay = SECONDS_PER_MINUTE / kit.Detail.WASH_BPM,
			EchoFeedback = 0.5,
			EchoWet = -6,
		},
		Words = {
			NowPlaying = "NOW PLAYING",
			Next = "NEXT",
			Skip = "SKIP",
			Hype = "HYPE",
			Crossfade = "CROSSFADE",
			None = "NONE",
			Seconds = "S",
		},
		-- the DECKS panel's one-row line for a refused press, by WorkNames.DeckRefusal
		RefusalWords = {
			Bad = "NOT THAT ONE",
			Busy = "WAIT A MOMENT",
			NoMusic = "NO MUSIC HERE",
			NotListed = "NOT ON THE LIST",
			NotOn = "NOT ON THE DECKS",
			Closed = "THE BOOTH IS BUSY",
			NoFade = "NO CROSSFADE HERE",
			Handed = "THE MIXER HAS THE DECK",
		},
	}
end

-- the server and the HUDs' contract: ReplicatedStorage.<Folder>, which Work fills; the tap, panel and station words
local function clientWords(): { [string]: ClientValue }
	return {
		Folder = "DalbitWork",
		Config = "Config", -- Configuration: one attribute per Client value, the chips and recipes as JSON
		Request = "Request", -- RemoteEvent, client to server
		State = "State", -- RemoteEvent, server to its own player: the view as JSON
		Event = "Shift", -- BindableEvent under ServerStorage.<Folder>: the profile's Shifts seam
		-- the longest id, key or name a Request carries: the server drops a longer one (a chip id, an offer's id, a tap, a
		-- grill key and a track key are all well inside it)
		MaxText = 64,
		ChipsAttribute = "Chips",
		RecipesAttribute = "Recipes",
		OnShift = "ON SHIFT", -- the pill at top centre
		RankFormat = "%s %s", -- the pill's role word with its rank word before it: string.format(rank, chip word)
		Locked = "LOCKED", -- a chip the player's roles don't open (a lock: brief 61 item 35)
		Unlock = "UNLOCK", -- the UNLOCK row's MOON chip: its word (the price is its state)
		PassUnavailable = "UNAVAILABLE", -- the pass chip's state while its game pass has no Id (its word is the pass's name)
		-- the UNLOCK row's MOON spend asks first, and a player short of the price sees what it needs (brief 61 item 157
		-- BC-DJ-21, the States board): the question with the role's word, the price's and the balance's labels, the
		-- shortfall; and the line chip's state while a skip's bar runs, with its clock
		UnlockQuestion = "UNLOCK THE %s ROLE?",
		Price = "PRICE",
		Balance = "BALANCE",
		NeedMore = "NEED %s MORE",
		BackIn = "BACK IN %s",
		ClockOut = "CLOCK OUT",
		Title = "WORK",
		Released = "BACK TO THE TEAM", -- the card's line when a held job goes back (HoldSeconds)
		Idle = "CLOCKED OUT", -- the pill's last line on the idle clock-out
		NoGuest = "NO ONE WAITING", -- GREET's line with nobody at the desk
		NothingToGrill = "NOTHING TO GRILL YET", -- GRILL FOR GUESTS's line when its visit closes with nothing done
		Close = "CLOSE", -- the WORK panel, the mixer and the HOST panel open from the world, so each has a CLOSE chip
		Call = "CALL", -- the PASS card's bell for a ticket (decision 9)
		Plates = "PLATES", -- the PASS card's two lists: the plates under the lamps, the tickets on the rail
		Tickets = "TICKETS",
		PassEmpty = "NOTHING AT THE PASS",
		FreeMix = "FREE MIX", -- the mixer's heading with no drink ordered (free mixing at the bar)
		NoTaps = "TAP THE BACK BAR", -- the mixer's taps so far, before the first
		TableFormat = "TABLE %s", -- a table chip and the job card's table: string.format with its number (else its key)
		SizeFormat = "TABLE FOR %d", -- a party's size on the HOST panel, as the host desk's prompt words it
		NoParties = "NO PARTIES WAITING",
		NoTables = "NO TABLE FREE",
		-- the WORK panel's and the mixer's chips across: the widest group in two rows of three keeps the panel inside
		-- a phone's width at the HUD scale; the back bar's 26 taps in rows of four keep the mixer shorter than the
		-- reference screen. HOST's table chips four across, as the back bar's
		WorkColumns = 3,
		BarColumns = 4,
		TableColumns = 4,
		-- the station prompts' client-only parts: a Folder of this name in Workspace, each prompt on an Attachment in
		-- an invisible anchored cube PromptPart studs across at the offer's point (one stud keeps it a point that no
		-- player bumps into)
		PromptFolder = "DalbitWorkPrompts",
		PromptPart = 1,
		-- a wrong match on the PASS card: the plate's and ticket's rings lit for Flash seconds, then back to rest over
		-- Flash again: a blink read as "not that one", gone before the next tap
		Flash = 0.4,
	}
end

-- the HUDs' values derived from the rest: the spacing system, the timers, each word of a table by its name
local function clientDerived(client: { [string]: ClientValue }, c: Config, kit: KitView)
	for _, name in kit.DisplaySpacing do
		client[name] = kit.Display[name]
	end
	client.DisplayOrder = kit.ClubLife.Client.DisplayOrder
	client.RequestGap = kit.Settings.Client.ChangeGap -- a tap's repeat inside it is dropped, as the settings' changes
	-- the server's gap between a player's requests of one act: a share of RequestGap, so requests the client sends one
	-- RequestGap apart never meet a timer jitter's drop (as Kit.Profile.Client.ServerGap)
	client.ServerGap = kit.Settings.Client.ChangeGap * kit.Profile.Client.ServerGapShare
	client.HoldSeconds, client.StationReach, client.Tick = c.HoldSeconds, c.StationReach, c.Tick
	client.Open, client.Full, client.JoinLine = c.Open, c.Full, c.JoinLine
	client.Groups = table.concat(c.Groups, ",")
	for group, word in c.GroupWords do
		client[Prefix.Group .. group] = word
	end
	for verb, v in c.Verbs do
		client[Prefix.Verb .. verb] = v.word
	end
	for offer, word in c.OfferWords do
		client[Prefix.Verb .. offer] = word
	end
	client.Deliver = c.Verbs[Verb.Carry].deliver :: string
	for step, word in c.Cook.Words do
		client[Prefix.Step .. step] = word
	end
	for name, hold in c.Cook.Holds do
		client[Prefix.Hold .. name] = hold
	end
	for name, word in c.Bar.Words do
		client[Prefix.Bar .. name] = word
	end
	client.BackBar, client.Methods, client.MaxTaps =
		table.concat(c.Bar.BackBar, ","), table.concat(c.Bar.Methods, ","), c.Bar.MaxTaps
	client.CallGlow = c.Pass.CallGlow
	client.ClockFolder, client.ClockPrompt, client.ClockPromptOnShift =
		c.Clock.Folder, c.Clock.PromptName, c.Clock.PromptOnShift
	for class, word in c.ClassWords do
		client[Prefix.Class .. class] = word
	end
	for look, word in c.LookWords do
		client[Prefix.Look .. look] = word
	end
	for key, word in c.LockWords do
		client[Prefix.Lock .. key] = word
	end
	-- the passing lines (job.line, the idle clock-out) show and fade as the MOON points toast does (decision 20)
	client.LineSeconds, client.LineFade = kit.Profile.Client.ToastSeconds, kit.Atmosphere.Banner.Fade
	client.RingWidth, client.LineHeight = kit.Display.RingWidth, kit.Display.LineHeight
	-- the widest table words a PASS ticket leaves room for beside its dish: a two-figure number (the main floor's grill
	-- places and the terrace's, numbered on in turn by Build.Dining), 8 the widest figure in LabelFont
	client.TableSample = string.format(client.TableFormat :: string, "88")
	-- the DECKS panel: as wide as the settings panel (a slider's comfortable throw on a phone), its slider's rail the
	-- settings' rail
	client.DeckWidth, client.RailHeight = kit.Settings.Client.PanelWidth, kit.Settings.Client.RailHeight
end

-- the decks' client values: the pads, HYPE and its shake (reduce motion: Kit's), the pads' sounds, each deck zone's
-- music player by name (its Kit.Sound.Playlists first key, the name Build gives it)
local function clientDecks(client: { [string]: ClientValue }, c: Config, kit: KitView)
	local D = c.Decks
	client.Pads, client.PadSeconds, client.HypeGap = table.concat(D.Pads, ","), D.PadSeconds, D.HypeGap
	client.ShakeSeconds, client.ShakeAmplitude = D.ShakeSeconds, D.ShakeAmplitude
	if D.HypeCheer ~= nil then
		client.HypeCheer = D.HypeCheer
	end
	client.FadeLeast, client.FadeMost = D.Fade.Least, D.Fade.Most
	client.PadAttribute, client.HypeAttribute = D.PadAttribute, D.HypeAttribute
	client.ReduceMotion = kit.ClubLife.Client.ReduceMotion
	client.ShakeFreq = kit.ClubLife.Client.ShakeFreq -- HYPE's jolt wanders at ClubShake's rate: one shake language
	for pad, word in D.PadWords do
		client[Prefix.Pad .. pad] = word
	end
	for name, word in D.Words do
		client[Prefix.Deck .. name] = word
	end
	for name, value in D.Fx do
		client[Prefix.Fx .. name] = value
	end
	for _, chip in c.Chips do
		if chip.deck ~= nil then
			client[Prefix.Player .. chip.deck] = kit.Sound.Playlists[chip.deck][1]
		end
	end
end

function WorkConfig.build(kit: KitView, plan: PlanView): Config
	local front = FrontConfig.build({ Palette = { Brass = kit.Palette.Brass, Hood = kit.Palette.Hood } }, plan)
	local verbTable = verbs()
	frontVerbs(verbTable, front)
	local c: Config = {
		Groups = { "Kitchen", "Floor", "Bars", "Club", "Front" },
		GroupWords = { Kitchen = "KITCHEN", Floor = "FLOOR", Bars = "BARS", Club = "CLUB", Front = "FRONT" },
		-- the chips (decisions 3 and 5): each stands in for a set of Kit.Npc.Staff entries by name (one role spans
		-- posts, so a chip names entries, not a role); a player takes the first free one and works as it (its role,
		-- zones, pickup and runner flag). A chip is FULL when every entry is held by a player. jobs: the prompts the
		-- chip's player is offered (Verbs); uniform: a key of Uniforms; deck: the DJ's music zone (a
		-- Kit.Sound.Playlists key). A seat chip (seat) has no entry: it is one seat, named by its id, that the club
		-- clears (ECLIPSE's deck, Hina stepping aside), and is FULL while the club says closed (WorkRules.state)
		Chips = chips(kit),
		Open = "OPEN",
		Full = "FULL",
		-- the line chip's word (WorkNames.State.Line, from server start): a press joins the line
		JoinLine = "JOIN DJ LINE",
		Verbs = verbTable,
		-- the words of the prompts a held GRILL FOR GUESTS shows at the table (WorkNames.Offer's Turn, Take and GrillDone)
		OfferWords = { [Offer.Turn] = "TURN", [Offer.Take] = "TAKE", [Offer.GrillDone] = "DONE" },
		-- decision 4, "an ignored job is picked up by an NPC colleague after a while": a job a player took and hasn't
		-- stepped on for HoldSeconds goes back open for the NPCs (Service.release). Three walks the length of the
		-- main floor (some 10 s each) and a step's work: room to walk a tray to the far terrace, short enough that a
		-- table never waits long on a player who wandered off
		HoldSeconds = 45,
		-- an open job no NPC can take (every entry that may take it is held by a player) is finished by the house
		-- after CoverSeconds, unseen, so a FULL role never stalls a table: twice the hold, so the players had their
		-- turn, and well inside Kit.Npc.FoodWait, the party's own fallback
		CoverSeconds = 90,
		-- decision 7: the soft clock-out after IdleSeconds (5 min) with no job done and no movement; moved means the
		-- root left a circle of IdleMove studs round where it was last counted still: a step, past standing jitter
		IdleSeconds = 300,
		IdleMove = 2,
		-- seconds between the server's shift passes (idle, holds, cover, the job offers): a walk-up to a station
		-- shows its prompt within a second, and one pass a second over a handful of players is nothing
		Tick = 1,
		-- a station prompt's reach (its MaxActivationDistance) and the server's check of a press: ReachSlack more,
		-- for a press sent as the player walks on (a quarter second of sprint with room to spare)
		StationReach = 8,
		ReachSlack = 4,
		-- the time clocks (decision 2): a brass punch clock on the core's west face south of the main floor's service
		-- lift door (Plan.SVC_DOOR_MAIN), and one on its north face west of the lower service door
		-- (Plan.SVC_DOOR_LOWER), built by Work under Workspace.<Folder>: a wall piece Depth deep, shallower than any
		-- aisle's slack. Sizes in studs; Jamb the gap from the door's edge to the clock's; Mount the clock face's
		-- centre over the floor
		Clock = clock(kit, plan),
		-- a station prompt's height over a stand on the floor: an avatar's shoulder, as the clocks' Mount
		OfferHeight = plan.AVATAR_H * SHOULDER_SHARE,
		-- the modules Work and Jobs hook, each a dotted path from its service, watched for and used when there
		Hooks = {
			HostDesk = "ServerScriptService.DalbitNpcs.HostDesk",
			Tables = "ServerScriptService.DalbitFood.Tables",
			Setting = "ServerScriptService.DalbitFood.Setting",
			ClubFront = "ServerScriptService.DalbitClub.ClubFront", -- the front roles' seam into ECLIPSE's crowd
			StaffSpeech = "ServerScriptService.DalbitNpcs.StaffSpeech", -- the chat bubble over a staff member
			NpcBody = "ServerScriptService.DalbitNpcs.NpcBody", -- an NPC's animation tracks
			Celeb = "ServerScriptService.DalbitCeleb.Celeb", -- a visit's fans, for the security's HOLD BACK
			Tower = "ServerScriptService.DalbitBars.Tower", -- the champagne tower's runner, for the VIP host
			Claims = "ServerScriptService.DalbitNpcs.Claims", -- who holds a seat, for the VIP booths
			-- ECLIPSE's player deck (the club's seam, its names and the Configuration that carries its state)
			ClubDeck = "ServerScriptService.DalbitClub.ClubDeck",
			ClubDeckNames = "ReplicatedStorage.DalbitClub.ClubDeckNames",
			ClubConfig = "ReplicatedStorage.ClubLife",
		},
		-- the uniform pieces (decision 6, "Apron over own outfit": the role's piece over the player's own clothes, no
		-- name pin): garments, Garments' Part kinds; jacket, the Jacket item of that HouseLookData.STAFF uniform's
		-- first look, layered over the player's own; headset, the Catalogue item whose parts the DJs wear; parts,
		-- Uniform's own small part pieces (UniformParts)
		Uniforms = uniforms(),
		UniformParts = uniformParts(kit),
		-- a SENIOR or LEAD rank's piping (brief 61 item 34), a thin band round the uniform's hem: Name the part's, Part the
		-- rig part it is welded to, Grow studs wider than that part on each side, Height studs tall, Rise studs over its
		-- bottom edge; only a uniform with a garment or a jacket (a piece to pipe) wears one (WorkPiping)
		Piping = { Name = "UniformPiping", Part = "LowerTorso", Grow = 0.04, Height = 0.08, Rise = 0.06 },
		Cook = cook(),
		-- the pass (decision 9): CALL rings the bell (the house's chime, the lift's ding: a Kit.Sound.Assets key) and
		-- the tray glows for CallGlow seconds, long enough for a server to see it from the floor
		Pass = { Bell = "LiftDing", CallGlow = 8 },
		-- the bartender (decision 11): the back-bar set in order (the mixer's taps), the methods, and each drink's
		-- taps and method by menu item. Garnish is the garnish tray (the stick, the smoke); Stack the coupe tower
		Bar = bar(),
		Decks = decks(kit),
		-- the front roles' jobs: the coat rail, the podium, the ledge, the bar's orders and the DROP (FrontConfig)
		Front = front,
		Client = clientWords(),
		-- the dish words of an NPC party's ticket (JobRules.dish gives its kitchen class, Kit.Food.Table.KitchenClass's
		-- values, where a player's basket gives a menu item, whose name MenuData holds)
		ClassWords = { MeatSet = "MEAT SET", Stew = "STEW", Plate = "HOT PLATE", Drink = "DRINK", Banchan = "BANCHAN" },
		-- how a mixed drink came out (Bar.Looks), on the job card: no failing, so a wrong one still goes out
		LookWords = { Right = "SPOT ON", Off = "LOOKS OFF", Cloudy = "A LITTLE CLOUDY" },
		-- each role lock's role word (Kit.Profile.RoleLocks' keys), for the UNLOCK confirm's question and the lock's heading
		LockWords = { Bartender = "BARTENDER", Chef = "CHEF", Dj = "DJ" },
	}
	clientDerived(c.Client, c, kit)
	clientDecks(c.Client, c, kit)
	freezeAll(c)
	return c
end

return WorkConfig
