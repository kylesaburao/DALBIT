--!strict
-- The B2B DJs' and the guest's way in and out (ClubLife; the user's answer): they appear in front of the lower service
-- lift's door (a fixed closed door: Life's ServiceLift pickup, HouseRules.post on its door's north face, AisleGap out),
-- walk to the club's flush door, through the vestibule and across the club on the navmesh to the front of the booth's
-- entry end, then sidestep through the gap there onto the plinth and on to their waiting spot (scripted: the booth is
-- closed to guests; B2B.route), and leave the same way, removed in front of the service lift. They appear and go only
-- while no player sees that spot (unseen). State in ClubLifeState (S.trips, S.bodies, S.tripSide, S.kinds, S.benched,
-- S.gapLegs, S.early, S.lounging).
--
--   ClubLifeTrip.wantedFor(key) -> Want
--       -- where key's body is wanted (ClubLifeRules.wanted): the guest in the booth while its set is under way; a B2B DJ
--       -- in the booth while the event is on (unless benched for the guest set), in the lounge while early (EarlyDjs),
--       -- else gone
--   ClubLifeTrip.trip(key, side, body?)
--       -- a trip (a B2B DJ's, its key its look; or the guest's, its key the star's): a B2B DJ appears unseen at the
--       -- service lift; a lent body (body given: the guest's, the house's own NPC for that star) starts where the house
--       -- left it, at the hand-over point. Each walks where wantedFor says, to the booth, or to the lounge (an early
--       -- DJ's), or out, turning round at the next route point when that changes; in the booth it is a hype DJ (in
--       -- S.djs), leaving it once it no longer has the deck; in the lounge it stands on a claimed VIP spot (while the
--       -- inlay is under VipMax), facing the pit, and now and then plays a LoungeMoves gesture (Kit.Npc.Anim); out at
--       -- the lift it is removed once no player sees it. A lent body goes out only as far as the hand-over point and
--       -- is given back there (GuestSet.show(star, false)), unanchored, with nothing of the club's left on it. A body
--       -- gone from under it (the house removed a lent one) leaves the booth too
-- Mirror of studio/club/ClubLifeTrip.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local S = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local Geo = require("./ClubLifeGeo")
local Spots = require("./ClubLifeSpots")
local Dj = require("./ClubLifeDj")
local Booth = require("./ClubLifeBooth")
local Cast = require("./ClubLifeCast")

local Kit, Plan, NpcBody, NpcWalk, Claims, B2B, EarlyDjs, GuestSet =
	D.Kit, D.Plan, D.NpcBody, D.NpcWalk, D.Claims, D.B2B, D.EarlyDjs, D.GuestSet
local C = Kit.ClubLife
local CL = C.Client
local B = C.B2B
local WANT, PHASE, ACTION = N.Want, N.Phase, Rules.Action
local ROUTE = Geo.Route
local HYPE, LEAVING, DECK = CL.DjHype, CL.DjLeaving, CL.DjDeck
local routeFeet = Geo.routeFeet
-- an early DJ's lounge: the VIP floor's spots, capped at VipMax, facing the pit, with its gestures and their gap
local L = table.freeze({ area = Geo.loungeArea, moves = B.LoungeMoves, gap = B.LoungeGap, face = Geo.pitCenter })

-- a trip under way: its body, route and place on it, and its lounge spot
type Trip = {
	key: S.TripKey,
	side: number,
	body: S.Npc?,
	npc: S.Npc,
	route: { D.Point },
	pos: number,
	start: Vector3,
	looping: boolean,
	loungeSpot: number?,
	nextGesture: number,
	gestures: { AnimationTrack },
}

local ClubLifeTrip = {}

function ClubLifeTrip.wantedFor(key: S.TripKey): string
	local g = S.guest
	local guestInBooth = g ~= nil and g.key == key and (g.phase == PHASE.In or g.phase == PHASE.Deck)
	return Rules.wanted(S.kinds[key] ~= nil, guestInBooth, S.benched[key] == true, S.eventOn, S.early[key] == true)
end
local wantedFor = ClubLifeTrip.wantedFor

-- no player's head has a clear line to a body standing at feet (the characters, the NPCs and the lift doors don't
-- block it: every lift door leaf, a landing's or a car's, moves only on the clients, so the server's stay shut while
-- a player may see through them open, as from the service car standing open at the lower floor)
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
local function unseen(feet: Vector3): boolean
	local chest = feet + Vector3.new(0, C.AgentHeight / 2, 0)
	local ignore = table.clone(S.cfg.FloorExclude) -- the crowd and the house's NPCs
	for _, leaf in CollectionService:GetTagged(Kit.Lifts.LeafTag) do
		table.insert(ignore, leaf)
	end
	for _, plr in Players:GetPlayers() do
		if plr.Character ~= nil then
			table.insert(ignore, plr.Character)
		end
	end
	sightParams.FilterDescendantsInstances = ignore
	for _, plr in Players:GetPlayers() do
		local head = if plr.Character ~= nil then plr.Character:FindFirstChild(N.Inst.Head) :: BasePart? else nil
		if head ~= nil and workspace:Raycast(head.Position, chest - head.Position, sightParams) == nil then
			return false
		end
	end
	return true
end

-- a walked leg to goal on the navmesh (set onto it only when truly stuck, the reason warned)
local function walkLeg(npc: S.Npc, goal: Vector3)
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
local function goLeg(npc: S.Npc, from: D.Point, to: D.Point, walk: boolean?, face: { number }?)
	if walk then
		walkLeg(npc, routeFeet(to))
	else
		npc.moving = true
		NpcBody.setAction(npc, nil)
		NpcBody.hold(npc, true)
		Dj.djWalk(npc, { routeFeet(from), routeFeet(to) }, if face ~= nil then Geo.worldDir(face) else nil)
	end
end

-- the other trips' legs (B2B.gapBusy: one in the gap at a time)
local function gapLegsBut(npc: S.Npc): { D.Leg }
	local out = {}
	for other, leg in S.gapLegs do
		if other ~= npc then
			table.insert(out, leg)
		end
	end
	return out
end

-- out of the booth's DJs
local function leaveDjs(booth: number)
	table.remove(S.djs, booth)
	if S.primary > booth then
		S.primary -= 1
	end
end

-- the trip's body: a lent one moved into the crowd folder, or a B2B DJ's spawned unseen at the lift; nil when it is no
-- longer wanted before it could appear, or could not be built (warned by ClubLifeSpots)
local function bodyFor(key: S.TripKey, route: { D.Point }, start: Vector3, body: S.Npc?): S.Npc?
	if body ~= nil then
		-- the house's body, lent: in the crowd folder while the club has it (the clients' DjGear finds DJs there)
		body.cfg = S.cfg
		body.model.Parent = S.crowd
		return body
	end
	while wantedFor(key) ~= WANT.Gone and not unseen(start) do
		task.wait(C.Tick)
	end
	-- with no body lent the key is a B2B DJ's look (a guest's star key always comes with its body)
	local npc = if wantedFor(key) ~= WANT.Gone then Spots.spawnNpc(key :: Cast.DancerLook) else nil
	if npc ~= nil then
		Spots.enter(npc, NpcBody.facing(start, routeFeet(route[2])))
	end
	return npc
end

-- the lounge's gestures (Kit.Npc.Anim's LoungeMoves), none for a lent body
local function loadGestures(t: Trip): { AnimationTrack }
	local gestures = {}
	if t.body ~= nil then
		return gestures
	end
	for _, name in L.moves do
		local track = NpcBody.loadTrack(t.npc.animator, Kit.Npc.Anim[name], Enum.AnimationPriority.Action, false)
		if track ~= nil then
			table.insert(gestures, track)
		end
	end
	return gestures
end

-- on a lounge spot and still wanted there: a gesture now and then
local function lounge(t: Trip)
	if os.clock() >= t.nextGesture then
		t.nextGesture = os.clock() + S.rng:NextNumber(L.gap[1], L.gap[2])
		if #t.gestures > 0 then
			t.gestures[S.rng:NextInteger(1, #t.gestures)]:Play(C.Fade)
		end
	end
	task.wait(C.Tick)
end

-- off the lounge: to the DJ's front for the booth, to the vestibule on the way out
local function leaveLounge(t: Trip, want: string)
	Claims.release(L.area.key(t.loungeSpot :: number), t.npc)
	t.loungeSpot = nil
	S.lounging -= 1
	t.pos = if want == WANT.Booth then ROUTE.Front else ROUTE.Vestibule
	walkLeg(t.npc, routeFeet(t.route[t.pos]))
end

-- at the route's end for the booth: in among the booth's DJs as a hype DJ, once
local function joinBooth(t: Trip, inBooth: boolean)
	local npc = t.npc
	if not inBooth then
		NpcBody.hold(npc, true)
		npc.root.CFrame = Dj.atSpot(routeFeet(t.route[t.pos])) + Vector3.new(0, NpcBody.rootHeight(npc), 0)
		npc.slot = t.side
		Dj.showSlot(npc)
		Dj.setRole(npc, HYPE)
		table.insert(S.djs, npc)
		Booth.markNext()
		if not t.looping then
			t.looping = true
			task.spawn(Dj.djLoop, npc)
		end
	end
	task.wait(C.Tick)
end

-- at the vestibule for the lounge: a free VIP spot while the inlay is under VipMax, else it waits there
local function tryLounge(t: Trip)
	local npc = t.npc
	local spot = if EarlyDjs.mayLounge(S.vipDancing + S.lounging, S.eventOn, C.VipMax) then Spots.freeSpot(npc) else nil
	if spot == nil then
		task.wait(C.Tick) -- the inlay at VipMax or every VIP spot taken: it waits in the vestibule
		return
	end
	-- counted before the walk's yield, so two DJs at the vestibule together take turns
	t.loungeSpot, S.lounging = spot, S.lounging + 1
	local feet = L.area.spots[spot]
	walkLeg(npc, feet)
	npc.root.CFrame = NpcBody.facing(feet, L.face) + Vector3.new(0, NpcBody.rootHeight(npc), 0)
	t.nextGesture = os.clock() + S.rng:NextNumber(L.gap[1], L.gap[2])
end

-- out of the booth from the waiting spot it holds now (a handover may have moved it to the other side): Leaving
local function leaveBooth(t: Trip, booth: number)
	local npc = t.npc
	if npc.slot ~= t.side then
		t.side = npc.slot
		t.route = B2B.route(Geo.liftFront, t.side, Plan, B)
		t.pos = #t.route -- it stands at the new side's waiting spot, its route's last point
	end
	leaveDjs(booth)
	Dj.setRole(npc, LEAVING)
	npc.model:SetAttribute(CL.DjNext, nil)
	Booth.markNext()
end

-- the next leg in or out, or a hold while another DJ is in the gap (until it has cleared the east mouth)
local function nextLeg(t: Trip, want: string, booth: number?)
	if booth ~= nil then
		leaveBooth(t, booth)
	end
	local to, walk, face = B2B.leg(t.route, t.pos, Rules.inward(want, t.pos, ROUTE.Vestibule))
	if to ~= nil and not (B2B.inGap(t.route, t.pos, to) and B2B.gapBusy(gapLegsBut(t.npc))) then
		S.gapLegs[t.npc] = { route = t.route, from = t.pos, to = to } -- taken before any yield, so two arriving together take turns
		goLeg(t.npc, t.route[t.pos], t.route[to], walk, face)
		S.gapLegs[t.npc] = nil
		t.pos = to
	else
		task.wait(C.Tick)
	end
end

-- one step of the trip; false once it is over (the body given back, or gone out unseen)
local function tripStep(t: Trip): boolean
	local want = wantedFor(t.key)
	local booth = table.find(S.djs, t.npc)
	local action = Rules.tripAction({
		lounging = t.loungeSpot ~= nil,
		want = want,
		pos = t.pos,
		last = #t.route,
		inBooth = booth ~= nil,
		busy = t.npc.slot == DECK or t.npc.moving == true,
		lent = t.body ~= nil,
		handover = ROUTE.Handover,
		vestibule = ROUTE.Vestibule,
	})
	if action == ACTION.Lounge then
		lounge(t)
	elseif action == ACTION.LeaveLounge then
		leaveLounge(t, want)
	elseif action == ACTION.Booth then
		joinBooth(t, booth ~= nil)
	elseif action == ACTION.Hold then
		task.wait(C.Tick) -- the controller gives the deck back first
	elseif action == ACTION.GiveBack then
		return false -- a lent body back at the hand-over point: given back
	elseif action == ACTION.Exit then
		if unseen(t.start) then
			return false
		end
		task.wait(C.Tick)
	elseif action == ACTION.TryLounge then
		tryLounge(t)
	else
		nextLeg(t, want, booth)
	end
	return true
end

-- a lent body given back as the house lent it: its own folder and values, unanchored, nothing of the club's on it
local function giveBack(npc: S.Npc, home: Instance?, homeCfg: unknown)
	npc.djStop = true
	Dj.cancelWalk(npc)
	NpcBody.setAction(npc, nil)
	for _, name in { CL.DjRole, CL.DjSlot, CL.DjNext } do
		npc.model:SetAttribute(name, nil)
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
local function endTrip(t: Trip, home: Instance?, homeCfg: unknown)
	local npc = t.npc
	local booth = table.find(S.djs, npc)
	if booth ~= nil then
		leaveDjs(booth)
		Booth.markNext()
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
		giveBack(npc, home, homeCfg)
	else
		npc.model:Destroy()
	end
end

-- the trip's books cleared; a lent body's star (its kind, as the trip began) shown as the house's again
local function done(key: S.TripKey, kind: S.TripKind?)
	S.trips[key], S.bodies[key], S.tripSide[key] = nil, nil, nil
	if kind ~= nil then
		GuestSet.show(kind.star, false)
		S.kinds[key] = nil
	end
end

function ClubLifeTrip.trip(key: S.TripKey, side: number, body: S.Npc?)
	local route = B2B.route(Geo.liftFront, side, Plan, B)
	local start = routeFeet(route[1])
	local kind = S.kinds[key]
	local home = if body ~= nil then body.model.Parent else nil
	local homeCfg = if body ~= nil then body.cfg else nil
	local npc = bodyFor(key, route, start, body)
	if npc == nil then
		done(key, kind)
		return
	end
	npc.look = key
	S.bodies[key] = npc
	npc.area = L.area
	local t: Trip = {
		key = key,
		side = side,
		body = body,
		npc = npc,
		route = route,
		pos = if body ~= nil then ROUTE.Handover else 1,
		start = start,
		looping = false,
		loungeSpot = nil,
		nextGesture = 0,
		gestures = {},
	}
	t.gestures = loadGestures(t)
	local going = true
	while going and npc.model.Parent ~= nil do
		going = tripStep(t)
	end
	endTrip(t, home, homeCfg)
	done(key, kind)
end

return table.freeze(ClubLifeTrip)
