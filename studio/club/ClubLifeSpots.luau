--!strict
-- The club crowd's bodies, dancing spots and seats (ClubLife): spawning an NPC into the crowd, reserving a dancing spot
-- in its area or an ECLIPSE seat in Claims (shared with every NPC script, so the house's NPCs and the dancers never head
-- for the same one), and giving them up. State in ClubLifeState (S.npcs, S.seatsOf, S.seats).
--
--   ClubLifeSpots.spawnNpc(look) -> Npc?    -- a body for look (NpcBody.spawn with ClubLooks.build and S.cfg), counted
--                                           -- in NpcWalk.stats as the club's; nil (warned) when it could not be built
--   ClubLifeSpots.enter(npc, cf)            -- into the crowd folder at cf (NpcBody.enter)
--   ClubLifeSpots.freeSpot(npc, near?) -> number?
--       -- reserves a random free spot in npc's area (ClubLifeRules.freeSpots: no player within half a SpotSpacing;
--       -- near, a point, limits it to the spots DriftReach from near; without near, a free one of the area's first
--       -- spots is taken before the rest); a clubber takes one of the area's near spots (by the booth) when one is
--       -- free (Clubbers.prefer), for its first spot and each drift; nil when none is free
--   ClubLifeSpots.freeSeats() -> { Seat }   -- the ECLIPSE zone's seats free now (no claim, no Occupant, enabled)
--   ClubLifeSpots.release(npc)              -- gives up its dancing spot
--   ClubLifeSpots.standUp(npc)              -- unseats it and gives up its seat
--   ClubLifeSpots.danceFacing(feet) -> CFrame -- facing the DJ from feet, give or take FaceJitter
--   ClubLifeSpots.loadDances(npc)           -- npc.dances: its loaded moves (an id of 0 is left out), which ClubDance
--                                           -- draws from
-- The ECLIPSE zone's seats are Workspace.Dalbit.Building.Lower.Eclipse's (the VIP ledge included), found again whenever
-- the Building is a new one (a rebuild or a swap), as the Life script finds its tables again.
-- Mirror of studio/club/ClubLifeSpots.luau in the project folder.
local DalbitClub = script.Parent
local D = require(DalbitClub.ClubLifeDeps)
local N = require(DalbitClub.ClubLifeNames)
local S = require(DalbitClub.ClubLifeState)
local Rules = require(DalbitClub.ClubLifeRules)
local Geo = require(DalbitClub.ClubLifeGeo)

local Kit, NpcBody, NpcWalk, Claims, Clubbers, ClubLooks =
	D.Kit, D.NpcBody, D.NpcWalk, D.Claims, D.Clubbers, D.ClubLooks
local C = Kit.ClubLife

local ClubLifeSpots = {}

function ClubLifeSpots.spawnNpc(look: any): S.Npc?
	local npc, err = NpcBody.spawn(look, ClubLooks.build, S.cfg)
	if npc == nil then
		warn("ClubLifeSpots: skipping " .. tostring(look.name) .. ": " .. tostring(err))
		return nil
	end
	-- counted in NpcWalk.stats as the club's
	npc.group = N.Group.Club
	table.insert(S.npcs, npc)
	return npc
end

function ClubLifeSpots.enter(npc: S.Npc, cf: CFrame)
	NpcBody.enter(npc, cf, S.crowd)
end

-- the ECLIPSE zone's seats, scanned again when the Building is a new one
local function scanSeats()
	local b = S.dalbit:FindFirstChild(N.Inst.Building)
	if b == S.seatsOf then
		return
	end
	local seats: { Seat } = {}
	S.seatsOf, S.seats = b, seats
	local lower = if b ~= nil then b:FindFirstChild(N.Inst.Lower) else nil
	local zone = if lower ~= nil then lower:FindFirstChild(N.Inst.Eclipse) else nil
	if zone == nil then
		if b ~= nil then
			warn("ClubLifeSpots: the Building has no Lower.Eclipse zone: the dancers have no seats in it")
		end
		return
	end
	for _, d in zone:GetDescendants() do
		if d:IsA(N.Class.Seat) then
			table.insert(seats, d :: Seat)
		end
	end
end

function ClubLifeSpots.freeSpot(npc: S.Npc, near: Vector3?): number?
	local area: Geo.Area = npc.area
	local players = {}
	for _, r in NpcWalk.playerRoots() do
		table.insert(players, Geo.point(r.Position))
	end
	local function isFree(i: number): boolean
		return Claims.isFree(area.key(i))
	end
	local free =
		Rules.freeSpots(area.points, isFree, players, if near ~= nil then Geo.point(near) else nil, area.first, C)
	if npc.clubber == true and area.near ~= nil then
		free = Clubbers.prefer(free, area.near)
	end
	if #free == 0 then
		return nil
	end
	local i = free[S.rng:NextInteger(1, #free)]
	Claims.claim(area.key(i), npc)
	return i
end

function ClubLifeSpots.freeSeats(): { Seat }
	scanSeats()
	local out = {}
	for _, s in S.seats do
		if Claims.isFree(s) and s.Occupant == nil and not s.Disabled and s.Parent ~= nil then
			table.insert(out, s)
		end
	end
	return out
end

function ClubLifeSpots.release(npc: S.Npc)
	if npc.spot ~= nil then
		Claims.release(npc.area.key(npc.spot), npc)
		npc.spot = nil
	end
end

function ClubLifeSpots.standUp(npc: S.Npc)
	NpcBody.unseat(npc)
	if npc.seat ~= nil then
		Claims.release(npc.seat, npc)
		npc.seat = nil
	end
end

function ClubLifeSpots.danceFacing(feet: Vector3): CFrame
	local jitter = S.rng:NextNumber(-C.FaceJitter, C.FaceJitter)
	return NpcBody.facing(feet, Geo.djFeet) * CFrame.Angles(0, math.rad(jitter), 0)
end

function ClubLifeSpots.loadDances(npc: S.Npc)
	npc.dances = NpcBody.loadSet(npc, C.Dances, Enum.AnimationPriority.Action, true)
end

return table.freeze(ClubLifeSpots)
