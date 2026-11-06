--!strict
-- A dancer's stint on its spot, one rule for every crowd that dances on spots (ECLIPSE's, ClubLifeDancer's, each on its
-- own thread; a show venue's, VenueDance's, all on the stage's tick): ClubLifeStint's per-tick decision and what each
-- answer does. Pure Luau: every Roblox call and value comes through the Floor passed in, so the offline test
-- (studio/club/tests/dancestint.luau) drives it. Owns no state: a Stint is the caller's.
--
--   DanceStint.begin(f, npc, duration) -> Stint
--       -- on npc.spot for duration: unanchored, its facing held by its AlignOrientation (f.facing of the spot; AutoRotate
--       -- off) at C.DriftSpeed, dancing (f.play), the stint's sticks drawn (f.stint)
--   DanceStint.running(f, st, now) -> boolean  -- the stint goes on: before its stop, or held by the event
--   DanceStint.tick(f, npc, st, now)
--       -- one tick: the event's hold (as it ends, the stint runs on part-way through a new one), the move change every
--       -- C.MoveChange, then ClubLifeStint.step's answer: every C.DriftGap a drift to a free spot (f.freeSpot, the old spot
--       -- given up); pushed C.SpotReach off its spot, a shuffle back after C.SettleTime; one not there by C.DriftTimeout, or
--       -- pushed past C.WalkBackReach, walks back. Held by a moment or a pair (f.held) it neither drifts nor shuffles
--   DanceStint.finish(f, npc)  -- the stint over: stopped where it stands, facing and speed let go, no move, sticks gone
--   DanceStint.length(f) -> number  -- a stint's seconds, drawn from C.DanceTime
-- The walk back runs through f.walkOff(npc, fn): a caller on the dancer's own thread calls fn at once (it yields there);
-- one on a shared tick runs it on a thread of its own and ticks that dancer no more until it returns.
-- Mirror of studio/club/DanceStint.luau in the project folder.
local Stint = require("./ClubLifeStint")

local DanceStint = {}

local ACTION = Stint.Action
local MODULE = "DanceStint: "

export type Npc = { [string]: any } -- NpcBody's record with its spot and area, loose as ClubLifeState's Npc is
export type Stint = Stint.Stint
-- Kit.ClubLife's values the stint reads
export type Values = Stint.Cfg & {
	MoveChange: { number },
	DriftGap: { number },
	DanceTime: { number },
	StartMin: number,
	DriftSpeed: number,
	WalkSpeed: number,
}
export type Floor = {
	C: Values,
	rng: Random,
	clock: () -> number,
	eventOn: () -> boolean,
	play: (npc: Npc) -> (), -- its next move
	held: (npc: Npc) -> boolean, -- a moment or pair holds it
	stint: (npc: Npc) -> (), -- the controller's stint start (the sticks' draw)
	rest: (npc: Npc) -> (), -- and end
	hold: (npc: Npc, anchored: boolean) -> (), -- NpcBody.hold
	setAction: (npc: Npc, track: nil) -> (), -- NpcBody.setAction
	animate: (npc: Npc) -> (), -- NpcBody.animate
	freeSpot: (npc: Npc, near: Vector3) -> number?, -- claims a free spot a drift from near (ClubLifeSpots.freeSpot)
	release: (key: string, npc: Npc) -> (), -- gives up a claim (Claims.release)
	facing: (feet: Vector3) -> CFrame, -- the way a dancer on feet faces (ClubLifeSpots.danceFacing)
	walkBack: (npc: Npc, goal: Vector3, reach: number, face: CFrame) -> (boolean, string?), -- NpcWalk.walkBack
	walkOff: (npc: Npc, fn: () -> ()) -> (),
	warn: (message: string) -> (),
}

local function driftGap(f: Floor): number
	return f.clock() + f.rng:NextNumber(f.C.DriftGap[1], f.C.DriftGap[2])
end

local function moveGap(f: Floor, now: number): number
	return now + f.rng:NextNumber(f.C.MoveChange[1], f.C.MoveChange[2])
end

-- off its spot further than a shuffle will do: stop dancing, walk back on the navmesh (set onto the spot only when
-- stuck, the reason warned), dance again
local function walkBack(f: Floor, npc: Npc, goal: Vector3)
	f.setAction(npc, nil)
	local arrived, why = f.walkBack(npc, goal, f.C.SpotReach, npc.align.CFrame.Rotation)
	if not arrived then
		f.warn(MODULE .. tostring(npc.name) .. " set onto its spot: " .. tostring(why))
	end
	f.play(npc)
end

-- a drift falls due: a free spot a drift from goal, given up for, faced and walked to; none: a fresh gap
local function drift(f: Floor, npc: Npc, st: Stint, now: number, goal: Vector3)
	local area = npc.area
	local i = f.freeSpot(npc, goal)
	if i ~= nil then
		f.release(area.key(npc.spot), npc)
		npc.spot = i
		local feet: Vector3 = area.spots[i]
		npc.align.CFrame = f.facing(feet).Rotation
		Stint.moving(st, now)
		npc.humanoid:MoveTo(feet)
	else
		st.nextDrift = driftGap(f)
	end
end

-- what the stint's answer says
local function act(f: Floor, npc: Npc, st: Stint, action: string, now: number, goal: Vector3)
	if action == ACTION.WalkBack or action == ACTION.Timeout then
		f.walkOff(npc, function()
			walkBack(f, npc, goal)
			st.nextDrift = driftGap(f)
		end)
	elseif action == ACTION.Arrive then
		npc.humanoid:MoveTo(npc.root.Position)
		st.nextDrift = driftGap(f)
	elseif action == ACTION.Steer or action == ACTION.Shuffle then
		npc.humanoid:MoveTo(goal)
	elseif action == ACTION.Held then
		if now >= st.nextDrift then
			st.nextDrift = driftGap(f)
		end
	elseif action == ACTION.Drift then
		drift(f, npc, st, now, goal)
	end
end

function DanceStint.length(f: Floor): number
	return f.rng:NextNumber(f.C.DanceTime[1], f.C.DanceTime[2])
end

function DanceStint.begin(f: Floor, npc: Npc, duration: number): Stint
	local h = npc.humanoid
	f.hold(npc, false)
	h.AutoRotate = false
	h.WalkSpeed = f.C.DriftSpeed
	npc.align.CFrame = f.facing(npc.area.spots[npc.spot]).Rotation
	npc.align.Enabled = true
	f.play(npc)
	f.stint(npc)
	local now = f.clock()
	local stop = now + duration
	return Stint.new(stop, moveGap(f, now), driftGap(f))
end

function DanceStint.running(f: Floor, st: Stint, now: number): boolean
	return Stint.running(st, now, f.eventOn())
end

function DanceStint.tick(f: Floor, npc: Npc, st: Stint, now: number)
	local C = f.C
	if Stint.hold(st, f.eventOn()) then
		st.stop = math.max(st.stop, now + f.rng:NextNumber(C.StartMin, C.DanceTime[2]))
	end
	if now >= st.nextMove then
		f.play(npc)
		st.nextMove = moveGap(f, now)
	end
	local goal: Vector3 = npc.area.spots[npc.spot]
	local at: Vector3 = npc.root.Position
	local dx, dz = at.X - goal.X, at.Z - goal.Z
	local off = math.sqrt(dx * dx + dz * dz)
	act(f, npc, st, Stint.step(st, now, off, f.held(npc), C), now, goal)
	f.animate(npc)
end

function DanceStint.finish(f: Floor, npc: Npc)
	local h = npc.humanoid
	h:MoveTo(npc.root.Position)
	npc.align.Enabled = false
	h.AutoRotate = true
	h.WalkSpeed = f.C.WalkSpeed
	f.setAction(npc, nil)
	f.rest(npc)
end

return table.freeze(DanceStint)
