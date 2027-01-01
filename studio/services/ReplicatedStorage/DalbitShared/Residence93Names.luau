--!strict
-- Private Residence fit-out contract. Build authors tags, kinds, room keys
-- and object references. The server owns Active, Level and Volume. Client
-- effects are local projections of that state, including after stream-in.
export type Pose = "Sit" | "Recline" | "Lie" | "Sleep" | "Soak" | "WC"
export type Slide = "Wardrobe" | "Drawer" | "Cabinet" | "Sheer" | "Blackout" | "Screen" | "ShowerDoor"
export type Control = "Scene" | "Brightness" | "Central" | "Volume"
export type Device =
	"Jet"
	| "Bidet"
	| "Shower"
	| "Fire"
	| "TV"
	| "Cinema"
	| "Karaoke"
	| "Deck"
	| "Vinyl"
	| "Piano"
	| "Mic"
	| "Mix"
	| "Wagashi"
	| "Wok"
	| "Laundry"
export type Action = Pose | Slide | Control | Device

local Names = {
	Tag = table.freeze({
		Button = "ResidenceButton",
		Device = "ResidenceDevice",
		Seat = "ResidenceSeat",
		Light = "ResidenceLight",
		Mirror = "ResidenceMirror",
		Door = "ResidenceSoundDoor",
		Water = "ResidenceWater",
	}),
	Attr = table.freeze({
		Kind = "ResidenceAction",
		Room = "ResidenceRoom",
		Face = "MirrorFace",
		Steam = "HotWater",
		Travel = "ResidenceSlide",
		Side = "SeatSide",
		Active = "ResidenceActive",
		Level = "ResidenceLevel",
		Volume = "ResidenceVolume",
	}),
	Ref = table.freeze({ Partner = "SeatPartner", Target = "ResidenceTarget" }),
	Room = table.freeze({ Cinema = "Cinema", Karaoke = "Karaoke", Listening = "Listening" }),
	Pose = table.freeze({ Sit = "Sit", Recline = "Recline", Lie = "Lie", Sleep = "Sleep", Soak = "Soak", WC = "WC" }),
	Slide = table.freeze({
		Wardrobe = "Wardrobe",
		Drawer = "Drawer",
		Cabinet = "Cabinet",
		Sheer = "Sheer",
		Blackout = "Blackout",
		Screen = "Screen",
		ShowerDoor = "ShowerDoor",
	}),
	Control = table.freeze({ Scene = "Scene", Brightness = "Brightness", Central = "Central", Volume = "Volume" }),
	Device = table.freeze({
		Jet = "Jet",
		Bidet = "Bidet",
		Shower = "Shower",
		Fire = "Fire",
		TV = "TV",
		Cinema = "Cinema",
		Karaoke = "Karaoke",
		Deck = "Deck",
		Vinyl = "Vinyl",
		Piano = "Piano",
		Mic = "Mic",
		Mix = "Mix",
		Wagashi = "Wagashi",
		Wok = "Wok",
		Laundry = "Laundry",
	}),
}
return table.freeze(Names)
