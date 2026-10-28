-- Fit-out constructors: block with a recessed kick, optional panel seams and a brass line
-- (desks, consoles, counters), brass wordmark plate, walkable water channel with stone cubes,
-- standing table, low sofa, low table, small table lamp, built-in banquette with its seats, a
-- bare angular tree from straight segments (optionally with foliage), the kitchen's pieces:
-- counter with a work top and cut-outs, undercounter doors, cooking-line appliance, glass
-- display case (and the layout of its inside), trough hood; and the portal garden's:
-- board-formed planter trough, lounger, long stone bench.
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
-- brass line BRASS_LINE high along its top edge, BRASS_LINE_D proud of the face.
-- opts.seams: a set of sides whose faces get recessed panel seams; opts.cutters: further
-- unparented parts cut from the block. With either, the block above the kick is a union.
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
		Kit.box(m, name, r[1], r[2], zKick, r[3], r[4], z1, finish)
	end
	Kit.box(m, name .. "Kick", r[1] + (kick.W and k or 0), r[2] + (kick.S and k or 0), z0,
		r[3] - (kick.E and k or 0), r[4] - (kick.N and k or 0), zKick, finish)
	if opts.brass then
		onFace(m, name .. "BrassLine", r, opts.brass, 0, D.BRASS_LINE_D, z1 - D.BRASS_LINE, z1, P.Brass, { decor = true })
	end
	return m
end

-- Dark-stone wordmark plate centred on (cx, cz) on a face at plan y = cy that looks
-- along plan y `outward` (+1 north, -1 south), with "달빛 · DALBIT" in brass on a SurfaceGui.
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
	if back == "N" then
		return { r[1], r[2], r[3], r[4] - D.BACK_T }
	end
	return { r[1], r[2] + D.BACK_T, r[3], r[4] }
end

-- Built-in oak banquette over rect r, its back on the `back` side ("N" or "S"), on the floor
-- zFloor: a back rail BACK_T deep along that side from the floor up to zBack; in front of it an
-- oak body (a SEAT_T board under the cushion on a base set back BASE_INSET at the front and
-- both ends) and a cream cushion with its top at zSeat. The cushion is left out over `spans`
-- ({x0, x1} each), where Fitout.banquetteSeat builds the Seats.
function Fitout.banquette(m, r, back, zFloor, zSeat, zBack, spans)
	local c = cushion(r, back)
	local zc = zSeat - D.CUSHION_T
	local zb = zc - D.SEAT_T
	local bi = D.BASE_INSET
	if back == "N" then
		Kit.box(m, "Rail", r[1], c[4], zFloor, r[3], r[4], zBack, P.Oak)
	else
		Kit.box(m, "Rail", r[1], r[2], zFloor, r[3], c[2], zBack, P.Oak)
	end
	Kit.box(m, "Body", c[1], c[2], zb, c[3], c[4], zc, P.Oak)
	Kit.box(m, "Base", c[1] + bi, c[2] + (back == "N" and bi or 0), zFloor, c[3] - bi, c[4] - (back == "S" and bi or 0),
		zb, P.Oak)
	local holes = {}
	for _, s in spans do
		table.insert(holes, { s[1], c[2], s[2], c[4] })
	end
	for _, q in Surfaces.minus(c, holes) do
		Kit.box(m, "Cushion", q[1], q[2], zc, q[3], q[4], zSeat, F.Upholstery)
	end
	return m
end

-- One banquette Seat `len` long (default SEAT_PITCH) along plan x, centred on x in the cushion
-- of banquette r (back on the `back` side), its top at zSeat, facing plan yaw `yaw`; returns its
-- span {x0, x1}.
function Fitout.banquetteSeat(m, name, r, back, x, zSeat, yaw, len)
	local c = cushion(r, back)
	local zc = zSeat - D.CUSHION_T
	len = len or Plan.SEAT_PITCH
	local h = len / 2
	Kit.boxAt(m, name, x, (c[2] + c[4]) / 2, (zc + zSeat) / 2, len, c[4] - c[2], D.CUSHION_T, yaw, F.Upholstery,
		{ className = "Seat" })
	return { x - h, x + h }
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

-- Low oak table over rect r: a LOUNGE_TOP_T top with its top at zTop on a base set back
-- TABLE_BASE_INSET, standing on the floor zFloor.
function Fitout.loungeTable(m, r, zFloor, zTop)
	local zUnder = zTop - D.LOUNGE_TOP_T
	local i = D.TABLE_BASE_INSET
	Kit.box(m, "TableBase", r[1] + i, r[2] + i, zFloor, r[3] - i, r[4] - i, zUnder, P.Oak)
	Kit.box(m, "TableTop", r[1], r[2], zUnder, r[3], r[4], zTop, P.Oak)
	return m
end

-- Small table lamp centred on (cx, cy) standing on z: a brass base and a cream shade, decor,
-- without a light.
function Fitout.lamp(m, cx, cy, z)
	local b, s = D.LAMP_BASE / 2, D.LAMP_SHADE / 2
	local zb = z + D.LAMP_BASE_H
	Kit.box(m, "LampBase", cx - b, cy - b, z, cx + b, cy + b, zb, P.Brass, { decor = true })
	Kit.box(m, "LampShade", cx - s, cy - s, zb, cx + s, cy + s, zb + D.LAMP_SHADE_H, F.Upholstery, { decor = true })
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
-- up between two stainless lips.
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
	onFace(m, "Glow", r, front, -(g + l + w), -(g + l), zg - D.DIFFUSER_T, zg, P.Glow, { decor = true })
	onFace(m, "GlowLip", r, front, -(g + 2 * l + w), -(g + l + w), zl, zg, P.Stainless)
	return m
end

-- Trough extraction hood TROUGH_L long along plan y, TROUGH_D deep and TROUGH_H high, centred
-- on plan (cx, cy) with its underside at z: a matte black body over TROUGH_SLOTS Grate slot
-- strips (decor) spaced evenly across its underside and running its length inside its
-- HOOD_WALL ends, hung on a HANGER-square hanger (decor) TROUGH_INSET in from each end
-- at plan x hx, up to zHang.
function Fitout.troughHood(m, cx, cy, z, hx, zHang)
	local l, d = D.TROUGH_L / 2, D.TROUGH_D / 2
	local zb, zt = z + D.TROUGH_SLOT_T, z + D.TROUGH_H
	Kit.box(m, "Trough", cx - d, cy - l, zb, cx + d, cy + l, zt, P.Hood)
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

return Fitout
