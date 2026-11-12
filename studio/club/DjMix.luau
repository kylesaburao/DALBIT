--!strict
-- The mix's state a venue's clients read for their deck DJ (DjGear; brief 46 item 53), on the server: which player is on
-- air and when the mix after the last track change completes. ClubLifeMusic's drop tick and VenueStage's are the glue, each
-- with its own cue clock. Pure Luau, the writer passed in, so the offline test (studio/club/tests/djmix.luau) drives it.
--   DjMix.new(o) -> Mix
--       -- o: players (the two, DjPlayers'), onAir (the first on air), names ({ OnAir, MixEnd }: Kit.ClubLife.Client's) and
--       -- set (name, value), the Configuration's SetAttribute. Publishes the player on air at once
--   DjMix.step(mix, change, start, paused, handed?) -> boolean
--       -- one tick of the playing track: on CueClock's new-track change the other player goes on air and is published;
--       -- returns whether the mix's end is due, the track not paused and its start not yet published for. handed: the
--       -- playing is a player DJ's deck on air (its start moves with every jump, nudge or tempo change), so the end is
--       -- due once per track instead: on the first unpaused tick since the last new track (or the first)
--   DjMix.publishEnd(mix, start, seconds, speed?)
--       -- publishes the mix's end, seconds into the track started at start, for that start: the server time
--       -- start + seconds / speed (speed: song seconds per server second, a player DJ's deck's; nil: 1, the house's)
-- State: each Mix's own.
-- Mirror of studio/club/DjMix.luau in the project folder.
local N = require("./ClubLifeNames")
local Rules = require("./ClubLifeRules")

export type Names = { OnAir: string, MixEnd: string }
export type Opts = {
	players: { string },
	onAir: string,
	names: Names,
	set: (name: string, value: string | number) -> (),
}
export type Mix = {
	players: { string },
	onAir: string,
	mixFor: number?, -- the TrackStart the mix's end was published for
	fresh: boolean, -- no mix's end published since the last new track
	names: Names,
	set: (name: string, value: string | number) -> (),
}

local DjMix = {}

function DjMix.new(o: Opts): Mix
	o.set(o.names.OnAir, o.onAir)
	return { players = o.players, onAir = o.onAir, mixFor = nil, fresh = true, names = o.names, set = o.set }
end

function DjMix.step(mix: Mix, change: string?, start: number, paused: boolean, handed: boolean?): boolean
	if change == N.Change.New then
		mix.onAir = Rules.otherPlayer(mix.players, mix.onAir)
		mix.set(mix.names.OnAir, mix.onAir)
		mix.fresh = true
	end
	if paused then
		return false
	end
	return if handed == true then mix.fresh else start ~= mix.mixFor
end

function DjMix.publishEnd(mix: Mix, start: number, seconds: number, speed: number?)
	mix.set(mix.names.MixEnd, start + seconds / (if speed ~= nil then speed else 1))
	mix.mixFor, mix.fresh = start, false
end

return table.freeze(DjMix)
