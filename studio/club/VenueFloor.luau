--!strict
-- A show venue's crowd on its floor (VenueStage's crowd): the bodies of its VenueCrowd runner, each dancing on a spot of
-- the venue's floor it holds in Claims, as ECLIPSE's event dancers do on the pit's (ClubLifeExtras), so a drift takes a
-- spot through ClubLifeSpots.freeSpot alone. Pure Luau, every Roblox call and module passed in, so the offline test
-- (studio/club/tests/venuefloor.luau) drives it. Owns no module state: a Floor is one venue's.
--
--   VenueFloor.span(count, room, total) -> number
--       -- the spots a crowd of count may drift over: count times room, whole, at most total. The list runs the dancers'
--       -- own spots first, then each one's pod in the same order (FloorSpots.spread), so a room of the spots per dancer at
--       -- the crowd's lowest count opens every pod to it
--   VenueFloor.new(o) -> Floor   -- o: Opts below
--   floor.area          -- { spots (world points), points (the floor points a drift may take: the first span of them),
--                       -- key (a spot's Claims key) }: each body's npc.area. An arrival may stand past the span while the
--                       -- crowd is still coming in; a drift keeps to the span
--   floor.free(spot)    -- no one holds spot in Claims (VenueCrowd's free)
--   floor.adapter       -- the runner's VenueCrowd.Adapter:
--       --   spawn: a body in look lookIndex (o.body), named (o.dance.named), its moves loaded once in (o.dance.entered);
--       --   walkTo, the first: its spot claimed (taken meanwhile by a drift: another free one, o.dance.freeSpot; none:
--       --   warned, and it stands on the one it was given), a walk there on the navmesh, set onto it if the walk fails, then
--       --   o.dance.arrived;
--       --   walkTo, the next (out): off the dancing at once (o.dance.left) and its spot given up, then, once any walk
--       --   under way has ended (npc.walking), a walk to point;
--       --   retire: off the dancing and its spot given up; the model destroyed once any walk under way has ended;
--       --   at: the point of the spot it holds now, for the exit nearest it
--
-- Opts:
--   spots, world, key, room -- the runner's plan points, Kit.world over one, the venue's Claims key (ClubLifeVenue's
--                           -- keys.pit) and the spots a drift may range over per dancer (the entry's Crowd.DriftRoom)
--   claims                  -- Claims
--   release                 -- (npc) -> (), ClubLifeSpots.release
--   body                    -- (lookIndex, at, onIn, prepare) -> Npc?: the stage's body, prepare called on its record
--   dance                   -- VenueDance's Dance, its crowd's hooks
--   walkTo, setOnto         -- (npc, feet) -> boolean, (npc, feet) -> (): the stage's NpcWalk at C.SpotReach, and NpcWalk.setOnto
--   setAction               -- (npc, nil) -> (), NpcBody.setAction
--   spawn, wait, waitIn     -- task.spawn, one wait of C.Tick, and (npc) -> () yielding till the body is in
--   warn                    -- the venue's warner
-- Mirror of studio/club/VenueFloor.luau in the project folder.
local VenueCrowd = require("./VenueCrowd")

local VenueFloor = {}

export type Npc = { [string]: any } -- NpcBody's record, loose as ClubLifeState's Npc is
export type Point = VenueCrowd.Point
export type Area = { spots: { Vector3 }, points: { { x: number, z: number } }, key: (number) -> string }
export type Claims = {
	claim: (key: string, owner: Npc) -> boolean,
	isFree: (key: string) -> boolean,
}
-- the parts of VenueDance's Dance the crowd's bodies call
export type Dance = {
	named: (npc: Npc, arrival: number) -> (),
	entered: (npc: Npc) -> (),
	arrived: (npc: Npc) -> (),
	left: (npc: Npc) -> (),
	freeSpot: (npc: Npc) -> number?,
}
export type Opts = {
	spots: { Point },
	world: (p: Point) -> Vector3,
	key: (spot: number) -> string,
	room: number,
	claims: Claims,
	release: (npc: Npc) -> (),
	body: (lookIndex: number, at: Point, onIn: (npc: Npc) -> (), prepare: (npc: Npc) -> ()) -> Npc?,
	dance: Dance,
	walkTo: (npc: Npc, feet: Vector3) -> boolean,
	setOnto: (npc: Npc, feet: Vector3) -> (),
	setAction: (npc: Npc, track: nil) -> (),
	spawn: (fn: () -> ()) -> (),
	wait: () -> (),
	waitIn: (npc: Npc) -> (),
	warn: (reason: string, detail: string?) -> (),
}
export type Floor = {
	area: Area,
	free: (spot: number) -> boolean,
	adapter: VenueCrowd.Adapter,
}

local REASON = table.freeze({
	NoSpot = "a dancer's spot was taken and no other is free: it stands on the one it was given",
})

function VenueFloor.span(count: number, room: number, total: number): number
	return math.min(total, math.ceil(count * room))
end

-- the spots' world points, floor points and each plan point's index
local function spotsOf(o: Opts): ({ Vector3 }, { { x: number, z: number } }, { [Point]: number })
	local feet: { Vector3 } = table.create(#o.spots)
	local flat: { { x: number, z: number } } = table.create(#o.spots)
	local index: { [Point]: number } = {}
	for i, p in o.spots do
		local at = o.world(p)
		feet[i] = at
		flat[i] = { x = at.X, z = at.Z }
		index[p] = i
	end
	return feet, flat, index
end

function VenueFloor.new(o: Opts): Floor
	local feet, flat, index = spotsOf(o)
	local points: { { x: number, z: number } } = {}
	local area: Area = { spots = feet, points = points, key = o.key }
	local dancers = 0

	-- the drift's points follow the dancers' count
	local function fit()
		local span = VenueFloor.span(dancers, o.room, #flat)
		for i = #points, span + 1, -1 do
			points[i] = nil
		end
		for i = #points + 1, span do
			points[i] = flat[i]
		end
	end

	-- npc takes its spot on arrival, the runner's when still free
	local function take(npc: Npc, point: Point): Vector3
		dancers += 1
		fit()
		local spot = index[point]
		if not o.claims.claim(o.key(spot), npc) then
			local other = o.dance.freeSpot(npc)
			if other ~= nil then
				spot = other
			else
				o.warn(REASON.NoSpot)
			end
		end
		npc.spot = spot
		return feet[spot]
	end

	local function giveUp(npc: Npc)
		if npc.spot ~= nil then
			dancers -= 1
			o.release(npc)
			fit()
		end
	end

	local function holdWhileWalking(npc: Npc)
		while npc.walking == true do
			o.wait()
		end
	end

	-- the walk to goal, set onto it if it fails (NpcWalk warned it), as ClubLifeDancer's does; true unless a newer walk
	-- or a removal took the body meanwhile
	local function walk(npc: Npc, goal: Vector3, mine: number): boolean
		local function current(): boolean
			return npc.walks == mine and npc.model.Parent ~= nil and npc.retired ~= true
		end
		if not current() then
			return false
		end
		o.setAction(npc, nil)
		npc.walking = true
		local arrived = o.walkTo(npc, goal)
		npc.walking = false
		if not current() then
			return false
		end
		if not arrived then
			o.setOnto(npc, goal)
		end
		return true
	end

	local adapter: VenueCrowd.Adapter = {
		spawn = function(lookIndex: number, at: Point): VenueCrowd.Body?
			return o.body(lookIndex, at, o.dance.entered, function(npc: Npc)
				npc.walks = 0
				npc.area = area
				o.dance.named(npc, lookIndex)
			end)
		end,
		walkTo = function(body: VenueCrowd.Body, point: Point, done: () -> ())
			local npc = body :: Npc
			npc.walks += 1
			local mine = npc.walks
			local goal: Vector3
			if mine == 1 then
				goal = take(npc, point)
			else
				o.dance.left(npc)
				giveUp(npc)
				goal = o.world(point)
			end
			o.spawn(function()
				o.waitIn(npc)
				-- a walk under way ends first: no two walks drive one body
				holdWhileWalking(npc)
				if walk(npc, goal, mine) then
					if mine == 1 then
						o.dance.arrived(npc)
					end
					done()
				end
			end)
		end,
		retire = function(body: VenueCrowd.Body)
			local npc = body :: Npc
			npc.retired = true
			o.dance.left(npc)
			giveUp(npc)
			o.spawn(function()
				-- a walk under way ends first: its body is never destroyed under it
				holdWhileWalking(npc)
				npc.model:Destroy()
			end)
		end,
		look = function(arrival: number): number
			return arrival
		end,
		at = function(body: VenueCrowd.Body): Point?
			local spot = (body :: Npc).spot
			return if spot ~= nil then o.spots[spot] else nil
		end,
	}

	return table.freeze({
		area = area,
		free = function(spot: number): boolean
			return o.claims.isFree(o.key(spot))
		end,
		adapter = adapter,
	})
end

return table.freeze(VenueFloor)
