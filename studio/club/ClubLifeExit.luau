--!strict
-- The club's dancers' way in and out by the lift front (ClubLife, brief 42 answer 50): a crowd level's dancers who
-- leave walk to the lower service lift's front (S.geo.liftFront, the B2B DJs' way in) and are removed there once no
-- player sees them (ClubLifeSight.unseen); those who come appear there unseen and walk in. State in the venue's
-- ClubLifeState, S first in every call.
--
--   ClubLifeExit.front(S) -> Vector3   -- the lift front's floor point (the B2B route's first point)
--   ClubLifeExit.appear(S, npc, back) -> boolean
--       -- npc (spawned, not yet in the world) set in at the lift front, facing into the club, once no player sees
--       -- it there; false, and the body destroyed and dropped from the books, when back() turns true first (it is
--       -- no longer wanted)
--   ClubLifeExit.leave(S, npc, back) -> boolean
--       -- npc off its seat and spot and out to the lift front on the navmesh (set onto it only when truly stuck, the
--       -- reason warned), then removed once no player sees it there: true once removed; false when back() turns true
--       -- before that (wanted again: it stands where it is, for its loop to take it back in)
--   ClubLifeExit.remove(S, npc)        -- npc out of the books (its claims, S.npcs, ClubDance's dancers, its cast slot in
--                                      -- S.castBodies) and destroyed
-- Mirror of studio/club/ClubLifeExit.luau in the project folder.
local D = require("./ClubLifeDeps")
local State = require("./ClubLifeState")
local Spots = require("./ClubLifeSpots")
local Sight = require("./ClubLifeSight")

local Kit, NpcBody, NpcWalk, Claims = D.Kit, D.NpcBody, D.NpcWalk, D.Claims
local C = Kit.ClubLife
-- the B2B route a body walks out along: its first side's (both start at the lift front)
local ROUTE_SIDE = 1

type S = State.State

local ClubLifeExit = {}

function ClubLifeExit.front(S: S): Vector3
	return S.geo.routeFeet(S.geo.route(ROUTE_SIDE)[1])
end

function ClubLifeExit.remove(S: S, npc: State.Npc)
	local bodies = if npc.castKind ~= nil then S.castBodies[npc.castKind] else nil
	if bodies ~= nil and bodies[npc.castSlot] == npc then
		bodies[npc.castSlot] = nil
	end
	Claims.releaseAll(npc)
	local k = table.find(S.npcs, npc)
	if k ~= nil then
		table.remove(S.npcs, k)
	end
	local d = table.find(S.clubDance.npcs, npc)
	if d ~= nil then
		table.remove(S.clubDance.npcs, d)
	end
	npc.model:Destroy()
end

function ClubLifeExit.appear(S: S, npc: State.Npc, back: () -> boolean): boolean
	local feet = ClubLifeExit.front(S)
	while not back() and not Sight.unseen(S, feet) do
		task.wait(C.Tick)
	end
	if back() then
		ClubLifeExit.remove(S, npc)
		return false
	end
	Spots.enter(S, npc, NpcBody.facing(feet, S.geo.pitCenter))
	return true
end

function ClubLifeExit.leave(S: S, npc: State.Npc, back: () -> boolean): boolean
	if npc.humanoid.SeatPart ~= nil then
		Spots.standUp(npc)
	end
	Spots.release(npc)
	NpcBody.setAction(npc, nil)
	local feet = ClubLifeExit.front(S)
	local ok, why = NpcWalk.walkTo(npc, feet, C.SpotReach)
	if not ok and not back() then
		warn(
			"ClubLifeExit: "
				.. tostring(npc.name)
				.. " stuck on the way out ("
				.. tostring(why)
				.. "); set onto the lift front"
		)
		NpcWalk.setOnto(npc, feet)
	end
	while not back() and npc.model.Parent ~= nil and not Sight.unseen(S, feet) do
		task.wait(C.Tick)
	end
	if back() and npc.model.Parent ~= nil then
		return false
	end
	ClubLifeExit.remove(S, npc)
	return true
end

return table.freeze(ClubLifeExit)
