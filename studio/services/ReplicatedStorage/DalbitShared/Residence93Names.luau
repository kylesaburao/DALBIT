--!strict
-- Private Residence fit-out contract. Build authors tags, kinds, room keys
-- and object references. The server owns Active, Level and Volume. Client
-- effects are local projections of that state, including after stream-in.
export type Pose = "Sit" | "Recline" | "Lie" | "Sleep" | "Soak" | "WC"
export type Slide = "Wardrobe" | "Drawer" | "Cabinet" | "Sheer" | "Blackout" | "Screen" | "ShowerDoor"
export type Control = "Scene" | "Brightness" | "Central" | "Volume"
export type Device =
	"Jet"
	| "Shower"
	| "Fire"
	| "TV"
	| "Cinema"
	| "Karaoke"
	| "Deck"
	| "Vinyl"
	| "Piano"
	| "Mic"
	| "Sleeve"
	| "Glass"
	| "Mix"
	| "Wagashi"
	| "Wok"
	| "Laundry"
export type Deck = "Cue" | "Sync" | "Loop" | "Fader"
export type Action = Pose | Slide | Control | Device | Deck
local Names = {
	ShowerTray = 0.05, -- metres above G at the finished tray
	CurtainStack = 0.12, -- folded share of full horizontal travel, authored open
	Tag = table.freeze({
		Button = "ResidenceButton",
		Prompt = "ResidenceControl",
		Device = "ResidenceDevice",
		Seat = "ResidenceSeat",
		Offer = "ResidenceSeatOffer",
		Choice = "ResidenceSeatChoice",
		Rest = "ResidenceRest",
		Light = "ResidenceLight",
		Glow = "ResidenceGlow",
		Mirror = "ResidenceMirror",
		Door = "ResidenceSoundDoor",
		Speaker = "ResidenceSpeaker",
		Water = "ResidenceWater",
		Fabric = "ResidenceFabric",
	}),
	Attr = table.freeze({
		Kind = "ResidenceAction",
		Room = "ResidenceRoom",
		Face = "MirrorFace",
		Steam = "HotWater",
		Fall = "ShowerFall", -- studs from a spray port to the tray
		Travel = "ResidenceSlide",
		Stroke = "FabricStroke",
		Fixed = "FabricStackEdge",
		Side = "SeatSide",
		Active = "ResidenceActive",
		Level = "ResidenceLevel",
		Full = "ResidenceFull",
		Volume = "ResidenceVolume",
		Gain = "DeckGain",
		Track = "DeckTrack",
		MainSpeaker = "ResidenceMainSpeaker",
		Corner0 = "ResidenceCorner0",
		Corner1 = "ResidenceCorner1",
		Loop = "DeckLoop",
		Start = "MediaStart",
		Synced = "DeckSynced",
		Pair = "ResidencePair",
		Scene = "ResidenceScene",
		Pose = "ResidencePose",
		LongPad = "ResidenceLongPad", -- degrees of leg support above horizontal on recliners
		Occupant = "ResidenceUser",
		Lean = "ResidenceLean",
	}),
	Ref = table.freeze({
		Grip = "ResidenceGrip",
		Detail = "ResidencePropPart",
		Partner = "SeatPartner",
		Target = "ResidenceTarget",
	}),
	Room = table.freeze({
		Cinema = "Cinema",
		Karaoke = "Karaoke",
		Listening = "Listening",
		Bar = "Bar",
		BottleWash = "BottleWash",
		ApronLight = "ApronLight",
		Piano = "Piano",
		Wagashi = "Wagashi",
		Records = "Records",
		Alcove = "Alcove",
		WC3 = "WC3",
		Garden = "Garden",
		Library = "Library",
		StudioA = "StudioA",
		StudioB = "StudioB",
		Dining = "Dining",
		Salon = "Salon",
		Everyday = "Everyday",
		Kitchen = "Kitchen",
		Prep = "Prep",
		Pantry = "Pantry",
		Laundry = "Laundry",
		WC1 = "WC1",
		WC2 = "WC2",
		Wine = "Wine",
		Arrival = "Arrival",
		Tasting = "Tasting",
		MorningBooth = "MorningBooth",
		Gym = "Gym",
		Plant = "Plant",
		Spa = "Spa",
		West = "West",
		Sauna = "Sauna",
		WC4 = "WC4",
		Changing = "Changing",
		Gallery = "Gallery",
		Primary = "Primary",
		PrimaryBath = "PrimaryBath",
		Suite01 = "Suite01",
		Suite02 = "Suite02",
		Suite03 = "Suite03",
		Suite04 = "Suite04",
		Suite01Bath = "Suite01Bath",
		Suite02Bath = "Suite02Bath",
		Suite03Bath = "Suite03Bath",
		Suite04Bath = "Suite04Bath",
		Lounge = "Lounge",
		Snug = "Snug",
	}),
	Pose = table.freeze({
		Sit = "Sit" :: "Sit",
		Recline = "Recline" :: "Recline",
		Lie = "Lie" :: "Lie",
		Sleep = "Sleep" :: "Sleep",
		Soak = "Soak" :: "Soak",
		WC = "WC" :: "WC",
	}),
	Slide = table.freeze({
		Wardrobe = "Wardrobe" :: "Wardrobe",
		Drawer = "Drawer" :: "Drawer",
		Cabinet = "Cabinet" :: "Cabinet",
		Sheer = "Sheer" :: "Sheer",
		Blackout = "Blackout" :: "Blackout",
		Screen = "Screen" :: "Screen",
		ShowerDoor = "ShowerDoor" :: "ShowerDoor",
	}),
	Control = table.freeze({
		Scene = "Scene" :: "Scene",
		Brightness = "Brightness" :: "Brightness",
		Central = "Central" :: "Central",
		Volume = "Volume" :: "Volume",
	}),
	Device = table.freeze({
		Jet = "Jet" :: "Jet",
		Shower = "Shower" :: "Shower",
		Fire = "Fire" :: "Fire",
		TV = "TV" :: "TV",
		Cinema = "Cinema" :: "Cinema",
		Karaoke = "Karaoke" :: "Karaoke",
		Deck = "Deck" :: "Deck",
		Vinyl = "Vinyl" :: "Vinyl",
		Piano = "Piano" :: "Piano",
		Mic = "Mic" :: "Mic",
		Sleeve = "Sleeve" :: "Sleeve",
		Glass = "Glass" :: "Glass",
		Mix = "Mix" :: "Mix",
		Wagashi = "Wagashi" :: "Wagashi",
		Wok = "Wok" :: "Wok",
		Laundry = "Laundry" :: "Laundry",
	}),
	Deck = table.freeze({
		Cue = "Cue" :: "Cue",
		Sync = "Sync" :: "Sync",
		Loop = "Loop" :: "Loop",
		Fader = "Fader" :: "Fader",
	}),
}
-- Both Edit and the first Play scene use the rated output of each lamp.
local SCENE = table.freeze({ Auto = "AUTO", Evening = "EVENING", Read = "READ", Night = "NIGHT" })
local SCENE_LEVEL = table.freeze({ [SCENE.Evening] = 0.55, [SCENE.Read] = 1, [SCENE.Night] = 0.18 })

local function initial(room: string): string
	local scene = if room == Names.Room.Karaoke
		then SCENE.Night
		elseif
			room == Names.Room.Listening
			or room == Names.Room.Cinema
			or room == Names.Room.Bar
			or room == Names.Room.BottleWash
			or room == Names.Room.ApronLight
			or room == Names.Room.Spa
			or room == Names.Room.Primary
		then SCENE.Evening
		else SCENE.Auto
	return scene
end

local function level(scene: string, manual: number?, auto: number): number
	return manual or SCENE_LEVEL[scene] or auto
end

local function authored(room: string): number
	return level(initial(room), nil, 1)
end

Names.Lighting = table.freeze({ Scene = SCENE, initial = initial, level = level, authored = authored })
return table.freeze(Names)
