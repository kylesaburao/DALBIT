--!strict
-- A show venue's crowd on the server (VenueStage's contract: the crowd): a VenueCrowd runner on the geometry's Floor
-- (VenueRun.crowd's spots) at the venue's crowd level (VenueSignals.level), each body built on a thread of its own
-- (VenueBuilds), walked on the navmesh (NpcWalk; through the stadium's sliding doors, held open for the pass:
-- StadiumDoorPass) and drifting over the floor's spots (VenueFloor).
--
--   VenueStageCrowd.start(st, looks): the crowd runs, its stop and the dance steps' on st.stops; no crowd data or no
--       Crowd.DriftRoom is warned and runs nothing
-- No module state: each venue's lives in its Stage.
local D = require("./ClubLifeDeps")
local Parts = require("./VenueStageParts")
local Spots = require("./ClubLifeSpots")
local StadiumDoorPass = require("./StadiumDoorPass")
local VenueBuilds = require("./VenueBuilds")
local VenueCrowd = require("./VenueCrowd")
local VenueFloor = require("./VenueFloor")
local VenueRun = require("./VenueRun")
local VenueSignals = require("./VenueSignals")

local Kit, NpcBody, NpcWalk, KeyedRandom, VenueCrowdRules =
	D.Kit, D.NpcBody, D.NpcWalk, D.KeyedRandom, D.VenueCrowdRules
local C = Kit.ClubLife
local SHOW = Kit.ShowCrowd
local REASON = Parts.REASON
local world, waitIn, spawnBody = Parts.world, Parts.waitIn, Parts.spawnBody

type Stage = Parts.Stage
type Npc = Parts.Npc
type Point = Parts.Point
type Look = Parts.Look

local VenueStageCrowd = {}

local function crowdFloor(st: Stage, looks: { Look }, spots: { Point }, room: number): VenueFloor.Floor
	local doors = StadiumDoorPass.new({ tick = st.tick, wait = task.wait })
	table.insert(st.stops, doors.stop)
	return VenueFloor.new({
		spots = spots,
		world = world,
		key = st.venue.keys.pit,
		room = room,
		claims = D.Claims,
		release = Spots.release,
		body = function(lookIndex: number, at: Point, onIn: (npc: Npc) -> (), prepare: (npc: Npc) -> ()): Npc?
			local look = looks[(lookIndex - 1) % #looks + 1]
			return spawnBody(st, look, CFrame.new(world(at)), false, onIn, prepare)
		end,
		dance = st.dance,
		walkTo = function(npc: Npc, feet: Vector3): boolean
			return doors.walk(npc.root, feet, function(): boolean
				return (NpcWalk.walkTo(npc, feet, C.SpotReach))
			end)
		end,
		setOnto = function(npc: Npc, feet: Vector3)
			NpcWalk.setOnto(npc, feet)
		end,
		setAction = function(npc: Npc, track: nil)
			NpcBody.setAction(npc, track)
		end,
		spawn = function(fn: () -> ())
			task.spawn(fn)
		end,
		wait = function()
			task.wait(C.Tick)
		end,
		waitIn = waitIn,
		warn = st.warn,
	})
end

function VenueStageCrowd.start(st: Stage, looks: { Look })
	local entry = st.entry
	local data, why = VenueRun.crowd({
		id = entry.Id,
		crowd = entry.Crowd,
		geometry = st.geometry,
		spacing = C.SpotSpacing,
		inset = C.SpotInset,
		keyed = KeyedRandom,
		warn = st.warn,
	})
	if data == nil then
		st.warn(REASON.NoCrowd, tostring(why))
		return
	end
	local room = entry.Crowd.DriftRoom
	if room == nil then
		st.warn(REASON.NoCrowd, REASON.NoDriftRoom)
		return
	end
	local floor = crowdFloor(st, looks, data.spots, room)
	local level = VenueSignals.level({
		id = entry.Id,
		folder = SHOW.folder,
		name = SHOW.name,
		attribute = VenueCrowdRules.levelAttribute(SHOW, entry.Id),
		warn = st.warn,
		connections = st.connections,
	})
	local runner: VenueCrowd.Runner? = nil
	-- each body built on its own thread: the tick never waits on a build
	local adapter = VenueBuilds.wrap(floor.adapter, {
		spawn = function(fn: () -> ())
			task.spawn(fn)
		end,
		lost = function(body: VenueCrowd.Body)
			if runner ~= nil then
				runner:lost(body)
			end
		end,
		warn = st.warn,
	})
	local crowd = VenueCrowd.new({
		id = data.id,
		levels = SHOW.Level,
		counts = data.counts,
		flow = data.flow,
		spots = data.spots,
		entrances = data.entrances,
		exits = data.exits,
		seed = data.seed,
		keyed = KeyedRandom.unit,
		level = level.read,
		changed = level.changed,
		enabled = st.alive,
		tick = st.tick,
		free = floor.free,
		adapter = adapter,
		warn = st.warn,
	})
	runner = crowd
	crowd:start()
	local stopSteps = st.tick(st.dance.step)
	table.insert(st.stops, function()
		crowd:stop()
		stopSteps()
	end)
end

return table.freeze(VenueStageCrowd)
