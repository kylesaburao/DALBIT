--!strict
-- The beat lock on a client (brief 61 item 242): a dancer's looped dance, played from a Music record, kept on the beat
-- of the music this client hears in the body's venue, as the server's crowd lock (DanceCrowd.lock) kept it before.
-- Pure: DanceTempo (its base, heard and steerHeard) is passed in, so the offline test drives it with a stand-in.
--   NpcAnimLock.new(tempo) -> Lock         -- the lock over DanceTempo
--   lock(track, rec, heard?) -> boolean    -- steers track (rec's) toward its place on the heard beat and true; false
--                                          -- (the caller sets the speed) for a one-shot, a record whose name is no
--                                          -- DanceTempo dance, no heard music, a paused song or a track with no bpm.
--                                          -- On the song's own speed: the shared beat (heard.grid) or the cue map's
--                                          -- (bpm and downbeat), steerHeard on heard.seconds. Under another speed (a
--                                          -- player DJ's deck): DanceTempo.heard's tempo, seconds and beat, the cue
--                                          -- map's beat made a grid from its downbeat. The record's lag is in song
--                                          -- seconds; steerHeard takes real ones, so it is passed over the speed. A
--                                          -- speed that is no positive number is taken as the song's own. The tempoed
--                                          -- beat is made once per Heard (VenueHeard.read gives one a venue a frame)
-- Heard: what VenueHeard.read gives (the fields read here); Grid: DanceTempo.Grid.
-- ModuleScript at ReplicatedStorage.DalbitNpcs.NpcAnimLock. Tested by studio/npc/tests/npcanimrun.luau.

local NpcAnimLock = {}

local SECONDS_A_MINUTE = 60 -- a BPM's minute

export type Grid = { bpm: number, at: (seconds: number) -> number? }

export type Heard = {
	key: string,
	seconds: number,
	speed: number,
	paused: boolean,
	bpm: number?,
	downbeat: number,
	grid: Grid?,
	hyped: boolean,
}

-- the record fields read here (NpcAnimRecord.Record's)
export type Rec = { name: string?, looped: boolean, lag: number?, [string]: any }

export type Tempo = {
	base: (name: string) -> number?,
	heard: (seconds: number?, song: Grid, speed: number) -> (number, number?, Grid),
	steerHeard: (
		track: AnimationTrack,
		name: string,
		bpm: number?,
		seconds: number?,
		grid: Grid?,
		downbeat: number,
		hyped: boolean,
		lag: number?
	) -> (),
}

export type Lock = (track: AnimationTrack, rec: Rec, heard: Heard?) -> boolean

-- the cue map's beat as a grid: beats since the downbeat at bpm
local function cueGrid(bpm: number, downbeat: number): Grid
	return {
		bpm = bpm,
		at = function(seconds: number): number?
			return (seconds - downbeat) * bpm / SECONDS_A_MINUTE
		end,
	}
end

-- whether speed is a song speed the heard maths takes (a positive finite number other than 1)
local function bent(speed: number): boolean
	return speed ~= 1 and speed > 0 and speed < math.huge
end

function NpcAnimLock.new(tempo: Tempo): Lock
	-- the last heard music made tempoed (one per venue a frame, not one per dancer)
	local last: Heard? = nil
	local lastBpm, lastSeconds, lastGrid = 0, nil :: number?, nil :: Grid?
	return function(track: AnimationTrack, rec: Rec, heard: Heard?): boolean
		local name = rec.name
		if heard == nil or heard.paused or not rec.looped or name == nil or tempo.base(name) == nil then
			return false
		end
		local grid = heard.grid
		local songBpm = if grid ~= nil then grid.bpm else heard.bpm
		if songBpm == nil then
			return false
		end
		local speed = heard.speed
		if not bent(speed) then
			tempo.steerHeard(track, name, songBpm, heard.seconds, grid, heard.downbeat, heard.hyped, rec.lag)
			return true
		end
		if heard ~= last then
			local song = if grid ~= nil then grid else cueGrid(songBpm, heard.downbeat)
			lastBpm, lastSeconds, lastGrid = tempo.heard(heard.seconds, song, speed)
			last = heard
		end
		local lag = rec.lag
		tempo.steerHeard(
			track,
			name,
			lastBpm,
			lastSeconds,
			lastGrid,
			0,
			heard.hyped,
			if lag ~= nil then lag / speed else nil
		)
		return true
	end
end

return table.freeze(NpcAnimLock)
