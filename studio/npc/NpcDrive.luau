--!strict
-- An NPC body's drive writes: a walk or run track's rate, the Humanoid's WalkSpeed and its MoveTo target, each written
-- only when it changes by more than a tolerance (cfg.Drive, Kit.ClubLife.Drive), so a walker updating every Tick does
-- not send a near-equal write to every client. NpcBody.animate sets the rate through it; NpcWalk's walk and NpcParty's
-- formation set WalkSpeed and MoveTo through it. It knows no place or Kit: values come from cfg.Drive.
--
--   NpcDrive.changed(now, want, tolerance)  -- whether want differs from now by more than tolerance (pure)
--   NpcDrive.reissue(now, want, age, tolerance, refresh) -- whether a MoveTo to want is issued again (pure): the
--                                           -- target in force (now, nil when none) moved more than tolerance away
--                                           -- (flat or not), or it was issued refresh seconds ago or more (age)
--   NpcDrive.rate(track, rate, drive)       -- AdjustSpeed(rate) when the track's Speed differs by more than drive.Rate
--   NpcDrive.speed(humanoid, speed, drive)  -- WalkSpeed = speed when it differs by more than drive.Speed
--   NpcDrive.newMove()                      -- a walk's MoveTo record (NpcDrive.Move): nothing issued yet
--   NpcDrive.moveTo(humanoid, move, target, drive, now) -- MoveTo(target) when reissue says so, recorded in move
--
-- A walk keeps one Move record per plan, so a plan's first MoveTo is always issued; a stop (MoveTo where it stands) is
-- issued directly, outside this, and ends the walk or its plan. Refresh keeps an unchanged target alive well inside
-- the Humanoid's own MoveTo timeout.
-- Outside Roblox (the offline tests) only changed and reissue run.
local NpcDrive = {}

-- the tolerances (cfg.Drive: Kit.ClubLife.Drive)
export type Drive = { Rate: number, Speed: number, Move: number, Refresh: number }

-- a point with X, Y and Z: a Vector3, or a plain table in the offline tests
export type Point = Vector3 | { X: number, Y: number, Z: number }

-- a walk's MoveTo record: the target issued last and when (os.clock), nil before the first
export type Move = { target: Vector3?, at: number }

function NpcDrive.changed(now: number, want: number, tolerance: number): boolean
	return math.abs(want - now) > tolerance
end

function NpcDrive.reissue(now: Point?, want: Point, age: number, tolerance: number, refresh: number): boolean
	if now == nil or age >= refresh then
		return true
	end
	local dx, dy, dz = want.X - now.X, want.Y - now.Y, want.Z - now.Z
	return dx * dx + dy * dy + dz * dz > tolerance * tolerance
end

function NpcDrive.rate(track: AnimationTrack, rate: number, drive: Drive)
	if NpcDrive.changed(track.Speed, rate, drive.Rate) then
		track:AdjustSpeed(rate)
	end
end

function NpcDrive.speed(humanoid: Humanoid, speed: number, drive: Drive)
	if NpcDrive.changed(humanoid.WalkSpeed, speed, drive.Speed) then
		humanoid.WalkSpeed = speed
	end
end

function NpcDrive.newMove(): Move
	return { target = nil, at = -math.huge }
end

function NpcDrive.moveTo(humanoid: Humanoid, move: Move, target: Vector3, drive: Drive, now: number)
	if NpcDrive.reissue(move.target, target, now - move.at, drive.Move, drive.Refresh) then
		humanoid:MoveTo(target)
		move.target, move.at = target, now
	end
end

return table.freeze(NpcDrive)
