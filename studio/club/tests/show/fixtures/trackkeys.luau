--!strict
-- A hand-kept test fixture: studio/club/tests/show/trackcues.luau checks the cues of each track it lists. It holds
-- the Kit.Sound.Assets keys ECLIPSE plays (Kit.Sound.Playlists.Eclipse, then Kit.Sound.Party.Eclipse), and
-- Kit.ClubLife's BarBeats and PhraseBeats.
local data = {
	keys = {
		"MusicEclipse",
		"EclipseDarkTechno",
		"EclipseDarkHouse",
		"EclipseTechnoPulse",
		"EclipseMinimalTechno",
		"EclipseIndustrialHeartbeat",
		"EclipseGravityPulse",
		"EclipseDarkMatter",
		"EclipseAcidWasteland",
		"EclipseHardstyle",
	},
	barBeats = 4,
	phraseBeats = 32,
}

return table.freeze(data)
