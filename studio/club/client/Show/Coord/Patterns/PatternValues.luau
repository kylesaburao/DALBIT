--!strict
-- PatternValues: the values a pattern's build function takes (brief 85 item 13), so every pattern module is built from
-- the same record and none reads Kit itself. PatternValues.fromKit fills it: the venue ids from
-- Kit.ShowVenues, the bar and the phrase from Kit.ClubLife, the steps and the shortest REDUCE MOTION fade from
-- Kit.ShowCoord.Grid and the landing light's two brightness values from Kit.ShowCoord.Landing.
--   Values.eclipse, Values.hanmadang   the venue ids a pattern's venue plans are keyed by (a Kit.ShowVenues entry's Id)
--   Values.stepBeats                   beats in the finest step, a sixteenth (Kit.ShowCoord.Grid.StepBeats)
--   Values.barBeats                    beats in a bar (Kit.ClubLife.BarBeats); every rate in a pattern is a fraction of it
--   Values.phraseBeats                 beats in an 8-bar phrase (Kit.ClubLife.PhraseBeats): REDUCE MOTION's colour swap
--   Values.reduceFadeBeats             beats a REDUCE MOTION level fade takes at the least (Kit.ShowCoord.Grid)
--   Values.landing                     Kit.ShowCoord.Landing's Brightness and BrightnessMax
--   Values.canopyFar                   CANOPY's far-end heights in studs, Kit.LaserEngine.Shapes.Room.Coord.CanopySheet's
--                                      FarLow and FarHigh (the figure's range) and FarHeld (REDUCE MOTION's height)
--   PatternValues.fromKit(kit) -> Values
--     the record from Kit (its ShowVenues, ClubLife, ShowCoord and LaserEngine tables, as KitInput names them)
-- Pure: no Roblox API, no Kit module (the table is passed in). Test: studio/club/tests/show/coord_pattern_kickwave.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.PatternValues. Mirror of
-- studio/club/client/Show/Coord/Patterns/PatternValues.luau.
export type Values = {
	eclipse: string,
	hanmadang: string,
	stepBeats: number,
	barBeats: number,
	phraseBeats: number,
	reduceFadeBeats: number,
	landing: { Brightness: number, BrightnessMax: number },
	canopyFar: { FarLow: number, FarHigh: number, FarHeld: number },
}

-- the Kit tables fromKit reads
export type KitInput = {
	ShowVenues: { eclipse: { Id: string }, hanmadang: { Id: string } },
	ClubLife: { BarBeats: number, PhraseBeats: number },
	ShowCoord: {
		Grid: { StepBeats: number, ReduceFadeBeats: number },
		Landing: { Brightness: number, BrightnessMax: number },
	},
	LaserEngine: {
		Shapes: { Room: { Coord: { CanopySheet: { FarLow: number, FarHigh: number, FarHeld: number } } } },
	},
}

local PatternValues = {}

function PatternValues.fromKit(kit: KitInput): Values
	local landing = kit.ShowCoord.Landing
	local sheet = kit.LaserEngine.Shapes.Room.Coord.CanopySheet
	return {
		eclipse = kit.ShowVenues.eclipse.Id,
		hanmadang = kit.ShowVenues.hanmadang.Id,
		stepBeats = kit.ShowCoord.Grid.StepBeats,
		barBeats = kit.ClubLife.BarBeats,
		phraseBeats = kit.ClubLife.PhraseBeats,
		reduceFadeBeats = kit.ShowCoord.Grid.ReduceFadeBeats,
		landing = { Brightness = landing.Brightness, BrightnessMax = landing.BrightnessMax },
		canopyFar = { FarLow = sheet.FarLow, FarHigh = sheet.FarHigh, FarHeld = sheet.FarHeld },
	}
end

return table.freeze(PatternValues)
