--!strict
-- ======== brief 34: the city screens on the skyline towers (docs/detail-notes/b5-features-design.md item 18) ========
-- Each screen (studio/context's CityScreens, at ContextPlan.SCREENS' rectangles) is a dark LED backing inside a closed
-- trim frame in its tower's own finish, standing off the tower's face past its slab edges. The screen client draws on
-- the backing's Front face (BuildNames.CityScreens); the build gives it no light and no SurfaceGui.
-- Kit.CityScreen's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself: they set Kit.CityScreen and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitCityScreen)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitCityScreen (studio/build/KitCityScreen.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitCityScreen. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitCityScreen.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }

return function(Kit: Kit)
	Kit.CityScreen = {
		-- the unlit backing: matte black, a built-in material
		Backing = Kit.Palette.Hood,
		-- the frame members: width in the face plane and depth out from the face
		Frame = 1,
		Depth = 1,
		-- the backing's front face sits this far behind the frame's front face, a reveal seen from afar
		Inset = 0.25,
	}
end
