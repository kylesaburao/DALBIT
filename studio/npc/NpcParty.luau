--!strict
-- A party's walk together (NpcWalk's header, Parties; brief 24 item 7): the handle its members share, the leader's
-- trail and slot layout, a member's walk in its slot, and whether a released member may rejoin. NpcWalk's walk runs
-- the leader (its own path, calling mark and lay as it senses) and each member (follow, then its own path, rejoining
-- when mayRejoin says so); NpcFormation lays the slots out; NpcManners decides lanes and bands. NpcWalk.party is this
-- module's party. It knows no place or Kit: values come from the members' cfg.Manners (Kit.Npc.Manners).
--
--   NpcParty.End                         -- a member's turn in the formation ends: Arrived, Halted or Released
--   NpcParty.party(members, opts)        -- a handle (NpcParty.Party) for one walk a party takes together: members (npc
--                                        -- records, the first leads); opts: seed (the party's id, so its jitter
--                                        -- repeats), formation (false: no formation, each walks alone with manners)
--   NpcParty.mark(party, npc, M)         -- the leader's trail: a point every TrailStep it walks
--   NpcParty.lay(party, npc, dir, M, sensed) -- the leader lays the slots out for the width it sensed (NpcParty.Sensed)
--   NpcParty.follow(npc, party, goal, reach, keep, M, since) -- a member's walk in its slot: its End and the last time
--                                        -- it moved ProgressMin (since when it never did)
--   NpcParty.apart(party, bodies)        -- the bodies that are not the party's members (NpcSense.Body list, order kept): what
--                                        -- the leader gives way to, since its own party walks with it and is never given way to
--   NpcParty.mayRejoin(npc, party, goal) -- whether a released member may rejoin (pure arithmetic, no rays)
--
-- The leader walks in its keep-right lane at the party's pace (the slowest member's own walking speed when the handle was
-- made: NpcBody.walkSpeed, its cfg WalkSpeed when none was set, never the Humanoid's live WalkSpeed, which a walk's
-- slow-down may still hold, so paces never compound from one walk to the next) times LeaderPace (LeaderWait while a member lags), leaving a trail of its feet every TrailStep, and lays the slots out
-- at each sense from the free width it measures (the open width when no wall is seen; less a Pass when a walker comes
-- the other way, so the party narrows rather than overlaps; counted as narrowed when it narrows). A member waits its
-- lag (and for the leader to start, StartWait at most), then walks to its slot: the trail's point its slot's back behind
-- the leader, moved across by its side within its own buffered band, heading a lookahead past it when that point fits
-- and the way to it is clear at Low, else to the trail's point itself when the way to that is clear, hurrying when
-- more than SlotSlack behind, slowing to AheadSlow when ahead. A member is released (walks its own path) once it is
-- within Release of its goal, the leader within Release of its own, the leader's walk has ended, it stands in a crowd
-- zone, it is more than CatchUp off its slot, neither way is clear, or it has not moved ProgressMin for BlockedTime
-- (wedged; counted as stalls). A released member may rejoin once the leader walks out of a crowd zone with its slots
-- laid out, both are further than Release from their goals, and it is within CatchUp of its slot.
-- Counts (WalkStats): narrowed, stalls, crowd, sidestepRefused (a member's aim losing its way).
-- A member's WalkSpeed and MoveTo aim are written only on a change past cfg.Drive's tolerances, and an unchanged aim
-- again every Drive.Refresh (NpcDrive).
-- Mirror of studio/npc/NpcParty.luau in the project folder.
local NpcBody = require("./NpcBody")
local NpcCast = require("./NpcCast")
local NpcDrive = require("./NpcDrive")
local NpcFormation = require("./NpcFormation")
local NpcManners = require("./NpcManners")
local NpcPlan = require("./NpcPlan")
local NpcSense = require("./NpcSense")
local WalkStats = require("./WalkStats")

local NpcParty = {}

type Npc = NpcBody.Npc
-- the manners' values (Kit.Npc.Manners)
type Manners = { [string]: any }

-- a slot: how far across (side, + to the right) and back from the leader, and the member's lag (seconds)
export type Slot = { side: number, back: number, lag: number }

-- a trail point: the leader's feet, s studs along its walk
type TrailPoint = { p: Vector3, s: number }

export type Party = {
	members: { Npc },
	index: { [Npc]: number },
	seed: number,
	pace: number,
	on: boolean,
	walking: boolean,
	done: boolean,
	goal: Vector3?,
	trail: { TrailPoint },
	lagging: { [number]: boolean },
	lags: { number },
	reach: number,
	slots: { Slot }?,
	prevSlots: { Slot }?,
	layoutAt: number,
	span: number,
	bare: number?,
	heading: Vector3?,
	crowd: boolean,
}

-- what the leader sensed: the free width either side (nil: no wall within Probe), whether it stands in a crowd zone,
-- and whether a walker comes the other way
export type Sensed = { left: number?, right: number?, crowd: boolean, oncoming: boolean }

local End = table.freeze({ Arrived = "Arrived", Halted = "Halted", Released = "Released" })
NpcParty.End = End

-- the way a member heads for: its slot's lookahead, or the trail's point
local WAY = table.freeze({ Slot = "slot", Trail = "trail" })

local function flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

function NpcParty.party(members: { Npc }, opts: { seed: number?, formation: boolean? }?): Party
	local o: { seed: number?, formation: boolean? } = if opts ~= nil then opts else {}
	local index, pace = {}, math.huge
	for i, npc in members do
		index[npc] = i
		-- the body's own speed, never its Humanoid's live WalkSpeed, which a walk's LeaderPace or LeaderWait may still hold
		pace = math.min(pace, NpcBody.walkSpeed(npc, npc.cfg.WalkSpeed))
	end
	local M = if members[1] ~= nil then members[1].cfg.Manners else nil
	local party: Party = {
		members = members,
		index = index,
		seed = if o.seed ~= nil then o.seed else 0,
		pace = pace,
		on = o.formation ~= false and #members > 1 and M ~= nil,
		walking = false,
		done = false,
		goal = nil,
		trail = {},
		lagging = {},
		lags = {},
		reach = 0,
		slots = nil,
		prevSlots = nil,
		layoutAt = -math.huge,
		span = 0,
		bare = nil,
		heading = nil,
		crowd = false,
	}
	if party.on then
		local F = M.Formation
		-- the lags are drawn per member in order, the same at every width
		for i, s in NpcFormation.slots(#members, math.huge, party.seed, F) do
			party.lags[i] = s.lag
		end
		-- the trail kept: the furthest slot back, its jitter and a member's catch-up
		party.reach = (#members - 1) * math.max(F.Step, F.RowGap) + F.Jitter[2] + F.CatchUp
	end
	return party
end

function NpcParty.mark(party: Party, npc: Npc, M: Manners)
	local feet = NpcSense.feetOf(npc)
	local trail = party.trail
	local last = trail[#trail]
	if last == nil then
		table.insert(trail, { p = feet, s = 0 })
		return
	end
	local d = (flat(feet) - flat(last.p)).Magnitude
	if d >= M.TrailStep then
		local s = last.s + d
		table.insert(trail, { p = feet, s = s })
		while #trail > 2 and trail[2].s < s - party.reach do
			table.remove(trail, 1)
		end
	end
end

-- the heading to use where the trail gives none: the leader's last laid heading, else the way the leader faces
local function headingOf(party: Party): Vector3
	if party.heading ~= nil then
		return party.heading
	end
	local look = flat(party.members[1].root.CFrame.LookVector)
	return if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
end

-- the point back studs behind the leader's feet along its trail, and the trail's heading there (flat, unit); at or
-- before the leader's feet when back is 0 or less
local function trailAt(party: Party, back: number): (Vector3, Vector3)
	local trail = party.trail
	local head = NpcSense.feetOf(party.members[1])
	local last = trail[#trail]
	local nextP, nextS = head, last.s + (flat(head) - flat(last.p)).Magnitude
	local want = nextS - math.max(back, 0)
	for i = #trail, 1, -1 do
		local q = trail[i]
		if q.s <= want then
			local span = nextS - q.s
			local u = if span > 1e-6 then (want - q.s) / span else 0
			local way = flat(nextP) - flat(q.p)
			return q.p:Lerp(nextP, u), if way.Magnitude > 1e-3 then way.Unit else headingOf(party)
		end
		nextP, nextS = q.p, q.s
	end
	return trail[1].p, headingOf(party)
end

-- the slots before a change are kept for the members' lags
function NpcParty.lay(party: Party, npc: Npc, dir: Vector3, M: Manners, sensed: Sensed)
	local F = M.Formation
	party.heading, party.crowd = dir, sensed.crowd
	if sensed.crowd then
		return
	end
	local width = (if sensed.left ~= nil then sensed.left else M.Probe)
		+ (if sensed.right ~= nil then sensed.right else M.Probe)
	if sensed.oncoming then
		width -= M.Pass
	end
	local n = #party.members
	local bare = NpcFormation.span((NpcFormation.layout(n, width, F)))
	if party.bare ~= bare then
		if party.bare ~= nil and bare < party.bare then
			WalkStats.count("narrowed", npc.group)
		end
		party.prevSlots, party.layoutAt = party.slots, os.clock()
		party.slots = NpcFormation.slots(n, width, party.seed, F)
		party.span, party.bare = NpcFormation.span(party.slots), bare
	end
end

-- a member waits for its leader to start walking with slots laid out (StartWait at most), then its lag: nil when it
-- may follow, else its End (Halted: keep() came false; Released: the leader never started or its walk ended)
local function awaitStart(party: Party, lag: number, keep: (() -> boolean)?, cfg: NpcBody.Cfg, F: Manners): string?
	local t0 = os.clock()
	while not (party.walking and party.slots ~= nil and #party.trail > 0) do
		if keep ~= nil and not keep() then
			return End.Halted
		end
		if party.done or os.clock() - t0 > F.StartWait then
			return End.Released
		end
		task.wait(cfg.Tick)
	end
	if lag > 0 then
		task.wait(lag)
	end
	return nil
end

-- where a member heads from feet (its slot's lookahead aim, or tp, the trail's point), or nil when neither way is
-- clear; counted as sidestepRefused when the slot's way turns unclear
local function wayFor(npc: Npc, feet: Vector3, aim: Vector3, tp: Vector3, was: string?, M: Manners): string?
	local cfg = npc.cfg
	local way = if NpcCast.fits(aim, tp.Y, cfg) and NpcSense.clearLine(feet, aim, cfg, M)
		then WAY.Slot
		elseif NpcSense.clearLine(feet, tp, cfg, M) then WAY.Trail
		else nil
	if way ~= WAY.Slot and was == WAY.Slot then
		WalkStats.count("sidestepRefused", npc.group)
	end
	return way
end

-- a member's walk in its party's formation (the header): its End, and the last time it moved ProgressMin, since when
-- (its walk's last progress before the formation) when it never did: its walk's stuck clock carries on from there
function NpcParty.follow(
	npc: Npc,
	party: Party,
	goal: Vector3,
	reach: number,
	keep: (() -> boolean)?,
	M: Manners,
	since: number
): (string, number)
	local cfg, F = npc.cfg, M.Formation
	local h = npc.humanoid
	local i = party.index[npc]
	local lag = if party.lags[i] ~= nil then party.lags[i] else 0
	local started = awaitStart(party, lag, keep, cfg, F)
	if started ~= nil then
		return started, since
	end
	local leader = party.members[1]
	local senseAt, left, right, way = -math.huge, nil, nil, nil
	-- its MoveTo and WalkSpeed are written on a change past cfg.Drive's tolerances (NpcDrive)
	local move = NpcDrive.newMove()
	-- the stall guard: where it last moved ProgressMin from, and when (this stint's start at first); and its last move
	local movedFrom, stallAt, movedAt = npc.root.Position, os.clock(), since
	while true do
		if keep ~= nil and not keep() then
			return End.Halted, movedAt
		end
		local slots = party.slots
		local partyGoal = party.goal
		if not party.walking or party.crowd or slots == nil or partyGoal == nil then
			return End.Released, movedAt
		end
		local pos = npc.root.Position
		local now = os.clock()
		if (flat(pos) - flat(movedFrom)).Magnitude >= cfg.ProgressMin then
			movedFrom, stallAt, movedAt = pos, now, now
		elseif now - stallAt > cfg.BlockedTime then
			-- wedged short of its slot (a plinth's corner): its own path from here
			WalkStats.count("stalls", npc.group)
			return End.Released, movedAt
		end
		local g = (flat(pos) - flat(goal)).Magnitude
		if NpcPlan.reached(pos, goal, reach, cfg.StandStep, NpcBody.rootHeight(npc)) then
			return End.Arrived, movedAt
		end
		if g <= F.Release or (flat(leader.root.Position) - flat(partyGoal)).Magnitude <= F.Release then
			return End.Released, movedAt
		end
		local prev = party.prevSlots
		local slot = (if prev ~= nil and now - party.layoutAt < lag then prev else slots)[i]
		local tp, dir = trailAt(party, slot.back)
		local rx, rz = NpcManners.right(dir.X, dir.Z)
		local across = Vector3.new(rx, 0, rz)
		local s = (flat(pos) - flat(tp)):Dot(across)
		local sensed = now >= senseAt
		if sensed then
			senseAt = now + M.SenseTick
			if NpcSense.crowdAt(M, pos) ~= nil then
				WalkStats.count("crowd", npc.group)
				return End.Released, movedAt
			end
			local feet = NpcSense.feetOf(npc)
			left, right = NpcSense.probe(feet, -across, cfg, M), NpcSense.probe(feet, across, cfg, M)
		end
		local lo, hi = NpcManners.band(s, left, right, M, true)
		local spot = tp + across * math.clamp(slot.side, lo, hi)
		if (flat(spot) - flat(pos)).Magnitude > F.CatchUp then
			return End.Released, movedAt
		end
		-- head a lookahead past the slot along the way, so it walks on rather than stopping at it, when that point
		-- fits and the way to it is clear; else to its slot's own point on the trail (the leader walked it) when the way
		-- to that is clear; else (a plinth between) it walks its own path
		local aim = spot + dir * M.FadeNear
		if sensed then
			way = wayFor(npc, NpcSense.feetOf(npc), aim, tp, way, M)
		end
		if way == WAY.Trail then
			aim = tp
		elseif way == nil then
			return End.Released, movedAt
		end
		local along = (flat(spot) - flat(pos)):Dot(dir)
		if along > F.SlotSlack then
			party.lagging[i] = true
		else
			party.lagging[i] = nil
		end
		local share = if along > F.SlotSlack then 1 elseif along < -F.SlotSlack then F.AheadSlow else F.LeaderPace
		NpcDrive.speed(h, party.pace * share, cfg.Drive)
		NpcDrive.moveTo(h, move, aim, cfg.Drive, now)
		NpcBody.animate(npc)
		task.wait(cfg.Tick)
	end
end

function NpcParty.apart(party: Party, bodies: { NpcSense.Body }): { NpcSense.Body }
	local mine: { [Model]: boolean } = {}
	for _, member in party.members do
		mine[member.model] = true
	end
	local out = {}
	for _, b in bodies do
		if not mine[b.model] then
			table.insert(out, b)
		end
	end
	return out
end

function NpcParty.mayRejoin(npc: Npc, party: Party, goal: Vector3): boolean
	local F = npc.cfg.Manners.Formation
	local slots, partyGoal = party.slots, party.goal
	if not party.walking or slots == nil or partyGoal == nil or party.crowd or #party.trail == 0 then
		return false
	end
	local pos = npc.root.Position
	if
		(flat(pos) - flat(goal)).Magnitude <= F.Release
		or (flat(party.members[1].root.Position) - flat(partyGoal)).Magnitude <= F.Release
	then
		return false
	end
	local slot = slots[party.index[npc]]
	local tp, dir = trailAt(party, slot.back)
	local rx, rz = NpcManners.right(dir.X, dir.Z)
	local spot = tp + Vector3.new(rx, 0, rz) * slot.side
	return (flat(spot) - flat(pos)).Magnitude <= F.CatchUp
end

return table.freeze(NpcParty)
