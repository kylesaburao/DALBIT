--!strict
-- The club's fixed cast at start (ClubLife): Hina at the deck, the pit's Dancers and the VIP floor's VipDancers,
-- spawned and set going in a venue (S, its ClubLifeState, first in every call); the looks are ClubLifeCast's. Every
-- draw is S.rng's, in ClubLife's order.
--
--   ClubLifeSpawn.cast(S) -> (dancerLooks, hinaLook?)
--       -- the dancers' looks (ClubLifeCast.dancers: clubbers within the fixed cast, so the club's dancer count is the
--       -- same at every crowd level) and Hina's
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
-- Mirror of studio/club/ClubLifeSpawn.luau in the project folder.
local D = require("./ClubLifeDeps")
local State = require("./ClubLifeState")
local Cast = require("./ClubLifeCast")
local Spots = require("./ClubLifeSpots")
local Dancer = require("./ClubLifeDancer")
local Dj = require("./ClubLifeDj")
local B2BLoop = require("./ClubLifeB2BLoop")

local Kit, NpcBody, NpcWalk, Claims, HouseRules, Clubbers, ClubLooks, EventLooks, ClubberLookData =
	D.Kit, D.NpcBody, D.NpcWalk, D.Claims, D.HouseRules, D.Clubbers, D.ClubLooks, D.EventLooks, D.ClubberLookData
local C = Kit.ClubLife
local CL = C.Client

type S = State.State

local ClubLifeSpawn = {}

local function draw(S: S, lo: number, hi: number): number
	return S.rng:NextInteger(lo, hi)
end

function ClubLifeSpawn.cast(S: S): ({ Cast.Entry }, Cast.Look?)
	local dancerPool, hinaLook = Cast.split(ClubLooks.LOOKS, ClubLooks.DJ, ClubLooks.DANCER)
	local rules = { HouseRules = HouseRules, Clubbers = Clubbers }
	return Cast.dancers(dancerPool, ClubberLookData.LOOKS, C, rules, S.rng), hinaLook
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

-- seated on a random free seat, set there from its approach: the time left in it
local function seatAt(S: S, npc: State.Npc, list: { Seat }): number
	local seat = list[S.rng:NextInteger(1, #list)]
	Claims.claim(seat, npc)
	npc.seat = seat
	local at = NpcWalk.approaches(seat, S.cfg)[1]
	npc.approach = at
	local cf = if at ~= nil
		then NpcBody.facing(at, seat.Position)
		else CFrame.new(seat.Position - Vector3.new(0, seat.Size.Y / 2, 0))
	Spots.enter(S, npc, cf)
	NpcBody.sitDown(npc, seat)
	return S.rng:NextNumber(C.StartMin, C.SitTime[2])
end

-- one pit dancer, k-th of the shuffled cast (dancingCount of them start dancing)
local function dancerAt(S: S, entry: Cast.Entry, k: number, dancingCount: number)
	local npc = Spots.spawnNpc(S, entry.look)
	if npc == nil then
		return
	end
	npc.area = S.geo.pitArea
	npc.clubber = entry.clubber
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
		npc.model:Destroy()
		return
	end
	Spots.loadDances(npc)
	task.spawn(Dancer.dancerLoop, S, npc, dancing, first)
end

function ClubLifeSpawn.dancers(S: S, dancerLooks: { Cast.Entry })
	Cast.shuffle(dancerLooks, function(lo: number, hi: number): number
		return draw(S, lo, hi)
	end)
	local dancingCount = Cast.dancingCount(#dancerLooks, C.StartDancing)
	for k, entry in dancerLooks do
		dancerAt(S, entry, k, dancingCount)
	end
end

function ClubLifeSpawn.vip(S: S)
	local vipLooks: typeof(EventLooks.LOOKS) = if #EventLooks.LOOKS > 0
		then HouseRules.roster(EventLooks.LOOKS, C.VipDancers, Cast.presentation, S.rng)
		else {}
	for _, look in vipLooks do
		local npc = Spots.spawnNpc(S, look)
		if npc ~= nil then
			npc.area = S.geo.vipArea
			local spot = Spots.freeSpot(S, npc)
			if spot == nil then
				warn("ClubLifeSpawn: skipping " .. tostring(npc.name) .. ": no free VIP spot")
				npc.model:Destroy()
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

return table.freeze(ClubLifeSpawn)
