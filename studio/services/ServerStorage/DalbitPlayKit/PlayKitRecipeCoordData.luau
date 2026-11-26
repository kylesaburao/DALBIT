--!strict
-- The coordinated-firing play recipes' data (brief 85, PlayKitRecipesCoord): the one committed track each venue plays and,
-- per case, where the recipe seeks it and what the pattern slot should show there. The times are computed offline from
-- SongGrid on the track's real analysis (TrackData, SectionMap.compile over Kit.LaserEngine.Sections, Kit.ClubLife's bar
-- and phrase) and BeatMap.timeAt, rounded by PlayKitRecipeCoordData.seconds, and recomputed by
-- studio/club/tests/show/coord_play_recipe.luau, which fails when a track, its map or the pattern pick moves them.
--   PlayKitRecipeCoordData.Case          the case keys: Runway (the first intro run), Carousel (the first main section's
--                                        phrase 1), KickWave (its phrase 2), RiserBurst (the build before the first drop that
--                                        follows one) and Canopy (the first calm section)
--   PlayKitRecipeCoordData.Cases         the case keys in the checklist's order
--   PlayKitRecipeCoordData.Venues[id]    by Kit.ShowVenues' Id: track (the Kit.Sound.Assets key the venue's zone plays), index
--                                        (its 0-based place in the venue's Kit playlist, the club list then the hard list:
--                                        CoordVenue's playlistIndex) and cases[Case]
--   Case fields (seconds into the track unless said)
--     pattern    the CoordPattern attribute the rig shows at the run's start (the pattern's name)
--     variant    the CoordVariant attribute there (nil: the pattern has none)
--     seekS      where the recipe seeks: one bar before the run's start (Runway: 0, the track's start; RiserBurst: two bars
--                before the drop, the checklist's), never before 0
--     startS     the run's first beat; endS its end (the next run's start). RiserBurst's run is the build
--     dropS      RiserBurst only: the drop's downbeat; thenPattern the pattern that follows it
--     beatS      one beat at the run's start (RiserBurst: at the drop's downbeat)
--     toS        where the recipe's window ends: one beat past the last count it asserts reached (the windows test's)
--     want       the counts the recipe asserts, the spec's (Want); white (RiserBurst) the white fixtures by family on the
--                drop's downbeat; hitEndS (RiserBurst) where the hit's white heads end
--   PlayKitRecipeCoordData.Venues[id].noPattern   a live track's opening the slot holds no pattern in (NoPattern)
--   PlayKitRecipeCoordData.seconds(x) -> number   a time rounded to the millisecond, the one rounding every committed time takes
-- Pure Luau: no Roblox API, no Kit. Test: studio/club/tests/show/coord_play_recipe.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipeCoordData. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData.luau.

export type Case = {
	pattern: string,
	variant: string?,
	seekS: number,
	startS: number,
	endS: number,
	dropS: number?,
	thenPattern: string?,
	beatS: number,
	toS: number?,
	hitEndS: number?,
	want: Want?,
	white: { [string]: number }?,
}
-- what a case's recipe asserts, from the pattern data (studio/club/tests/show/coord_recipe_windows.luau): the most heads and
-- beams lit, the second the beams open, the distinct pointer, beam and strobe sets, the most strobes lit before the black
-- beat
-- keyed heads, lasers, opensS, peakSets, laserSets, strobeSets, strobes, landing (the real landing lights at the peak: a
-- light per head lit and each par's own light, ECLIPSE's CANOPY)
export type Want = { [string]: number }
-- a stretch of a live track the slot holds no pattern in, from its first beat to toS (the first pattern's start)
export type NoPattern = { track: string, index: number, toS: number, beatS: number }
export type Venue = { track: string, index: number, cases: { [string]: Case }, noPattern: NoPattern }

local MS_PER_S = 1000
local HALF = 0.5

local CASE = table.freeze({
	Runway = "runway",
	Carousel = "carousel",
	KickWave = "kick_wave",
	RiserBurst = "riser_burst",
	Canopy = "canopy",
})

local CASES: { string } = table.freeze({ CASE.Runway, CASE.Carousel, CASE.KickWave, CASE.RiserBurst, CASE.Canopy })

local VENUES: { [string]: Venue } = {
	eclipse = {
		track = "EclipseIndustrialHeartbeat",
		index = 0,
		noPattern = { track = "EclipseTechnoPulse", index = 3, toS = 11.452, beatS = 0.476 },
		cases = {
			[CASE.Runway] = {
				pattern = "runway",
				seekS = 0,
				startS = 0.102,
				endS = 14.537,
				beatS = 0.451,
				toS = 7.771,
				want = { heads = 12, opensS = 7.32 },
			},
			[CASE.Carousel] = {
				pattern = "carousel",
				variant = "ROUND",
				seekS = 12.733,
				startS = 14.537,
				endS = 28.972,
				beatS = 0.451,
				toS = 16.342,
				want = { heads = 12, lasers = 10, peakSets = 4 },
			},
			[CASE.KickWave] = {
				pattern = "kick_wave",
				variant = "BOUNCE",
				seekS = 27.168,
				startS = 28.972,
				endS = 43.408,
				beatS = 0.451,
				toS = 30.1,
				want = { lasers = 16, laserSets = 4 },
			},
			[CASE.RiserBurst] = {
				pattern = "riser",
				thenPattern = "burst",
				seekS = 99.344,
				startS = 88.518,
				endS = 117.388,
				dropS = 102.953,
				beatS = 0.451,
				hitEndS = 103.178,
				want = { strobes = 6 },
				white = { heads = 12, lasers = 24, strobes = 6 },
			},
			[CASE.Canopy] = {
				pattern = "canopy",
				seekS = 70.474,
				startS = 72.278,
				endS = 88.518,
				beatS = 0.451,
				toS = 74.308,
				want = { heads = 12, lasers = 20, strobeSets = 5, landing = 16 },
			},
		},
	},
	hanmadang = {
		track = "StadiumPeakTimeTechno",
		index = 8,
		noPattern = { track = "StadiumTribalTechno", index = 9, toS = 15.017, beatS = 0.458 },
		cases = {
			[CASE.Runway] = {
				pattern = "runway",
				seekS = 0,
				startS = 1.241,
				endS = 16.011,
				beatS = 0.462,
				toS = 9.088,
				want = { heads = 72, opensS = 8.626 },
			},
			[CASE.Carousel] = {
				pattern = "carousel",
				variant = "OPPOSITES",
				seekS = 30.78,
				startS = 32.627,
				endS = 47.396,
				beatS = 0.462,
				toS = 47.396,
				want = { heads = 72, lasers = 32, peakSets = 4 },
			},
			[CASE.KickWave] = {
				pattern = "kick_wave",
				variant = "OUT",
				seekS = 45.55,
				startS = 47.396,
				endS = 62.166,
				beatS = 0.462,
				toS = 62.166,
				want = { lasers = 28, laserSets = 4 },
			},
			[CASE.RiserBurst] = {
				pattern = "riser",
				thenPattern = "burst",
				seekS = 154.476,
				startS = 150.783,
				endS = 172.938,
				dropS = 158.168,
				beatS = 0.462,
				hitEndS = 158.399,
				want = { strobes = 24 },
				white = { heads = 72, lasers = 40, strobes = 24 },
			},
			[CASE.Canopy] = {
				pattern = "canopy",
				seekS = 119.398,
				startS = 121.244,
				endS = 136.014,
				beatS = 0.462,
				toS = 125.168,
				want = { heads = 72, lasers = 24, strobeSets = 8 },
			},
		},
	},
}

local PlayKitRecipeCoordData = {}

function PlayKitRecipeCoordData.seconds(x: number): number
	return math.floor(x * MS_PER_S + HALF) / MS_PER_S
end

-- the most a committed time is off its exact second: half a millisecond
PlayKitRecipeCoordData.Rounding = HALF / MS_PER_S
PlayKitRecipeCoordData.Case = CASE
PlayKitRecipeCoordData.Cases = CASES
PlayKitRecipeCoordData.Venues = VENUES

return table.freeze(PlayKitRecipeCoordData)
