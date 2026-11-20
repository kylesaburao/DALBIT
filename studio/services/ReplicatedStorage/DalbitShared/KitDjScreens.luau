--!strict
-- The DJ screens' level meter and waveform (brief 46 item 55, studio/club/client/DjScreens.client.luau; the rules are
-- DjScreenLevels'). Read by that client alone, no Build. Spacing is the house's, in the screens' SurfaceGui px.
-- Kit.DjScreens's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself: they set Kit.DjScreens and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitDjScreens)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitDjScreens (studio/build/KitDjScreens.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitDjScreens. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitDjScreens.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }

return function(Kit: Kit)
	Kit.DjScreens = {
		Near = 60, -- studs from the camera within which a screen shows: the booth from the floor before it, not the room
		Scan = 0.5, -- seconds between the checks of which screens are near
		Stadium = Kit.ShowVenues.hanmadang.Id, -- the venue of the stadium's screens
		CanvasHeight = 16 * Kit.Display.Unit, -- px of a screen's SurfaceGui across its short side; the long side keeps its shape
		Margin = Kit.Display.Unit, -- px from the screen's edge to its section
		Padding = Kit.Display.TrackPadding, -- px inside the section, round the row of bars
		BarGap = Kit.Display.Hairline, -- px between bars
		MeterBars = 16, -- the level meter's bars, lit out from the row's centre in pairs
		WaveBars = 24, -- the waveform's bars
		WaveSteps = 6, -- the heights a waveform bar steps through
		ColumnsPerBeat = 4, -- waveform columns a beat: how fast the row scrolls
		Rest = 0.125, -- the meter's level (a share of its row) a pulse falls to
		Top = 0.875, -- its highest level at full energy: below 1, so a pulse never fills the row
		EnergyBase = 0.4, -- the share of its height a pulse and a waveform bar keep at no energy
		Decay = 0.35, -- the share of a pulse (of a beat, on the waveform) in which the level falls by e
		Steady = 0.5, -- with reduce motion, the level between Rest and the energy's peak where the meter holds
		WaveJitter = 0.5, -- the share of a waveform bar's height drawn at random, the rest the beat's shape
	}
	assert(
		Kit.DjScreens.CanvasHeight > 2 * (Kit.DjScreens.Margin + Kit.DjScreens.Padding),
		"Kit.DjScreens: a screen's margin and padding leave no room for its row"
	)
	assert(Kit.DjScreens.Top < 1, "Kit.DjScreens.Top: a pulse may not fill the meter's row")
end
