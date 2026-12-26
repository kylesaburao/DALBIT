--!strict
-- The house life's parties and their guests as records (6b3-L, the Life split): a new party in the house's books (its
-- guests' looks drawn from their pools, or its people given: a celebrity visit's, its fans and photographer), its
-- removal, its guests' walks (setWants) and their verdict, the guests that leave it, standing places, a leaving
-- party's waiting spots in the lift hall and the floor it stands on. The books are LifeState's (parties, partySet,
-- nextId, lookUses, clubberUses, eventUses).
--
-- A party is Machine's record with members (its guests: { party, look, name, lookIndex, lookUse, clubber, ... } and a
-- visit's role, star, guard, work, walkAnim, post, index), epoch (its walk), event, vip, and what the steps add.
--
--   LifeParties.newParty(a, now, event) -- a new party (Population's arrival a; event: one of the club event's dancers,
--                             -- its looks EventLooks'), each pool with its own wear counts, the least-worn look taken
--                             -- (HouseRules.takeLook); a party with its people given (a.members) is a fixed party:
--                             -- a visit's counts a.size, sits a.seated in a.zones, is kept; its fans' counts nowhere
--   LifeParties.removeParty(p, keepGuests) -- out of the books: claims, jobs, the host's queue, its lift tickets, its
--                             -- visit (Celeb.gone); its guests go too unless a lift takes them, and always the guests
--                             -- its walk out went on without (p.lateGuests, LifeLeave)
--   LifeParties.releaseCar(p) -- return a waiting departure, leaving a boarded trip to its ride
--   LifeParties.finishArrival(p) -- hand an arrival's lift ticket back (ticket.done)
--   LifeParties.despawn(m), handOver(m, guests, out) -- a guest gone (its claims, held food and look freed), or handed
--                             -- to the street with its step out of the car (StreetGuests.hand)
--   LifeParties.setWants(p, make, together) -- a new walk for every guest (make(m, k) its want); together: in formation
--                             -- (NpcWalk.party, the party's id the seed), but a want that holds first (want.hold)
--                             -- walks alone
--   LifeParties.results(p)    -- each guest's end of the party's walk: index -> { ok, at } once done (HouseRules.regroup's)
--   LifeParties.verdict(p, now, wait) -- the walk's verdict (HouseRules.regroup), wait seconds after the first got there
--   LifeParties.prune(p)      -- guests whose build failed, whose body is gone, lost or off every floor leave
--   LifeParties.loss(p, why)  -- a celebrity visit's party losing members or leaving other than by its walk out: warned
--   LifeParties.standing(at, dir, n, floor) -- standing places for n guests round a plan point (HouseRules.spread)
--   LifeParties.lobbyPoints(p, n) -- up to n waiting spots in its floor's lift hall, claimed for it (HouseRules.waitSpots)
--   LifeParties.lobbyRoom(floor) -> (free, total) -- the floor's lift hall's waiting spots nobody holds, and all of them
--   LifeParties.floorOf(p)    -- the floor the party stands on now: its first guest's, else its venue's arrival floor
--   LifeParties.offFloors(m), vipWorn() -- whether a guest's body is off every floor (FloorBand); the event looks
--                             -- ClubLife's VIP dancers wear now (Kit.Npc.VipLookAttribute)
-- Kit values: Kit.Npc (ClubberUmbra, ClubberDancerLooks, CrowdFolder, VipLookAttribute, FloorBand, PartyGap, PartyRow,
-- Venues).
-- Mirror of studio/npc/LifeParties.luau in the project folder.
local SkyCarPartyRules = require("./SkyCarPartyRules")
local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifeSetup = require(DalbitNpcs.LifeSetup) :: any
local LifeLinks = require(DalbitNpcs.LifeLinks) :: any
local LifePlaces = require(DalbitNpcs.LifePlaces) :: any
local LifeBodies = require(DalbitNpcs.LifeBodies) :: any
local LifeWalk = require(DalbitNpcs.LifeWalk) :: any

local Machine, Service, Staff, Claims, NpcBody, NpcWalk, HouseLooks, HouseRules, Clubbers, Kitchen =
	D.Machine, D.Service, D.Staff, D.Claims, D.NpcBody, D.NpcWalk, D.HouseLooks, D.HouseRules, D.Clubbers, D.Kitchen
local C = D.Kit.Npc
local Want, State = N.Want, N.State
local setAction = NpcBody.setAction
local planOf, floorPoint = LifeGeo.planOf, LifeGeo.floorPoint
local tracing = LifeSetup.tracing
local eventLookList, clubberLookList, celeb = LifeLinks.eventLookList, LifeLinks.clubberLookList, LifeLinks.celeb
local lobbySpots = LifePlaces.lobbySpots
local overlay = LifeBodies.overlay
local lose = LifeWalk.lose

-- a party (Machine's record), a guest and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type WantRecord = any

local LifeParties = {}

-- hand a lift ticket back (the party is out, or gone): ticket.done for an arrival
local function finishArrival(p: Party)
	local ticket = p.arrival
	p.arrival = nil
	if ticket then
		pcall(ticket.done)
	end
end

-- hand a guest's body to the street (its car open at the street floor): the street walks it off and removes it out of
-- sight, after its step out of the car (out: floor points, the ticket's stepOut, or nil); here the guest is done
-- (despawn then frees its claims and look, and leaves the body alone)
local function handOver(m: Member, guests: any, out: { Vector3 }?): boolean
	local npc = m.npc
	if m.dead or not npc or not npc.model.Parent then
		return false
	end
	m.dead = true
	m.npc = nil
	overlay(npc, nil)
	setAction(npc, nil)
	guests.hand(npc, out)
	return true
end

local function despawn(m: Member)
	m.dead = true
	Claims.releaseAll(m)
	if m.npc then
		LifeLinks.eatDrop(m)
		m.npc.model:Destroy()
	end
	if m.lookIndex then
		local left = (m.lookUse[m.lookIndex] or 0) - 1
		m.lookUse[m.lookIndex] = if left > 0 then left else nil
		m.lookIndex = nil
	end
end

-- the event looks (indices in EventLooks.LOOKS) ClubLife's VIP dancers wear now: look index -> how many (they set
-- Kit.Npc.VipLookAttribute on their models; read at each new party, as they may spawn after this script starts)
local function vipWorn(): { [number]: number }
	local out = {}
	local crowd = workspace:FindFirstChild(C.CrowdFolder)
	if crowd then
		for _, model in crowd:GetChildren() do
			local k = model:GetAttribute(C.VipLookAttribute)
			if type(k) == "number" then
				out[k] = (out[k] or 0) + 1
			end
		end
	end
	return out
end

-- a celebrity visit's party losing members or leaving the house other than by its walk out: warned, with why (its
-- slot under Kit.Celeb.Overlap frees once it is sent home or starts to leave; removeParty's Celeb.gone forgets it)
local function loss(p: Party, why: string)
	if p.visit then
		warn("Life: celebrity visit " .. tostring(p.visit.act) .. " (party " .. p.id .. "): " .. why)
	end
end

-- a party whose people are given, not drawn (a celebrity visit's, or its fans and photographer: a.starParty, the party
-- they go with, HouseRules.fansOf), each member from a.members' { look, role, star, guard, work, walkAnim, post }. A
-- visit's party (a, the visit's record itself) counts a.size toward the ceiling, sits its first a.seated in a.zones,
-- is kept (never a leaver) and dances in ECLIPSE on the VIP floor first (Visit.clubSeek); its fans' party counts nowhere (lobby) and goes
-- with its star party. Either is as big as its people (Machine.new's ceiling its own size), never drawn under
-- Kit.Npc.PartyMax
local function newFixedParty(a: any, now: number): Party
	local star = HouseRules.fansOf(a)
	-- its people are given, not drawn, so its own count is its ceiling (a whole group's visit is past Kit.Npc.PartyMax)
	local size: number = if star ~= nil then #a.members else a.size
	local p = Machine.new(S.nextId, size, a.itinerary, now, C, size)
	p.members, p.epoch, p.event, p.vip = {}, 0, false, star == nil
	if star ~= nil then
		p.lobby, p.starParty = true, star
	else
		p.seated, p.zones, p.keep, p.visit = a.seated, a.zones, true, a
	end
	for k, c in a.members do
		table.insert(p.members, {
			party = p,
			look = c.look,
			name = c.look.name,
			role = c.role,
			star = c.star,
			guard = c.guard == true,
			work = c.work,
			walkAnim = c.walkAnim,
			post = c.post,
			index = k,
		})
	end
	S.partySet[p] = true
	table.insert(S.parties, p)
	return p
end

-- a new party in the house's books; event, one of the club event's dancers (its looks EventLooks', the customers'
-- HouseLooks.CUSTOMERS; each pool with its own wear counts, the least-worn look taken: HouseRules.takeLook); a party
-- with its people given (a.members) is newFixedParty's
local function newParty(a: any, now: number, event: boolean?): Party
	S.nextId += 1
	if a.members then
		return newFixedParty(a, now)
	end
	local p = Machine.new(S.nextId, a.size, a.itinerary, now, C)
	p.members, p.epoch, p.event, p.vip = {}, 0, event == true, a.vip == true
	-- the experienced clubbers (Population's clubber parties, and UMBRA's few: Clubbers.umbraClubber per guest) wear
	-- the guests' part of ClubberLookData's looks, with their own wear counts
	local clubberPool = if event then {} else clubberLookList()
	p.clubber = a.clubber == true and #clubberPool > 0
	local clubberNear = {}
	local pool = if event then eventLookList() else HouseLooks.CUSTOMERS
	local uses = if event then S.eventUses else S.lookUses
	-- the looks of this pool worn in the party's first venue now: a look worn again goes to another venue while one is
	-- left
	local near = {}
	-- an event dancer counts ClubLife's VIP dancers' looks as worn, and a VIP party also as near (the same floor)
	local worn: { [number]: number } = if event then vipWorn() else {}
	local pick = if next(worn) ~= nil then HouseRules.addWorn(uses, worn) else uses
	if p.vip then
		for k in worn do
			near[k] = 1
		end
	end
	for _, other in S.parties do
		if other.state ~= State.Gone and Machine.venue(other) == a.itinerary[1] then
			for _, m in other.members do
				if m.lookIndex and m.lookUse == uses and not m.dead then
					near[m.lookIndex] = 1
				end
			end
		end
	end
	if #clubberPool > 0 then
		for _, other in S.parties do
			if other.state ~= State.Gone and Machine.venue(other) == a.itinerary[1] then
				for _, m in other.members do
					if m.lookIndex and m.lookUse == S.clubberUses and not m.dead then
						clubberNear[m.lookIndex] = 1
					end
				end
			end
		end
	end
	for i = 1, a.size do
		if
			#clubberPool > 0 and (p.clubber or Clubbers.umbraClubber(a.itinerary, S.rng:NextNumber(), C.ClubberUmbra))
		then
			local k = HouseRules.takeLook(#clubberPool, S.clubberUses, S.rng, clubberNear) :: number
			S.clubberUses[k] = (S.clubberUses[k] or 0) + 1
			clubberNear[k] = 1
			local look = clubberPool[k]
			table.insert(
				p.members,
				{ party = p, look = look, lookIndex = k, lookUse = S.clubberUses, clubber = true, name = look.name }
			)
			continue
		end
		local k = HouseRules.takeLook(#pool, pick, S.rng, near)
		if k then
			uses[k] = (uses[k] or 0) + 1
			if pick ~= uses then
				pick[k] = (pick[k] or 0) + 1
			end
			near[k] = 1
		end
		local look = k and pool[k]
		table.insert(p.members, {
			party = p,
			look = look,
			lookIndex = k,
			lookUse = uses,
			name = if look then look.name else N.GuestName .. S.nextId .. N.GuestSep .. i,
		})
	end
	S.partySet[p] = true
	table.insert(S.parties, p)
	return p
end

function LifeParties.releaseCar(p: Party)
	local car = p.skyCarLeave
	if type(car) == "table" then
		SkyCarPartyRules.release(p, car)
	end
end

-- the party leaves the house's books: claims, jobs, the host's queue and its lift tickets (an arrival's, or a hold on a
-- car it was boarding); its guests go too unless a lift takes them
local function removeParty(p: Party, keepGuests: boolean?)
	if not S.partySet[p] then
		return
	end
	S.partySet[p] = nil
	LifeParties.releaseCar(p)
	local i = table.find(S.parties, p)
	if i then
		table.remove(S.parties, i)
	end
	Claims.releaseAll(p)
	Service.drop(S.q, p)
	Kitchen.drop(S.kitchen, p)
	Staff.leave(S.host.m, p)
	finishArrival(p)
	if p.depart then
		pcall(p.depart.release)
		p.depart, p.boardSpots = nil, nil
	end
	if p.state ~= State.Gone then
		loss(p, "removed from the house in " .. p.state)
	end
	local cm = p.visit and celeb()
	if cm then
		local ok, err = pcall(cm.gone, p.visit)
		if not ok then
			warn("Life: party " .. p.id .. "'s visit: " .. tostring(err))
		end
	end
	if not keepGuests then
		for _, m in p.members do
			despawn(m)
		end
	end
	if p.lateGuests ~= nil then
		for _, m in p.lateGuests do
			despawn(m)
		end
	end
end

-- a new walk for every guest: make(m, k) gives guest k's want. together: the party walks it together, in formation
-- (brief 24 item 7, NpcWalk.party; the first member walking with manners leads, the party's id seeds its jitter): every
-- Walk or Seat want with manners shares one handle, the party's walk; a want that holds before it walks (want.hold, a
-- visit's star at its greeting: LifeWalk.walkWant) walks alone, so the rest form up without it
local function setWants(p: Party, make: (Member, number) -> WantRecord, together: boolean?)
	p.epoch += 1
	local walkers, wants = {}, {}
	for k, m in p.members do
		local w = make(m, k)
		w.epoch = p.epoch
		m.want = w
		if
			together
			and m.npc
			and (w.kind == Want.Walk or w.kind == Want.Seat)
			and w.manners ~= false
			and w.hold == nil
		then
			table.insert(walkers, m.npc)
			table.insert(wants, w)
		end
	end
	if #walkers > 1 then
		local handle = NpcWalk.party(walkers, { seed = p.id })
		for _, w in wants do
			w.party = handle
		end
	end
end

-- each guest's end of the party's walk (its want of this epoch, once done): index -> { ok, at }
local function results(p: Party): { [number]: { ok: boolean, at: number } }
	local out = {}
	for i, m in p.members do
		local w = m.want
		if w and w.epoch == p.epoch and w.done then
			out[i] = { ok = w.ok, at = w.at }
		end
	end
	return out
end

-- the party's walk verdict (HouseRules.regroup), wait seconds after the first guest got there
local function verdict(p: Party, now: number, wait: number): string?
	return HouseRules.regroup(results(p), #p.members, now, wait)
end

-- whether an entered guest's body is off every floor (further than FloorBand from each: fallen out of the house)
local function offFloors(m: Member): boolean
	return LifeGeo.floorNear(m.npc.root.Position, C.FloorBand) == nil
end

-- guests whose build failed (m.failed, the reason), whose body is gone or lost (lose), or off every floor, leave the
-- party and the house; a celebrity visit's are warned (loss)
local function prune(p: Party)
	for i = #p.members, 1, -1 do
		local m = p.members[i]
		local gone = m.failed or m.lost or (m.entered and (not m.npc or not m.npc.model.Parent))
		if not gone and m.entered and offFloors(m) then
			lose(m, "off every floor")
			gone = true
		end
		if gone then
			loss(
				p,
				tostring(m.name)
					.. " left the party: "
					.. (
						if type(m.failed) == "string" then m.failed elseif m.lost then "lost" else "its body was removed"
					)
			)
			despawn(m)
			table.remove(p.members, i)
		end
	end
end

-- standing places for n guests round a plan point, rows stepping along dir, on floor
local function standing(at: { number }, dir: { number }, n: number, floor: string): { any }
	local out = {}
	for k, pt in HouseRules.spread(at, dir, n, C.PartyGap, C.PartyRow) do
		out[k] = floorPoint(pt, floor)
	end
	return out
end

-- the waiting spots a leaving party gathers on, up to n of them in its floor's lift hall (p.leaveFloor), together by
-- the door of the car assigned to its call (assignedCar; p.waitCar, nil before one is), else by the nearest door with
-- room (HouseRules.waitSpots): free ones, never shared, claimed for the party (Claims) till
-- its lift comes, so two parties never head for one spot. Each { at, face } (world points); fewer than n when the hall
-- has too few free (warned): the guests past the last stand where they are
local function lobbyKey(floor: string, door: number, k: number): string
	return N.Key.Lobby .. floor .. N.Key.Sep .. door .. N.Key.Sep .. k
end

-- the floor's lift hall's waiting spots nobody holds (Claims), and all of them
local function lobbyRoom(floor: string): (number, number)
	local free, total = 0, 0
	for door, d in lobbySpots[floor] do
		for k in d.spots do
			total += 1
			if Claims.isFree(lobbyKey(floor, door, k)) then
				free += 1
			end
		end
	end
	return free, total
end

local function lobbyPoints(p: Party, n: number): { { at: any, face: any } }
	local byDoor = lobbySpots[p.leaveFloor]
	local function key(door: number, k: number): string
		return lobbyKey(p.leaveFloor, door, k)
	end
	local from = nil
	for _, m in p.members do
		if m.npc and m.npc.model.Parent and not m.lost then
			local x, y = planOf(m.npc.root.Position)
			from = { x, y }
			break
		end
	end
	local out, trace = {}, {}
	for _, pick in
		HouseRules.waitSpots(byDoor, if p.waitCar then tonumber(p.waitCar) else nil, n, from, function(door, k)
			return Claims.isFree(key(door, k))
		end)
	do
		Claims.claim(key(pick.door, pick.k), p)
		local s = byDoor[pick.door].spots[pick.k]
		table.insert(out, { at = floorPoint(s.at, p.leaveFloor), face = floorPoint(s.toward, p.leaveFloor) })
		table.insert(trace, string.format("door %d at %.1f,%.1f", pick.door, s.at[1], s.at[2]))
	end
	if #out < n then
		warn(
			string.format(
				"Life: party %s: %d of %d have no free waiting spot on %s; they stand where they are",
				tostring(p.id),
				n - #out,
				n,
				tostring(p.leaveFloor)
			)
		)
	end
	if tracing() then
		print(
			string.format(
				"Life: party %s waits on %s (car %s): %s",
				tostring(p.id),
				tostring(p.leaveFloor),
				tostring(p.waitCar),
				table.concat(trace, "; ")
			)
		)
	end
	return out
end

-- the floor the party stands on now: its first guest's
local function floorOf(p: Party): string
	for _, m in p.members do
		if m.npc and m.npc.model.Parent and not m.lost then
			local key = LifeGeo.floorNear(m.npc.root.Position, C.FloorBand)
			if key then
				return key
			end
		end
	end
	return C.Venues[Machine.venue(p) or p.itinerary[1]].arrive
end

LifeParties.finishArrival = finishArrival
LifeParties.handOver = handOver
LifeParties.despawn = despawn
LifeParties.vipWorn = vipWorn
LifeParties.loss = loss
LifeParties.newFixedParty = newFixedParty
LifeParties.newParty = newParty
LifeParties.removeParty = removeParty
LifeParties.setWants = setWants
LifeParties.results = results
LifeParties.verdict = verdict
LifeParties.offFloors = offFloors
LifeParties.prune = prune
LifeParties.standing = standing
LifeParties.lobbyPoints = lobbyPoints
LifeParties.lobbyRoom = lobbyRoom
LifeParties.floorOf = floorOf

return LifeParties
