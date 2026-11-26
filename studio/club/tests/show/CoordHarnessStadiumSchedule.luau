--!strict
-- The stadium coordination harness's schedule (brief 85 round 2; not a suite): when each pattern run and stage plays on
-- the world's track, so a suite picks its windows from the pattern's own stage times rather than fixed seconds. It reads
-- the slot's resolver as CoordVenue binds it (CoordVenueOrders.resolver over the handle's patterns, bound orders and
-- counts, the track's playlist place) on the track's laser engine and song grid (LaserHost.engine, SongGrid.fromEngine),
-- a resolver of its own, so the world's is never stepped. It picks windows only: no verdict reads it.
--   CoordHarnessStadiumSchedule.of(world) -> Schedule, after the world's first frame (the slot bound to the track)
--   Schedule.runs: each run in song order: { pattern, variant, reversed, held, startBeat, endBeat, startT, endT,
--     stages = { { stage, beat, t } } } (t the song seconds of a beat, BeatMap.timeAt)
--   Schedule.first(pattern, stage?) -> Run?: the first run of the pattern (with stage, the first run reaching it)
--   Schedule.timeAt(beat) -> number
local BeatMap = require("../../client/Show/BeatMap")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local CoordVenueOrders = require("../../client/CoordVenueOrders")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local RoomTypes = require("../../client/Show/RoomTypes")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local TrackData = require("../../client/Show/TrackData")
local CoordHarnessStadiumWorld = require("./CoordHarnessStadiumWorld")

export type Stage = { stage: number, beat: number, t: number }
export type Run = {
	pattern: string,
	variant: string?,
	reversed: boolean,
	held: boolean,
	startBeat: number,
	endBeat: number,
	startT: number,
	endT: number,
	stages: { Stage },
}
export type Schedule = {
	runs: { Run },
	first: (pattern: string, stage: number?) -> Run?,
	timeAt: (beat: number) -> number,
	map: BeatMap.BeatMap,
}

local CoordHarnessStadiumSchedule = {}

-- the track's 0-based place in the venue's Kit playlists (CoordVenue's)
local function playlistIndex(Kit: any, venue: any, key: string): number
	for _, list in { Kit.Sound.Playlists[venue.Lists.Club], Kit.Sound.Party[venue.Lists.Hard] } do
		local at = if list ~= nil then table.find(list, key) else nil
		if at ~= nil then
			return at - 1
		end
	end
	return 0
end

function CoordHarnessStadiumSchedule.of(world: CoordHarnessStadiumWorld.World): Schedule
	local Kit = world.kit
	local h = world.show.coord
	assert(h ~= nil and h.bound ~= nil, "CoordHarnessStadiumSchedule: the slot is bound after the world's first frame")
	local key: string = world.music:GetAttribute(world.trackAttr)
	local engine, map = LaserHost.engine(world.show.room.laserHost, key, TrackData[key])
	assert(engine ~= nil and map ~= nil, "CoordHarnessStadiumSchedule: the track has a laser engine")
	local beats: BeatMap.BeatMap = map
	local stepBeats = Kit.ShowCoord.Grid.StepBeats
	local grid = SongGrid.fromEngine(engine, {
		BarBeats = Kit.ClubLife.BarBeats,
		PhraseBeats = Kit.ClubLife.PhraseBeats,
		StepBeats = stepBeats,
	})
	assert(grid.ok, "CoordHarnessStadiumSchedule: the track's song grid")
	local r = CoordVenueOrders.resolver({
		venue = world.venueId,
		patterns = h.patterns,
		orders = h.bound.orders,
		counts = h.bound.counts,
		barBeats = Kit.ClubLife.BarBeats,
		stepBeats = stepBeats,
		trackIndex = playlistIndex(Kit, Kit.ShowVenues[world.venueId], key),
	})
	local function timeAt(beat: number): number
		return BeatMap.timeAt(beats, beat) or 0
	end
	local runs: { Run } = {}
	local sample: RoomTypes.BeatSample =
		{ beat = 0, beatIndex = 0, phase = 0, bar = 0, beatInBar = 0, barPhase = 0, period = 0, phrase = 0 }
	local pos = SongGrid.newPos()
	local current: Run? = nil
	local beat = beats.firstBeat
	local lastBeat = beats.firstBeat + #beats.times - 1
	while beat < lastBeat do
		sample.beat = beat
		local frame = if SongGrid.at(grid.value, sample, pos) then CoordResolve.frame(r, pos, false) else nil
		local run = pos.run
		if frame ~= nil and run ~= nil then
			if current == nil or current.startBeat ~= run.startBeat or current.pattern ~= frame.pattern then
				local fresh: Run = {
					pattern = frame.pattern,
					variant = frame.variant,
					reversed = run.reversed,
					held = run.held,
					startBeat = run.startBeat,
					endBeat = run.endBeat,
					startT = timeAt(run.startBeat),
					endT = timeAt(run.endBeat),
					stages = {},
				}
				table.insert(runs, fresh)
				current = fresh
			end
			local open: Run = current :: Run
			local last = open.stages[#open.stages]
			if last == nil or last.stage ~= frame.stage then
				table.insert(open.stages, { stage = frame.stage, beat = beat, t = timeAt(beat) })
			end
		else
			current = nil
		end
		beat += stepBeats
	end
	local function first(pattern: string, stage: number?): Run?
		for _, run in runs do
			if run.pattern == pattern then
				if stage == nil then
					return run
				end
				for _, s in run.stages do
					if s.stage == stage then
						return run
					end
				end
			end
		end
		return nil
	end
	return { runs = runs, first = first, timeAt = timeAt, map = beats }
end

return table.freeze(CoordHarnessStadiumSchedule)
