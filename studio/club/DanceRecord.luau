--!strict
-- A club or stadium body's published animation record (brief 61 item 242, the client-played NPC animation): where the
-- server's timing of a dance, a DJ's loop or a drop move puts the record's start, so each client places the track on its
-- own clock (NpcAnimPlace) where the server would have set its TimePosition. Pure (no Roblox API), so the offline tests
-- drive it.
--   DanceRecord.make(spec) -> NpcAnimRecord.Record -- the record for a track that plays at spec.rate (track seconds per
--       real second) and is at spec.position (track seconds) at spec.now on spec.clock, spec.lag real seconds behind its
--       beat. On the Music clock, now is the song's seconds and speed its song seconds per real second (a player DJ's
--       deck; nil: 1), so the record's rate is track seconds per song second (rate / speed) and its lag song seconds
--       (lag * speed): the client's track plays at the record's rate times its song's speed. Its start is where the
--       track's position 0 falls less the lag (a moment's ripple: NpcAnimPlace.begins adds it back). With notBefore
--       (seconds on the clock) and period (the loop's real seconds), the track's begin moves on by whole loops until it
--       is at or after notBefore: it starts there, on the same beat (a pair's move once the dancers have turned). A rate
--       of 0 starts the track at now
-- Spec: id, name?, track? (the song's key on the Music clock), clock (an NpcAnimNames.Clock name), now, position, rate,
-- speed?, lag?, beats?, looped, priority?, fade?, notBefore?, period?
-- ModuleScript at ServerScriptService.DalbitClub.DanceRecord. Requires nothing at run time (the record's type is
-- ServerScriptService.DalbitNpcs.NpcAnimRecord's, read as a type only). Tested by studio/club/tests/dancerecord.luau.

-- NpcAnimRecord's Record (a type only, never run, so this module loads offline)
export type Record = typeof(assert(require("../DalbitNpcs/NpcAnimRecord").decode(nil :: never), "a record"))

export type Spec = {
	id: number,
	name: string?,
	track: string?,
	clock: string,
	now: number,
	position: number,
	rate: number,
	speed: number?,
	lag: number?,
	beats: number?,
	looped: boolean,
	priority: string?,
	fade: number?,
	notBefore: number?,
	period: number?,
}

local DanceRecord = {}

function DanceRecord.make(spec: Spec): Record
	local speed = if spec.speed ~= nil and spec.speed > 0 then spec.speed else 1
	local rate = spec.rate / speed
	local lag = if spec.lag ~= nil then spec.lag * speed else nil
	local begins = if rate > 0 then spec.now - spec.position / rate else spec.now
	local notBefore, period = spec.notBefore, spec.period
	if notBefore ~= nil and period ~= nil and period > 0 and begins < notBefore then
		local loop = period * speed
		begins += math.ceil((notBefore - begins) / loop) * loop
	end
	return {
		id = spec.id,
		clock = spec.clock,
		start = if lag ~= nil then begins - lag else begins,
		rate = rate,
		looped = spec.looped,
		name = spec.name,
		lag = lag,
		beats = spec.beats,
		priority = spec.priority,
		fade = spec.fade,
		track = spec.track,
	}
end

return table.freeze(DanceRecord)
