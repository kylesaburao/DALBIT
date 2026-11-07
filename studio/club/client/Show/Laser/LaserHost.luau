--!strict
-- LaserHost: one venue's laser engine as its show uses it (brief 51 items 61, 64 and 83): the venue prepared once, the
-- playing track compiled on it, the flash onsets the room's flash plan takes and the frame the renderer draws. The room
-- (VenueTrack, through the venue's RoomVenue.laserOnsets) and the rig (RigStadium) share one host, so the onsets the
-- room's FlashGuard plans are the ones the frames' hits ask its gate about.
--   LaserHost.new(input, kit, warn) -> Host
--     a host over the venue's PrepareInput (LaserVenueInput's); nothing is prepared yet
--   LaserHost.rig(host) -> Rig?
--     the prepared venue: LaserEngine.job(input) stepped to its outcome on the first ask (item 87's preparation casts
--     nothing), then kept. nil, warned once, when the engine declines the venue or refuses its input; asked again it
--     stays nil
--   LaserHost.engine(host, key, analysis) -> (Engine?, BeatMap?)
--     the track's engine and its beat map (BeatMap.fromAnalysis), compiled on the first ask for key
--     (LaserVenueInput.track, LaserEngine.compile) and held while key plays; one track is held at a time. nil, warned
--     once per track, with no prepared venue, no beat map or a compile that refuses the track
--   LaserHost.onsets(host, key, analysis, priority) -> { Onset }?
--     the track's laser flash onsets (LaserEngine.onsets over the whole track at the beat map's times, each at priority),
--     in the form RoomShow's flash plan takes; nil with no engine
-- Pure: no Roblox API; Kit passed in. Allocation: rig and engine build once per venue and track; onsets builds its list.
-- State: each host's own. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserHost. Mirror of
-- studio/club/client/Show/Laser/LaserHost.luau. Test: studio/club/tests/show/laser_stadium.luau.
local BeatMap = require("../BeatMap")
local LaserEngine = require("./LaserEngine")
local LaserVenueInput = require("./LaserVenueInput")
local ShowTypes = require("../ShowTypes")

type Rig = LaserEngine.Rig
type Engine = LaserEngine.Engine

export type Host = {
	input: LaserEngine.PrepareInput,
	kit: LaserVenueInput.Kit,
	warn: LaserVenueInput.Warn,
	prepared: boolean,
	rig: Rig?,
	key: string?,
	engine: Engine?,
	map: BeatMap.BeatMap?,
}

local LaserHost = {}

function LaserHost.new(input: LaserEngine.PrepareInput, kit: LaserVenueInput.Kit, warn: LaserVenueInput.Warn): Host
	return {
		input = input,
		kit = kit,
		warn = warn,
		prepared = false,
		rig = nil,
		key = nil,
		engine = nil,
		map = nil,
	}
end

-- a preparation stepped to its outcome
local function finish(job: LaserEngine.Job): ShowTypes.Outcome<Rig>
	while true do
		local outcome = job.step()
		if outcome ~= nil then
			return outcome
		end
	end
end

function LaserHost.rig(host: Host): Rig?
	if host.prepared then
		return host.rig
	end
	host.prepared = true
	local outcome = finish(LaserEngine.job(host.input))
	if outcome.ok then
		host.rig = outcome.value
	else
		host.warn(
			"the laser engine declines the venue; its lasers stay dark",
			host.input.venue .. ": " .. outcome.reason
		)
	end
	return host.rig
end

function LaserHost.engine(host: Host, key: string, analysis: ShowTypes.TrackAnalysis): (Engine?, BeatMap.BeatMap?)
	if host.key == key then
		return host.engine, host.map
	end
	host.key, host.engine, host.map = key, nil, nil
	local rig = LaserHost.rig(host)
	if rig == nil then
		return nil, nil
	end
	local map = BeatMap.fromAnalysis(analysis)
	local input = LaserVenueInput.track(rig, analysis, host.kit)
	if not map.ok or map.value == nil or input == nil then
		host.warn("the track has no beat map; its lasers stay dark", key)
		return nil, nil
	end
	local made = LaserEngine.compile(input)
	if not made.ok then
		host.warn("the laser engine refuses the track; its lasers stay dark", key .. ": " .. made.reason)
		return nil, nil
	end
	host.engine, host.map = made.value, map.value
	return host.engine, host.map
end

function LaserHost.onsets(
	host: Host,
	key: string,
	analysis: ShowTypes.TrackAnalysis,
	priority: number
): { ShowTypes.Onset }?
	local engine, map = LaserHost.engine(host, key, analysis)
	if engine == nil or map == nil then
		return nil
	end
	local beats: BeatMap.BeatMap = map
	local function beatTime(beat: number): number
		local t = BeatMap.timeAt(beats, beat)
		if t == nil then
			host.warn("a laser onset's beat has no time; it never flashes", key)
			return math.huge
		end
		return t
	end
	local out: { ShowTypes.Onset } = {}
	LaserEngine.onsets(engine, -math.huge, math.huge, beatTime, priority, out)
	return out
end

return table.freeze(LaserHost)
