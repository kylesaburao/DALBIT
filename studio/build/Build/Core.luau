-- Core constructor: the core's board-formed outer walls on one floor with their doors, and
-- the lift lobby inside (dark stone walls and low ceiling with its dim fill, a polished pale stone
-- floor, graphite lift doors, a spot in a downlight disc on each lift door: Kit.LiftHall), with its
-- interior zone (Kit.Atmosphere.Interiors LiftHall). Structure, locked (Kit.structural): the walls,
-- the lift lobby, its zone, the lobby floor and the closed service-lift and fire doors; the core
-- door's pocket leaves and the lift doors' leaves (they open: ServerScriptService.DalbitLifts
-- switches their collision and each client slides them) and the spots' carriers and discs stay
-- editable.
-- Mirror of studio/build/Build/Core.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Walls = require(script.Parent.Walls)
local Surfaces = require(script.Parent.Surfaces)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Core = {}

-- One floor of the core. zFloor: finished floor; z0..z1: the outer walls' extent (into the
-- slabs above and below); bands: board bands for the outer walls (Walls.bands). doors:
--   south, north, west    lists of {a0, a1} openings in that outer face, DOOR_H high (the lift
--                         doors are LIFT_DOOR_H high, the lobby wall filling their openings over it)
--   service               {face = "west"/"north", a0, a1}: the service-lift door (closed)
--   fire                  {face = "lobby"/"north", a0, a1}: the fire-stair door (closed)
-- seed: lobby floor tone seed.
function Core.floor(folder, name, zFloor, z0, z1, bands, doors, seed)
	local m, flush = Kit.chunk(name)
	local x0, y0, x1, y1 = Plan.CORE[1], Plan.CORE[2], Plan.CORE[3], Plan.CORE[4]
	local t = Plan.CORE_WALL
	local zDoor = zFloor + Plan.DOOR_H
	local function openings(list)
		local out = {}
		for _, o in list do
			table.insert(out, { o[1], o[2], z0, zDoor })
		end
		return out
	end
	local faces = {
		south = { axis = "x", a0 = x0, a1 = x1, c0 = y0, c1 = y0 + t },
		north = { axis = "x", a0 = x0, a1 = x1, c0 = y1 - t, c1 = y1 },
		west = { axis = "y", a0 = y0 + t, a1 = y1 - t, c0 = x0, c1 = x0 + t },
		east = { axis = "y", a0 = y0 + t, a1 = y1 - t, c0 = x1 - t, c1 = x1 },
	}
	local walls = Instance.new("Model")
	walls.Name = "Walls"
	for face, w in faces do
		local list = table.clone(doors[face] or {})
		if doors.service.face == face then
			table.insert(list, { doors.service[1], doors.service[2] })
		end
		if doors.fire.face == face then
			table.insert(list, { doors.fire[1], doors.fire[2] })
		end
		Walls.wall(walls, "Wall_" .. face, w, z0, z1, P.Concrete, openings(list), bands)
	end
	walls.Parent = m
	-- core door: brass leaves slid into the south wall
	local leaves = Instance.new("Model")
	leaves.Name = "Doors"
	for _, o in doors.south or {} do
		Walls.door(leaves, "CoreDoorLeaf", "pocket", faces.south, o[1], o[2], zFloor, F.CoreDoor)
	end
	local s = doors.service
	local _, service = Walls.door(leaves, "ServiceLiftDoor", "closed", faces[s.face], s[1], s[2], zFloor, F.ServiceDoor,
		{ leaves = 2 })
	-- lift lobby: side walls with the lift doors, back wall, floor, ceiling
	local lx0, ly0, lx1, ly1 = Plan.LOBBY[1], Plan.LOBBY[2], Plan.LOBBY[3], Plan.LOBBY[4]
	local lw = Plan.LOBBY_WALL
	local zCeil = zFloor + Plan.LOBBY_H
	local lobby = Instance.new("Model")
	lobby.Name = "LiftLobby"
	local jamb = (Plan.LIFT_SIZE - Plan.LIFT_DOOR) / 2
	local liftDoors = {}
	for i = 0, Plan.LIFTS_PER_BANK - 1 do
		local ya = ly0 + i * Plan.LIFT_PITCH + jamb
		table.insert(liftDoors, { ya, ya + Plan.LIFT_DOOR })
	end
	local side = {
		{ axis = "y", a0 = ly0, a1 = ly1 + lw, c0 = lx0 - lw, c1 = lx0 },
		{ axis = "y", a0 = ly0, a1 = ly1 + lw, c0 = lx1, c1 = lx1 + lw },
	}
	local zBase = zFloor - D.FINISH_T
	local liftLeaves = {}
	for i, w in side do
		Walls.wall(lobby, "LobbyWall", w, zBase, zCeil, F.LobbyWall, openings(liftDoors))
		for _, o in liftDoors do
			local _, pair = Walls.door(lobby, "LiftDoor", "closed", w, o[1], o[2], zFloor, F.LiftDoorDark,
				{ leaves = 2, h = Plan.LIFT_DOOR_H })
			for _, leaf in pair do
				liftLeaves[leaf] = true
			end
			-- the wall over the lift door's head, up to the opening's DOOR_H head: the wall's levels stay the
			-- house's, so its corners meet the back wall's
			Kit.box(lobby, "LobbyWall", w.c0, o[1], zFloor + Plan.LIFT_DOOR_H, w.c1, o[2], zFloor + Plan.DOOR_H,
				F.LiftHeadInfill)
		end
	end
	local back = { axis = "x", a0 = lx0, a1 = lx1, c0 = ly1, c1 = ly1 + lw }
	local f = doors.fire
	Walls.wall(lobby, "LobbyBackWall", back, zBase, zCeil, F.LobbyWall,
		f.face == "lobby" and openings({ { f[1], f[2] } }) or {})
	local _, fire = Walls.door(leaves, "FireDoor", "closed", f.face == "lobby" and back or faces[f.face], f[1], f[2],
		zFloor, F.FireDoor)
	-- the closed doors never open: cladding on the core walls
	for _, closed in { service, fire } do
		for _, leaf in closed do
			Kit.structural(leaf)
		end
	end
	local ceiling = Kit.box(lobby, "LobbyCeiling", lx0 - lw, ly0, zCeil, lx1 + lw, ly1 + lw, zCeil + D.LOBBY_CEILING_T,
		F.LobbyWall)
	Kit.light(ceiling, "LiftHallFill")
	-- the hall's interior zone: a hidden box over the ceiling's footprint (the lift doors' wall openings included, so
	-- a camera in a doorway stays in the hall), floor to ceiling; no collision, touch, query, sound or shadow
	local zone = Kit.box(lobby, "LiftHallZone", lx0 - lw, ly0, zFloor, lx1 + lw, ly1, zCeil, P.Invisible,
		{ decor = true, CastShadow = false })
	zone.CanQuery = false
	zone.AudioCanCollide = false
	Kit.interior(zone, Kit.Atmosphere.Interiors.Entries.LiftHall)
	for _, part in lobby:GetChildren() do
		if not liftLeaves[part] then
			Kit.structural(part)
		end
	end
	-- a door spot over each lift door (Kit.LiftHall; a fitting, so after the lock): on the ceiling DOOR_SET out from
	-- the leaves' hall face (they stand on the wall's centre line), aimed at the floor DOOR_AIM out from that face
	local LH = Kit.LiftHall
	for _, w in side do
		local out = w.c0 < lx0 and 1 or -1
		local face = (w.c0 + w.c1) / 2 + out * D.LEAF_T / 2
		for _, o in liftDoors do
			local a = (o[1] + o[2]) / 2
			LH.spot(lobby, "LiftDoorSpot", Kit.world(face + out * LH.DOOR_SET, a, zFloor + LH.MOUNT_Z),
				Kit.world(face + out * LH.DOOR_AIM, a, zFloor))
		end
	end
	leaves.Parent = m
	lobby.Parent = m
	flush(folder)
	-- the lobby floor in the hall's polished stone, running out through the core door's threshold (the south wall's
	-- depth) to the south face
	Surfaces.tileField(m, "LobbyFloor", { lx0, y0, lx1, ly1 }, zFloor, F.LiftHallFloor, seed, "rows", {}, false)
	return m
end

return Core
