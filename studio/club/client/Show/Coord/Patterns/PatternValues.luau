--!strict
-- PatternValues: the values a pattern's build function takes (brief 85 item 13), so every pattern module is built from
-- the same record and none reads Kit itself. The caller fills it from Kit: the venue ids from Kit.ShowVenues, the bar and
-- the phrase from Kit.ClubLife, the shortest REDUCE MOTION fade from Kit.ShowCoord.Grid and the landing light's two
-- brightness values from Kit.ShowCoord.Landing.
--   Values.eclipse, Values.hanmadang   the venue ids a pattern's venue plans are keyed by (a Kit.ShowVenues entry's Id)
--   Values.barBeats                    beats in a bar (Kit.ClubLife.BarBeats); every rate in a pattern is a fraction of it
--   Values.phraseBeats                 beats in an 8-bar phrase (Kit.ClubLife.PhraseBeats): REDUCE MOTION's colour swap
--   Values.reduceFadeBeats             beats a REDUCE MOTION level fade takes at the least (Kit.ShowCoord.Grid)
--   Values.landing                     Kit.ShowCoord.Landing's Brightness and BrightnessMax
-- Pure: types only. Test: studio/club/tests/show/coord_pattern_kickwave.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.PatternValues. Mirror of
-- studio/club/client/Show/Coord/Patterns/PatternValues.luau.
export type Values = {
	eclipse: string,
	hanmadang: string,
	barBeats: number,
	phraseBeats: number,
	reduceFadeBeats: number,
	landing: { Brightness: number, BrightnessMax: number },
}

return table.freeze({})
