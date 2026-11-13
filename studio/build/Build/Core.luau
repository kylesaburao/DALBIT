--!strict
-- Core constructor: the core's board-formed outer walls on one floor with their doors, and
-- the lift lobby inside (dark stone walls and low ceiling, a polished pale stone floor, graphite
-- lift doors, a spot in a downlight disc on each lift door: Kit.LiftHall), with its interior zone
-- (Kit.Atmosphere.Interiors LiftHall) and the hall's Korean modern look (Kit.LiftHall: the walls'
-- wainscot and walnut slats, the slat ceiling with its glowing slots carrying the fill, the end
-- wall's hanji panel and, on the MoonFloors, its moon: Build/Moon's moon jar). Structure, locked (Kit.structural): the
-- walls, the lift lobby, its zone, the lobby floor, the fire door, the service-lift door where it stays closed (on a
-- floor the service lift does not stop at) and the service lift's sill where it opens, and
-- the hall's cladding (wainscot, slats, backing, ceiling slats, the panel's frame and hanji); the
-- core door's pocket leaves, the lift doors' leaves and the service-lift door's leaves where it opens (on
-- Kit.Lifts.Service.Floors: ServerScriptService.DalbitLifts switches their collision and each client slides or raises
-- them), the spots' carriers and discs, and the
-- lit pieces (the glowing slots, the panel's glow, the moon's MoonDisc and its ring) stay editable.
-- Mirror of studio/build/Build/Core.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Walls = require(script.Parent.Walls)
local Surfaces = require(script.Parent.Surfaces)
local Circulation = require(script.Parent.Circulation)
local Moon = require(script.Parent.Moon)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish
local LH = Kit.LiftHall

local Core = {}

type Rect = Surfaces.Rect
type Finish = Surfaces.Finish
-- The part options Kit.finish reads.
type PartOpts = { decor: boolean?, CastShadow: boolean? }
-- An opening {a0, a1} along a core wall.
export type Opening = { number }
-- A door {face = ..., a0, a1} on a named face of the core.
export type DoorSpec = { [number]: number, face: string }
-- A floor's core doors (Core.floor).
export type Doors = {
	south: { Opening }?,
	north: { Opening }?,
	west: { Opening }?,
	east: { Opening }?,
	service: DoorSpec?,
	fire: DoorSpec?,
}
-- A core's shape where it is not the house's (Core.floor's opts): rect, the core's plan rect {x0, y0, x1, y1} (walls
-- included) in place of Plan.CORE; endWall, the north core wall is the lift lobby's end wall (its inner face on the
-- lobby's north edge: no lobby back wall, the side walls and ceiling stop at the lobby's north edge, and the end wall is
-- clad with a backing as the south wall is); runOut, the plan y the lobby floor runs out to past the south face through
-- each core door's reveal, ending in a brass line (Finish.ArchTrim, INLAY_LINE wide) on that edge
export type FloorOpts = { rect: { number }?, endWall: boolean?, runOut: number? }
-- A wall {axis, a0, a1, c0, c1} (Walls.wall's).
type WallFace = { axis: string, a0: number, a1: number, c0: number, c1: number }

-- A box in m across plan `axis` ("x": the wall runs along x at plan y = c; "y": along y at plan x = c), from a0 to a1
-- along the wall, o0 to o1 out from c toward `out` (+1/-1), z0 to z1.
local function onWall(
	m: Instance,
	name: string,
	axis: string,
	c: number,
	out: number,
	a0: number,
	a1: number,
	o0: number,
	o1: number,
	z0: number,
	z1: number,
	finish: Finish,
	opts: PartOpts?
)
	local c0, c1 = c + out * o0, c + out * o1
	c0, c1 = math.min(c0, c1), math.max(c0, c1)
	if axis == "x" then
		return Kit.box(m, name, a0, c0, z0, a1, c1, z1, finish, opts)
	end
	return Kit.box(m, name, c0, a0, z0, c1, a1, z1, finish, opts)
end

-- A lift hall wall's cladding (Kit.LiftHall) on the wall face at c (across `axis`, facing `out`) from a0 to a1 along
-- it, floor zF to zTop, round holes ({a0, z0, a1, z1}: what is set into the wall, its reveal included): the dark stone
-- wainscot (LiftHallStone) up to WAINSCOT_H, and over it the walnut slats (LiftHallWalnut) BACK_T off the wall, about
-- SLAT_PITCH apart over the whole wall so they line through over every hole; a slat stops at each hole its width
-- crosses, and a stub shorter than a slat is wide is left out. A dark stone wall is its own backing; with `backing`
-- (a pale wall), a LiftHallBacking sheet BACK_T thick fills behind the slats: a band over the holes' heads across the
-- wall, on full-height columns between the holes. Wall cladding: the caller locks it.
local function cladWall(
	m: Instance,
	axis: string,
	c: number,
	out: number,
	a0: number,
	a1: number,
	zF: number,
	zTop: number,
	holes: { Rect },
	backing: boolean?
)
	local zW = zF + LH.WAINSCOT_H
	for _, q in Surfaces.minus({ a0, zF, a1, zW }, holes) do
		onWall(m, "Wainscot", axis, c, out, q[1], q[3], 0, LH.CLAD_D, q[2], q[4], F.LiftHallStone)
	end
	if backing then
		local zBand = zW
		for _, h in holes do
			zBand = math.max(zBand, h[4])
		end
		onWall(m, "SlatBacking", axis, c, out, a0, a1, 0, LH.BACK_T, zBand, zTop, F.LiftHallBacking)
		for _, q in Surfaces.minus({ a0, zW, a1, zBand }, holes) do
			onWall(m, "SlatBacking", axis, c, out, q[1], q[3], 0, LH.BACK_T, q[2], q[4], F.LiftHallBacking)
		end
	end
	local n = math.max(1, math.floor((a1 - a0) / LH.SLAT_PITCH))
	for i = 1, n do
		local a = a0 + (i - 1 / 2) * (a1 - a0) / n
		local s0, s1 = a - LH.SLAT_W / 2, a + LH.SLAT_W / 2
		local runs = { { zW, zTop } }
		for _, h in holes do
			if h[1] < s1 and h[3] > s0 then
				local rest: { { number } } = {}
				for _, r in runs do
					if h[2] > r[1] then
						table.insert(rest, { r[1], math.min(r[2], h[2]) })
					end
					if h[4] < r[2] then
						table.insert(rest, { math.max(r[1], h[4]), r[2] })
					end
				end
				runs = rest
			end
		end
		for _, r in runs do
			if r[2] - r[1] >= LH.SLAT_W then
				onWall(m, "Slat", axis, c, out, s0, s1, LH.BACK_T, LH.CLAD_D, r[1], r[2], F.LiftHallWalnut)
			end
		end
	end
end

-- The lift hall's ceiling (Kit.LiftHall) under the slab at zCeil over plan rect r: walnut slats CEIL_D deep along the
-- hall's length (plan y), about SLAT_PITCH apart across it, and GLOW_SLOTS of the slots between them, evenly across,
-- each with a LiftHallGlow strip against the slab carrying a share of the hall's fill (LiftHallFill). Returns the
-- slats (cladding: the caller locks them) and the strips (lit: left editable).
local function slatCeiling(m: Instance, r: Rect, zCeil: number): ({ Instance }, { BasePart })
	local x0, y0, x1, y1 = r[1], r[2], r[3], r[4]
	local n = math.max(2, math.floor((x1 - x0) / LH.SLAT_PITCH))
	local pitch = (x1 - x0) / n
	local slats: { Instance }, strips: { BasePart } = {}, {}
	for i = 1, n do
		local a = x0 + (i - 1 / 2) * pitch
		table.insert(
			slats,
			Kit.box(
				m,
				"CeilingSlat",
				a - LH.SLAT_W / 2,
				y0,
				zCeil - LH.CEIL_D,
				a + LH.SLAT_W / 2,
				y1,
				zCeil,
				F.LiftHallWalnut
			)
		)
	end
	-- slot k lies between slats k and k + 1, its middle at x0 + k * pitch; each glowing slot is the one nearest an
	-- even share of the width (symmetric, as the slats are)
	for g = 1, LH.GLOW_SLOTS do
		local k = math.clamp(math.floor(g * n / (LH.GLOW_SLOTS + 1) + 1 / 2), 1, n - 1)
		local mid = x0 + k * pitch
		local half = (pitch - LH.SLAT_W) / 2
		local strip = Kit.box(
			m,
			"CeilingGlow",
			mid - half,
			y0,
			zCeil - D.DIFFUSER_T,
			mid + half,
			y1,
			zCeil,
			F.LiftHallGlow,
			{ decor = true, CastShadow = false }
		)
		Kit.light(strip, "LiftHallFill")
		table.insert(strips, strip)
	end
	return slats, strips
end

-- The moon's disc: Build/Moon's moon jar (Kit.Moon.LiftHall), centred on plan point `centre` ({x, y, z}, the disc's
-- back face), `radius` its radius, its face toward `facing` (+1/-1 along plan y), standing from the back to its tiles'
-- faces at plan y `front`. Moon.build adds no light: its upper base disc carries the Moon light toward the hall (its
-- Right face is the front at either facing), as the main hall's moon (Hall.moonField). Returns the MoonDisc model.
local function moonDisc(parent: Instance, centre: { number }, radius: number, facing: number, front: number): Model
	local base, model = Moon.build(parent, centre, radius, facing, front, Kit.Moon.LiftHall)
	Kit.light(base, "Moon", Enum.NormalId.Right)
	return model
end

-- The end wall's hanji panel over plan span a0..a1 on the back wall's face at c (facing `out`), PANEL_Z0 to PANEL_Z1
-- over the floor zF: a walnut frame FRAME_W wide and CLAD_D deep round a LiftHallGlow sheet on the wall (its Panel
-- light toward the hall) and a hanji pane (Finish.Hanji) at the frame's mid-depth; with `moon`, the moon (moonDisc,
-- Build/Moon's moon jar in its stainless bezel, sized and placed by Kit.LiftHall.moon). The frame and pane are wall
-- cladding (locked); the lit sheet and the moon are left editable.
local function hanjiPanel(
	m: Instance,
	a0: number,
	a1: number,
	c: number,
	out: number,
	zF: number,
	moon: boolean
): { Instance }
	local z0, z1 = zF + LH.PANEL_Z0, zF + LH.PANEL_Z1
	local w, d = LH.FRAME_W, LH.CLAD_D
	local frame = Kit.trimFrame(m, "HanjiFrame", "x", a0, a1, c + out * d / 2, z0, z1, w, d, F.LiftHallWalnut)
	local glow = onWall(
		m,
		"HanjiGlow",
		"x",
		c,
		out,
		a0 + w,
		a1 - w,
		0,
		D.DIFFUSER_T,
		z0 + w,
		z1 - w,
		F.LiftHallGlow,
		{ decor = true, CastShadow = false }
	)
	Kit.light(glow, "Panel", if out < 0 then Enum.NormalId.Back else Enum.NormalId.Front)
	local hanji = onWall(
		m,
		"Hanji",
		"x",
		c,
		out,
		a0 + w,
		a1 - w,
		d / 2 - D.FABRIC_T / 2,
		d / 2 + D.FABRIC_T / 2,
		z0 + w,
		z1 - w,
		F.Hanji
	)
	local locked: { Instance } = { hanji }
	for _, p in frame do
		table.insert(locked, p)
	end
	if moon then
		local x, zm, R = LH.moon(a0, a1)
		local zc = zF + zm
		local back, front = c + out * (d / 2 + D.FABRIC_T / 2), c + out * d
		moonDisc(m, { x, back, zc }, R, out, front + out * D.COPLANAR_SET)
	end
	return locked
end

-- The service lift's door s on its face of faces (Core.floor's doors.service) into leaves: two stainless leaves in the
-- wall's middle, the opening's height; where the service lift stops (Kit.Lifts.Service.Floors, by key) they open (they
-- are not structural: the lifts raise them into the wall over the door) over a stainless sill through the wall's whole
-- depth, flush with the floor, so the floor runs on under the leaves from the room's tiles (which stop at the wall's
-- outer face) into the car. Returns the leaves that stay closed (none where it opens)
local function serviceDoor(
	leaves: Instance,
	s: DoorSpec,
	faces: { [string]: WallFace },
	key: string,
	zFloor: number,
	z0: number
): { Instance }
	local SV = Kit.Lifts.Service
	local opens = table.find(SV.Floors, key) ~= nil
	local sw = faces[s.face]
	local _, service = Walls.door(leaves, SV.DoorName, "closed", sw, s[1], s[2], zFloor, F.ServiceDoor, { leaves = 2 })
	if not opens then
		return service
	end
	local sill = if sw.axis == "x"
		then Kit.box(leaves, "ServiceLiftSill", s[1], sw.c0, z0, s[2], sw.c1, zFloor, SV.Finish.Sill)
		else Kit.box(leaves, "ServiceLiftSill", sw.c0, s[1], z0, sw.c1, s[2], zFloor, SV.Finish.Sill)
	Kit.structural(sill)
	-- its casing on the landing face, as architecture's door casings: jambs and head round the opening, CASING_W
	-- wide, from the floor to over the door's head, standing the landing's casing depth off the wall (past its
	-- panelling and skirting where it has them), mitred at the head by Kit.run
	local depth, w = SV.Landings[key].casing, D.CASING_W
	-- the core's outside is past c1 on the north and east faces, past c0 on the south and west
	local outside = if s.face == "north" or s.face == "east" then 1 else -1
	local c = (if outside > 0 then sw.c1 else sw.c0) + outside * depth / 2
	local lo, hi = s[1] - w / 2, s[2] + w / 2
	local zHead = zFloor + SV.DoorH + w / 2
	local function pt(a: number, z: number): { number }
		return if sw.axis == "x" then { a, c, z } else { c, a, z }
	end
	local normal = if sw.axis == "x" then { 0, outside, 0 } else { outside, 0, 0 }
	for _, part in
		Kit.run(
			leaves,
			"ServiceLiftCasing",
			{ pt(lo, zFloor), pt(lo, zHead), pt(hi, zHead), pt(hi, zFloor) },
			{ across = w, depth = depth, normal = normal },
			SV.Finish.Casing,
			{ decor = true }
		)
	do
		Kit.structural(part)
	end
	return {}
end

-- The lobby floor's run-out past the core's south face (y0) through each of doors' reveals to plan y yOut: the same
-- polished stone, and on its outer edge a brass line (Finish.ArchTrim, INLAY_LINE wide, INLAY_STEP proud, as the old G
-- hall's mat line) where the house's floor meets the hall's outside it; structure, locked
local function runOut(m: Instance, doors: { Opening }, yOut: number, y0: number, zFloor: number, seed: number)
	local line = D.INLAY_LINE
	for _, o in doors do
		Surfaces.tileField(
			m,
			"LobbyFloor",
			{ o[1], yOut + line, o[2], y0 },
			zFloor,
			F.LiftHallFloor,
			seed,
			"rows",
			{},
			false
		)
		local brass = Kit.box(
			m,
			"ThresholdLine",
			o[1],
			yOut,
			zFloor - D.FINISH_T,
			o[2],
			yOut + line,
			zFloor + D.INLAY_STEP,
			F.ArchTrim
		)
		Kit.structural(brass)
	end
end

-- One floor of the core. zFloor: finished floor; z0..z1: the outer walls' extent (into the
-- slabs above and below); bands: board bands for the outer walls (Walls.bands). doors:
--   south, north, west    lists of {a0, a1} openings in that outer face, DOOR_H high (the lift
--                         doors are LIFT_DOOR_H high, the lobby wall filling their openings over it)
--   service               {face = "west"/"north", a0, a1}: the service-lift door (Kit.Lifts.Service.DoorName): it opens
--                         on the floors the service lift stops at (Kit.Lifts.Service.Floors, by key), with a sill
--                         under its leaves to the wall's inner face; elsewhere it stays closed. None: no service door
--   fire                  {face = "lobby"/"north", a0, a1}: the fire-stair door (closed). None: no fire door
-- seed: lobby floor tone seed. key: the floor's Kit.Lifts.Floors key (Kit.Lifts.MAIN, LOWER, STREET or GARDEN),
-- required: it picks the hall's end wall (the moon on Kit.LiftHall.MoonFloors). opts (FloorOpts): the core's own rect,
-- its north wall as the lobby's end wall and the floor's run-out, where the core is not the house's.
function Core.floor(
	folder: Instance,
	name: string,
	zFloor: number,
	z0: number,
	z1: number,
	bands: { { number } },
	doors: Doors,
	seed: number,
	key: string,
	opts: FloorOpts?
): Model
	assert(type(key) == "string", "Core.floor: " .. name .. " needs its floor's Kit.Lifts key")
	local m, flush = Kit.chunk(name)
	local shape: FloorOpts = if opts ~= nil then opts else {}
	local rect = if shape.rect ~= nil then shape.rect else Plan.CORE
	local endWall = shape.endWall == true
	local x0, y0, x1, y1 = rect[1], rect[2], rect[3], rect[4]
	local t = Plan.CORE_WALL
	local zDoor = zFloor + Plan.DOOR_H
	local function openings(list: { Opening }): { Rect }
		local out: { Rect } = {}
		for _, o in list do
			table.insert(out, { o[1], o[2], z0, zDoor })
		end
		return out
	end
	local faces: { [string]: WallFace } = {
		south = { axis = "x", a0 = x0, a1 = x1, c0 = y0, c1 = y0 + t },
		north = { axis = "x", a0 = x0, a1 = x1, c0 = y1 - t, c1 = y1 },
		west = { axis = "y", a0 = y0 + t, a1 = y1 - t, c0 = x0, c1 = x0 + t },
		east = { axis = "y", a0 = y0 + t, a1 = y1 - t, c0 = x1 - t, c1 = x1 },
	}
	local walls = Instance.new("Model")
	walls.Name = "Walls"
	local faceDoors: { [string]: { Opening }? } =
		{ south = doors.south, north = doors.north, west = doors.west, east = doors.east }
	for face, w in faces do
		local given = faceDoors[face]
		local list = if given ~= nil then table.clone(given) else {}
		for _, d in { doors.service, doors.fire } do
			if d ~= nil and d.face == face then
				table.insert(list, { d[1], d[2] })
			end
		end
		Walls.wall(walls, "Wall_" .. face, w, z0, z1, P.Concrete, openings(list), bands)
	end
	walls.Parent = m
	-- core door: brass leaves slid into the south wall
	local leaves = Instance.new("Model")
	leaves.Name = "Doors"
	local southDoors: { Opening } = if doors.south ~= nil then doors.south else {}
	for _, o in southDoors do
		Walls.door(leaves, "CoreDoorLeaf", "pocket", faces.south, o[1], o[2], zFloor, F.CoreDoor)
	end
	-- the service lift's door, where the floor has one: the leaves that stay closed (cladding)
	local service: { Instance } = if doors.service ~= nil
		then serviceDoor(leaves, doors.service, faces, key, zFloor, z0)
		else {}
	-- lift lobby: side walls with the lift doors, back wall, floor, ceiling
	local lx0, ly0, lx1, ly1 = Plan.LOBBY[1], Plan.LOBBY[2], Plan.LOBBY[3], Plan.LOBBY[4]
	local lw = Plan.LOBBY_WALL
	local zCeil = zFloor + Plan.LOBBY_H
	local lobby = Instance.new("Model")
	lobby.Name = "LiftLobby"
	local jamb = (Plan.LIFT_SIZE - Plan.LIFT_DOOR) / 2
	local liftDoors: { Opening } = {}
	for i = 0, Plan.LIFTS_PER_BANK - 1 do
		local ya = ly0 + i * Plan.LIFT_PITCH + jamb
		table.insert(liftDoors, { ya, ya + Plan.LIFT_DOOR })
	end
	-- the lobby's north end: its back wall's outer face, or with endWall the north core wall's inner face, ly1
	local yEnd = if endWall then ly1 else ly1 + lw
	local side: { WallFace } = {
		{ axis = "y", a0 = ly0, a1 = yEnd, c0 = lx0 - lw, c1 = lx0 },
		{ axis = "y", a0 = ly0, a1 = yEnd, c0 = lx1, c1 = lx1 + lw },
	}
	local zBase = zFloor - D.FINISH_T
	local liftLeaves: { [Instance]: boolean } = {}
	for _, w in side do
		Walls.wall(lobby, "LobbyWall", w, zBase, zCeil, F.LobbyWall, openings(liftDoors))
		for _, o in liftDoors do
			local _, pair = Walls.door(
				lobby,
				"LiftDoor",
				"closed",
				w,
				o[1],
				o[2],
				zFloor,
				F.LiftDoorDark,
				{ leaves = 2, h = Plan.LIFT_DOOR_H, seam = Kit.Lifts.Seam }
			)
			for _, leaf in pair do
				liftLeaves[leaf] = true
			end
			-- the wall over the lift door's head, up to the opening's DOOR_H head: the wall's levels stay the
			-- house's, so its corners meet the back wall's
			Kit.box(
				lobby,
				"LobbyWall",
				w.c0,
				o[1],
				zFloor + Plan.LIFT_DOOR_H,
				w.c1,
				o[2],
				zFloor + Plan.DOOR_H,
				F.LiftHeadInfill
			)
		end
	end
	local back: WallFace = { axis = "x", a0 = lx0, a1 = lx1, c0 = ly1, c1 = ly1 + lw }
	local f = doors.fire
	local fireInLobby = f ~= nil and f.face == "lobby"
	if not endWall then
		Walls.wall(
			lobby,
			"LobbyBackWall",
			back,
			zBase,
			zCeil,
			F.LobbyWall,
			if f ~= nil and fireInLobby then openings({ { f[1], f[2] } }) else {}
		)
	end
	local fire: { Instance } = {}
	if f ~= nil then
		local _, pair = Walls.door(
			leaves,
			"FireDoor",
			"closed",
			if fireInLobby then back else faces[f.face],
			f[1],
			f[2],
			zFloor,
			F.FireDoor
		)
		fire = pair
	end
	-- the closed doors never open: cladding on the core walls
	for _, closed in { service, fire } do
		for _, leaf in closed do
			Kit.structural(leaf)
		end
	end
	Kit.box(lobby, "LobbyCeiling", lx0 - lw, ly0, zCeil, lx1 + lw, yEnd, zCeil + D.LOBBY_CEILING_T, F.LobbyWall)
	-- the hall's interior zone: a hidden box over the ceiling's footprint (the lift doors' wall openings included, so
	-- a camera in a doorway stays in the hall), floor to ceiling; no collision, touch, query, sound or shadow
	local zone = Kit.box(
		lobby,
		"LiftHallZone",
		lx0 - lw,
		ly0,
		zFloor,
		lx1 + lw,
		ly1,
		zCeil,
		P.Invisible,
		{ decor = true, CastShadow = false }
	)
	zone.CanQuery = false
	zone.AudioCanCollide = false
	Kit.interior(zone, Kit.Atmosphere.Interiors.Entries.LiftHall)
	for _, part in lobby:GetChildren() do
		if liftLeaves[part] ~= true then
			Kit.structural(part)
		end
	end
	-- a door spot over each lift door (Kit.LiftHall; a fitting, so after the lock): on the ceiling DOOR_SET out from
	-- the leaves' hall face (they stand on the wall's centre line), aimed at the floor DOOR_AIM out from that face
	for _, w in side do
		local out = if w.c0 < lx0 then 1 else -1
		local face = (w.c0 + w.c1) / 2 + out * D.LEAF_T / 2
		for _, o in liftDoors do
			local a = (o[1] + o[2]) / 2
			LH.spot(
				lobby,
				"LiftDoorSpot",
				Kit.world(face + out * LH.DOOR_SET, a, zFloor + LH.MOUNT_Z),
				Kit.world(face + out * LH.DOOR_AIM, a, zFloor)
			)
		end
	end
	-- the hall's look (Kit.LiftHall): the walls clad, the slat ceiling, the end wall's hanji panel and moon
	local hall = Instance.new("Model")
	hall.Name = "LiftHall"
	local locked: { Instance } = {}
	local function lock(list: { Instance })
		for _, p in list do
			table.insert(locked, p)
		end
	end
	local zTop = zCeil
	local R, fw = LH.REVEAL, D.LIFT_FRAME_W
	local L = Kit.Lifts
	local dp, cp = L.Display, L.CallPanel
	-- the side walls: each lift door in its architrave (LIFT_FRAME_W round it, up to its LIFT_DOOR_H head), its display
	-- over it and the bank's call panel between its first two doors, each in a reveal
	for _, sideWall in { { lx0, 1 }, { lx1, -1 } } do
		local holes: { Rect } = {}
		for _, o in liftDoors do
			table.insert(holes, { o[1] - fw - R, zFloor, o[2] + fw + R, zFloor + Plan.LIFT_DOOR_H + fw + R })
			table.insert(holes, { o[1] - R, zFloor + dp.z0 - R, o[2] + R, zFloor + dp.z0 + dp.h + R })
		end
		local y = (liftDoors[1][2] + liftDoors[2][1]) / 2
		table.insert(
			holes,
			{ y - cp.w / 2 - R, zFloor + cp.z - cp.h / 2 - R, y + cp.w / 2 + R, zFloor + cp.z + cp.h / 2 + R }
		)
		local before = #hall:GetChildren()
		cladWall(hall, "y", sideWall[1], sideWall[2], ly0, ly1, zFloor, zTop, holes)
		lock(table.move(hall:GetChildren(), before + 1, #hall:GetChildren(), 1, {}))
	end
	-- the south wall (the core's concrete, so with a backing, round the core door) and the back wall, between the side
	-- walls' cladding
	local a0, a1 = lx0 + LH.CLAD_D, lx1 - LH.CLAD_D
	local southHoles: { Rect } = {}
	for _, o in southDoors do
		table.insert(southHoles, { o[1] - R, zFloor, o[2] + R, zFloor + Plan.DOOR_H + R })
	end
	local before = #hall:GetChildren()
	cladWall(hall, "x", ly0, 1, a0, a1, zFloor, zTop, southHoles, true)
	-- the back wall: the fire door when it opens here, and the hanji panel from PANEL_Z0 to the ceiling (the cladding
	-- runs on under it, behind any console): over the console's span where the floor's lobby has one (Circulation's
	-- layout named in Kit.LiftHall.Console), else as wide as the lower layout's console, centred in the longest
	-- stretch of the back wall clear of the fire door
	local function consoleOf(level: string): Rect
		for _, piece in Circulation.lobbyPieces(level) do
			if piece.name == "console" then
				return piece.rect
			end
		end
		error("Core: Circulation.lobbyPieces(" .. level .. ") has no console")
	end
	local fireHole: Rect? = if f ~= nil and fireInLobby
		then { f[1] - R, zFloor, f[2] + R, zFloor + Plan.DOOR_H + R }
		else nil
	local p0: number, p1: number
	local layout = LH.Console[key]
	if layout ~= nil then
		local r = consoleOf(layout)
		p0, p1 = r[1], r[3]
	else
		local r = consoleOf(LH.CONSOLE_LOWER)
		local width = r[3] - r[1]
		local best = { a0, a1 }
		if fireHole ~= nil then
			best = if fireHole[1] - a0 >= a1 - fireHole[3] then { a0, fireHole[1] } else { fireHole[3], a1 }
		end
		assert(best[2] - best[1] >= width + 2 * R, "Core: no stretch of the back wall takes the hanji panel")
		local mid = (best[1] + best[2]) / 2
		p0, p1 = mid - width / 2, mid + width / 2
	end
	local backHoles = { { p0 - R, zFloor + LH.PANEL_Z0, p1 + R, zTop } }
	if fireHole ~= nil then
		table.insert(backHoles, fireHole)
	end
	cladWall(hall, "x", ly1, -1, a0, a1, zFloor, zTop, backHoles, endWall)
	lock(table.move(hall:GetChildren(), before + 1, #hall:GetChildren(), 1, {}))
	-- the ceiling, inside the walls' cladding
	local slats = slatCeiling(hall, { a0, ly0 + LH.CLAD_D, a1, ly1 - LH.CLAD_D }, zCeil)
	lock(slats)
	-- the moon on the MoonFloors
	lock(hanjiPanel(hall, p0, p1, ly1, -1, zFloor, table.find(LH.MoonFloors, key) ~= nil))
	for _, p in locked do
		Kit.structural(p)
	end
	leaves.Parent = m
	lobby.Parent = m
	hall.Parent = m
	flush(folder)
	-- the lobby floor in the hall's polished stone, running out through the core door's threshold (the south wall's
	-- depth) to the south face
	Surfaces.tileField(m, "LobbyFloor", { lx0, y0, lx1, ly1 }, zFloor, F.LiftHallFloor, seed, "rows", {}, false)
	if shape.runOut ~= nil then
		runOut(m, southDoors, shape.runOut, y0, zFloor, seed)
	end
	return m
end

return Core
