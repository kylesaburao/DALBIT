--!strict
-- The B2B DJs' and the guest's way in and out (ClubLife; the user's answer): they appear in front of the lower service
-- lift's door (a fixed closed door: Life's ServiceLift pickup, HouseRules.post on its door's north face, AisleGap out),
-- walk to the club's flush door, through the vestibule (the door held for that leg, ClubLifeDoors.pass) and across the
-- club on the navmesh to the front of the booth's entry end, then sidestep through the gap there onto the plinth and on to their waiting spot (scripted: the booth is
-- closed to guests; B2B.route), and leave the same way, removed in front of the service lift. They appear and go only
-- while no player sees that spot (ClubLifeSight.unseen). State in the venue's ClubLifeState, S first in every call (S.trips, S.bodies, S.tripSide, S.kinds, S.benched,
-- S.gapLegs, S.early, S.lounging). A lounge gesture is a Server-clock one-shot (ClubAnim.shot), and the scripted legs
-- are ClubLifeDj.djWalk's Path records.
--
--   ClubLifeTrip.wantedFor(S, key) -> Want
--       -- where key's body is wanted (ClubLifeRules.wanted): the guest in the booth while its set is under way; a B2B DJ
--       -- in the booth while the event is on (unless benched for the guest set), in the lounge while early (EarlyDjs),
--       -- else gone
--   ClubLifeTrip.trip(S, key, side, guest?)
--       -- a trip (a B2B DJ's, its key its look; or the guest's, its key the star's): a B2B DJ appears unseen at the
--       -- service lift; a lent body (guest given: the guest's, the house's own NPC for that star) starts where the house
--       -- left it, at the hand-over point. Each walks where wantedFor says, to the booth, or to the lounge (an early
--       -- DJ's), or out, turning round at the next route point when that changes; in the booth it is a hype DJ (in
--       -- S.djs), leaving it once it no longer has the deck; in the lounge it stands on a claimed VIP spot (while the
--       -- inlay is under VipMax), facing the pit, and now and then plays a LoungeMoves gesture (Kit.Npc.Anim); out at
--       -- the lift it is removed once no player sees it. A lent body goes out only as far as the hand-over point and
--       -- is given back there (ClubLifeGuest completes the request), unanchored, with nothing of the club's left on it. A body
--       -- gone from under it (the house removed a lent one) leaves the booth too, and when it held the deck Hina
--       -- takes it (ClubLifeBooth.leave)
-- Mirror of studio/club/ClubLifeTrip.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local Spots = require("./ClubLifeSpots")
local Dj = require("./ClubLifeDj")
local Booth = require("./ClubLifeBooth")
local Cast = require("./ClubLifeCast")
local Sight = require("./ClubLifeSight")
local Doors = require("./ClubLifeDoors")
local ClubAnim = require("./ClubAnim")

local Kit, NpcBody, NpcWalk, Claims, B2B, EarlyDjs = D.Kit, D.NpcBody, D.NpcWalk, D.Claims, D.B2B, D.EarlyDjs
local C = Kit.ClubLife
local CL = C.Client
local B = C.B2B
local WANT, PHASE, ACTION = N.Want, N.Phase, Rules.Action
local HYPE, LEAVING, DECK = CL.DjHype, CL.DjLeaving, CL.DjDeck
local unseen = Sight.unseen
-- an early DJ's lounge (the venue's S.geo.loungeArea: the VIP floor's spots, capped at VipMax, facing the pit at
-- S.geo.pitCenter), with its gestures and their gap
local LOUNGE = table.freeze({ moves = B.LoungeMoves, gap = B.LoungeGap })

-- a lounge gesture: its track (loaded on the server, never played: a gesture that does not load is left out) and its
-- animation id (ClubAnim.shot's)
type Gesture = { track: AnimationTrack, id: number }

-- a trip under way: its body, route and place on it, and its lounge spot
type Trip = {
	key: State.TripKey,
	closed: boolean,
	side: number,
	body: State.Npc?,
	npc: State.Npc,
	route: { D.Point },
	pos: number,
	start: Vector3,
	looping: boolean,
	loungeSpot: number?,
	nextGesture: number,
	gestures: { Gesture },
}

type S = State.State

local ClubLifeTrip = {}

function ClubLifeTrip.wantedFor(S: S, key: State.TripKey): string
	local g = S.guest
	local guestInBooth = g ~= nil and g.key == key and (g.phase == PHASE.In or g.phase == PHASE.Deck)
	return Rules.wanted(S.kinds[key] ~= nil, guestInBooth, S.benched[key] == true, S.eventOn, S.early[key] == true)
end
local wantedFor = ClubLifeTrip.wantedFor

-- a walked leg to goal on the navmesh (set onto it only when truly stuck, the reason warned)
local function walkLeg(npc: State.Npc, goal: Vector3)
	npc.moving = true
	NpcBody.setAction(npc, nil)
	local ok, why = NpcWalk.walkTo(npc, goal, C.SpotReach)
	if not ok then
		warn(
			"ClubLifeTrip: "
				.. tostring(npc.name)
				.. " stuck on the way to the booth ("
				.. tostring(why)
				.. "); set onto its goal"
		)
		NpcWalk.setOnto(npc, goal)
	end
	npc.moving = false
end

-- one leg of the route: walked (walkLeg), or scripted on the anchored root (djWalk), facing the plan direction face
-- when given
local function goLeg(S: S, npc: State.Npc, from: D.Point, to: D.Point, walk: boolean?, face: { number }?)
	if walk then
		walkLeg(npc, S.geo.routeFeet(to))
	else
		npc.moving = true
		NpcBody.setAction(npc, nil)
		NpcBody.hold(npc, true)
		Dj.djWalk(
			S,
			npc,
			{ S.geo.routeFeet(from), S.geo.routeFeet(to) },
			if face ~= nil then S.geo.worldDir(face) else nil
		)
	end
end

-- the other trips' legs (B2B.gapBusy: one in the gap at a time)
local function gapLegsBut(S: S, npc: State.Npc): { D.Leg }
	local out = {}
	for other, leg in S.gapLegs do
		if other ~= npc then
			table.insert(out, leg)
		end
	end
	return out
end

-- the trip's body: a lent one, or a B2B DJ's spawned unseen at the lift; nil when it is no
-- longer wanted before it could appear, or could not be built (warned by ClubLifeSpots)
local function bodyFor(S: S, key: State.TripKey, route: { D.Point }, start: Vector3, body: State.Npc?): State.Npc?
	if body ~= nil then
		return body
	end
	while wantedFor(S, key) ~= WANT.Gone and not unseen(S, start) do
		task.wait(C.Tick)
	end
	-- with no body lent the key is a B2B DJ's look (a guest's star key always comes with its body)
	local npc = if wantedFor(S, key) ~= WANT.Gone then Spots.spawnNpc(S, key :: Cast.DancerLook) else nil
	if npc ~= nil then
		Spots.enter(S, npc, NpcBody.facing(start, S.geo.routeFeet(route[2])))
	end
	return npc
end

-- the lounge's gestures (Kit.Npc.Anim's LoungeMoves), none for a lent body
local function loadGestures(t: Trip): { Gesture }
	local gestures = {}
	if t.body ~= nil then
		return gestures
	end
	for _, name in LOUNGE.moves do
		local id = Kit.Npc.Anim[name]
		local track = NpcBody.loadTrack(t.npc.animator, id, Enum.AnimationPriority.Action, false)
		if track ~= nil then
			table.insert(gestures, { track = track, id = id })
		end
	end
	return gestures
end

-- on a lounge spot and still wanted there: a gesture now and then
local function lounge(S: S, t: Trip)
	if os.clock() >= t.nextGesture then
		t.nextGesture = os.clock() + S.rng:NextNumber(LOUNGE.gap[1], LOUNGE.gap[2])
		if #t.gestures > 0 then
			local g = t.gestures[S.rng:NextInteger(1, #t.gestures)]
			ClubAnim.shot(t.npc, g.id, { priority = ClubAnim.names().Priority.Action, fade = C.Fade })
		end
	end
	task.wait(C.Tick)
end

-- off the lounge: to the DJ's front for the booth, to the vestibule on the way out
local function leaveLounge(S: S, t: Trip, want: string)
	Claims.release(S.geo.loungeArea.key(t.loungeSpot :: number), t.npc)
	t.loungeSpot = nil
	S.lounging -= 1
	t.pos = if want == WANT.Booth then S.geo.Route.Front else S.geo.Route.Vestibule
	walkLeg(t.npc, S.geo.routeFeet(t.route[t.pos]))
end

-- at the route's end for the booth: in among the booth's DJs as a hype DJ, once
local function joinBooth(S: S, t: Trip, inBooth: boolean)
	local npc = t.npc
	if not inBooth then
		NpcBody.hold(npc, true)
		npc.root.CFrame = Dj.atSpot(S, S.geo.routeFeet(t.route[t.pos])) + Vector3.new(0, NpcBody.rootHeight(npc), 0)
		npc.slot = t.side
		Dj.showSlot(npc)
		Dj.setRole(npc, HYPE)
		table.insert(S.djs, npc)
		Booth.markNext(S)
		if not t.looping then
			t.looping = true
			task.spawn(Dj.djLoop, S, npc)
		end
	end
	task.wait(C.Tick)
end

-- at the vestibule for the lounge: a free VIP spot while the inlay is under VipMax, else it waits there
local function tryLounge(S: S, t: Trip)
	local npc = t.npc
	local spot = if EarlyDjs.mayLounge(S.vipDancing + S.lounging, S.eventOn, C.VipMax)
		then Spots.freeSpot(S, npc)
		else nil
	if spot == nil then
		task.wait(C.Tick) -- the inlay at VipMax or every VIP spot taken: it waits in the vestibule
		return
	end
	-- counted before the walk's yield, so two DJs at the vestibule together take turns
	t.loungeSpot, S.lounging = spot, S.lounging + 1
	local feet = S.geo.loungeArea.spots[spot]
	walkLeg(npc, feet)
	npc.root.CFrame = NpcBody.facing(feet, S.geo.pitCenter) + Vector3.new(0, NpcBody.rootHeight(npc), 0)
	t.nextGesture = os.clock() + S.rng:NextNumber(LOUNGE.gap[1], LOUNGE.gap[2])
end

-- out of the booth from the waiting spot it holds now (a handover may have moved it to the other side): Leaving
local function leaveBooth(S: S, t: Trip, booth: number)
	local npc = t.npc
	if npc.slot ~= t.side then
		t.side = npc.slot
		t.route = S.geo.route(t.side)
		t.pos = #t.route -- it stands at the new side's waiting spot, its route's last point
	end
	Booth.leave(S, booth)
	Dj.setRole(npc, LEAVING)
	npc.model:SetAttribute(CL.DjNext, nil)
	Booth.markNext(S)
end

-- the next leg in or out, or a hold while another DJ is in the gap (until it has cleared the east mouth)
local function nextLeg(S: S, t: Trip, want: string, booth: number?)
	if booth ~= nil then
		leaveBooth(S, t, booth)
	end
	local to, walk, face = B2B.leg(t.route, t.pos, Rules.inward(want, t.pos, S.geo.Route.Vestibule))
	if to ~= nil and not (B2B.inGap(t.route, t.pos, to) and B2B.gapBusy(gapLegsBut(S, t.npc))) then
		S.gapLegs[t.npc] = { route = t.route, from = t.pos, to = to } -- taken before any yield, so two arriving together take turns
		local function leg()
			goLeg(S, t.npc, t.route[t.pos], t.route[to], walk, face)
		end
		if Rules.throughDoor(t.pos, to, S.geo.Route.Vestibule) then
			Doors.pass(S, leg)
		else
			leg()
		end
		if not t.closed then
			S.gapLegs[t.npc] = nil
			t.pos = to
		end
	else
		task.wait(C.Tick)
	end
end

-- one step of the trip; false once it is over (the body given back, or gone out unseen)
local function tripStep(S: S, t: Trip): boolean
	local want = wantedFor(S, t.key)
	local booth = table.find(S.djs, t.npc)
	local action = Rules.tripAction({
		lounging = t.loungeSpot ~= nil,
		want = want,
		pos = t.pos,
		last = #t.route,
		inBooth = booth ~= nil,
		busy = t.npc.slot == DECK or t.npc.moving == true,
		lent = t.body ~= nil,
		handover = S.geo.Route.Handover,
		vestibule = S.geo.Route.Vestibule,
	})
	if action == ACTION.Lounge then
		lounge(S, t)
	elseif action == ACTION.LeaveLounge then
		leaveLounge(S, t, want)
	elseif action == ACTION.Booth then
		joinBooth(S, t, booth ~= nil)
	elseif action == ACTION.Hold then
		task.wait(C.Tick) -- the controller gives the deck back first
	elseif action == ACTION.GiveBack then
		return false -- a lent body back at the hand-over point: given back
	elseif action == ACTION.Exit then
		if unseen(S, t.start) then
			return false
		end
		task.wait(C.Tick)
	elseif action == ACTION.TryLounge then
		tryLounge(S, t)
	else
		nextLeg(S, t, want, booth)
	end
	return true
end

-- a lent body given back as the house lent it: its own folder and values, unanchored, nothing of the club's on it
local function giveBack(S: S, npc: State.Npc, home: Instance?, homeCfg: unknown)
	npc.aside = nil
	if npc.model.Parent ~= nil then
		Dj.cancelWalk(npc)
		NpcBody.setAction(npc, nil)
		for _, name in { CL.DjRole, CL.DjSlot, CL.DjNext } do
			npc.model:SetAttribute(name, nil)
		end
	end
	npc.role, npc.slot, npc.moving, npc.area, npc.look = nil, nil, nil, nil, nil
	local d = table.find(S.clubDance.npcs, npc) -- out of ClubDance's dancers (its moments and pairs draw on them)
	if d ~= nil then
		table.remove(S.clubDance.npcs, d)
	end
	npc.club = nil
	npc.cfg = homeCfg
	if npc.model.Parent ~= nil then
		npc.model.Parent = home
		NpcBody.hold(npc, false)
	end
end

-- the trip is over: out of the booth and the club's books, the body given back or removed
local function endTrip(S: S, t: Trip, home: Instance?, homeCfg: unknown)
	local npc = t.npc
	local booth = table.find(S.djs, npc)
	if booth ~= nil then
		Booth.leave(S, booth)
		Booth.markNext(S)
	end
	local k = table.find(S.npcs, npc)
	if k ~= nil then
		table.remove(S.npcs, k)
	end
	if t.loungeSpot ~= nil then
		S.lounging -= 1
	end
	Claims.releaseAll(npc)
	S.gapLegs[npc] = nil
	if t.body ~= nil then
		giveBack(S, npc, home, homeCfg)
	else
		npc.model:Destroy()
	end
end

-- A closed trip has no more writes, including after a walk woken by cancelWalk.
local function done(S: S, key: State.TripKey)
	S.trips[key], S.bodies[key], S.tripSide[key], S.kinds[key] = nil, nil, nil, nil
end

function ClubLifeTrip.trip(S: S, key: State.TripKey, side: number, guest: State.Guest?)
	if guest ~= nil and S.guest ~= guest then
		return
	end
	local body: State.Npc? = if guest ~= nil then guest.req.body else nil
	local route = S.geo.route(side)
	local start = S.geo.routeFeet(route[1])
	local home = if body ~= nil then body.model.Parent else nil
	local homeCfg = if body ~= nil then body.cfg else nil
	local npc = bodyFor(S, key, route, start, body)
	if npc == nil then
		done(S, key)
		return
	end
	npc.look = key
	S.bodies[key] = npc
	npc.area = S.geo.loungeArea
	local t: Trip = {
		key = key,
		closed = false,
		side = side,
		body = body,
		npc = npc,
		route = route,
		pos = if body ~= nil then S.geo.Route.Handover else 1,
		start = start,
		looping = false,
		loungeSpot = nil,
		nextGesture = 0,
		gestures = {},
	}
	local function close()
		if guest ~= nil and guest.releaseTrip ~= close then
			return
		end
		-- Keep the release reachable for retry until restoration has completed.
		t.closed = true
		if guest ~= nil then
			npc.guestRequest = nil
		end
		endTrip(S, t, home, homeCfg)
		done(S, key)
		if guest ~= nil then
			guest.releaseTrip = nil
		end
	end
	if guest ~= nil then
		guest.releaseTrip = close
		npc.guestRequest = guest.req
		-- DjGear finds the guest in the crowd. Its release is live before the parent change.
		npc.cfg = S.cfg
		npc.model.Parent = S.crowd
	end
	t.gestures = loadGestures(t)
	local going = true
	while not t.closed and going and npc.model.Parent ~= nil do
		going = tripStep(S, t)
	end
	if not t.closed then
		close()
	end
end

return table.freeze(ClubLifeTrip)
