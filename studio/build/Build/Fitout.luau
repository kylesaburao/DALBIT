-- Fit-out constructors: block with a recessed kick, optional panel seams and a brass line
-- (desks, consoles, counters), brass wordmark plate, walkable water channel with stone cubes,
-- standing table, low sofa, low table, small table lamp, built-in banquette with its seats, a
-- bare angular tree from straight segments (optionally with foliage), the kitchen's pieces:
-- counter with a work top and cut-outs, undercounter doors, cooking-line appliance, glass
-- display case (and the layout of its inside), trough hood; and the portal garden's:
-- board-formed planter trough, lounger, long stone bench; and the lower floor's: seat block and
-- armchair, U booth, back-bar, bar foot rail, ember trench, ceiling cove, room screens, bookcase door;
-- and UMBRA's: placing a piece built about the origin, round table, chandelier, inlaid rug, bulkhead,
-- pilaster, sconce, backlit panel.
-- Each builds into the model it is given; the caller chunks one object per model.
-- Plan rects are {x0, y0, x1, y1}; sides are "S", "N", "W", "E".
-- Mirror of studio/build/Build/Fitout.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Surfaces = require(script.Parent.Surfaces)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Fitout = {}

local WORDMARK = "달빛 · DALBIT" -- README section 15
local TURN = 2 * math.pi -- a full turn, in radians

local OPPOSITE = { S = "N", N = "S", W = "E", E = "W" }
-- the two sides square to a side, in plan order
local BESIDE = { S = { "W", "E" }, N = { "W", "E" }, W = { "S", "N" }, E = { "S", "N" } }
-- the plan yaw of a seat facing toward a side
local FACING = { N = 0, S = 180, W = 90, E = -90 }
-- The face of an unturned part that looks toward each plan side (plan north is world -Z).
local SIDE_FACE = { N = Enum.NormalId.Front, S = Enum.NormalId.Back, E = Enum.NormalId.Right, W = Enum.NormalId.Left }

-- Rect r with its `side` edge moved d inward.
local function inset(r, side, d)
	if side == "S" then
		return { r[1], r[2] + d, r[3], r[4] }
	elseif side == "N" then
		return { r[1], r[2], r[3], r[4] - d }
	elseif side == "W" then
		return { r[1] + d, r[2], r[3], r[4] }
	end
	return { r[1], r[2], r[3] - d, r[4] }
end

-- Rect on the `side` face of rect r, from o0 to o1 out from the face (negative offsets run
-- inside); along the face from a0 to a1 (plan x on "S"/"N", plan y on "W"/"E"), default its
-- whole length.
local function faceRect(r, side, o0, o1, a0, a1)
	local across = side == "S" or side == "N"
	a0, a1 = a0 or (across and r[1] or r[2]), a1 or (across and r[3] or r[4])
	if side == "S" then
		return { a0, r[2] - o1, a1, r[2] - o0 }
	elseif side == "N" then
		return { a0, r[4] + o0, a1, r[4] + o1 }
	elseif side == "W" then
		return { r[1] - o1, a0, r[1] - o0, a1 }
	end
	return { r[3] + o0, a0, r[3] + o1, a1 }
end

-- Box over faceRect(r, side, o0, o1, a0, a1) from z0 to z1.
local function onFace(m, name, r, side, o0, o1, z0, z1, finish, opts, a0, a1)
	local q = faceRect(r, side, o0, o1, a0, a1)
	return Kit.box(m, name, q[1], q[2], z0, q[3], q[4], z1, finish, opts)
end

-- The ends a0, a1 of the `side` face of rect r along that face.
local function faceSpan(r, side)
	if side == "S" or side == "N" then
		return r[1], r[3]
	end
	return r[2], r[4]
end

-- Seam cutters for the `side` face of rect r from z0 to z1: vertical grooves SEAM_W wide and
-- RECESS deep dividing the face into panels close to PANEL_W wide.
local function seams(r, side, z0, z1)
	local a0, a1 = faceSpan(r, side)
	local n = math.max(1, math.round((a1 - a0) / D.PANEL_W))
	local o, w = D.CSG_OVERRUN, D.SEAM_W / 2
	local out = {}
	for i = 1, n - 1 do
		local a = a0 + i * (a1 - a0) / n
		table.insert(out, onFace(nil, "Seam", r, side, -D.RECESS, o, z0 - o, z1 + o, P.Stainless, nil, a - w, a + w))
	end
	return out
end

-- Block over rect r from z0 to z1 in `finish`, on a kick KICK_H high set back KICK_D on
-- each side listed in opts.kick (a set of sides). opts.brass: the side whose face carries a
-- brass line BRASS_LINE high along its top edge, BRASS_LINE_D proud of the face, in opts.lineFinish
-- (default Brass). opts.led: the side whose face carries a LedWhite strip GLOW_W high along its top
-- edge, DIFFUSER_T proud.
-- opts.seams: a set of sides whose faces get recessed panel seams; opts.cutters: further
-- unparented parts cut from the block. With either, the block above the kick is a union.
-- opts.holes: rects left open through the block above the kick, which is then built as the
-- pieces round them (no CSG).
function Fitout.block(m, name, r, z0, z1, finish, opts)
	local kick = opts.kick or {}
	local k = D.KICK_D
	local zKick = z0 + D.KICK_H
	local cutters = table.clone(opts.cutters or {})
	for side in opts.seams or {} do
		for _, c in seams(r, side, zKick, z1) do
			table.insert(cutters, c)
		end
	end
	if #cutters > 0 then
		Kit.subtract(m, name, Kit.box(nil, name, r[1], r[2], zKick, r[3], r[4], z1, finish), cutters, finish)
	else
		for _, q in Surfaces.minus(r, opts.holes or {}) do
			Kit.box(m, name, q[1], q[2], zKick, q[3], q[4], z1, finish)
		end
	end
	Kit.box(m, name .. "Kick", r[1] + (kick.W and k or 0), r[2] + (kick.S and k or 0), z0,
		r[3] - (kick.E and k or 0), r[4] - (kick.N and k or 0), zKick, finish)
	if opts.brass then
		onFace(m, name .. "BrassLine", r, opts.brass, 0, D.BRASS_LINE_D, z1 - D.BRASS_LINE, z1, opts.lineFinish or P.Brass,
			{ decor = true })
	end
	if opts.led then
		local led = onFace(m, name .. "Led", r, opts.led, 0, D.DIFFUSER_T, z1 - D.GLOW_W, z1, P.LedWhite, { decor = true })
		Kit.light(led, "Led", SIDE_FACE[opts.led])
	end
	return m
end

-- Dark-stone wordmark plate centred on (cx, cz) on a face at plan y = cy that looks
-- along plan y `outward` (+1 north, -1 south), with "달빛 · DALBIT" in brass on a SurfaceGui,
-- and its washer light on a hidden carrier WORDMARK_WASH_D out from the plate face.
function Fitout.wordmark(m, name, cx, cy, cz, outward)
	local w, h = D.WORDMARK_W / 2, D.WORDMARK_H / 2
	local plate = Kit.box(m, name, cx - w, cy, cz - h, cx + w, cy + outward * D.WORDMARK_T, cz + h, P.BlackStone,
		{ decor = true })
	local gui = Instance.new("SurfaceGui")
	-- plan north is world -Z, the part's Front face
	gui.Face = outward > 0 and Enum.NormalId.Front or Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = D.WORDMARK_PPS
	gui.LightInfluence = D.WORDMARK_LIGHT
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = WORDMARK
	label.Font = Enum.Font.GothamMedium
	label.TextSize = D.WORDMARK_TEXT * D.WORDMARK_PPS
	label.TextColor3 = P.Brass[2]
	label.Parent = gui
	gui.Parent = plate
	local t, wy = D.CARRIER_T / 2, cy + outward * (D.WORDMARK_T + D.WORDMARK_WASH_D)
	local wash = Kit.box(m, name .. "Wash", cx - t, wy - t, cz - t, cx + t, wy + t, cz + t, P.Invisible, { decor = true })
	Kit.light(wash, "WordmarkWash")
	return plate
end

-- Walkable water channel over rect r: a flush black-stone kerb KERB wide round it from the
-- basin bottom zBasin up to the floor zFloor; inside it the water, WATER_T thick with its
-- surface at zWater, over a hidden basin body; and the stone cubes (rects, in order along the
-- channel) standing in the water from the basin, their tops alternately CUBE_LOW and
-- CUBE_HIGH above the floor.
function Fitout.channel(m, r, zFloor, zWater, zBasin, cubes)
	local k = D.KERB
	local s = P.BlackStone
	Kit.box(m, "KerbS", r[1], r[2], zBasin, r[3], r[2] + k, zFloor, s)
	Kit.box(m, "KerbN", r[1], r[4] - k, zBasin, r[3], r[4], zFloor, s)
	Kit.box(m, "KerbW", r[1], r[2] + k, zBasin, r[1] + k, r[4] - k, zFloor, s)
	Kit.box(m, "KerbE", r[3] - k, r[2] + k, zBasin, r[3], r[4] - k, zFloor, s)
	local zBed = zWater - D.WATER_T
	Kit.box(m, "Water", r[1] + k, r[2] + k, zBed, r[3] - k, r[4] - k, zWater, P.Water)
	Kit.box(m, "Basin", r[1] + k, r[2] + k, zBasin, r[3] - k, r[4] - k, zBed, s)
	local high = false
	for _, c in cubes do
		Kit.box(m, "Cube", c[1], c[2], zBed, c[3], c[4], zFloor + (high and D.CUBE_HIGH or D.CUBE_LOW), s)
		high = not high
	end
	return m
end

-- Standing table centred on (cx, cy) on the floor zFloor: a STAND_TOP square dark-stone top
-- TABLE_TOP_T thick with its top surface COUNTER_Z above the floor, on a PEDESTAL_W square
-- pedestal standing on a low base plate.
function Fitout.standingTable(m, cx, cy, zFloor)
	local zTop = zFloor + Plan.COUNTER_Z
	local zUnder = zTop - Plan.TABLE_TOP_T
	local zBase = zFloor + D.STAND_BASE_T
	local t, p, b = Plan.STAND_TOP / 2, Plan.PEDESTAL_W / 2, D.STAND_BASE / 2
	Kit.box(m, "Base", cx - b, cy - b, zFloor, cx + b, cy + b, zBase, P.BlackStone)
	Kit.box(m, "Pedestal", cx - p, cy - p, zBase, cx + p, cy + p, zUnder, P.BlackStone)
	Kit.box(m, "Top", cx - t, cy - t, zUnder, cx + t, cy + t, zTop, P.BlackStone)
	return m
end

-- n Seats from z0 to z1 filling rect r in a row along plan `axis` ("x" or "y"), each facing
-- plan yaw `yaw`, across the row (a Seat's own x runs along the row).
local function seatRow(m, r, axis, n, z0, z1, yaw, finish)
	local a0, a1, c0, c1 = r[1], r[3], r[2], r[4]
	if axis == "y" then
		a0, a1, c0, c1 = r[2], r[4], r[1], r[3]
	end
	local len = (a1 - a0) / n
	for i = 1, n do
		local a, c = a0 + (i - 1) * len + len / 2, (c0 + c1) / 2
		local x, y = c, a
		if axis == "x" then
			x, y = a, c
		end
		Kit.boxAt(m, "Seat", x, y, (z0 + z1) / 2, len, c1 - c0, z1 - z0, yaw, finish, { className = "Seat" })
	end
end

-- Low sofa over rect r, long axis north-south, its back on the `back` side ("W" or "E") and
-- facing the other way, on the floor zFloor: an oak plinth set back BASE_INSET, a back up to
-- zBack, chunky arms at both ends up to SOFA_ARM_H, and between the arms one Seat cushion per
-- SEAT_PITCH of sofa length with its top at zSeat.
function Fitout.sofa(m, r, back, zFloor, zSeat, zBack)
	local u, bi = F.Upholstery, D.BASE_INSET
	local zc = zSeat - D.CUSHION_T
	Kit.box(m, "Plinth", r[1] + bi, r[2] + bi, zFloor, r[3] - bi, r[4] - bi, zc, P.Oak)
	local x0, x1, yaw
	if back == "W" then
		Kit.box(m, "Back", r[1], r[2], zc, r[1] + D.SOFA_BACK_T, r[4], zBack, u)
		x0, x1, yaw = r[1] + D.SOFA_BACK_T, r[3], -90
	else
		Kit.box(m, "Back", r[3] - D.SOFA_BACK_T, r[2], zc, r[3], r[4], zBack, u)
		x0, x1, yaw = r[1], r[3] - D.SOFA_BACK_T, 90
	end
	local a = D.SOFA_ARM_W
	local zArm = zFloor + D.SOFA_ARM_H
	Kit.box(m, "ArmS", x0, r[2], zc, x1, r[2] + a, zArm, u)
	Kit.box(m, "ArmN", x0, r[4] - a, zc, x1, r[4], zArm, u)
	local n = math.floor((r[4] - r[2]) / Plan.SEAT_PITCH)
	seatRow(m, { x0, r[2] + a, x1, r[4] - a }, "y", n, zc, zSeat, yaw, u)
	return m
end

-- A banquette's cushion rect: rect r less its back rail, BACK_T deep on the `back` side.
local function cushion(r, back)
	return inset(r, back, D.BACK_T)
end

-- Built-in banquette over rect r, its back on the `back` side, on the floor zFloor: a back rail
-- BACK_T deep along that side from the floor up to zBack; in front of it a body (a SEAT_T board
-- under the cushion on a base set back BASE_INSET at the front and both ends) and a cushion with its
-- top at zSeat. The cushion is left out over `spans` ({a0, a1} each, along the banquette), where
-- Fitout.banquetteSeat builds the Seats. Finishes f (default oak with a cream cushion): rail, body
-- (and base), cushion; f.cap: a line (decor) BRASS_LINE_D thick on the rail's top.
function Fitout.banquette(m, r, back, zFloor, zSeat, zBack, spans, f)
	f = f or { rail = P.Oak, body = P.Oak, cushion = F.Upholstery }
	local c = cushion(r, back)
	local zc = zSeat - D.CUSHION_T
	local zb = zc - D.SEAT_T
	local bi = D.BASE_INSET
	onFace(m, "Rail", r, back, -D.BACK_T, 0, zFloor, zBack, f.rail)
	if f.cap then
		onFace(m, "RailCap", r, back, -D.BACK_T, 0, zBack, zBack + D.BRASS_LINE_D, f.cap, { decor = true })
	end
	Kit.box(m, "Body", c[1], c[2], zb, c[3], c[4], zc, f.body)
	local base = inset(c, OPPOSITE[back], bi)
	for _, side in BESIDE[back] do
		base = inset(base, side, bi)
	end
	Kit.box(m, "Base", base[1], base[2], zFloor, base[3], base[4], zb, f.body)
	local alongX = back == "N" or back == "S"
	local holes = {}
	for _, s in spans do
		table.insert(holes, alongX and { s[1], c[2], s[2], c[4] } or { c[1], s[1], c[3], s[2] })
	end
	for _, q in Surfaces.minus(c, holes) do
		Kit.box(m, "Cushion", q[1], q[2], zc, q[3], q[4], zSeat, f.cushion)
	end
	return m
end

-- One banquette Seat `len` long (default SEAT_PITCH) along the banquette, centred at a along it in
-- the cushion of banquette r (back on the `back` side), its top at zSeat, facing plan yaw `yaw`, in
-- `finish` (default the cream Upholstery); returns its span {a0, a1}.
function Fitout.banquetteSeat(m, name, r, back, a, zSeat, yaw, len, finish)
	local c = cushion(r, back)
	local zc = zSeat - D.CUSHION_T
	len = len or Plan.SEAT_PITCH
	finish = finish or F.Upholstery
	local h = len / 2
	if back == "N" or back == "S" then
		Kit.boxAt(m, name, a, (c[2] + c[4]) / 2, (zc + zSeat) / 2, len, c[4] - c[2], D.CUSHION_T, yaw, finish,
			{ className = "Seat" })
	else
		-- facing east or west, the Seat's own x (its length) lies along plan y
		Kit.boxAt(m, name, (c[1] + c[3]) / 2, a, (zc + zSeat) / 2, len, c[3] - c[1], D.CUSHION_T, yaw, finish,
			{ className = "Seat" })
	end
	return { a - h, a + h }
end

-- Oak lounger over rect r, long axis north-south, its back at the `back` end ("S" or "N"), on
-- the floor zFloor: an oak base set back BASE_INSET on every side under an oak frame SEAT_T
-- thick over the whole of r; on the frame a cream cushion CUSHION_T thick over the whole of r,
-- its top at zSeat, which is the lounger's one Seat (long axis along plan y) facing plan yaw
-- `yaw` (away from the back); and on the cushion at the back end an upholstered back block
-- LOUNGER_BACK_D long up to zBack. All four collide.
function Fitout.lounger(m, r, back, zFloor, zSeat, zBack, yaw)
	local zc = zSeat - D.CUSHION_T
	local zb = zc - D.SEAT_T
	local bi = D.BASE_INSET
	Kit.box(m, "Base", r[1] + bi, r[2] + bi, zFloor, r[3] - bi, r[4] - bi, zb, P.Oak)
	Kit.box(m, "Frame", r[1], r[2], zb, r[3], r[4], zc, P.Oak)
	Kit.boxAt(m, "Seat", (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, (zc + zSeat) / 2, r[3] - r[1], r[4] - r[2], D.CUSHION_T,
		yaw, F.Upholstery, { className = "Seat" })
	onFace(m, "Back", r, back, -D.LOUNGER_BACK_D, 0, zSeat, zBack, F.Upholstery)
	return m
end

-- Long stone bench over rect r in `finish`, on the floor zFloor: a block (Fitout.block) with a
-- recessed kick on every side for a shadow gap, up to SEAT_T under zSeat, and on it a row of
-- Seats SEAT_T thick along the bench's long axis, one per whole SEAT_PITCH of its length,
-- their tops at zSeat, facing plan yaw `yaw` (across the bench).
function Fitout.bench(m, r, zFloor, zSeat, yaw, finish)
	local zb = zSeat - D.SEAT_T
	Fitout.block(m, "Bench", r, zFloor, zb, finish, { kick = { S = true, N = true, W = true, E = true } })
	local axis, len = "x", r[3] - r[1]
	if r[4] - r[2] > len then
		axis, len = "y", r[4] - r[2]
	end
	seatRow(m, r, axis, math.floor(len / Plan.SEAT_PITCH), zb, zSeat, yaw, finish)
	return m
end

-- Board-formed planter trough over rect r from the floor z0 to its rim z1 in `finish`, in
-- Kit.bands toned +/-TONE: a solid band where the band lies below the grass surface zGrass,
-- walls PLANTER_WALL thick round the grass above; inside the walls `fill` up to zGrass; and a
-- brass line BRASS_LINE high round the rim's outer faces, BRASS_LINE_D proud (one union, decor).
function Fitout.trough(m, r, z0, z1, zGrass, finish, fill)
	local t = D.PLANTER_WALL
	local inner = { r[1] + t, r[2] + t, r[3] - t, r[4] - t }
	local zFill = z0
	for _, b in Kit.bands(z0, z1) do
		local o = { color = Kit.tone(finish[2], b[3] * D.TONE) }
		if b[2] <= zGrass then
			Kit.box(m, "Trough", r[1], r[2], b[1], r[3], r[4], b[2], finish, o)
			zFill = b[2]
		else
			for _, q in Surfaces.minus(r, { inner }) do
				Kit.box(m, "Trough", q[1], q[2], b[1], q[3], q[4], b[2], finish, o)
			end
		end
	end
	Kit.box(m, "Grass", inner[1], inner[2], zFill, inner[3], inner[4], zGrass, fill)
	local d, o = D.BRASS_LINE_D, D.CSG_OVERRUN
	local zl = z1 - D.BRASS_LINE
	Kit.subtract(m, "BrassLine", Kit.box(nil, "BrassLine", r[1] - d, r[2] - d, zl, r[3] + d, r[4] + d, z1, P.Brass),
		{ Kit.box(nil, "Cut", r[1], r[2], zl - o, r[3], r[4], z1 + o, P.Brass) }, P.Brass, { decor = true })
	return m
end

-- Low table over rect r in `finish` (default Oak): a LOUNGE_TOP_T top with its top at zTop on a
-- base set back TABLE_BASE_INSET, standing on the floor zFloor.
function Fitout.loungeTable(m, r, zFloor, zTop, finish)
	finish = finish or P.Oak
	local zUnder = zTop - D.LOUNGE_TOP_T
	local i = D.TABLE_BASE_INSET
	Kit.box(m, "TableBase", r[1] + i, r[2] + i, zFloor, r[3] - i, r[4] - i, zUnder, finish)
	Kit.box(m, "TableTop", r[1], r[2], zUnder, r[3], r[4], zTop, finish)
	return m
end

-- Small table lamp centred on (cx, cy) standing on z: a base in `finish` (default Brass) and a cream
-- shade, decor, with the lamp's light in the shade (which casts no shadow, so as not to box it in).
function Fitout.lamp(m, cx, cy, z, finish)
	local b, s = D.LAMP_BASE / 2, D.LAMP_SHADE / 2
	local zb = z + D.LAMP_BASE_H
	Kit.box(m, "LampBase", cx - b, cy - b, z, cx + b, cy + b, zb, finish or P.Brass, { decor = true })
	local shade = Kit.box(m, "LampShade", cx - s, cy - s, zb, cx + s, cy + s, zb + D.LAMP_SHADE_H, F.Upholstery,
		{ decor = true, CastShadow = false })
	Kit.light(shade, "Lamp")
	return m
end

-- Bare angular tree from straight square segments, deterministic for spec.seed, standing on
-- plan (x, y) at zBase. spec:
--   height        rise of each stem above zBase
--   trunk         stem section at the base; each level is `taper` times the one below
--   stems         stems from the base, spread evenly round the compass
--   levels        straight segments per stem; from each joint a branch leaves to alternate sides
--   lean, kink    degrees: stem lean from vertical; +/- random turn of lean and heading per segment
--   branch        degrees: branch lean beyond its stem's
--   branchLen     branch length as a fraction of its stem segment
--   finish        bark finish
--   collideBelow  segments whose lower end is below this z collide; the rest are decor
--   foliage       optional {finish, size}: a foliage cube on every stem and branch tip (decor)
function Fitout.tree(m, x, y, zBase, spec)
	local rng = Random.new(spec.seed)
	local rise = spec.height / spec.levels
	local function jitter(deg)
		return math.rad(rng:NextNumber(-deg, deg))
	end
	-- a segment from a along (tilt, heading), run half its section past both ends so the
	-- joints close at the kinks; foliage on it when it is a tip; returns its end point
	local function piece(name, a, tilt, heading, len, w, tip)
		local dx, dy, dz = math.sin(tilt) * math.cos(heading), math.sin(tilt) * math.sin(heading), math.cos(tilt)
		local b = { a[1] + dx * len, a[2] + dy * len, a[3] + dz * len }
		local e = w / 2
		local z0 = a[3] - dz * e
		Kit.segment(m, name, a[1] - dx * e, a[2] - dy * e, z0, b[1] + dx * e, b[2] + dy * e, b[3] + dz * e, w,
			spec.finish, if z0 < spec.collideBelow then nil else { decor = true })
		if tip and spec.foliage then
			local s = spec.foliage.size
			Kit.boxAt(m, "Foliage", b[1], b[2], b[3], s, s, s, 0, spec.foliage.finish, { decor = true })
		end
		return b
	end
	for s = 1, spec.stems do
		local heading = TURN * (s - 1) / spec.stems + jitter(spec.kink)
		local a, w, side = { x, y, zBase }, spec.trunk, 1
		for k = 1, spec.levels do
			local tilt = math.rad(spec.lean) + jitter(spec.kink)
			local h = heading + jitter(spec.kink)
			local len = rise / math.cos(tilt)
			if k > 1 then
				piece("Branch", a, tilt + math.rad(spec.branch), h + side * math.rad(90), spec.branchLen * len,
					w * spec.taper, true)
				side = -side
			end
			a = piece("Stem", a, tilt, h, len, w, k == spec.levels)
			w *= spec.taper
		end
	end
	return m
end

-- Counter over rect r from the floor z0 to its work top z1 in `finish`: a TOP_T work top over
-- the whole of r, on a body set back FRONT_SET on each side in opts.fronts (where
-- Fitout.doors puts its doors), with opts.kick and opts.seams as Fitout.block takes them.
-- opts.cuts: list of {rect, depth}, each cut from the work top down `depth` (through the top,
-- and into the body when deeper than TOP_T).
function Fitout.counter(m, name, r, z0, z1, finish, opts)
	local fronts, s = opts.fronts or {}, D.FRONT_SET
	local body = {
		r[1] + (fronts.W and s or 0), r[2] + (fronts.S and s or 0),
		r[3] - (fronts.E and s or 0), r[4] - (fronts.N and s or 0),
	}
	local zt, o = z1 - D.TOP_T, D.CSG_OVERRUN
	local topCuts, bodyCuts = {}, {}
	for _, c in opts.cuts or {} do
		local h, zc = c[1], z1 - c[2]
		table.insert(topCuts, Kit.box(nil, "Cut", h[1], h[2], zt - o, h[3], h[4], z1 + o, finish))
		if zc < zt then
			table.insert(bodyCuts, Kit.box(nil, "Cut", h[1], h[2], zc, h[3], h[4], zt + o, finish))
		end
	end
	Fitout.block(m, name, body, z0, zt, finish, { kick = opts.kick, seams = opts.seams, cutters = bodyCuts })
	if #topCuts > 0 then
		Kit.subtract(m, name .. "Top", Kit.box(nil, name .. "Top", r[1], r[2], zt, r[3], r[4], z1, finish), topCuts,
			finish)
	else
		Kit.box(m, name .. "Top", r[1], r[2], zt, r[3], r[4], z1, finish)
	end
	return m
end

-- Undercounter doors on the `side` face of counter r (built by Fitout.counter with that side
-- in opts.fronts) from a0 to a1 along the face and z0 to z1: n panels (default: as many as
-- make them closest to PANEL_W wide) SEAM_W apart against the set-back body, each with a bar
-- handle (decor) HANDLE_DROP below its top whose face is flush with r.
function Fitout.doors(m, name, r, side, a0, a1, z0, z1, finish, n)
	n = n or math.max(1, math.round((a1 - a0) / D.PANEL_W))
	local w, g = (a1 - a0) / n, D.SEAM_W / 2
	local hd, hi = D.HANDLE_D, D.HANDLE_INSET
	local zh = z1 - D.HANDLE_DROP
	for i = 0, n - 1 do
		local b0, b1 = a0 + i * w + g, a0 + (i + 1) * w - g
		onFace(m, name, r, side, -D.FRONT_SET, -hd, z0, z1, finish, nil, b0, b1)
		onFace(m, name .. "Handle", r, side, -hd, 0, zh - D.HANDLE_H, zh, finish, { decor = true }, b0 + hi, b1 - hi)
	end
	return m
end

-- The plate of an appliance whose unit runs a0..a1 along the `side` face of counter r: the
-- unit across the whole counter, EQUIP_INSET in from the unit's ends and the counter's edges.
function Fitout.plate(r, side, a0, a1)
	local i = D.EQUIP_INSET
	if side == "W" or side == "E" then
		return { r[1] + i, a0 + i, r[3] - i, a1 - i }
	end
	return { a0 + i, r[2] + i, a1 - i, r[4] - i }
end

-- Cooking-line appliance in counter r (floor z0, work top z1; built by Fitout.counter with the
-- unit's plate cut out of the top and `side` in opts.fronts), its unit a0..a1 along the
-- `side` face: a dark Grate plate in the cut-out RECESS below the work top, a stainless knob
-- rail (decor) filling the front set-back under the top, and a door with its handle below.
function Fitout.appliance(m, name, r, side, a0, a1, z0, z1)
	local p = Fitout.plate(r, side, a0, a1)
	local zt = z1 - D.TOP_T
	Kit.box(m, name, p[1], p[2], zt, p[3], p[4], z1 - D.RECESS, P.Grate)
	local zr = zt - D.KNOB_RAIL_H
	local g = D.SEAM_W / 2
	onFace(m, name .. "KnobRail", r, side, -D.FRONT_SET, 0, zr, zt, P.Stainless, { decor = true }, a0 + g, a1 - g)
	Fitout.doors(m, name .. "Door", r, side, a0, a1, z0 + D.KICK_H, zr - D.SEAM_W, P.Stainless, 1)
	return m
end

-- The inside of a display case over rect r facing `front` with its body up to zCase and its
-- glass up to z1 (Fitout.displayCase): zGlass, the glass top's underside; shelf and zShelf,
-- the inner shelf's rect (the back half behind the front glass) and its top, half way up the
-- case; floor and zFloor, the body's top in front of the shelf, inside the front glass; zLip,
-- the underside of the glow lips along the front glass.
function Fitout.caseLayout(r, front, zCase, z1)
	local g = D.GLASS_T
	local zg = z1 - g
	local depth = (front == "S" or front == "N") and r[4] - r[2] or r[3] - r[1]
	return {
		zGlass = zg,
		shelf = faceRect(r, OPPOSITE[front], -(depth - g) / 2, 0),
		zShelf = (zCase + zg) / 2,
		floor = faceRect(r, front, -(depth + g) / 2, -g),
		zFloor = zCase,
		zLip = zg - D.RECESS - D.DIFFUSER_T,
	}
end

-- Glass display case over rect r facing `front`, on the floor z0: a stainless body with
-- panel seams on its front, on a kick front and back, up to zCase; above it a Glass front and
-- a Glass top up to z1, open at the back (the staff side) and closed at the ends by what r
-- abuts. Inside (Fitout.caseLayout): a stainless shelf over the back half, half way up the
-- case, and along the front glass under the top a Glow strip (decor) GLOW_W wide set RECESS
-- up between two stainless lips, lighting down into the case.
function Fitout.displayCase(m, r, front, z0, zCase, z1)
	local back = OPPOSITE[front]
	Fitout.block(m, "Body", r, z0, zCase, P.Stainless, {
		kick = { [front] = true, [back] = true }, seams = { [front] = true },
	})
	local c = Fitout.caseLayout(r, front, zCase, z1)
	local g = D.GLASS_T
	local zg = c.zGlass
	onFace(m, "Glass", r, front, -g, 0, zCase, zg, P.Glass)
	Kit.box(m, "GlassTop", r[1], r[2], zg, r[3], r[4], z1, P.Glass)
	local s, zs = c.shelf, c.zShelf
	Kit.box(m, "Shelf", s[1], s[2], zs - D.CASE_SHELF_T, s[3], s[4], zs, P.Stainless)
	local l, w = D.GLOW_LIP, D.GLOW_W
	local zl = c.zLip
	onFace(m, "GlowLip", r, front, -(g + l), -g, zl, zg, P.Stainless)
	local glow = onFace(m, "Glow", r, front, -(g + l + w), -(g + l), zg - D.DIFFUSER_T, zg, P.Glow, { decor = true })
	Kit.light(glow, "CaseGlow")
	onFace(m, "GlowLip", r, front, -(g + 2 * l + w), -(g + l + w), zl, zg, P.Stainless)
	return m
end

-- Trough extraction hood TROUGH_L long along plan y, TROUGH_D deep and TROUGH_H high, centred
-- on plan (cx, cy) with its underside at z: a matte black body over TROUGH_SLOTS Grate slot
-- strips (decor) spaced evenly across its underside and running its length inside its
-- HOOD_WALL ends, hung on a HANGER-square hanger (decor) TROUGH_INSET in from each end
-- at plan x hx, up to zHang; its light shines down from the body.
function Fitout.troughHood(m, cx, cy, z, hx, zHang)
	local l, d = D.TROUGH_L / 2, D.TROUGH_D / 2
	local zb, zt = z + D.TROUGH_SLOT_T, z + D.TROUGH_H
	local body = Kit.box(m, "Trough", cx - d, cy - l, zb, cx + d, cy + l, zt, P.Hood)
	Kit.light(body, "Trough")
	local n, w, e = D.TROUGH_SLOTS, D.TROUGH_SLOT_W / 2, D.HOOD_WALL
	for i = 1, n do
		local sx = cx - d + i * D.TROUGH_D / (n + 1)
		Kit.box(m, "Slot", sx - w, cy - l + e, z, sx + w, cy + l - e, zb, P.Grate, { decor = true })
	end
	local hh, hi = D.HANGER / 2, D.TROUGH_INSET
	for _, hy in { cy - l + hi, cy + l - hi } do
		Kit.box(m, "Hanger", hx - hh, hy - hh, zt, hx + hh, hy + hh, zHang, P.Grate, { decor = true })
	end
	return m
end

-- ---------------------------------------------------------------- lower floor
-- Seat block over rect r, its back on the `back` side and facing away from it, on the floor
-- zFloor: a back opts.backT deep (default BACK_T) from the floor up to zBack; in front of it a base
-- set back BASE_INSET on its open sides, up to the Seat; and the Seat, opts.seatT thick (default
-- SEAT_T) with its top at zSeat. opts.arms {w, z}: an arm w wide on each side beside the back, from
-- the base up to z, with the Seat between them (an armchair). opts.seats: that many Seats side by
-- side (a sofa; default one). opts.seatD: the Seats only that deep, against the back, with a plain
-- cushion in front of them (the avatar sits deep in the chair). Finishes: opts.frame (the base),
-- opts.back (default frame), opts.seat (default frame), opts.arm (default back).
function Fitout.seatBlock(m, r, back, zFloor, zSeat, zBack, opts)
	local frame = opts.frame
	local backFinish = opts.back or frame
	local zc = zSeat - (opts.seatT or D.SEAT_T)
	local bt = opts.backT or D.BACK_T
	onFace(m, "Back", r, back, -bt, 0, zFloor, zBack, backFinish)
	local front = inset(r, back, bt)
	local base, seat = front, front
	for _, side in BESIDE[back] do
		base = inset(base, side, D.BASE_INSET)
		if opts.arms then
			onFace(m, "Arm", front, side, -opts.arms.w, 0, zc, opts.arms.z, opts.arm or backFinish)
			seat = inset(seat, side, opts.arms.w)
		end
	end
	base = inset(base, OPPOSITE[back], D.BASE_INSET)
	Kit.box(m, "Base", base[1], base[2], zFloor, base[3], base[4], zc, frame)
	if opts.seatD then
		local fore = OPPOSITE[back]
		local depth = (fore == "S" or fore == "N") and seat[4] - seat[2] or seat[3] - seat[1]
		local c = faceRect(seat, fore, -(depth - opts.seatD), 0)
		Kit.box(m, "Cushion", c[1], c[2], zc, c[3], c[4], zSeat, opts.seat or frame)
		seat = inset(seat, fore, depth - opts.seatD)
	end
	if (opts.seats or 1) > 1 then
		local axis = (back == "S" or back == "N") and "x" or "y"
		seatRow(m, seat, axis, opts.seats, zc, zSeat, FACING[OPPOSITE[back]], opts.seat or frame)
		return m
	end
	-- the Seat's own x runs across its facing, so it lies along plan y when it faces east or west
	local sx, sy = seat[3] - seat[1], seat[4] - seat[2]
	if back == "W" or back == "E" then
		sx, sy = sy, sx
	end
	Kit.boxAt(m, "Seat", (seat[1] + seat[3]) / 2, (seat[2] + seat[4]) / 2, (zc + zSeat) / 2, sx, sy, zSeat - zc,
		FACING[OPPOSITE[back]], opts.seat or frame, { className = "Seat" })
	return m
end

-- The table of a U booth over square rect r whose back arm is on the `back` side: its centre
-- {x, y}, square across the booth and centred between the back arm's inner face and the open end.
function Fitout.boothTable(r, back)
	local inner = inset(r, back, Plan.BOOTH_ARM)
	return { (inner[1] + inner[3]) / 2, (inner[2] + inner[4]) / 2 }
end

-- U booth over square rect r on the floor zFloor, its back arm on the `back` side and its two side
-- arms beside it, open on the far side. Each arm BOOTH_ARM deep: a back BACK_T thick on its outer
-- edge up to BOOTH_BACK_H (the back arm's back runs the booth's width, the side arms' backs meet it);
-- in front of the backs a frame base set back BASE_INSET toward the booth's middle, and on it cushion
-- Seats CUSHION_T thick, their tops SEAT_Z above zFloor, one per whole SEAT_PITCH along the arm,
-- facing in (the back arm's run across the corners). The table (Fitout.boothTable): a square top
-- 2 x BOOTH_TABLE_HALF, TABLE_TOP_T thick, its top TABLE_TOP_Z + TABLE_TOP_T above zFloor, on a
-- PEDESTAL_W-square pedestal; with f.rim, a round one of radius BOOTH_TABLE_HALF (Fitout.roundTable)
-- with that rim. Finishes f: frame, back, cushion, table; f.cap: a line (decor) BRASS_LINE_D thick on
-- each back's top.
function Fitout.booth(m, r, back, zFloor, f)
	local bt, deep = D.BACK_T, Plan.BOOTH_ARM - D.BACK_T
	local zSeat = zFloor + Plan.SEAT_Z
	local zc = zSeat - D.CUSHION_T
	local zBack = zFloor + D.BOOTH_BACK_H
	local function backOn(q, side)
		onFace(m, "Back", q, side, -bt, 0, zFloor, zBack, f.back)
		if f.cap then
			onFace(m, "BackCap", q, side, -bt, 0, zBack, zBack + D.BRASS_LINE_D, f.cap, { decor = true })
		end
	end
	backOn(r, back)
	local inner = inset(r, back, bt)
	for _, side in BESIDE[back] do
		backOn(inner, side)
		inner = inset(inner, side, bt)
	end
	local zones = { { faceRect(inner, back, -deep, 0), OPPOSITE[back] } }
	for _, side in BESIDE[back] do
		table.insert(zones, { faceRect(inset(inner, back, deep), side, -deep, 0), OPPOSITE[side] })
	end
	for _, z in zones do
		local q, facing = z[1], z[2]
		local b = inset(q, facing, D.BASE_INSET)
		Kit.box(m, "Frame", b[1], b[2], zFloor, b[3], b[4], zc, f.frame)
		local axis = (q[3] - q[1] >= q[4] - q[2]) and "x" or "y"
		local len = axis == "x" and q[3] - q[1] or q[4] - q[2]
		seatRow(m, q, axis, math.floor(len / Plan.SEAT_PITCH), zc, zSeat, FACING[facing], f.cushion)
	end
	local c, h = Fitout.boothTable(r, back), Plan.BOOTH_TABLE_HALF
	local zTop = zFloor + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
	if f.rim then
		Fitout.roundTable(m, c[1], c[2], h, zFloor, zTop, Plan.TABLE_TOP_T, f.table, f.rim)
		return m
	end
	local zUnder = zTop - Plan.TABLE_TOP_T
	local p = Plan.PEDESTAL_W / 2
	Kit.box(m, "Pedestal", c[1] - p, c[2] - p, zFloor, c[1] + p, c[2] + p, zUnder, f.table)
	Kit.box(m, "TableTop", c[1] - h, c[2] - h, zUnder, c[1] + h, c[2] + h, zTop, f.table)
	return m
end

-- The layout of a back-bar over rect r against a wall on its `back` side, its cabinet top at zCab
-- and its panel's top at z1 (Fitout.backBar):
--   uprights  the two end uprights' rects, BACK_T thick, as deep as the shelves
--   slot      the glow slot's rect, GLOW_W deep along the panel between the uprights
--   board     the shelf board's rect in front of the slot
--   shelves   the shelf tops, every WALL_SHELF_STEP above the cabinet up to z1
--   levels    the bottle levels {rect, z}: the cabinet top and every shelf with a shelf above it,
--             each on the board's rect
function Fitout.backBarLayout(r, back, zCab, z1)
	local bt = D.BACK_T
	local zone = faceRect(r, back, -(bt + D.WALL_SHELF_D), -bt)
	local ends = BESIDE[back]
	local between = inset(inset(zone, ends[1], bt), ends[2], bt)
	local L = {
		uprights = { faceRect(zone, ends[1], -bt, 0), faceRect(zone, ends[2], -bt, 0) },
		slot = faceRect(between, back, -D.GLOW_W, 0),
		board = inset(between, back, D.GLOW_W),
		shelves = {},
	}
	local z = zCab + D.WALL_SHELF_STEP
	while z <= z1 do
		table.insert(L.shelves, z)
		z += D.WALL_SHELF_STEP
	end
	L.levels = { { rect = L.board, z = zCab } }
	for i = 1, #L.shelves - 1 do
		table.insert(L.levels, { rect = L.board, z = L.shelves[i] })
	end
	return L
end

-- Back-bar over rect r against a wall on its `back` side, on the floor z0, in `finish`: a base
-- cabinet (Fitout.block) up to zCab with a kick on its open sides; above it a back panel BACK_T
-- thick up to z1, an upright at each end and shelves WALL_SHELF_T thick (Fitout.backBarLayout) in
-- `shelf` (default finish), each with a `glow` strip (decor) DIFFUSER_T thick set RECESS down in the
-- slot along its back edge, lit by a light of type glowLight (Kit.Light).
function Fitout.backBar(m, r, back, z0, zCab, z1, finish, glow, shelf, glowLight)
	local L = Fitout.backBarLayout(r, back, zCab, z1)
	local kick = { [OPPOSITE[back]] = true }
	for _, side in BESIDE[back] do
		kick[side] = true
	end
	Fitout.block(m, "Cabinet", r, z0, zCab, finish, { kick = kick })
	onFace(m, "Panel", r, back, -D.BACK_T, 0, zCab, z1, finish)
	for _, u in L.uprights do
		Kit.box(m, "Upright", u[1], u[2], zCab, u[3], u[4], z1, finish)
	end
	local b, s = L.board, L.slot
	for _, z in L.shelves do
		Kit.box(m, "Shelf", b[1], b[2], z - D.WALL_SHELF_T, b[3], b[4], z, shelf or finish)
		local zg = z - D.RECESS
		local g = Kit.box(m, "Glow", s[1], s[2], zg - D.DIFFUSER_T, s[3], s[4], zg, glow, { decor = true })
		Kit.light(g, glowLight)
	end
	return m
end

-- Foot rail along the `side` face of counter r, FOOT_RAIL square with its top at zTop, its centre
-- FOOT_RAIL_SET out from the face, on a bracket of the same section from the face at each end.
function Fitout.footRail(m, r, side, zTop, finish)
	local fr, set = D.FOOT_RAIL, D.FOOT_RAIL_SET
	local z0 = zTop - fr
	onFace(m, "FootRail", r, side, set - fr / 2, set + fr / 2, z0, zTop, finish)
	local a0, a1 = faceSpan(r, side)
	onFace(m, "FootRailBracket", r, side, 0, set - fr / 2, z0, zTop, finish, nil, a0, a0 + fr)
	onFace(m, "FootRailBracket", r, side, 0, set - fr / 2, z0, zTop, finish, nil, a1 - fr, a1)
	return m
end

-- The ember trench t's pieces round it: its long axis (`along` true for plan x); rim, t plus a
-- brass rim BRASS_LINE wide round it; slots, a downdraft slot TROUGH_SLOT_W wide along each long
-- side of the rim; hole, everything a counter leaves open for them.
local function trenchLayout(t)
	local along = t[3] - t[1] >= t[4] - t[2]
	local b, s = D.BRASS_LINE, D.TROUGH_SLOT_W
	local rim = { t[1] - b, t[2] - b, t[3] + b, t[4] + b }
	local long = along and { "S", "N" } or { "W", "E" }
	local hole = rim
	for _, side in long do
		hole = inset(hole, side, -s)
	end
	return { along = along, rim = rim, slots = { faceRect(rim, long[1], 0, s), faceRect(rim, long[2], 0, s) }, hole = hole }
end

-- The rect a counter leaves open (Fitout.block's opts.holes) for ember trench t.
function Fitout.trenchHole(t)
	return trenchLayout(t).hole
end

-- Ember trench over rect t, set in a counter whose top is zTop, from zBase (the counter's kick top)
-- under it: a `stone` bed under the whole hole up to the embers' bottom; an Ember bed EMBER_T thick
-- with its top EMBER_PIT below the counter top; a flush brass rim (decor) round it from the bed up;
-- a Hood downdraft slot strip along each long side, its top RECESS below the counter top; and Grate
-- bars (decor) GRATE_BAR square along the trench at GRATE_PITCH across it, their tops GRATE_DROP
-- below the counter top.
function Fitout.emberTrench(m, t, zBase, zTop, stone)
	local L = trenchLayout(t)
	local zEmber = zTop - D.EMBER_PIT
	local zBed = zEmber - D.EMBER_T
	local h = L.hole
	Kit.box(m, "TrenchBed", h[1], h[2], zBase, h[3], h[4], zBed, stone)
	for _, q in Surfaces.minus(L.rim, { t }) do
		Kit.box(m, "TrenchRim", q[1], q[2], zBed, q[3], q[4], zTop, P.Brass, { decor = true })
	end
	for _, q in L.slots do
		Kit.box(m, "DowndraftSlot", q[1], q[2], zBed, q[3], q[4], zTop - D.RECESS, P.Hood)
	end
	local ember = Kit.box(m, "Ember", t[1], t[2], zBed, t[3], t[4], zEmber, P.Ember, { decor = true, CastShadow = false })
	Kit.light(ember, "TrenchEmber")
	local bar = D.GRATE_BAR
	local mid = L.along and (t[2] + t[4]) / 2 or (t[1] + t[3]) / 2
	local half = (L.along and t[4] - t[2] or t[3] - t[1]) / 2
	local k = math.floor((half - bar / 2) / D.GRATE_PITCH)
	local zg = zTop - D.GRATE_DROP
	for i = -k, k do
		local c = mid + i * D.GRATE_PITCH
		if L.along then
			Kit.box(m, "GrateBar", t[1], c - bar / 2, zg - bar, t[3], c + bar / 2, zg, P.Grate, { decor = true })
		else
			Kit.box(m, "GrateBar", c - bar / 2, t[2], zg - bar, c + bar / 2, t[4], zg, P.Grate, { decor = true })
		end
	end
	return m
end

-- Box from o0 to o1 out from a wall face at c (across plan `axis`, "x" or "y") in direction `out`
-- (+1/-1), from a0 to a1 along the axis.
-- The plan side that direction `out` (+1/-1) across plan `axis` looks toward.
local function outSide(axis, out)
	if axis == "x" then
		return out > 0 and "N" or "S"
	end
	return out > 0 and "E" or "W"
end

local function offFace(m, name, axis, a0, a1, c, out, o0, o1, z0, z1, finish, opts)
	local c0, c1 = c + out * o0, c + out * o1
	c0, c1 = math.min(c0, c1), math.max(c0, c1)
	if axis == "x" then
		return Kit.box(m, name, a0, c0, z0, a1, c1, z1, finish, opts)
	end
	return Kit.box(m, name, c0, a0, z0, c1, a1, z1, finish, opts)
end

-- Ceiling cove along a wall face at c (across plan `axis`) from a0 to a1, reaching into the room
-- in direction `out` (+1/-1), hung under the ceiling zCeil in `finish`: a ledge COVE_D deep and
-- COVE_T thick, its underside COVE_DROP below the ceiling; an upturned lip COVE_T thick along its
-- outer edge up to half COVE_DROP below the ceiling; and a Glow strip (decor) GLOW_W wide and
-- DIFFUSER_T thick on the ledge behind the lip, hidden by it from the floor, lighting the ceiling.
function Fitout.cove(m, axis, a0, a1, c, out, zCeil, finish)
	local cd, t = D.COVE_D, D.COVE_T
	local zLedge = zCeil - D.COVE_DROP
	offFace(m, "CoveLedge", axis, a0, a1, c, out, 0, cd, zLedge, zLedge + t, finish)
	offFace(m, "CoveLip", axis, a0, a1, c, out, cd - t, cd, zLedge + t, zCeil - D.COVE_DROP / 2, finish)
	local glow = offFace(m, "CoveGlow", axis, a0, a1, c, out, cd - t - D.GLOW_W, cd - t, zLedge + t,
		zLedge + t + D.DIFFUSER_T, P.Glow, { decor = true })
	Kit.light(glow, "Cove")
	return m
end

-- Screen whose plane is centred on c (across plan `axis`, "x" or "y"), from a0 to a1 along the
-- axis and z0 to z1: a sill and a head rail MULLION square in F.ScreenFrame; stiles MULLION square
-- at both ends and spread evenly between, so no panel is wider than PANEL_W; and between each pair
-- of stiles a panel of F.Screen fabric FABRIC_T thick.
function Fitout.screen(m, name, axis, a0, a1, c, z0, z1)
	local mu = D.MULLION
	local function piece(n, b0, b1, w, za, zb, finish)
		return offFace(m, n, axis, b0, b1, c - w / 2, 1, 0, w, za, zb, finish)
	end
	local n = math.max(1, math.ceil((a1 - a0 - mu) / (D.PANEL_W + mu)))
	local step = (a1 - a0 - mu) / n
	local zs, zh = z0 + mu, z1 - mu
	piece(name .. "Sill", a0, a1, mu, z0, zs, F.ScreenFrame)
	piece(name .. "Head", a0, a1, mu, zh, z1, F.ScreenFrame)
	for i = 0, n do
		local s = a0 + i * step
		piece(name .. "Stile", s, s + mu, mu, zs, zh, F.ScreenFrame)
		if i < n then
			piece(name .. "Fabric", s + mu, s + step, D.FABRIC_T, zs, zh, F.Screen)
		end
	end
	return m
end

-- A private room's front screens (F20): the opening o0..o1 along plan `axis` in a front wall
-- ROOM_WALL thick whose centre plane is c, the room on its `side` (+1/-1 across), i0..i1 the room's
-- inside between its side walls, from z0 to z1. The walk-in gap g0..g1 stays open; each run of the
-- opening either side of it gets a fixed screen (Fitout.screen) in the wall's plane; the gap's
-- sliding leaf (a screen as wide as the gap) is parked open on the room side, its frame against the
-- wall's room face, so it never narrows the corridor outside. Parking rule: the leaf slides behind the
-- longer run (the lower one on a tie) when it stays inside i0..i1 there; otherwise two leaves half as
-- wide part to both runs. Returns the parked leaves' spans {b0, b1}.
function Fitout.screenFront(m, axis, o0, o1, g0, g1, c, side, i0, i1, z0, z1)
	for _, run in { { o0, g0 }, { g1, o1 } } do
		if run[2] > run[1] then
			Fitout.screen(m, "Screen", axis, run[1], run[2], c, z0, z1)
		end
	end
	local w = g1 - g0
	local cl = c + side * (Plan.ROOM_WALL + D.MULLION) / 2
	local lowLonger = g0 - o0 >= o1 - g1
	local leaves
	if lowLonger and g0 - w >= i0 then
		leaves = { { g0 - w, g0 } }
	elseif not lowLonger and g1 + w <= i1 then
		leaves = { { g1, g1 + w } }
	else
		leaves = { { g0 - w / 2, g0 }, { g1, g1 + w / 2 } }
		assert(g0 - w / 2 >= i0 and g1 + w / 2 <= i1, "Fitout.screenFront: the half leaves do not fit in the room")
	end
	for _, l in leaves do
		Fitout.screen(m, "Leaf", axis, l[1], l[2], cl, z0, z1)
	end
	return leaves
end

-- The layout of a bookcase leaf over rect r (closed, in its opening) whose shelves open to the
-- `face` side, from z0 to z1 (Fitout.bookcase):
--   inner    r less the back panel, BACK_T thick on the side away from the face
--   ends     the two sides along the shelves (BESIDE the face), where the uprights stand
--   between  inner less the uprights, BACK_T thick at each end: the boards' and shelves' rect
--   levels   the book levels' tops: the bottom board's and every shelf's
--   shelves  the shelf tops, every WALL_SHELF_STEP above z0 with a full step under the top board
function Fitout.bookcaseLayout(r, face, z0, z1)
	local bt = D.BACK_T
	local inner = inset(r, OPPOSITE[face], bt)
	local ends = BESIDE[face]
	local L = {
		inner = inner,
		ends = ends,
		between = inset(inset(inner, ends[1], bt), ends[2], bt),
		levels = { z0 + D.WALL_SHELF_T },
		shelves = {},
	}
	local z = z0 + D.WALL_SHELF_STEP
	while z + D.WALL_SHELF_STEP <= z1 do
		table.insert(L.shelves, z)
		table.insert(L.levels, z)
		z += D.WALL_SHELF_STEP
	end
	return L
end

-- Bookcase door leaf over rect r (built closed, in its opening), its shelves open to the `face` side,
-- from z0 to z1 in `finish` (F17): a plain back panel BACK_T thick on the other side in backFinish
-- (default finish), an upright at each end, a bottom and a top board WALL_SHELF_T thick, and shelves
-- WALL_SHELF_T thick between (Fitout.bookcaseLayout). Returns the back panel.
function Fitout.bookcase(m, r, face, z0, z1, finish, backFinish)
	local L = Fitout.bookcaseLayout(r, face, z0, z1)
	local back = onFace(m, "Back", r, OPPOSITE[face], -D.BACK_T, 0, z0, z1, backFinish or finish)
	for _, side in L.ends do
		onFace(m, "Upright", L.inner, side, -D.BACK_T, 0, z0, z1, finish)
	end
	local b, t = L.between, D.WALL_SHELF_T
	Kit.box(m, "Bottom", b[1], b[2], z0, b[3], b[4], z0 + t, finish)
	Kit.box(m, "Top", b[1], b[2], z1 - t, b[3], b[4], z1, finish)
	for _, z in L.shelves do
		Kit.box(m, "Shelf", b[1], b[2], z - t, b[3], b[4], z, finish)
	end
	return back
end

-- ---------------------------------------------------------------- UMBRA (U1-U9)
-- Turns every part in m by plan yaw `yaw` degrees about plan (0, 0) and moves it to plan (cx, cy):
-- a piece built about the origin, then placed and turned.
function Fitout.place(m, cx, cy, yaw)
	local t = CFrame.new(Kit.world(cx, cy, 0)) * Kit.yaw(yaw) * CFrame.new(-Kit.world(0, 0, 0))
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = t * p.CFrame
		end
	end
	return m
end

-- Round table of radius r centred on plan (cx, cy), standing on zFloor, in `finish`: a base disc
-- STAND_BASE across and STAND_BASE_T thick, a pedestal PEDESTAL_W across, and a top topT thick with
-- its top at zTop; with `rim`, a thin line (decor) BRASS_LINE_D proud round the top's edge, set
-- BRASS_LINE_D in from both its faces.
function Fitout.roundTable(m, cx, cy, r, zFloor, zTop, topT, finish, rim)
	local zBase, zUnder = zFloor + D.STAND_BASE_T, zTop - topT
	Kit.cylinder(m, "TableBase", cx, cy, zFloor, zBase, D.STAND_BASE / 2, finish)
	Kit.cylinder(m, "Pedestal", cx, cy, zBase, zUnder, Plan.PEDESTAL_W / 2, finish)
	Kit.cylinder(m, "TableTop", cx, cy, zUnder, zTop, r, finish)
	if rim then
		local d = D.BRASS_LINE_D
		Kit.cylinder(m, "TableRim", cx, cy, zUnder + d, zTop - d, r + d, rim, { decor = true })
	end
	return m
end

-- Chandelier (U2) centred on plan (cx, cy), its drops' bottom at zBottom, hung from the ceiling
-- zCeil: a `frame` canopy disc CANOPY_R at the ceiling, a ROD-square rod down to a frame plate
-- CHANDELIER_FRAME_T thick; under the plate an inner ring of CHANDELIER_INNER_DROPS `drop` cylinders
-- DROP_L long (the lowest, the first on plan +x) round a hidden `core` (decor) half as long, and an
-- outer ring of CHANDELIER_DROPS, turned half a step, DROP_STEP and twice DROP_STEP shorter in turn.
-- The chandelier's light is in the core, which casts no shadow so as not to box it in.
function Fitout.chandelier(m, cx, cy, zBottom, zCeil, frame, drop, core)
	local zFrame = zBottom + D.DROP_L
	local zPlate, zCanopy = zFrame + D.CHANDELIER_FRAME_T, zCeil - D.CANOPY_T
	Kit.cylinder(m, "Canopy", cx, cy, zCanopy, zCeil, D.CANOPY_R, frame)
	local h = D.ROD / 2
	Kit.box(m, "Rod", cx - h, cy - h, zPlate, cx + h, cy + h, zCanopy, frame)
	Kit.cylinder(m, "Frame", cx, cy, zFrame, zPlate, D.CHANDELIER_R + D.DROP_R, frame)
	local c = Kit.cylinder(m, "Core", cx, cy, zFrame - D.DROP_L / 2, zFrame, D.CHANDELIER_CORE_R, core,
		{ decor = true, CastShadow = false })
	Kit.light(c, "Chandelier")
	local n = D.CHANDELIER_INNER_DROPS
	for i = 1, n do
		local a = TURN * (i - 1) / n
		local r = D.CHANDELIER_INNER_R
		Kit.cylinder(m, "Drop", cx + r * math.cos(a), cy + r * math.sin(a), zBottom, zFrame, D.DROP_R, drop)
	end
	n = D.CHANDELIER_DROPS
	for i = 1, n do
		local a = TURN * (i - 1) / n + TURN / n / 2
		local r = D.CHANDELIER_R
		local len = D.DROP_L - (i % 2 == 0 and 2 * D.DROP_STEP or D.DROP_STEP)
		Kit.cylinder(m, "Drop", cx + r * math.cos(a), cy + r * math.sin(a), zFrame - len, zFrame, D.DROP_R, drop)
	end
	return m
end

-- Rect r shrunk by d on every side.
local function shrink(r, d)
	return { r[1] + d, r[2] + d, r[3] - d, r[4] - d }
end

-- Inlaid rug (U3), square of half-side h centred on plan (0, 0) (Fitout.place turns and places it),
-- its underside at z, all decor, in layers RUG_T thick: the f.field square; on it a f.band border
-- RUG_BAND wide, a f.line inlay RUG_LINE wide inside it, and a second line a band's width further in;
-- a centred lozenge (a square turned half a right angle) RUG_LOZENGE across in f.band, a f.line one
-- two bands smaller on it and a f.field one two bands smaller again; and RUG_TIP squares in f.line,
-- turned the same way, on the lozenge's four tips and in the border's four corners.
function Fitout.rug(m, h, z, f)
	local t, o = D.RUG_T, { decor = true }
	local z1 = z + t
	local z2 = z1 + t
	local z3 = z2 + t
	local sq = { -h, -h, h, h }
	Kit.box(m, "RugField", sq[1], sq[2], z, sq[3], sq[4], z1, f.field, o)
	local band = shrink(sq, D.RUG_BAND)
	local line = shrink(band, D.RUG_LINE)
	local outer2 = shrink(line, D.RUG_BAND)
	local rings = {
		{ "RugBand", sq, band, f.band }, { "RugLine", band, line, f.line },
		{ "RugLine", outer2, shrink(outer2, D.RUG_LINE), f.line },
	}
	for _, ring in rings do
		for _, q in Surfaces.minus(ring[2], { ring[3] }) do
			Kit.box(m, ring[1], q[1], q[2], z1, q[3], q[4], z2, ring[4], o)
		end
	end
	local turn = 90 / 2 -- half a right angle
	local L, b = D.RUG_LOZENGE, D.RUG_BAND
	local L2 = L - 2 * b
	local L3 = L2 - 2 * b
	Kit.boxAt(m, "RugLozenge", 0, 0, (z1 + z2) / 2, L, L, t, turn, f.band, o)
	Kit.boxAt(m, "RugLozenge", 0, 0, (z2 + z3) / 2, L2, L2, t, turn, f.line, o)
	Kit.boxAt(m, "RugLozenge", 0, 0, (z3 + z3 + t) / 2, L3, L3, t, turn, f.field, o)
	-- a tip of the turned square: its corner (L/2, L/2) turned onto the axis
	local q = math.rad(turn)
	local tip = L / 2 * (math.cos(q) + math.sin(q))
	local c = h - b / 2
	for _, p in { { tip, 0 }, { -tip, 0 }, { 0, tip }, { 0, -tip }, { c, c }, { -c, c }, { c, -c }, { -c, -c } } do
		Kit.boxAt(m, "RugTip", p[1], p[2], (z2 + z3) / 2, D.RUG_TIP, D.RUG_TIP, t, turn, f.line, o)
	end
	return m
end

-- Lacquered bulkhead (U2) round the inside of room rect r, w wide, from z0 to the ceiling z1 in
-- `finish`: a band along each side (the south and north bands run the room's width, the west and
-- east ones between them), and a `reveal` line (decor) BRASS_LINE high along its inner edge's
-- bottom, BRASS_LINE_D proud.
function Fitout.soffit(m, r, w, z0, z1, finish, reveal)
	local ns = inset(inset(r, "S", w), "N", w)
	onFace(m, "Bulkhead", r, "S", -w, 0, z0, z1, finish)
	onFace(m, "Bulkhead", r, "N", -w, 0, z0, z1, finish)
	onFace(m, "Bulkhead", ns, "W", -w, 0, z0, z1, finish)
	onFace(m, "Bulkhead", ns, "E", -w, 0, z0, z1, finish)
	local inner, d = shrink(r, w), D.BRASS_LINE_D
	local zr = z0 + D.BRASS_LINE
	onFace(m, "BulkheadReveal", inner, "S", -d, 0, z0, zr, reveal, { decor = true })
	onFace(m, "BulkheadReveal", inner, "N", -d, 0, z0, zr, reveal, { decor = true })
	local sides = inset(inset(inner, "S", d), "N", d)
	onFace(m, "BulkheadReveal", sides, "W", -d, 0, z0, zr, reveal, { decor = true })
	onFace(m, "BulkheadReveal", sides, "E", -d, 0, z0, zr, reveal, { decor = true })
	return m
end

-- Pilaster on a wall face at c (across plan `axis`), centred at a along it, standing out in direction
-- `out` (+1/-1): PILASTER_W wide and PILASTER_D deep from z0 to z1 in `finish`, with a `capital`
-- line (decor) BRASS_LINE high round its top, BRASS_LINE_D proud.
function Fitout.pilaster(m, axis, a, c, out, z0, z1, finish, capital)
	local w, d = D.PILASTER_W / 2, D.BRASS_LINE_D
	offFace(m, "Pilaster", axis, a - w, a + w, c, out, 0, D.PILASTER_D, z0, z1, finish)
	offFace(m, "PilasterCapital", axis, a - w - d, a + w + d, c, out, 0, D.PILASTER_D + d, z1 - D.BRASS_LINE, z1, capital,
		{ decor = true })
	return m
end

-- Wall sconce on a wall face at c (across plan `axis`), centred at a along it and z above the floor,
-- standing out in direction `out`: a `plate` backplate SCONCE_W by SCONCE_H, SCONCE_T thick, and a
-- `shade` block SCONCE_SHADE square and SCONCE_SHADE_H high in front of it, both decor, its light
-- shining out from the wall.
function Fitout.sconce(m, axis, a, c, out, z, plate, shade)
	local w, s = D.SCONCE_W / 2, D.SCONCE_SHADE / 2
	offFace(m, "SconcePlate", axis, a - w, a + w, c, out, 0, D.SCONCE_T, z - D.SCONCE_H / 2, z + D.SCONCE_H / 2, plate,
		{ decor = true })
	local lit = offFace(m, "SconceShade", axis, a - s, a + s, c, out, D.SCONCE_T, D.SCONCE_T + D.SCONCE_SHADE,
		z - D.SCONCE_SHADE_H / 2, z + D.SCONCE_SHADE_H / 2, shade, { decor = true })
	Kit.light(lit, "Sconce", SIDE_FACE[outSide(axis, out)])
	return m
end

-- Backlit panel on a wall face at c (across plan `axis`) from a0 to a1 and z0 to z1, standing out in
-- direction `out`: a `frame` MULLION wide and MULLION_D deep (head, sill, two stiles); `fabric`
-- FABRIC_T thick at the frame's mid-depth; and behind it on the wall a `glow` sheet (decor)
-- DIFFUSER_T thick, its light shining out through the fabric.
function Fitout.backlitPanel(m, axis, a0, a1, c, out, z0, z1, frame, fabric, glow)
	local mu, md = D.MULLION, D.MULLION_D
	local b0, b1, zs, zh = a0 + mu, a1 - mu, z0 + mu, z1 - mu
	local lit = offFace(m, "PanelGlow", axis, b0, b1, c, out, 0, D.DIFFUSER_T, zs, zh, glow, { decor = true })
	Kit.light(lit, "Panel", SIDE_FACE[outSide(axis, out)])
	offFace(m, "PanelFrame", axis, a0, a1, c, out, 0, md, z0, zs, frame)
	offFace(m, "PanelFrame", axis, a0, a1, c, out, 0, md, zh, z1, frame)
	offFace(m, "PanelFrame", axis, a0, b0, c, out, 0, md, zs, zh, frame)
	offFace(m, "PanelFrame", axis, b1, a1, c, out, 0, md, zs, zh, frame)
	offFace(m, "PanelFabric", axis, b0, b1, c, out, (md - D.FABRIC_T) / 2, (md + D.FABRIC_T) / 2, zs, zh, fabric)
	return m
end

return Fitout
