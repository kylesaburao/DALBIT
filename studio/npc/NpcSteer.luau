--!strict
-- A walk's steering with manners (NpcWalk's header, Manners): each walk update's target and speed from what the walker
-- senses (NpcSense) and the manners' rules (NpcManners), and a party leader's formation layout (NpcParty). NpcWalk
-- makes one state per walk with manners and asks it every update; this module owns that state's fields.
--
--   NpcSteer.new(M, party, leads) -> State -- a walk's steering state: M (Kit.Npc.Manners), the party it leads (nil
--                                          -- when it leads none), whether it leads
--   NpcSteer.target(sv, npc, from, wp, index, goal, reach, through, base) -> (Vector3, number) -- the update's MoveTo
--                                          -- target and WalkSpeed: from is the path's line's start (the last waypoint,
--                                          -- or where the plan began), wp the waypoint (index its number), base the
--                                          -- walker's WalkSpeed; a walk through its goal (a piece of a longer way) keeps
--                                          -- its lane to the end
--
-- A target is the waypoint moved across the path's line to the lane plus how the walker gives way (NpcManners.pass,
-- inside the band a body of Manners.Room has, the room NpcCast.fits checks): round a still body a pass from where it
-- stands, on the side with room (keeping right where both have it), and wait short of a body that does not walk with
-- room on neither side. A leader gives way to no body of its own party (NpcParty.apart): its members' speeds are the
-- formation's (LeaderWait when one lags), never a body ahead to follow.
-- The state's fields NpcWalk reads: crowd (the walker stood in a crowd zone at its last sense) and plainIndex (the
-- waypoint it follows its plain path to, NpcWalk's PlainTime rule, which sets it).
-- It counts into WalkStats (sidesteps, yields and follows as a walker starts each kind; crowd; sidestepRefused).
-- Mirror of studio/npc/NpcSteer.luau in the project folder.
local NpcBody = require("./NpcBody")
local NpcCast = require("./NpcCast")
local NpcManners = require("./NpcManners")
local NpcParty = require("./NpcParty")
local NpcSense = require("./NpcSense")
local WalkStats = require("./WalkStats")

local NpcSteer = {}

type Npc = NpcBody.Npc
-- the manners' values (Kit.Npc.Manners)
type Manners = { [string]: any }

-- how the walker gives way to the bodies near it (NpcManners.avoid's answer)
export type Avoid = { side: number, slow: number, kind: string?, oncoming: boolean, round: NpcManners.Round? }

-- a walk's steering state (owner: this module; NpcWalk reads crowd and sets plainIndex)
export type State = {
	M: Manners,
	next: number,
	party: NpcParty.Party?,
	leads: boolean,
	avoid: Avoid,
	kind: string?,
	left: number?,
	right: number?,
	crowd: boolean,
	plainIndex: number?,
	checked: number?,
	floorY: number,
	fit: boolean?,
}

-- the stats a new avoidance kind counts
local KIND_STAT: { [string]: string } = table.freeze({ sidestep = "sidesteps", yield = "yields", follow = "follows" })
-- the other counts this module adds to (WalkStats)
local STAT = table.freeze({ Crowd = "crowd", Refused = "sidestepRefused" })
-- no avoidance: before a walker's first sense
local NO_AVOID: Avoid = table.freeze({ side = 0, slow = 1, kind = nil, oncoming = false })

local function flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

function NpcSteer.new(M: Manners, party: NpcParty.Party?, leads: boolean): State
	return {
		M = M,
		next = -math.huge,
		party = party,
		leads = leads,
		avoid = NO_AVOID,
		kind = nil,
		left = nil,
		right = nil,
		crowd = false,
		plainIndex = nil,
		checked = nil,
		floorY = 0,
		fit = nil,
	}
end

-- sense (every SenseTick): the free width either side, the crowd zone, the bodies near and how to give way to them,
-- and a leader's formation layout
local function sense(sv: State, npc: Npc, dir: Vector3, across: Vector3, pos: Vector3, base: number, now: number)
	local cfg, M = npc.cfg, sv.M
	sv.next = now + M.SenseTick
	local feet = NpcSense.feetOf(npc)
	sv.left, sv.right = NpcSense.probe(feet, -across, cfg, M), NpcSense.probe(feet, across, cfg, M)
	sv.crowd = NpcSense.crowdAt(M, pos) ~= nil
	if sv.crowd then
		WalkStats.count(STAT.Crowd, npc.group)
	end
	local me = {
		x = pos.X,
		z = pos.Z,
		dx = dir.X,
		dz = dir.Z,
		speed = base,
		carry = npc.model:GetAttribute(cfg.CarryAttribute) == true,
	}
	local near = NpcSense.nearBodies(cfg, M, npc.model, pos)
	-- a leader never gives way to its own party: a member beside it, slightly ahead, walks slower than it (LeaderPace,
	-- AheadSlow), so following it would hold the leader at the member's pace for as long as the member stays ahead
	local others = if sv.leads and sv.party ~= nil then NpcParty.apart(sv.party, near) else near
	sv.avoid = NpcManners.avoid(me, others, M, sv.crowd)
	local kind = sv.avoid.kind
	if kind ~= nil and kind ~= sv.kind then
		WalkStats.count(KIND_STAT[kind], npc.group)
	end
	sv.kind = kind
	local party = sv.party
	if sv.leads and party ~= nil then
		NpcParty.lay(
			party,
			npc,
			dir,
			M,
			{ left = sv.left, right = sv.right, crowd = sv.crowd, oncoming = sv.avoid.oncoming }
		)
	end
end

-- whether the steered target wp + across * t has room and a clear way (checked at each sense and new waypoint), with
-- budget casts left for it
local function check(sv: State, npc: Npc, wp: Vector3, across: Vector3, t: number, index: number, budget: number)
	local cfg, M = npc.cfg, sv.M
	if sv.checked ~= index then
		-- the waypoint's own floor (a path's waypoint may stand off the floor's top): once per waypoint
		local f = NpcCast.floorUnder(wp, cfg.AgentHeight / 2, cfg)
		sv.floorY = if f then f.Y else wp.Y
		budget -= 1
	end
	sv.checked = index
	local was = sv.fit
	local cand = wp + across * t
	sv.fit = budget >= 3
		and NpcCast.fits(cand, sv.floorY, cfg)
		and NpcSense.clearLine(NpcSense.feetOf(npc), cand, cfg, M)
	-- counted once as a target turns to no room (not at every check while it stays so)
	if not sv.fit and was ~= false then
		WalkStats.count(STAT.Refused, npc.group)
	end
end

function NpcSteer.target(
	sv: State,
	npc: Npc,
	from: Vector3,
	wp: Vector3,
	index: number,
	goal: Vector3,
	reach: number,
	through: boolean?,
	base: number
): (Vector3, number)
	local M = sv.M
	local pos = npc.root.Position
	local line = flat(wp) - flat(from)
	if line.Magnitude < 1e-3 then
		line = flat(wp) - flat(pos)
	end
	if line.Magnitude < 1e-3 then
		return wp, base
	end
	local dir = line.Unit
	local rx, rz = NpcManners.right(dir.X, dir.Z)
	local across = Vector3.new(rx, 0, rz)
	local s = (flat(pos) - flat(from)):Dot(across)
	local party = sv.party
	local now = os.clock()
	local budget = M.Rays
	local sensed = now >= sv.next
	if sensed then
		sense(sv, npc, dir, across, pos, base, now)
		budget -= 2
	end
	if sv.leads and party ~= nil then
		NpcParty.mark(party, npc, M)
	end
	local span = if sv.leads and party ~= nil and not sv.crowd then party.span else 0
	local lane = NpcManners.lane(s, sv.left, sv.right, M, sv.crowd, span)
	-- the band a steered target has room in (fits' Room box), so the side pass takes is one the room check keeps
	local lo, hi = NpcManners.band(s, sv.left, sv.right, M, false, M.Room / 2)
	local t, slow = NpcManners.pass(s, lane, sv.avoid, lo, hi, M)
	-- straight for the goal over the last FadeNear
	if not through then
		t *= math.clamp(((flat(pos) - flat(goal)).Magnitude - reach) / M.FadeNear, 0, 1)
	end
	if sv.plainIndex == index then
		t = 0
	end
	local target = wp
	if math.abs(t) > 1e-3 then
		if sensed or sv.checked ~= index then
			check(sv, npc, wp, across, t, index, budget)
		end
		if sv.fit then
			target = wp + across * t
		end
	end
	local speed = base * slow
	if sv.leads and party ~= nil and not sv.crowd then
		local F = M.Formation
		speed = math.min(speed, party.pace * (if next(party.lagging) then F.LeaderWait else F.LeaderPace))
	end
	return target, speed
end

return table.freeze(NpcSteer)
