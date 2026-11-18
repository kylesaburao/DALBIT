--!strict
-- The food loop's grills (phase 6b1, brief 22 item 7; docs/detail-notes/6b/interfaces.md): the names the Build gives a
-- grill Part and the food runtime (ServerScriptService.DalbitFood: Tables, Setting) reads. A grill is a Part tagged Tag,
-- its top face the cooking plane; the Build makes the communal trench's sections such Parts (Zones.Lower.Communal).
-- Kit sets Kit.Grills to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitGrills)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitGrills (studio/build/KitGrills.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitGrills. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitGrills.luau in the project folder.

return function()
	-- Kit.Grills's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.Grills = {
		Tag = "DalbitGrill", -- CollectionService tag on every grill Part
		Key = "GrillKey", -- attribute: the grill's key, unique in the house
		Size = "GrillSize", -- attribute: its size class (a key of the runtime's grill capacities)
		TabletAt = "TabletAt", -- attribute (a CFrame): its tablet's foot centre on the counter top, turned as the
		-- diners it serves face (the tablet's screen tips back toward them)
		SettingOf = "SettingOf", -- attribute on a piece of an empty setting: the GrillKey whose setting it is
		Seats = "Seats", -- the ObjectValue on a grill Part naming the Folder of its seats
		SeatList = "SeatList", -- that Folder's name (under the Part): one ObjectValue per Seat
		Communal = { Key = "Communal_", Size = "Trench" }, -- the trench's sections: keys Communal_<i> west to east, size
	}
	return Kit.Grills
end
