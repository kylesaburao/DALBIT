--!strict
-- The service lift's car and its landings' call panels (brief 22 B1; README section 22): ServiceBuild.service and
-- ServiceBuild.serviceLanding, from LiftParts' pieces. LiftBuild re-exports both (LiftBuild.service,
-- LiftBuild.serviceLanding) and builds them in LiftBuild.build; its header is the contract, and the car's parts are
-- listed at ServiceBuild.service below.
-- ModuleScript at ServerScriptService.DalbitLifts.ServiceBuild. Mirror of studio/lifts/ServiceBuild.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitLifts.LiftNames)
local LiftGeometry = require("./LiftGeometry")
local LiftParts = require("./LiftParts")
-- a lift floor's landing (Kit's sibling), waited for by name
type FloorLandingApi = typeof(require(ServerStorage.DalbitBuild.FloorLanding))
local FloorLanding =
	require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.FloorLanding)) :: FloorLandingApi
-- Kit's type from its static path; the runtime require waits for it by name
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi

local D = Kit.Detail
local L = Kit.Lifts

local ServiceBuild = {}

type Door = LiftGeometry.Door
type ServiceShaft = LiftGeometry.ServiceShaft
type CarRecord = LiftParts.CarRecord
type CallPanel = LiftParts.CallPanel
type Doorway = LiftParts.Doorway
type Slot = LiftParts.Slot
export type ServiceLanding = { panel: CallPanel }
local Axis, Face = LiftGeometry.Axis, LiftGeometry.Face
local PART = N.Part
local rect, onAxis, wallBox, cabin = LiftParts.rect, LiftParts.onAxis, LiftParts.wallBox, LiftParts.cabin
local tagLeaf, doorway, carPanel = LiftParts.tagLeaf, LiftParts.doorway, LiftParts.carPanel
local callPanel, waysAt, MOONLIGHT = LiftParts.callPanel, LiftParts.waysAt, LiftParts.MOONLIGHT

-- the plan rect's edge index of each car side (Lifts.serviceShaft's names: the core faces it stands against)
local SIDE: { [string]: number } =
	table.freeze({ [Face.West] = 1, [Face.South] = 2, [Face.East] = 3, [Face.North] = 4 })
-- each side's wall: the axis of its normal (a lift door's axis on it) and which way its outer face looks
local SIDE_AXIS: { [string]: string } =
	table.freeze({ [Face.West] = Axis.X, [Face.East] = Axis.X, [Face.South] = Axis.Y, [Face.North] = Axis.Y })
local SIDE_OUT: { [string]: number } =
	table.freeze({ [Face.West] = -1, [Face.South] = -1, [Face.East] = 1, [Face.North] = 1 })
-- the sides in plan rect edge order
local SIDES = table.freeze({ Face.West, Face.South, Face.East, Face.North })

-- The service car (Kit.Lifts.Service; README section 22) in shaft s (Lifts.serviceShaft), its floor at z, into folder:
-- doors (floor key -> Lifts.serviceDoors' door, for each floor in floors: the bank's live floors, lowest first), a
-- panel button per floor. A stainless freight car (decision 60):
--   CarFloor       the dark plate, CarFloorT thick less Rib.h, under the cab and the plain walls
--   FloorRib       stainless ribs on it, west to east, Rib.pitch apart: their tops the floor level
--   CarJamb, CarHead, CarSill   each door wall (CarFront thick, floor slab to roof): the wall beside its door to the
--                  door head, the head over it the wall's whole length, and the stainless sill in the doorway
--   CarDoor        each door's gate: one stainless leaf (Service.Finish.Gate) in its wall's middle, LEAF_T thick, the
--                  door high; GateRib, its stiffeners across its cab face. Both tagged LeafTag with LiftCar, LiftShut,
--                  LiftSlide (LiftBuild.rise: up into the wall over the door) and LiftServes (the floors whose landing
--                  door that wall meets)
--   CarWall        the plain walls (CarWall thick) on the floor plate, to the ceiling
--   CarCeiling     stainless, CarCeilingT thick, CarH over the floor
--   Bumper         the stainless bumper rail round the plain walls (Kit.trimRun), its free ends on the door walls
--   Lamp           the caged light under the ceiling's middle (Kit.Light.LiftCar); LampCage, its bars (a ring under
--                  it, Kit.trimRect, two bars across, and a post at each corner up to the ceiling)
--   CarPanel       the operating panel (carPanel: a stainless plate in a stainless bezel) on the Panel.face door wall
--   Rack...        the trolley rack against the east wall: RackShelf (two, each with RackLip round it), RackPost (four
--                  tubes), RackCaster (four); an Attachment RackSlot on a shelf's top per slot, Service.RackSlots in all
--   Blanket...     the moving blankets on the south wall: BlanketHook (a peg), Blanket (the pad), BlanketFold (over the
--                  peg) and BlanketQuilt (the quilting lines)
--   Cab            as a passenger car's (cabin())
-- Nothing here is structural. Returns its record as LiftBuild.car's, with a doorway per door wall (each with serves:
-- floor key -> true for the floors whose landing door it meets), and slots = { [i] = { part (the shelf), at (the
-- RackSlot Attachment) } }.
function ServiceBuild.service(
	folder: Instance,
	s: ServiceShaft,
	doors: { [string]: Door },
	z: number,
	floors: { string }
): CarRecord
	local S = L.Service
	local SF = S.Finish
	local m, flush = Kit.chunk(S.CarName)
	-- Persistent, as the passenger cars
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local o, n = s.outer, s.inner
	local zBase = z - L.CarFloorT
	local zTop = z + L.CarH -- the ceiling's underside
	local zRoof = zTop + L.CarCeilingT
	local zHead = z + S.DoorH
	local zPlate = z - S.Rib.h -- the floor plate's top, under the ribs
	local front = s.fronts
	-- the floor plate and the ceiling: under and over the cab and the plain walls, between the door walls
	local x0 = if front.west then n[1] else o[1]
	local x1 = if front.east then n[3] else o[3]
	local y0 = if front.south then n[2] else o[2]
	local y1 = if front.north then n[4] else o[4]
	Kit.box(m, PART.CarFloor, x0, y0, zBase, x1, y1, zPlate, SF.Floor)
	Kit.box(m, PART.CarCeiling, x0, y0, zTop, x1, y1, zRoof, SF.Ceiling)
	-- the ribs, centred across the cab's floor
	local rib = S.Rib
	local count = math.floor((n[4] - n[2] - rib.w) / rib.pitch) + 1
	local first = (n[2] + n[4]) / 2 - (count - 1) * rib.pitch / 2
	for k = 0, count - 1 do
		local y = first + k * rib.pitch
		Kit.box(m, PART.FloorRib, n[1], y - rib.w / 2, zPlate, n[3], y + rib.w / 2, z, SF.Rib)
	end
	-- each side's wall: a door wall (on the doors' side of the core) from the slab to the roof, the x-walls the car's
	-- whole length and the y-walls between them; a plain wall on the plate to the ceiling, between the door walls
	-- (x-walls) or the x-walls (y-walls)
	-- side -> { door, serves (floor -> true), list (the floors, lowest first) }
	local faces: { [string]: { door: Door, serves: { [string]: boolean }, list: { string } } } = {}
	local order: { string } = {}
	for _, key in floors do
		local door = doors[key]
		local core = door.core :: string -- a service door's core face
		local f = faces[core]
		if f == nil then
			f = { door = door, serves = {}, list = {} }
			faces[core] = f
			table.insert(order, core)
		end
		f.serves[key] = true
		table.insert(f.list, key)
	end
	-- the span (v0, v1) along a side's wall, and its foot and top
	local function extent(side: string): (number, number, number, number)
		if front[side] then
			if SIDE_AXIS[side] == Axis.X then
				return o[2], o[4], zBase, zRoof
			end
			return x0, x1, zBase, zRoof
		end
		if SIDE_AXIS[side] == Axis.X then
			return y0, y1, zPlate, zTop
		end
		return n[1], n[3], zPlate, zTop
	end
	for _, side in SIDES do
		if not front[side] then
			local e, axis = SIDE[side], SIDE_AXIS[side]
			local v0, v1, za, zb = extent(side)
			wallBox(m, PART.CarWall, axis, o[e], v0, za, n[e], v1, zb, SF.Wall)
		end
	end
	-- the cab (its sound), before the gates: their shut places are in its frame
	local cab, hum, chime = cabin(m, n, z, zTop)
	local slide = LiftParts.rise(S.DoorH)
	local t, gr = D.LEAF_T, S.GateRib
	local doorways: { Doorway } = {}
	for _, side in order do
		local f = faces[side]
		local door, e, axis = f.door, SIDE[side], SIDE_AXIS[side]
		assert(door.axis == axis, "LiftBuild.service: the " .. side .. " door is not across that wall")
		local v0, v1 = extent(side)
		local uo, ui = o[e], n[e]
		local into = -SIDE_OUT[side] -- along u, from the wall into the cab
		-- the jambs to the door head, the head the wall's whole length over them: a raised gate stands wholly inside it,
		-- its ends clear of the head's
		wallBox(m, PART.CarJamb, axis, uo, v0, zBase, ui, door.a0, zHead, SF.Wall)
		wallBox(m, PART.CarJamb, axis, uo, door.a1, zBase, ui, v1, zHead, SF.Wall)
		wallBox(m, PART.CarHead, axis, uo, v0, zHead, ui, v1, zRoof, SF.Wall)
		wallBox(m, PART.CarSill, axis, uo, door.a0, zBase, ui, door.a1, z, SF.Sill)
		-- the gate in the wall's middle, its stiffeners on its cab face
		local uc = (uo + ui) / 2
		local serves = table.concat(f.list, N.Separator)
		local gate = wallBox(m, PART.CarDoor, axis, uc - t / 2, door.a0, z, uc + t / 2, door.a1, zHead, SF.Gate)
		tagLeaf(gate, m.Name, cab, slide, serves)
		local face = uc + into * t / 2
		for k = 1, gr.n do
			local zc = z + k * S.DoorH / (gr.n + 1)
			local bar = wallBox(
				m,
				PART.GateRib,
				axis,
				face,
				door.a0,
				zc - gr.h / 2,
				face + into * D.RECESS,
				door.a1,
				zc + gr.h / 2,
				SF.Rail,
				{ decor = true }
			)
			tagLeaf(bar, m.Name, cab, slide, serves)
		end
		-- the doorway, from the gate wall's inner face to the landing's face, door high
		local ax, ay = onAxis(axis, ui, door.a0)
		local bx, by = onAxis(axis, door.face, door.a1)
		table.insert(doorways, doorway(cab, rect(ax, ay, bx, by), z, S.DoorH, { gate }, f.serves))
	end
	-- the bumper rail round the plain walls (east, then south), its free ends on the door walls' inner faces
	local bu = S.Bumper
	assert(
		front.north and front.west and not front.east and not front.south,
		"LiftBuild.service: the fittings stand on the east and south walls, the doors on the north and west"
	)
	local c = bu.d / 2
	local zb = z + bu.z
	Kit.trimRun(
		m,
		PART.Bumper,
		{ { n[3] - c, n[4], zb }, { n[3] - c, n[2] + c, zb }, { n[1], n[2] + c, zb } },
		{ 0, 0, 1 },
		bu.d,
		bu.w,
		SF.Rail
	)
	-- the caged light under the ceiling's middle
	local lp = S.Lamp
	local cx, cy = (n[1] + n[3]) / 2, (n[2] + n[4]) / 2
	local zLamp = zTop - lp.h
	local lamp = Kit.box(
		m,
		PART.Lamp,
		cx - lp.w / 2,
		cy - lp.w / 2,
		zLamp,
		cx + lp.w / 2,
		cy + lp.w / 2,
		zTop,
		SF.Lamp,
		{ decor = true, CastShadow = false }
	)
	Kit.light(lamp, N.Kit.Light)
	local half = lp.w / 2 + lp.gap + lp.bar -- the cage ring's outer half width
	local zr1 = zLamp - lp.gap
	local zr0 = zr1 - lp.bar
	Kit.trimRect(
		m,
		PART.LampCage,
		{ cx - half, cy - half, cx + half, cy + half },
		zr0,
		zr1,
		lp.bar,
		SF.Cage,
		{ decor = true }
	)
	local inside = half - lp.bar -- the ring's inner half width
	for _, k in { -1, 1 } do
		local y = cy + k * lp.w / 6
		Kit.box(
			m,
			PART.LampCage,
			cx - inside,
			y - lp.bar / 2,
			zr0,
			cx + inside,
			y + lp.bar / 2,
			zr1,
			SF.Cage,
			{ decor = true }
		)
	end
	for _, corner in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local px, py = cx + corner[1] * (half - lp.bar / 2), cy + corner[2] * (half - lp.bar / 2)
		Kit.box(
			m,
			PART.LampCage,
			px - lp.bar / 2,
			py - lp.bar / 2,
			zr1,
			px + lp.bar / 2,
			py + lp.bar / 2,
			zTop,
			SF.Cage,
			{ decor = true }
		)
	end
	-- the operating panel on its door wall's inner face, centred on the jamb on its side of the door
	local pf = faces[S.Panel.face]
	assert(pf, "LiftBuild.service: the panel's wall has no door")
	local pe, paxis = SIDE[S.Panel.face], SIDE_AXIS[S.Panel.face]
	local lo, hi = if paxis == Axis.X then n[2] else n[1], if paxis == Axis.X then n[4] else n[3]
	local pc = if S.Panel.side > 0 then (pf.door.a1 + hi) / 2 else (lo + pf.door.a0) / 2
	local buttons = carPanel(
		m,
		paxis,
		n[pe],
		-SIDE_OUT[S.Panel.face],
		pc,
		z,
		floors,
		MOONLIGHT,
		{ plate = SF.Panel, bezel = SF.Bezel }
	)
	-- the trolley rack against the east wall's south end, clear of the bumper rail: its slots along the wall
	local rk = S.Rack
	local perShelf = S.RackSlots // #rk.z
	assert(perShelf * #rk.z == S.RackSlots, "LiftBuild.service: RackSlots does not fill the shelves evenly")
	local rx1 = n[3] - bu.d - rk.caster
	local rx0 = rx1 - rk.d
	local ry0 = n[2] + bu.d + rk.caster
	local ry1 = ry0 + perShelf * rk.w
	local zPost = z + 2 * rk.caster
	local zCap = z + rk.z[#rk.z] + rk.lip
	for _, corner in { { rx0, ry0 }, { rx1, ry0 }, { rx1, ry1 }, { rx0, ry1 } } do
		local px = corner[1] + (if corner[1] == rx0 then rk.post else -rk.post)
		local py = corner[2] + (if corner[2] == ry0 then rk.post else -rk.post)
		Kit.tube(m, PART.RackPost, px, py, zPost, px, py, zCap, rk.post, SF.Rack)
		Kit.tube(
			m,
			PART.RackCaster,
			px,
			py - rk.caster / 2,
			z + rk.caster,
			px,
			py + rk.caster / 2,
			z + rk.caster,
			rk.caster,
			SF.Caster
		)
	end
	local slots: { Slot } = {}
	for _, zs in rk.z do
		local top = z + zs
		local shelf = Kit.box(m, PART.RackShelf, rx0, ry0, top - rk.t, rx1, ry1, top, SF.Rack)
		Kit.trimRect(m, PART.RackLip, { rx0, ry0, rx1, ry1 }, top, top + rk.lip, rk.lipW, SF.Rack)
		for k = 1, perShelf do
			local at = Instance.new("Attachment")
			at.Name = PART.RackSlot
			at.Position = shelf.CFrame:PointToObjectSpace(Kit.world((rx0 + rx1) / 2, ry0 + (k - 0.5) * rk.w, top))
			at.Parent = shelf
			table.insert(slots, { part = shelf, at = at })
		end
	end
	-- the moving blankets on the south wall, from its west end: each pad on a peg, folded over it, quilted
	local bl = S.Blanket
	local wy = n[2] -- the south wall's inner face
	local zHook = z + bl.z
	local yPad0 = wy + 2 * bl.hookR -- the pad's back: a peg's width off the wall
	local yPad1 = yPad0 + bl.t
	local yFold = yPad1 + bl.t
	local zPad1 = zHook + bl.hookR -- the pad drapes over the peg
	local zPad0 = zPad1 - bl.h
	for k = 0, bl.n - 1 do
		local bx0 = n[1] + bl.gap + k * (bl.w + bl.gap)
		local bxc = bx0 + bl.w / 2
		Kit.tube(m, PART.BlanketHook, bxc, wy, zHook, bxc, yFold + bl.hookR, zHook, bl.hookR, SF.Hook)
		Kit.box(m, PART.Blanket, bx0, yPad0, zPad0, bx0 + bl.w, yPad1, zPad1, SF.Blanket)
		Kit.box(m, PART.BlanketFold, bx0, yPad1, zPad1 - bl.fold, bx0 + bl.w, yFold, zPad1, SF.Blanket)
		-- the quilting lines across the pad's face under the fold, evenly spaced
		local zq1 = zPad1 - bl.fold
		for q = 1, bl.ridges do
			local zq = zq1 - q * (zq1 - zPad0) / (bl.ridges + 1)
			Kit.box(
				m,
				PART.BlanketQuilt,
				bx0,
				yPad1,
				zq - D.SEAM_W / 2,
				bx0 + bl.w,
				yPad1 + D.RECESS,
				zq + D.SEAM_W / 2,
				SF.Blanket,
				{ decor = true }
			)
		end
	end
	local record: CarRecord = {
		name = m.Name,
		model = m,
		cab = cab,
		hum = hum,
		chime = chime,
		buttons = buttons,
		doorways = doorways,
		slots = slots,
	}
	flush(folder)
	return record
end

-- The service lift's landing on floor (one of floors, the service bank's live floors, lowest first) at door (its
-- Lifts.serviceDoors entry), into folder: its call panel on the landing wall beside the door (Service.Landings: on
-- side's side of it, CallGap clear of its trim, on the face of the wall's cladding clad deep), built at the floor's
-- level and set on its landing (FloorLanding: LiftParts.onLanding). Returns { panel = callPanel()'s }.
function ServiceBuild.serviceLanding(folder: Instance, floor: string, door: Door, floors: { string }): ServiceLanding
	local S = L.Service
	local m, flush = Kit.chunk(S.CarName .. N.Prefix.Landing .. floor)
	local spec = S.Landings[floor]
	local cp = L.CallPanel
	local edge = if spec.side > 0 then door.a1 else door.a0
	local y = edge + spec.side * (spec.trim + S.CallGap + cp.w / 2)
	local at = FloorLanding.of(Kit, floor)
	local out = {
		panel = callPanel(
			m,
			door.axis,
			door.face + door.inward * spec.clad,
			door.inward,
			y,
			at.z,
			waysAt(floors, floor),
			S.Bank,
			floor,
			MOONLIGHT.numbers
		),
	}
	LiftParts.onLanding(m, at)
	flush(folder)
	return out
end

return ServiceBuild
