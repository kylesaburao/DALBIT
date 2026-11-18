--!strict
-- The lifts' geometry and rules on plain numbers (phase 5o, brief 22 B1; docs/detail-notes/5o/lifts.md): the doors, the
-- shafts and cars behind them, the spots in front of a door and inside a cab, who is aboard and who holds the doors,
-- the void net's tests, the ride times, the banks and the hall call ways. Pure Luau: no Roblox API, values passed in
-- (plan: Kit.Plan's numbers; cfg: Kit.Lifts' values by those names), so the offline tests drive it
-- (studio/lifts/tests/lifts.luau, service.luau, run.luau). Lifts (ServerScriptService.DalbitLifts.Lifts) re-exports
-- every function under the same name (Lifts.at, Lifts.doors, ...), which is the API the house's NPCs and ServiceLift
-- call; its header has the contract. A cab's spots (cab, board) stand deep enough that each one's straight way to the
-- doorway's middle keeps the path agent's radius (Kit.Npc.AgentRadius, passed in) clear of both jambs.
--   LiftGeometry.Axis.<a>   -- a door's axis: X ("x", its wall's normal along plan x) or Y ("y")
--   LiftGeometry.Face.<f>   -- the core's outer faces (Core.floor's names; Kit.Lifts.Service.Landings' face)
-- Moonlight's doors and shafts (doors, shaft) are one wall's doors (wallDoors) and a shaft between a landing wall and a
-- back face (shaftAt), which the tower banks (LiftTowers) build from their own data; FloorRec and Served are a bank's
-- floors and look as its build and runtime read them.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftGeometry. Mirror of studio/lifts/LiftGeometry.luau in the
-- project folder.
local Dispatch = require("./Dispatch")

local LiftGeometry = {}

local Axis = table.freeze({ X = "x", Y = "y" })
local Face = table.freeze({ West = "west", South = "south", East = "east", North = "north" })
LiftGeometry.Axis = Axis
LiftGeometry.Face = Face
-- the door states doorBlocks reads (Dispatch's)
local Door = Dispatch.Door

-- a plan point { x, y } and a plan rect { x0, y0, x1, y1 }
export type Point = { number }
export type Rect = { number }

-- A lift door, landing and car: axis (Axis.X: its wall's normal runs along plan x, the door along y; Axis.Y: the normal
-- along y, the door along x), face (the landing wall's hall face, along the normal), inward (+1 or -1 along the normal,
-- into the hall), a0, a1 (its span along the wall), mid. The passenger doors also carry index and x (their wall's
-- middle); the service lift's core (its core face's name).
export type Door = {
	axis: string,
	face: number,
	inward: number,
	a0: number,
	a1: number,
	mid: number,
	index: number?,
	x: number?,
	core: string?,
}
-- every car's footprint: outer (its outer faces) and inner (its cab, the walls' inner faces), plan rects
export type Cab = { outer: Rect, inner: Rect }
-- a passenger car's (shaft's)
export type Shaft = {
	outer: Rect,
	inner: Rect,
	out: number,
	front: number,
	frontIn: number,
	back: number,
	backIn: number,
	y0: number,
	y1: number,
	yIn0: number,
	yIn1: number,
	leaves: { { number } },
}
-- the service car's (serviceShaft's): fronts, its door faces' names -> true
export type ServiceShaft = { outer: Rect, inner: Rect, fronts: { [string]: boolean } }
-- how a moving bank's car rides (Kit.Lifts.Kind.Moving's: Kit.Lifts.Park's Kind, Ride and Soft): its kind, the
-- seconds of every ride between two of its stops and of the glide's soft start and stop
export type Motion = { kind: string, ride: number, soft: number }
-- a bank Lifts.start runs (banks'); motion nil for the house's stationary ride (Kit.Lifts.Kind.Teleport)
export type BankSpec = {
	name: string,
	cars: { string },
	doors: { number },
	floors: { string },
	tickets: boolean,
	home: string,
	service: boolean,
	motion: Motion?,
}

-- a floor a bank serves, as its build and runtime read it (Kit.Lifts.Floors' entries, or a tower bank's: LiftTowers):
-- its level z, its counter number n, its Korean and English names, the figure its displays show (label; the key where
-- there is none) and whether its doors have architraves (framed)
export type FloorRec = { z: number, n: number, ko: string, en: string, label: string?, framed: boolean? }
-- A bank's floors and look for its build and runtime: floors (key -> FloorRec, every floor it may serve), numbers (car
-- name -> its number: every car its displays and call LEDs size their number for), doorH (its doors' height), carH (its
-- cabs' height, floor to ceiling) and home (where its cars stand at server start)
export type Served = {
	floors: { [string]: FloorRec },
	numbers: { [string]: string },
	doorH: number,
	carH: number,
	home: string,
}

-- Kit.Plan's numbers read here
export type Plan = {
	LOBBY: Rect,
	LOBBY_WALL: number,
	LIFT_SIZE: number,
	LIFT_DOOR: number,
	LIFT_PITCH: number,
	LIFTS_PER_BANK: number,
	CORE: Rect,
	CORE_WALL: number,
	SVC_LIFT: Rect,
}
-- Kit.Lifts' values each function reads, by those names
export type FrontCfg = { FrontStep: number, SpotGap: number, SpotRow: number }
export type CarCfg = { CarGap: number, CarWall: number, CarFront: number }
export type SpotCfg = { Step: number, SpotGap: number, SpotRow: number }
export type BoardCfg = { Step: number, SpotGap: number, SpotRow: number, BoardPitch: number }
export type HoldCfg = { DoorHoldMax: number, Dwell: number }
export type RideCfg = { Floors: { [string]: { n: number } }, NearFloors: number, RideNear: number, RideFar: number }
export type ServiceSpec = {
	Floors: { string },
	Landings: { [string]: { face: string } },
	Doors: { [string]: { number } },
	Bank: string,
	CarName: string,
}
export type ServiceCfg = { Service: ServiceSpec }
export type ServiceShaftCfg = { CarGap: number, CarWall: number, CarFront: number, Service: ServiceSpec }
export type BankCfg = { Banks: { string }, CarName: string, MAIN: string, Service: ServiceSpec }

-- A lift door, landing and car: { axis ("x": its wall's normal runs along plan x, the door along y; "y": the normal
-- along y, the door along x), face (the landing wall's hall face, along the normal), inward (+1 or -1 along the normal,
-- into the hall), a0, a1 (its span along the wall), mid }. The passenger doors also carry index and x (their wall's
-- middle). LiftGeometry.at turns a door's (u, v) (u along its normal, v along the wall) into a plan point.
function LiftGeometry.at(door: Door, u: number, v: number): Point
	if door.axis == Axis.Y then
		return { v, u }
	end
	return { u, v }
end

-- A wall of lift doors (wallDoors): axis (Axis.X: the wall's normal along plan x; the only axis built so far), face
-- (the wall's hall face along the normal), inward (+1 or -1 along the normal, into the hall), wall (the wall's
-- thickness), a0 (the first shaft's low edge along the wall), pitch (shaft to shaft along it), size (a shaft's width
-- along it), door (a door's width) and count (its doors)
export type WallSpec = {
	axis: string,
	face: number,
	inward: number,
	wall: number,
	a0: number,
	pitch: number,
	size: number,
	door: number,
	count: number,
}

-- the doors of wall w (WallSpec), lowest along the wall first, each centred in its shaft's width; into out (indexed on
-- from #out + 1)
function LiftGeometry.wallDoors(w: WallSpec, out: { Door }?): { Door }
	local list: { Door } = if out ~= nil then out else {}
	local jamb = (w.size - w.door) / 2
	for i = 0, w.count - 1 do
		local a0 = w.a0 + i * w.pitch + jamb
		table.insert(list, {
			index = #list + 1,
			axis = w.axis,
			x = w.face - w.inward * w.wall / 2,
			face = w.face,
			inward = w.inward,
			a0 = a0,
			a1 = a0 + w.door,
			mid = a0 + w.door / 2,
		})
	end
	return list
end

-- the six lift doors (the passenger banks'), each across plan x: the lobby's west wall's, then its east wall's
function LiftGeometry.doors(plan: Plan): { Door }
	local out: { Door } = {}
	for _, wall in { { face = plan.LOBBY[1], inward = 1 }, { face = plan.LOBBY[3], inward = -1 } } do
		LiftGeometry.wallDoors({
			axis = Axis.X,
			face = wall.face,
			inward = wall.inward,
			wall = plan.LOBBY_WALL,
			a0 = plan.LOBBY[2],
			pitch = plan.LIFT_PITCH,
			size = plan.LIFT_SIZE,
			door = plan.LIFT_DOOR,
			count = plan.LIFTS_PER_BANK,
		}, out)
	end
	return out
end

-- a door index: a random shut one (openUntil[i] <= now), else the one shutting soonest (phase 6a's door choice)
function LiftGeometry.pick(openUntil: { number }, now: number, rng: Random): number
	local shut, soonest, soonestAt = {}, 1, math.huge
	for i, t in openUntil do
		if t <= now then
			table.insert(shut, i)
		elseif t < soonestAt then
			soonest, soonestAt = i, t
		end
	end
	if #shut > 0 then
		return shut[rng:NextInteger(1, #shut)]
	end
	return soonest
end

-- n plan points in front of door in its hall (cfg: FrontStep, SpotGap, SpotRow): rows across the door (along its
-- wall), the first FrontStep from the landing wall's face, each next row SpotGap further into the hall
function LiftGeometry.front(door: Door, n: number, cfg: FrontCfg): { Point }
	local out = {}
	for i = 1, n do
		local row = (i - 1) // cfg.SpotRow
		local inRow = math.min(cfg.SpotRow, n - row * cfg.SpotRow)
		local col = (i - 1) % cfg.SpotRow
		local u = door.face + door.inward * (cfg.FrontStep + row * cfg.SpotGap)
		-- across, inward turned a quarter: the west bank's first spot is its southmost, the east bank's its northmost
		local v = door.mid + door.inward * (col - (inRow - 1) / 2) * cfg.SpotGap
		table.insert(out, LiftGeometry.at(door, u, v))
	end
	return out
end

-- the plan direction out of door's landing into its hall: { x, y }
function LiftGeometry.outward(door: Door): Point
	return LiftGeometry.at(door, door.inward, 0)
end

-- The straight way through door between the cab of car s (any car's: its inner rect) and the landing's front row
-- (cfg: FrontStep), out of the car: the doorway's middle on the cab's door line (its door wall's inner face, where
-- every cab spot's straight way meets it clear of the jambs: firstRow), then the front row's middle (front's first
-- row, FrontStep from the landing's face). The two lie on the door's normal, so the way between them clears each jamb
-- by half the opening.
function LiftGeometry.through(door: Door, s: Cab, cfg: FrontCfg): { Point }
	local _, frontIn = LiftGeometry.depth(door, s)
	return {
		LiftGeometry.at(door, frontIn, door.mid),
		LiftGeometry.at(door, door.face + door.inward * cfg.FrontStep, door.mid),
	}
end

-- The car behind door, in plan x and y (cfg: CarGap, CarWall, CarFront). Its shaft runs from the lobby wall's back face
-- to the core wall's inner face, LIFT_SIZE wide about the door's middle; the car fills it less CarGap front and back.
--   out            the plan x direction from the lobby into the car (-door.inward)
--   front, back    the car's outer faces (x); frontIn: the front wall's inner face, the door line; backIn: the back
--                  wall's inner face
--   y0, y1         the car's sides (y), yIn0 and yIn1 the side walls' inner faces
--   leaves         the spans of the car's two door leaves along y, { {a0, mid}, {mid, a1} }: meeting at the door's
--                  middle, so the shut doors leave no sightline out of the cab (LiftBuild stops the first leaf
--                  Kit.LiftGeometry.Seam's w short of it and fills the gap with the seam strip); each as wide as the jamb
--                  beside it (open, it parks in that jamb, COPLANAR_SET past it: LiftBuild.slide)
--   outer, inner   the car's plan rect {x0, y0, x1, y1} (its outer faces) and its cab's (the walls' inner faces), as
--                  every car's (LiftGeometry.serviceShaft): what LiftGeometry.inShaft, LiftGeometry.aboard and LiftGeometry.depth read
function LiftGeometry.shaft(plan: Plan, door: Door, cfg: CarCfg): Shaft
	local out = -door.inward
	local core = if out < 0 then plan.CORE[1] + plan.CORE_WALL else plan.CORE[3] - plan.CORE_WALL
	return LiftGeometry.shaftAt(door, plan.LOBBY_WALL, core, plan.LIFT_SIZE, cfg)
end

-- The car behind door (as LiftGeometry.shaft's) in a shaft from the landing wall's back face (wall thick) to back (the
-- shaft's back face along the door's normal), size wide about the door's middle
function LiftGeometry.shaftAt(door: Door, wall: number, back: number, size: number, cfg: CarCfg): Shaft
	local out = -door.inward
	local front = door.face + out * (wall + cfg.CarGap)
	local carBack = back - out * cfg.CarGap
	local y0, y1 = door.mid - size / 2, door.mid + size / 2
	local frontIn, backIn = front + out * cfg.CarFront, carBack - out * cfg.CarWall
	return {
		outer = { math.min(front, carBack), y0, math.max(front, carBack), y1 },
		inner = { math.min(frontIn, backIn), y0 + cfg.CarWall, math.max(frontIn, backIn), y1 - cfg.CarWall },
		out = out,
		front = front,
		frontIn = front + out * cfg.CarFront,
		back = carBack,
		backIn = carBack - out * cfg.CarWall,
		y0 = y0,
		y1 = y1,
		yIn0 = y0 + cfg.CarWall,
		yIn1 = y1 - cfg.CarWall,
		leaves = { { door.a0, door.mid }, { door.mid, door.a1 } },
	}
end

-- The cab of the car s (LiftGeometry.shaft's or LiftGeometry.serviceShaft's: its inner rect) seen through door, one of its landing
-- doors, along the door's normal (u, as LiftGeometry.at's): out (+1 or -1, from the landing into the car: -door.inward),
-- frontIn (the door wall's inner face, the door line) and backIn (the opposite wall's inner face)
function LiftGeometry.depth(door: Door, s: Cab): (number, number, number)
	-- the inner rect's low and high edges along the normal: {x0, y0, x1, y1}
	local edge = if door.axis == Axis.Y then 2 else 1
	local lo, hi = s.inner[edge], s.inner[edge + 2]
	if door.inward > 0 then
		return -1, hi, lo
	end
	return 1, lo, hi
end

-- Studs in from the cab's door line (its door wall's inner face) where the first row of up to SpotRow spots, SpotGap
-- apart about the door's middle, stands (cfg: Step, SpotGap, SpotRow; radius: the path agent's, Kit.Npc.AgentRadius):
-- Step at least, and deep enough that the straight way from the row's outermost spot to the doorway's middle on that
-- line keeps radius clear of both jambs. A spot d in and o across passes a jamb (h, half the opening, off the middle)
-- d * h / sqrt(d^2 + o^2) away, so d >= radius * o / sqrt(h^2 - radius^2). The opening must be wider than the agent.
-- This is the spots' geometry, not a model of a walk: a guest still walks by its path from wherever it stands.
local function firstRow(door: Door, cfg: SpotCfg, radius: number): number
	local h = (door.a1 - door.a0) / 2
	assert(h > radius, "LiftGeometry.cab: the door's opening is no wider than the path agent")
	local o = (cfg.SpotRow - 1) / 2 * cfg.SpotGap
	return math.max(cfg.Step, radius * o / math.sqrt(h * h - radius * radius))
end

-- Up to n plan points inside the car s behind door (cfg: Step, SpotGap, SpotRow; radius: the path agent's): rows
-- across the car (along the door's wall), the first firstRow in from the door line (so every spot's straight
-- way to the doorway's middle clears the jambs by radius), each next row SpotGap further in, as many rows as stand Step
-- clear of the back wall; across, SpotGap apart about the door's middle.
function LiftGeometry.cab(door: Door, s: Cab, n: number, cfg: SpotCfg, radius: number): { Point }
	local out, frontIn, backIn = LiftGeometry.depth(door, s)
	local depth = math.abs(backIn - frontIn)
	local first = firstRow(door, cfg, radius)
	local rows = math.max(1, (depth - first - cfg.Step) // cfg.SpotGap + 1)
	n = math.min(n, rows * cfg.SpotRow)
	local list = {}
	for i = 1, n do
		local row = (i - 1) // cfg.SpotRow
		local inRow = math.min(cfg.SpotRow, n - row * cfg.SpotRow)
		local col = (i - 1) % cfg.SpotRow
		local u = frontIn + out * (first + row * cfg.SpotGap)
		local v = door.mid + out * (col - (inRow - 1) / 2) * cfg.SpotGap
		table.insert(list, LiftGeometry.at(door, u, v))
	end
	return list
end

-- Up to n boarding spots (plan points) inside the car s behind door, each SpotGap clear of every body already there
-- (taken: plan points, the cab's riders and other parties' spots) and of the spots chosen before it, as the party's
-- own spots stand apart (cfg: Step, SpotGap, SpotRow, BoardPitch; radius: the path agent's). The party's own spots
-- (LiftGeometry.cab, in order) are kept where they are clear; each that is not gives way to the nearest clear point of
-- the cab's floor grid (BoardPitch apart, from the first spot row, firstRow, to Step short of the back wall,
-- and across between the outermost spots), so a moved spot clears the jambs as the party's own do; with no clear point
-- left a spot is dropped, so there are fewer than n.
function LiftGeometry.board(door: Door, s: Cab, n: number, taken: { Point }, cfg: BoardCfg, radius: number): { Point }
	local own = LiftGeometry.cab(door, s, n, cfg, radius)
	local chosen: { Point } = {}
	-- floating-point slack only: points exactly SpotGap apart (the party's own spots) count as clear
	local least = cfg.SpotGap - 1e-6
	local function clear(p: Point): boolean
		for _, list in { taken, chosen } do
			for _, q in list do
				if math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2) < least then
					return false
				end
			end
		end
		return true
	end
	local given: { [number]: Point } = {}
	for i, p in own do
		if clear(p) then
			given[i] = p
			table.insert(chosen, p)
		end
	end
	local out, frontIn, backIn = LiftGeometry.depth(door, s)
	local depth = math.abs(backIn - frontIn)
	local half = (cfg.SpotRow - 1) / 2 * cfg.SpotGap
	local first = firstRow(door, cfg, radius)
	local grid: { Point } = {}
	for row = 0, math.max(0, (depth - first - cfg.Step) // cfg.BoardPitch) do
		local u = frontIn + out * (first + row * cfg.BoardPitch)
		for col = 0, 2 * half // cfg.BoardPitch do
			table.insert(grid, LiftGeometry.at(door, u, door.mid - half + col * cfg.BoardPitch))
		end
	end
	for i, p in own do
		if given[i] == nil then
			local best: Point?, bestD = nil, math.huge
			for _, g in grid do
				local d = math.sqrt((g[1] - p[1]) ^ 2 + (g[2] - p[2]) ^ 2)
				if d < bestD and clear(g) then
					best, bestD = g, d
				end
			end
			if best ~= nil then
				given[i] = best
				table.insert(chosen, best)
			end
		end
	end
	local list = {}
	for i = 1, #own do
		local p = given[i]
		if p ~= nil then
			table.insert(list, p)
		end
	end
	return list
end

-- whether a body holds a car's doors open (the door line): its root's bounds touch the doorway and its root's centre
-- is not in the Cab (a rider at the cab's front edge, its body over the door line, does not)
function LiftGeometry.holdsDoor(touchesDoorway: boolean, centreInCab: boolean): boolean
	return touchesDoorway and not centreInCab
end

-- whether the bodies in a doorway hold its doors (the door hold cap): each body (a key in present) holds them for max
-- seconds from when it entered the doorway, then no more until it has left it and come back. since (key -> when it
-- entered) is the doorway's memory: updated here, a body not present forgotten
function LiftGeometry.doorHold<K>(since: { [K]: number }, present: { K }, now: number, max: number): boolean
	local here: { [K]: boolean } = {}
	local holds = false
	for _, key in present do
		here[key] = true
		if since[key] == nil then
			since[key] = now
		end
		if now - since[key] < max then
			holds = true
		end
	end
	for key in since do
		if not here[key] then
			since[key] = nil
		end
	end
	return holds
end

-- whether a Scan's doorway bodies (present) block car's doors (Dispatch.blocked), the doors in state doors (Dispatch's:
-- Closed, Opening, Open or Closing). Each body counts from stepping into the doorway (since: LiftGeometry.doorHold's memory)
-- till a Dwell short of DoorHoldMax (cfg), so the dwell it last restarted ends DoorHoldMax after it stepped in. The
-- memory is kept whatever the doors do (a call or an NPC hold reopening them, the doors shutting on a body left in the
-- doorway): only a body leaving the doorway starts its count again
function LiftGeometry.doorBlocks<K>(
	since: { [K]: number },
	present: { K },
	doors: string,
	now: number,
	cfg: HoldCfg
): boolean
	local holds = LiftGeometry.doorHold(since, present, now, cfg.DoorHoldMax - cfg.Dwell)
	return holds and (doors == Door.Open or doors == Door.Closing)
end

-- seconds of the ride from floor a to floor b (cfg: Floors with n, NearFloors, RideNear, RideFar)
function LiftGeometry.ride(cfg: RideCfg, a: string, b: string): number
	local near = math.abs(cfg.Floors[a].n - cfg.Floors[b].n) <= cfg.NearFloors
	return if near then cfg.RideNear else cfg.RideFar
end

-- whether plan point p is in plan rect r {x0, y0, x1, y1}, edges included
local function within(r: Rect, p: Point): boolean
	return p[1] >= r[1] and p[1] <= r[3] and p[2] >= r[2] and p[2] <= r[4]
end

-- whether a body is aboard the car in shaft s: any part of it touches the Cab (touches), or its root is over the cab's
-- floor (s.inner) at plan point p, h over it, from 0 to reach (mid-jump: its root's place alone, the body above the Cab)
function LiftGeometry.aboard(s: Cab, touches: boolean, p: Point, h: number, reach: number): boolean
	if touches then
		return true
	end
	return within(s.inner, p) and h >= 0 and h <= reach
end

-- whether plan point p is in shaft s's footprint (s.outer: the car's outer faces). Where the car is not, this is the
-- shaft's void
function LiftGeometry.inShaft(s: Cab, p: Point): boolean
	return within(s.outer, p)
end

-- whether a root at plan point p, level z, is in shaft s's void: in its footprint, at a landing (from depth under a live
-- floor's level, levels: key -> level, to reach over it), and not within reach over the floor of its car (at level
-- carZ): where a cab has gone, or under its floor. Elsewhere up the column (a roof between floors) is not the shaft's
function LiftGeometry.void(
	s: Cab,
	p: Point,
	z: number,
	carZ: number,
	reach: number,
	levels: { [string]: number },
	depth: number
): boolean
	if not LiftGeometry.inShaft(s, p) or (z >= carZ and z <= carZ + reach) then
		return false
	end
	for _, level in levels do
		if z >= level - depth and z <= level + reach then
			return true
		end
	end
	return false
end

-- whether floor `floor` is one of the Building's (cfg.BuildingFloors: Kit.Lifts'), whose places are in the building
-- frame's plan terms; every other floor (the street's, the Sky Garden's, the tower banks') stands on a frame of its own
-- (FloorLanding)
function LiftGeometry.onBuilding(cfg: { BuildingFloors: { [string]: boolean } }, floor: string): boolean
	return cfg.BuildingFloors[floor] == true
end

-- floors (keys, in order) without those isClosed names (Kit.Lifts.isClosed): the floors the lifts may serve
function LiftGeometry.open(floors: { string }, isClosed: (string) -> boolean): { string }
	local out: { string } = {}
	for _, key in floors do
		if not isClosed(key) then
			table.insert(out, key)
		end
	end
	return out
end

-- the key of the floor nearest level z (levels: floor key -> its level), the lower on a tie
function LiftGeometry.nearest(levels: { [string]: number }, z: number): string?
	local best: string?, bestD = nil, math.huge
	for key, level in levels do
		local d = math.abs(z - level)
		if d < bestD or (d == bestD and best ~= nil and level < levels[best]) then
			best, bestD = key, d
		end
	end
	return best
end

-- the core's outer faces (Core.floor's names): the axis of the face's normal, which way is out of the core along it,
-- and which of plan.CORE's edges it is
local CORE_FACES: { [string]: { axis: string, inward: number, edge: number } } = table.freeze({
	[Face.West] = { axis = Axis.X, inward = -1, edge = 1 },
	[Face.South] = { axis = Axis.Y, inward = -1, edge = 2 },
	[Face.East] = { axis = Axis.X, inward = 1, edge = 3 },
	[Face.North] = { axis = Axis.Y, inward = 1, edge = 4 },
})

-- The service lift's landing doors (cfg.Service; Kit.Lifts), one per floor it stops at: floor key -> a lift door (as
-- LiftGeometry.doors') in the core's outer face that floor's landing names, its span that face's (Service.Doors), its hall
-- outside the core; core: the face's name
function LiftGeometry.serviceDoors(plan: Plan, cfg: ServiceCfg): { [string]: Door }
	local sv = cfg.Service
	local out: { [string]: Door } = {}
	for _, key in sv.Floors do
		local face = sv.Landings[key].face
		local f, span = CORE_FACES[face], sv.Doors[face]
		out[key] = {
			axis = f.axis,
			face = plan.CORE[f.edge],
			inward = f.inward,
			a0 = span[1],
			a1 = span[2],
			mid = (span[1] + span[2]) / 2,
			core = face,
		}
	end
	return out
end

-- The service car (cfg: CarGap, CarFront, CarWall, Service): plan.SVC_LIFT less CarGap all round (outer, its outer
-- faces); its cab (inner) inside its walls, CarFront thick on each face with a landing door on one of its floors (the
-- door's gate rises in it), CarWall on the others; fronts: those faces' names -> true. A door face stands CarGap off
-- the core wall's inner face, so each doorway crosses only the core wall and the gap.
function LiftGeometry.serviceShaft(plan: Plan, cfg: ServiceShaftCfg): ServiceShaft
	local r, g = plan.SVC_LIFT, cfg.CarGap
	local fronts: { [string]: boolean } = {}
	for _, key in cfg.Service.Floors do
		fronts[cfg.Service.Landings[key].face] = true
	end
	local outer = { r[1] + g, r[2] + g, r[3] - g, r[4] - g }
	local function wall(face: string): number
		return if fronts[face] then cfg.CarFront else cfg.CarWall
	end
	for face in fronts do
		local f = CORE_FACES[face]
		local inside = plan.CORE[f.edge] - f.inward * plan.CORE_WALL -- the core wall's inner face
		assert(
			math.abs(outer[f.edge] + f.inward * g - inside) < 1e-6,
			"Lifts.serviceShaft: SVC_LIFT's " .. face .. " side is not on the core wall"
		)
	end
	local inner = {
		outer[1] + wall(Face.West),
		outer[2] + wall(Face.South),
		outer[3] - wall(Face.East),
		outer[4] - wall(Face.North),
	}
	return { outer = outer, inner = inner, fronts = fronts }
end

-- The banks LiftGeometry.start runs on the live floors (keys, lowest first): each { name, cars (its car names, in order),
-- floors (the live floors it serves, lowest first), tickets (6a's NPC party tickets, arrive and a passenger depart,
-- choose among it), home (where its cars start, cfg.MAIN), doors (a passenger bank's: its cars' LiftGeometry.doors indices),
-- service (the service bank) }. The passenger banks (cfg.Banks, plan.LIFTS_PER_BANK cars each, cfg.CarName .. i behind
-- door i) serve every live floor and take tickets; the service bank (cfg.Service: one car) serves its own floors that
-- are live, takes only the rider tickets depart names it for, and is left out while fewer than two of them are live.
function LiftGeometry.banks(plan: Plan, cfg: BankCfg, live: { string }): { BankSpec }
	local out: { BankSpec } = {}
	for b, name in cfg.Banks do
		local cars, doors = {}, {}
		for k = 1, plan.LIFTS_PER_BANK do
			local i = (b - 1) * plan.LIFTS_PER_BANK + k
			table.insert(cars, cfg.CarName .. i)
			table.insert(doors, i)
		end
		table.insert(out, {
			name = name,
			cars = cars,
			doors = doors,
			floors = table.clone(live),
			tickets = true,
			home = cfg.MAIN,
			service = false,
		})
	end
	local sv = cfg.Service
	local floors = {}
	for _, key in live do
		if table.find(sv.Floors, key) then
			table.insert(floors, key)
		end
	end
	if #floors >= 2 then
		assert(table.find(floors, cfg.MAIN) ~= nil, "Lifts.banks: the service lift does not stop at its home floor")
		table.insert(out, {
			name = sv.Bank,
			cars = { sv.CarName },
			doors = {},
			floors = floors,
			tickets = false,
			home = cfg.MAIN,
			service = true,
		})
	end
	return out
end

-- A departing party's hall call way at floor (one of floors, a bank's live floor keys, lowest first): toward to when it
-- is another of floors, else down (the street), or up on the lowest floor
function LiftGeometry.way(floors: { string }, floor: string, to: string?): number
	local at = table.find(floors, floor)
	assert(at ~= nil, "Lifts.way: " .. tostring(floor) .. " is not one of the bank's floors")
	local t = if to ~= nil then table.find(floors, to) else nil
	if t ~= nil and t ~= at then
		return if t > at then 1 else -1
	end
	return if at > 1 then -1 else 1
end

-- The way a call at floor (one of floors, lowest first) is made to fetch a car standing at (or riding to) at: toward
-- it; when it is at floor, either way the floor's panel offers (up, else down on the top floor)
function LiftGeometry.toward(floors: { string }, floor: string, at: string): number
	local f, c = table.find(floors, floor), table.find(floors, at)
	assert(
		f ~= nil and c ~= nil,
		"Lifts.toward: " .. tostring(floor) .. " or " .. tostring(at) .. " is not one of the bank's floors"
	)
	if c ~= f then
		return if c > f then 1 else -1
	end
	return if f < #floors then 1 else -1
end

return LiftGeometry
