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
}
export type Venue = { track: string, index: number, cases: { [string]: Case } }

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
		cases = {
			[CASE.Runway] = { pattern = "runway", seekS = 0, startS = 0.102, endS = 14.537, beatS = 0.451 },
			[CASE.Carousel] = {
				pattern = "carousel",
				variant = "ROUND",
				seekS = 12.733,
				startS = 14.537,
				endS = 28.972,
				beatS = 0.451,
			},
			[CASE.KickWave] = {
				pattern = "kick_wave",
				variant = "BOUNCE",
				seekS = 27.168,
				startS = 28.972,
				endS = 43.408,
				beatS = 0.451,
			},
			[CASE.RiserBurst] = {
				pattern = "riser",
				thenPattern = "burst",
				seekS = 99.344,
				startS = 88.518,
				endS = 117.388,
				dropS = 102.953,
				beatS = 0.451,
			},
			[CASE.Canopy] = { pattern = "canopy", seekS = 70.474, startS = 72.278, endS = 88.518, beatS = 0.451 },
		},
	},
	hanmadang = {
		track = "StadiumPeakTimeTechno",
		index = 8,
		cases = {
			[CASE.Runway] = { pattern = "runway", seekS = 0, startS = 1.241, endS = 16.011, beatS = 0.462 },
			[CASE.Carousel] = {
				pattern = "carousel",
				variant = "OPPOSITES",
				seekS = 30.78,
				startS = 32.627,
				endS = 47.396,
				beatS = 0.462,
			},
			[CASE.KickWave] = {
				pattern = "kick_wave",
				variant = "OUT",
				seekS = 45.55,
				startS = 47.396,
				endS = 62.166,
				beatS = 0.462,
			},
			[CASE.RiserBurst] = {
				pattern = "riser",
				thenPattern = "burst",
				seekS = 154.476,
				startS = 150.783,
				endS = 172.938,
				dropS = 158.168,
				beatS = 0.462,
			},
			[CASE.Canopy] = { pattern = "canopy", seekS = 119.398, startS = 121.244, endS = 136.014, beatS = 0.462 },
		},
	},
}

local PlayKitRecipeCoordData = {}

function PlayKitRecipeCoordData.seconds(x: number): number
	return math.floor(x * MS_PER_S + HALF) / MS_PER_S
end

PlayKitRecipeCoordData.Case = CASE
PlayKitRecipeCoordData.Cases = CASES
PlayKitRecipeCoordData.Venues = VENUES

return table.freeze(PlayKitRecipeCoordData)
