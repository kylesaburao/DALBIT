--!strict
-- The stadium's dark-glass sliding doors at the Arrival, the doored exits and the three tower joints (GalleryA, B and C
-- with Exits 03/04, 07/08 and 11/12) (brief 65 answer 1; the leaves are the Rust Stadium's, SeoulNames.StadiumDoors):
-- shut by default, open while a player or a crowd NPC is near
-- (ReplicatedStorage.DalbitClub.StadiumDoorRules). The server steps each entrance's door and publishes its motion
-- (ServerScriptService.DalbitClub.StadiumDoorState); each client slides the leaves (StadiumDoorClient). No Build or
-- context constructor reads it.
-- Kit sets Kit.StadiumDoors to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitStadiumDoors)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitStadiumDoors (studio/build/KitStadiumDoors.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitStadiumDoors. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitStadiumDoors.luau in the project folder.

return function()
	-- Kit.StadiumDoors's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.StadiumDoors = {
		-- studs from an entrance's centre (its leaves' closed pivots) within which a player or a crowd NPC holds its doors
		-- open: wide enough that a player sprinting in at the Arrival's edge, the last place its leaves clear, still has more
		-- than Duration, a Scan and a round trip to go when the radius first takes it in
		Radius = 40,
		Duration = 1, -- seconds a door takes from shut to fully open, and back
		HoldMargin = 1.5, -- seconds a door stays open after its approach clears, so it never shuts on someone's heels
		Scan = 0.1, -- seconds between the server's looks at the players near each entrance
	}
	return Kit.StadiumDoors
end
