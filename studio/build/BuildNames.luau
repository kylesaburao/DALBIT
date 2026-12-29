--!strict
-- The build's contract with the runtime: every part, attribute and tag name the build writes for runtime readers (the
-- templates the Building clones, and any script that finds the Building's pieces by name). It owns the names only;
-- the constructors that write them and the scripts that read them both take them from here. Owned by b6
-- (studio/build). Plain data that requires nothing.
-- Writers: Build/*.luau (Walls, Core, Club, Furniture, Fitout, Hall, Service, Circulation and init's systems), Kit's
-- builders (Kit.tabletPlace, Kit.setDowns, Kit.dayNight, Kit.interior) and studio/context (Shops, Context).
-- Readers: the templates (Build.DoorSwing, MusicRooms, SeatResponse, Ambient, ClubRig) and the runtime systems (food,
-- club, sky, sound, lifts, NPCs, profile).
-- Where Kit names the same thing (Kit.Grills, Kit.Motion's tags, Kit.Atmosphere.Interiors and DayNight,
-- Kit.SkyArt.Tag, Kit.Food.Table's TabletPlace and SetDown keys, Kit.Profile.Display, Kit.Party.Plate, Kit.Lifts' leaf names),
-- the string here is the same; Kit's key moves to this table at the Kit split. A zone sound model's prefix is
-- PlaceNames.SoundPrefix.
-- ModuleScript at ServerStorage.DalbitBuild.BuildNames (servers) and, for the clients,
-- ReplicatedStorage.DalbitShared.BuildNames. Mirror of studio/build/BuildNames.luau in the project folder.

export type BuildNames = {
	-- the Building's system folders, one per Build.SYSTEMS entry (Build/init lists their build order); the Sound
	-- system's folder is Sound.Folder
	Systems: {
		Structure: string,
		Core: string,
		Stair: string,
		Envelope: string,
		Room: string,
		Main: string,
		Portal: string,
		EastWing: string,
		Lower: string,
		Lighting: string,
		Spawn: string,
	},
	-- the pieces one of the Build's constructors finds by name in what another built: a lower bar's counter top (Fitout
	-- names a counter "Counter" and its top part "CounterTop"), ECLIPSE's DJ platform chunk, its console and the console's
	-- front light, the VIP dance inlay's chunk, and the prefix of Build.sizzle's per-floor chunks and their carriers
	Pieces: {
		CounterTop: string,
		DjPlatform: string,
		Console: string,
		DjFront: string,
		VipDance: string,
		SizzlePrefix: string,
	},
	-- the runtime modules the build reads: ServerScriptService's NPC folder and its seat grouping (the communal
	-- counter's grill sections)
	Runtime: {
		Npcs: string,
		SeatGroups: string,
	},
	-- the template scripts the build clones, children of ServerStorage.DalbitBuild.Build
	Templates: {
		DoorSwing: string,
		MusicRooms: string,
		SeatResponse: string,
		Ambient: string,
		ClubRig: string,
	},
	-- a swing door (Walls.swing writes them, Build.DoorSwing reads them; the venue walks set HoldOpen and
	-- Build.MusicRooms reads Open)
	Doors: {
		-- the door's attributes
		Attr: {
			-- a world point on the hinge axis (Vector3)
			Hinge: string,
			-- the hinge axis (Vector3)
			HingeAxis: string,
			-- degrees about the axis from the closed leaf: the built state, and closed
			OpenYaw: string,
			ClosedYaw: string,
			-- studs from the hinge axis within which a character keeps the door open
			Reach: string,
			-- seconds of one swing, and the seconds it stays open after the last character has left
			SwingTime: string,
			AutoClose: string,
			-- true while a walk holds the door open
			HoldOpen: string,
			-- true from the moment the door starts opening until it starts closing
			Open: string,
		},
		-- the door's one-shot sound players, played as it opens and as it closes
		Sounds: { Open: string, Close: string },
		-- the ObjectValue in a door naming the parts that swing with it (a bookcase's books)
		Carry: string,
		-- a bookcase lever's attribute (UMBRA's hidden door): the name of the bookcase it opens
		Opens: string,
	},
	-- Tagged GUST portal models. Dimensions in studs, open poses in portal space.
	OperationsDoor: {
		Tag: string,
		Name: {
			SouthPortal: string,
			NorthPortal: string,
			Left: string,
			Right: string,
			LeftPulley: string,
			RightPulley: string,
		},
		Attr: {
			Travel: string,
			Clear: string,
			Radius: string,
			Open: string,
			Motion: string,
			Enclosed: string,
			Single: string,
			-- Stair.X/Y give the rest lengths uphill (+Z) and downhill.
			-- Stair.Z and Rise give the run and rise of either flight.
			Stair: string,
			Rise: string,
			TurnDepth: string, -- west edge of the transverse aisle from the portal plane
		},
	},
	-- the Building's sound folder (Systems.Sound): its zone models (PlaceNames.SoundPrefix .. zone), each sound's
	-- AudioFader (key .. FaderSuffix) and AudioFilter (key .. FilterSuffix), and the walla level the house writes on a
	-- zone's model for the ambience
	Sound: {
		Folder: string,
		FaderSuffix: string,
		FilterSuffix: string,
		WallaLevel: string,
	},
	-- the music each client hears (Systems.Sound writes them, Build.MusicRooms reads them)
	MusicRooms: {
		-- the script's attributes
		Interval: string,
		Fade: string,
		FloorLow: string,
		FloorHigh: string,
		InsideFrequency: string,
		InsideVolume: string,
		OpenFrequency: string,
		OpenVolume: string,
		OpenReach: string,
		-- a zone reference: an ObjectValue ZonePrefix .. zone, with its Floor (a Floors value), whether it is its
		-- floor's Rest, its rooms (room i: RoomPrefix .. i, a CFrame on the Building's frame at its footprint's centre
		-- with its axes, and RoomSizePrefix .. i, a Vector3 of its width along X and depth along Z, Y 0 since a room's
		-- height is not tested) and, for a muffled zone, a Filter child
		ZonePrefix: string,
		Floor: string,
		Floors: { Main: string, Lower: string },
		Rest: string,
		RoomPrefix: string,
		RoomSizePrefix: string,
		Filter: string,
		-- a door reference: an ObjectValue DoorPrefix .. name, with the zone of the room the door opens onto (DoorRoom)
		-- and its opening's centre (At)
		DoorPrefix: string,
		DoorRoom: string,
		At: string,
	},
	-- the food loop's grills (Kit.Grills' names): a grill Part tagged Tag, its key, size class, tablet foot, the
	-- setting pieces' owner, the ObjectValue naming its seats' Folder and that Folder's name; the communal trench's
	-- sections are keyed Communal.Key .. i with size Communal.Size
	Grills: {
		Tag: string,
		Key: string,
		Size: string,
		TabletAt: string,
		SettingOf: string,
		Seats: string,
		SeatList: string,
		Communal: { Key: string, Size: string },
	},
	-- a grill table's model (Furniture.grillTable builds it, Build.SeatResponse moves it, Ambient and the food runtime
	-- read it)
	GrillTables: {
		-- the indoor hood's model, its body and the body's light (whose name is its Kit.Light kind)
		Hood: string,
		HoodBody: string,
		HoodLight: string,
		-- the hood's rod, which stretches
		Rod: string,
		-- the terrace vent's model and the prefix of its posts, which stretch
		Vent: string,
		PostPrefix: string,
		-- the ObjectValue naming the table's sizzle fader (Build.sizzle)
		Sizzle: string,
		-- the model's attribute: the grill's top centre (Vector3), which marks a grill table or a communal trench section
		SizzleAt: string,
		-- the built name of the lower west soban's setting chunk (the low table beside the grill tables)
		SobanSetting: string,
	},
	-- the client motion (Build.Ambient) and the club's moving heads (Build.ClubRig)
	Motion: {
		-- the attribute holding the CFrame a moving piece turns about
		Pivot: string,
		-- the CollectionService tags of the moving pieces (Kit.Motion's FlickerTag, FanTag, SwayTag, SteamTag,
		-- SmokeTag, RippleTag)
		Tags: {
			Flicker: string,
			Fan: string,
			Sway: string,
			Steam: string,
			Smoke: string,
			Ripple: string,
		},
		-- the name of a grill's ember bed among the flicker parts (Kit.Motion.EmberName)
		Ember: string,
	},
	-- ECLIPSE's rig (Systems.Lower and Build.Club build it; Build.ClubRig, RaveRig, ClubShake, DanceHud and DancePlay
	-- read it). Its script is Templates.ClubRig; the heads' Pan and Tilt carry Motion.Pivot.
	Rig: {
		-- the rig's model
		Model: string,
		-- the rig's attribute: the lighting cue, and its value at build
		Cue: string,
		CueDefault: string,
		-- the rig's client-only attribute ClubRig keeps while the camera is far from the rig: true while its frames are
		-- stopped, false once they run again, unset until the first stop (Kit.ClientGate.ClubRig)
		Dormant: string,
		-- the rig's show venue (docs/detail-notes/show-control/venues.md section 2): the attribute naming its venue id (a
		-- Kit.ShowVenues key) and the CollectionService tag every show rig carries; the club's VenueNames spells both the
		-- same (Attr.Venue, Tag.Rig), which studio/club/tests/show/venues.luau checks
		Venue: string,
		Tag: string,
		-- the ObjectValues in the rig's script: the set's AudioPlayer, the club door's leak, the VIP dance inlay and the
		-- DJ's front light
		Music: string,
		Door: string,
		VipDance: string,
		DjLight: string,
		-- the moving heads: the Heads folder, each head's Pan model holding its Tilt model, and a head's VIP sweep: the
		-- box's centre and axes (VipBox, a CFrame on the Building's frame) and its size along them (VipSize)
		Heads: string,
		Pan: string,
		Tilt: string,
		VipBox: string,
		VipSize: string,
		-- the rig script's world values: the dance pit's box (PitBox, its centre and axes as a CFrame on the Building's
		-- frame, and PitSize, its size along them; its floor at the box's bottom) and the lasers' lowest world height
		-- (LaserMinY)
		PitBox: string,
		PitSize: string,
		LaserMinY: string,
		-- a fixture's lens, its beam's Origin and End attachments and the beam's Core and Glow
		Lens: string,
		Origin: string,
		End: string,
		Core: string,
		Glow: string,
		-- the rig's fixture groups
		Strobes: string,
		Lasers: string,
		Pars: string,
		Halo: string,
		Corona: string,
		Wash: string,
		GlassLines: string,
		-- the laser engine's lasers (brief 55 items 5 and 12): their own group, apart from Lasers (ClubRig's sweep),
		-- each laser model named its emitter's id (RigRows.eclipseId); and a beam's target attachment's name before its
		-- number, from 1 (StadiumRigNames.TargetPrefix spells it the same)
		EngineLasers: string,
		TargetPrefix: string,
		-- a laser target attachment's attribute: its place in the laser's sweep
		Index: string,
		-- a glass line's attribute: its place in the chase
		Order: string,
		-- the LED wall: its backing (holding the light), its attributes Cols and Rows, and each panel's Col and Row
		LedBacking: string,
		Cols: string,
		Rows: string,
		Col: string,
		Row: string,
		-- the haze boxes' emitters
		Mist: string,
		Haze: string,
	},
	-- the day's lights (Kit.Atmosphere.DayNight's tag and attributes; Kit.dayNight writes them, the sky's DayNight
	-- client reads them)
	DayNight: {
		Tag: string,
		-- the ClockTime a tagged part lights at
		OnAt: string,
		-- a tagged AudioFader's day or night, and its fade seconds
		Sound: string,
		Fade: string,
	},
	-- an interior ambient zone part (Kit.Atmosphere.Interiors' tag and attribute; Kit.interior writes them, SkyCycle
	-- reads them)
	Interior: {
		Tag: string,
		-- the zone's entry name
		Entry: string,
	},
	-- a tablet place's Attachment (Kit.Food.Table's TabletPlace keys; Kit.tabletPlace writes them, the food runtime
	-- reads them)
	TabletPlace: {
		Tag: string,
		Name: string,
		-- its menu place, its key and its MENU title
		Place: string,
		Key: string,
		Title: string,
		-- false when it builds no tablet
		Tablet: string,
		-- the ObjectValue naming its seats' Folder
		Seats: string,
	},
	-- a set-down anchor's Attachment (Kit.Food.Table's SetDown keys; Kit.setDowns writes them, the food runtime reads them)
	SetDown: {
		Tag: string,
		Name: string,
		-- its key and its Ledge spot's area (Vector3)
		Key: string,
		Size: string,
	},
	-- a catalogue display anchor (Kit.Profile.Display's names; Build.Circulation and the context's Shops write them,
	-- DalbitProfile's Displays reads them)
	Display: {
		AnchorTag: string,
		PromptTag: string,
		-- the anchor's place (one of Places), its catalogue slot, its index and its room (Vector3)
		Display: string,
		Places: { Boutique: string, Lift: string },
		Slot: string,
		Index: string,
		Room: string,
	},
	-- a private room's door plate (Kit.Party.Plate's tag and attribute; the build writes them, HostDesk reads them)
	Plate: {
		Tag: string,
		-- the room's id
		Room: string,
	},
	-- the Sky Garden's ceiling art (Kit.SkyArt.Tag; the ceiling's build writes it, SkyCeilingGlow reads it)
	SkyArt: {
		Tag: string,
	},
	-- a lift landing's door leaves (Kit.Lifts' names): the main lifts' leaves and seam strips in each lobby, the
	-- service lift's leaves in the core's Doors model, and the tag and attributes the leaves carry for the clients
	LandingLeaves: {
		Door: string,
		Seam: string,
		ServiceDoor: string,
		ServiceDoors: string,
		Tag: string,
		-- the leaf's car, floor and slide
		Car: string,
		Floor: string,
		Slide: string,
	},
	-- the LED screen surfaces on the city towers (studio/context's Context writes them, b5's screen client reads
	-- them): each screen is one part with the tag, its screen's key in Screen and its face's Width and Height in
	-- studs; the client draws on the part's Front face
	CityScreens: {
		Tag: string,
		Attr: { Screen: string, Width: string, Height: string },
		Screens: { FarSouth: string, FarNorth: string, LotusStar: string },
	},
}

local BuildNames: BuildNames = table.freeze({
	Systems = table.freeze({
		Structure = "Structure",
		Core = "Core",
		Stair = "Stair",
		Envelope = "Envelope",
		Room = "Room",
		Main = "Main",
		Portal = "Portal",
		EastWing = "EastWing",
		Lower = "Lower",
		Lighting = "Lighting",
		Spawn = "Spawn",
	}),
	Pieces = table.freeze({
		CounterTop = "CounterTop",
		DjPlatform = "DjPlatform",
		Console = "Console",
		DjFront = "DjFront",
		VipDance = "VipDance",
		SizzlePrefix = "Sizzle_",
	}),
	Runtime = table.freeze({
		Npcs = "DalbitNpcs",
		SeatGroups = "SeatGroups",
	}),
	Templates = table.freeze({
		DoorSwing = "DoorSwing",
		MusicRooms = "MusicRooms",
		SeatResponse = "SeatResponse",
		Ambient = "Ambient",
		ClubRig = "ClubRig",
	}),
	Doors = table.freeze({
		Attr = table.freeze({
			Hinge = "Hinge",
			HingeAxis = "HingeAxis",
			OpenYaw = "OpenYaw",
			ClosedYaw = "ClosedYaw",
			Reach = "Reach",
			SwingTime = "SwingTime",
			AutoClose = "AutoClose",
			HoldOpen = "HoldOpen",
			Open = "Open",
		}),
		Sounds = table.freeze({ Open = "DoorOpen", Close = "DoorClose" }),
		Carry = "Carry",
		Opens = "Opens",
	}),
	OperationsDoor = table.freeze({
		Tag = "GustOperationsDoor",
		Name = table.freeze({
			SouthPortal = "SouthPortal",
			NorthPortal = "NorthPortal",
			Left = "Left",
			Right = "Right",
			LeftPulley = "LeftPulley",
			RightPulley = "RightPulley",
		}),
		Attr = table.freeze({
			Travel = "DoorTravel",
			Clear = "DoorClear",
			Radius = "BeltRadius",
			Open = "OpenPose",
			Motion = "DoorMotion",
			Enclosed = "EnclosedPockets",
			Single = "SingleLeaf",
			Stair = "StairApproach",
			Rise = "FlightRise",
			TurnDepth = "WestTurnDepth",
		}),
	}),
	Sound = table.freeze({
		Folder = "Sound",
		FaderSuffix = "Fader",
		FilterSuffix = "Filter",
		WallaLevel = "WallaLevel",
	}),
	MusicRooms = table.freeze({
		Interval = "Interval",
		Fade = "Fade",
		FloorLow = "FloorLow",
		FloorHigh = "FloorHigh",
		InsideFrequency = "InsideFrequency",
		InsideVolume = "InsideVolume",
		OpenFrequency = "OpenFrequency",
		OpenVolume = "OpenVolume",
		OpenReach = "OpenReach",
		ZonePrefix = "Zone_",
		Floor = "Floor",
		Floors = table.freeze({ Main = "Main", Lower = "Lower" }),
		Rest = "Rest",
		RoomPrefix = "Room",
		RoomSizePrefix = "RoomSize",
		Filter = "Filter",
		DoorPrefix = "Door_",
		DoorRoom = "Room",
		At = "At",
	}),
	Grills = table.freeze({
		Tag = "DalbitGrill",
		Key = "GrillKey",
		Size = "GrillSize",
		TabletAt = "TabletAt",
		SettingOf = "SettingOf",
		Seats = "Seats",
		SeatList = "SeatList",
		Communal = table.freeze({ Key = "Communal_", Size = "Trench" }),
	}),
	GrillTables = table.freeze({
		Hood = "HoodAssembly",
		HoodBody = "Hood",
		HoodLight = "HoodLight",
		Rod = "Rod",
		Vent = "VentAssembly",
		PostPrefix = "Post_",
		Sizzle = "Sizzle",
		SizzleAt = "SizzleAt",
		SobanSetting = "SobanSetting",
	}),
	Motion = table.freeze({
		Pivot = "Pivot",
		Tags = table.freeze({
			Flicker = "AmbientFlicker",
			Fan = "AmbientFan",
			Sway = "AmbientSway",
			Steam = "AmbientSteam",
			Smoke = "AmbientSmoke",
			Ripple = "AmbientRipple",
		}),
		Ember = "Ember",
	}),
	Rig = table.freeze({
		Model = "Rig",
		Cue = "Cue",
		CueDefault = "Music",
		Dormant = "Dormant",
		Venue = "ShowVenue",
		Tag = "ShowRig",
		Music = "Music",
		Door = "Door",
		VipDance = "VipDance",
		DjLight = "DjLight",
		Heads = "Heads",
		Pan = "Pan",
		Tilt = "Tilt",
		VipBox = "VipBox",
		VipSize = "VipSize",
		PitBox = "PitBox",
		PitSize = "PitSize",
		LaserMinY = "LaserMinY",
		Lens = "Lens",
		Origin = "Origin",
		End = "End",
		Core = "Core",
		Glow = "Glow",
		Strobes = "Strobes",
		Lasers = "Lasers",
		Pars = "Pars",
		Halo = "Halo",
		Corona = "Corona",
		Wash = "Wash",
		GlassLines = "GlassLines",
		EngineLasers = "EngineLasers",
		TargetPrefix = "Target",
		Index = "Index",
		Order = "Order",
		LedBacking = "LedBacking",
		Cols = "Cols",
		Rows = "Rows",
		Col = "Col",
		Row = "Row",
		Mist = "Mist",
		Haze = "Haze",
	}),
	DayNight = table.freeze({
		Tag = "DayNight",
		OnAt = "OnAt",
		Sound = "Sound",
		Fade = "FadeS",
	}),
	Interior = table.freeze({
		Tag = "DalbitInterior",
		Entry = "Interior",
	}),
	TabletPlace = table.freeze({
		Tag = "DalbitTabletPlace",
		Name = "TabletPlace",
		Place = "Place",
		Key = "Key",
		Title = "Name",
		Tablet = "Tablet",
		Seats = "Seats",
	}),
	SetDown = table.freeze({
		Tag = "DalbitSetDown",
		Name = "SetDown",
		Key = "Key",
		Size = "Size",
	}),
	Display = table.freeze({
		AnchorTag = "DalbitDisplayAnchor",
		PromptTag = "DalbitShopPrompt",
		Display = "Display",
		Places = table.freeze({ Boutique = "Boutique", Lift = "Lift" }),
		Slot = "Slot",
		Index = "Index",
		Room = "Room",
	}),
	Plate = table.freeze({
		Tag = "DalbitDoorPlate",
		Room = "Room",
	}),
	SkyArt = table.freeze({
		Tag = "SkyCeiling",
	}),
	LandingLeaves = table.freeze({
		Door = "LiftDoor",
		Seam = "LiftSeam",
		ServiceDoor = "ServiceLiftDoor",
		ServiceDoors = "Doors",
		Tag = "LiftLeaf",
		Car = "LiftCar",
		Floor = "LiftFloor",
		Slide = "LiftSlide",
	}),
	CityScreens = table.freeze({
		Tag = "CityScreen",
		Attr = table.freeze({ Screen = "Screen", Width = "Width", Height = "Height" }),
		Screens = table.freeze({ FarSouth = "FarSouth", FarNorth = "FarNorth", LotusStar = "LotusStar" }),
	}),
})

return BuildNames
