--!strict
-- The club's dancers (ClubLife): the pit's Dancers' dance -> sit -> dance cycle and the VIP floor's VipDancers' endless
-- dancing, each in its own area (npc.area). State in the venue's ClubLifeState (S.eventOn, S.clubDance), S first in
-- every call; spots and seats through
-- ClubLifeSpots; the stint itself is DanceStint's, the rule a show venue's crowd dances by too.
--
--   ClubLifeDancer.dancerLoop(S, npc, dancing, first)
--       -- a pit dancer for ever (no sitting during the club event): dancing (or seated when not), first the time left
--       -- in the state it starts in; it dances DanceTime at a free spot, walks to a free seat (goSit) and sits SitTime,
--       -- then walks back to a free spot (goDance); with no spot to be had it waits BlockedTime where it stands
--   ClubLifeDancer.vipLoop(S, npc)
--       -- a VIP floor dancer dances for ever: stint after stint on its spot, drifting over the floor's spots, never
--       -- sitting; one with no spot (pushed off and its spot taken) waits where it stands, then walks to another
--   ClubLifeDancer.walkIn(S, npc)       -- a pit dancer just in by the lift front: to a free spot, then dancerLoop's cycle
--   ClubLifeDancer.extraLoop(S, npc)
--       -- a crowd level's extra dancer (ClubLifeExtras', on the pit's spots): dances stint after stint like a VIP
--       -- floor dancer, never sitting, until it is leaving (npc.leaving), then gives up its spot
--   ClubLifeDancer.staying(S, npc) -> boolean
--       -- whether npc stays in the club: not leaving (npc.leaving), and, for the fixed cast (npc.castKind, the pit's
--       -- and the VIP floor's), while the crowd level wants it (S.castOn: not Off). A dancer no longer staying ends its
--       -- stint or its sit at the next Tick and walks out by the lift front (ClubLifeExit.leave), turning back if it is
--       -- wanted again before it is gone
--   ClubLifeDancer.danceTrack(S, npc) -> (action, name)
--       -- npc's next move from ClubDance, at its tempo, beat and hype (a DJ's too), and the track and name playing
--   ClubLifeDancer.throwOnDrop(S, payload)
--       -- the drop signal's listener for the glowstick throw: on a peak, some of the pit's dancers holding sticks each
--       -- throw one toward the pit's centre (ClubCrowdThrow's rule, ClubThrow.throwFrom)
--
-- A stint (dance): on npc.spot for its duration (held while the club event is on; when it ends the stint runs on
-- part-way through a new one, so the dancers leave the floor one at a time), facing the DJ (an AlignOrientation,
-- AutoRotate off) at DriftSpeed: the move changes every MoveChange seconds; every DriftGap seconds it drifts to a free
-- spot DriftReach away; pushed SpotReach off its spot, it shuffles back after SettleTime. While ClubDance holds it in a
-- crowd moment or a Jumpstyle pair (clubDance:held) it neither drifts nor shuffles. The stint may come with
-- glowsticks, held till it ends (clubDance:stint and rest); a glass in its hand is held up over every move (glassArm,
-- checked every Tick), and put down as the stint ends. A drift or shuffle ends on arrival within SpotReach; one that
-- has not got there by DriftTimeout, or a dancer pushed further than WalkBackReach off its spot (off the floor's
-- reach), walks back (NpcWalk.walkBack: on the navmesh, set onto the spot only when stuck, the reason warned).
-- With the clients playing the NPCs (ClubAnim.on, brief 61 item 242) the glass arm is the body's Over slot, published
-- as it goes on (looped, at Kit.Bars.GlassHold's priority and fade) and stopped as it goes off; the moves are ClubDance's
-- records.
-- Mirror of studio/club/ClubLifeDancer.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Geo = require("./ClubLifeGeo")
local Spots = require("./ClubLifeSpots")
local DanceStint = require("./DanceStint")
local ClubCrowdThrow = require("./ClubCrowdThrow")
local ClubThrow = require("./ClubThrow")

local Exit = require("./ClubLifeExit")
local ClubAnim = require("./ClubAnim")

local Kit, NpcBody, NpcWalk, Claims, SeatGroups, GlassHold =
	D.Kit, D.NpcBody, D.NpcWalk, D.Claims, D.SeatGroups, D.GlassHold
local C = Kit.ClubLife
local flat = Geo.flat
-- goDance's NpcWalk.walkTo opts: quiet, its walk-failure line warned once after its last try (NpcWalk.reportFail)
local QUIET = table.freeze({ quiet = true })
-- the part of a walk's Fail record (NpcWalk.walkTo's third return, WalkFail.Fail) goDance reads
type WalkFail = { stepOut: boolean? }

-- the glass arm's priority: the Enum.AnimationPriority item Kit.Bars.GlassHold.Priority names
local GLASS_PRIORITY = Enum.AnimationPriority:FromName(Kit.Bars.GlassHold.Priority)
if GLASS_PRIORITY == nil then
	warn("ClubLifeDancer: Kit.Bars.GlassHold.Priority names no AnimationPriority: the dancers hold no glass up")
end

type S = State.State

local ClubLifeDancer = {}

function ClubLifeDancer.staying(S: S, npc: State.Npc): boolean
	return npc.leaving ~= true and (npc.castKind == nil or S.castOn)
end
local staying = ClubLifeDancer.staying

function ClubLifeDancer.danceTrack(S: S, npc: State.Npc): (AnimationTrack?, string?)
	S.clubDance:play(npc)
	return npc.action, if npc.club ~= nil then npc.club.name else nil
end

-- a drink in hand while dancing (6b2, decision 22; GlassHold, Kit.Bars.GlassHold): npc's glass arm on while `dancing`
-- with a glass in its hand (its HeldKind Kit.Bars.HeldKind, as the champagne tower's pour gives one), else off; its
-- holder made the first time
-- the clients' play: the glass arm on the Over slot, changed only when it goes on or off
local function clientGlass(S: S, npc: State.Npc, want: boolean)
	if want == (npc.glassOn == true) then
		return
	end
	npc.glassOn = want
	local G = Kit.Bars.GlassHold
	local names = ClubAnim.names()
	if want then
		ClubAnim.play(npc, S.venue.id, names.Slot.Over, {
			id = G.Anim,
			clock = names.Clock.Server,
			start = workspace:GetServerTimeNow(),
			rate = 1,
			looped = true,
			priority = G.Priority,
			fade = G.Fade,
		})
	else
		ClubAnim.stop(npc, names.Slot.Over, G.Fade)
	end
end

local function glassArm(S: S, npc: State.Npc, dancing: boolean)
	local G = Kit.Bars.GlassHold
	if npc.glass == nil then
		npc.glass = GlassHold.new(function()
			if GLASS_PRIORITY == nil then
				return nil -- warned once, as this module loads
			end
			return NpcBody.loadTrack(npc.animator, G.Anim, GLASS_PRIORITY, true)
		end)
	end
	local held = npc.model:GetAttribute(Kit.Food.Eat.HeldKindAttribute)
	local want = GlassHold.wants(dancing, true, held, Kit.Bars.HeldKind)
	if ClubAnim.on() then
		clientGlass(S, npc, want and GLASS_PRIORITY ~= nil and G.Anim ~= nil and G.Anim ~= 0)
		return
	end
	npc.glass.sync(want, G.Fade)
end

-- the stint's calls on this venue's state (DanceStint's Floor)
local function floorOf(S: S): DanceStint.Floor
	return {
		C = C,
		rng = S.rng,
		clock = os.clock,
		eventOn = function(): boolean
			return S.eventOn
		end,
		play = function(npc: State.Npc)
			ClubLifeDancer.danceTrack(S, npc)
		end,
		held = function(npc: State.Npc): boolean
			return S.clubDance:held(npc)
		end,
		stint = function(npc: State.Npc)
			S.clubDance:stint(npc)
		end,
		rest = function(npc: State.Npc)
			S.clubDance:rest(npc)
		end,
		hold = NpcBody.hold,
		setAction = NpcBody.setAction,
		animate = NpcBody.animate,
		freeSpot = function(npc: State.Npc, near: Vector3): number?
			return Spots.freeSpot(S, npc, near)
		end,
		release = Claims.release,
		facing = function(feet: Vector3): CFrame
			return Spots.danceFacing(S, feet)
		end,
		walkBack = NpcWalk.walkBack,
		walkOff = function(_npc: State.Npc, fn: () -> ())
			fn() -- on the dancer's own thread: the walk yields there
		end,
		warn = function(message: string)
			warn(message)
		end,
	}
end

-- Dance on npc.spot for duration (the header's "A stint")
local function dance(S: S, npc: State.Npc, duration: number)
	local floor = floorOf(S)
	local st = DanceStint.begin(floor, npc, duration)
	while DanceStint.running(floor, st, os.clock()) and npc.model.Parent ~= nil and staying(S, npc) do
		task.wait(C.Tick)
		DanceStint.tick(floor, npc, st, os.clock())
		glassArm(S, npc, true)
	end
	glassArm(S, npc, false)
	DanceStint.finish(floor, npc)
end

-- how goDance's warning names the last walk's step out of a pocket, which NpcWalk.walkTo takes before its first plan
-- (its Fail record's stepOut): none when the walk left no record, stepped out, or no step out (room at its feet, or
-- none near: NpcWalk.roomNear)
local STEP_OUT_TEXT =
	table.freeze({ none = "no step out", stepped = "stepped out", room = "room at its feet or none near" })
local function stepOutText(fail: WalkFail?): string
	if fail == nil then
		return STEP_OUT_TEXT.none
	end
	return if fail.stepOut == true then STEP_OUT_TEXT.stepped else STEP_OUT_TEXT.room
end

-- the warning as goDance sets npc onto a spot: why, the last spot it walked to and where it stood before that walk,
-- and that walk's step out of a pocket
local function warnSetOnto(npc: State.Npc, why: string, from: Vector3, to: Vector3, fail: WalkFail?)
	warn(
		string.format(
			"ClubLifeDancer: %s set onto a dancing spot: %s (walked from %.0f,%.0f,%.0f to %.0f,%.0f,%.0f; %s)",
			tostring(npc.name),
			why,
			from.X,
			from.Y,
			from.Z,
			to.X,
			to.Y,
			to.Z,
			stepOutText(fail)
		)
	)
end

-- walk to a free spot in its area (TargetTries spots), else (stuck on every try) reset onto one, the reason warned
-- with the last spot tried and where that walk started; true when standing on a spot. Each try's walk steps out of a
-- pocket before its first plan (NpcWalk.walkTo) and walks quiet: the walk-failure line is warned once, after the last
-- try (NpcWalk.reportFail, with the tries made and whether any stepped out), so a walk a later try recovers warns
-- nothing.
local function walkToSpot(S: S, npc: State.Npc): boolean
	if npc.humanoid.SeatPart ~= nil then
		Spots.standUp(npc)
	end
	local spots = npc.area.spots
	local why: string? = nil
	local from: Vector3?, to: Vector3? = nil, nil -- the last walk's start and spot
	local fail = nil -- the last walk's Fail record (WalkFail.Fail, its type from NpcWalk.walkTo)
	local tries, stepped = 0, false
	for _ = 1, C.TargetTries do
		local i = Spots.freeSpot(S, npc)
		if i == nil then
			break
		end
		npc.spot = i
		from, to = npc.root.Position, spots[i]
		local arrived
		arrived, why, fail = NpcWalk.walkTo(npc, spots[i], C.SpotReach, nil, nil, nil, nil, QUIET)
		tries += 1
		if fail ~= nil and fail.stepOut == true then
			stepped = true
		end
		if arrived then
			return true
		end
		Spots.release(npc)
	end
	if to ~= nil then
		NpcWalk.reportFail(npc, to, false, why, fail, tries, stepped)
	end
	local i = Spots.freeSpot(S, npc)
	if i == nil then
		return false
	end
	npc.spot = i
	if why ~= nil and from ~= nil and to ~= nil then
		warnSetOnto(npc, why, from, to, fail)
	end
	NpcWalk.setOnto(npc, spots[i], Spots.danceFacing(S, spots[i]).Rotation)
	return true
end

-- walkToSpot, the venue's door held for it when npc is on the way in from outside (ClubLifeExit.through)
local function goDance(S: S, npc: State.Npc): boolean
	return Exit.through(S, npc, function(): boolean
		return walkToSpot(S, npc)
	end)
end

-- the seat claimed, walk to its approach points (TargetTries of them; a bench seat's from its open end) and sit: true
-- when seated; else the seat given up, whether a walk failed or it could not sit, and the last reason
local function trySeat(S: S, npc: State.Npc, seat: Seat): (boolean, boolean, string?)
	Claims.claim(seat, npc)
	npc.seat, npc.approach = seat, nil
	local bench = SeatGroups.bench(seat, S.cfg, NpcWalk.approaches, Kit.Npc.PartyMax)
	local first = if bench ~= nil then bench.from else seat
	local points = if bench ~= nil then bench.points else SeatGroups.approaches(seat, S.cfg, NpcWalk.approaches)
	local failed, lastWhy = false, nil
	for k = 1, math.min(#points, C.TargetTries) do
		local arrived, why = NpcWalk.walkTo(npc, points[k], C.SitReach)
		if arrived then
			npc.approach = points[k]
			break
		end
		failed, lastWhy = true, why
	end
	-- sat from where it stands: within SitReach of the approach it got to
	if
		npc.approach ~= nil
		and (flat(npc.root.Position) - flat(npc.approach)).Magnitude <= C.SitReach
		and seat.Occupant == nil
		and (bench == nil or SeatGroups.clear(bench, nil))
	then
		NpcBody.sitDown(npc, first)
		task.wait(C.Tick)
		if npc.humanoid.SeatPart == first and (bench == nil or NpcWalk.slide(npc, first, seat, bench.path)) then
			NpcBody.animate(npc)
			return true, false, nil
		end
		NpcBody.unseat(npc)
	end
	if npc.approach ~= nil then
		-- got there but could not sit (taken meanwhile, or the bench's way blocked)
		failed, lastWhy = true, N.Why.CouldNotSit
	end
	Claims.release(seat, npc)
	npc.seat, npc.approach = nil, nil
	return false, failed, lastWhy
end

-- walk to a free seat (TargetTries seats, a random one of the nearest SeatChoice each time, so dancers spread over the
-- club) and sit; true when seated. A bench seat with no near place to stand (SeatGroups.bench) is taken from its
-- bench's open end and slid into (NpcWalk.slide), when no one sits on the way. Every try failing is said once, in plan
-- coordinates.
local function goSit(S: S, npc: State.Npc): boolean
	local candidates = Spots.freeSeats(S)
	local pos = npc.root.Position
	table.sort(candidates, function(a, b)
		return (a.Position - pos).Magnitude < (b.Position - pos).Magnitude
	end)
	local tries = 0
	local lastWhy: string?, lastSeat: Seat? = nil, nil
	while #candidates > 0 and tries < C.TargetTries do
		tries += 1
		local seat = table.remove(candidates, S.rng:NextInteger(1, math.min(C.SeatChoice, #candidates))) :: Seat
		if Claims.isFree(seat) and seat.Occupant == nil then
			local seated, failed, why = trySeat(S, npc, seat)
			if seated then
				return true
			elseif failed then
				lastWhy, lastSeat = why, seat
			end
		end
	end
	if tries > 0 and lastSeat ~= nil then
		local fx, fy = S.geo.planOf(pos)
		local tx, ty = S.geo.planOf(lastSeat.Position)
		warn(
			string.format(
				"ClubLifeDancer: %s could not reach a seat: %s (from %.0f, %.0f to %.0f, %.0f)",
				tostring(npc.name),
				tostring(lastWhy),
				fx,
				fy,
				tx,
				ty
			)
		)
	end
	return false
end

-- sit for duration, or until the club event starts; a bench seat is left the way it was taken: once no one sits on the
-- way (at most Kit.Npc.RegroupWait past the slides out of every seat on its way nearer the open end, each a sitter's
-- who goes first: NpcWalk.queueWait, as LifeWalk.standUp waits), along the bench to its open end; then it steps off
-- the seat onto the floor, so the next path starts there (NpcWalk.stepOff): slid out, to the end seat's own approach
-- (SeatGroups.leaveTo; a dancer placed on an inner seat holds one inside the bench), else to npc.approach
local function sit(S: S, npc: State.Npc, duration: number)
	local stop = os.clock() + duration
	while os.clock() < stop and npc.humanoid.SeatPart ~= nil and not S.eventOn and staying(S, npc) do
		task.wait(C.Tick)
		NpcBody.animate(npc)
	end
	local seat = npc.seat
	local bench = if seat ~= nil and npc.humanoid.SeatPart == seat
		then SeatGroups.bench(seat, S.cfg, NpcWalk.approaches, Kit.Npc.PartyMax)
		else nil
	local slid = false
	if bench ~= nil then
		-- a sitter on the way's seat i (from its open end) slides out past i - 1 seats
		local passes = {}
		for i = 1, #bench.path - 1 do
			passes[i] = i - 1
		end
		local clearBy = os.clock() + NpcWalk.queueWait(Kit.Npc.RegroupWait, C.SlideTime, passes)
		while not SeatGroups.clear(bench, npc.humanoid) and os.clock() < clearBy do
			task.wait(C.Tick)
		end
		if SeatGroups.clear(bench, npc.humanoid) and NpcWalk.slide(npc, seat, bench.from, bench.path) then
			seat, slid = bench.from, true
		end
	end
	Spots.standUp(npc)
	local off = SeatGroups.leaveTo(bench, slid, npc.approach)
	npc.approach = nil
	if seat ~= nil and off ~= nil then
		NpcWalk.stepOff(npc, seat, off)
	end
	task.wait(C.Tick)
	NpcBody.animate(npc)
end

-- out by the lift front (it is no longer staying): true once it is gone, false when it is back (wanted again), its
-- seat and spot given up on the way
local function gone(S: S, npc: State.Npc): boolean
	return Exit.leave(S, npc, function(): boolean
		return staying(S, npc)
	end)
end

-- the pit dancer's cycle from dancing (on a spot) or not (no spot yet): dance, sit, dance again, while it stays
local function cycle(S: S, npc: State.Npc, dancing: boolean, first: number?)
	while npc.model.Parent ~= nil do
		if not staying(S, npc) then
			if gone(S, npc) then
				return
			end
			dancing = false
		end
		if not dancing then
			-- no spot to be had, or back from the way out: wait where it stands, then try again
			task.wait(C.BlockedTime)
			dancing = goDance(S, npc)
			continue
		end
		dance(S, npc, if first ~= nil then first else S.rng:NextNumber(C.DanceTime[1], C.DanceTime[2]))
		first = nil
		Spots.release(npc)
		if not S.eventOn and staying(S, npc) and goSit(S, npc) then
			sit(S, npc, S.rng:NextNumber(C.SitTime[1], C.SitTime[2]))
		end
		dancing = staying(S, npc) and goDance(S, npc)
	end
end

function ClubLifeDancer.dancerLoop(S: S, npc: State.Npc, dancing: boolean, first: number?)
	if not dancing then
		sit(S, npc, first :: number)
		first = nil
		dancing = staying(S, npc) and goDance(S, npc)
	end
	cycle(S, npc, dancing, first)
end

function ClubLifeDancer.walkIn(S: S, npc: State.Npc)
	cycle(S, npc, goDance(S, npc), nil)
end

function ClubLifeDancer.vipLoop(S: S, npc: State.Npc)
	while npc.model.Parent ~= nil do
		if not staying(S, npc) then
			Spots.release(npc)
			S.vipDancing -= 1
			if gone(S, npc) then
				return
			end
			S.vipDancing += 1
		end
		if npc.spot ~= nil then
			dance(S, npc, S.rng:NextNumber(C.DanceTime[1], C.DanceTime[2]))
		else
			task.wait(C.BlockedTime)
			goDance(S, npc)
		end
	end
	Spots.release(npc)
end

function ClubLifeDancer.extraLoop(S: S, npc: State.Npc)
	while npc.model.Parent ~= nil and staying(S, npc) do
		if npc.spot ~= nil then
			dance(S, npc, S.rng:NextNumber(C.DanceTime[1], C.DanceTime[2]))
		else
			task.wait(C.BlockedTime)
			if staying(S, npc) then
				goDance(S, npc)
			end
		end
	end
	Spots.release(npc)
end

-- the pit's dancers holding sticks now
local function stickHolders(S: S): { State.Npc }
	local holders = {}
	for _, npc in S.npcs do
		if npc.area == S.geo.pitArea and ClubCrowdThrow.holding(npc, C.StickName) then
			table.insert(holders, npc)
		end
	end
	return holders
end

function ClubLifeDancer.throwOnDrop(S: S, payload: unknown)
	-- a payload with no cue table is warned by ClubLifeMusic.onDrop, which hears the same signal
	ClubCrowdThrow.onDrop(payload, {
		holders = function(): { State.Npc }
			return stickHolders(S)
		end,
		centre = S.geo.pitCenter,
		rng = S.rng,
		throwFrom = ClubThrow.throwFrom,
		aim = Vector3.new,
	})
end

return table.freeze(ClubLifeDancer)
