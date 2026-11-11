--!strict
-- The names of the stadium's sliding doors (brief 65 answer 1), for the server and every client. Names only, no logic.
--   StadiumDoorNames.Leaf, .Tag, .Attr  -- a built leaf's model name, CollectionService tag and attributes (Entrance, Side,
--                                       -- Track, OpenPivot, ClosedPivot): a mirror of SeoulNames.StadiumDoors, which is
--                                       -- server-only (studio/club/tests/stadiumdoors.luau checks the two agree)
--   StadiumDoorNames.Side, .Track       -- the values of a leaf's Side (Left -1, Right 1) and Track (Outer 1, Inner 2)
--   StadiumDoorNames.Folder             -- ReplicatedStorage's folder of the doors' state, made by the door server
--                                       -- (StadiumDoorState): one Configuration per entrance, named by its Entrance
--   StadiumDoorNames.State              -- that Configuration's attributes: Motion (one of Motion), From (the fraction
--                                       -- open at Start), Start (workspace:GetServerTimeNow() when the motion began)
--                                       -- and Centre (Vector3, the centre of the entrance's leaves' closed pivots)
--   StadiumDoorNames.Motion             -- the motions: Opening (towards open) and Closing (towards shut)
--   StadiumDoorNames.Class              -- the classes the door scripts make or look for
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumDoorNames. Mirror of studio/club/client/StadiumDoorNames.luau in
-- the project folder.

return table.freeze({
	Leaf = "DoorLeaf",
	Tag = "SeoulStadiumDoorLeaf",
	Attr = table.freeze({
		Entrance = "Entrance",
		Side = "Side",
		Track = "Track",
		OpenPivot = "OpenPivot",
		ClosedPivot = "ClosedPivot",
	}),
	Side = table.freeze({ Left = -1, Right = 1 }),
	Track = table.freeze({ Outer = 1, Inner = 2 }),
	Folder = "StadiumDoors",
	State = table.freeze({
		Motion = "DoorMotion",
		From = "DoorFrom",
		Start = "DoorStart",
		Centre = "DoorCentre",
	}),
	Motion = table.freeze({
		Opening = "Opening",
		Closing = "Closing",
	}),
	Class = table.freeze({
		Folder = "Folder",
		Configuration = "Configuration",
		Model = "Model",
	}),
})
