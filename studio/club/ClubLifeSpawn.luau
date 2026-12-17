--!strict
-- The club's fixed cast at start (ClubLife): Hina at the deck, the pit's Dancers and the VIP floor's VipDancers,
-- spawned and set going in a venue (S, its ClubLifeState, first in every call); the looks are ClubLifeCast's. Every
-- draw is S.rng's, in ClubLife's order.
--
--   ClubLifeSpawn.cast(S) -> (dancerLooks, hinaLook?)
--       -- the dancers' looks (ClubLifeCast.dancers: the clubbers and the rave dancers within the fixed cast, not
--       -- extra; the rave dancers in RaveLookData's crowd looks, warned and left to the upscale looks when it has
--       -- none) and Hina's
--   ClubLifeSpawn.hina(S, hinaLook?)     -- Hina at the deck, the primary, her act (ClubLifeDj.djLoop), and the B2B's
--                                     -- controller (ClubLifeB2BLoop.run on ClubLooks.B2B)
--   ClubLifeSpawn.dancers(S, dancerLooks) -- the slots shuffled so who starts dancing differs each server; StartDancing of
--       -- them dance (set onto a free pit spot), the rest sit (set onto a free seat), each part-way through its time
--       -- (StartMin at least), so they come and go one at a time; a dancer with no free spot sits, a sitter with no
--       -- free seat dances, and one with neither is skipped, warned. An experienced clubber takes the spots by the
--       -- booth (ClubLifeSpots.freeSpot) and its moves are weighted by it (ClubDance)
--   ClubLifeSpawn.vip(S)               -- the VIP floor's dancers, VipDancers of EventLooks' looks (HouseRules.roster:
--       -- each look once before any twice, women and men keeping the pool's share), each on a free VIP spot
--       -- (VipPreferred first), carrying its look's place in EventLooks.LOOKS (Kit.ClubLife.VipLookAttribute) for
--       -- Life's event dancers
--   ClubLifeSpawn.returning(S)          -- the fixed cast back after Off: each slot of S.castLooks and S.vipLooks with no
--       -- body in the club (S.castBodies) spawned again in its look, one at a time (the venue's Crowd.ArriveRate apart,
--       -- in a thread of its own; it stops if the level turns Off again), appearing unseen at the lift front and walking in
--       -- (ClubLifeExit.appear; the pit's to a free spot, ClubLifeDancer.walkIn; the VIP floor's to a free VIP spot);
--       -- one whose level turns Off again before it appears is dropped
-- At Off when they start (S.castOn false, ClubLifeLevel.bind) dancers and vip draw the looks and spawn no body.
-- Each cast body carries castKind (ClubLifeNames.CastKind) and castSlot, and stands in S.castBodies while it is in
-- the club, so the level's Off sends it out (ClubLifeDancer.staying).
-- Mirror of studio/club/ClubLifeSpawn.luau in the project folder.
local D = require("./ClubLifeDeps")
local State = require("./ClubLifeState")
local Cast = require("./ClubLifeCast")
local Spots = require("./ClubLifeSpots")
local Dancer = require("./ClubLifeDancer")
local Dj = require("./ClubLifeDj")
local B2BLoop = require("./ClubLifeB2BLoop")
local Exit = require("./ClubLifeExit")
local N = require("./ClubLifeNames")

local Kit, NpcBody, NpcWalk, Claims, HouseRules, Clubbers, SeatGroups =
	D.Kit, D.NpcBody, D.NpcWalk, D.Claims, D.HouseRules, D.Clubbers, D.SeatGroups
local ClubLooks, EventLooks, ClubberLookData, RaveLookData =
	D.ClubLooks, D.EventLooks, D.ClubberLookData, D.RaveLookData
local C = Kit.ClubLife
local CL = C.Client

type S = State.State
local KIND = N.CastKind

local ClubLifeSpawn = {}

local function draw(S: S, lo: number, hi: number): number
	return S.rng:NextInteger(lo, hi)
end

function ClubLifeSpawn.cast(S: S): ({ Cast.Entry }, Cast.Look?)
	local dancerPool, hinaLook = Cast.split(ClubLooks.LOOKS, ClubLooks.DJ, ClubLooks.DANCER)
	local rules = { HouseRules = HouseRules, Clubbers = Clubbers }
	local raveLooks = RaveLookData.CROWD_LOOKS
	if #raveLooks == 0 then
		warn("ClubLifeSpawn: RaveLookData has no crowd looks: the pit's rave dancers wear the upscale looks")
	end
	return Cast.dancers(dancerPool, ClubberLookData.LOOKS, raveLooks, C, rules, S.rng), hinaLook
end

function ClubLifeSpawn.hina(S: S, hinaLook: Cast.Look?)
	if hinaLook == nil then
		warn("ClubLifeSpawn: ClubLooks has no DJ look: no Hina and no B2B")
		return
	end
	local npc = Spots.spawnNpc(S, hinaLook)
	if npc == nil then
		return
	end
	Spots.enter(S, npc, Dj.atSpot(S, S.geo.djFeet))
	NpcBody.hold(npc, true)
	npc.slot = CL.DjDeck
	Dj.showSlot(npc)
	Dj.setRole(npc, CL.DjPrimary)
	table.insert(S.djs, npc)
	task.spawn(Dj.djLoop, S, npc)
	task.spawn(B2BLoop.run, S, ClubLooks.B2B)
end

-- seated on a random free seat, set there from its approach (a bench seat's from its bench's end, SeatGroups.bench, as
-- LifeWarm sets a guest): the time left in it
local function seatAt(S: S, npc: State.Npc, list: { Seat }): number
	local seat = list[S.rng:NextInteger(1, #list)]
	Claims.claim(seat, npc)
	npc.seat = seat
	local bench = SeatGroups.bench(seat, S.cfg, NpcWalk.approaches, Kit.Npc.PartyMax)
	local at = (if bench ~= nil then bench.points else SeatGroups.approaches(seat, S.cfg, NpcWalk.approaches))[1]
	npc.approach = at
	local cf = if at ~= nil
		then NpcBody.facing(at, seat.Position)
		else CFrame.new(seat.Position - Vector3.new(0, seat.Size.Y / 2, 0))
	Spots.enter(S, npc, cf)
	NpcBody.sitDown(npc, seat)
	return S.rng:NextNumber(C.StartMin, C.SitTime[2])
end

-- one pit dancer, k-th of the shuffled cast (dancingCount of them start dancing)
-- npc as the fixed cast's slot of kind, in the club
local function castBody(S: S, npc: State.Npc, kind: string, slot: number)
	npc.castKind, npc.castSlot = kind, slot
	local bodies = S.castBodies[kind]
	if bodies == nil then
		bodies = {}
		S.castBodies[kind] = bodies
	end
	bodies[slot] = npc
end

-- Both the initial cast and returning waves can reach a slot. Claim it before creating a body.
local function buildSlot(S: S, kind: string, slot: number, look: Cast.Look): State.Npc?
	local bodies = S.castBodies[kind]
	local existing = if bodies ~= nil then bodies[slot] else nil
	if existing ~= nil and table.find(S.npcs, existing) ~= nil then
		return nil
	end
	return Cast.build(S.castWaves, kind, slot, function()
		local npc = Spots.spawnNpc(S, look)
		if npc ~= nil then
			if not S.castOn then
				Exit.remove(S, npc)
				return nil
			end
			castBody(S, npc, kind, slot)
		end
		return npc
	end)
end

-- a pit dancer's body for its entry, set to its area (nil when it could not be built, warned by ClubLifeSpots)
local function pitBody(S: S, entry: Cast.Entry, slot: number): State.Npc?
	local npc = buildSlot(S, KIND.Pit, slot, entry.look)
	if npc == nil then
		return nil
	end
	npc.area = S.geo.pitArea
	npc.clubber = entry.clubber
	return npc
end

local function dancerAt(S: S, entry: Cast.Entry, k: number, dancingCount: number)
	local npc = pitBody(S, entry, table.find(S.castLooks, entry) :: number)
	if npc == nil then
		return
	end
	local spot = if k <= dancingCount then Spots.freeSpot(S, npc) else nil
	local list = if spot ~= nil then {} else Spots.freeSeats(S)
	if #list == 0 and spot == nil then
		spot = Spots.freeSpot(S, npc)
	end
	local dancing, first = spot ~= nil, nil
	if #list > 0 then
		first = seatAt(S, npc, list)
	elseif spot ~= nil then
		npc.spot = spot
		Spots.enter(S, npc, Spots.danceFacing(S, S.geo.pitArea.spots[spot]))
		first = S.rng:NextNumber(C.StartMin, C.DanceTime[2])
	else
		warn("ClubLifeSpawn: skipping " .. tostring(npc.name) .. ": no free spot or seat")
		Exit.remove(S, npc)
		return
	end
	Spots.loadDances(npc)
	task.spawn(Dancer.dancerLoop, S, npc, dancing, first)
end

function ClubLifeSpawn.dancers(S: S, dancerLooks: { Cast.Entry })
	Cast.shuffle(dancerLooks, function(lo: number, hi: number): number
		return draw(S, lo, hi)
	end)
	S.castLooks = dancerLooks
	if not S.castOn then
		return -- the level is Off: the cast comes in by the lift front when it changes (returning)
	end
	local dancingCount = Cast.dancingCount(#dancerLooks, C.StartDancing)
	for k, entry in dancerLooks do
		dancerAt(S, entry, k, dancingCount)
	end
end

function ClubLifeSpawn.vip(S: S)
	local vipLooks: typeof(EventLooks.LOOKS) = if #EventLooks.LOOKS > 0
		then HouseRules.roster(EventLooks.LOOKS, C.VipDancers, Cast.presentation, S.rng)
		else {}
	S.vipLooks = vipLooks
	if not S.castOn then
		return
	end
	for slot, look in vipLooks do
		local npc = buildSlot(S, KIND.Vip, slot, look)
		if npc ~= nil then
			npc.area = S.geo.vipArea
			local spot = Spots.freeSpot(S, npc)
			if spot == nil then
				warn("ClubLifeSpawn: skipping " .. tostring(npc.name) .. ": no free VIP spot")
				Exit.remove(S, npc)
				continue
			end
			npc.spot = spot
			npc.model:SetAttribute(C.VipLookAttribute, table.find(EventLooks.LOOKS, look))
			Spots.enter(S, npc, Spots.danceFacing(S, S.geo.vipArea.spots[spot]))
			Spots.loadDances(npc)
			S.vipDancing += 1
			task.spawn(Dancer.vipLoop, S, npc)
		end
	end
end

-- the VIP floor's look of slot spawned again, its VIP look attribute set (nil when it could not be built)
local function vipBody(S: S, slot: number): State.Npc?
	local look = S.vipLooks[slot]
	local npc = buildSlot(S, KIND.Vip, slot, look)
	if npc == nil then
		return nil
	end
	npc.area = S.geo.vipArea
	npc.model:SetAttribute(C.VipLookAttribute, table.find(EventLooks.LOOKS, look))
	return npc
end

-- a returning body in: unseen at the lift front, then its loop; dropped if the level turns Off before it appears
local function walkIn(S: S, npc: State.Npc, kind: string)
	local function back(): boolean
		return not S.castOn
	end
	if not Exit.appear(S, npc, back) then
		return
	end
	Spots.loadDances(npc)
	if kind == KIND.Pit then
		Dancer.walkIn(S, npc)
		return
	end
	S.vipDancing += 1
	Dancer.vipLoop(S, npc)
end

-- the slots of one kind with no body in the books (one on its way in or out still counts: ClubLifeExit.remove drops it)
local function missing(S: S, kind: string, count: number): { number }
	local bodies = S.castBodies[kind]
	local out = {}
	for slot = 1, count do
		local npc = if bodies ~= nil then bodies[slot] else nil
		if npc == nil or table.find(S.npcs, npc) == nil then
			table.insert(out, slot)
		end
	end
	return out
end

-- the returning slots one at a time, the venue's ArriveRate apart, while the level still wants the cast
local function returnAll(S: S, current: () -> boolean)
	local gap = 1 / Kit.ShowVenues[S.venue.id].Crowd.ArriveRate
	local slots: { { kind: string, slot: number } } = {}
	for _, slot in missing(S, KIND.Pit, #S.castLooks) do
		table.insert(slots, { kind = KIND.Pit, slot = slot })
	end
	for _, slot in missing(S, KIND.Vip, #S.vipLooks) do
		table.insert(slots, { kind = KIND.Vip, slot = slot })
	end
	for _, s in slots do
		if not S.castOn or not current() then
			return
		end
		local npc = if s.kind == KIND.Pit then pitBody(S, S.castLooks[s.slot], s.slot) else vipBody(S, s.slot)
		if npc ~= nil then
			task.spawn(walkIn, S, npc, s.kind)
		end
		task.wait(gap)
	end
end

function ClubLifeSpawn.returning(S: S)
	task.spawn(returnAll, S, Cast.wave(S.castWaves))
end

return table.freeze(ClubLifeSpawn)
