--!strict
-- An anchored NPC body's walk on a client (brief 61 item 242): the Path slot's record (NpcAnimRecord path) played by
-- this client alone. The server writes the start pose when it publishes and the end pose once at the end; between them
-- each client moves the body itself, every frame, from its own clock, then holds the end, so no server write fights a
-- client one. Pure: NpcAnimPlace.pathAt is passed in; the caller turns a pose into the model's pivot.
--   NpcAnimPathRun.new(pathAt) -> Run        -- a body with no walk
--   NpcAnimPathRun.set(run, path?)           -- the Path attribute changed: path (decoded) is the walk, nil none
--   NpcAnimPathRun.step(run, now) -> Pose?   -- the pose to write this frame: pathAt(path, now) from the walk's start
--                                            -- to its end, the end pose once more when it is reached, then nil (the
--                                            -- end held); nil before the start (the server's start pose stands) and
--                                            -- with no walk
--   NpcAnimPathRun.speed(run, now) -> number? -- the walk's flat speed (studs a second) while it runs, for the gait (the
--                                            -- anchored root's velocity is 0); nil otherwise
-- now: ListenerClock.now() for a Server path (the clock every client places Server records on).
-- ModuleScript at ReplicatedStorage.DalbitNpcs.NpcAnimPathRun. Tested by studio/npc/tests/npcanimrun.luau.

local NpcAnimPathRun = {}

export type Pose = { x: number, y: number, z: number, yaw: number }
export type Path = { clock: string, start: number, duration: number, from: Pose, to: Pose }
export type PathAt = (path: Path, now: number) -> Pose

export type Run = { pathAt: PathAt, path: Path?, done: boolean }

function NpcAnimPathRun.new(pathAt: PathAt): Run
	return { pathAt = pathAt, path = nil, done = false }
end

function NpcAnimPathRun.set(run: Run, path: Path?)
	run.path, run.done = path, false
end

local function ends(path: Path): number
	return path.start + path.duration
end

function NpcAnimPathRun.step(run: Run, now: number): Pose?
	local path = run.path
	if path == nil or run.done or now < path.start then
		return nil
	end
	if now >= ends(path) then
		run.done = true
		return path.to
	end
	return run.pathAt(path, now)
end

function NpcAnimPathRun.speed(run: Run, now: number): number?
	local path = run.path
	if path == nil or path.duration <= 0 or now < path.start or now >= ends(path) then
		return nil
	end
	local a, b = path.from, path.to
	local dx, dz = b.x - a.x, b.z - a.z
	return math.sqrt(dx * dx + dz * dz) / path.duration
end

return table.freeze(NpcAnimPathRun)
