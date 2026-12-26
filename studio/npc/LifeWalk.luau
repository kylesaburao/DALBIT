--!strict
-- The house life's doors and walking (6b3-L, the Life split): a walker (a guest, a server, the host) walks to a goal on
-- the navmesh (NpcWalk.walkTo) holding the swing doors on its way open, tries again while it is blocked, steps out of a
-- pocket, follows a route's scripted hops, is set onto its place only after a walk gave up, sits down and stands up
-- (bench slides included), and carries out a Walk want. A walker is a record { name, npc (LifeBodies'), at (the venue it
-- last walked into), want, party?, seat?, ... } that the party, staff and host modules make; this module sets walking,
-- doorVenues, at, mayBeIn (a venue a walk headed into and ended short of: go holds its doors too), approach, bench,
-- benchMemo, seat, clubSeat and lost on it. The doors it holds are S.held.
--
--   LifeWalk.holdDoors(venues)   -- hold those venues' doors open now (their HoldOpen), and wait for any that was shut to
--                                -- swing open (its SwingTime) and settle (Kit.Npc.DoorSettle)
--   LifeWalk.alone(opts)         -- walk opts without the party's handle: a try after the party's walk walks alone
--   LifeWalk.go(r, goal, reach, to, keep, opts, path, direct) -> (arrived, why) -- walk r to goal, from the venue it is
--                                -- in toward venue to, while keep() says so, along path when given (see below)
--   LifeWalk.lose(r, why)        -- r's body is lost (warned once): something other than the house holds or moves it
--   LifeWalk.placed(r, feet)     -- whether r's body stands on feet (within SpotReach and StandStep)
--   LifeWalk.setOnto(r, feet, toward, why, what) -- the reset: set r onto feet after a walk gave up; false (lost) when
--                                -- the body is not there after
--   LifeWalk.face(r, toward)     -- turn r where it stands to face a point
--   LifeWalk.standUp(r)          -- off its seat (a bench seat the way it was taken, off by its end), its club seat's
--                                -- claim given up
--   LifeWalk.takeSeat(r, seat, force, to, opts, keep?) -- walk to one of seat's approaches and sit (true when seated)
--   LifeWalk.benchOf(r, seat, fresh, leaving) -- seat's bench lookup (SeatGroups.bench) for r's sitting (BenchMemo,
--                                -- on r.benchMemo): found afresh when fresh (a seat want), else the one kept for seat;
--                                -- leaving (a stand-up) takes it, leaving the next seat's as it was; one sitting finds
--                                -- it once, at its seat want, and its take and stand-up read it
--   LifeWalk.walkOpts(want)      -- a want's NpcWalk.walkTo opts: its manners and its party's walk handle
--   LifeWalk.followRoute(r, points, hops, keep) -- a route with scripted steps (FoodBus.route's hops)
--   LifeWalk.walkWant(r, want)   -- carry out a Walk want (its fields below); true when r got there. A want's stepIn
--                                -- is walked straight into a lift car (step); a walker standing on one of its row
--                                -- places (r.post, r.pickup) walking elsewhere first steps straight out of the row to
--                                -- the place's out point (LifePlaces.place's out, r.pickupOut)
--   LifeWalk.carOut(r, want)     -- out of a lift car straight first, before any walk (r.carStep(): its arrival's,
--                                -- LifeArrive); false when want's walk halted meanwhile
--   LifeWalk.step(r, points, reach, keep) -> (arrived?, why) -- a lift car's straight step through points (Lifts'
--                                -- stepOut), leg by leg, when a body's box passes it; nil when not walked
--   LifeWalk.stepInto(r, into, goal, reach, keep, opts, path) -> (arrived?, why) -- into a lift car through its step in
--                                -- (Lifts' stepIn) to cab spot goal: planned to its first point, then straight; nil
--                                -- when not walked
--   LifeWalk.doorVenues(from, to) -- the venues whose swing doors a walk from `from` to `to` passes (nil within one)
-- Kit values: Kit.Npc (DoorSettle, StandStep, NarrowVenues, AgentRadius, SpotReach, SitReach, TargetTries, RegroupWait,
-- SlideTime, Tick, WalkSpeed, BlockedTime, StuckTime). A wait for a bench's way lasts RegroupWait past every partymate
-- slide queued ahead (NpcSlide.queueWait: taking a seat, the slides in through it, NpcSlide.through, counted again each
-- tick as partymates reach theirs; leaving, the slides out of the seats on its way, NpcSlide.within), so no sitter, the
-- open end's own included, gives up while its partymates slide.
-- Mirror of studio/npc/LifeWalk.luau in the project folder.
local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifeSetup = require(DalbitNpcs.LifeSetup) :: any
local LifeBuilding = require(DalbitNpcs.LifeBuilding) :: any
local LifeBodies = require(DalbitNpcs.LifeBodies) :: any
local BenchMemo = require("./BenchMemo")
local NpcPlan = require("./NpcPlan")
local NpcSlide = require("./NpcSlide")

local NpcBody, NpcWalk, SeatGroups, Claims, HouseRules = D.NpcBody, D.NpcWalk, D.SeatGroups, D.Claims, D.HouseRules
local C = D.Kit.Npc
local Want, What = N.Want, N.What
local facing, unseat, sitDown, rootHeight, animate =
	NpcBody.facing, NpcBody.unseat, NpcBody.sitDown, NpcBody.rootHeight, NpcBody.animate
local planOf, flat = LifeGeo.planOf, LifeGeo.flat
local tracing = LifeSetup.tracing
local overlay = LifeBodies.overlay

-- a walker (a guest, a server, the host) and a want: loose records the party, staff and host modules make
type Walker = any
type WantRecord = any

local LifeWalk = {}

-- ---------------------------------------------------------------- doors and walking
-- the venues whose swing doors a walk from `from` to `to` passes (none within one venue)
local function doorVenues(from: string?, to: string?): { [string]: boolean }?
	if from == to then
		return nil
	end
	local out = nil
	if from and LifeBuilding.doorVenue[from] then
		out = out or {}
		out[from] = true
	end
	if to and LifeBuilding.doorVenue[to] then
		out = out or {}
		out[to] = true
	end
	return out
end

-- hold those venues' doors open now, and wait for any that was shut to swing open (its own SwingTime) and settle
local function holdDoors(venues: { [string]: boolean })
	local wait = 0
	for door, venue in S.doors do
		if venues[venue] and door.Parent then
			if not door:GetAttribute(N.Attr.Open) then
				wait = math.max(wait, door:GetAttribute(N.Attr.SwingTime) or 0)
			end
			if not S.held[door] then
				S.held[door] = true
				door:SetAttribute(N.Attr.HoldOpen, true)
			end
		end
	end
	if wait > 0 then
		task.wait(wait + C.DoorSettle)
	end
end

-- walk opts without the party's handle: a try after the party's walk walks alone, with the same manners
local function alone(opts: any): any
	return if opts and opts.party then { manners = opts.manners } else opts
end

-- a try's NpcWalk.walkTo opts: opts (or none) walking quiet, so go warns a failure once after its last try, and
-- using NpcWalk's plan memo when memo (a house walk's planned tries)
local function quiet(opts: any, memo: boolean?): { [string]: any }
	local q: { [string]: any } = {}
	if opts ~= nil then
		q = table.clone(opts)
	end
	q.quiet = true
	q.memo = memo == true
	return q
end

-- into a goal no path reaches (a slot between two chairs, off the navmesh): a walk to the open floor by it
-- (NpcWalk.stageFor), then straight in from there as a kept path, without manners. walkTo's pcall results, or nil when
-- there is no such floor or that walk found no path either, for go to try again
local function walkIn(npc: any, goal: any, reach: number, keep: (() -> boolean)?, opts: any): (boolean?, any, any, any)
	local stage = NpcWalk.stageFor(npc, goal)
	if stage == nil then
		return nil, nil, nil, nil
	end
	local ok, arrived, why, fail =
		pcall(NpcWalk.walkTo, npc, stage, C.SpotReach, nil, nil, keep, nil, quiet(opts, true))
	if ok and not arrived and why == N.Why.NoPath then
		return nil, nil, nil, nil
	end
	if not ok or not arrived then
		return ok, arrived, why, fail
	end
	local feet = npc.root.Position - Vector3.new(0, rootHeight(npc), 0)
	local straight = { { Position = feet }, { Position = goal } }
	return pcall(NpcWalk.walkTo, npc, goal, reach, nil, straight, keep, nil, quiet({ manners = false }))
end

local function atGoal(npc: any, goal: Vector3, reach: number): boolean
	return NpcPlan.reached(npc.root.Position, goal, reach, C.StandStep, rootHeight(npc))
end

-- walk r (a guest or a server) to goal, from the venue it is in (r.at) toward venue `to`, while keep() (when given)
-- says so, along path (a route's floor points to goal, Vector3s: FoodBus.route's, or a run of followRoute's)
-- instead of a planned one when given, as NpcWalk.walkTo's kept waypoints (records with a Position, the walker's own
-- feet first, as a planned path's start, and goal last); true on
-- arrival, else false and why (NpcWalk.walkTo's reason, or the error). A walk that finds no path is tried again after
-- HouseRules.retryWait (BlockedTime, doubled each try) until StuckTime has passed: the navmesh may be rebuilding round
-- a door or a car that moved. Its caller sets it onto its place once after that, where it does. A walker already there
-- (standing within reach of goal, StandStep of its height) has arrived without a plan, as a plan from its goal can find
-- no path. Each try's walk steps out of a pocket before its first plan (NpcWalk.walkTo); one that found no path on a
-- re-plan from a pocket narrower than the path agent (a chair's end against a rail) steps out of it once a go
-- (NpcWalk.stepOut) and plans again at once. A goal itself in such a pocket (no path to it, from anywhere) is walked
-- into from the open floor by it (walkIn), once a go. Its tries walk quiet (walkTo's opts.quiet), and the walk-failure
-- line is warned once, after the last try, only when it finally gave up Stuck or NoPath (NpcWalk.reportFail, with its
-- retries and whether it stepped out): a walk a retry recovers warns nothing.
-- opts: NpcWalk.walkTo's (manners, party); a party's handle is for its first try only, the tries after it walk alone.
-- direct is NpcWalk.walkTo's: a straight walk where no path is found (a short way out of a narrow spot)
local function go(
	r: Walker,
	goal: any,
	reach: number,
	to: string?,
	keep: (() -> boolean)?,
	opts: any,
	path: { any }?,
	direct: boolean?
): (boolean, string?)
	local npc = r.npc
	if not npc.humanoid.SeatPart and atGoal(npc, goal, reach) then
		return true, nil
	end
	local venues = doorVenues(r.at, to)
	-- a walk that ended short of the venue it headed into may have left the body inside it (r.mayBeIn, walkWant): that
	-- venue's doors are held and its narrow agent used too, so a walk out of it never meets its doors shut
	local maybe: string? = r.mayBeIn
	if maybe ~= nil and maybe ~= to and LifeBuilding.doorVenue[maybe] then
		local held: { [string]: boolean } = if venues ~= nil then venues else {}
		held[maybe] = true
		venues = held
	end
	r.doorVenues, r.walking = venues, true
	if venues then
		holdDoors(venues)
	end
	local narrow = C.NarrowVenues[r.at] or C.NarrowVenues[to] or (maybe ~= nil and C.NarrowVenues[maybe])
	npc.cfg = if narrow then S.narrowCfg else S.cfg
	local waypoints = nil
	if path then
		waypoints = { { Position = npc.root.Position - Vector3.new(0, rootHeight(npc), 0) } }
		for _, p in path do
			table.insert(waypoints, { Position = p })
		end
		if path[#path] ~= goal then
			table.insert(waypoints, { Position = goal })
		end
	end
	-- out: whether go has looked for a way out of a pocket; stepped: whether any try stepped out of one (go's or the
	-- walk's own, its Fail record's)
	-- walkedIn: whether go has tried walking into the goal from the open floor by it (walkIn)
	local since, tries, out, stepped, walkedIn = os.clock(), 0, false, false, false
	local ok, arrived, why, fail
	while true do
		ok, arrived, why, fail =
			pcall(NpcWalk.walkTo, npc, goal, reach, nil, waypoints, keep, direct, quiet(opts, true))
		tries += 1
		if ok and fail ~= nil and fail.stepOut == true then
			stepped = true
		end
		opts = alone(opts)
		if not ok or arrived or why ~= N.Why.NoPath then
			break
		end
		if not out and S.alive and npc.model.Parent and (not keep or keep()) then
			out = true
			if NpcWalk.stepOut(npc) then
				stepped = true
				continue
			end
		end
		if not walkedIn and path == nil and S.alive and npc.model.Parent and (not keep or keep()) then
			walkedIn = true
			local inOk, inArrived, inWhy, inFail = walkIn(npc, goal, reach, keep, opts)
			if inOk ~= nil then
				ok, arrived, why, fail = inOk, inArrived, inWhy, inFail
				tries += 1
				break
			end
		end
		local wait = HouseRules.retryWait(tries, os.clock() - since, C)
		if not wait or not S.alive or npc.model.Parent == nil or (keep and not keep()) then
			break
		end
		task.wait(wait)
	end
	npc.cfg = S.cfg
	r.walking, r.doorVenues = false, nil
	if keep ~= nil and not keep() then
		return false, N.Why.Halted
	end
	if not ok then
		warn("Life: " .. tostring(r.name) .. " could not walk: " .. tostring(arrived))
		return false, N.Why.Error
	end
	if arrived and not atGoal(npc, goal, reach) then
		return false, NpcWalk.Why.Stuck
	end
	NpcWalk.reportFail(npc, goal, arrived, why, fail, tries, stepped)
	return arrived, why
end

-- r's body is lost: something other than this script holds or moves it (a set onto its place did not take, or it
-- keeps being moved off it); warned once. prune takes a lost guest out of its party and the house
local function lose(r: Walker, why: string)
	if r.lost then
		return
	end
	r.lost = true
	local p = r.npc.root.Position
	local x: number, y: number, z: number = p.X, p.Y, p.Z
	warn(string.format("Life: %s lost: %s (at %.0f,%.0f,%.0f, at %s)", tostring(r.name), why, x, y, z, tostring(r.at)))
end

-- whether r's body stands on feet (within SpotReach and StandStep): a set onto it took
local function placed(r: Walker, feet: any): boolean
	return atGoal(r.npc, feet, C.SpotReach)
end

-- set r onto feet (a floor point), facing toward when given: the reset, the only move without walking, made only
-- after a walk gave up (why, warned when given, with what: the want's purpose, e.g. "Post"); never into a lift car.
-- The warning gives plan x and y (from the root, to feet) and r.at, the last venue r walked into (nil before its
-- first walk ends). True when the body is there; one that is not is lost (lose)
local function setOnto(r: Walker, feet: any, toward: any, why: string?, what: string?): boolean
	if why then
		local fx, fy = planOf(r.npc.root.Position)
		local tx, ty = planOf(feet)
		warn(
			string.format(
				"Life: %s set onto its place (%s): %s (from plan %.1f,%.1f to plan %.1f,%.1f, last venue %s)",
				tostring(r.name),
				tostring(what),
				why,
				fx,
				fy,
				tx,
				ty,
				tostring(r.at)
			)
		)
	end
	NpcWalk.setOnto(r.npc, feet, if toward then facing(feet, toward).Rotation else nil)
	if not placed(r, feet) then
		lose(r, "a set onto its place did not take")
		return false
	end
	return true
end

-- turn r where it stands to face a point
local function face(r: Walker, toward: any)
	local npc = r.npc
	local feet = npc.root.Position - Vector3.new(0, rootHeight(npc), 0)
	if (flat(toward) - flat(feet)).Magnitude > 1e-3 then
		npc.model:PivotTo(facing(feet, toward) + Vector3.new(0, rootHeight(npc), 0))
	end
end

-- seat's bench lookup for r's sitting (the header's benchOf)
local function benchOf(r: Walker, seat: any, fresh: boolean, leaving: boolean?): any
	if r.benchMemo == nil then
		r.benchMemo = BenchMemo.new()
	end
	local function find(s: any): any
		return SeatGroups.bench(s, S.cfg, NpcWalk.approaches)
	end
	if fresh then
		return BenchMemo.fresh(r.benchMemo, seat, find)
	elseif leaving == true then
		return BenchMemo.take(r.benchMemo, seat, find)
	end
	return BenchMemo.get(r.benchMemo, seat, find)
end

-- the bench paths of r's partymates' sittings (their slides in and out; the header's bench wait)
local function slidesOf(r: Walker): { { any } }
	local out = {}
	for _, m in (r.party and r.party.members or {}) do
		if m ~= r and m.bench ~= nil then
			table.insert(out, m.bench.path)
		end
	end
	return out
end

-- off its seat (a club seat's claim, the guest's own, given up), stepping back to where it walked up from, or, slid out
-- to a bench's end, to that end seat's own approach (SeatGroups.leaveTo), as ClubLife's sitters do
local function standUp(r: Walker)
	local npc = r.npc
	overlay(npc, nil)
	local seat = npc.humanoid.SeatPart
	-- a bench seat is left the way it was taken: along the bench to the seat it is taken from, once no one sits in the
	-- way (the header's bench wait at most, else straight off it); the sitting's lookup (benchOf), taken as it stands
	-- from it
	local bench = if seat ~= nil then benchOf(r, seat, false, true) else nil
	local slid = false
	if bench then
		local stop = os.clock()
			+ NpcSlide.queueWait(C.RegroupWait, C.SlideTime, NpcSlide.within(bench.path, slidesOf(r)))
		while not SeatGroups.clear(bench, npc.humanoid) and os.clock() < stop do
			task.wait(C.Tick)
		end
		if SeatGroups.clear(bench, npc.humanoid) and NpcWalk.slide(npc, seat, bench.from, bench.path) then
			seat, slid = bench.from, true
		end
	end
	unseat(npc)
	if r.seat and r.clubSeat then
		Claims.release(r.seat, r)
	end
	r.seat, r.clubSeat = nil, false
	local off = SeatGroups.leaveTo(bench, slid, r.approach)
	if seat and off ~= nil then
		-- off the furniture onto the floor, so the next path starts there (NpcWalk.stepOff)
		NpcWalk.stepOff(npc, seat, off)
	end
	r.approach = nil
end

-- whether a partymate of r is still on its way to a seat further along a bench than seat, taken past it
local function behind(r: Walker, seat: any): boolean
	for _, m in (r.party and r.party.members or {}) do
		local b = m ~= r and m.bench
		local w = m.want
		if
			b
			and b.seat ~= seat
			and table.find(b.path, seat)
			and w
			and w.kind == Want.Seat
			and w.seat == b.seat
			and not w.done
			and m.npc
			and m.npc.humanoid.SeatPart ~= b.seat
		then
			return true
		end
	end
	return false
end

-- walk to one of seat's approaches (TargetTries of them) and sit from there; force: set onto the first approach (onto
-- the seat itself when it has none) when no walk got there; true when seated. A bench seat (SeatGroups.bench) is
-- taken from its bench's seat with a near approach and slid into (NpcWalk.slide). Before sitting it waits its turn
-- (the header's bench wait at most): a seat on a partymate's way further in waits for that one to slide past, and a
-- slide waits for no one to sit on its way; a forced guest whose way is still taken is sat straight in.
local function sitAt(r: Walker, seat: any, force: boolean?, to: string?, opts: any, keep: (() -> boolean)?): boolean
	local npc = r.npc
	if not seat.Parent or (keep and not keep()) then
		return false
	end
	local bench = benchOf(r, seat, false)
	r.bench = bench
	local first = if bench then bench.from else seat
	local points = if bench then bench.points else SeatGroups.approaches(seat, S.cfg, NpcWalk.approaches)
	local at = nil
	if not force then
		for k = 1, math.min(#points, C.TargetTries) do
			if keep and not keep() then
				return false
			end
			if go(r, points[k], C.SitReach, to, keep, opts) then
				at = points[k]
				break
			end
			opts = alone(opts)
		end
	end
	if not at then
		if not force then
			return false
		end
		at = points[1] or (first.Position - Vector3.new(0, first.Size.Y / 2, 0))
		setOnto(r, at, first.Position)
	end
	if (keep and not keep()) or not atGoal(npc, at, C.SitReach) then
		return false
	end
	r.approach = at
	r.at, r.mayBeIn = to, nil
	local function blocked()
		return seat.Occupant ~= nil or (bench ~= nil and not SeatGroups.clear(bench, nil)) or behind(r, seat)
	end
	local start = os.clock()
	local function waiting(): boolean
		return os.clock() < start + NpcSlide.queueWait(C.RegroupWait, C.SlideTime, NpcSlide.through(seat, slidesOf(r)))
	end
	while blocked() and waiting() and (not keep or keep()) do
		task.wait(C.Tick)
	end
	if (keep and not keep()) or seat.Occupant or not atGoal(npc, at, C.SitReach) then
		return false
	end
	if bench and not SeatGroups.clear(bench, nil) then
		if not force then
			return false
		end
		bench, first = nil, seat
	end
	sitDown(npc, first)
	task.wait(C.Tick)
	local seated = (not keep or keep()) and npc.humanoid.SeatPart == first
	if seated and bench then
		seated = NpcWalk.slide(npc, first, seat, bench.path, keep) and (not keep or keep())
	end
	if seated then
		r.seat = seat
		animate(npc)
		return true
	end
	unseat(npc)
	return false
end

-- sitAt, with the sitting's bench lookup (benchOf) forgotten when it does not sit, so a later try finds it afresh
local function takeSeat(r: Walker, seat: any, force: boolean?, to: string?, opts: any, keep: (() -> boolean)?): boolean
	local seated = sitAt(r, seat, force, to, opts, keep)
	if not seated and r.benchMemo ~= nil then
		BenchMemo.forget(r.benchMemo)
	end
	return seated
end

-- a want's NpcWalk.walkTo opts: its manners and its party's walk handle
local function walkOpts(want: WantRecord): any
	return { manners = want.manners, party = want.party }
end

-- a straight step through a lift car's doorway (Lifts' stepOut and stepIn), where no planned path is trusted: the
-- navmesh's world-square voxels can close a 5-wide door on a turned landing. From where r stands through points in
-- turn, each leg its own straight walk (a kept path of the leg's two ends, without manners, so no corner is cut past a
-- jamb), the last point reached within reach, the others within SpotReach; only when a body's box passes every leg
-- (NpcWalk.stepClear), else nil, so the caller walks its plan instead. Its walk's result: the last leg's, or the
-- first that did not get there
local function step(r: Walker, points: { any }, reach: number, keep: (() -> boolean)?): (boolean?, string?)
	local npc = r.npc
	local feet = npc.root.Position - Vector3.new(0, rootHeight(npc), 0)
	if not NpcWalk.stepClear(feet, points, npc.cfg) then
		return nil, nil
	end
	local ok, why = true, nil
	for i, p in points do
		ok, why = go(r, p, if i == #points then reach else C.SpotReach, nil, keep, { manners = false }, { p })
		if not ok then
			break
		end
	end
	return ok, why
end

-- into a lift car through its step in (into: Lifts' stepIn), to goal (a cab spot) within reach: the walk planned to
-- into's first point (along path when given), then straight on through the rest to goal (step); nil when that step was
-- not walked (no plan to its first point, or its way not clear), so the caller walks to goal by its plan, else its
-- result
local function stepInto(
	r: Walker,
	into: { any },
	goal: any,
	reach: number,
	keep: (() -> boolean)?,
	opts: any,
	path: { any }?
): (boolean?, string?)
	local reached, why = go(r, into[1], C.SpotReach, nil, keep, opts, path)
	if not reached then
		return if why == N.Why.Halted then false else nil, why
	end
	local way = table.move(into, 2, #into, 1, {})
	table.insert(way, goal)
	return step(r, way, reach, keep)
end

-- out of a lift car straight before any walk of want (LifeWalkers.runWant): r.carStep() gives the step while r stands
-- in one (its arrival's, LifeArrive), the walk going on from wherever it ends; false when want's walk halted meanwhile
-- (a newer want replaced it). A step that cannot be read is warned and left out
local function carOut(r: Walker, want: WantRecord): boolean
	local carStep = r.carStep
	if carStep == nil then
		return true
	end
	local read, out = pcall(carStep)
	if not read then
		warn("Life: " .. tostring(r.name) .. "'s step out of its lift car: " .. tostring(out))
		return true
	end
	if out == nil or #out == 0 then
		return true
	end
	local keep = if want.halt
		then function()
			return r.want == (want.parent or want)
		end
		else nil
	local _, why = step(r, out, C.SpotReach, keep)
	return why ~= N.Why.Halted
end

-- a Walk want: { points (tried in order, TargetTries of them), reach, to (the venue it ends in), reset (set onto the
-- first point when no walk got there), stepIn (a lift car's step in, Lifts' stepIn: the walk is planned to its first
-- point, then goes on straight through the rest to the first of points, step; else as without it), face (a point to
-- face on arrival), what (its purpose, named in a reset's warning: Greet, Regroup, Spot, Gather, Board, Pickup, Post or
-- Table), halt (the walk stops where it is once a newer want replaces it, never reset then; a step of a Ride want halts
-- with that want, its parent), path (a route's waypoints to the first point: FoodBus.route), hops (the route's scripted
-- points, FoodBus.route's: followRoute), manners (false: an exact move, NpcWalk.walkTo's), party (the party's walk
-- handle, setWants'), hold (optional: { ready }, ready(waited) true once the walk may start, waited the seconds held; a
-- visit's star at its greeting, LifeArrive: it stands where it is till then, and a newer want replacing this one ends
-- it there, false)
-- a route with scripted steps (FoodBus.route's hops, 6b2's stepping stones): its walked runs as one NpcWalk path each
-- (go, along the run's points), each hop a scripted leg: the body's pivot moved every Heartbeat along the straight
-- line from where it stands to the hop point, height included (a riser or a stone is climbed, never jumped), over the
-- time its walk takes there (its length over NpcBody.walkSpeed, the body's own pace: a tipsy one's slower, else
-- C.WalkSpeed), facing the way it goes, its velocity the walk's, then set
-- exactly onto the hop point (NpcWalk.setOnto); true at its end, else false and why as go's (a walk that failed, or
-- "Halted" once keep(), asked every frame of a leg, says no: the body stays where it is)
local function followRoute(
	r: Walker,
	points: { any },
	hops: { [number]: any },
	keep: (() -> boolean)?
): (boolean, string?)
	local run = {}
	local function walkRun(): (boolean, string?)
		if #run == 0 then
			return true, nil
		end
		local goal = run[#run]
		local ok, why = go(r, goal, C.SpotReach, nil, keep, nil, if #run > 1 then table.clone(run) else nil)
		table.clear(run)
		return ok, why
	end
	for i, p in points do
		if hops[i] then
			local ok, why = walkRun()
			if not ok then
				return false, why
			end
			local npc = r.npc
			local up = Vector3.new(0, rootHeight(npc), 0)
			local feet = npc.root.Position - up
			local leg = p - feet
			local turn = if (flat(p) - flat(feet)).Magnitude > 1e-3
				then facing(feet, p).Rotation
				else npc.root.CFrame.Rotation
			local span = leg.Magnitude / NpcBody.walkSpeed(npc, C.WalkSpeed)
			local heartbeat = game:GetService("RunService").Heartbeat
			local still = Vector3.zero
			NpcBody.unseat(npc)
			local t = 0
			while t < span do
				t += heartbeat:Wait()
				if keep and not keep() then
					npc.root.AssemblyLinearVelocity = still
					return false, N.Why.Halted
				end
				npc.model:PivotTo(turn + feet + leg * math.min(t / span, 1) + up)
				npc.root.AssemblyLinearVelocity = leg / span
			end
			NpcWalk.setOnto(npc, p, turn)
			npc.root.AssemblyLinearVelocity = still
		else
			table.insert(run, p)
		end
	end
	return walkRun()
end

-- a walk toward venue to that ended short (halted by a newer want, or given up and not set onto its place) may have left
-- the body inside to while r.at still names the venue before: r.mayBeIn keeps to until a walk arrives somewhere (go
-- holds its doors and uses its agent too)
local function endedShort(r: Walker, to: string?)
	if to ~= nil and to ~= r.at then
		r.mayBeIn = to
	end
end

-- a want that holds first (want.hold): stand where it is until hold.ready(waited) says go (true), or a newer want
-- replaces this one (false)
local function holdFirst(r: Walker, want: WantRecord): boolean
	local t0 = os.clock()
	while not want.hold.ready(os.clock() - t0) do
		if r.want ~= (want.parent or want) then
			return false
		end
		task.wait(C.Tick)
	end
	return true
end

-- the point r steps to first when it stands on one of its row places (its post's, its pickup's: LifePlaces.place's out,
-- r.pickupOut) and walks to goal elsewhere, else nil
local function rowOut(r: Walker, goal: any): any?
	local post = r.post
	local stands = {
		{ at = if post ~= nil then post.at else nil, out = if post ~= nil then post.out else nil },
		{ at = r.pickup, out = r.pickupOut },
	}
	for _, stand in stands do
		if stand.out ~= nil and placed(r, stand.at) and (flat(goal) - flat(stand.at)).Magnitude > C.SpotReach then
			return stand.out
		end
	end
	return nil
end

-- out of a row of stands before a walk to goal (rowOut): straight across the row to its out point, without manners,
-- walking on through it, so the way planned from there starts clear of the neighbours on the row; a step that does not
-- get there leaves the walk to plan from where it stands
local function stepOutOfRow(r: Walker, goal: any, keep: (() -> boolean)?)
	local out = rowOut(r, goal)
	if out == nil then
		return
	end
	local npc = r.npc
	local feet = npc.root.Position - Vector3.new(0, rootHeight(npc), 0)
	local straight = { { Position = feet }, { Position = out } }
	local ok, err = pcall(NpcWalk.walkTo, npc, out, C.SpotReach, true, straight, keep, nil, quiet({ manners = false }))
	if not ok then
		warn("Life: " .. tostring(r.name) .. " could not step out of its row: " .. tostring(err))
	end
end

local function walkWant(r: Walker, want: WantRecord): boolean
	if want.hold ~= nil and not holdFirst(r, want) then
		return false
	end
	local ok, why = false, nil
	local keep = if want.halt
		then function()
			return r.want == (want.parent or want)
		end
		else nil
	local opts = walkOpts(want)
	local path = want.path
	if path and want.hops and next(want.hops) then
		-- a route with scripted steps is followed first; the walk goes on from its end to the first point
		ok, why = followRoute(r, path, want.hops, keep)
		path = nil
	end
	-- into a lift car through its step in (stepped: there)
	local into, stepped = want.stepIn, false
	if into ~= nil and why ~= N.Why.Halted then
		local stepOk, stepWhy = stepInto(r, into, want.points[1], want.reach, keep, opts, path)
		path, opts = nil, alone(opts)
		if stepOk ~= nil then
			ok, why, stepped = stepOk, stepWhy, stepOk
		elseif stepWhy ~= nil then
			why = stepWhy
		end
	end
	if not stepped and why ~= N.Why.Halted and want.points[1] ~= nil then
		stepOutOfRow(r, want.points[1], keep)
	end
	for k = 1, if stepped or why == N.Why.Halted then 0 else math.min(#want.points, C.TargetTries) do
		ok, why = go(r, want.points[k], want.reach, want.to, keep, opts, if k == 1 then path else nil)
		if ok or why == N.Why.Halted then
			break
		end
		opts = alone(opts)
	end
	if why == N.Why.Halted or (keep ~= nil and not keep()) then
		if want.what == What.Board and tracing() then
			local x, y = planOf(r.npc.root.Position)
			local tx, ty = planOf(want.points[1])
			print(
				string.format(
					"Life: %s's Board walk halted at plan %.1f,%.1f (to plan %.1f,%.1f)",
					tostring(r.name),
					x,
					y,
					tx,
					ty
				)
			)
		end
		endedShort(r, want.to)
		return false
	end
	if not ok and want.reset and want.points[1] then
		ok = setOnto(r, want.points[1], want.face, why, want.what)
	end
	if ok then
		r.at, r.mayBeIn = want.to, nil
		if want.face then
			face(r, want.face)
		end
	else
		endedShort(r, want.to)
	end
	return ok
end

LifeWalk.doorVenues = doorVenues
LifeWalk.holdDoors = holdDoors
LifeWalk.alone = alone
LifeWalk.go = go
LifeWalk.lose = lose
LifeWalk.placed = placed
LifeWalk.setOnto = setOnto
LifeWalk.face = face
LifeWalk.standUp = standUp
LifeWalk.takeSeat = takeSeat
LifeWalk.benchOf = benchOf
LifeWalk.walkOpts = walkOpts
LifeWalk.followRoute = followRoute
LifeWalk.walkWant = walkWant
LifeWalk.carOut = carOut
LifeWalk.step = step
LifeWalk.stepInto = stepInto

return LifeWalk
