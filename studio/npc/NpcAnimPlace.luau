--!strict
-- Where a client-played NPC animation is at a moment (brief 61 item 242): a record's track position and whether a
-- one-shot has ended, and where an anchored body's published walk has it. A client that sees a body late (it joins,
-- or the body streams in) places it from the same stamps, so it joins mid-move on the beat. Pure (no Roblox API):
-- `now` is the record's own clock, read by the caller: song seconds on the listener's clock for an
-- NpcAnimNames.Clock.Music record; for a Server one (and a path) the server reads workspace:GetServerTimeNow() and a
-- client ListenerClock.now() (server time less its listener buffer, none for the DJ), so a viewer sees throws, shouts
-- and walks on the clock it hears the music on; the maths is the same.
--   NpcAnimPlace.begins(record) -> number   -- when the body's track starts on its clock: start plus lag (a moment's
--                                           -- or pair's ripple starts later)
--   NpcAnimPlace.startsIn(record, now) -> number -- seconds until it starts; 0 or less once started (a listener's
--                                           -- clock runs behind the server's, so a fresh record often starts ahead)
--   NpcAnimPlace.at(record, now, length) -> (position, ended) -- the track's TimePosition at now and whether a
--                                           -- one-shot is over: (now - begins) * rate into the track; looped, that
--                                           -- modulo length; a one-shot at or past length is ended at length. Before
--                                           -- it starts: 0, not ended. A length of 0 or less (an AnimationTrack's
--                                           -- Length reads 0 until it loads) gives 0, not ended: place it once loaded
--   NpcAnimPlace.pathAt(path, now, out?) -> Pose  -- an NpcAnimRecord path's pose at now: from to to, linear over duration
--                                           -- and clamped at both ends; the yaw turns the short way round. Pass a separate
--                                           -- output pose to reuse its storage
-- ModuleScript at ServerScriptService.DalbitNpcs.NpcAnimPlace and, through the symlink
-- studio/npc/client/NpcAnimPlace.luau, at ReplicatedStorage.DalbitNpcs.NpcAnimPlace (one source). Tested by
-- studio/npc/tests/npcanim.luau.
local NpcAnimRecord = require("./NpcAnimRecord")

type Record = NpcAnimRecord.Record
type PathRecord = NpcAnimRecord.PathRecord
type Pose = NpcAnimRecord.Pose

local NpcAnimPlace = {}

local TURN = 2 * math.pi

function NpcAnimPlace.begins(r: Record): number
	local lag = r.lag
	return if lag ~= nil then r.start + lag else r.start
end

function NpcAnimPlace.startsIn(r: Record, now: number): number
	return NpcAnimPlace.begins(r) - now
end

function NpcAnimPlace.at(r: Record, now: number, length: number): (number, boolean)
	local elapsed = (now - NpcAnimPlace.begins(r)) * r.rate
	if length <= 0 or elapsed < 0 then
		return 0, false
	elseif r.looped then
		return elapsed % length, false
	elseif elapsed >= length then
		return length, true
	end
	return elapsed, false
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

-- the yaw from a to b the short way round, u of the way
local function turn(a: number, b: number, u: number): number
	local d = (b - a) % TURN
	if d > math.pi then
		d -= TURN
	end
	return a + d * u
end

function NpcAnimPlace.pathAt(p: PathRecord, now: number, out: Pose?): Pose
	local u
	if p.duration <= 0 then
		u = if now >= p.start then 1 else 0
	else
		u = math.clamp((now - p.start) / p.duration, 0, 1)
	end
	local a, b = p.from, p.to
	local x, y, z = lerp(a.x, b.x, u), lerp(a.y, b.y, u), lerp(a.z, b.z, u)
	local yaw = turn(a.yaw, b.yaw, u)
	if out == nil then
		return { x = x, y = y, z = z, yaw = yaw }
	end
	out.x, out.y, out.z, out.yaw = x, y, z, yaw
	return out
end

return table.freeze(NpcAnimPlace)
