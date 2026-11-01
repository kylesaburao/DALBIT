--!strict
-- The club's fixed cast at start (ClubLife): Hina at the deck, the pit's Dancers and the VIP floor's VipDancers,
-- spawned and set going; the looks are ClubLifeCast's. Every draw is S.rng's, in ClubLife's order.
--
--   ClubLifeSpawn.cast() -> (dancerLooks, hinaLook?)
--       -- the dancers' looks (ClubLifeCast.dancers: clubbers within the fixed cast, so the club's dancer count is the
--       -- same at every crowd level) and Hina's
--   ClubLifeSpawn.hina(hinaLook?)     -- Hina at the deck, the primary, her act (ClubLifeDj.djLoop), and the B2B's
--                                     -- controller (ClubLifeB2BLoop.run on ClubLooks.B2B)
--   ClubLifeSpawn.dancers(dancerLooks) -- the slots shuffled so who starts dancing differs each server; StartDancing of
--       -- them dance (set onto a free pit spot), the rest sit (set onto a free seat), each part-way through its time
--       -- (StartMin at least), so they come and go one at a time; a dancer with no free spot sits, a sitter with no
--       -- free seat dances, and one with neither is skipped, warned. An experienced clubber takes the spots by the
--       -- booth (ClubLifeSpots.freeSpot) and its moves are weighted by it (ClubDance)
--   ClubLifeSpawn.vip()               -- the VIP floor's dancers, VipDancers of EventLooks' looks (HouseRules.roster:
--       -- each look once before any twice, women and men keeping the pool's share), each on a free VIP spot
--       -- (VipPreferred first), carrying its look's place in EventLooks.LOOKS (Kit.ClubLife.VipLookAttribute) for
--       -- Life's event dancers
-- Mirror of studio/club/ClubLifeSpawn.luau in the project folder.
local DalbitClub = script.Parent
local D = require(DalbitClub.ClubLifeDeps)
local S = require(DalbitClub.ClubLifeState)
local Geo = require(DalbitClub.ClubLifeGeo)
local Cast = require(DalbitClub.ClubLifeCast)
local Spots = require(DalbitClub.ClubLifeSpots)
local Dancer = require(DalbitClub.ClubLifeDancer)
local Dj = require(DalbitClub.ClubLifeDj)
local B2BLoop = require(DalbitClub.ClubLifeB2BLoop)

local Kit, NpcBody, NpcWalk, Claims, HouseRules, Clubbers, ClubLooks, EventLooks, ClubberLookData =
	D.Kit, D.NpcBody, D.NpcWalk, D.Claims, D.HouseRules, D.Clubbers, D.ClubLooks, D.EventLooks, D.ClubberLookData
local C = Kit.ClubLife
local CL = C.Client

local ClubLifeSpawn = {}

local function draw(lo: number, hi: number): number
	return S.rng:NextInteger(lo, hi)
end

function ClubLifeSpawn.cast(): ({ Cast.Entry }, Cast.Look?)
	local dancerPool, hinaLook = Cast.split(ClubLooks.LOOKS, ClubLooks.DJ, ClubLooks.DANCER)
	local rules = { HouseRules = HouseRules, Clubbers = Clubbers }
	return Cast.dancers(dancerPool, ClubberLookData.LOOKS, C, rules, S.rng), hinaLook
end

function ClubLifeSpawn.hina(hinaLook: Cast.Look?)
	if hinaLook == nil then
		warn("ClubLifeSpawn: ClubLooks has no DJ look: no Hina and no B2B")
		return
	end
	local npc = Spots.spawnNpc(hinaLook)
	if npc == nil then
		return
	end
	Spots.enter(npc, Dj.atSpot(Geo.djFeet))
	NpcBody.hold(npc, true)
	npc.slot = CL.DjDeck
	Dj.showSlot(npc)
	Dj.setRole(npc, CL.DjPrimary)
	table.insert(S.djs, npc)
	task.spawn(Dj.djLoop, npc)
	task.spawn(B2BLoop.run, ClubLooks.B2B)
end

-- seated on a random free seat, set there from its approach: the time left in it
local function seatAt(npc: S.Npc, list: { Seat }): number
	local seat = list[S.rng:NextInteger(1, #list)]
	Claims.claim(seat, npc)
	npc.seat = seat
	local at = NpcWalk.approaches(seat, S.cfg)[1]
	npc.approach = at
	local cf = if at ~= nil
		then NpcBody.facing(at, seat.Position)
		else CFrame.new(seat.Position - Vector3.new(0, seat.Size.Y / 2, 0))
	Spots.enter(npc, cf)
	NpcBody.sitDown(npc, seat)
	return S.rng:NextNumber(C.StartMin, C.SitTime[2])
end

-- one pit dancer, k-th of the shuffled cast (dancingCount of them start dancing)
local function dancerAt(entry: Cast.Entry, k: number, dancingCount: number)
	local npc = Spots.spawnNpc(entry.look)
	if npc == nil then
		return
	end
	npc.area = Geo.pitArea
	npc.clubber = entry.clubber
	local spot = if k <= dancingCount then Spots.freeSpot(npc) else nil
	local list = if spot ~= nil then {} else Spots.freeSeats()
	if #list == 0 and spot == nil then
		spot = Spots.freeSpot(npc)
	end
	local dancing, first = spot ~= nil, nil
	if #list > 0 then
		first = seatAt(npc, list)
	elseif spot ~= nil then
		npc.spot = spot
		Spots.enter(npc, Spots.danceFacing(Geo.pitArea.spots[spot]))
		first = S.rng:NextNumber(C.StartMin, C.DanceTime[2])
	else
		warn("ClubLifeSpawn: skipping " .. tostring(npc.name) .. ": no free spot or seat")
		npc.model:Destroy()
		return
	end
	Spots.loadDances(npc)
	task.spawn(Dancer.dancerLoop, npc, dancing, first)
end

function ClubLifeSpawn.dancers(dancerLooks: { Cast.Entry })
	Cast.shuffle(dancerLooks, draw)
	local dancingCount = Cast.dancingCount(#dancerLooks, C.StartDancing)
	for k, entry in dancerLooks do
		dancerAt(entry, k, dancingCount)
	end
end

function ClubLifeSpawn.vip()
	local vipLooks = if #EventLooks.LOOKS > 0
		then HouseRules.roster(EventLooks.LOOKS, C.VipDancers, Cast.presentation, S.rng)
		else {}
	for _, look in vipLooks do
		local npc = Spots.spawnNpc(look)
		if npc ~= nil then
			npc.area = Geo.vipArea
			local spot = Spots.freeSpot(npc)
			if spot == nil then
				warn("ClubLifeSpawn: skipping " .. tostring(npc.name) .. ": no free VIP spot")
				npc.model:Destroy()
				continue
			end
			npc.spot = spot
			npc.model:SetAttribute(C.VipLookAttribute, table.find(EventLooks.LOOKS, look))
			Spots.enter(npc, Spots.danceFacing(Geo.vipArea.spots[spot]))
			Spots.loadDances(npc)
			S.vipDancing += 1
			task.spawn(Dancer.vipLoop, npc)
		end
	end
end

return table.freeze(ClubLifeSpawn)
