--!strict
-- The hall's light fixtures that follow the player mix (brief 61 items 130 and 131; docs/detail-notes/61/hall-lights.md):
-- a wash in the booth's kick recess, a lit line along each inner kerb in segments, and cans in the soffit. Build builds
-- them at Rest (the share of a fixture's Kit.Light brightness) and StripRest (a strip's transparency); the client
-- HallPulse drives the same fixtures and reads those two from here. It finds them by Names: a part by name, a light by
-- Kit.Light's key, a kerb segment's order by its Segment attribute (1 nearest the booth), the hanji field's panels by
-- the attribute Names.Panel on the part. The cans' and the segments' places are derived from Plan's channels, console
-- and soffit with these pitches.
-- Kit sets Kit.HallLights to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitHallLights)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitHallLights (studio/build/KitHallLights.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitHallLights. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitHallLights.luau in the project folder.

return function()
	-- Kit.HallLights's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.HallLights = {
		Rest = 0.4,
		StripRest = 0.6,
		WashInset = 1, -- the wash strip in from the console's ends
		WashLip = 0.1, -- the wash strip's top under the block above the kick: its height is KICK_H less this
		WashT = 0.05, -- the strip's depth against the kick face
		WashCarriers = 2, -- hidden carriers, each with one light, spread along the strip
		WashTilt = 30, -- degrees down from horizontal
		KerbSegments = 8, -- along each inner kerb, from the first to the last of Plan.CHANNEL_CUBE_Y
		KerbGap = 0, -- between a kerb's neighbouring segments: none, so the strip reads as one line
		KerbT = 0.05, -- a segment's depth proud of the kerb face
		CanCols = 3,
		CanRows = 2,
		CanPitch = 16,
		CanY0 = 16, -- the grid about the console's axis; the first row's y
		CanR = 0.6,
		CanDepth = 0.6,
		CanServiceClear = 4, -- from the nearest ceiling service point (Kit.Detail.SERVICE_ORIGIN and _PITCH grid)
		Names = {
			Model = { Wash = "HallLightsWash", Kerb = "HallLightsKerb", Cans = "HallLightsCans" },
			Part = { Strip = "HallWashStrip", Carrier = "HallWashCarrier", Kerb = "HallKerbStrip", Can = "HallCanBody" },
			Segment = "Segment", -- the kerb strips' attribute: the number, 1 nearest the booth
			Panel = "HallPulsePanel", -- Hall.moonField's panels' attribute (true) in the main floor's hall
		},
	}
	return Kit.HallLights
end
