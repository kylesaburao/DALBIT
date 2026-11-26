--!strict
-- Runtime gates (ProximityGate, README section 13): how often and how near a client script that runs every frame
-- decides its work is out of sight. Read by the client scripts at Play only; no Build constructor reads them, so
-- they are not stamped on any script. Starting values, confirmed in Play.
-- Kit sets Kit.ClientGate to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitClientGate)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitClientGate (studio/build/KitClientGate.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitClientGate. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitClientGate.luau in the project folder.

return function()
	-- Kit.ClientGate's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.ClientGate = {
		-- Build.Ambient: seconds between its re-sorts of which tracked pieces are within Kit.Motion.Range of the camera
		-- (a piece enters or leaves its motion at most this late; the pieces in range still step every frame)
		Ambient = { ScanInterval = 0.25 },
		-- Build.ClubRig (the light rig and its VIP inlay): the rig steps every frame while the camera is within Margin
		-- studs of the rig's bounding box, and stops once it is Hysteresis studs beyond that; the check runs every
		-- Interval seconds. Margin covers the vestibule, the door's leak and the glass, so the lights are already
		-- running when the player reaches the door
		ClubRig = { Margin = 80, Hysteresis = 20, Interval = 0.5 },
		-- RaveRig's sessions (RigSight over the rig's bounding box; RigSession hands a session back while the camera is out of
		-- sight): ECLIPSE's session reads ClubRig's entry above, so it and ClubRig sleep and wake at the same distances, and
		-- it also sleeps while ClubRig does (the rig's BuildNames.Rig.Dormant attribute). The Seoul stadium's session, a rig
		-- with no ClubRig script, reads Stadium: Margin is wider, as the wall's LED runs and the cones' shafts are seen from
		-- the plaza and the street beyond the bowl
		Stadium = { Margin = 400, Hysteresis = 50, Interval = 0.5 },
		-- the rigs' render steps (brief 85 renderer contract (a) clause 6): each rig session (RigSession; its step's name
		-- SessionStep followed by its venue id) runs SessionAfter after Enum.RenderPriority.Camera, and ECLIPSE's ClubRig
		-- frame (RigStep) and its VIP inlay (InlayStep) RigAfter after it, so ClubRig renders the bus its session wrote
		-- that frame. Both sit past the camera's own steps (Kit.Tipsy's RenderApply and the shakes' one after it)
		Render = {
			SessionStep = "DalbitRigSession",
			RigStep = "DalbitClubRig",
			InlayStep = "DalbitClubRigInlay",
			SessionAfter = 3,
			RigAfter = 4,
		},
	}
	return Kit.ClientGate
end
