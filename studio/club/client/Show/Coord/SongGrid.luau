--!strict
-- SongGrid: the one song read every fixture type of the coordination layer follows (brief 85 item 1; round 2 item 11:
-- the shared read only, today's head scenes, cone looks, strobes and halo keep their own cue paths until a pattern takes
-- their section over). It composes the owners and copies none of them: the bars and sections are the lasers' section map
-- (Show/Laser/SectionMap, the one LaserHost's engine holds), each bar's kind is LaserScore.phaseOf's, and a frame's beat
-- and period are Show/Beat's sample, so there is one drop downbeat for the whole rig.
--
-- A track's runs (CoordTypes.SongRun), cut on bar lines, by precedence, highest first:
--   1. the outro: the track's last phrase (Kit.ClubLife.PhraseBeats) plays CoordNames.Section.Outro, reversed, whatever
--      the map names there; a section the outro line falls inside is cut on it, and a build or drop that would start
--      inside it does not play;
--   2. builds and drops always play, whatever their length;
--   3. phrases count from a section's first bar; an intro, main or breakdown section shorter than a phrase does not start
--      its own run (held: the look before it holds, or the base look when there is none), and a section's leftover bars
--      past its last whole phrase carry on the run of the phrase before them to the section line.
-- Between (the pickup before the first downbeat) holds the outro's last frame.
--
-- API:
--   SongGrid.build(map, params) -> Outcome<Grid>
--     the frozen runs of a track's SectionMap.Map; InvalidInput for params that aren't whole positive beats
--   SongGrid.newPos() -> SongPos
--     a zeroed frame record for at to fill
--   SongGrid.at(grid, sample, out) -> boolean
--     fills out at the beat of a Beat.sample (its beat and period): the run holding it and where in the run; false with
--     out.run nil off the track's bars. Allocates nothing
-- Params: Kit.ClubLife.BarBeats and PhraseBeats, Kit.ShowCoord.Grid.StepBeats.
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_songgrid.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.SongGrid. Mirror of studio/club/client/Show/Coord/SongGrid.luau.
local CoordStub = require("./CoordStub")
local CoordTypes = require("./CoordTypes")
local RoomTypes = require("../RoomTypes")
local SectionMap = require("../Laser/SectionMap")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type SongRun = CoordTypes.SongRun
type SongPos = CoordTypes.SongPos

-- Kit.ClubLife.BarBeats and PhraseBeats, Kit.ShowCoord.Grid.StepBeats
export type Params = { BarBeats: number, PhraseBeats: number, StepBeats: number }

-- a track's runs in time order, with their start beats for a binary search, over the map they came from
export type Grid = { map: SectionMap.Map, runs: { SongRun }, starts: { number }, params: Params }

local SongGrid = {}

function SongGrid.build(map: SectionMap.Map, params: Params): Outcome<Grid>
	return CoordStub.notBuilt(map, params)
end

function SongGrid.newPos(): SongPos
	return { beat = 0, bar = 0, beatInBar = 0, step = 0, beatsIn = 0, period = 0, run = nil }
end

function SongGrid.at(grid: Grid, sample: RoomTypes.BeatSample, out: SongPos): boolean
	return CoordStub.notBuilt(grid, sample, out)
end

return table.freeze(SongGrid)
