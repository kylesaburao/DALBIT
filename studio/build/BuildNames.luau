--!strict
-- The build's contract with the runtime: every part, attribute and tag name the build writes for runtime readers (the
-- templates the Building clones, and any script that finds the Building's pieces by name). It owns the names only;
-- the constructors that write them and the scripts that read them both take them from here. Owned by b6
-- (studio/build). Plain data that requires nothing.
-- ModuleScript at ServerStorage.DalbitBuild.BuildNames (servers) and, for the clients,
-- ReplicatedStorage.DalbitShared.BuildNames. Mirror of studio/build/BuildNames.luau in the project folder.

export type BuildNames = {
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
		-- floor's Rest, its rooms (Rect attributes RoomPrefix .. i) and, for a muffled zone, a Filter child
		ZonePrefix: string,
		Floor: string,
		Floors: { Main: string, Lower: string },
		Rest: string,
		RoomPrefix: string,
		Filter: string,
		-- a door reference: an ObjectValue DoorPrefix .. name, with the zone of the room the door opens onto (DoorRoom)
		-- and its opening's centre (At)
		DoorPrefix: string,
		DoorRoom: string,
		At: string,
		-- the character part that is the listener
		Listener: string,
	},
	-- a grill table's seating response (Furniture.grillTable builds it, Build.SeatResponse moves it)
	Grills: {
		-- the indoor hood's model, its body and the body's light (whose name is its Kit.Light kind)
		Hood: string,
		HoodBody: string,
		HoodLight: string,
		-- the hood's rod, which stretches
		Rod: string,
		-- the terrace vent's model and the prefix of its posts, which stretch
		Vent: string,
		PostPrefix: string,
	},
	-- the client motion (Build.Ambient) and the club's moving heads (Build.ClubRig)
	Motion: {
		-- the attribute holding the CFrame a moving piece turns about
		Pivot: string,
	},
}

local BuildNames: BuildNames = table.freeze({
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
		Filter = "Filter",
		DoorPrefix = "Door_",
		DoorRoom = "Room",
		At = "At",
		Listener = "Head",
	}),
	Grills = table.freeze({
		Hood = "HoodAssembly",
		HoodBody = "Hood",
		HoodLight = "HoodLight",
		Rod = "Rod",
		Vent = "VentAssembly",
		PostPrefix = "Post_",
	}),
	Motion = table.freeze({
		Pivot = "Pivot",
	}),
})

return BuildNames
