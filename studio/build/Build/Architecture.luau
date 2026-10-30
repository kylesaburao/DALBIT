-- Main-floor architecture detail (phase 5c3): wall panelling (I2), skirting and crowns (I3), door
-- hardware (I4), column cladding (I5), ceiling services (I6), thresholds (I9), mullion detail (I10),
-- and the entrance inlays and mat. Every size comes from Kit.Detail, every finish from Kit.Finish,
-- positions from Plan.
-- Architecture.plan() describes every piece as plain data (runs for Kit.run, boxes, cylinders), so the
-- offline test (studio/gates/tests/architecture_test.luau) audits exactly what Architecture.main builds.
-- Locks (the 5s rule): panelling, skirting, crown, casings, cladding, ceiling services, thresholds, inlays,
-- sills and shade pockets are fixed to a wall, floor, column or ceiling face: Kit.structural. The door
-- hardware on leaves, the rolled blinds and the mats stay editable. Every piece is decor: none
-- collides, so nothing here restricts players.
-- Mirror of studio/build/Build/Architecture.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, D, F = Kit.Plan, Kit.Detail, Kit.Finish

local Architecture = {}

-- Sizes derived from 5c2's block (PANELLING_D, SKIRTING_D, SERVICE_GRILLE), which Kit runs after the 5c3
-- sections, so they are worked out here.
local PANEL_FACE = D.PANELLING_D + D.PANELLING_SLAT_D -- the slats' face off the wall
local SKIRT_D = PANEL_FACE + D.SKIRTING_D -- the skirting's depth: past the slats
local RING_STEP = D.SERVICE_GRILLE / (2 * D.SERVICE_RINGS) -- a diffuser ring in from the one above it
-- Floor-flush pieces (thresholds, inlays, the mat): from the slab's top through the tiles to a step over them.
local Z_FLUSH0, Z_FLUSH1 = Plan.Z_MAIN - D.FINISH_T, Plan.Z_MAIN + D.INLAY_STEP

-- ---------------------------------------------------------------- geometry helpers

-- [a0, a1] minus the ranges in cuts (each {from, to}), as a sorted list of {from, to} (as Walls' local subtract).
local function subtract(a0, a1, cuts)
	local out = { { a0, a1 } }
	for _, c in cuts do
		local rest = {}
		for _, s in out do
			if c[2] <= s[1] or c[1] >= s[2] then
				table.insert(rest, s)
			else
				if c[1] > s[1] then
					table.insert(rest, { s[1], c[1] })
				end
				if c[2] < s[2] then
					table.insert(rest, { c[2], s[2] })
				end
			end
		end
		out = rest
	end
	table.sort(out, function(p, q)
		return p[1] < q[1]
	end)
	return out
end

-- A booth's footprint (render_plan.py's booth_bbox): the table's top along its axis, a bench BANQUETTE_GAP off
-- each long side, BANQUETTE_DEPTH deep.
local function boothRect(b)
	local cx, cy, seats, rot = b[1], b[2], b[3], b[4]
	local length = Plan.SEAT_PITCH * (seats // 2)
	local depth = seats == 6 and Plan.TABLE_DEPTH or Plan.TABLE_DEPTH_SMALL
	local half = depth / 2 + Plan.BANQUETTE_GAP + Plan.BANQUETTE_DEPTH
	if rot ~= 0 then
		return { cx - half, cy - length / 2, cx + half, cy + length / 2 }
	end
	return { cx - length / 2, cy - half, cx + length / 2, cy + half }
end

-- The first four values of each entry (a plan rect; some lists carry a facing after it).
local function rects(list)
	local out = {}
	for _, r in list do
		table.insert(out, { r[1], r[2], r[3], r[4] })
	end
	return out
end

local function inside(r, x, y, m)
	return x > r[1] - m and x < r[3] + m and y > r[2] - m and y < r[4] + m
end

-- A path is a list of segments drawn on wall faces in order, each { axis = "x" | "y" (the face runs along it),
-- c (the face's fixed other coordinate), out (+1/-1: the room side across the face), a0, a1 (from, to along it),
-- h (optional: a panel's top over the floor), cuts (optional: {from, to} ranges to leave out), marks (optional:
-- along positions kept as points, a facade's mullions) }. Consecutive segments turn at right angles and meet at a
-- shared corner on the faces.

-- The along range rect r covers on segment s's face, when r reaches into the strip `reach` deep off the face on
-- the room side; nil when it doesn't.
local function touching(s, r, reach)
	local lo, hi, a0, a1
	if s.axis == "x" then
		lo, hi, a0, a1 = r[2], r[4], r[1], r[3]
	else
		lo, hi, a0, a1 = r[1], r[3], r[2], r[4]
	end
	local s0, s1 = math.min(s.c, s.c + s.out * reach), math.max(s.c, s.c + s.out * reach)
	if hi < s0 or lo > s1 then
		return nil
	end
	return { a0, a1 }
end

-- The path less each segment's cuts: a list of paths, each continuous (a cut splits the path there).
local function splitPath(path)
	local out, cur = {}, nil
	local function close()
		if cur and #cur > 0 then
			table.insert(out, cur)
		end
		cur = nil
	end
	for _, s in path do
		local dir = s.a1 >= s.a0 and 1 or -1
		local spans = subtract(math.min(s.a0, s.a1), math.max(s.a0, s.a1), s.cuts or {})
		if dir < 0 then
			local rev = {}
			for i = #spans, 1, -1 do
				table.insert(rev, spans[i])
			end
			spans = rev
		end
		if #spans == 0 then
			close()
		end
		for k, sp in spans do
			local b0, b1 = sp[1], sp[2]
			if dir < 0 then
				b0, b1 = sp[2], sp[1]
			end
			if math.abs(b1 - b0) > D.JOINT_TOL then
				local piece = { axis = s.axis, c = s.c, out = s.out, a0 = b0, a1 = b1, h = s.h, marks = {} }
				for _, m in s.marks or {} do
					if (m - b0) * dir > D.JOINT_TOL and (b1 - m) * dir > D.JOINT_TOL then
						table.insert(piece.marks, m)
					end
				end
				if not (k == 1 and cur and b0 == s.a0) then
					close()
					cur = {}
				end
				table.insert(cur, piece)
				if b1 ~= s.a1 then
					close()
				end
			end
		end
	end
	close()
	return out
end

-- The plan point at `a` along segment s, o into the room off its face.
local function onSeg(s, a, o)
	if s.axis == "x" then
		return { a, s.c + s.out * o }
	end
	return { s.c + s.out * o, a }
end

-- The path's line o into the room off its faces: its points in order, with every mark and every corner.
local function centreLine(path, o)
	local pts = { onSeg(path[1], path[1].a0, o) }
	for i, s in path do
		for _, m in s.marks or {} do
			table.insert(pts, onSeg(s, m, o))
		end
		local n = path[i + 1]
		if n then
			-- the corner: the x-running face fixes y, the y-running one fixes x, each offset o into the room
			local xs, ys = s.axis == "y" and s or n, s.axis == "x" and s or n
			table.insert(pts, { xs.c + xs.out * o, ys.c + ys.out * o })
		else
			table.insert(pts, onSeg(s, s.a1, o))
		end
	end
	return pts
end

-- ---------------------------------------------------------------- the plan as data

-- Piece specs: { kind = "run", chunk, name, points, section, opts, finish (a Kit.Finish key), lock },
-- { kind = "box", chunk, name, r = {x0, y0, z0, x1, y1, z1}, finish, lock } and
-- { kind = "cyl", chunk, name, cx, cy, z0, z1, r, finish, lock }.
local Spec = {}
Spec.__index = Spec

local function newSpec()
	return setmetatable({ list = {} }, Spec)
end
function Spec:run(chunk, name, points, section, finish, lock, opts)
	table.insert(self.list, { kind = "run", chunk = chunk, name = name, points = points, section = section,
		opts = opts or {}, finish = finish, lock = lock })
end
function Spec:box(chunk, name, x0, y0, z0, x1, y1, z1, finish, lock)
	table.insert(self.list, { kind = "box", chunk = chunk, name = name,
		r = { math.min(x0, x1), math.min(y0, y1), math.min(z0, z1), math.max(x0, x1), math.max(y0, y1),
			math.max(z0, z1) }, finish = finish, lock = lock })
end
function Spec:cyl(chunk, name, cx, cy, z0, z1, r, finish, lock)
	table.insert(self.list, { kind = "cyl", chunk = chunk, name = name, cx = cx, cy = cy, z0 = z0, z1 = z1, r = r,
		finish = finish, lock = lock })
end
-- A box along segment s from along a0 to a1, o0..o1 into the room off its face, z0..z1.
function Spec:segBox(chunk, name, s, a0, a1, o0, o1, z0, z1, finish, lock)
	local p, q = onSeg(s, a0, o0), onSeg(s, a1, o1)
	self:box(chunk, name, p[1], p[2], z0, q[1], q[2], z1, finish, lock)
end

-- ---------------------------------------------------------------- I10 mullion detail

-- The main facade's six lines as Systems.Envelope builds them, { name, axis, c, outward, a0, a1, origin }: mullions
-- every FIN_STEP from origin. Facade.mainLines() (phase 5j) owns this list once it is on this branch; this reads
-- the same Plan values in the same shape until then.
function Architecture.facadeLines()
	local G, w = Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN
	local function line(name, axis, c, outward, a0, a1)
		return { name = name, axis = axis, c = c, outward = outward, a0 = a0, a1 = a1, origin = G }
	end
	return {
		line("South", "x", G, -1, G, Plan.INT_X),
		line("North", "x", w, 1, G, Plan.INT_X),
		line("West", "y", G, -1, G, w),
		line("WingSouth", "x", G, -1, Plan.PORTAL_X1, w),
		line("WingNorth", "x", w, 1, Plan.PORTAL_X1, w),
		line("East", "y", w, 1, G, w),
	}
end

-- The facade's inner faces as two paths of segments on the mullions' inner faces: the interior's (South from the
-- portal glass, West, North back to it) and the wing's (WingSouth from the portal glass, East, WingNorth back),
-- each turning at the plate's corners. Each segment carries its mullion positions as marks; a free end stops half a
-- mullion depth short of the portal's glass line.
local function facadePaths()
	local L = {}
	for _, l in Architecture.facadeLines() do
		L[l.name] = l
	end
	local h = D.MULLION_D / 2
	local function face(l)
		return l.c - l.outward * h
	end
	local chains = {
		{ { L.South, -1 }, { L.West, 1 }, { L.North, 1 } },
		{ { L.WingSouth, 1 }, { L.East, 1 }, { L.WingNorth, -1 } },
	}
	local out = {}
	for _, chain in chains do
		local path = {}
		for i, e in chain do
			local l, dir = e[1], e[2]
			local a0, a1 = l.a0, l.a1
			if dir < 0 then
				a0, a1 = a1, a0
			end
			-- a corner stops on the meeting line's inner face; a free end half a mullion short of the portal glass
			a0 = chain[i - 1] and face(chain[i - 1][1]) or a0 + dir * h
			a1 = chain[i + 1] and face(chain[i + 1][1]) or a1 - dir * h
			local marks = {}
			local lo, hi = math.min(a0, a1), math.max(a0, a1)
			local m = l.origin + math.ceil((lo - l.origin) / Plan.FIN_STEP) * Plan.FIN_STEP
			while m < hi do
				if m > lo then
					table.insert(marks, m)
				end
				m += Plan.FIN_STEP
			end
			if dir < 0 then
				local rev = {}
				for j = #marks, 1, -1 do
					table.insert(rev, marks[j])
				end
				marks = rev
			end
			table.insert(path, { axis = l.axis, c = face(l), out = -l.outward, a0 = a0, a1 = a1, marks = marks })
		end
		table.insert(out, path)
	end
	return out
end

-- Per bay a stone sill at the glass's foot, a shade pocket under the soffit and the blind rolled up under it, each a
-- run through the mullion points (one member a bay) turning at the plate's corners. The sill stops where a piece
-- stands against the glass: the window ledges, the banquette, the booths, the restroom block, the kitchen's upstand.
local function mullionDetail(S)
	local against = rects(Plan.DINING_LEDGES)
	for _, r in rects(Plan.DINING_BENCHES) do
		table.insert(against, r)
	end
	for _, b in Plan.DINING_BOOTHS do
		table.insert(against, boothRect(b))
	end
	table.insert(against, Plan.RR_BLOCK_MAIN)
	table.insert(against, Plan.KITCHEN_BACK)
	local zM, zS = Plan.Z_MAIN, Plan.Z_SOFFIT
	local zPocket = zS - D.POCKET_H
	for i, path in facadePaths() do
		local chunk = "MullionDetail_" .. i
		local sills = {}
		for _, s in path do
			local cut = table.clone(s)
			cut.cuts = {}
			for _, r in against do
				local span = touching(s, r, D.SILL_D)
				if span then
					table.insert(cut.cuts, span)
				end
			end
			table.insert(sills, cut)
		end
		for _, p in splitPath(sills) do
			S:run(chunk, "Sill", centreLine(p, D.SILL_D / 2), { across = D.SILL_D, z0 = zM, z1 = zM + D.SILL_H },
				"Sill", true)
		end
		S:run(chunk, "ShadePocket", centreLine(path, D.POCKET_D / 2), { across = D.POCKET_D, z0 = zPocket, z1 = zS },
			"ShadePocket", true)
		S:run(chunk, "Blind", centreLine(path, D.POCKET_D / 2),
			{ across = D.BLIND_ROLL, z0 = zPocket - D.BLIND_ROLL, z1 = zPocket }, "Blind", false)
	end
end

-- ---------------------------------------------------------------- I2, I3, casings

-- I2 and I3 on one panelled path: walnut slats on a dark backing between the skirting and a brass cap at the
-- segment's height h, a brass line in each gap, the skirting along the foot. Where the height steps at a corner,
-- the lower run's end reaches over the taller one's depth, closing the corner.
local function panelled(S, path)
	local zM = Plan.Z_MAIN
	local zSkirt = zM + D.SKIRTING_H
	S:run("Skirting", "Skirting", centreLine(path, SKIRT_D / 2), { across = SKIRT_D, z0 = zM, z1 = zSkirt },
		"Skirting", true)
	local groups, g = {}, nil
	for _, s in path do
		if g and g.h == s.h then
			table.insert(g.segs, s)
		else
			g = { h = s.h, segs = { s } }
			table.insert(groups, g)
		end
	end
	for i, grp in groups do
		local prev, nxt = groups[i - 1], groups[i + 1]
		local function ends(depth)
			return {
				start = prev and prev.h > grp.h and { extend = depth } or nil,
				finish = nxt and nxt.h > grp.h and { extend = depth } or nil,
			}
		end
		local zCap = zM + grp.h - D.PANELLING_CAP_H
		S:run("Panelling", "Backing", centreLine(grp.segs, D.PANELLING_D / 2),
			{ across = D.PANELLING_D, z0 = zSkirt, z1 = zCap }, "PanelBack", true, ends(D.PANELLING_D))
		S:run("Panelling", "Cap", centreLine(grp.segs, PANEL_FACE / 2),
			{ across = PANEL_FACE, z0 = zCap, z1 = zM + grp.h }, "ArchTrim", true, ends(PANEL_FACE))
		for _, s in grp.segs do
			local lo, hi = math.min(s.a0, s.a1), math.max(s.a0, s.a1)
			local n = math.max(1, math.floor((hi - lo) / D.PANELLING_PITCH + 0.5))
			local pitch = (hi - lo) / n
			for k = 1, n do
				local a = lo + (k - 0.5) * pitch
				S:segBox("Panelling", "Slat", s, a - D.PANELLING_SLAT / 2, a + D.PANELLING_SLAT / 2, D.PANELLING_D,
					PANEL_FACE, zSkirt, zCap, "PanelSlat", true)
				if k < n then
					local r = a + pitch / 2
					S:segBox("Panelling", "Reveal", s, r - D.PANELLING_REVEAL / 2, r + D.PANELLING_REVEAL / 2,
						D.PANELLING_D, D.PANELLING_D + D.PANELLING_REVEAL_D, zSkirt, zCap, "ArchTrim", true)
				end
			end
		end
	end
end

-- A door casing: jambs and head round the opening a0..a1 on segment s's face, CASING_W wide, from the floor to
-- over DOOR_H, standing depth off the face.
local function casing(S, name, s, a0, a1, depth, finish)
	local zM = Plan.Z_MAIN
	local w = D.CASING_W
	local lo, hi = math.min(a0, a1) - w / 2, math.max(a0, a1) + w / 2
	local zHead = zM + Plan.DOOR_H + w / 2
	local function pt(a, z)
		local p = onSeg(s, a, depth / 2)
		return { p[1], p[2], z }
	end
	local normal = s.axis == "x" and { 0, s.out, 0 } or { s.out, 0, 0 }
	S:run("Casings", name, { pt(lo, zM), pt(lo, zHead), pt(hi, zHead), pt(hi, zM) },
		{ across = w, depth = depth, normal = normal }, finish, true)
end

-- I2, I3 and the casings on the panelled faces: the core's (hall builds on its south face, its west face south of
-- the kitchen's line and the wine wall's span), the kitchen's counter walls facing the hall and its east wall on the
-- passage; and the crown round the core under the soffit.
local function walls(S)
	local C, K = Plan.CORE, Plan.KITCHEN
	local h = D.WALL_DATUM
	local cw = D.CASING_W
	local svc, kd = Plan.SVC_DOOR_MAIN, Plan.KITCHEN_DOOR
	local core = {
		{ axis = "y", c = C[3], out = 1, a0 = C[2], a1 = C[4], h = h, cuts = {} },
		{ axis = "x", c = C[4], out = 1, a0 = C[3], a1 = C[1], h = h, cuts = {} },
		{ axis = "y", c = C[1], out = -1, a0 = C[4], a1 = K[2], h = h, cuts = { { svc[1] - cw, svc[2] + cw } } },
	}
	-- the pieces standing against the core: the wine wall (hall's), dining's stations
	local against = rects(Plan.STATIONS)
	table.insert(against, Plan.WINE_WALL)
	for _, s in core do
		for _, r in against do
			local span = touching(s, r, SKIRT_D)
			if span then
				table.insert(s.cuts, span)
			end
		end
	end
	-- the kitchen: the counter walls' face toward the hall (the butcher case between them), from the west sill's
	-- inner face round the corner onto the east wall's passage face, which the kitchen door's casing interrupts
	local x0 = Plan.GLASS_IN + D.MULLION_D / 2 + D.SILL_D
	local kitchen = {
		{ axis = "x", c = K[2], out = -1, a0 = x0, a1 = K[3], h = Plan.KITCHEN_COUNTER_H,
			cuts = { { Plan.BUTCHER[1], Plan.BUTCHER[3] } } },
		{ axis = "y", c = K[3], out = 1, a0 = K[2], a1 = K[4], h = math.min(h, Plan.KITCHEN_WALL_H),
			cuts = { { kd[1] - cw, kd[2] + cw } } },
	}
	for _, set in { core, kitchen } do
		for _, p in splitPath(set) do
			panelled(S, p)
		end
	end
	-- the casings: the core door's on the bare south face; the service lift's and the kitchen door's on panelled
	-- faces, standing past the skirting
	casing(S, "CoreDoorCasing", { axis = "x", c = C[2], out = -1 }, Plan.CORE_DOOR[1], Plan.CORE_DOOR[2],
		D.CASING_PROUD, "ArchTrim")
	casing(S, "ServiceLiftCasing", core[3], svc[1], svc[2], SKIRT_D + D.CASING_PROUD, "ServiceCasing")
	casing(S, "KitchenDoorCasing", kitchen[2], kd[1], kd[2], SKIRT_D + D.CASING_PROUD, "ArchTrim")
	-- the crown: a closed ring round the core's outer faces under the soffit
	local o = D.CROWN_D / 2
	S:run("Crown", "Crown", {
		{ C[1] - o, C[2] - o }, { C[3] + o, C[2] - o }, { C[3] + o, C[4] + o }, { C[1] - o, C[4] + o },
	}, { across = D.CROWN_D, z0 = Plan.Z_SOFFIT - D.CROWN_H, z1 = Plan.Z_SOFFIT }, "Crown", true, { closed = true })
end

-- ---------------------------------------------------------------- I4, I9, inlays

-- I4 on the leaves. The core door's pocket leaves sit inside the wall: an edge pull on each jamb. The kitchen's
-- leaf stands parked open on its wall's kitchen face: a kick plate and a push plate. The fire door (lobby face): a
-- push bar on two brackets and a kick plate. Each parked panel of the two sliding openings: a pull bar on two
-- standoffs on each face, by its leading edge.
local function hardware(S)
	local zM = Plan.Z_MAIN
	local zc = zM + Plan.COUNTER_Z
	local t, hl = D.HARDWARE_T, D.DOOR_PULL_L / 2
	local C, cd = Plan.CORE, Plan.CORE_DOOR
	local mid = C[2] + Plan.CORE_WALL / 2
	S:box("DoorHardware", "EdgePull", cd[1], mid - D.LEAF_T / 2, zc - hl, cd[1] + D.RECESS, mid + D.LEAF_T / 2,
		zc + hl, "ArchTrim", false)
	S:box("DoorHardware", "EdgePull", cd[2] - D.RECESS, mid - D.LEAF_T / 2, zc - hl, cd[2], mid + D.LEAF_T / 2,
		zc + hl, "ArchTrim", false)
	-- the kitchen leaf: parked flat on the wall's kitchen face beyond its a1 jamb (Systems.Main)
	local kd = Plan.KITCHEN_DOOR
	local xFace = Plan.KITCHEN[3] - Plan.ROOM_WALL - D.LEAF_T
	local y0, y1 = kd[2], kd[2] + (kd[2] - kd[1])
	S:box("DoorHardware", "KickPlate", xFace - t, y0 + D.SEAM_W, zM, xFace, y1 - D.SEAM_W, zM + D.KICK_PLATE_DOOR,
		"ArchTrim", false)
	local yp = y1 - D.DOOR_PULL_IN
	S:box("DoorHardware", "PushPlate", xFace - t, yp - D.PUSH_PLATE_W / 2, zc - D.PUSH_PLATE_H / 2, xFace,
		yp + D.PUSH_PLATE_W / 2, zc + D.PUSH_PLATE_H / 2, "ArchTrim", false)
	-- the fire door: closed on the lobby back wall's centre line
	local fd = Plan.FIRE_DOOR_MAIN
	local yLeaf = Plan.LOBBY[4] + Plan.LOBBY_WALL / 2 - D.LEAF_T / 2
	S:box("DoorHardware", "KickPlate", fd[1] + D.SEAM_W, yLeaf - t, zM, fd[2] - D.SEAM_W, yLeaf,
		zM + D.KICK_PLATE_DOOR, "ArchTrim", false)
	local b = D.PANIC_BRACKET
	local xa, xb = fd[1] + D.DOOR_PULL_IN, fd[2] - D.DOOR_PULL_IN
	local yBar = yLeaf - D.DOOR_PULL_SET
	for _, x in { xa, xb } do
		S:box("DoorHardware", "PushBarBracket", x - b / 2, yBar - t, zc - b / 2, x + b / 2, yLeaf, zc + b / 2,
			"ArchTrim", false)
	end
	S:box("DoorHardware", "PushBar", xa + b / 2, yBar - t, zc - t, xb - b / 2, yBar + t, zc + t, "ArchTrim", false)
	-- the sliding openings' parked panels (Systems.Portal: Facade.glassLine with its panels PANEL_OFFSET on the
	-- lines' west side): per door the lo panel ends at the lo jamb, the hi panel starts at the hi jamb
	local g = D.GLASS_T / 2
	for _, o in { { Plan.INT_X, Plan.PORTAL_DOOR }, { Plan.PORTAL_X1, Plan.WING_DOOR } } do
		local x = o[1] - Plan.PANEL_OFFSET
		for _, y in { o[2][1] - D.DOOR_PULL_IN, o[2][2] + D.DOOR_PULL_IN } do
			for _, side in { -1, 1 } do
				local xg, xp = x + side * g, x + side * (g + D.DOOR_PULL_SET)
				S:box("DoorHardware", "PullBar", xp - t, y - t, zc - hl, xp + t, y + t, zc + hl, "ArchTrim", false)
				for _, z in { zc - hl + t, zc + hl - t } do
					S:box("DoorHardware", "PullStandoff", xg, y - t / 2, z - t / 2, xp - side * t, y + t / 2,
						z + t / 2, "ArchTrim", false)
				end
			end
		end
	end
end

-- I9: a brass strip flush with the floor across each opening: the core door (on the lobby floor's edge), the
-- kitchen door, the sliding openings (on their glass lines), and the closed service-lift and fire doors (from the
-- wall's face to the leaf, where the floor stops in the opening).
local function thresholds(S)
	local C = Plan.CORE
	local w = D.THRESHOLD_W
	local function strip(name, axis, c, a0, a1, across)
		local p0 = axis == "x" and { a0, c } or { c, a0 }
		local p1 = axis == "x" and { a1, c } or { c, a1 }
		S:run("Thresholds", name, { p0, p1 }, { across = across, z0 = Z_FLUSH0, z1 = Z_FLUSH1 }, "ArchTrim", true)
	end
	strip("Threshold_CoreDoor", "x", C[2], Plan.CORE_DOOR[1], Plan.CORE_DOOR[2], w)
	strip("Threshold_Kitchen", "y", Plan.KITCHEN[3] - Plan.ROOM_WALL / 2, Plan.KITCHEN_DOOR[1], Plan.KITCHEN_DOOR[2], w)
	strip("Threshold_Portal", "y", Plan.INT_X, Plan.PORTAL_DOOR[1], Plan.PORTAL_DOOR[2], w)
	strip("Threshold_Wing", "y", Plan.PORTAL_X1, Plan.WING_DOOR[1], Plan.WING_DOOR[2], w)
	local reveal = Plan.CORE_WALL / 2 - D.LEAF_T / 2
	strip("Threshold_ServiceLift", "y", C[1] + reveal / 2, Plan.SVC_DOOR_MAIN[1], Plan.SVC_DOOR_MAIN[2], reveal)
	local fire = Plan.LOBBY_WALL / 2 - D.LEAF_T / 2
	strip("Threshold_FireDoor", "x", Plan.LOBBY[4] + fire / 2, Plan.FIRE_DOOR_MAIN[1], Plan.FIRE_DOOR_MAIN[2], fire)
end

-- A closed ring of line width w round the inside of plan rect r, its outer faces on r, from Z_FLUSH0 to z1.
local function ring(S, name, r, w, z1)
	local o = w / 2
	S:run("Inlays", name, { { r[1] + o, r[2] + o }, { r[3] - o, r[2] + o }, { r[3] - o, r[4] - o }, { r[1] + o, r[4] - o } },
		{ across = w, z0 = Z_FLUSH0, z1 = z1 }, "ArchTrim", true, { closed = true })
end

-- Entrance inlays, flush with the floor, on both sides of both sliding openings, each up to INLAY_D deep beside its
-- threshold and clear of the benches and stations there: an outer brass ring round a black-stone field, an inner
-- ring one step higher round the centre (the warm stone on the portal side, a mat on the inner side, where people
-- come in from the open air). The core door's mat in a brass ring, in front of the door on the hall side.
local function inlays(S)
	local hw = D.THRESHOLD_W / 2
	local pieces = rects(Plan.DINING_BENCHES)
	for _, r in rects(Plan.STATIONS) do
		table.insert(pieces, r)
	end
	local l, li, b = D.INLAY_LINE, D.INLAY_INNER, D.INLAY_BORDER
	local z2 = Z_FLUSH1 + D.INLAY_STEP
	for _, o in { { Plan.INT_X, Plan.PORTAL_DOOR, -1 }, { Plan.PORTAL_X1, Plan.WING_DOOR, 1 } } do
		local x, door, indoor = o[1], o[2], o[3]
		for _, side in { -1, 1 } do
			local xa, xb = x + side * hw, x + side * (hw + D.INLAY_D)
			local x0, x1 = math.min(xa, xb), math.max(xa, xb)
			local cuts = {}
			for _, r in pieces do
				if r[1] < x1 and r[3] > x0 then
					table.insert(cuts, { r[2], r[4] })
				end
			end
			local best
			for _, sp in subtract(door[1], door[2], cuts) do
				if not best or sp[2] - sp[1] > best[2] - best[1] then
					best = sp
				end
			end
			local r = { x0, best[1], x1, best[2] }
			ring(S, "InlayLine", r, l, Z_FLUSH1)
			S:box("Inlays", "InlayField", r[1] + l, r[2] + l, Z_FLUSH0, r[3] - l, r[4] - l, Z_FLUSH1, "InlayField", true)
			local ri = { r[1] + b, r[2] + b, r[3] - b, r[4] - b }
			ring(S, "InlayInner", ri, li, z2)
			local mat = side == indoor
			S:box("Inlays", mat and "Mat" or "InlayCentre", ri[1] + li, ri[2] + li, Z_FLUSH0, ri[3] - li, ri[4] - li, z2,
				mat and "Mat" or "InlayCentre", not mat)
		end
	end
	local C, cd = Plan.CORE, Plan.CORE_DOOR
	local r = { cd[1], C[2] - hw - D.ENTRANCE_MAT_D, cd[2], C[2] - hw }
	ring(S, "MatLine", r, l, Z_FLUSH1)
	S:box("Inlays", "Mat", r[1] + l, r[2] + l, Z_FLUSH0, r[3] - l, r[4] - l, Z_FLUSH1, "Mat", false)
end

-- ---------------------------------------------------------------- I5 cladding

-- I5 on the nine main-floor columns, decor no further out than the columns' rings (COL_R + CLAD_PROUD, 5c2's R8): a
-- black-stone base with a brass band on it, and a brass band on the wall datum. The cruciform's bands are closed
-- runs round its outline; its base is three boxes (the north-south arm, then the east-west arm's two halves).
local function cladding(S)
	local zM = Plan.Z_MAIN
	local p = D.CLAD_PROUD
	local zBase = zM + D.CLAD_BASE_H
	local bands = {
		{ zBase, zBase + D.CLAD_BAND_H },
		{ zM + D.CLAD_BAND_UPPER - D.CLAD_BAND_H, zM + D.CLAD_BAND_UPPER },
	}
	for _, c in Plan.COLS do
		local r = Plan.COL_R + p
		S:cyl("ColumnCladding", "ColumnBase", c[1], c[2], zM, zBase, r, "ColumnBase", true)
		for _, band in bands do
			S:cyl("ColumnCladding", "ColumnBand", c[1], c[2], band[1], band[2], r, "ArchTrim", true)
		end
	end
	local cx, cy = Plan.CROSS[1], Plan.CROSS[2]
	local a, s = Plan.CROSS_ARM / 2 + p, Plan.CROSS_SPAN / 2 + p
	S:box("ColumnCladding", "CrossBase", cx - a, cy - s, zM, cx + a, cy + s, zBase, "ColumnBase", true)
	S:box("ColumnCladding", "CrossBase", cx - s, cy - a, zM, cx - a, cy + a, zBase, "ColumnBase", true)
	S:box("ColumnCladding", "CrossBase", cx + a, cy - a, zM, cx + s, cy + a, zBase, "ColumnBase", true)
	-- the bands' centre line, half their width off the cross's faces, round its twelve corners
	local ai, si = Plan.CROSS_ARM / 2 + p / 2, Plan.CROSS_SPAN / 2 + p / 2
	local outline = {
		{ cx + si, cy - ai }, { cx + si, cy + ai }, { cx + ai, cy + ai }, { cx + ai, cy + si }, { cx - ai, cy + si },
		{ cx - ai, cy + ai }, { cx - si, cy + ai }, { cx - si, cy - ai }, { cx - ai, cy - ai }, { cx - ai, cy - si },
		{ cx + ai, cy - si }, { cx + ai, cy - ai },
	}
	for _, band in bands do
		S:run("ColumnCladding", "CrossBand", outline, { across = p, z0 = band[1], z1 = band[2] }, "ArchTrim", true,
			{ closed = true })
	end
end

-- ---------------------------------------------------------------- I6 services

-- I6 points: the grid SERVICE_PITCH apart from SERVICE_ORIGIN over the indoor main floor (west of the portal, and
-- the wing). A point inside a raft hangs under it, moved along x onto the nearest slat, when it is clear of the
-- fascias and the cut-outs (else it is left out); any other point is on the soffit. Left out too: the core, the
-- restroom block, the light shaft, the kitchen's cooking line (its trough hood), the columns, and anything within
-- SERVICE_CLEAR of a hood's rod. Returns { x, y, z, i, j } with the grid indices.
function Architecture.servicePoints()
	local m = D.SERVICE_GRILLE / 2
	local skip = { Plan.CORE, Plan.RR_BLOCK_MAIN, Plan.SHAFT, Plan.KITCHEN_WEST }
	local cx, cy = Plan.CROSS[1], Plan.CROSS[2]
	local a, s = Plan.CROSS_ARM / 2, Plan.CROSS_SPAN / 2
	table.insert(skip, { cx - a, cy - s, cx + a, cy + s })
	table.insert(skip, { cx - s, cy - a, cx + s, cy + a })
	local rods = {}
	for _, list in
		{ Plan.DINING_SOUTH, Plan.DINING_NORTH, Plan.DINING_NORTH_BANQUETTE, Plan.DINING_WING, Plan.DINING_BOOTHS,
			Plan.DINING_SOBANS }
	do
		for _, t in list do
			table.insert(rods, { t[1], t[2] })
		end
	end
	local G, w = Plan.GLASS_IN, Plan.PLATE - Plan.GLASS_IN
	local regions = { { G, G, Plan.INT_X, w }, { Plan.PORTAL_X1, G, w, w } }
	local out = {}
	local n = math.floor((Plan.PLATE - D.SERVICE_ORIGIN) / D.SERVICE_PITCH)
	for j = 0, n do
		local y = D.SERVICE_ORIGIN + j * D.SERVICE_PITCH
		for i = 0, n do
			local x = D.SERVICE_ORIGIN + i * D.SERVICE_PITCH
			local ok = false
			for _, r in regions do
				ok = ok or inside(r, x, y, -m)
			end
			for _, r in skip do
				ok = ok and not inside(r, x, y, m)
			end
			for _, c in Plan.COLS do
				ok = ok and math.sqrt((x - c[1]) ^ 2 + (y - c[2]) ^ 2) > Plan.COL_R + m
			end
			local z, px = Plan.Z_SOFFIT, x
			if ok then
				for _, r in Plan.RAFTS do
					if inside(r, x, y, 0) then
						px = r[1] + Plan.SLAT_PITCH * math.floor((x - r[1]) / Plan.SLAT_PITCH + 0.5)
						local f = D.FASCIA_T
						ok = inside({ r[1] + f, r[2] + f, r[3] - f, r[4] - f }, px, y, -m)
						for _, h in Plan.RAFT_CUTOUTS do
							ok = ok and not inside(h, px, y, f + m)
						end
						z = Plan.Z_RAFT
					end
				end
			end
			if ok then
				for _, r in rods do
					ok = ok and math.sqrt((px - r[1]) ^ 2 + (y - r[2]) ^ 2) >= D.SERVICE_CLEAR
				end
			end
			if ok then
				table.insert(out, { px, y, z, i, j })
			end
		end
	end
	return out
end

-- I6 fixtures, plain square blocks hanging from the ceiling plane: half the points a sprinkler (a plate and its
-- head), the rest in turn a smoke detector (a body and its lens), a speaker (three stepped squares: trim, grille,
-- cap) and a supply diffuser (SERVICE_RINGS stepped squares, metal and grille in turn). A chunk per grid row.
local function services(S)
	local t = D.SERVICE_T
	for _, p in Architecture.servicePoints() do
		local x, y, zc, i, j = p[1], p[2], p[3], p[4], p[5]
		local chunk = "Services_" .. j
		local function square(name, side, z0, z1, finish)
			S:box(chunk, name, x - side / 2, y - side / 2, z0, x + side / 2, y + side / 2, z1, finish, true)
		end
		if (i + j) % 2 == 0 then
			square("Sprinkler", 2 * D.SERVICE_R, zc - t, zc, "ServiceMetal")
			square("SprinklerHead", D.SERVICE_R, zc - t - D.SERVICE_HEAD, zc - t, "ServiceMetal")
		else
			local kind = ((i + j - 1) // 2) % 3
			if kind == 0 then
				square("Detector", 2 * D.SERVICE_R, zc - 2 * t, zc, "Detector")
				square("DetectorLens", D.SERVICE_R, zc - 3 * t, zc - 2 * t, "Detector")
			else
				local rings = kind == 1 and D.SERVICE_RINGS - 1 or D.SERVICE_RINGS
				local name = kind == 1 and "Speaker" or "Diffuser"
				for k = 0, rings - 1 do
					square(name, D.SERVICE_GRILLE - 2 * k * RING_STEP, zc - (k + 1) * t, zc - k * t,
						k % 2 == 0 and "ServiceMetal" or "ServiceGrille")
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- build

-- Every piece of the main floor's architecture detail, as plain data (see Spec).
function Architecture.plan()
	local S = newSpec()
	walls(S)
	hardware(S)
	cladding(S)
	thresholds(S)
	inlays(S)
	mullionDetail(S)
	services(S)
	return S.list
end

-- The main floor's architecture detail into f: a chunk per kind (and per facade path and service row), every piece
-- decor, the structural ones locked as they are built.
function Architecture.main(f)
	local order, chunks = {}, {}
	for _, p in Architecture.plan() do
		if not chunks[p.chunk] then
			chunks[p.chunk] = {}
			table.insert(order, p.chunk)
		end
		table.insert(chunks[p.chunk], p)
	end
	local opts = { decor = true }
	for _, name in order do
		local m, flush = Kit.chunk(name)
		for _, p in chunks[name] do
			local finish = F[p.finish]
			local parts
			if p.kind == "run" then
				local o = table.clone(p.opts)
				o.decor = true
				parts = Kit.run(m, p.name, p.points, p.section, finish, o)
			elseif p.kind == "box" then
				local r = p.r
				parts = { Kit.box(m, p.name, r[1], r[2], r[3], r[4], r[5], r[6], finish, opts) }
			else
				parts = { Kit.cylinder(m, p.name, p.cx, p.cy, p.z0, p.z1, p.r, finish, opts) }
			end
			if p.lock then
				for _, part in parts do
					Kit.structural(part)
				end
			end
		end
		flush(f)
	end
end

return Architecture
