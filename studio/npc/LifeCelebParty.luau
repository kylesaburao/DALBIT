--!strict
-- A celebrity visit's party in the house (6b2, decisions 48-52, 69, 72, 74; 6b3-L, the Life split): its leader and
-- bodyguards (a Follow want on their diamond points, Celeb.follow; their stands at the table, Celeb.stands; a guard's
-- sidestep into a nearing player's way, Celeb.sidestep), its gestures and poses, its table's key and the players near
-- it, a star's walk away from its party and back (HouseRules.rejoin), its body lent to the club, the runtime's handle
-- (CelebRuntime's), its fans and photographer in the lobby, and its places in ECLIPSE. The runtime is
-- ServerScriptService.DalbitCeleb.Celeb (LifeLinks.celeb); a party carries visit (the visit's record), and its members
-- star, guard, work, walkAnim, post, index, and lent, claim, stepBack, nextStep while they apply.
--
-- Its functions sit on the module's table, read as Visit.x by the Life modules that require it:
--   Visit.leaderOf(p)          -- the first member still in it who is no bodyguard (a star, or a VIP)
--   Visit.followWant(r, want)  -- run a Follow want: { leader, slot, final (a Walk want, or nil) }; true at its end. A
--                              -- guard still in its party's arrival car walks out on a path first (LifeWalk.go), to its
--                              -- own point in the hall in front of the car's door (Lifts.front's first
--                              -- Kit.Npc.Waiting.ExitLines, then rows further out: GuardExits)
--   Visit.guardStep(m, w)      -- a guard at its post (w, a done stand want) steps into a nearing player's way and back
--                              -- (Kit.Celeb.Sidestep); true while it is stepping or back from it
--   Visit.withGuards(p, make, final) -- a visit's walk: its guards follow the leader, each ending at final(m, k)
--   Visit.standsAt(p, group, venue) -- member index -> a Walk want onto its stand at the table of group (what Post);
--                              -- a guard's stand with no clear floor (a booth's bench, past glass, a table's end at a
--                              -- wall) moves to the nearest clear floor (StandSearch), else is left out, warned
--   Visit.gesture(p, name, starId, weight), Visit.pose(p, starId, name, seconds) -- an animation over its stars, a pose
--   Visit.tableKeyOf(group), Visit.playersNear(group) -- a table's key for its toasts (builder2's GrillKey, else the
--                              -- group's), the players seated at it or the nearest other table
--   Visit.starOf(p, starId), Visit.away(p, starId, spot, floor, holds, opts), Visit.arrived(p, starId),
--   Visit.back(p, starId)      -- a star's walk away from its party (its guards following and holding), its outcome
--                              -- (nil while walking), and its way back (its seat, its club dancing, or its newer walk)
--   Visit.inClub(p), Visit.lend(p, starId, loan), Visit.lent(p) -- the party in its ECLIPSE leg; a star's body lent to the
--                              -- club (no wants started, no idle, the stay held) and whether any is
--   Visit.reclaim(p, now)      -- each body lent to the club longer than Kit.Celeb.LentLimit goes back to its party
--                              -- (Visit.back); the number
--   Visit.takeBack(p)          -- the party leaving: each body lent to the club taken back (warned), each star's away
--                              -- walk and its claim dropped, so none keeps its party from gathering in the lift hall
--   Visit.handleFor(p)         -- the visit's party as the runtime sees it (CelebRuntime's handle)
--   Visit.lobbyStep(p)         -- its fans and photographer go to their places in the lobby (HouseRules.lobbyPlaces)
--   Visit.lobbyBodies(p)       -- the bodies (Models) of its fans and photographer standing in the lobby
--   Visit.stepBack(p, back, stay) -- those bodies step back studs away from where they face, stand stay seconds and walk
--                              -- to where they stood (the security's HOLD BACK): the number that stepped
--   Visit.clubSeek(p, venue, now) -- its places in the club (LifeClub.clubRoom); too few even in the pit: moves on
-- Kit values: Kit.Celeb (Sidestep, Food, ArriveAnim, StandSteps, LentLimit), Kit.Npc (Tick, SpotReach, StandRoom, AgentRadius, Anim,
-- Fade),
-- Kit.Lifts (CarName, FrontStep, SpotGap, SpotRow).
-- Mirror of studio/npc/LifeCelebParty.luau in the project folder.
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifeLinks = require(DalbitNpcs.LifeLinks) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeBodies = require(DalbitNpcs.LifeBodies) :: any
local LifeWalk = require(DalbitNpcs.LifeWalk) :: any
local LifeClub = require(DalbitNpcs.LifeClub) :: any
local LifeParties = require(DalbitNpcs.LifeParties) :: any
local StandSearch = require("./StandSearch")
local GuardExits = require("./GuardExits")
local NpcAnimNames = require("./NpcAnimNames")
local NpcAnimSlots = require("./NpcAnimSlots")
local PoseHold = require("./PoseHold")

local Kit, Machine, Claims, NpcBody, HouseRules = D.Kit, D.Machine, D.Claims, D.NpcBody, D.HouseRules
local NpcWalk, Lifts = D.NpcWalk, D.Lifts
local C, CELEB = Kit.Npc, Kit.Celeb
local FLOORS = Kit.Lifts.Floors
local Want, What, State, Event = N.Want, N.What, N.State, N.Event
local hold, rootHeight, animate, setAction = NpcBody.hold, NpcBody.rootHeight, NpcBody.animate, NpcBody.setAction
local planOf, planVector, floorPoint = LifeGeo.planOf, LifeGeo.planVector, LifeGeo.floorPoint
local world, floorWorld = LifeGeo.world, LifeGeo.floorWorld
local SNAP_ABOVE = LifeGeo.SNAP_ABOVE
local celeb = LifeLinks.celeb
local djAt = LifePlaces.djAt
local overlay = LifeBodies.overlay
local POSE_SLOT = NpcAnimNames.Slot.Pose
local walkWant, go = LifeWalk.walkWant, LifeWalk.go
local takeSpot = LifeClub.takeSpot
local setWants, lobbyPoints = LifeParties.setWants, LifeParties.lobbyPoints

-- a party (Machine's record), a guest and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type WantRecord = any
-- the food registry's API (ServerScriptService.DalbitFood.Tables), for tableKeyOf: the module is found at run time by
-- Kit.Celeb.Food's names and required only there, so loading the NPCs never loads the food runtime
type TablesApi = typeof(require(ServerScriptService.DalbitFood.Tables))

local Visit = {}

-- the passenger cars' doors by car name (Kit.Lifts.CarName .. i stands behind Lifts.doors' door i)
local CAR_DOORS: { [string]: any } = {}
for i, door in Lifts.doors(D.Plan) do
	CAR_DOORS[Kit.Lifts.CarName .. i] = door
end

-- where a guard (its slot among the party's guards) walks out of its arrival car to: its own point in the hall in front
-- of the car's door, on the ticket's floor (GuardExits: the door's first Kit.Npc.Waiting.ExitLines front points,
-- Lifts.front, then rows a Kit.Lifts.FrontStep further out on the same lines, each Waiting.Clear clear of the hall's
-- pieces and walls, LifePlaces.lobbyHalls); nil and why when the ticket cannot say which car it is in, its floor has
-- no lift hall, or the hall has no clear point left for the slot
local function carExit(ticket: any, at: any, slot: number): (any?, string?)
	local carAt = ticket.carAt
	local car = if carAt ~= nil then carAt(at) else ticket.car
	local door = if car ~= nil then CAR_DOORS[car] else nil
	if door == nil then
		return nil, "no door known"
	end
	local hall = LifePlaces.lobbyHalls[ticket.floor]
	if hall == nil then
		return nil, "no lift hall on its floor"
	end
	local W, step = C.Waiting, Kit.Lifts.FrontStep
	local out = Lifts.outward(door)
	local rows =
		GuardExits.rows(GuardExits.depth(hall.rect, out, Lifts.at(door, door.face, door.mid)), step, step, W.Clear)
	local pts = GuardExits.points(Lifts.front(door, W.ExitLines, Kit.Lifts), out, step, rows, slot, function(q)
		return GuardExits.clearOf(q, hall.pieces, hall.rect, W.Clear)
	end)
	if pts[slot] == nil then
		return nil, "no clear point left in front of its door"
	end
	return floorPoint(pts[slot], ticket.floor), nil
end

-- a guard of a Follow want (want) still in its party's arrival car once its leader is out of it: one walk on a path to
-- its own point in the hall in front of the car's door (carExit; the leader's feet where the car is not known: the
-- leader is out once its root leaves the cab, still in the door passage, so every guard sent there meets the others
-- in the doorway), halted once another want replaces want, warned when it does not get there. True once there is
-- nothing more to do (no arrival car, the guard out of it, or its walk out made); false while the leader is still in
-- the car with it, to be asked again next Tick
local function leaveCar(r: Member, want: WantRecord): boolean
	local ticket, lnpc = r.party.arrival, want.leader.npc
	if ticket == nil or lnpc == nil or not ticket.aboard(r.npc.root.Position) then
		return true
	end
	if ticket.aboard(lnpc.root.Position) then
		return false
	end
	local goal, why = carExit(ticket, r.npc.root.Position, want.slot)
	if goal == nil then
		warn(
			"LifeCelebParty: "
				.. tostring(r.name)
				.. "'s lift car exit: "
				.. tostring(why)
				.. "; it walks out to its leader"
		)
		goal = lnpc.root.Position - Vector3.new(0, rootHeight(lnpc), 0)
	end
	local ok, walked = go(r, goal, C.SpotReach, nil, function()
		return r.want == want
	end)
	if not ok and walked ~= N.Why.Halted then
		warn("LifeCelebParty: " .. tostring(r.name) .. " did not walk out of its lift car: " .. tostring(walked))
	end
	return true
end

-- a Follow want (a visit's bodyguard while its leader walks, decision 48): { leader (the member it guards), slot (its
-- place among the guards), final (a Walk want, or nil) }. Each Tick it walks straight to its diamond point off the
-- leader's feet and heading (Celeb.follow; the leader's own path leads it), until the leader's walk then is over (its
-- want done or replaced, or the leader gone); then on to final (its stand at the table, a Walk want), else it stops
-- where it is. A guard still in its party's arrival car stands on its spot while the leader is aboard, then walks out
-- on a path to its own point in front of the car's door (leaveCar): a straight MoveTo from inside the car meets the
-- car's walls
function Visit.followWant(r: Member, want: WantRecord): boolean
	local leader, npc = want.leader, r.npc
	local cm, visit = celeb(), r.party.visit
	local leaderWant = leader.want
	-- unheld and owned by the server, as a dancer's walk is: this walk drives the humanoid itself
	hold(npc, false)
	local outOfCar = false
	while cm and visit and r.want == want and S.alive and not r.dead and npc.model.Parent do
		local lnpc = leader.npc
		if
			leader.dead
			or not lnpc
			or not lnpc.model.Parent
			or leader.want ~= leaderWant
			or (leaderWant and leaderWant.done)
		then
			break
		end
		if not outOfCar then
			outOfCar = leaveCar(r, want)
			if not outOfCar then
				-- the leader still aboard: the guard stays on its car spot (a straight move from inside a car meets
				-- its walls, and the leader may stand in another of the party's cars)
				task.wait(C.Tick)
				continue
			end
		end
		local root = lnpc.root
		local feet = root.Position - Vector3.new(0, rootHeight(lnpc), 0)
		local x, y, z = planOf(feet)
		local lookX, lookY = planVector(root.CFrame.LookVector)
		local pt = cm.follow(visit, want.slot, { x, y }, { lookX, lookY })
		npc.humanoid:MoveTo(world(pt[1], pt[2], z))
		animate(npc)
		task.wait(C.Tick)
	end
	npc.humanoid:MoveTo(npc.root.Position)
	if r.want ~= want then
		return false
	end
	local final = want.final
	if final ~= nil and final.kind == Want.Walk then
		return walkWant(r, final)
	end
	return true
end

-- a celebrity visit's leader: the first member still in it who is no bodyguard (a star, or a VIP)
function Visit.leaderOf(p: Party): Member?
	for _, m in p.members do
		if not m.guard and not m.dead then
			return m
		end
	end
	return nil
end

-- a visit's bodyguard standing at its post (w, a done stand want) as a player comes near: a short sidestep towards the
-- player's line to the star (Celeb.sidestep, never nearer the player than its clear), GuardScan, a hold, and back to
-- the post (Kit.Celeb.Sidestep); true while it is stepping or back from it
function Visit.guardStep(m: Member, w: WantRecord): boolean
	local SIDESTEP, npc, now = CELEB.Sidestep, m.npc, os.clock()
	if m.stepBack then
		if now >= m.stepBack then
			m.stepBack = nil
			npc.humanoid:MoveTo(w.points[1])
		end
		return true
	end
	local cm, leader = celeb(), Visit.leaderOf(m.party)
	if now < (m.nextStep or 0) or not (cm and w.points and w.points[1] and leader and leader.npc) then
		return false
	end
	local px, py, pz = planOf(w.points[1])
	local sx, sy = planOf(leader.npc.root.Position)
	for _, player in Players:GetPlayers() do
		local r = player.Character and player.Character:FindFirstChild(N.Inst.HumanoidRootPart)
		if r then
			local x, y = planOf(r.Position)
			local at = cm.sidestep({ px, py }, { sx, sy }, { x, y })
			if at then
				npc.humanoid:MoveTo(world(at[1], at[2], pz))
				overlay(npc, SIDESTEP.anim)
				m.stepBack, m.nextStep = now + SIDESTEP.hold, now + SIDESTEP.gap
				return true
			end
		end
	end
	return false
end

-- a visit's walk: its bodyguards follow the leader on their diamond points (Follow) instead of make's walk, each ending
-- at final(m, k) when given (k its index in the party, as make's); any other party's walk is make's
function Visit.withGuards(
	p: Party,
	make: (Member, number) -> WantRecord,
	final: ((Member, number) -> WantRecord?)?
): (Member, number) -> WantRecord
	local leader = p.visit and Visit.leaderOf(p)
	if not leader then
		return make
	end
	local slot = 0
	return function(m, k)
		if m.guard then
			slot += 1
			local f = if final ~= nil then final(m, k) else nil
			return { kind = Want.Follow, leader = leader, slot = slot, final = f, stand = f ~= nil and f.stand }
		end
		return make(m, k)
	end
end

-- the diners' level at the table of group: the highest of its seats' approaches (NpcWalk.approaches), the floor the
-- seats are reached from (a raised platform's, for a table on one); with none, the floor's own height at the table's
-- middle
local function dinersLevel(group: any, floor: string): number
	local level = -math.huge
	for _, seat in group.seats do
		for _, a in NpcWalk.approaches(seat, S.cfg) do
			if a ~= nil then
				level = math.max(level, a.Y)
			end
		end
	end
	if level > -math.huge then
		return level
	end
	local x, y = planOf(group.centre)
	return floorWorld(x, y, floor).Y
end

-- whether a stand (a floor point) at the table of group is on clear floor: a floor under it on the diners' level
-- (StandSearch.onLevel within StandStep: not the table's top, which a floor cast finds and over which a body's room is
-- clear), room studs across clear (NpcWalk.clear, past the players: no bench or chair there) and nothing tall between
-- it and the table's nearest seat (no glass)
local function clearStand(group: any, at: any, room: number, level: number): boolean
	local under = NpcWalk.floorUnder(at, SNAP_ABOVE, S.cfg)
	if under == nil or not StandSearch.onLevel(under.Y, level, C.StandStep) then
		return false
	end
	if not NpcWalk.clear(at, S.cfg, room, true) then
		return false
	end
	local nearest, best = nil, math.huge
	for _, seat in group.seats do
		local d = (seat.Position - at).Magnitude
		if d < best then
			nearest, best = seat, d
		end
	end
	return nearest == nil or NpcWalk.sees(nearest, at, S.cfg)
end

-- a bodyguard's stand (st: Celeb.stands', plan) on the floor at the table of group: where it is when its floor is clear
-- (clearStand), else the nearest floor up to Kit.Celeb.StandSteps StandRoom steps round it (StandSearch: a table's end
-- over a patio heater, short of its top, or against a wall) with room for the path agent, so the guard can walk there,
-- else the nearest with a body's, and its plan point; nil when none is. level: the diners' (dinersLevel)
local function guardFloor(group: any, st: any, floor: string, level: number): (any?, { number }?)
	local at = floorPoint(st.at, floor)
	if clearStand(group, at, C.StandRoom, level) then
		return at, st.at
	end
	local out = { st.face[1] - st.at[1], st.face[2] - st.at[2] }
	for _, room in { 2 * C.AgentRadius, C.StandRoom } do
		local plan = StandSearch.find(st.at, out, C.StandRoom, CELEB.StandSteps, function(p: { number }): boolean
			return clearStand(group, floorPoint(p, floor), room, level)
		end)
		if plan ~= nil then
			return floorPoint(plan, floor), plan
		end
	end
	return nil, nil
end

-- a visit's stands at the table of group (Celeb.stands, decision 48): member index -> a Walk want onto it (what Post),
-- facing as the visit's rules say, ending standing (stand). A bodyguard's stand with no clear floor (clearStand: a
-- booth's bench, a table's top, a point past the glass) moves to the nearest clear floor (guardFloor); one with none
-- near is left out, warned: the guard, following its leader, stops near the table.
-- A follower's stand is kept (its walk's reset sets it there), as a follower with no stand would not walk at all
function Visit.standsAt(p: Party, group: any, venue: string?): { [number]: WantRecord }
	local cm = celeb()
	local out = {}
	if not cm then
		return out
	end
	local pts = {}
	for _, seat in group.seats do
		local x, y = planOf(seat.Position)
		table.insert(pts, { x, y })
	end
	local floor = LifeGeo.floorAt(group.centre)
	local level = dinersLevel(group, floor)
	local placed = {}
	for k, st in cm.stands(p.visit, pts) do
		local vm = p.visit.members[k]
		local guard = vm ~= nil and vm.guard == true
		local at, face = floorPoint(st.at, floor), st.face
		if guard then
			local plan
			at, plan = guardFloor(group, st, floor, level)
			-- a moved stand faces the same way: its face point moved with it
			if plan ~= nil then
				face = { plan[1] + st.face[1] - st.at[1], plan[2] + st.face[2] - st.at[2] }
			end
		end
		placed[k] = { at = at, face = face, guard = guard }
	end
	local kept, dropped = HouseRules.clearStands(placed, function(st)
		return not st.guard or st.at ~= nil
	end)
	if #dropped > 0 then
		warn(
			string.format(
				"LifeCelebParty: party %s's guard stands %s at table %s have no clear floor; the guards stop near it",
				tostring(p.id),
				table.concat(dropped, ","),
				tostring(group.key)
			)
		)
	end
	for k, st in kept do
		out[k] = {
			kind = Want.Walk,
			points = { st.at },
			reach = C.SpotReach,
			reset = true,
			face = floorWorld(st.face[1], st.face[2], floor),
			to = venue,
			stand = true,
			what = What.Post,
		}
	end
	return out
end

-- an animation over the visit's stars (a wave, a toast), or over one of them (starId), at weight (whole where nil)
function Visit.gesture(p: Party, name: string, starId: any?, weight: number?)
	for _, m in p.members do
		if m.star and m.npc and m.npc.model.Parent and (starId == nil or m.star == starId) then
			overlay(m.npc, name, weight)
		end
	end
end

-- the star's Pose slot holds name looped (Visit.pose, below; a pose with no id plays nothing)
local function poseOn(npc: any, name: string, seconds: number)
	local held = npc.poseHold
	if held == nil then
		held = PoseHold.new()
		npc.poseHold = held
	end
	if seconds <= 0 then
		if PoseHold.stop(held, name) then
			NpcAnimSlots.stop(npc, POSE_SLOT, C.Fade)
		end
		return
	end
	local id = C.Anim[name]
	if id == nil or id == 0 then
		return
	end
	NpcAnimSlots.play(npc, POSE_SLOT, {
		id = id,
		clock = NpcAnimNames.Clock.Server,
		start = workspace:GetServerTimeNow(),
		rate = 1,
		looped = true,
		name = name,
		priority = NpcAnimNames.Priority.Action,
		fade = C.Fade,
	})
	local ticket = PoseHold.start(held, name)
	task.delay(seconds, function()
		if PoseHold.expire(held, ticket) then
			NpcAnimSlots.stop(npc, POSE_SLOT, C.Fade)
		end
	end)
end

-- a star holding a pose (a player's photo, Kit.Celeb.PhotoHold; the chef's plating): name looped over the base for
-- seconds, then off; seconds 0 stops it now. On the Pose slot (NpcAnimNames.Slot.Pose), which holds one pose at a
-- time beside the base and the overlay (PoseHold: a newer pose replaces it, and only its own end or stop clears it)
function Visit.pose(p: Party, starId: any, name: string, seconds: number)
	for _, m in p.members do
		local npc = m.npc
		if m.star == starId and npc and npc.model.Parent then
			poseOn(npc, name, seconds)
		end
	end
end

-- a table's key for its toasts (Toast.start's opts.key, 6b2 interfaces 5): builder2's GrillKey for its first seat
-- (ServerScriptService.<Kit.Celeb.Food.folder>.<tables>'s ofSeat), else the seat group's key
function Visit.tableKeyOf(group: any): any
	local food = ServerScriptService:FindFirstChild(CELEB.Food.folder)
	local module = if food ~= nil then food:FindFirstChild(CELEB.Food.tables) else nil
	if module ~= nil and group.seats[1] ~= nil then
		local ok, key = pcall(function()
			return (require(module) :: TablesApi).ofSeat(group.seats[1])
		end)
		if ok and key ~= nil then
			return key
		end
	end
	return group.key
end

-- the players seated at group's table or the next one (the nearest other table's), decision 52's toast
function Visit.playersNear(group: any): { any }
	local out = {}
	if not group then
		return out
	end
	-- its own tables: the group, or a room pair's two
	local own = {}
	for _, t in group.tables or { group } do
		own[t] = true
	end
	local nearest, best = nil, math.huge
	for _, g in S.groups do
		local d = (g.centre - group.centre).Magnitude
		if not own[g] and d < best then
			nearest, best = g, d
		end
	end
	local seats = {}
	for _, g in { group, nearest } do
		for _, seat in g.seats do
			seats[seat] = true
		end
	end
	for _, player in Players:GetPlayers() do
		local h = player.Character and player.Character:FindFirstChildOfClass(N.Class.Humanoid)
		if h and h.SeatPart and seats[h.SeatPart] then
			table.insert(out, player)
		end
	end
	return out
end

-- a visit's star walking about the house while its party stays seated (the chef's kitchen visit, decision 74;
-- CelebRuntime's chef): the member with that star, in the house
function Visit.starOf(p: Party, starId: any): Member?
	for _, m in p.members do
		if m.star == starId and not m.dead and m.npc and m.npc.model.Parent then
			return m
		end
	end
	return nil
end

-- the star walks (on the navmesh, never set onto it; halted by a newer want) to spot { at, face } (plan) on floor, from
-- wherever it is (across floors by the stair: the path agent's radius is within the stair's), its walk marked away
-- (seatStragglers leaves it there); false when it is not in the house or lent to the club. With holds ({ { at, face }
-- }, plan) its bodyguards follow it and stand on them, by their slots, once it is there. opts (optional): claim, a
-- Claims key held for the party till the star is back (false when another holds it); venue, the venue the walk goes
-- into (its doors held), else its party's
function Visit.away(p: Party, starId: any, spot: any, floor: string, holds: { any }?, opts: any): boolean
	local m, F = Visit.starOf(p, starId), FLOORS[floor]
	if not (m and F) or m.lent then
		return false
	end
	opts = opts or {}
	if opts.claim and opts.claim ~= m.claim then
		if not Claims.claim(opts.claim, p) then
			return false
		end
		if m.claim then
			Claims.release(m.claim, p)
		end
		m.claim = opts.claim
	end
	local venue = opts.venue or Machine.venue(p)
	local function walk(s: any, stand: boolean): WantRecord
		return {
			kind = Want.Walk,
			points = { floorPoint(s.at, floor) },
			reach = C.SpotReach,
			face = s.face and floorWorld(s.face[1], s.face[2], floor),
			to = venue,
			stand = stand,
			epoch = p.epoch,
		}
	end
	-- halt only on the star's own want (a guard's final runs under its Follow, so it is never the guard's want)
	local want = walk(spot, false)
	want.away, want.halt = true, true
	-- the star's want first: a guard's Follow leads off the leader's want as it is when it starts
	m.want = want
	local slot = 0
	for _, g in p.members do
		if g.guard then
			slot += 1
			local h = holds and holds[slot]
			if h and not g.dead then
				g.want = {
					kind = Want.Follow,
					leader = m,
					slot = slot,
					final = walk(h, true),
					stand = true,
					epoch = p.epoch,
				}
			end
		end
	end
	return true
end

-- the star's away walk: nil while walking, true there, false when it did not get there or another want replaced it
function Visit.arrived(p: Party, starId: any): boolean?
	local m = Visit.starOf(p, starId)
	local w = m and m.want
	if not (w and w.away) then
		return false
	end
	if not w.done then
		return nil
	end
	return w.ok == true
end

-- the star back with its party (HouseRules.rejoin): lent to the club, the house takes its body again; its claim goes;
-- if its party gave it a newer want meanwhile (it moved on, or leaves) it carries that out, else back to its seat (set
-- onto it once if no walk gets there: seatStragglers), or to its club dancing, or it stands. Its bodyguards that
-- followed it follow it back, on to their stands at the table when it sits
type Loan = { revoke: () -> boolean }
function Visit.back(p: Party, starId: any, loan: Loan?)
	local m = Visit.starOf(p, starId)
	if m == nil and loan ~= nil then
		for _, member in p.members do
			if member.lent ~= nil and member.lent.loan == loan then
				member.lent = nil
			end
		end
	end
	if m == nil or (if m.lent ~= nil then m.lent.loan else nil) ~= loan then
		return
	end
	local lent, w = m.lent, m.want
	if lent ~= nil then
		-- An ended anchored path holds its last pose on clients until cleared.
		NpcAnimSlots.clearPath(m.npc)
	end
	m.lent = nil
	if lent ~= nil and lent.leaving then
		return
	end
	if m.claim then
		Claims.release(m.claim, p)
		m.claim = nil
	end
	local mine = w ~= nil and (w.away == true or (lent ~= nil and w == lent.want))
	local how = HouseRules.rejoin(mine, Machine.seated(p) and p.group ~= nil and m.seatTarget ~= nil, Visit.inClub(p))
	local venue = Machine.venue(p)
	if how == N.Rejoin.Seat then
		m.forcedSeat = nil
		m.want = { kind = Want.Seat, seat = m.seatTarget, to = venue, epoch = p.epoch }
	elseif how == N.Rejoin.Club then
		m.want = { kind = Want.Club, epoch = p.epoch }
	elseif how == N.Rejoin.Stand then
		m.want = { kind = Want.Stand, epoch = p.epoch }
	end
	if how == N.Rejoin.Party then
		return
	end
	local stands = if how == N.Rejoin.Seat then Visit.standsAt(p, p.group, venue) else {}
	local slot = 0
	for _, g in p.members do
		if g.guard then
			slot += 1
			local gw = g.want
			if not g.dead and gw and gw.kind == Want.Follow and gw.leader == m then
				local f = stands[g.index]
				g.want = {
					kind = Want.Follow,
					leader = m,
					slot = slot,
					final = f,
					stand = f ~= nil and f.stand,
					epoch = p.epoch,
				}
			end
		end
	end
end

-- the party staying in its ECLIPSE leg (dancing there, not gathering to leave)
function Visit.inClub(p: Party): boolean
	return S.partySet[p] == true and p.state == State.Stay and p.clubVenue ~= nil and not p.regroup
end

-- the star's body lent to the club (GuestSet, 6b2 interfaces 15): the house stops driving it (no wants started, no
-- idle) and holds its party's stay till Visit.back; its body, or nil when it is not in the house
function Visit.lend(p: Party, starId: any, loan: Loan): any
	local m = Visit.starOf(p, starId)
	if m == nil or m.lent ~= nil then
		return nil
	end
	m.lent = { want = m.want, at = os.clock(), loan = loan }
	overlay(m.npc, nil)
	setAction(m.npc, nil)
	return m.npc
end

-- whether any of the party's bodies is lent to the club
function Visit.lent(p: Party): boolean
	for _, m in p.members do
		if m.lent then
			return true
		end
	end
	return false
end

-- a body lent to the club for longer than Kit.Celeb.LentLimit goes back to its party by the way the club's hand-back
-- goes (Visit.back); the number taken back
function Visit.reclaim(p: Party, now: number): number
	local due = HouseRules.lentToReclaim(p.members, now, CELEB.LentLimit)
	local count = 0
	for _, m in due do
		if m.lent ~= nil and m.lent.loan.revoke() then
			count += 1
		end
	end
	return count
end

-- the party leaving (LifePartyStep, on entering Leave): a body still lent to the club starts no want (LifeWalkers'
-- loop), so it is taken back, warned; a star's away walk is no longer away (a late Visit.back leaves its gather walk
-- alone) and its claim is given back
function Visit.takeBack(p: Party)
	for _, m in p.members do
		if m.lent ~= nil then
			m.lent.leaving = true
			if not m.lent.loan.revoke() then
				continue
			end
			warn("LifeCelebParty: " .. tostring(m.name) .. " taken back from the club as its party leaves")
		end
		local w = m.want
		if w ~= nil and w.away == true then
			w.away = nil
		end
		if m.claim ~= nil then
			Claims.release(m.claim, p)
			m.claim = nil
		end
	end
end

-- the visit's party as the runtime sees it (CelebRuntime's handle)
function Visit.handleFor(p: Party): { [string]: any }
	return {
		seated = function()
			return S.partySet[p] == true and Machine.seated(p) and p.group ~= nil
		end,
		walking = function()
			local st = p.state
			return S.partySet[p] == true and (st == State.Seek or st == State.ToSeats or st == State.Leave)
		end,
		leaving = function(): boolean
			return p.state == State.Leave
		end,
		leaderAt = function(): { number }?
			local m = Visit.leaderOf(p)
			if not (m and m.npc and m.npc.model.Parent) then
				return nil
			end
			local x, y = planOf(m.npc.root.Position)
			return { x, y }
		end,
		seatPoints = function(): { { number } }?
			if not p.group then
				return nil
			end
			local out = {}
			for _, seat in p.group.seats do
				local x, y = planOf(seat.Position)
				table.insert(out, { x, y })
			end
			return out
		end,
		tableKey = function()
			return p.group and Visit.tableKeyOf(p.group)
		end,
		stars = function()
			local out = {}
			for _, m in p.members do
				if m.star and m.npc and m.npc.model.Parent then
					table.insert(out, { id = m.star, model = m.npc.model })
				end
			end
			return out
		end,
		playersNear = function()
			return Visit.playersNear(p.group)
		end,
		play = function(name, starId, weight)
			Visit.gesture(p, name, starId, weight)
		end,
		pose = function(starId, name, seconds)
			Visit.pose(p, starId, name, seconds)
		end,
		away = function(starId, spot, floor, holds, opts)
			return Visit.away(p, starId, spot, floor, holds, opts)
		end,
		arrived = function(starId)
			return Visit.arrived(p, starId)
		end,
		back = function(starId, loan)
			Visit.back(p, starId, loan)
		end,
		lobby = function()
			return Visit.lobbyBodies(p)
		end,
		stepBack = function(back, stay)
			return Visit.stepBack(p, back, stay)
		end,
		inClub = function()
			return Visit.inClub(p)
		end,
		lend = function(starId, loan)
			return Visit.lend(p, starId, loan)
		end,
	}
end

-- the bodies of a visit's fans and photographer standing in the lobby (lobbyStep ran): none before, never a player's
function Visit.lobbyBodies(p: Party): { Model }
	local out: { Model } = {}
	if not p.standing then
		return out
	end
	for _, m in p.members do
		if m.post ~= nil and m.npc ~= nil and m.npc.model.Parent ~= nil then
			table.insert(out, m.npc.model)
		end
	end
	return out
end

-- the security's HOLD BACK: each of those bodies steps back studs, straight away from where the fans face (Celeb.backOff),
-- stands stay seconds, then walks to where it stood; the number that stepped
function Visit.stepBack(p: Party, back: number, stay: number): number
	local cm, stepped = celeb(), 0
	if cm == nil or not p.standing then
		return stepped
	end
	local fx, fy = planOf(LifePlaces.greetFace)
	for _, m in p.members do
		local npc = m.npc
		if m.post ~= nil and npc ~= nil and npc.model.Parent ~= nil then
			local home = npc.root.Position
			local x, y, z = planOf(home)
			local to = cm.backOff({ x, y }, { fx, fy }, back)
			if to ~= nil then
				npc.humanoid:MoveTo(world(to[1], to[2], z))
				stepped += 1
				task.delay(stay, function()
					if npc.model.Parent ~= nil then
						npc.humanoid:MoveTo(home)
					end
				end)
			end
		end
	end
	return stepped
end

-- the fans and the photographer once in (49): the fans on the main lift lobby's gathering spots (claimed for the
-- party, as a leaving party's; it leaves from them), the photographer at its post beside the host desk, all facing
-- where the star stopped for its bow, then each in its role's Work till the star party goes
function Visit.lobbyStep(p: Party)
	if p.standing then
		return
	end
	p.standing = true
	p.leaveFloor = LifePlaces.lobbyFloor
	local posts, fans = {}, 0
	for k, m in p.members do
		posts[k] = m.post
		if m.post ~= N.Post.Photo then
			fans += 1
		end
	end
	-- a fan past the last free waiting spot (lobbyPoints warns) stands where it is
	local places = HouseRules.lobbyPlaces(posts, lobbyPoints(p, fans), S.photoPost.at)
	setWants(p, function(m, k)
		if places[k] == nil then
			return { kind = Want.Stand, stand = true }
		end
		return {
			kind = Want.Walk,
			points = { places[k] },
			reach = C.SpotReach,
			reset = true,
			face = LifePlaces.greetFace,
			stand = true,
			what = m.post,
		}
	end)
end

-- a visit's party seeks its places in the club (its ECLIPSE leg always lands while the club has room anywhere): the
-- dancers on the VIP floor's free tiles, the bodyguards and the dancers left on the ledge's standing places, whoever is
-- left in the pit (LifeClub.clubRoom); each member keeps its set (m.spotSet). With too few even in the pit it moves on,
-- warned (LifeParties.loss) with the counts
function Visit.clubSeek(p: Party, venue: string, now: number)
	local room, sets, free, short = LifeClub.clubRoom(p.members)
	if not room then
		LifeParties.loss(
			p,
			string.format(
				"no room in %s for %d members: %d VIP tiles, %d standing places, %d pit spots free" .. " (%d short)",
				venue,
				#p.members,
				#free.Vip,
				#free.Stand,
				#free.Pit,
				short
			)
		)
		Machine.handle(p, Event.NoSeats, now, C, S.rng)
		return
	end
	setWants(p, function(m, k)
		local set = sets[room[k]]
		local i = takeSpot(free[room[k]], false)
		Claims.claim(set.key(i), p)
		m.spot, m.spotSet = i, set
		return {
			kind = Want.Walk,
			points = { set.spots[i] },
			reach = C.SpotReach,
			reset = true,
			to = venue,
			face = djAt,
			what = What.Spot,
		}
	end)
	Machine.handle(p, Event.Found, now, C, S.rng)
end

return Visit
