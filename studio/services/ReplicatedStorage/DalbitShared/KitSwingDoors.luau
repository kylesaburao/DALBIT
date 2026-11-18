--!strict
-- the swing doors' prompt (Walls.swing builds each with a ProximityPrompt and a clone of the DoorSwing template): its
-- words, which ServerScriptService.DoorWords sets on every swing door at run start, so a built door shows them without
-- a rebuild
-- Kit sets Kit.SwingDoors to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitSwingDoors)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitSwingDoors (studio/build/KitSwingDoors.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitSwingDoors. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitSwingDoors.luau in the project folder.

return function()
	-- Kit.SwingDoors's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.SwingDoors = {
		ActionText = "OPEN",
		ScriptName = "DoorSwing", -- the template's name (studio/build/Build/DoorSwing.server.luau), its clone's in each door
	}
	return Kit.SwingDoors
end
