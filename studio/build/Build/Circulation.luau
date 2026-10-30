-- Restrooms, lift lobbies and the stair (phase 5c3): the restroom pair on each floor, the lobby pieces
-- (J2), the stair's detail (J3) and the house's signs (restrooms.md §4-§6).
-- Every size comes from Kit.Detail, every finish from Kit.Finish, positions from Plan. The pure functions
-- (Circulation.rooms, fit, lobbyPieces, guardRuns, capRuns, runs, stallPanels) build nothing, so the offline
-- joint test (studio/gates/tests/circulation_joints_test.luau) plans and audits the same geometry.
-- Locks (the 5s rule): the block shells, walls, linings, ceilings, thresholds, door casings, the main block's cap,
-- the lift-door architraves, the stair's cap rail and nosings are structure (Kit.structural); door leaves, stalls,
-- vanities, basins, taps, mirrors, downlights, WCs, accessories, lobby furniture, the pendant and signs stay unlocked.
-- Mirror of studio/build/Build/Circulation.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Walls = require(script.Parent.Walls)
local Fitout = require(script.Parent.Fitout)
local Stair = require(script.Parent.Stair)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Circulation = {}

local TURN = 2 * math.pi -- a full turn, in radians
local DECOR = { decor = true }
-- the plan yaw of a piece facing toward a side
local FACING = Fitout.FACING

-- Sign texts (restrooms.md §5, the user's answers in brief 08 item 23): Korean and English on their own lines,
-- words split by spaces (never a middle dot), nothing names UMBRA, ECLIPSE in English only.
local function floorName(n)
	return string.format("%d층", n)
end
local FLOOR_LOWER, FLOOR_MAIN = floorName(D.FLOOR_NUMBER_LOWER), floorName(D.FLOOR_NUMBER_MAIN)
local LOWER_VENUES = FLOOR_LOWER .. "  화 HWA  ECLIPSE"
local MAIN_VENUES = FLOOR_MAIN .. "  화 HWA"
local TEXT = {
	men = "남자 화장실\nMEN",
	women = "여자 화장실\nWOMEN",
	directory = "달빛 DALBIT\n" .. MAIN_VENUES .. "\n" .. LOWER_VENUES,
	stairTop = "아래층\nDOWN\n" .. LOWER_VENUES,
	stairFoot = "위층\nUP\n" .. MAIN_VENUES,
	fireStair = "비상계단\nFIRE STAIR",
	exit = "비상구 EXIT",
	staff = "직원 전용\nSTAFF ONLY",
	hwa = "화\nHWA",
}

local function zFloorOf(level)
	return level == "main" and Plan.Z_MAIN or Plan.Z_LOWER
end

local function lineCount(s)
	local _, n = string.gsub(s, "\n", "")
	return n + 1
end

-- ---------------------------------------------------------------- pure geometry (mirrors render_plan.py)

-- The pair on a level (render_plan's _rr_rooms): { { key = "S" | "N", room = {x0, y0, x1, y1} (inside the walls),
-- door = {a0, a1} along y in the block's east wall } }, south room first. Doors sit on whole studs at the shared
-- wall's side.
function Circulation.rooms(level)
	local b = level == "main" and Plan.RR_BLOCK_MAIN or Plan.RR_BLOCK_LOWER
	local x0, y0, x1, y1 = b[1], b[2], b[3], b[4]
	local t = Plan.RR_WALL
	local ym = (y0 + y1) / 2
	local ix0 = x0 + (level == "main" and t or 0) -- the lower block's west wall is the perimeter wall
	local s = { ix0, y0 + t, x1 - t, ym - t / 2 }
	local n = { ix0, ym + t / 2, x1 - t, y1 - t }
	local sa, na = math.floor(s[4] - Plan.RR_DOOR), math.ceil(n[2])
	return {
		{ key = "S", room = s, door = { sa, sa + Plan.RR_DOOR } },
		{ key = "N", room = n, door = { na, na + Plan.RR_DOOR } },
	}
end

-- A room's fit (render_plan's _rr_fit) in rect r: stalls (rects along the west wall, facing east), the vanity rect
-- on the east wall beside the door, the aisle's centre and its width.
function Circulation.fit(r, door)
	local x0, y0, x1, y1 = r[1], r[2], r[3], r[4]
	local n = math.min(Plan.RR_STALLS_MAX, math.floor((y1 - y0) / Plan.RR_STALL_W))
	local sw = (y1 - y0) / n
	local stalls = {}
	for i = 0, n - 1 do
		table.insert(stalls, { x0, y0 + i * sw, x0 + Plan.RR_STALL_D, y0 + (i + 1) * sw })
	end
	local vanity
	if door[1] - y0 > y1 - door[2] then -- the door at the room's north end: the vanity south of it
		vanity = { x1 - Plan.RR_VANITY_D, y0, x1, door[1] }
	else
		vanity = { x1 - Plan.RR_VANITY_D, door[2], x1, y1 }
	end
	local aisle = { x0 + Plan.RR_STALL_D + Plan.CLEAR_AISLE / 2, (y0 + y1) / 2 }
	return stalls, vanity, aisle, vanity[1] - (x0 + Plan.RR_STALL_D)
end

-- Rect r inset by d on every side.
local function inset(r, d)
	return { r[1] + d, r[2] + d, r[3] - d, r[4] - d }
end

-- A room's lined rect: its walls' stone lining stands inside the plan's room rect.
function Circulation.lined(r)
	return inset(r, D.RR_LINING_T)
end
local lined = Circulation.lined

-- The lift doors on one lobby side wall (Core.floor's loop): { {a0, a1} } along y.
local function liftDoors()
	local jamb = (Plan.LIFT_SIZE - Plan.LIFT_DOOR) / 2
	local out = {}
	for i = 0, Plan.LIFTS_PER_BANK - 1 do
		local ya = Plan.LOBBY[2] + i * Plan.LIFT_PITCH + jamb
		table.insert(out, { ya, ya + Plan.LIFT_DOOR })
	end
	return out
end

-- The lift lobby's floor pieces on a level (render_plan's _lobby_pieces): { { name, rect, face (approach side or
-- nil) } }: a bench on each side wall between the south and middle lift doors, the console on the back wall,
-- the planters in its corners.
function Circulation.lobbyPieces(level)
	local lx0, ly0, lx1, ly1 = Plan.LOBBY[1], Plan.LOBBY[2], Plan.LOBBY[3], Plan.LOBBY[4]
	local jamb = (Plan.LIFT_SIZE - Plan.LIFT_DOOR) / 2
	local a0, a1 = ly0 + Plan.LIFT_SIZE - jamb, ly0 + Plan.LIFT_PITCH + jamb -- the wall between the south and middle
	local mid, bl = (a0 + a1) / 2, (a1 - a0) - 1 -- half a stud of wall either side (render_plan's)
	local out = {
		{ name = "bench", rect = { lx0, mid - bl / 2, lx0 + Plan.LOBBY_BENCH_D, mid + bl / 2 }, face = "E" },
		{ name = "bench", rect = { lx1 - Plan.LOBBY_BENCH_D, mid - bl / 2, lx1, mid + bl / 2 }, face = "W" },
	}
	local fd = Plan.FIRE_DOOR_MAIN
	local fw = fd[2] - fd[1]
	local c0, c1 = lx0 + 1, fd[1] - 1 -- render_plan's: a stud in from the side wall and the fire door
	if level ~= "main" then
		c0, c1 = Plan.AXIS_X - fw / 2, Plan.AXIS_X + fw / 2
	end
	table.insert(out, { name = "console", rect = { c0, ly1 - Plan.LOBBY_CONSOLE_D, c1, ly1 }, face = "S" })
	local p = Plan.LOBBY_PLANTER
	table.insert(out, { name = "planter", rect = { lx1 - p, ly1 - p, lx1, ly1 } })
	if level ~= "main" then
		table.insert(out, { name = "planter", rect = { lx0, ly1 - p, lx0 + p, ly1 } })
	end
	return out
end

-- The stair's glass guards as Kit.run specs ({ name, points, section, finish, opts }): Stair.guardRuns, the one
-- source the guards are built from (5j-shell's), so the cap rail sits on exactly the glass that is built.
function Circulation.guardRuns()
	local shared = (Stair :: any).guardRuns
	assert(shared, "Circulation: Stair.guardRuns is missing (it comes with the 5j-shell joints work)")
	return shared()
end

local function sub(a, b)
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end
local function cross(a, b)
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function unit(a)
	local l = math.sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3])
	return { a[1] / l, a[2] / l, a[3] / l }
end

-- The brass cap rail on each guard run: CAP_RAIL_W wide and CAP_RAIL_H high, sitting on the glass's top edge, with
-- the guard's own corner and end rules. A plan run's cap is a plan run on the same points over the glass's z1; a
-- run in a glass plane is offset up its plane (square to each member) by half the glass's width and half the cap's
-- height: its ends move straight up, so a plumb cut stays on the same vertical line, and an inner point goes to
-- where the offset members meet.
function Circulation.capRuns(guards)
	local out = {}
	for _, r in guards do
		local s = r.section
		local cap
		if s.z0 then
			cap = {
				name = r.name .. "Cap",
				points = r.points,
				section = { across = D.CAP_RAIL_W, z0 = s.z1, z1 = s.z1 + D.CAP_RAIL_H },
				opts = r.opts,
			}
		else
			local off = (s.across + D.CAP_RAIL_H) / 2
			local pts, n = r.points, #r.points
			local perps = {}
			for i = 1, n - 1 do
				local q = unit(cross(s.normal, unit(sub(pts[i + 1], pts[i]))))
				if q[3] < 0 then
					q = { -q[1], -q[2], -q[3] }
				end
				perps[i] = q
			end
			local function lift(p, q)
				return { p[1], p[2], p[3] + off / q[3] }
			end
			local capPts = { lift(pts[1], perps[1]) }
			for i = 2, n - 1 do
				local a, b = perps[i - 1], perps[i]
				local k = off / (1 + a[1] * b[1] + a[2] * b[2] + a[3] * b[3])
				table.insert(
					capPts,
					{ pts[i][1] + k * (a[1] + b[1]), pts[i][2] + k * (a[2] + b[2]), pts[i][3] + k * (a[3] + b[3]) }
				)
			end
			table.insert(capPts, lift(pts[n], perps[n - 1]))
			cap = {
				name = r.name .. "Cap",
				points = capPts,
				section = { across = D.CAP_RAIL_H, depth = D.CAP_RAIL_W, normal = s.normal },
				opts = r.opts,
			}
		end
		cap.finish = F.CapRail
		table.insert(out, cap)
	end
	return out
end

-- A U frame (two jambs and a head) of members w wide and d deep round an opening a0..a1 from zFloor to zHead, in
-- the upright plane d / 2 off a wall face at c across plan `axis`, standing out toward `out`: its run (points,
-- section, opts) for Kit.run, the members outside the opening.
local function uFrame(axis, a0, a1, c, out, zFloor, zHead, w, d)
	local cc = c + out * d / 2
	local function pt(a, z)
		return axis == "x" and { a, cc, z } or { cc, a, z }
	end
	local h = w / 2
	return { pt(a0 - h, zFloor), pt(a0 - h, zHead + h), pt(a1 + h, zHead + h), pt(a1 + h, zFloor) }, {
		across = w,
		depth = d,
		normal = axis == "x" and { 0, 1, 0 } or { 1, 0, 0 },
	}, {}
end

-- A room's lining run (plan run, z0..z1) on the inside of rect r, its door a0..a1 in the east side: from the door
-- round the south, west and north walls back to the door, skipping a stretch of door wall too short to take a
-- member past its corner (it ends on the east wall's face there instead).
local function liningRun(r, door, z0, z1)
	local L = D.RR_LINING_T
	local h = L / 2
	local E, W, S, N = r[3] - h, r[1] + h, r[2] + h, r[4] - h
	local pts = {}
	if door[1] - r[2] > 2 * L then
		table.insert(pts, { E, door[1] })
		table.insert(pts, { E, S })
	else
		table.insert(pts, { r[3], S })
	end
	table.insert(pts, { W, S })
	table.insert(pts, { W, N })
	if r[4] - door[2] > 2 * L then
		table.insert(pts, { E, N })
		table.insert(pts, { E, door[2] })
	else
		table.insert(pts, { r[3], N })
	end
	return pts, { across = L, z0 = z0, z1 = z1 }, {}
end

-- A vanity's basins: { { rect, xBack, cy } }, one per RR_BASIN_PITCH of its length (render_plan's count), each a
-- BASIN_W square centred in the counter's depth; xBack: the middle of the strip between it and the wall.
local function basins(vanity)
	local vx0, vy0, vx1, vy1 = vanity[1], vanity[2], vanity[3], vanity[4]
	local len = vy1 - vy0
	local nb = math.max(1, math.floor(len / Plan.RR_BASIN_PITCH))
	local m = (vx1 - vx0 - D.BASIN_W) / 2
	local hb = D.BASIN_W / 2
	local out = {}
	for i = 1, nb do
		local cy = vy0 + (2 * i - 1) * len / (2 * nb)
		table.insert(out, { rect = { vx0 + m, cy - hb, vx1 - m, cy + hb }, xBack = vx1 - m / 2, cy = cy })
	end
	return out
end

-- Every Kit.run the circulation zones build on a level ("main" or "lower": the restroom pair and the lift lobby;
-- "stair": the cap rail), with its finish and, for a room's pieces, the room's key:
-- { { name, points, section, opts, finish, room } }. The build and the offline joint test read the same list.
function Circulation.runs(level)
	local out = {}
	local function add(name, finish, room, pts, sec, opts)
		table.insert(out, { name = name, points = pts, section = sec, opts = opts, finish = finish, room = room })
	end
	if level == "stair" then
		return Circulation.capRuns(Circulation.guardRuns())
	end
	local zF = zFloorOf(level)
	local zCeil = zF + Plan.LOBBY_H
	local b = level == "main" and Plan.RR_BLOCK_MAIN or Plan.RR_BLOCK_LOWER
	local rooms = Circulation.rooms(level)
	if level == "main" then
		-- the block's walls: one open run from the south door round the block to the north door
		local t, h = Plan.RR_WALL, Plan.RR_WALL / 2
		local x0, y0, x1, y1 = b[1], b[2], b[3], b[4]
		add("Wall", F.RestroomBlock, nil, {
			{ x1 - h, rooms[1].door[1] },
			{ x1 - h, y0 + h },
			{ x0 + h, y0 + h },
			{ x0 + h, y1 - h },
			{ x1 - h, y1 - h },
			{ x1 - h, rooms[#rooms].door[2] },
		}, { across = t, z0 = zF - D.FINISH_T, z1 = zCeil + D.LOBBY_CEILING_T }, {})
		-- the brass line round the cap's top edge on its three open faces, from the glass
		local bd = D.BRASS_LINE_D / 2
		local zc = zCeil + D.LOBBY_CEILING_T + D.RR_CAP_T
		add(
			"CapLine",
			F.RestroomTrim,
			nil,
			{ { x0, y0 - bd }, { x1 + bd, y0 - bd }, { x1 + bd, y1 + bd }, { x0, y1 + bd } },
			{ across = D.BRASS_LINE_D, z0 = zc - D.BRASS_LINE, z1 = zc },
			{}
		)
	end
	-- the doors' brass casing on the block's front: one frame round both doors (the pier between them is cased
	-- whole by a post, Circulation.restrooms)
	add(
		"Casing",
		F.RestroomTrim,
		nil,
		uFrame(
			"y",
			rooms[1].door[1],
			rooms[#rooms].door[2],
			b[3],
			1,
			zF,
			zF + Plan.DOOR_H,
			D.RR_CASING_W,
			D.RR_CASING_D
		)
	)
	for _, rm in rooms do
		add("Lining", F.RestroomLining, rm.key, liningRun(rm.room, rm.door, zF, zCeil))
		local _, vanity = Circulation.fit(lined(rm.room), rm.door)
		local zTop = zF + D.RR_VANITY_Z
		for _, bs in basins(vanity) do
			local q = inset(bs.rect, D.BASIN_BOWL / 2)
			add(
				"Basin",
				F.Basin,
				rm.key,
				{ { q[1], q[2] }, { q[3], q[2] }, { q[3], q[4] }, { q[1], q[4] } },
				{ across = D.BASIN_BOWL, z0 = zTop, z1 = zTop + D.BASIN_H },
				{ closed = true }
			)
		end
	end
	-- the lift doors' architraves, on both side walls of the lobby
	for _, side in { { Plan.LOBBY[1], 1 }, { Plan.LOBBY[3], -1 } } do
		for _, o in liftDoors() do
			add(
				"LiftFrame",
				F.LiftFrame,
				nil,
				uFrame("y", o[1], o[2], side[1], side[2], zF, zF + Plan.DOOR_H, D.LIFT_FRAME_W, D.LIFT_FRAME_D)
			)
		end
	end
	return out
end

-- A room's stall panels (plain boxes: plan rects with z0..z1) in its lined rect lr: the partitions between the
-- stalls, the front's pilasters round the doors, and the doors' spans { {a0, a1} } on the front. The front's east
-- face lies on the stalls' depth line; each partition runs through to it, and the pilasters either side stop on the
-- partition's faces; each door is centred on its stall. Returns the panels, the doors, and the front's west and east
-- faces (plan x).
function Circulation.stallPanels(stalls, lr, zF)
	local T = D.RR_STALL_T
	local z0, z1 = zF + D.RR_STALL_GAP, zF + D.RR_STALL_TOP
	local xf1 = stalls[1][3]
	local xf0 = xf1 - T
	local panels, doors = {}, {}
	local function pilaster(a0, a1)
		table.insert(panels, { name = "StallFront", rect = { xf0, a0, xf1, a1 }, z0 = z0, z1 = z1 })
	end
	local pos = lr[2]
	for i, s in stalls do
		local cy = (s[2] + s[4]) / 2
		local d = { cy - D.RR_STALL_DOOR / 2, cy + D.RR_STALL_DOOR / 2 }
		pilaster(pos, d[1])
		table.insert(doors, d)
		pos = d[2]
		if i < #stalls then
			local y = s[4]
			table.insert(
				panels,
				{ name = "StallPartition", rect = { lr[1], y - T / 2, xf1, y + T / 2 }, z0 = z0, z1 = z1 }
			)
			pilaster(pos, y - T / 2)
			pos = y + T / 2
		end
	end
	pilaster(pos, lr[4])
	return panels, doors, xf0, xf1
end

-- ---------------------------------------------------------------- builders

local function build(m, run)
	return Kit.run(m, run.name, run.points, run.section, run.finish, run.opts)
end

-- The runs named `name` in list (and, given, of room `key`).
local function named(list, name, key)
	local out = {}
	for _, r in list do
		if r.name == name and (key == nil or r.room == key) then
			table.insert(out, r)
		end
	end
	return out
end

-- A SurfaceGui on `face` of part p with `text` in SIGN_FONT line high, as sharp as the wordmark's, in `color`
-- (a finish), lit by the room at `light` (0: self-lit).
local function lettering(p, face, text, line, color, light)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = D.WORDMARK_PPS
	g.LightInfluence = light
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = text
	label.Font = D.SIGN_FONT
	label.TextSize = line * D.WORDMARK_PPS
	label.LineHeight = D.SIGN_LEADING
	label.TextColor3 = color[2]
	label.Parent = g
	g.Parent = p
	return g
end

-- A sign plate on a wall face at c (across plan `axis`) standing out toward `out`, centred at a along the face
-- and zc up, w wide; its height fits `text`'s lines at `line` high. opts: plate (finish, default Sign), color
-- (the text's finish, default SignText), light (LightInfluence, default WORDMARK_LIGHT), back (text for the
-- plate's other face: a blade). Returns the plate.
local function sign(m, name, axis, a, c, out, zc, w, text, line, opts)
	opts = opts or {}
	local h = lineCount(text) * line * D.SIGN_LEADING + 2 * D.SIGN_MARGIN
	local plate = Fitout.offFace(
		m,
		name,
		axis,
		a - w / 2,
		a + w / 2,
		c,
		out,
		0,
		D.SIGN_T,
		zc - h / 2,
		zc + h / 2,
		opts.plate or F.SignPlate,
		DECOR
	)
	local color, light = opts.color or F.SignText, opts.light or D.WORDMARK_LIGHT
	lettering(plate, Fitout.SIDE_FACE[Fitout.outSide(axis, out)], text, line, color, light)
	if opts.back then
		lettering(plate, Fitout.SIDE_FACE[Fitout.outSide(axis, -out)], opts.back, line, color, light)
	end
	return plate
end

-- An exit sign (I7), the house's one style for every exit sign: an ExitSign plate EXIT_SIGN_W wide, EXIT_SIGN_H
-- high and EXIT_SIGN_T thick with TEXT.exit in ExitText on its face toward `out`, self-lit (no light). It stands
-- on a wall face at c (across plan `axis`), centred at a, its foot zFoot; given zHang (a ceiling over a site with
-- no wall to take it), it hangs from there instead, its back at c, on two HwaTrim rods half its height in from
-- its ends.
local function exitSign(m, axis, a, c, out, zFoot, zHang)
	local plate = Fitout.offFace(
		m,
		"ExitSign",
		axis,
		a - D.EXIT_SIGN_W / 2,
		a + D.EXIT_SIGN_W / 2,
		c,
		out,
		0,
		D.EXIT_SIGN_T,
		zFoot,
		zFoot + D.EXIT_SIGN_H,
		F.ExitSign,
		DECOR
	)
	lettering(plate, Fitout.SIDE_FACE[Fitout.outSide(axis, out)], TEXT.exit, D.EXIT_SIGN_TEXT, F.ExitText, 0)
	if zHang then
		local mid, ra = c + out * D.EXIT_SIGN_T / 2, (D.EXIT_SIGN_W - D.EXIT_SIGN_H) / 2
		for _, k in { -1, 1 } do
			local x, y = a + k * ra, mid
			if axis == "y" then
				x, y = mid, a + k * ra
			end
			Kit.cylinder(m, "ExitSignRod", x, y, zFoot + D.EXIT_SIGN_H, zHang, D.EXIT_SIGN_ROD_R, F.HwaTrim, DECOR)
		end
	end
	return plate
end
Circulation.sign = sign
Circulation.exitSign = exitSign

-- A restroom door into f: a working swing door (Walls.swing) in the block's east wall at centre line c, opening
-- a0..a1, swinging a quarter turn into the room (plan west) to lie flat on the shared wall's lining. hingeEnd: "a0"
-- or "a1", the jamb by the shared wall; face: that lining's face (plan y); xi: the wall's inner face (plan x). The
-- leaf is built closed, turned open about its hinge, and carries a brass pull bar on each face.
local function doorLeaf(f, name, c, a0, a1, zF, hingeEnd, face, xi)
	local m, flush = Kit.chunk(name)
	local lt = D.LEAF_T
	local leaf = Kit.box(m, "RestroomDoorLeaf", c - lt / 2, a0, zF, c + lt / 2, a1, zF + Plan.DOOR_H, F.RestroomDoor)
	local sigma = hingeEnd == "a1" and -1 or 1 -- the free end's direction along plan y from the hinge
	local aH, aFree = a0, a1
	if hingeEnd == "a1" then
		aH, aFree = a1, a0
	end
	-- pull bars near the free edge, both faces, centred at a hand's height
	local ap = aFree - sigma * D.DOOR_PULL_IN
	local r = D.DOOR_PULL_R
	local zc = zF + Plan.COUNTER_Z
	for _, s in { -1, 1 } do
		local xc = c + s * (lt / 2 + D.DOOR_PULL_SET)
		Kit.box(
			m,
			"Pull",
			xc - r,
			ap - r,
			zc - D.DOOR_PULL_L / 2,
			xc + r,
			ap + r,
			zc + D.DOOR_PULL_L / 2,
			F.RestroomTrim,
			DECOR
		)
	end
	-- The hinge: with u = plan y and v = -plan x (into the room), the turn takes (u, v) to
	-- (hu - sigma * (v - hv), hv + sigma * (u - hu)). Solved so the open leaf's face toward the shared wall lies on
	-- `face` and its hinge end on the wall's inner face xi.
	local vc, vi = -c, -xi
	local hu = (face + aH + sigma * (vc + lt / 2 - vi)) / 2
	local hv = vi - sigma * (aH - hu)
	local hx, hy = -hv, hu
	local yaw = math.deg(sigma * TURN / 4)
	Walls.park(m, hx, hy, yaw)
	Walls.swing(m, hx, hy, zF, a1 - a0, yaw, { c, (a0 + a1) / 2 }, leaf, "Flush")
	flush(f)
	return m
end

-- One stall door into m, parked RR_STALL_AJAR open into its stall (plan west) about its south jamb on the front's
-- centre line xc, from z0 to z1, with a pull on its outside face.
local function stallDoor(m, xc, d, z0, z1)
	local leaf = Instance.new("Model")
	leaf.Name = "StallDoor"
	local T = D.RR_STALL_T
	Kit.box(leaf, "StallDoor", xc - T / 2, d[1], z0, xc + T / 2, d[2], z1, F.RestroomDoor)
	local r = D.DOOR_PULL_R
	local xp = xc + T / 2 + r
	local ap = d[2] - D.DOOR_PULL_IN
	local zp = z0 - D.RR_STALL_GAP + Plan.COUNTER_Z
	Kit.box(leaf, "Pull", xp - r, ap - r, zp - D.RR_HOOK, xp + r, ap + r, zp + D.RR_HOOK, F.RestroomTrim, DECOR)
	-- the free (north) end turns west, into the stall: a positive plan yaw about the hinge
	Walls.park(leaf, xc, d[1], D.RR_STALL_AJAR)
	leaf.Parent = m
end

-- The WC in a stall against its back (west) wall face x0, centred on cy: cistern, pan and seat ring.
local function wc(m, x0, cy, zF)
	local hw = D.WC_W / 2
	local zSeat = zF + Plan.SEAT_Z
	Kit.box(m, "WcCistern", x0, cy - hw, zF, x0 + D.WC_CISTERN_D, cy + hw, zF + D.WC_CISTERN_H, F.Wc)
	Kit.box(m, "WcPan", x0 + D.WC_CISTERN_D, cy - hw, zF, x0 + D.WC_D, cy + hw, zSeat - D.WC_SEAT_T, F.Wc)
	Kit.box(m, "WcSeat", x0 + D.WC_CISTERN_D, cy - hw, zSeat - D.WC_SEAT_T, x0 + D.WC_D, cy + hw, zSeat, F.Wc)
end

-- One restroom into f: its shell pieces (lining, ceiling, threshold; locked), the stalls with their doors,
-- WCs, holders and hooks, the vanity with its bowls and soap, the backlit mirror, the downlight, the towel cabinet
-- and bin, the sign beside the door, on the lower floor the powder bench; the basin rims in their own
-- chunk; the door leaf in its own.
local function room(f, level, rm, runs, xEast, text)
	local zF = zFloorOf(level)
	local zCeil = zF + Plan.LOBBY_H
	local r, door = rm.room, rm.door
	local lr = lined(r)
	local partitionNorth = rm.key == "S" -- the shared wall is the south room's north side
	local m, flush = Kit.chunk("Restroom" .. rm.key)
	local shell = Instance.new("Model")
	shell.Name = "Shell"
	for _, run in named(runs, "Lining", rm.key) do
		build(shell, run)
	end
	Kit.box(shell, "Ceiling", r[1], r[2], zCeil, r[3], r[4], zCeil + D.LOBBY_CEILING_T, F.RestroomLining)
	Kit.box(
		shell,
		"Threshold",
		xEast - Plan.RR_WALL,
		door[1],
		zF,
		xEast,
		door[2],
		zF + D.RR_THRESHOLD_T,
		F.RestroomTrim,
		DECOR
	)
	shell.Parent = m
	Kit.structural(shell)
	-- stalls
	local stalls, vanity, aisle = Circulation.fit(lr, door)
	local panels, doors, xf0, xf1 = Circulation.stallPanels(stalls, lr, zF)
	local z0, z1 = zF + D.RR_STALL_GAP, zF + D.RR_STALL_TOP
	for _, p in panels do
		local q = p.rect
		Kit.box(m, p.name, q[1], q[2], p.z0, q[3], q[4], p.z1, F.Stall)
	end
	local xfc, hr = (xf0 + xf1) / 2, D.RR_HEADRAIL / 2
	Kit.box(m, "Headrail", xfc - hr, lr[2], z1, xfc + hr, lr[4], z1 + D.RR_HEADRAIL, F.RestroomTrim)
	for i, s in stalls do
		stallDoor(m, xfc, doors[i], z0, z1)
		local cy = (s[2] + s[4]) / 2
		wc(m, s[1], cy, zF)
		-- on the stall's north side (a partition's south face, or the lining): the roll holder by the WC and the coat
		-- hook by the front
		local yN = i < #stalls and s[4] - D.RR_STALL_T / 2 or lr[4]
		local hb = D.RR_ROLL / 2
		local xr = s[1] + D.WC_D + hb
		local zr = zF + D.RR_ROLL_Z
		Fitout.offFace(
			m,
			"RollHolder",
			"x",
			xr - hb,
			xr + hb,
			yN,
			-1,
			0,
			D.RR_ROLL,
			zr - hb,
			zr + hb,
			F.RestroomTrim,
			DECOR
		)
		local hk = D.RR_HOOK / 2
		local xh, zh = xf0 - D.RR_HOOK * 2, zF + D.RR_HOOK_Z
		Fitout.offFace(m, "Hook", "x", xh - hk, xh + hk, yN, -1, 0, D.RR_HOOK, zh - hk, zh + hk, F.RestroomTrim, DECOR)
	end
	-- vanity, the basins' dark bowls (their rims are runs, built below), the wall-mounted taps (a brass spout out of
	-- the lining over each basin's middle, under the mirror) and soap
	local zTop = zF + D.RR_VANITY_Z
	Fitout.block(m, "Vanity", vanity, zF, zTop, F.Vanity, { kick = { W = true }, brass = "W" })
	local hs, ht = D.SOAP_W / 2, D.SPOUT_T / 2
	local zs = zTop + D.SPOUT_H
	for _, bs in basins(vanity) do
		local q = inset(bs.rect, D.BASIN_BOWL)
		Kit.box(m, "BasinBowl", q[1], q[2], zTop, q[3], q[4], zTop + D.BASIN_BOWL, F.BasinBowl)
		Kit.box(
			m,
			"Tap",
			(bs.rect[1] + bs.rect[3]) / 2,
			bs.cy - ht,
			zs - ht,
			vanity[3],
			bs.cy + ht,
			zs + ht,
			F.RestroomTrim,
			DECOR
		)
		local ys = bs.cy + D.BASIN_W / 2
		Kit.box(
			m,
			"Soap",
			bs.xBack - hs,
			ys - hs,
			zTop,
			bs.xBack + hs,
			ys + hs,
			zTop + D.SOAP_H,
			F.RestroomAccessory,
			DECOR
		)
	end
	-- the backlit mirror over the vanity on the east lining, and its glowing halo on the wall round its frame (half
	-- the panel's glow sheet thick, so the two never share a face)
	local mz0 = zTop + D.SPOUT_H + D.RR_MIRROR_GAP
	local mz1 = mz0 + D.BACKLIT_H
	local ma0, ma1 = vanity[2] + D.BACKLIT_GAP, vanity[4] - D.BACKLIT_GAP
	local hh = D.RR_MIRROR_HALO
	Fitout.offFace(
		m,
		"MirrorHalo",
		"y",
		ma0 - hh,
		ma1 + hh,
		lr[3],
		-1,
		0,
		D.DIFFUSER_T / 2,
		mz0 - hh,
		mz1 + hh,
		F.MirrorGlow,
		DECOR
	)
	Fitout.backlitPanel(m, "y", ma0, ma1, lr[3], -1, mz0, mz1, F.RestroomTrim, F.RestroomMirror, F.MirrorGlow)
	-- the downlight over the aisle
	Fitout.downlight(m, aisle[1], aisle[2], zCeil, { ring = F.RestroomTrim, glow = P.Glow }, "RestroomDown")
	-- the towel cabinet and the bin under it on the outer wall, beside the vanity's room-side face
	local yo, oo = lr[2], 1
	if not partitionNorth then
		yo, oo = lr[4], -1
	end
	local xt1 = vanity[1] - D.BACKLIT_GAP
	local xt0 = xt1 - D.TOWEL_W
	Fitout.offFace(
		m,
		"TowelCabinet",
		"x",
		xt0,
		xt1,
		yo,
		oo,
		0,
		D.TOWEL_D,
		mz0,
		mz0 + D.TOWEL_H,
		F.RestroomAccessory,
		DECOR
	)
	local xb = (xt0 + xt1) / 2
	Fitout.offFace(
		m,
		"Bin",
		"x",
		xb - D.BIN_W / 2,
		xb + D.BIN_W / 2,
		yo,
		oo,
		0,
		D.BIN_W,
		zF,
		zF + D.BIN_H,
		F.RestroomAccessory
	)
	-- the lower floor's spare floor takes the powder bench, on the outer wall between the stalls and the cabinet
	if level == "lower" then
		local cx, hl = (xf1 + xt0) / 2, D.POWDER_BENCH_L / 2
		local q = { cx - hl, yo, cx + hl, yo + D.POWDER_BENCH_D }
		if not partitionNorth then
			q = { cx - hl, yo - D.POWDER_BENCH_D, cx + hl, yo }
		end
		Fitout.bench(m, q, zF, zF + Plan.SEAT_Z, FACING[partitionNorth and "N" or "S"], F.LobbyBench)
	end
	-- the sign on the block's front beside the door, on the vanity's side, past the casing
	local off = D.RR_CASING_W + D.SIGN_MARGIN + D.SIGN_W / 2
	local a = vanity[2] < door[1] and door[1] - off or door[2] + off
	sign(m, "RestroomSign", "y", a, xEast, 1, zF + D.PLAQUE_Z, D.SIGN_W, text, D.SIGN_LINE)
	flush(f)
	-- the basin rims
	local bm, bflush = Kit.chunk("Basins" .. rm.key)
	for _, run in named(runs, "Basin", rm.key) do
		build(bm, run)
	end
	bflush(f)
	-- the door leaf
	local face = partitionNorth and r[4] - D.RR_LINING_T or r[2] + D.RR_LINING_T
	doorLeaf(
		f,
		"RestroomDoor" .. rm.key,
		xEast - Plan.RR_WALL / 2,
		door[1],
		door[2],
		zF,
		partitionNorth and "a1" or "a0",
		face,
		r[3]
	)
end

-- The restroom pair on `level` ("main" or "lower") into f: the block's shell (locked; on the main floor its walls,
-- the pier between the doors, the lintels, the partition and the cap with its brass line; on the lower floor the new
-- front round the two doors inside 5c2's room shell, and the partition; on both the doors' casing), then each room.
function Circulation.restrooms(f, level)
	local zF = zFloorOf(level)
	local zTop = zF + Plan.LOBBY_H + D.LOBBY_CEILING_T
	local zB = zF - D.FINISH_T
	local b = level == "main" and Plan.RR_BLOCK_MAIN or Plan.RR_BLOCK_LOWER
	local x0, y0, x1, y1 = b[1], b[2], b[3], b[4]
	local t = Plan.RR_WALL
	local ym = (y0 + y1) / 2
	local rooms = Circulation.rooms(level)
	local runs = Circulation.runs(level)
	local m, flush = Kit.chunk("RestroomShell")
	if level == "main" then
		for _, r in named(runs, "Wall") do
			build(m, r)
		end
		for i = 1, #rooms - 1 do
			Kit.box(m, "Pier", x1 - t, rooms[i].door[2], zB, x1, rooms[i + 1].door[1], zTop, F.RestroomBlock)
		end
		for _, rm in rooms do
			Kit.box(m, "Lintel", x1 - t, rm.door[1], zF + Plan.DOOR_H, x1, rm.door[2], zTop, F.RestroomBlock)
		end
		Kit.box(m, "Partition", x0 + t, ym - t / 2, zB, x1 - t, ym + t / 2, zTop, F.RestroomBlock)
		Kit.box(m, "Cap", x0, y0, zTop, x1, y1, zTop + D.RR_CAP_T, F.RestroomBlock)
		for _, r in named(runs, "CapLine") do
			build(m, r)
		end
	else
		-- 5c2's room front is open from ROOM_OPEN_INSET in from each end up to DOOR_H (Systems.Lower): the new front
		-- closes it round the two doors, at the shell's own line and from its foot
		local pos = y0 + Plan.ROOM_OPEN_INSET
		for _, rm in rooms do
			Kit.box(m, "Front", x1 - t, pos, zB, x1, rm.door[1], zF + Plan.DOOR_H, F.RestroomFront)
			pos = rm.door[2]
		end
		Kit.box(m, "Front", x1 - t, pos, zB, x1, y1 - Plan.ROOM_OPEN_INSET, zF + Plan.DOOR_H, F.RestroomFront)
		Kit.box(m, "Partition", x0, ym - t / 2, zB, x1 - t, ym + t / 2, zTop, F.RestroomBlock)
	end
	-- the doors' casing, and the post casing the pier between them
	for _, r in named(runs, "Casing") do
		build(m, r)
	end
	for i = 1, #rooms - 1 do
		Fitout.offFace(
			m,
			"CasingPost",
			"y",
			rooms[i].door[2],
			rooms[i + 1].door[1],
			x1,
			1,
			0,
			D.RR_CASING_D,
			zF,
			zF + Plan.DOOR_H,
			F.RestroomTrim
		)
	end
	Kit.structural(m)
	flush(f)
	local texts = { S = TEXT.men, N = TEXT.women }
	for _, rm in rooms do
		room(f, level, rm, runs, x1, texts[rm.key])
	end
end

-- The lift lobby's pieces on `level` into f: the brass lift-door architraves (locked), call panels and floor
-- indicators at every lift door, the benches, the console with flowers, the planters, the directory and the floor
-- number with their spots (Kit.LiftHall: the vase, each planter, the floor number); on the main floor also the fire
-- stair's plate and exit sign, and the house's signs outside the lobby
-- (Circulation.signs). No restroom sign and no menu at the lift portal (brief 08 item 26).
function Circulation.lobby(f, level)
	local zF = zFloorOf(level)
	local zCeil = zF + Plan.LOBBY_H
	local lx0, ly0, lx1, ly1 = Plan.LOBBY[1], Plan.LOBBY[2], Plan.LOBBY[3], Plan.LOBBY[4]
	local floorNo = level == "main" and D.FLOOR_NUMBER_MAIN or D.FLOOR_NUMBER_LOWER
	local m, flush = Kit.chunk("LiftFrames")
	for _, r in named(Circulation.runs(level), "LiftFrame") do
		build(m, r)
	end
	Kit.structural(m)
	flush(f)
	-- call panels (up over down) on each door's core-door side, and the floor indicator over each door
	m, flush = Kit.chunk("LiftHardware")
	local zInd = (zF + Plan.DOOR_H + D.LIFT_FRAME_W + zCeil) / 2
	local zc = zF + D.CALL_PANEL_Z
	local hb = D.CALL_BUTTON / 2
	for _, side in { { lx0, 1 }, { lx1, -1 } } do
		local c, out = side[1], side[2]
		for _, o in liftDoors() do
			local a = o[1] - D.LIFT_FRAME_W - D.CALL_PANEL_SET
			Fitout.offFace(
				m,
				"CallPanel",
				"y",
				a - D.CALL_PANEL_W / 2,
				a + D.CALL_PANEL_W / 2,
				c,
				out,
				0,
				D.SIGN_T,
				zc - D.CALL_PANEL_H / 2,
				zc + D.CALL_PANEL_H / 2,
				F.CallPanel,
				DECOR
			)
			for _, s in { -1, 1 } do
				local zb = zc + s * D.CALL_BUTTON
				Fitout.offFace(
					m,
					"CallButton",
					"y",
					a - hb,
					a + hb,
					c,
					out,
					D.SIGN_T,
					D.SIGN_T + D.RECESS,
					zb - hb,
					zb + hb,
					F.CallButton,
					DECOR
				)
			end
			sign(
				m,
				"FloorIndicator",
				"y",
				(o[1] + o[2]) / 2,
				c,
				out,
				zInd,
				D.INDICATOR_W,
				tostring(floorNo),
				D.INDICATOR_TEXT,
				{ plate = F.LiftIndicator, color = F.CallButton, light = 0 }
			)
		end
	end
	flush(f)
	-- benches, the console with its flowers, the planters
	for i, piece in Circulation.lobbyPieces(level) do
		local r = piece.rect
		m, flush = Kit.chunk("Lobby_" .. piece.name .. i)
		if piece.name == "bench" then
			Fitout.bench(m, r, zF, zF + Plan.SEAT_Z, FACING[piece.face], F.LobbyBench)
		elseif piece.name == "console" then
			local zTop = zF + D.CONSOLE_Z
			Fitout.block(
				m,
				"Console",
				r,
				zF,
				zTop,
				F.LobbyConsole,
				{ kick = { S = true, W = true, E = true }, brass = "S" }
			)
			-- the vase at the console's west end, its blooms over the top and clear of the floor number plate,
			-- which hangs over the console's middle (brief 08 item 31: the flowers covered it)
			local reach = math.sin(math.rad(D.FLOWER_LEAN)) * D.FLOWER_STEM_L + D.FLOWER_BLOOM / 2
			local cx, cy = r[1] + math.max(D.CONSOLE_VASE_W / 2, reach), (r[2] + r[4]) / 2
			assert(cx + reach < (r[1] + r[3]) / 2 - D.SIGN_W / 2,
				"Circulation.lobby: the console's flowers would stand in front of the floor number plate")
			local hv = D.CONSOLE_VASE_W / 2
			Kit.box(m, "Vase", cx - hv, cy - hv, zTop, cx + hv, cy + hv, zTop + D.CONSOLE_VASE_H, F.Vase, DECOR)
			Kit.LiftHall.spot(m, "LiftVaseSpot", Kit.world(cx, cy, zF + Kit.LiftHall.MOUNT_Z))
			local zs = zTop + D.CONSOLE_VASE_H
			local lean = math.rad(D.FLOWER_LEAN)
			for k = 1, D.FLOWER_STEMS do
				local hd = TURN * (k - 1) / D.FLOWER_STEMS
				local ex = cx + math.sin(lean) * math.cos(hd) * D.FLOWER_STEM_L
				local ey = cy + math.sin(lean) * math.sin(hd) * D.FLOWER_STEM_L
				local ez = zs + math.cos(lean) * D.FLOWER_STEM_L
				-- round stems (plants are organic), from the vase's middle out through its mouth
				Kit.tube(
					m,
					"Stem",
					cx,
					cy,
					zTop + D.CONSOLE_VASE_H / 2,
					ex,
					ey,
					ez,
					D.FLOWER_STEM_T / 2,
					F.FlowerStem,
					DECOR
				)
				Kit.boxAt(
					m,
					"Bloom",
					ex,
					ey,
					ez,
					D.FLOWER_BLOOM,
					D.FLOWER_BLOOM,
					D.FLOWER_BLOOM,
					0,
					F.FlowerBloom,
					DECOR
				)
			end
		else
			-- a clipped box shrub on the planter's soil, as wide as the soil
			local zSoil = Fitout.planter(m, r, zF, { box = F.PlanterBox, lip = F.PlanterLip, soil = F.PlanterSoil })
			local q = inset(r, D.PLANTER_WALL)
			Kit.box(m, "Shrub", q[1], q[2], zSoil, q[3], q[4], zSoil + D.LOBBY_PLANT_H, P.Foliage, DECOR)
			Kit.LiftHall.spot(m, "LiftPlanterSpot", Kit.world((r[1] + r[3]) / 2, (r[2] + r[4]) / 2, zF + Kit.LiftHall.MOUNT_Z))
		end
		flush(f)
	end
	-- the lobby's signs
	m, flush = Kit.chunk("LobbySigns")
	local cd = Plan.CORE_DOOR
	-- the directory on the south wall west of the core door, facing the spawn
	sign(m, "Directory", "x", (lx0 + cd[1]) / 2, ly0, 1, zF + D.PLAQUE_Z, D.SIGN_WIDE_W, TEXT.directory, D.SIGN_LINE)
	-- the floor number on the back wall over the console
	for _, piece in Circulation.lobbyPieces(level) do
		if piece.name == "console" then
			local r = piece.rect
			sign(
				m,
				"FloorNumber",
				"x",
				(r[1] + r[3]) / 2,
				ly1,
				-1,
				zF + D.WORDMARK_CORE_Z,
				D.SIGN_W,
				floorName(floorNo) .. "\nFLOOR " .. tostring(floorNo),
				D.FLOOR_SIGN_LINE
			)
			-- its spot (Kit.LiftHall): on the ceiling SIGN_SET out from the plate's face, aimed at the plate's middle
			local a, face = (r[1] + r[3]) / 2, ly1 - D.SIGN_T
			Kit.LiftHall.spot(m, "LiftSignSpot", Kit.world(a, face - Kit.LiftHall.SIGN_SET, zF + Kit.LiftHall.MOUNT_Z),
				Kit.world(a, face, zF + D.WORDMARK_CORE_Z))
		end
	end
	if level == "main" then
		-- the fire stair's door: its plate on the closed leaf's lobby face, the exit sign over it on the back wall
		local fd = Plan.FIRE_DOOR_MAIN
		local fa = (fd[1] + fd[2]) / 2
		sign(
			m,
			"FireStairSign",
			"x",
			fa,
			ly1 + Plan.LOBBY_WALL / 2 - D.LEAF_T / 2,
			-1,
			zF + D.PLAQUE_Z,
			D.SIGN_W,
			TEXT.fireStair,
			D.SIGN_LINE
		)
		exitSign(m, "x", fa, ly1, -1, zF + Plan.DOOR_H + D.SIGN_OVER_HEAD)
	end
	flush(f)
	if level == "main" then
		Circulation.signs(f)
	end
end

-- The main floor's signs outside the lobby: exit signs (I7) over the core door's hall face and over the portal's
-- and the wing's sliding openings on their far sides (on the transom glass); staff-only plates (L4) on the
-- service-lift door's leaf and on the kitchen door's passage face; the HWA plate (S7) on the host desk's west end.
function Circulation.signs(f)
	local m, flush = Kit.chunk("HouseSigns")
	local zF = Plan.Z_MAIN
	local zExit = zF + Plan.DOOR_H + D.SIGN_OVER_HEAD
	local cd = Plan.CORE_DOOR
	exitSign(m, "x", (cd[1] + cd[2]) / 2, Plan.CORE[2], -1, zExit)
	local g = D.GLASS_T / 2
	local pd, wd = Plan.PORTAL_DOOR, Plan.WING_DOOR
	exitSign(m, "y", (pd[1] + pd[2]) / 2, Plan.INT_X + g, 1, zExit)
	exitSign(m, "y", (wd[1] + wd[2]) / 2, Plan.PORTAL_X1 + g, 1, zExit)
	-- the service lift's closed leaves stand on the core wall's centre line
	local sd = Plan.SVC_DOOR_MAIN
	sign(
		m,
		"StaffSign",
		"y",
		(sd[1] + sd[2]) / 2,
		Plan.CORE[1] + Plan.CORE_WALL / 2 - D.LEAF_T / 2,
		-1,
		zF + D.PLAQUE_Z,
		D.SIGN_W,
		TEXT.staff,
		D.SIGN_LINE
	)
	-- the kitchen door's passage face: on architecture's panelling south of its casing, on the slats' face
	local kd = Plan.KITCHEN_DOOR
	sign(
		m,
		"StaffSign",
		"y",
		kd[1] - D.MULLION - D.SIGN_MARGIN - D.SIGN_W / 2,
		Plan.KITCHEN[3] + D.PANELLING_D,
		1,
		zF + D.PLAQUE_Z,
		D.SIGN_W,
		TEXT.staff,
		D.SIGN_LINE
	)
	-- the HWA plate on the host desk's west end, at the desk wordmark's height
	local hd = Plan.HOST_DESK
	sign(
		m,
		"HwaSign",
		"y",
		(hd[2] + hd[4]) / 2,
		hd[1],
		-1,
		zF + D.WORDMARK_DESK_Z,
		D.SIGN_SMALL_W,
		TEXT.hwa,
		D.SIGN_LINE
	)
	flush(f)
end

-- An opal globe (a ball) d across centred on plan (x, y, z): decor, no shadow (it holds a light).
local function globe(m, x, y, z, d)
	local p = Instance.new("Part")
	p.Name = "PendantGlobe"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(d, d, d)
	p.CFrame = CFrame.new(Kit.world(x, y, z))
	Kit.finish(p, F.PendantGlobe, { decor = true, CastShadow = false })
	p.Parent = m
	return p
end

-- The stair's detail (J3) into f: the brass cap rail on every glass guard (from the guards' own runs; locked with
-- the stair), the lit tread nosings (warm Glow on the top of each riser under its nosing; locked), the landing
-- pendant of opal globes on brass rods from the soffit, and the stair-top and stair-foot plates.
function Circulation.stair(f)
	local m, flush = Kit.chunk("CapRail")
	for _, r in Circulation.runs("stair") do
		build(m, r)
	end
	Kit.structural(m)
	flush(f)
	-- nosings: a strip GLOW_W high and DIFFUSER_T proud on the top of every riser face, across the flight
	m, flush = Kit.chunk("Nosings")
	local vy1, ly = Plan.VOID[4], Plan.LANDING_Y
	local w0, w1 = Plan.FLIGHT_W[1][1], Plan.FLIGHT_W[1][2]
	local e0, e1 = Plan.FLIGHT_W[2][1], Plan.FLIGHT_W[2][2]
	local tread, riser = Plan.STAIR_TREAD, Plan.STAIR_RISER
	local n = (Plan.Z_MAIN - Plan.Z_LANDING) // riser
	local gt, gw = D.DIFFUSER_T, D.GLOW_W
	for k = 0, n - 1 do
		-- west flight, down southward: the slab edge, then each tread's south edge over the next one down
		local y, z = vy1 - k * tread, Plan.Z_MAIN - k * riser
		Kit.box(m, "Nosing", w0, y - gt, z - gw, w1, y, z, F.Nosing, DECOR)
		-- east flight, down northward from the landing: each tread's north edge
		local ye, ze = ly + (k + 1) * tread, Plan.Z_LANDING - k * riser
		Kit.box(m, "Nosing", e0, ye, ze - gw, e1, ye + gt, ze, F.Nosing, DECOR)
	end
	Kit.structural(m)
	flush(f)
	-- the landing pendant over the turn: one globe on the axis (the lowest, its foot a door's height over the main
	-- floor) and the rest round it, each a step higher, on rods from a canopy plate under the soffit
	m, flush = Kit.chunk("Pendant")
	local cx, cy = Plan.AXIS_X, (Plan.VOID[2] + ly) / 2
	local zS = Plan.Z_SOFFIT
	local zc = zS - D.CEILING_PLATE_T
	local hc = D.PENDANT_CANOPY / 2
	Kit.box(m, "Canopy", cx - hc, cy - hc, zc, cx + hc, cy + hc, zS, F.PendantRod, DECOR)
	local gd, hr = D.PENDANT_GLOBE, D.PENDANT_ROD / 2
	for i = 1, D.PENDANT_GLOBES do
		local x, y = cx, cy
		if i > 1 then
			local a = TURN * (i - 2) / (D.PENDANT_GLOBES - 1)
			x, y = cx + D.PENDANT_SPREAD * math.cos(a), cy + D.PENDANT_SPREAD * math.sin(a)
		end
		local zb = Plan.Z_MAIN + Plan.DOOR_H + (i - 1) * D.PENDANT_STEP
		Kit.box(m, "PendantRod", x - hr, y - hr, zb + gd, x + hr, y + hr, zc, F.PendantRod, DECOR)
		local p = globe(m, x, y, zb + gd / 2, gd)
		if i == 1 or i == D.PENDANT_GLOBES then
			Kit.light(p, "StairGlobe")
		end
	end
	flush(f)
	-- the plates: the stair top on the void balustrade's north glass beside the open top of the west flight, facing
	-- the main floor's arrivals, under the glass's top; the stair foot on the east flight's outer guard glass near
	-- its foot, facing east, centred in the guard's band there
	m, flush = Kit.chunk("StairSigns")
	local topH = lineCount(TEXT.stairTop) * D.SIGN_LINE * D.SIGN_LEADING + 2 * D.SIGN_MARGIN
	local yN = vy1 + D.SHOE_D / 2 + D.GLASS_T / 2
	sign(
		m,
		"StairTopSign",
		"x",
		w1 + D.SIGN_MARGIN + D.SIGN_WIDE_W / 2,
		yN,
		1,
		Plan.Z_MAIN + Plan.BALUSTRADE_H - D.SIGN_MARGIN - topH / 2,
		D.SIGN_WIDE_W,
		TEXT.stairTop,
		D.SIGN_LINE
	)
	local ya = vy1 - D.SIGN_MARGIN - D.SIGN_WIDE_W / 2
	local foot = riser + Plan.LANDING_SLAB
	local bot = Plan.Z_LANDING - (ya - (ly + tread)) * riser / tread - foot
	local hGuard = foot + Plan.BALUSTRADE_H
	sign(m, "StairFootSign", "y", ya, e1 + D.GLASS_T, 1, bot + hGuard / 2, D.SIGN_WIDE_W, TEXT.stairFoot, D.SIGN_LINE)
	flush(f)
end

return Circulation
