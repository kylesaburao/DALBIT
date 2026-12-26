--!strict
-- The house life's walkers (6b3-L, the Life split): one thread per NPC carries out its newest want, one at a time
-- (runWant: Walk, Seat, Club, Follow, Ride or Stand), and idles between; a guest's thread builds its body, waits for its
-- place, enters and walks; a seated guest's activity; and the Ride want, a ride-along server's trip on the service lift.
-- A want is { kind (LifeNames.Want), epoch (the party's walk it belongs to), stand (once there it stands in its role's
-- Work), and the kind's fields }; the walker sets started, done, ok and at (when it ended) on it.
--
--   LifeWalkers.runWant(r, want) -> boolean -- carry out one want (off its seat first, and out of its arrival's lift
--                                   -- car straight but for Stand: LifeWalk.carOut): walkWant, takeSeat, clubCycle,
--                                   -- Visit.followWant, ride, or Stand (stay where it is)
--   LifeWalkers.walkerLoop(r, idle) -- the NPC's thread: its newest want, else idle(r), every Tick; a body lent to the club
--                                   -- (Visit.lend) waits
--   LifeWalkers.guestIdle(m)        -- a seated guest's activity (Machine.activity) over the sit, Eat by its table's food
--                                   -- (FoodBus.hasFood), each bite and sip calling FoodBus.npcBite (LifeBites), or between bites a seated pose (LifePoses.between); a visit's
--                                   -- member standing in its place its role's Work, a bodyguard's sidestep first
--                                   -- (Visit.guardStep); a walk animation while up
--   LifeWalkers.animateOnly(r)      -- idle by animating only (the servers)
--   LifeWalkers.guestMain(m), guestThread(m) -- a guest's thread (in a pcall: one that errors fails, so its party never
--                                   -- waits on it): build, wait for m.enterAt, enter Workspace.DalbitHouse, walk
--   LifeWalkers.ride(r, want)       -- a Ride want: { from, to (Kit.Lifts floor keys), ticket (the tray's Kitchen ticket
--                                   -- going up with a tray), landing, home }: a rider ticket on the service car
--                                   -- (Lifts.depart with Kit.Lifts.Service.Bank), the tray let onto the car
--                                   -- (S.rideLoad), the ride, the step out; with no ticket, set onto the landing
-- Kit values: Kit.Npc (Tick, SpotReach, LiftWait, NoFoodAnim, FirstBite, FedEat, Once), Kit.Lifts.Service.Bank; the
-- seated poses' through LifePoses.
-- Mirror of studio/npc/LifeWalkers.luau in the project folder.
local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeBodies = require(DalbitNpcs.LifeBodies) :: any
local LifeWalk = require(DalbitNpcs.LifeWalk) :: any
local LifeClub = require(DalbitNpcs.LifeClub) :: any
local Visit = require(DalbitNpcs.LifeCelebParty) :: any
local SeatAssignment = require("./SeatAssignment")
local LifePoses = require("./LifePoses")
local LifeBites = require("./LifeBites")

local Kit, Machine, NpcBody, Lifts, FoodBus = D.Kit, D.Machine, D.NpcBody, D.Lifts, D.FoodBus
local C = Kit.Npc
local Want, What = N.Want, N.What
local animate = NpcBody.animate
local snap = LifeGeo.snap
local makeBody, overlay = LifeBodies.makeBody, LifeBodies.overlay
local go, setOnto, standUp, takeSeat, walkOpts, walkWant =
	LifeWalk.go, LifeWalk.setOnto, LifeWalk.standUp, LifeWalk.takeSeat, LifeWalk.walkOpts, LifeWalk.walkWant
local clubCycle = LifeClub.clubCycle

-- a walker (a guest, a server) and a want: loose records the party and staff modules make
type Walker = any
type Member = any
type WantRecord = any

local LifeWalkers = {}

-- a rider ticket's straight step for its one rider (stepIn or stepOut, k 1), its points snapped onto the floor; nil,
-- warned, when it cannot be read
local function liftStep(r: Walker, read: (number) -> { Vector3 }, way: string): { Vector3 }?
	local ok, points = pcall(read, 1)
	if not ok then
		warn("Life: " .. tostring(r.name) .. "'s step " .. way .. " the service car: " .. tostring(points))
		return nil
	end
	local out = {}
	for i, at in points do
		out[i] = snap(at)
	end
	return out
end

-- A Ride want (a ride-along server, Staff's Riding, and its way home): { from, to (Kit.Lifts floor keys), ticket (the
-- tray's Kitchen ticket id going up with a tray; nil going up for a bill and going home), landing (first the walk to
-- the landing on from: going up for a bill), home (going home: first the walk to the landing on from, last the walk to
-- its post) }. ride is the one riding step: a rider ticket on the service car (Lifts.depart with
-- Kit.Lifts.Service.Bank, one spot), the walk aboard (in through the doorway straight: the ticket's stepIn,
-- LifeWalk.stepInto), the tray let onto the car (Food.rideLoad; kitchenStep loads it during the boarding hold), the
-- doors closed, the ride, the step out at the exits (straight: the ticket's stepOut, LifeWalk.step). Either step that
-- cannot be walked straight is walked by its plan. With no ticket (a floor not live, no spot, a timeout, a
-- boarding walk the hold ran out on) or no landing, the rider is set onto the landing on to and the tray rides alone.
-- True when r stands on to (going home: at its post)
local function ride(r: Walker, want: WantRecord): boolean
	local from, to = want.from, want.to
	local function keep()
		return S.alive and r.want == want and r.npc.model.Parent ~= nil
	end
	if (want.home or want.landing) and from then
		local landing = LifePlaces.landing(from)
		local path, hops = FoodBus.route(from, r.npc, r.npc.root.Position, landing)
		walkWant(r, {
			kind = Want.Walk,
			points = { landing },
			reach = C.SpotReach,
			reset = true,
			what = What.Landing,
			halt = true,
			parent = want,
			path = path,
			hops = hops,
		})
	end
	if not keep() then
		return false
	end
	local ticket, rode = nil, false
	if from and from ~= to and LifePlaces.SERVICE[from] and LifePlaces.SERVICE[to] then
		local ok, res = pcall(Lifts.depart, from, 1, C.LiftWait, to, Kit.Lifts.Service.Bank)
		if not ok then
			warn("Life: " .. tostring(r.name) .. " could not call the service lift: " .. tostring(res))
		end
		ticket = if ok then res else nil
	end
	if ticket and (#ticket.spots == 0 or not keep()) then
		pcall(ticket.release)
		ticket = nil
	end
	if ticket then
		local spot = snap(ticket.spots[1].Position)
		local function boarding()
			return keep() and ticket.holding()
		end
		-- in through the doorway straight (the ticket's stepIn), else by its plan
		local stepped = nil
		local into = liftStep(r, ticket.stepIn, "into")
		if into ~= nil then
			stepped = LifeWalk.stepInto(r, into, spot, C.SpotReach, boarding)
		end
		if stepped == nil then
			go(r, spot, C.SpotReach, nil, boarding)
		end
		if ticket.aboard(r.npc.root.Position) then
			-- aboard: the tray goes on during the hold, then the doors close on both
			if want.ticket and S.toLoad[want.ticket] then
				S.rideLoad[want.ticket] = true
			end
			-- toLoad clears once it is on, or once the ride timer arrived it without the car
			while keep() and ticket.holding() and want.ticket and S.toLoad[want.ticket] do
				task.wait(C.Tick)
			end
			pcall(ticket.close)
			local ok, landed = pcall(ticket.landed, C.LiftWait)
			rode = ok and landed == true
			local exit = rode and ticket.exits[1]
			if exit then
				local feet = snap(exit.Position)
				-- out through the doorway straight (the ticket's stepOut), else by its plan
				local out = liftStep(r, ticket.stepOut, "out of")
				local steppedOut = if out ~= nil then LifeWalk.step(r, out, C.SpotReach, ticket.exiting) else nil
				if steppedOut ~= true then
					go(r, feet, C.SpotReach, nil, ticket.exiting)
				end
				if ticket.aboard(r.npc.root.Position) then
					setOnto(
						r,
						feet,
						exit.Position + exit.LookVector,
						"still in the service car as it stopped waiting",
						What.Exit
					)
				end
			end
			pcall(ticket.out)
		else
			pcall(ticket.release)
		end
	end
	if want.ticket and S.toLoad[want.ticket] then
		S.rideLoad[want.ticket] = true -- not loaded yet: it rides without its server
	end
	if not rode then
		-- the fallback only (no rider ticket, or no landing at to): set onto the landing's pickup in front of the service
		-- door (ServiceLift.stand), never inside the car, which lands shut and opens after the riders it carries are
		-- moved (Kit.Lifts.SettleHold); the rider waits there in Riding till the car's Arrived (or the ride timer)
		local landing = LifePlaces.landing(to)
		if not landing then
			warn("Life: " .. tostring(r.name) .. " has no landing on " .. tostring(to))
			return false
		end
		if not setOnto(r, landing, nil, "no ride on the service lift", What.Ride) then
			return false
		end
	end
	if want.home then
		return walkWant(r, {
			kind = Want.Walk,
			points = { r.post.at },
			reach = C.SpotReach,
			reset = true,
			face = r.post.face,
			what = What.Post,
			halt = true,
			parent = want,
		})
	end
	return true
end

-- a want: { kind = "Walk" (walkWant), "Seat" ({ seat, force, to }), "Club", "Follow" (Visit.followWant), "Ride"
-- (ride) or "Stand" (stay where it is: a guest with no spot in its lift, or aboard as the doors close), epoch (the
-- party's walk it belongs to), stand (once there it stands in its role's Work: a visit's guard at the table, its fans
-- at the lobby) }; the walker sets done, ok and at (when it ended) on it
local function runWant(r: Walker, want: WantRecord): boolean
	if r.npc.humanoid.SeatPart or r.seat then
		standUp(r)
	end
	-- standing in a lift car (its arrival's): out of it straight first, whatever it does next
	if want.kind ~= Want.Stand and not LifeWalk.carOut(r, want) then
		return false
	end
	if want.kind == Want.Walk then
		return walkWant(r, want)
	elseif want.kind == Want.Follow then
		return Visit.followWant(r, want)
	elseif want.kind == Want.Ride then
		return ride(r, want)
	elseif want.kind == Want.Seat then
		return takeSeat(r, want.seat, want.force, want.to, walkOpts(want), function()
			return S.alive and SeatAssignment.current(r, want, S.host.bookingOf)
		end)
	elseif want.kind == Want.Club then
		clubCycle(r, want)
		return true
	elseif want.kind == Want.Stand then
		return true
	end
	return false
end

-- one thread per NPC: it carries out its newest want, one at a time, and idles between (idle(r), every Tick)
local function walkerLoop(r: Walker, idle: (Walker) -> ())
	while S.alive and not r.dead and r.npc.model.Parent do
		local want = r.want
		if r.lent then
			task.wait(C.Tick) -- lent to the club (Visit.lend): its wants wait till it is back
		elseif want and not want.started then
			want.started = true
			local ok, res = pcall(runWant, r, want)
			if not ok then
				warn("Life: " .. tostring(r.name) .. ": " .. tostring(res))
			end
			want.ok, want.at, want.done = ok and res == true, os.clock(), true
		else
			local ok: boolean, err: unknown = pcall(idle, r)
			if not ok then
				warn("Life: " .. tostring(r.name) .. ": " .. tostring(err))
			end
			task.wait(C.Tick)
		end
	end
end

-- a seated guest's activity (Machine.activity) over the sit while its party is seated, unless at the pick it falls
-- into a seated pose or leaves one (LifePoses.between); a visit's member standing in its place (a want with stand,
-- done) its role's Work by turns (Kit.Celeb.Work), a bodyguard's sidestep first (Visit.guardStep); one with a walk
-- animation (Kit.Celeb.WalkAnims: the manager's tablet) plays it while up; else none, once a once-off gesture is over
local function guestIdle(m: Member)
	local npc, p = m.npc, m.party
	local w = m.want
	if m.guard and w and w.stand and w.done and w.kind == Want.Walk and Machine.seated(p) and Visit.guardStep(m, w) then
		animate(npc)
	elseif npc.humanoid.SeatPart and Machine.seated(p) then
		if os.clock() >= (m.nextActivity or 0) and not LifePoses.between(m) then
			local a = Machine.activity(p, C, S.rng)
			local fed = if p.grillKey and FoodBus.hasFood then (FoodBus.hasFood :: any)(p.grillKey) else p.fed
			local seatPart = npc.humanoid.SeatPart
			local seat = if seatPart and seatPart:IsA("Seat") then seatPart else nil
			local anim = LifeBites.pick(FoodBus, a.anim, m, seat, {
				Eat = N.Anim.Eat,
				Drink = N.Anim.Drink,
				NoFood = C.NoFoodAnim,
				FirstBite = C.FirstBite,
				FedEat = C.FedEat,
				fed = not (FoodBus.hasFood and not fed),
				rng = S.rng,
			})
			overlay(npc, anim)
			m.nextActivity = os.clock() + a.duration
		end
	elseif m.work and w and w.stand and w.done then
		if os.clock() >= (m.nextActivity or 0) then
			overlay(npc, Machine.pick(m.work.anims, S.rng))
			m.nextActivity = os.clock() + S.rng:NextNumber(m.work.gap[1], m.work.gap[2])
		end
	elseif m.walkAnim and not npc.humanoid.SeatPart then
		overlay(npc, m.walkAnim)
	elseif npc.overlayName and not (C.Once[npc.overlayName] and LifeBodies.overlayPlaying(npc)) then
		overlay(npc, nil)
	end
	animate(npc)
end

local function animateOnly(r: Walker)
	animate(r.npc)
end

-- a guest's thread: build, wait for its place (the lift's or its seat's), enter, then walk its wants
local function guestMain(m: Member)
	local npc = makeBody(m.look, m.name, N.Group.House, if m.clubber then S.clubberBuild else nil)
	if not npc then
		m.failed = "no body built"
		return
	end
	-- a clubber's moves are weighted by it (b1's ClubDance)
	npc.clubber = m.clubber == true
	if m.dead or not S.alive then
		npc.model:Destroy()
		return
	end
	m.npc = npc
	m.built = true
	while S.alive and not m.dead and not m.enterAt do
		task.wait(C.Tick)
	end
	if m.dead or not S.alive then
		npc.model:Destroy()
		return
	end
	local ok, err = pcall(NpcBody.enter, npc, m.enterAt, S.house)
	if not ok then
		warn("Life: " .. tostring(m.name) .. " could not enter: " .. tostring(err))
		m.failed = "could not enter"
		npc.model:Destroy()
		return
	end
	-- its base track before it counts as entered: an arrival's doors open only once every guest stands in the car idling
	animate(npc)
	m.entered = true
	walkerLoop(m, guestIdle)
end

-- guestMain in a pcall: a guest whose thread errors fails, so its party never waits on it
local function guestThread(m: Member)
	local ok: boolean, err: unknown = pcall(guestMain, m)
	if not ok then
		warn("Life: " .. tostring(m.name) .. ": " .. tostring(err))
		m.failed = "its thread failed"
	end
end

LifeWalkers.ride = ride
LifeWalkers.runWant = runWant
LifeWalkers.walkerLoop = walkerLoop
LifeWalkers.guestIdle = guestIdle
LifeWalkers.animateOnly = animateOnly
LifeWalkers.guestMain = guestMain
LifeWalkers.guestThread = guestThread

return LifeWalkers
