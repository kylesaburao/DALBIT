--!strict
-- The club crowd's bodies, dancing spots and seats (ClubLife): spawning an NPC into the crowd, reserving a dancing spot
-- in its area or a seat of its venue in Claims (shared with every NPC script, so the house's NPCs and the dancers never head
-- for the same one), and giving them up. State in the venue's ClubLifeState (S.npcs, S.seatsOf, S.seats), S first in
-- every call that reads it.
--
--   ClubLifeSpots.spawnNpc(S, look) -> Npc?    -- a body for look (NpcBody.spawn with ClubLooks.build and S.cfg), counted
--                                           -- in NpcWalk.stats as the club's; nil (warned) when it could not be built
--   ClubLifeSpots.enter(S, npc, cf)            -- into the crowd folder at cf (NpcBody.enter)
--   ClubLifeSpots.freeSpot(S, npc, near?) -> number?
--       -- reserves a random free spot in npc's area (ClubLifeRules.freeSpots: no player within half a SpotSpacing;
--       -- near, a point, limits it to the spots DriftReach from near; without near, a free one of the area's first
--       -- spots is taken before the rest); a clubber takes one of the area's near spots (by the booth) when one is
--       -- free (Clubbers.prefer), for its first spot and each drift; nil when none is free
--   ClubLifeSpots.freeSeats(S) -> { Seat }   -- the venue's zone's seats free now (no claim, no Occupant, enabled)
--   ClubLifeSpots.release(npc)              -- gives up its dancing spot
--   ClubLifeSpots.standUp(npc)              -- unseats it and gives up its seat
--   ClubLifeSpots.danceFacing(S, feet) -> CFrame -- facing the DJ from feet, give or take FaceJitter
--   ClubLifeSpots.freeSpotBy(rng, npc, near?) -> number?, ClubLifeSpots.facingToward(rng, feet, toward) -> CFrame
--       -- freeSpot's and danceFacing's rules for any crowd on an area (a show venue's: VenueDance)
--   ClubLifeSpots.loadDances(npc)           -- npc.dances: its loaded moves (an id of 0 is left out), which ClubDance
--                                           -- draws from
-- The venue's seats are those under Workspace.Dalbit.Building's S.venue.names.seatZone path (ECLIPSE's: Lower.Eclipse,
-- the VIP ledge included), found again whenever
-- the Building is a new one (a rebuild or a swap), as the Life script finds its tables again.
-- Mirror of studio/club/ClubLifeSpots.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local Geo = require("./ClubLifeGeo")
local Cast = require("./ClubLifeCast")

local Kit, NpcBody, NpcWalk, Claims, Clubbers, ClubLooks =
	D.Kit, D.NpcBody, D.NpcWalk, D.Claims, D.Clubbers, D.ClubLooks
local C = Kit.ClubLife

type S = State.State

local ClubLifeSpots = {}

function ClubLifeSpots.spawnNpc(S: S, look: Cast.Look): State.Npc?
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

function ClubLifeSpots.enter(S: S, npc: State.Npc, cf: CFrame)
	NpcBody.enter(npc, cf, S.crowd)
end

-- the venue's seats' zone under the Building (its seatZone path), or nil
local function seatZone(S: S, b: Instance?): Instance?
	local at = b
	for _, name in S.venue.names.seatZone do
		at = if at ~= nil then at:FindFirstChild(name) else nil
	end
	return at
end

-- the venue's seats, scanned again when the Building is a new one
local function scanSeats(S: S)
	local b = S.dalbit:FindFirstChild(N.Inst.Building)
	if b == S.seatsOf then
		return
	end
	local seats: { Seat } = {}
	S.seatsOf, S.seats = b, seats
	local zone = seatZone(S, b)
	if zone == nil then
		if b ~= nil then
			warn(
				"ClubLifeSpots: the Building has no "
					.. table.concat(S.venue.names.seatZone, ".")
					.. " zone: "
					.. S.venue.id
					.. "'s dancers have no seats in it"
			)
		end
		return
	end
	for _, d in zone:GetDescendants() do
		if d:IsA(N.Class.Seat) then
			table.insert(seats, d :: Seat)
		end
	end
end

function ClubLifeSpots.freeSpotBy(rng: Random, npc: State.Npc, near: Vector3?): number?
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
	local i = free[rng:NextInteger(1, #free)]
	Claims.claim(area.key(i), npc)
	return i
end

function ClubLifeSpots.freeSpot(S: S, npc: State.Npc, near: Vector3?): number?
	return ClubLifeSpots.freeSpotBy(S.rng, npc, near)
end

function ClubLifeSpots.freeSeats(S: S): { Seat }
	scanSeats(S)
	local out = {}
	for _, s in S.seats do
		if Claims.isFree(s) and s.Occupant == nil and not s.Disabled and s.Parent ~= nil then
			table.insert(out, s)
		end
	end
	return out
end

function ClubLifeSpots.release(npc: State.Npc)
	if npc.spot ~= nil then
		Claims.release(npc.area.key(npc.spot), npc)
		npc.spot = nil
	end
end

function ClubLifeSpots.standUp(npc: State.Npc)
	NpcBody.unseat(npc)
	if npc.seat ~= nil then
		Claims.release(npc.seat, npc)
		npc.seat = nil
	end
end

function ClubLifeSpots.facingToward(rng: Random, feet: Vector3, toward: Vector3): CFrame
	local jitter = rng:NextNumber(-C.FaceJitter, C.FaceJitter)
	return NpcBody.facing(feet, toward) * CFrame.Angles(0, math.rad(jitter), 0)
end

function ClubLifeSpots.danceFacing(S: S, feet: Vector3): CFrame
	return ClubLifeSpots.facingToward(S.rng, feet, S.geo.djFeet)
end

function ClubLifeSpots.loadDances(npc: State.Npc)
	npc.dances = NpcBody.loadSet(npc, C.Dances, Enum.AnimationPriority.Action, true)
end

return table.freeze(ClubLifeSpots)
