--!strict
-- The club's dancers' way in and out by the lift front (ClubLife, brief 42 answer 50): a crowd level's dancers who
-- leave walk to the lower service lift's front (S.geo.liftFront, the B2B DJs' way in) and are removed there once no
-- player sees them (ClubLifeSight.unseen); those who come appear there unseen and walk in. Each one stands on a point of
-- the front's row (ClubLifeFrontRow: Kit.ClubLife.LiftFront's Points along the lift's door line, Step apart, centred on
-- the front) that no other body stands within the path agent's radius of, so no two stack on one spot. The way lies through
-- the venue's swing door, held for each walk through it (ClubLifeDoors.pass): a body is outside (npc.outside) from when it
-- appears or sets off out until a walk has it back in. State in the venue's ClubLifeState, S first in every call.
--
--   ClubLifeExit.front(S) -> Vector3   -- the lift front's floor point (the B2B route's first point)
--   ClubLifeExit.row(S) -> { Vector3 } -- the front's row of floor points, the front's nearest first
--   ClubLifeExit.appear(S, npc, back) -> boolean
--       -- npc (spawned, not yet in the world) set in on a clear row point, facing into the club, once no player sees
--       -- it there; false, and the body destroyed and dropped from the books, when back() turns true first (it is
--       -- no longer wanted)
--   ClubLifeExit.through(S, npc, walk) -> boolean
--       -- walk() (a walk to a place in the club, true once npc stands there), for an npc outside inside one door pass, and
--       -- then no longer outside when true; for one already in, walk() alone, so the door stays shut for walks in the club
--   ClubLifeExit.walkOut(S, npc, back) -> Vector3
--       -- npc (standing, off its spot) out on the navmesh, the door held, to a row point clear as it sets off (with none
--       -- clear, the point its place in S.npcs picks, so leavers still spread), set onto a clear one only when truly stuck
--       -- and back() is still false (the reason warned): the row point it ends on
--   ClubLifeExit.leave(S, npc, back) -> boolean
--       -- npc off its seat and spot and out by walkOut, then removed once no player sees it there: true once removed;
--       -- false when back() turns true before that (wanted again: it stands where it is, for its loop to take it back
--       -- in)
--   ClubLifeExit.remove(S, npc)        -- npc out of the books (its claims, S.npcs, ClubDance's dancers, its cast slot in
--                                      -- S.castBodies) and destroyed
-- Mirror of studio/club/ClubLifeExit.luau in the project folder.
local D = require("./ClubLifeDeps")
local State = require("./ClubLifeState")
local Spots = require("./ClubLifeSpots")
local Sight = require("./ClubLifeSight")
local FrontRow = require("./ClubLifeFrontRow")
local Doors = require("./ClubLifeDoors")

local Kit, NpcBody, NpcWalk, Claims = D.Kit, D.NpcBody, D.NpcWalk, D.Claims
local C = Kit.ClubLife
-- the B2B route a body walks out along: its first side's (both start at the lift front)
local ROUTE_SIDE = 1

type S = State.State

local ClubLifeExit = {}

function ClubLifeExit.front(S: S): Vector3
	return S.geo.routeFeet(S.geo.route(ROUTE_SIDE)[1])
end

-- the world direction along the lower service lift's door line (S.geo.liftDoor, the rect liftFront stands off)
local function doorLine(S: S): Vector3
	local along = FrontRow.axis(S.geo.liftDoor)
	return S.geo.worldDir(along)
end

function ClubLifeExit.row(S: S): { Vector3 }
	local front, along = ClubLifeExit.front(S), doorLine(S)
	local out: { Vector3 } = {}
	for _, d in FrontRow.offsets(C.LiftFront.Points, C.LiftFront.Step) do
		table.insert(out, front + along * d)
	end
	return out
end

-- whether no body but self's (the crowd's and the house's NPCs: S.cfg.FloorExclude) stands within the path agent's
-- radius of a body's middle at feet
local function isClear(S: S, feet: Vector3, self: Model): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = S.cfg.FloorExclude
	local middle = feet + Vector3.new(0, C.AgentHeight / 2, 0)
	for _, part in workspace:GetPartBoundsInRadius(middle, C.AgentRadius, params) do
		if not part:IsDescendantOf(self) then
			return false
		end
	end
	return true
end

-- the first row point clear of other bodies (and, when isUnseen, that no player sees); nil when there is none
local function openPoint(S: S, self: Model, isUnseen: boolean): Vector3?
	for _, feet in ClubLifeExit.row(S) do
		if isClear(S, feet, self) and (not isUnseen or Sight.unseen(S, feet)) then
			return feet
		end
	end
	return nil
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
	while not back() do
		local feet = openPoint(S, npc.model, true)
		if feet ~= nil then
			Spots.enter(S, npc, NpcBody.facing(feet, S.geo.pitCenter))
			npc.outside = true
			return true
		end
		task.wait(C.Tick)
	end
	-- An unseen extra can be retired by its owner while this wait sleeps.
	if table.find(S.npcs, npc) ~= nil then
		ClubLifeExit.remove(S, npc)
	end
	return false
end

-- where a leaver heads: a row point clear as it sets off; with none clear, the one its place in S.npcs picks
local function leaveGoal(S: S, npc: State.Npc): Vector3
	local open = openPoint(S, npc.model, false)
	if open ~= nil then
		return open
	end
	local row = ClubLifeExit.row(S)
	local k = table.find(S.npcs, npc)
	return row[((if k ~= nil then k else 1) - 1) % #row + 1]
end

function ClubLifeExit.through(S: S, npc: State.Npc, walk: () -> boolean): boolean
	if npc.outside ~= true then
		return walk()
	end
	local arrived = false
	Doors.pass(S, function()
		arrived = walk()
	end)
	if arrived then
		npc.outside = nil
	end
	return arrived
end

function ClubLifeExit.walkOut(S: S, npc: State.Npc, back: () -> boolean): Vector3
	npc.outside = true
	local feet = ClubLifeExit.front(S)
	Doors.pass(S, function()
		feet = leaveGoal(S, npc)
		local ok, why = NpcWalk.walkTo(npc, feet, C.SpotReach)
		if not ok and not back() then
			local open = openPoint(S, npc.model, false)
			if open ~= nil then
				feet = open
			end
			warn(
				"ClubLifeExit: "
					.. tostring(npc.name)
					.. " stuck on the way out ("
					.. tostring(why)
					.. "); set onto the lift front"
			)
			NpcWalk.setOnto(npc, feet)
		end
	end)
	return feet
end

function ClubLifeExit.leave(S: S, npc: State.Npc, back: () -> boolean): boolean
	if npc.humanoid.SeatPart ~= nil then
		Spots.standUp(npc)
	end
	Spots.release(npc)
	NpcBody.setAction(npc, nil)
	local feet = ClubLifeExit.walkOut(S, npc, back)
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
