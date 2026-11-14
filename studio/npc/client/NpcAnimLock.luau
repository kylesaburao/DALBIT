--!strict
-- The beat lock on a client (brief 61 item 242): a dancer's looped dance, played from a Music record, kept on the beat
-- of the music this client hears in the body's venue, as the server's crowd lock (DanceCrowd.lock) kept it before.
-- Pure: DanceTempo (its base, heard and steerHeard) is passed in, so the offline test drives it with a stand-in.
--   NpcAnimLock.new(tempo) -> Lock         -- the lock over DanceTempo
--   NpcAnimLock.songSpeed(heard) -> number -- the song's seconds per real second to play at: heard.speed, or 1 (the song's
--                                          -- own) for a paused song (a stopped deck's PlaybackSpeed carries its BRAKE
--                                          -- wind-down, which the loops do not follow) and for a speed that is no
--                                          -- positive number
--   lock(track, rec, heard?) -> boolean    -- steers track (rec's) toward its place on the heard beat and true; false
--                                          -- (the caller sets the speed) for a one-shot, a record whose name is no
--                                          -- DanceTempo dance, no heard music, a paused song or a track with no bpm.
--                                          -- On the song's own speed: the shared beat (heard.grid) or the cue map's
--                                          -- (bpm and downbeat), steerHeard on heard.seconds. Under another speed (a
--                                          -- player DJ's deck): DanceTempo.heard's tempo, seconds and beat, the cue
--                                          -- map's beat made a grid from its downbeat. The record's lag is in song
--                                          -- seconds; steerHeard takes real ones, so it is passed over the speed. A
--                                          -- speed that is no positive number is taken as the song's own. The tempoed
--                                          -- beat is made once while the fields it is made from stay as they were (the
--                                          -- lock copies them: VenueHeard refills one Heard per venue on every read,
--                                          -- so the table itself is never held)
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

local OWN_SPEED = 1 -- a song at its own speed: song seconds per real second

function NpcAnimLock.songSpeed(heard: Heard): number
	local speed = heard.speed
	if heard.paused or not (speed > 0 and speed < math.huge) then
		return OWN_SPEED
	end
	return speed
end

function NpcAnimLock.new(tempo: Tempo): Lock
	-- the last heard music made tempoed (one per venue a frame, not one per dancer): the song's fields it was made from,
	-- copied, then its tempo, seconds and beat
	local made = false
	local fromSeconds, fromSpeed, fromBpm, fromDownbeat, fromGrid = 0, 0, 0, 0, nil :: Grid?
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
		local speed = NpcAnimLock.songSpeed(heard)
		if speed == OWN_SPEED then
			tempo.steerHeard(track, name, songBpm, heard.seconds, grid, heard.downbeat, heard.hyped, rec.lag)
			return true
		end
		local seconds, downbeat = heard.seconds, heard.downbeat
		if
			not made
			or seconds ~= fromSeconds
			or speed ~= fromSpeed
			or songBpm ~= fromBpm
			or downbeat ~= fromDownbeat
			or grid ~= fromGrid
		then
			local song = if grid ~= nil then grid else cueGrid(songBpm, downbeat)
			lastBpm, lastSeconds, lastGrid = tempo.heard(seconds, song, speed)
			made, fromSeconds, fromSpeed, fromBpm, fromDownbeat, fromGrid =
				true, seconds, speed, songBpm, downbeat, grid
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
