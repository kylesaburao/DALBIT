--!strict
-- HWA lower's rooms, open floor, nook and extras (split from Build/init): zones Lower.Rooms, Lower.HwaOpen,
-- Lower.Nook and Lower.HwaExtras, and the room layouts the detail and the props read. Owned by the Build's owner
-- (studio/build).
--   ZonesLowerHwa.zones: Common.Registry          its part of Build.ZONES; Build/init merges it
--   ZonesLowerHwa.restroomRoom()                  the west room left for the restroom pair (its Luau index)
--   ZonesLowerHwa.northRoomGaps(i)                north room i's screen gaps
--   ZonesLowerHwa.platformSides(), onPlatform(q)  the floor-seating platform's open sides, and whether q is on it
--   ZonesLowerHwa.HWA_SHELVING, hwaShelves(), shelvingTop()   the nook's shelving: its finishes, runs and top
-- ModuleScript at ServerStorage.DalbitBuild.Build.ZonesLowerHwa. Mirror of studio/build/Build/ZonesLowerHwa.luau in the project
-- folder.
local Kit = require("../Kit")
local Circulation = require("./Circulation")
local Fitout = require("./Fitout")
local Furniture = require("./Furniture")
local Props = require("./Props")
local Common = require("./Common")
local ZonesLowerBars = require("./ZonesLowerBars")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local F, Tables, zL, FACING, ROOM_SEATS, HWA_CHAIR, HWA_TABLE, HWA_SOBAN, WEST_SOBAN, HWA_CUSHION, HWA_DOWNLIGHT_FINISH, square =
	Common.F,
	Common.Tables,
	Common.zL,
	Common.FACING,
	Common.ROOM_SEATS,
	Common.HWA_CHAIR,
	Common.HWA_TABLE,
	Common.HWA_SOBAN,
	Common.WEST_SOBAN,
	Common.HWA_CUSHION,
	Common.HWA_DOWNLIGHT_FINISH,
	Common.square
local HWA_LOUNGE, NOOK_CHAIR, HWA_LOW_TABLE =
	ZonesLowerBars.HWA_LOUNGE, ZonesLowerBars.NOOK_CHAIR, ZonesLowerBars.HWA_LOW_TABLE

type Rect = Common.Rect
type Vitrine = Common.Vitrine

local Zones: Common.Registry = { Lower = {} }

-- An HWA lower grill table (phase 5c2) centred on t {x, y} on the lower floor, long axis north-south when rot: 4 Korean
-- modern chairs, the detailed table and hood, the hood on a rod from the ceiling, with the seating response.
local function hwaGrillTable(f: Instance, t: Common.Centre, rot: boolean)
	Furniture.grillTable(f, "GrillTable_" .. t[1] .. "_" .. t[2], t[1], t[2], zL, {
		rot = rot,
		seats = ROOM_SEATS,
		cover = "hood",
		zRaft = Plan.Z_LOWER_CEIL,
		seatResponse = true,
		chairFinish = F.LowerSeat,
		chairKind = "korean",
		chairF = HWA_CHAIR,
		detail = HWA_TABLE,
		hood = "detailed",
	})
end

-- The west room left unfurnished for the 5c3 restroom pair (Plan.WEST_RESTROOM_ROOM, 0-based): its Luau index.
local function restroomRoom()
	return Plan.WEST_RESTROOM_ROOM + 1
end

-- North room i's walk-in gaps along its front, in order: its screen door and any second one (NORTH_ROOM_EXTRA_TABLES,
-- whose first field is the 0-based room index).
local function northRoomGaps(i)
	local gaps = { Plan.NORTH_SCREEN_DOORS[i] }
	for k, e in Plan.NORTH_ROOM_EXTRA_TABLES do
		if e[1] + 1 == i then
			table.insert(gaps, Plan.NORTH_EXTRA_SCREEN_DOORS[k])
		end
	end
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	return gaps
end

-- The floor-seating platform's room (A16) and the sides of WEST_PLATFORM that stand off its walls (open, stepped).
local function platformSides()
	local room, pl, rw = Plan.WEST_ROOMS[Plan.WEST_PLATFORM_ROOM + 1], Plan.WEST_PLATFORM, Plan.ROOM_WALL
	return {
		W = pl[1] > Plan.LOWER_WALL[2] or nil,
		E = pl[3] < Plan.WEST_ROOM_X - rw or nil,
		S = pl[2] > room[1] + rw or nil,
		N = pl[4] < room[2] - rw or nil,
	}
end

-- Rect q lies on the platform (in WEST_PLATFORM's plan rect).
local function onPlatform(q)
	local pl = Plan.WEST_PLATFORM
	return q[1] >= pl[1] and q[2] >= pl[2] and q[3] <= pl[3] and q[4] <= pl[4]
end

-- The Kit.Party room whose front a door plate's plan reserve q stands on (Plan.NORTH_DOOR_PLATES, WEST_DOOR_PLATES:
-- x0, y0, x1, y1, face): the room's rect edge toward the corridor (its `out`) is the reserve's back, and the reserve
-- lies along that edge within the rect. Returns the room, the plan axis its front runs along, `out` (+1/-1 across
-- it), the front's corridor face across it, the reserve's span a0..a1 along it and the room rect's r0..r1 along it.
local function doorPlateRoom(q: { number })
	for _, room in Kit.Party.Rooms do
		local r, o = room.rect, room.out
		local axis = o[2] ~= 0 and "x" or "y"
		local k = axis == "x" and 2 or 1 -- a rect's index of the coordinate across the front; 3 - k along it
		local j, out = 3 - k, o[1] + o[2]
		local front = out < 0 and r[k] or r[k + 2]
		local back = out < 0 and q[k + 2] or q[k]
		if math.abs(back - front) < 1e-6 and q[j] >= r[j] and q[j + 2] <= r[j + 2] then
			return room, axis, out, front, q[j], q[j + 2], r[j], r[j + 2]
		end
	end
	error(string.format("doorPlateRoom: no room's front under the door plate %s", table.concat(q, ", ")))
end

-- Private rooms (F20, E3, A16, A17): in every room but the restroom room (left empty, its front open) the grill
-- tables (hwaGrillTable); the screens in each front (Fitout.screenFrontGaps with kumiko, north room 4 with its
-- second gap), up to DOOR_H under the shell's head panel; a sideboard on each back wall (ROOM_SIDEBOARDS), a
-- byeongpung behind each west-room table and the soban (BYEONGPUNG), a coat rack by each walk-in gap
-- (ROOM_COAT_RACKS). West room 2's floor seating: the raised platform (structure, locked, its own chunk first),
-- then the soban with its grill, its 4 floor cushions facing it, its detailed hood on a rod from the ceiling hung as
-- over a table (from the soban's own floor, Fitout.sobanGeometry) and the seating response, all in one model. Each
-- furnished room's hidden downlight, and one more over north room 4's bay past column B3 (ROOM_DOWNLIGHTS,
-- Kit.Light.RoomDown; fittings, unlocked), as HWA's. Each booked room's brass door plates (NORTH_DOOR_PLATES,
-- WEST_DOOR_PLATES; below).
function Zones.Lower.Rooms(f)
	for _, set in { { tables = Tables.northRooms(), rot = false }, { tables = Tables.westRooms(), rot = true } } do
		for _, t in set.tables do
			hwaGrillTable(f, t, set.rot)
		end
	end
	local rw, ri, zDoor = Plan.ROOM_WALL, Plan.ROOM_OPEN_INSET, zL + Plan.DOOR_H
	local screen = { kumiko = F.ScreenFrame }
	for i, r in Plan.NORTH_ROOMS do
		local m, flush = Kit.chunk("NorthRoom" .. i .. "_Screens")
		Fitout.screenFrontGaps(
			m,
			"x",
			r[1] + ri,
			r[2] - ri,
			northRoomGaps(i),
			Plan.NORTH_ROOM_Y + rw / 2,
			1,
			r[1] + rw,
			r[2] - rw,
			zL,
			zDoor,
			screen
		)
		flush(f)
	end
	for i, r in Plan.WEST_ROOMS do
		if i ~= restroomRoom() then
			local m, flush = Kit.chunk("WestRoom" .. i .. "_Screens")
			Fitout.screenFrontGaps(
				m,
				"y",
				r[1] + ri,
				r[2] - ri,
				{ Plan.WEST_SCREEN_DOORS[i] },
				Plan.WEST_ROOM_X - rw / 2,
				-1,
				r[1] + rw,
				r[2] - rw,
				zL,
				zDoor,
				screen
			)
			flush(f)
		end
	end
	-- the floor seating
	local m, flush = Kit.chunk("Platform")
	local zP = Fitout.platform(
		m,
		Plan.WEST_PLATFORM,
		zL,
		Plan.WEST_PLATFORM_RISE,
		{ kick = F.HwaPiping, riser = F.RoomWall, deck = P.Oak, nosing = F.HwaTrim },
		{ open = platformSides() }
	)
	flush(f)
	m, flush = Kit.chunk(WEST_SOBAN)
	local g = Fitout.soban(m, Plan.WEST_SOBAN, zP, HWA_SOBAN, { grill = true })
	for _, c in Plan.WEST_PLATFORM_CUSHIONS do
		Fitout.floorCushion(m, c[1], c[2], c[1] > g.cx and FACING.W or FACING.E, zP, HWA_CUSHION)
	end
	Furniture.hood(m, g.cx, g.cy, g.hoodR, g.zU - Plan.TABLE_TOP_Z, Plan.Z_LOWER_CEIL, true)
	Furniture.seatResponse(m, g)
	flush(f)
	-- the rooms' dressing, against their back walls and inside their screens
	local case = { frame = F.LowerSeat, top = F.HwaTop, body = F.LowerSeat, trim = F.HwaTrim, pull = F.HwaTrim }
	for _, r in Plan.ROOM_SIDEBOARDS do
		m, flush = Kit.chunk("Sideboard_" .. r[1] .. "_" .. r[2])
		Fitout.sideboard(m, r, r[1] > Plan.LOWER_WALL[2] and "N" or "W", zL, zL + D.SIDEBOARD_H, case, { legs = true })
		flush(f)
	end
	for _, r in Plan.BYEONGPUNG do
		m, flush = Kit.chunk("Byeongpung_" .. r[1] .. "_" .. r[2])
		Fitout.byeongpung(m, r, "W", onPlatform(r) and zP or zL, { frame = F.ScreenFrame, panel = F.Upholstery })
		flush(f)
	end
	for _, r in Plan.ROOM_COAT_RACKS do
		m, flush = Kit.chunk("CoatRack_" .. r[1] .. "_" .. r[2])
		Fitout.coatRack(m, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, zL, case)
		flush(f)
	end
	-- each room's hidden downlight and the split room's second bay's (item 25), as HWA's (Fitout.downlight) flush under
	-- the ceiling, in RoomDown
	m, flush = Kit.chunk("RoomDown")
	for _, c in Plan.ROOM_DOWNLIGHTS do
		local light = Instance.new("Model")
		light.Name = "Downlight_" .. c[1] .. "_" .. c[2]
		Fitout.downlight(light, c[1], c[2], Plan.Z_LOWER_CEIL, HWA_DOWNLIGHT_FINISH, "RoomDown")
		light.Parent = m
	end
	flush(f)
	-- the door plates (brief 29; DECISIONS b29-plates-2 and -5): a blank one-line house sign plate (Circulation.plate,
	-- plateHeight at SIGN_LINE, in SignPlate brass) over each plan reserve's span, centred PLAQUE_Z up, standing toward
	-- the corridor; its back on the wall's corridor face where the span is on a wall stub (north room 1's), on the
	-- screen frame's corridor face where it is in the room's screened opening (the frames, MULLION deep, stand on the
	-- wall's centre line inside the wall line). Each is tagged Kit.Party.Plate.Tag with its room's id in
	-- Plate.RoomAttribute, where HostDesk writes the booker's name
	m, flush = Kit.chunk("DoorPlates")
	local Q, h = Kit.Party.Plate, Circulation.plateHeight(1, D.SIGN_LINE)
	for _, set in { Plan.NORTH_DOOR_PLATES, Plan.WEST_DOOR_PLATES } do
		for _, plates in set do
			for _, q in plates do
				local room, axis, out, c, a0, a1, r0, r1 = doorPlateRoom(q)
				if a0 >= r0 + ri and a1 <= r1 - ri then
					c -= out * (rw - D.MULLION) / 2
				end
				local p = Circulation.plate(m, "DoorPlate", axis, a0, a1, c, out, zL + D.PLAQUE_Z, h)
				p:SetAttribute(Q.RoomAttribute, room.id)
				p:AddTag(Q.Tag)
			end
		end
	end
	flush(f)
end

-- HWA lower's open floor (phase 5c2): the two 4-seat grill tables (HWA_OPEN_TABLES), long axis east-west, as the
-- private rooms' (hwaGrillTable).
function Zones.Lower.HwaOpen(f)
	for _, t in Tables.hwaOpen() do
		hwaGrillTable(f, t, false)
	end
end

-- HWA lower's casework, planters and screens (phase 5c2): the lit cases (walnut, the aging cabinet with a salt-brick
-- back; the fridges matte black), the planters (walnut, a brass lip), the slatted screens and the wall shelving.
local HWA_CASE = { frame = F.LowerSeat, back = F.LowerSeat, glass = P.Glass, shelf = F.LowerSeat, glow = P.Glow }
local AGING_CASE = { frame = F.LowerSeat, back = F.SaltBrick, glass = P.Glass, glow = P.Glow }
local HWA_FRIDGE = { frame = P.Hood, back = P.Hood, glass = P.Glass, shelf = P.Stainless, glow = P.Glow }
local HWA_PLANTER = { box = F.LowerSeat, lip = F.HwaTrim, soil = P.Bark }
local HWA_SLATS = { plinth = F.HwaPiping, frame = F.ScreenFrame, slat = F.ScreenFrame }
local HWA_SHELVING = { frame = F.LowerSeat, board = F.LowerSeat }

-- The tree in HWA planter i (Fitout.tree's spec): UMBRA's slim angular tree, HWA_TREE_H high.
local function hwaTree(i)
	return {
		height = D.HWA_TREE_H,
		trunk = D.PLANTER_TREE_TRUNK,
		stems = D.PLANTER_TREE_STEMS,
		levels = D.PLANTER_TREE_LEVELS,
		lean = D.UMBRA_TREE_LEAN,
		kink = D.UMBRA_TREE_KINK,
		branch = D.UMBRA_TREE_BRANCH,
		branchLen = D.UMBRA_TREE_BRANCH_LEN,
		taper = D.PLANTER_TREE_TAPER,
		seed = D.HWA_TREE_SEED + i,
		finish = P.Bark,
		collideBelow = zL + Plan.AVATAR_H,
		foliage = { finish = P.Foliage, size = D.UMBRA_FOLIAGE },
	}
end

-- A thin plan rect's centre plane: its run axis ("x" or "y"), its ends along it and its centre across it.
local function centrePlane(r: Rect): (string, number, number, number)
	if r[3] - r[1] >= r[4] - r[2] then
		return "x", r[1], r[3], (r[2] + r[4]) / 2
	end
	return "y", r[2], r[4], (r[1] + r[3]) / 2
end

-- HWA_SHELVES as wall runs, each {axis, a0, a1, c (the wall face), out (into the room)}: a run whose low edge is
-- on the perimeter wall's face stands out from it; the others stand out from their far edge (a room wall).
local function hwaShelves()
	local wi, out = Plan.LOWER_WALL[2], {}
	for _, r in Plan.HWA_SHELVES do
		local axis, a0, a1 = centrePlane(r)
		local lo = axis == "x" and r[2] or r[1]
		local hi = axis == "x" and r[4] or r[3]
		local onWall = lo == wi
		table.insert(out, { axis = axis, a0 = a0, a1 = a1, c = onWall and lo or hi, out = onWall and 1 or -1 })
	end
	return out
end

-- The HWA shelving's height: up to the door head, under the ceiling coves.
local function shelvingTop()
	return zL + Plan.DOOR_H
end

-- An HWA planter box's half side: its HWA_PLANTER square less the lip's RECESS (Fitout.planter), so the lip stays on
-- the registered square and neighbouring planters' lips meet flush.
local function planterHalf()
	return Plan.HWA_PLANTER / 2 - D.RECESS
end

-- The UMBRA-door nook (phase 5c2, item 9) on the bar-lounge wall's HWA face: the reading corner at NOOK_READING (two
-- wing chairs in cognac leather facing each other across a small square side table, a floor lamp between the table
-- and the wall), the rug before the door over NOOK_RUG, the lit glass case north of the door and the plant group (three
-- planters) south of it (NOOK_DISPLAYS), the waiting bench (NOOK_BENCH: lift seats, an arm at each end), the picture
-- light over the bookcase door, and a warm Glow leak line up each jamb in the reveal in front of the leaf (no light).
function Zones.Lower.Nook(f)
	local ix, ud = Plan.INT_X, Plan.UMBRA_DOOR
	local m, flush = Kit.chunk("ReadingNook")
	local nx, ny = Plan.NOOK_READING[1], Plan.NOOK_READING[2]
	local co = Plan.CLUB_CHAIR_OFF
	for _, s in { { ny + co, "N" }, { ny - co, "S" } } do
		local chair = Instance.new("Model")
		chair.Name = "WingChair_" .. s[2]
		Fitout.loungeChair(
			chair,
			square(nx, s[1], Plan.CLUB_CHAIR_HALF),
			s[2],
			zL,
			zL + Plan.SEAT_Z,
			zL + D.NOOK_WING_H,
			NOOK_CHAIR,
			{ shape = "wing", seatD = D.CLUB_SEAT_D, tuft = true, throw = true }
		)
		chair.Parent = m
	end
	local b = D.FLOOR_LAMP_BASE / 2
	Fitout.loungeTable(m, square(nx - b, ny, D.NOOK_SIDE_HALF), zL, zL + Plan.LOUNGE_TABLE_H, F.HwaTop, HWA_LOW_TABLE)
	Fitout.floorLamp(
		m,
		nx + Plan.CLUB_TABLE_HALF - b,
		ny,
		zL,
		{ frame = F.HwaPiping, trim = F.HwaTrim, shade = F.Upholstery }
	)
	flush(f)
	m, flush = Kit.chunk("NookRug")
	local rr = Plan.NOOK_RUG
	Fitout.rug(
		m,
		{ (rr[3] - rr[1]) / 2, (rr[4] - rr[2]) / 2 },
		zL,
		{ field = F.HwaSeat, band = F.Upholstery, line = F.HwaTrim }
	)
	Fitout.place(m, (rr[1] + rr[3]) / 2, (rr[2] + rr[4]) / 2, 0)
	flush(f)
	m, flush = Kit.chunk("NookCase")
	Fitout.vitrine(m, Plan.NOOK_DISPLAYS[1], "E", zL, zL + D.VITRINE_H, HWA_CASE, nil, { shelves = D.FRIDGE_SHELVES })
	flush(f)
	local pots = Props.row(Plan.NOOK_DISPLAYS[2], math.round(Plan.NOOK_DISPLAY_L / Plan.HWA_PLANTER))
	for i, p in pots do
		m, flush = Kit.chunk("NookPlanter_" .. i)
		Fitout.planter(m, square(p[1], p[2], planterHalf()), zL, HWA_PLANTER, hwaTree(#Plan.HWA_PLANTERS + i))
		flush(f)
	end
	m, flush = Kit.chunk("NookBench")
	local nb = Plan.NOOK_BENCH
	Fitout.loungeBanquette(m, nb, FACING.W, zL, math.round((nb[4] - nb[2]) / Plan.SEAT_PITCH), HWA_LOUNGE, {
		backD = D.SOFA_BACK_T,
		backH = Plan.LOUNGE_SOFA_H,
		lo = "arm",
		hi = "arm",
		liftSeat = F.HwaTrim,
		tuft = true,
	})
	flush(f)
	m, flush = Kit.chunk("BookcaseHint")
	Fitout.pictureLight(
		m,
		"y",
		(ud[1] + ud[2]) / 2,
		ix,
		-1,
		zL + Plan.DOOR_H + D.PICTURE_PLATE,
		{ frame = F.HwaTrim, glow = P.Glow }
	)
	local t = D.DIFFUSER_T
	for _, y in { { ud[1], ud[1] + t }, { ud[2] - t, ud[2] } } do
		Kit.box(
			m,
			"LeakLine",
			ix,
			y[1],
			zL,
			ix + D.LEAF_T,
			y[2],
			zL + Plan.DOOR_H,
			P.Glow,
			{ decor = true, CastShadow = false }
		)
	end
	flush(f)
end

-- The E6 floor inlay at the stair foot (HWA_INLAY), INLAY_T on the floor: an HwaTrim ring INLAY_RING wide round
-- it; inside, whole INLAY_TILE tiles in a checker of the dark stone a TONE either way; at its centre the logo plate
-- INLAY_PLATE square in its own ring, "화 HWA" in brass on its top, upright to guests coming down the stair.
local function hwaInlay(m)
	local r, w = Plan.HWA_INLAY, D.INLAY_RING
	local z1 = zL + D.INLAY_T
	local o = { decor = true }
	Kit.trimRect(m, "InlayRing", r, zL, z1, w, F.HwaTrim, o)
	local x0, y0 = r[1] + w, r[2] + w
	local n = math.round((r[3] - r[1] - 2 * w) / D.INLAY_TILE)
	local s = (r[3] - r[1] - 2 * w) / n
	local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local hole = D.INLAY_PLATE / 2 + w
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local q = { x0 + i * s, y0 + j * s, x0 + (i + 1) * s, y0 + (j + 1) * s }
			local inside = q[1] >= cx - hole and q[3] <= cx + hole and q[2] >= cy - hole and q[4] <= cy + hole
			if not inside then
				local tone = (i + j) % 2 == 0 and D.TONE or -D.TONE
				Kit.box(
					m,
					"InlayTile",
					q[1],
					q[2],
					zL,
					q[3],
					q[4],
					z1,
					P.BlackStone,
					{ decor = true, color = Kit.tone(P.BlackStone[2], tone) }
				)
			end
		end
	end
	Kit.trimRect(m, "InlayPlateRing", square(cx, cy, hole), zL, z1, w, F.HwaTrim, o)
	local plate =
		Kit.box(m, "InlayPlate", cx - hole + w, cy - hole + w, zL, cx + hole - w, cy + hole - w, z1, P.BlackStone, o)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = D.WORDMARK_PPS
	gui.LightInfluence = D.WORDMARK_LIGHT
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = "화 HWA"
	label.Font = D.SIGN_FONT
	label.TextSize = D.INLAY_TEXT * D.WORDMARK_PPS
	label.TextColor3 = F.HwaTrim[2]
	-- a Top-face SurfaceGui on an unturned part reads with its top toward plan west; guests come down the stair
	-- heading plan north (the flights run north to the stair foot), so the lettering turns a right angle clockwise
	label.Rotation = 90
	label.Parent = gui
	gui.Parent = plate
end

-- The aging cabinet's salt-brick wall (SaltBrick): courses SALT_BRICK_H high (as many whole courses as fit, sized to
-- fill) across the inside L (Fitout.vitrineLayout) from its floor to its top, laid in running bond (every other course
-- starts with a half brick) SALT_BRICK_L long, SALT_BRICK_D proud of the back panel, each brick a TILE_TONE either way.
local function saltBricks(m: Instance, back: string, L: Vitrine)
	local q = L.rect
	local alongX = back == "N" or back == "S"
	local a0, a1 = alongX and q[1] or q[2], alongX and q[3] or q[4]
	local face = ({ S = q[2], N = q[4], W = q[1], E = q[3] })[back]
	local out = (back == "S" or back == "W") and 1 or -1
	local rows = math.floor((L.zTop - L.zFloor) / D.SALT_BRICK_H)
	local h = (L.zTop - L.zFloor) / rows
	local n = math.round((a1 - a0) / D.SALT_BRICK_L)
	local bl = (a1 - a0) / n
	for k = 0, rows - 1 do
		local z = L.zFloor + k * h
		local shift = k % 2 * bl / 2
		for j = 0, n do
			local b0, b1 = math.max(a0, a0 + j * bl - shift), math.min(a1, a0 + (j + 1) * bl - shift)
			if b1 > b0 then
				local tone = Props.alternate(j + k) * D.TILE_TONE
				Fitout.offFace(
					m,
					"SaltBrick",
					alongX and "x" or "y",
					b0,
					b1,
					face,
					out,
					0,
					D.SALT_BRICK_D,
					z,
					z + h,
					F.SaltBrick,
					{ color = Kit.tone(F.SaltBrick[2], tone) }
				)
			end
		end
	end
end

-- HWA lower's extras (phase 5c2, furniture-design §3.6): the E6 inlay at the stair foot (floor: structure, its own
-- chunk first); the lit dry-aging cabinet (AGING_CABINET: hanging rails, a salt-brick back) and the lit soju fridge
-- (SOJU_FRIDGE) on the core's south face, the kimchi fridge (KIMCHI_FRIDGE), each against the wall behind its approach; the slatted screens (HWA_SCREENS)
-- up to the door head; the planters with their trees (HWA_PLANTERS); the wall shelving (HWA_SHELVES, the two in the
-- A1 pocket meeting in its corner: one height, one board step).
function Zones.Lower.HwaExtras(f)
	local m, flush = Kit.chunk("Inlay")
	hwaInlay(m)
	Kit.structural(m)
	flush(f)
	m, flush = Kit.chunk("AgingCabinet")
	local ac = Plan.AGING_CABINET
	local L = Fitout.vitrine(m, ac, "N", zL, zL + D.VITRINE_H, AGING_CASE, nil, { rails = D.AGING_RAILS })
	saltBricks(m, "N", L)
	flush(f)
	for _, c in { { "SojuFridge", Plan.SOJU_FRIDGE, "N" }, { "KimchiFridge", Plan.KIMCHI_FRIDGE, "E" } } do
		m, flush = Kit.chunk(c[1])
		Fitout.vitrine(m, c[2], c[3], zL, zL + D.VITRINE_H, HWA_FRIDGE, nil, { shelves = D.FRIDGE_SHELVES })
		flush(f)
	end
	for i, r in Plan.HWA_SCREENS do
		m, flush = Kit.chunk("SlatScreen_" .. i)
		local axis, a0, a1, c = centrePlane(r)
		Fitout.slatScreen(m, axis, a0, a1, c, zL, zL + Plan.DOOR_H, HWA_SLATS)
		flush(f)
	end
	for i, c in Plan.HWA_PLANTERS do
		m, flush = Kit.chunk("Planter_" .. i)
		Fitout.planter(m, square(c[1], c[2], planterHalf()), zL, HWA_PLANTER, hwaTree(i))
		flush(f)
	end
	for i, s in hwaShelves() do
		m, flush = Kit.chunk("Shelving_" .. i)
		Fitout.wallShelves(
			m,
			s.axis,
			s.a0,
			s.a1,
			s.c,
			s.out,
			zL,
			shelvingTop(),
			HWA_SHELVING,
			{ depth = Plan.HWA_SHELF_D }
		)
		flush(f)
	end
end

return {
	zones = Zones,
	restroomRoom = restroomRoom,
	northRoomGaps = northRoomGaps,
	platformSides = platformSides,
	onPlatform = onPlatform,
	HWA_SHELVING = HWA_SHELVING,
	hwaShelves = hwaShelves,
	shelvingTop = shelvingTop,
}
