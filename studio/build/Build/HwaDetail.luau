--!strict
-- HWA lower's all-zone detail (phase 5c2; split from Build/init): zone Lower.HwaDetail, the private rooms' trim and
-- panelling, the glass bar's door pulls and plaque, the exit and staff signs. Owned by the Build's owner
-- (studio/build).
--   HwaDetail.zones: Common.Registry   its part of Build.ZONES; Build/init merges it
-- ModuleScript at ServerStorage.DalbitBuild.Build.HwaDetail. Mirror of studio/build/Build/HwaDetail.luau in the project
-- folder.
local Kit = require("../Kit")
local Circulation = require("./Circulation")
local Facade = require("./Facade")
local Fitout = require("./Fitout")
local Common = require("./Common")
local Systems = require("./Systems")
local ZonesLowerHwa = require("./ZonesLowerHwa")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local F, PLATE, rect, columnLabel, zL = Common.F, Common.PLATE, Common.rect, Common.columnLabel, Common.zL
local barNorthLine = Systems.barNorthLine
local restroomRoom, northRoomGaps, platformSides, onPlatform =
	ZonesLowerHwa.restroomRoom, ZonesLowerHwa.northRoomGaps, ZonesLowerHwa.platformSides, ZonesLowerHwa.onPlatform

type Rect = Common.Rect
-- a wall face of a room's loop (roomLoop)
type Seg = { axis: string, c: number, a0: number, a1: number, inward: number }
-- a stretch {t0, t1} along a wall face
type Span = { number }

local Zones: Common.Registry = { Lower = {} }

-- ---------------------------------------------------------------- HWA lower's all-zone detail (phase 5c2)
-- A room's inside walls as a closed loop of wall faces round its inside rect q, counter-clockwise from the south-west
-- corner (south, east, north, west): each {axis, c (the face across `axis`), a0, a1 (its ends in travel order),
-- inward (+1/-1 across, into the room)}.
local function roomLoop(q: Rect): { Seg }
	return {
		{ axis = "x", c = q[2], a0 = q[1], a1 = q[3], inward = 1 },
		{ axis = "y", c = q[3], a0 = q[2], a1 = q[4], inward = -1 },
		{ axis = "x", c = q[4], a0 = q[3], a1 = q[1], inward = -1 },
		{ axis = "y", c = q[1], a0 = q[4], a1 = q[2], inward = 1 },
	}
end

local function segLen(s: Seg): number
	return math.abs(s.a1 - s.a0)
end

-- The distance t along wall face s (from its a0) of plan coordinate a along it.
local function alongSeg(s: Seg, a: number): number
	return (s.a1 > s.a0 and 1 or -1) * (a - s.a0)
end

-- The plan coordinate along s at distance t from its a0.
local function segAt(s: Seg, t: number): number
	return s.a0 + (s.a1 > s.a0 and t or -t)
end

-- The plan point {x, y, z} at distance t along wall face s, o off it into the room.
local function wallPoint(s: Seg, t: number, o: number, z: number): { number }
	local a, c = segAt(s, t), s.c + s.inward * o
	if s.axis == "x" then
		return { a, c, z }
	end
	return { c, a, z }
end

-- The span {t0, t1} along wall face s that plan rect r covers where r comes within depth d of the face, or nil.
local function touchSpan(s: Seg, r: Rect, d: number): Span?
	local lo, hi, b0, b1 = r[2], r[4], r[1], r[3]
	if s.axis == "y" then
		lo, hi, b0, b1 = r[1], r[3], r[2], r[4]
	end
	local near = s.inward > 0 and lo - s.c or s.c - hi
	local far = s.inward > 0 and hi - s.c or s.c - lo
	if near >= d or far <= 0 then
		return nil
	end
	local t0, t1 = alongSeg(s, b0), alongSeg(s, b1)
	t0, t1 = math.max(math.min(t0, t1), 0), math.min(math.max(t0, t1), segLen(s))
	return if t1 > t0 then { t0, t1 } else nil
end

-- Spans {t0, t1} less each of the cuts.
local function minusSpans(spans: { Span }, cuts: { Span }): { Span }
	for _, c in cuts do
		local out: { Span } = {}
		for _, sp in spans do
			if c[2] <= sp[1] or c[1] >= sp[2] then
				table.insert(out, sp)
			else
				if c[1] > sp[1] then
					table.insert(out, { sp[1], c[1] })
				end
				if c[2] < sp[2] then
					table.insert(out, { c[2], sp[2] })
				end
			end
		end
		spans = out
	end
	return spans
end

-- The trim runs (Kit.trimRun points) w deep off a room's walls at height z: spans[i] lists the stretches {t0, t1} of
-- loop face i the trim runs along (any shorter than w left out). A stretch that reaches its face's end joins the
-- next face's stretch that starts at its start through their shared corner point; any other end is free, on its
-- point (a jamb, a piece's side, a wall face). The loop must be broken somewhere.
local function loopRuns(loop: { Seg }, spans: { { Span } }, w: number, z: number): { { { number } } }
	local flat: { { i: number, t0: number, t1: number } } = {}
	for i, list in spans do
		table.sort(list, function(p, q)
			return p[1] < q[1]
		end)
		for _, sp in list do
			if sp[2] - sp[1] >= w then
				table.insert(flat, { i = i, t0 = sp[1], t1 = sp[2] })
			end
		end
	end
	local n = #flat
	local function joins(k: number): boolean
		local p, q = flat[k], flat[k % n + 1]
		return q.i == p.i % #loop + 1 and p.t1 == segLen(loop[p.i]) and q.t0 == 0
	end
	local start: number? = nil
	for k = 1, n do
		if not joins((k - 2) % n + 1) then
			start = k
			break
		end
	end
	local runs: { { { number } } }, run: { { number } }? = {}, nil
	if not start then
		return runs
	end
	local h = w / 2
	for j = 0, n - 1 do
		local f = flat[(start - 1 + j) % n + 1]
		local s = loop[f.i]
		local cur = if run ~= nil then run else { wallPoint(s, f.t0, h, z) }
		if joins((start - 1 + j) % n + 1) then
			table.insert(cur, wallPoint(s, segLen(s) - h, h, z))
			run = cur
		else
			table.insert(cur, wallPoint(s, f.t1, h, z))
			table.insert(runs, cur)
			run = nil
		end
	end
	return runs
end

-- I2 panelling (walnut slats with brass reveals) on wall face s over t0..t1 from zb to zt: a frame of PANEL_RAIL
-- rails PANELLING_D deep round the field (Kit.trimFrame); inside it a brass backing in the back half of that depth,
-- and walnut slats about PANELLING_SLAT wide in the front half, PANELLING_REVEAL apart and from the frame, filling
-- it exactly. A field too narrow for one slat is left bare.
local function panelField(m: Instance, s: Seg, t0: number, t1: number, zb: number, zt: number)
	local w, pd, rv = D.PANEL_RAIL, D.PANELLING_D, D.PANELLING_REVEAL
	local lo, hi = math.min(segAt(s, t0), segAt(s, t1)), math.max(segAt(s, t0), segAt(s, t1))
	if hi - lo < 2 * w + D.PANELLING_SLAT then
		return
	end
	Kit.trimFrame(m, "PanelRail", s.axis, lo, hi, s.c + s.inward * pd / 2, zb, zt, w, pd, F.RoomWall)
	local i0, i1, z0, z1 = lo + w, hi - w, zb + w, zt - w
	Fitout.offFace(m, "PanelReveal", s.axis, i0, i1, s.c, s.inward, 0, pd / 2, z0, z1, F.HwaTrim)
	local n = math.max(1, math.round((i1 - i0 - rv) / (D.PANELLING_SLAT + rv)))
	local sw = (i1 - i0 - (n + 1) * rv) / n
	for k = 0, n - 1 do
		local a = i0 + rv + k * (sw + rv)
		Fitout.offFace(m, "PanelSlat", s.axis, a, a + sw, s.c, s.inward, pd / 2, pd, z0, z1, F.RoomWall)
	end
end

-- One private room's wall trim (I2, I3) in m: the room's inside rect q, its front face index `front` in roomLoop(q)
-- with the screen opening o0..o1 along it and the parked leaves' spans, its back face index `back`. Skirting
-- (SKIRTING_H high, SKIRTING_D deep, Kit.trimRun) round the floor from jamb to jamb, stopping at the parked leaves,
-- at each byeongpung (its frames stand on the wall) and at the floor-seating platform's riser face (WEST_PLATFORM,
-- when it stands in the room; its kick is a shadow recess behind), and again on the platform's deck along the walls
-- it backs onto; a crown (CROWN_H, CROWN_D) round
-- under the ceiling (Kit.trimRect); and panelling fields (panelField) on the back wall between the skirting or the
-- top of the piece standing against it (a sideboard, a byeongpung, the platform's skirting) and the crown, split
-- where those tops change. The sideboards stand on legs set back from the wall, so the skirting runs behind them.
local function roomTrim(m: Instance, q: Rect, front: number, o0: number, o1: number, leaves: { Span }, back: number)
	local loop = roomLoop(q)
	local zC, zSk = Plan.Z_LOWER_CEIL, zL + D.SKIRTING_H
	local pl, open = Plan.WEST_PLATFORM, platformSides()
	local zDeck = zL + Plan.WEST_PLATFORM_RISE
	local riser = rect(pl)
	for side in open do
		riser = Fitout.inset(riser, side, D.NOSING_OVER)
	end
	-- a byeongpung's span along a wall face, BYEONG_FRAME / 2 wider each side: its frames' posts turn with its folds,
	-- so their corners stand that far past its rect at most
	local fw = D.BYEONG_FRAME / 2
	local function byeongSpan(s: Seg, r: Rect, d: number): Span?
		local sp = touchSpan(s, r, d)
		return if sp ~= nil then { sp[1] - fw, sp[2] + fw } else nil
	end
	local floorSpans: { { Span } }, deckSpans: { { Span } } = {}, {}
	for i, s in loop do
		local byeong: { Span } = {}
		for _, r in Plan.BYEONGPUNG do
			local sp = byeongSpan(s, r, D.SKIRTING_D)
			if sp then
				table.insert(byeong, sp)
			end
		end
		local cuts = table.clone(byeong)
		local sp = touchSpan(s, riser, D.SKIRTING_D)
		if sp then
			table.insert(cuts, sp)
		end
		if i == front then
			table.insert(cuts, { alongSeg(s, o0), alongSeg(s, o1) })
			for _, l in leaves do
				local t0, t1 = alongSeg(s, l[1]), alongSeg(s, l[2])
				table.insert(cuts, { math.min(t0, t1), math.max(t0, t1) })
			end
		end
		floorSpans[i] = minusSpans({ { 0, segLen(s) } }, cuts)
		local deck = touchSpan(s, pl, D.SKIRTING_D)
		deckSpans[i] = if deck ~= nil then minusSpans({ deck }, byeong) else {}
	end
	local zm = D.SKIRTING_H / 2
	for _, set in { { spans = floorSpans, z = zL }, { spans = deckSpans, z = zDeck } } do
		for _, run in loopRuns(loop, set.spans, D.SKIRTING_D, set.z + zm) do
			Kit.trimRun(m, "Skirting", run, { 0, 0, 1 }, D.SKIRTING_D, D.SKIRTING_H, F.HwaPiping)
		end
	end
	Kit.trimRect(m, "Crown", q, zC - D.CROWN_H, zC, D.CROWN_D, F.RoomWall)
	-- the panelling's foot along the back wall: the tops of the pieces against it over the skirting's
	local s = loop[back]
	local tops: { { number } } = {}
	local function top(sp: Span?, z: number)
		if sp then
			table.insert(tops, { math.max(sp[1], 0), math.min(sp[2], segLen(s)), z })
		end
	end
	for _, r in Plan.ROOM_SIDEBOARDS do
		top(touchSpan(s, r, D.PANELLING_D), zL + D.SIDEBOARD_H)
	end
	for _, r in Plan.BYEONGPUNG do
		top(byeongSpan(s, r, D.PANELLING_D), (onPlatform(r) and zDeck or zL) + D.BYEONG_H)
	end
	top(touchSpan(s, pl, D.PANELLING_D), zDeck + D.SKIRTING_H)
	local cuts = { 0, segLen(s) }
	for _, t in tops do
		table.insert(cuts, t[1])
		table.insert(cuts, t[2])
	end
	table.sort(cuts)
	local fields: { { number } } = {}
	for k = 1, #cuts - 1 do
		local t0, t1 = cuts[k], cuts[k + 1]
		if t1 > t0 then
			local zb = zSk
			for _, t in tops do
				if t[1] < t1 and t[2] > t0 then
					zb = math.max(zb, t[3])
				end
			end
			local last = fields[#fields]
			if last and last[3] == zb then
				last[2] = t1
			else
				table.insert(fields, { t0, t1, zb })
			end
		end
	end
	for _, fd in fields do
		panelField(m, s, fd[1], fd[2], fd[3], zC - D.CROWN_H)
	end
end

-- HWA lower's all-zone detail (phase 5c2: I2, I3, I4, I5, I7, I9, L4), its own zone so the Lower and Structure rows
-- stay as built:
-- - in each private room but the restroom room, the wall trim (roomTrim), its own chunk;
-- - the column cladding (I5) on HWA's columns: a stone base CLAD_BASE_H high on the column's base ring and brass bands
--   CLAD_BAND_H high on its top, at the door heads and under the ceiling, all as proud as the rings (decor, not in the
--   plan's column check); on the cruciform B2 the base only, round its cross;
-- - the threshold strips (I9): brass, THRESHOLD_T on the tiles across the glass bar's door between its jambs and
--   each room's walk-in gaps between their screens, as deep as the jambs and stiles; and in the flush door's
--   opening through the bar-lounge wall, flush with both floors;
-- (each structure, locked: wall cladding, column, floor)
-- - the glass bar's parked door leaves' pulls (I4, Facade.parkedPanels): a brass bar on standoffs (as a decor door's)
--   up the leading stile of each leaf's open face;
-- - the exit signs (I7) at HWA_EXIT_SIGNS: the house's exit sign (Circulation.exitSign) hung EXIT_SIGN_DROP under
--   the ceiling on its rods, its face toward the sign's plan yaw (north or south);
-- - a staff-only plate (L4) on the core's north face over the service-lift door.
-- The bar-lounge wall stays unpanelled (build-design 6 R9: its reading by the bookcase door is b1's call).
function Zones.Lower.HwaDetail(f)
	local rw, ri, wi, wx = Plan.ROOM_WALL, Plan.ROOM_OPEN_INSET, Plan.LOWER_WALL[2], Plan.WEST_ROOM_X
	local ny, W1 = Plan.NORTH_ROOM_Y, PLATE - wi
	local zC, zDoor = Plan.Z_LOWER_CEIL, zL + Plan.DOOR_H
	for i, r in Plan.NORTH_ROOMS do
		local m, flush = Kit.chunk("NorthRoom" .. i .. "_Trim")
		local o0, o1 = r[1] + ri, r[2] - ri
		roomTrim(
			m,
			{ r[1] + rw, ny + rw, r[2] - rw, W1 },
			D.ROOM_FACE_S,
			o0,
			o1,
			Fitout.screenLeaves(o0, o1, northRoomGaps(i), r[1] + rw, r[2] - rw),
			D.ROOM_FACE_N
		)
		Kit.structural(m)
		flush(f)
	end
	for i, r in Plan.WEST_ROOMS do
		if i ~= restroomRoom() then
			local m, flush = Kit.chunk("WestRoom" .. i .. "_Trim")
			local o0, o1 = r[1] + ri, r[2] - ri
			roomTrim(
				m,
				{ wi, r[1] + rw, wx - rw, r[2] - rw },
				D.ROOM_FACE_E,
				o0,
				o1,
				Fitout.screenLeaves(o0, o1, { Plan.WEST_SCREEN_DOORS[i] }, r[1] + rw, r[2] - rw),
				D.ROOM_FACE_W
			)
			Kit.structural(m)
			flush(f)
		end
	end
	-- column cladding
	local zBase, bh = zL + D.RING_H, D.CLAD_BAND_H
	local zBaseTop = zBase + D.CLAD_BASE_H
	local cr = Plan.COL_R + D.CLAD_PROUD
	local decor = { decor = true }
	for _, c in Plan.COLS do
		if c[1] < Plan.INT_X then
			local m, flush = Kit.chunk("Cladding_" .. columnLabel(c))
			Kit.cylinder(m, "CladBase", c[1], c[2], zBase, zBaseTop, cr, F.HwaFloor, decor)
			for _, z in { zBaseTop, zDoor - bh, zC - bh } do
				Kit.cylinder(m, "CladBand", c[1], c[2], z, z + bh, cr, F.HwaTrim, decor)
			end
			Kit.structural(m)
			flush(f)
		end
	end
	local m, flush = Kit.chunk("Cladding_B2")
	local cx, cy = Plan.CROSS[1], Plan.CROSS[2]
	local a, b = Plan.CROSS_ARM / 2 + D.CLAD_PROUD, Plan.CROSS_SPAN / 2 + D.CLAD_PROUD
	Kit.box(m, "CladBase", cx - a, cy - b, zBase, cx + a, cy + b, zBaseTop, F.HwaFloor, decor)
	Kit.box(m, "CladBase", cx - b, cy - a, zBase, cx - a, cy + a, zBaseTop, F.HwaFloor, decor)
	Kit.box(m, "CladBase", cx + a, cy - a, zBase, cx + b, cy + a, zBaseTop, F.HwaFloor, decor)
	Kit.structural(m)
	flush(f)
	-- thresholds
	m, flush = Kit.chunk("Thresholds")
	local zT = zL + D.THRESHOLD_T
	local line, lineOpts = barNorthLine()
	local bd, h = Plan.BAR_DOOR, D.MULLION_D / 2
	Kit.box(m, "Threshold", bd[1], line.c - h, zL, bd[2], line.c + h, zT, F.HwaTrim, decor)
	local mu = D.MULLION / 2
	for i in Plan.NORTH_ROOMS do
		for _, g in northRoomGaps(i) do
			local c = ny + rw / 2
			Kit.box(m, "Threshold", g[1], c - mu, zL, g[2], c + mu, zT, F.HwaTrim, decor)
		end
	end
	for i in Plan.WEST_ROOMS do
		if i ~= restroomRoom() then
			local g, c = Plan.WEST_SCREEN_DOORS[i], wx - rw / 2
			Kit.box(m, "Threshold", c - mu, g[1], zL, c + mu, g[2], zT, F.HwaTrim, decor)
		end
	end
	local cd = Plan.CLUB_DOOR
	Kit.box(m, "Threshold", Plan.INT_X, cd[1], zL - D.FINISH_T, Plan.INT_X + Plan.INT_WALL, cd[2], zL, F.HwaTrim)
	Kit.structural(m)
	flush(f)
	-- the glass bar's door pulls: on the leaf nearest the line its line-side face, on the farthest its far face
	m, flush = Kit.chunk("BarDoorPulls")
	local panels = Facade.parkedPanels(line, bd, lineOpts)
	local zc, hl, set, pr = zL + Plan.COUNTER_Z, D.DOOR_PULL_L / 2, D.DOOR_PULL_SET, D.DOOR_PULL_R
	local function pull(q: Facade.Panel, out: number)
		local lead = q.p0 >= bd[2] and q.p0 + D.MULLION / 2 or q.p1 - D.MULLION / 2
		local face = line.c + q.off + out * h
		local function pt(o: number, z: number): (number, number, number)
			return lead, face + out * o, z
		end
		local ax, ay, az = pt(set, zc - hl)
		local bx, by, bz = pt(set, zc + hl)
		Kit.tube(m, "PullBar", ax, ay, az, bx, by, bz, pr, F.HwaTrim, decor)
		for _, z in { zc - hl + pr, zc + hl - pr } do
			local sx, sy, sz = pt(0, z)
			local ex, ey, ez = pt(set, z)
			Kit.tube(m, "PullStandoff", sx, sy, sz, ex, ey, ez, pr / 2, F.HwaTrim, decor)
		end
	end
	local near, far = panels[1], panels[1]
	for _, q in panels do
		near = math.abs(q.off) < math.abs(near.off) and q or near
		far = math.abs(q.off) > math.abs(far.off) and q or far
	end
	for _, q in panels do
		local away = q.off > 0 and 1 or -1
		if q == near then
			pull(q, -away)
		end
		if q == far then
			pull(q, away)
		end
	end
	flush(f)
	-- the glass bar's door portal (brief 21 item 12): brass casings on the walkway side of the north line, the jambs on
	-- the opening's edges from the floor to the door head and the head across both, meeting flush on the head's
	-- underside; the lit line centred in the reveal (the jambs' inner faces and the head's soffit), the jambs' runs
	-- meeting the head's flush; the BAR plaque over the head on the transom glass, its halo behind it
	m, flush = Kit.chunk("BarPortal")
	local pw, pd, lw, lt = D.BAR_PORTAL_W, D.BAR_PORTAL_D, D.BAR_PORTAL_LED_W, D.BAR_PORTAL_LED_T
	local o0, o1 = h, h + pd -- off the line's centre, walkway side (the parked leaves are on the other)
	local l0 = o0 + (pd - lw) / 2
	local zHead = zDoor + pw
	local function side(name, a0, a1, z0, z1, oo0, oo1, finish)
		return Fitout.offFace(m, name, "x", a0, a1, line.c, 1, oo0, oo1, z0, z1, finish, decor)
	end
	side("PortalJambW", bd[1] - pw, bd[1], zL, zDoor, o0, o1, F.BarPortal)
	side("PortalJambE", bd[2], bd[2] + pw, zL, zDoor, o0, o1, F.BarPortal)
	side("PortalHead", bd[1] - pw, bd[2] + pw, zDoor, zHead, o0, o1, F.BarPortal)
	side("PortalLineW", bd[1], bd[1] + lt, zL, zDoor - lt, l0, l0 + lw, F.BarPortalLed)
	side("PortalLineE", bd[2] - lt, bd[2], zL, zDoor - lt, l0, l0 + lw, F.BarPortalLed)
	Kit.light(side("PortalLineHead", bd[1], bd[2], zDoor - lt, zDoor, l0, l0 + lw, F.BarPortalLed), "BarPortal")
	local pcx, phw, pha = (bd[1] + bd[2]) / 2, D.BAR_PLAQUE_W / 2, D.BAR_PLAQUE_HALO
	local pz0 = zHead + D.BAR_PLAQUE_SET
	local pz1 = pz0 + D.BAR_PLAQUE_H
	local g = D.GLASS_T / 2 -- the transom glass's walkway face
	local halo = side("PlaqueHalo", pcx - phw - pha, pcx + phw + pha, pz0 - pha, pz1 + pha, g, g + lt, F.BarPortalLed)
	Kit.light(halo, "BarPlaque", Fitout.SIDE_FACE[Fitout.outSide("x", 1)])
	local face = side("BarPlaque", pcx - phw, pcx + phw, pz0, pz1, g + lt, g + lt + D.PLAQUE_T, F.BarPlaque)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Fitout.SIDE_FACE[Fitout.outSide("x", 1)]
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = D.PLAQUE_PPS
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = "BAR"
	label.Font = D.SIGN_FONT
	label.TextSize = D.BAR_PLAQUE_TEXT * D.PLAQUE_PPS
	label.TextColor3 = Kit.LightColor
	label.Parent = gui
	gui.Parent = face
	flush(f)
	-- exit signs
	m, flush = Kit.chunk("ExitSigns")
	local zFoot = zC - D.EXIT_SIGN_DROP - D.EXIT_SIGN_H
	for _, e in Plan.HWA_EXIT_SIGNS do
		local x, y, yaw = e[1], e[2], e[3]
		assert(yaw == Fitout.FACING.N or yaw == Fitout.FACING.S, "HWA_EXIT_SIGNS: a sign faces north or south")
		local out = yaw == Fitout.FACING.N and 1 or -1
		Circulation.exitSign(m, "x", x, y - out * D.EXIT_SIGN_T / 2, out, zFoot, zC)
	end
	flush(f)
	-- the staff-only plate over the service-lift door
	m, flush = Kit.chunk("StaffSign")
	local sl, ssw, ssh = Plan.SVC_DOOR_LOWER, D.STAFF_SIGN_W / 2, D.STAFF_SIGN_H
	local scx, scz = (sl[1] + sl[2]) / 2, zDoor + ssh
	local plate = Fitout.offFace(
		m,
		"StaffSign",
		"x",
		scx - ssw,
		scx + ssw,
		Plan.CORE[4],
		1,
		0,
		D.PLAQUE_T,
		scz - ssh / 2,
		scz + ssh / 2,
		F.HwaTrim,
		decor
	)
	local staffGui = Instance.new("SurfaceGui")
	staffGui.Face = Fitout.SIDE_FACE[Fitout.outSide("x", 1)]
	staffGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	staffGui.PixelsPerStud = D.PLAQUE_PPS
	staffGui.LightInfluence = 0
	local staffLabel = Instance.new("TextLabel")
	staffLabel.Size = UDim2.fromScale(1, 1)
	staffLabel.BackgroundTransparency = P.Invisible.Transparency
	staffLabel.Text = "직원 전용\nSTAFF ONLY"
	staffLabel.Font = D.SIGN_FONT
	staffLabel.TextSize = D.STAFF_SIGN_TEXT * D.PLAQUE_PPS
	staffLabel.TextColor3 = F.HwaPiping[2]
	staffLabel.Parent = staffGui
	staffGui.Parent = plate
	flush(f)
end

return {
	zones = Zones,
}
