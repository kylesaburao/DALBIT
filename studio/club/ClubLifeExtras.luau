--!strict
-- ECLIPSE's crowd level extras (brief 42 answer 50): the bodies of the VenueCrowd runner that holds the event dancers
-- at Night and Full (ClubLifeLevel's), on the pit's spots beside the fixed cast. Each appears unseen at the lift front
-- (ClubLifeExit.appear), walks to the spot the runner gave it (claimed in Claims under the venue's pit key, so the
-- fixed cast and the house's guests never take it; set onto it, the reason warned, when the walk fails, so it never
-- dances at the lift front), and dances there stint after stint, drifting like the cast
-- (ClubLifeDancer.extraLoop); sent out, it stops dancing, walks to a clear point of the lift front's row
-- (ClubLifeExit.walkOut) and is removed once no player sees it. Before its spot an arrival makes the stops the front roles'
-- jobs ask of it (ClubFront.arrive: the coat counter, the podium, the bar), and the way out is told to ClubFront.leaving;
-- with the slots empty it does neither. State in the venue's ClubLifeState, S first; each body's own record lives in the
-- adapter's closure.
--
--   ClubLifeExtras.points(S) -> { Point }
--       -- the pit's spots as the runner's points (world x and z as plan x and y, world y as the height), in the pit
--       -- area's order, so spot i is S.geo.pitArea's spot i
--   ClubLifeExtras.point(v) -> Point, ClubLifeExtras.world(p) -> Vector3 -- the same mapping for one point and back
--   ClubLifeExtras.free(S) -> (spot) -> boolean   -- the pit spot no one holds in Claims (VenueCrowd's free)
--   ClubLifeExtras.visitor(S, looks) -> (make) -> boolean
--       -- ClubFront.visit's body: a guest in the next of looks comes in by the lift front only to make the stops make(npc) gives
--       -- and leave; false when its body could not be built. It holds no dancing spot
--   ClubLifeExtras.adapter(S, looks, points) -> VenueCrowd.Adapter
--       -- the runner's bodies in looks (the venue's Crowd.Looks list, worn in turn by arrival), on points
-- Mirror of studio/club/ClubLifeExtras.luau in the project folder.
local D = require("./ClubLifeDeps")
local State = require("./ClubLifeState")
local Spots = require("./ClubLifeSpots")
local Dancer = require("./ClubLifeDancer")
local Exit = require("./ClubLifeExit")
local Sight = require("./ClubLifeSight")
local ClubFront = require("./ClubFront")
local VenueCrowd = require("./VenueCrowd")
local VenueLooks = require("./VenueLooks")

local Kit, NpcWalk, Claims = D.Kit, D.NpcWalk, D.Claims
local C = Kit.ClubLife

type S = State.State
type Point = VenueCrowd.Point
-- one body: its NPC, the walks asked of it (the latest owns it), whether it is in the world, busy (walking in or
-- dancing) and retired
type Body = { npc: State.Npc, walks: number, entered: boolean, busy: boolean, retired: boolean }

local ClubLifeExtras = {}

function ClubLifeExtras.point(v: Vector3): Point
	return table.freeze({ x = v.X, y = v.Z, z = v.Y })
end

function ClubLifeExtras.world(p: Point): Vector3
	return Vector3.new(p.x, p.z, p.y)
end

function ClubLifeExtras.points(S: S): { Point }
	local out: { Point } = {}
	for _, v in S.geo.pitArea.spots do
		table.insert(out, ClubLifeExtras.point(v))
	end
	return table.freeze(out)
end

function ClubLifeExtras.free(S: S): (spot: number) -> boolean
	return function(spot: number): boolean
		return Claims.isFree(S.geo.pitArea.key(spot))
	end
end

-- waits a Tick at a time while wait() holds
local function hold(wait: () -> boolean)
	while wait() do
		task.wait(C.Tick)
	end
end

-- the body in: unseen at the lift front; removed at once when it was retired before it could come
local function enter(S: S, b: Body)
	local came = Exit.appear(S, b.npc, function(): boolean
		return b.retired
	end)
	if came and b.retired then
		Exit.remove(S, b.npc)
		return
	end
	b.entered = came
end

-- the stops the front roles' jobs ask of an arrival (ClubFront.arrive: the coat counter, the podium, the bar), each walked to
-- and held until its wait ends, which it does by itself within a bound; nothing asked, nothing changes. Gives up the moment
-- the body is retired or walked elsewhere
local function walkStops(S: S, b: Body, mine: number, stops: { ClubFront.Stop }): boolean
	local npc = b.npc
	local function over(): boolean
		return b.walks ~= mine or b.retired or npc.model.Parent == nil
	end
	-- the stops are legs before the spot: the door line the walk to the spot holds is the arrival's own, kept as it was
	local outside = npc.outside
	for _, stop in stops do
		if not over() then
			Exit.through(S, npc, function(): boolean
				return (NpcWalk.walkTo(npc, stop.at, C.SpotReach))
			end)
			hold(function(): boolean
				local waiting, holds = pcall(stop.wait)
				return not over() and waiting and holds
			end)
		end
		local finished, why: unknown = pcall(stop.finish)
		if not finished then
			warn("ClubLifeExtras: a ClubFront stop's finish failed for " .. tostring(npc.name) .. ": " .. tostring(why))
		end
	end
	npc.outside = outside
	return not over()
end

-- the stops the arrival's front roles ask for (ClubFront.arrive), walked
local function frontStops(S: S, b: Body, mine: number): boolean
	local arrive = ClubFront.arrive
	if arrive == nil then
		return true
	end
	local npc = b.npc
	local ok, stops = pcall(arrive, npc)
	if not ok then
		warn(
			"ClubLifeExtras: ClubFront.arrive failed, so "
				.. tostring(npc.name)
				.. " makes no stop: "
				.. tostring(stops)
		)
		return true
	end
	return walkStops(S, b, mine, stops)
end

-- the arrival: to its spot (claimed when still free; set onto it only when truly stuck, the reason warned), then
-- dancing until it is sent out
local function arrive(S: S, b: Body, mine: number, done: () -> ())
	local npc = b.npc
	b.busy = true
	if not frontStops(S, b, mine) then
		Spots.release(npc)
		b.busy = false
		return
	end
	local function current(): boolean
		return b.walks == mine and not b.retired and npc.model.Parent ~= nil
	end
	local function ownsSpot(): boolean
		return npc.spot ~= nil and Claims.owner(npc.area.key(npc.spot)) == npc
	end
	local at: Vector3
	local ok: boolean, why: string? = false, nil
	while current() do
		if not ownsSpot() then
			npc.spot = Spots.freeSpot(S, npc)
		end
		if npc.spot == nil then
			task.wait(C.Tick)
			continue
		end
		at = npc.area.spots[npc.spot]
		local function keep(): boolean
			return current() and ownsSpot()
		end
		Exit.through(S, npc, function(): boolean
			if not keep() then
				return false
			end
			ok, why = NpcWalk.walkTo(npc, at, C.SpotReach, nil, nil, keep)
			return ok
		end)
		if keep() then
			break
		end
	end
	if not current() or not ownsSpot() then
		Spots.release(npc)
		b.busy = false
		return
	end
	if not ok then
		warn(
			"ClubLifeExtras: "
				.. tostring(npc.name)
				.. " stuck on the way to its spot ("
				.. tostring(why)
				.. "); set onto its spot"
		)
		NpcWalk.setOnto(npc, at)
		npc.outside = nil
	end
	done()
	Spots.loadDances(npc)
	Dancer.extraLoop(S, npc)
	b.busy = false
end

-- the way out: the dance ended, then to a clear point of the lift front's row (ClubLifeExit.walkOut: set onto one only
-- when truly stuck, the reason warned), where it waits for the runner to retire it
local function depart(S: S, b: Body, mine: number, done: () -> ())
	local npc = b.npc
	npc.leaving = true
	local leaving = ClubFront.leaving
	if leaving ~= nil then
		pcall(leaving, npc)
	end
	hold(function(): boolean
		return b.busy and npc.model.Parent ~= nil
	end)
	Spots.release(npc)
	b.busy = true
	Exit.walkOut(S, npc, function(): boolean
		return b.walks ~= mine or b.retired or npc.model.Parent == nil
	end)
	b.busy = false
	if b.walks == mine and not b.retired then
		done()
	end
end

-- removed out of sight where it stands, once its walks are over
local function retire(S: S, b: Body)
	local npc = b.npc
	npc.leaving = true
	hold(function(): boolean
		return b.busy and npc.model.Parent ~= nil
	end)
	hold(function(): boolean
		return npc.model.Parent ~= nil and not Sight.unseen(S, npc.root.Position)
	end)
	Exit.remove(S, npc)
end

-- a visitor's whole stay: in at the lift front, the stops make gives, then out by the lift front and removed there once no
-- player sees it
local function visitStay(S: S, b: Body, make: (npc: any) -> { ClubFront.Stop })
	enter(S, b)
	if not b.entered then
		return
	end
	local npc = b.npc
	b.busy = true
	local ok, stops = pcall(make, npc)
	if ok then
		walkStops(S, b, 0, stops)
	else
		warn("ClubLifeExtras: a visitor's stops failed for " .. tostring(npc.name) .. ": " .. tostring(stops))
	end
	if npc.model.Parent ~= nil then
		local leaving = ClubFront.leaving
		if leaving ~= nil then
			pcall(leaving, npc)
		end
		Exit.walkOut(S, npc, function(): boolean
			return npc.model.Parent == nil
		end)
	end
	b.busy = false
	retire(S, b)
end

-- the visitor's way in (ClubFront.visit): a guest in the next of looks, brought in only to make make's stops and leave; false,
-- the reason warned by the spawn, when its body could not be built
function ClubLifeExtras.visitor(S: S, looks: { VenueLooks.Look }): (make: (npc: any) -> { ClubFront.Stop }) -> boolean
	local count = 0
	return function(make: (npc: any) -> { ClubFront.Stop }): boolean
		count += 1
		local npc = Spots.spawnNpc(S, looks[(count - 1) % #looks + 1])
		if npc == nil then
			return false
		end
		npc.area = S.geo.pitArea
		local b: Body = { npc = npc, walks = 0, entered = false, busy = false, retired = false }
		task.spawn(visitStay, S, b, make)
		return true
	end
end

function ClubLifeExtras.adapter(S: S, looks: { VenueLooks.Look }, points: { Point }): VenueCrowd.Adapter
	local spotOf: { [Point]: number } = {}
	for i, p in points do
		spotOf[p] = i
	end
	return {
		spawn = function(lookIndex: number, _at: Point): VenueCrowd.Body?
			local npc = Spots.spawnNpc(S, looks[(lookIndex - 1) % #looks + 1])
			if npc == nil then
				return nil
			end
			npc.area = S.geo.pitArea
			local b: Body = { npc = npc, walks = 0, entered = false, busy = false, retired = false }
			return b
		end,
		unseen = function(body: VenueCrowd.Body): boolean
			return not (body :: Body).entered
		end,
		walkTo = function(body: VenueCrowd.Body, point: Point, done: () -> ())
			local b = body :: Body
			b.walks += 1
			local mine = b.walks
			if mine == 1 then
				local spot = spotOf[point]
				if spot ~= nil and Claims.claim(S.geo.pitArea.key(spot), b.npc) then
					b.npc.spot = spot
				end
				task.spawn(function()
					enter(S, b)
					if b.entered and not b.retired and b.walks == mine then
						arrive(S, b, mine, done)
					end
				end)
			else
				task.spawn(depart, S, b, mine, done)
			end
		end,
		retire = function(body: VenueCrowd.Body)
			local b = body :: Body
			if b.retired then
				return
			end
			b.retired = true
			if b.entered then
				task.spawn(retire, S, b)
			else
				Exit.remove(S, b.npc)
			end
		end,
		look = function(arrival: number): number
			return arrival
		end,
	}
end

return table.freeze(ClubLifeExtras)
