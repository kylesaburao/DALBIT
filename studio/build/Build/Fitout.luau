-- Fit-out constructors: block with a recessed kick, optional panel seams and a brass line
-- (desks, consoles, counters), brass wordmark plate, walkable water channel with stone cubes,
-- standing table, low sofa, low table, small table lamp, built-in banquette with its seats, a
-- bare angular tree from straight segments (optionally with foliage), the kitchen's pieces:
-- counter with a work top and cut-outs, undercounter doors, cooking-line appliance, glass
-- display case (and the layout of its inside), trough hood; and the portal garden's:
-- board-formed planter trough, lounger, long stone bench; and the lower floor's: seat block and
-- armchair, U booth, back-bar, bar foot rail, ember trench, ceiling cove, room screens, bookcase door;
-- and UMBRA's: placing a piece built about the origin, round table, chandelier, inlaid rug, bulkhead,
-- pilaster, sconce, backlit panel; and phase 5c2's for HWA lower and UMBRA: lounge chair, sideboard, lit glass
-- cabinet, wall shelving and library ladder, slatted screen, planter, floor lamp, picture light, fireplace, piano,
-- ceiling fan, duct, louvre, downlight, ceiling service, byeongpung, coat rack, raised platform, soban, floor
-- cushion; and brief 20's horseshoe booth round its round table.
-- Each builds into the model it is given; the caller chunks one object per model.
-- Plan rects are {x0, y0, x1, y1}; sides are "S", "N", "W", "E".
-- Mirror of studio/build/Build/Fitout.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Surfaces = require(script.Parent.Surfaces)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Fitout = {}

-- BuildNames (the Pivot attribute and the grill ember's name), required when first used, so the offline gates load this module with Kit alone
local function buildNames()
	return require(script.Parent.Parent.BuildNames)
end

local WORDMARK = "달빛 MOONLIGHT" -- README section 15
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

-- Plan point at (u, v) in the frame of a piece centred on (cx, cy) facing plan yaw `yaw`: v along its facing,
-- u to the right of someone facing that way.
local function local2(cx, cy, yaw, u, v)
	local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	return cx + u * c - v * s, cy + u * s + v * c
end

-- Four slim tapered legs (item 7) with their leg centres on the corners of plan rect q, from zFloor up to z1,
-- each STOOL_POST_SEGS sections narrowing from leg at the top to foot at the floor, on f.trim sabots SABOT_H high;
-- with f.apron, an apron rail APRON_H high round under z1 between the leg tops; with f.stretcher (a height above
-- zFloor), stretchers STRETCHER square round the legs there, and with f.joinery A3 through-tenons and wedges out of
-- the legs' faces where the stretchers along plan x pierce them. Finish f.frame. Returns the legs' foot points.
local function taperedLegs(m, q, zFloor, z1, leg, foot, f)
	local z0 = zFloor + D.SABOT_H
	local n = D.STOOL_POST_SEGS
	local function side(z)
		return foot + (leg - foot) * (z - z0) / (z1 - z0)
	end
	for _, x in { q[1], q[3] } do
		for _, y in { q[2], q[4] } do
			for i = 1, n do
				local za, zb = z0 + (i - 1) * (z1 - z0) / n, z0 + i * (z1 - z0) / n
				local w = side((za + zb) / 2)
				Kit.boxAt(m, "Leg", x, y, (za + zb) / 2, w, w, zb - za, 0, f.frame)
			end
			local s = foot + 2 * D.COLLAR_D
			Kit.boxAt(m, "Sabot", x, y, zFloor + D.SABOT_H / 2, s, s, D.SABOT_H, 0, f.trim)
		end
	end
	local function ring(name, za, zb, t)
		local h = t / 2
		Kit.box(m, name, q[1], q[2] - h, za, q[3], q[2] + h, zb, f.frame)
		Kit.box(m, name, q[1], q[4] - h, za, q[3], q[4] + h, zb, f.frame)
		Kit.box(m, name, q[1] - h, q[2] + h, za, q[1] + h, q[4] - h, zb, f.frame)
		Kit.box(m, name, q[3] - h, q[2] + h, za, q[3] + h, q[4] - h, zb, f.frame)
	end
	if f.apron then
		ring("Apron", z1 - D.APRON_H, z1, D.STRETCHER)
	end
	if f.stretcher then
		local zs = zFloor + f.stretcher
		local h = D.STRETCHER / 2
		ring("Stretcher", zs - h, zs + h, D.STRETCHER)
		if f.joinery then
			local o = side(zs) / 2
			for _, y in { q[2], q[4] } do
				for _, e in { { q[1], -1 }, { q[3], 1 } } do
					local x = e[1] + e[2] * (o + D.TENON / 2)
					Kit.boxAt(m, "Tenon", x, y, zs, D.TENON, D.STRETCHER, D.STRETCHER, 0, f.joinery, { decor = true })
					Kit.boxAt(m, "Wedge", e[1] + e[2] * (o + D.TENON), y, zs, D.WEDGE_W, D.WEDGE_W,
						D.STRETCHER - 2 * D.COPLANAR_SET, 0, f.frame,
						{ decor = true })
				end
			end
		end
	end
end
Fitout.taperedLegs = taperedLegs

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
-- each side listed in opts.kick (a set of sides). opts.brass: the side (or a set of sides) whose face carries a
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
		for side in type(opts.brass) == "table" and opts.brass or { [opts.brass] = true } do
			onFace(m, name .. "BrassLine", r, side, 0, D.BRASS_LINE_D, z1 - D.BRASS_LINE, z1, opts.lineFinish or P.Brass,
				{ decor = true })
		end
	end
	if opts.led then
		local led = onFace(m, name .. "Led", r, opts.led, 0, D.DIFFUSER_T, z1 - D.GLOW_W, z1, P.LedWhite, { decor = true })
		Kit.light(led, "Led", SIDE_FACE[opts.led])
	end
	return m
end

-- Dark-stone wordmark plate centred on (cx, cz) on a face at plan y = cy that looks
-- along plan y `outward` (+1 north, -1 south), with "달빛 MOONLIGHT" in brass on a SurfaceGui,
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
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = WORDMARK
	label.Font = Kit.Detail.SIGN_FONT
	Kit.fitLine(label, D.WORDMARK_TEXT * D.WORDMARK_PPS, D.WORDMARK_H * D.WORDMARK_PPS)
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
-- SEAT_PITCH of sofa length with its top at zSeat; upholstered in `finish` (default Kit.Finish.Upholstery).
function Fitout.sofa(m, r, back, zFloor, zSeat, zBack, finish)
	local u, bi = finish or F.Upholstery, D.BASE_INSET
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
-- opts (phase 5c1): top {field, border, inlay}: the top with the A7 profile (Fitout.tableTop); glow {line,
-- light}: a lit `line` round the base's top under the top's overhang (a hidden under-glow), its north one
-- with a light of kind `light` shining down; trim: a band of that finish BRASS_LINE high, BRASS_LINE_D proud,
-- round the base's foot. Phase 5c2: legs {frame, trim, joinery}: four slim tapered legs (taperedLegs) TABLE_BASE_INSET
-- in from the top's corners, with an apron, stretchers a quarter of the way up and their tenons, in place of the
-- block base (and its trim band).
function Fitout.loungeTable(m, r, zFloor, zTop, finish, opts)
	finish = finish or P.Oak
	local zUnder = zTop - D.LOUNGE_TOP_T
	local i = D.TABLE_BASE_INSET
	if opts and opts.legs then
		local l = opts.legs
		local q = { r[1] + i, r[2] + i, r[3] - i, r[4] - i }
		taperedLegs(m, q, zFloor, zUnder, D.STOOL_LEG, D.STOOL_LEG_FOOT, { frame = l.frame or finish, trim = l.trim,
			apron = true, stretcher = (zUnder - zFloor) / 2 / 2, joinery = l.joinery })
	else
		Kit.box(m, "TableBase", r[1] + i, r[2] + i, zFloor, r[3] - i, r[4] - i, zUnder, finish)
	end
	if opts and opts.top then
		Fitout.tableTop(m, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, { r[3] - r[1], r[4] - r[2] }, zUnder, zTop, opts.top)
	else
		Kit.box(m, "TableTop", r[1], r[2], zUnder, r[3], r[4], zTop, finish)
	end
	if opts and opts.glow then
		-- a ring CLUB_LINE wide round the base, its corners closed (Kit.trimRect: S, E, N, W); the light on N
		local l = D.CLUB_LINE
		local ring = { r[1] + i - l, r[2] + i - l, r[3] - i + l, r[4] - i + l }
		local lines = Kit.trimRect(m, "UnderGlow", ring, zUnder - l, zUnder, l, opts.glow.line,
			{ decor = true, CastShadow = false })
		Kit.light(lines[3], opts.glow.light, Enum.NormalId.Bottom)
	end
	if opts and opts.trim and not opts.legs then
		local base = { r[1] + i, r[2] + i, r[3] - i, r[4] - i }
		for _, side in { "N", "S", "W", "E" } do
			onFace(m, "BaseBand", base, side, 0, D.BRASS_LINE_D, zFloor, zFloor + D.BRASS_LINE, opts.trim, { decor = true })
		end
	end
	return m
end

local detailedLamp -- the detailed kinds, below Fitout.lamp

-- Small table lamp centred on (cx, cy) standing on z: a base in `finish` (default Brass) and a cream
-- shade, decor, with the lamp's light in the shade (which casts no shadow, so as not to box it in).
-- opts.kind (phase 5c2): "brass" (square, for HWA: a foot plate, a stem with a collar, the shade, a cap and a
-- finial) or "fringe" (UMBRA's: a round foot and stem, a round opts.shade shade, default Screen, with LAMP_FRINGES
-- fringe strips in `finish` hanging round its rim); the lamp keeps LAMP_BASE_H and LAMP_SHADE_H.
function Fitout.lamp(m, cx, cy, z, finish, opts)
	if opts and opts.kind then
		return detailedLamp(m, cx, cy, z, finish or P.Brass, opts)
	end
	local b, s = D.LAMP_BASE / 2, D.LAMP_SHADE / 2
	local zb = z + D.LAMP_BASE_H
	Kit.box(m, "LampBase", cx - b, cy - b, z, cx + b, cy + b, zb, finish or P.Brass, { decor = true })
	local shade = Kit.box(m, "LampShade", cx - s, cy - s, zb, cx + s, cy + s, zb + D.LAMP_SHADE_H, F.Upholstery,
		{ decor = true, CastShadow = false })
	Kit.light(shade, "Lamp")
	return m
end

-- The detailed table lamps (Fitout.lamp opts.kind).
function detailedLamp(m, cx, cy, z, finish, opts)
	local zb = z + D.LAMP_BASE_H
	local zs = zb + D.LAMP_SHADE_H
	local o = { decor = true }
	local lit = { decor = true, CastShadow = false }
	local stem = D.LAMP_STEM / 2
	local shade
	if opts.kind == "fringe" then
		Kit.cylinder(m, "LampFoot", cx, cy, z, z + D.LAMP_FOOT_T, D.LAMP_BASE / 2, finish, o)
		Kit.cylinder(m, "LampStem", cx, cy, z + D.LAMP_FOOT_T, zb, stem, finish, o)
		local r = D.LAMP_SHADE / 2
		shade = Kit.cylinder(m, "LampShade", cx, cy, zb, zs, r, opts.shade or F.Screen, lit)
		local n = D.LAMP_FRINGES
		for k = 0, n - 1 do
			local a = TURN * k / n
			Kit.boxAt(m, "LampFringe", cx + (r + D.FRINGE_T / 2) * math.cos(a), cy + (r + D.FRINGE_T / 2) * math.sin(a),
				zb - D.FRINGE_L / 2 + D.FRINGE_T, D.FRINGE_T, D.FRINGE_W, D.FRINGE_L, math.deg(a), finish, lit)
		end
	else
		local b = D.LAMP_BASE / 2
		Kit.box(m, "LampFoot", cx - b, cy - b, z, cx + b, cy + b, z + D.LAMP_FOOT_T, finish, o)
		Kit.box(m, "LampStem", cx - stem, cy - stem, z + D.LAMP_FOOT_T, cx + stem, cy + stem, zb, finish, o)
		local cl = stem + D.COLLAR_D
		Kit.box(m, "LampCollar", cx - cl, cy - cl, zb - D.COLLAR_H, cx + cl, cy + cl, zb, finish, o)
		local s = D.LAMP_SHADE / 2
		shade = Kit.box(m, "LampShade", cx - s, cy - s, zb, cx + s, cy + s, zs, opts.shade or F.Upholstery, lit)
		Kit.box(m, "LampCap", cx - s, cy - s, zs, cx + s, cy + s, zs + D.LAMP_CAP_T, finish, o)
		Kit.box(m, "LampFinial", cx - stem, cy - stem, zs + D.LAMP_CAP_T, cx + stem, cy + stem, zs + D.LAMP_CAP_T + D.LAMP_FINIAL,
			finish, o)
	end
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
--   sway          optional: the canopy (the decor segments and the foliage) sways on each client: each of its
--                 parts carries Kit.Motion.SwayTag and a "Pivot" attribute, the CFrame at the trunk's axis where
--                 the canopy starts (collideBelow, or zBase when higher) that the client motion script leans it about
function Fitout.tree(m, x, y, zBase, spec)
	local rng = Random.new(spec.seed)
	local rise = spec.height / spec.levels
	local pivot = CFrame.new(Kit.world(x, y, math.max(zBase, spec.collideBelow)))
	local function canopy(p)
		if spec.sway then
			p:AddTag(Kit.Motion.SwayTag)
			p:SetAttribute(buildNames().Motion.Pivot, pivot)
		end
	end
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
		local decor = z0 >= spec.collideBelow
		local p = Kit.segment(m, name, a[1] - dx * e, a[2] - dy * e, z0, b[1] + dx * e, b[2] + dy * e, b[3] + dz * e, w,
			spec.finish, if decor then { decor = true } else nil)
		if decor then
			canopy(p)
		end
		if tip and spec.foliage then
			local s = spec.foliage.size
			canopy(Kit.boxAt(m, "Foliage", b[1], b[2], b[3], s, s, s, 0, spec.foliage.finish, { decor = true }))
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
-- A11 options in f (phase 5c1; each on only where given, so 5c2 and 5c3 switch them on per zone):
--   f.pad      a tufted pad BACK_PAD_T thick on each back's inner face from the seat up to the back's top, in
--              f.pad, with buttons (Fitout.tufts) in f.tuft (default f.pad);
--   f.rail     {finish, inlay}: a cap rail CAP_RAIL_T thick, CAP_OVER beyond each back's faces, with an inlay
--              line along its top;
--   f.plinth   {line, light}: the seat frames on a toe recess KICK_H high set back KICK_D; with a `line`, a lit
--              line under the overhang along each toe, the first with a light of kind `light` shining down;
--   f.welt     the seats as A5 cushions (body, top panel as the Seat, welts in f.welt);
--   f.top      {field, border, inlay}: the table's top with the A7 profile (Fitout.tableTop), on a turned
--              pedestal with f.trim collars over a disc base with an f.trim rim on sabots.
--              With f.rim too (phase 5c2), the round table with that profile, its turned pedestal and disc base
--              (Fitout.roundTable opts).
function Fitout.booth(m, r, back, zFloor, f)
	local bt, deep = D.BACK_T, Plan.BOOTH_ARM - D.BACK_T
	local zSeat = zFloor + Plan.SEAT_Z
	local zc = zSeat - D.CUSHION_T
	local zBack = zFloor + D.BOOTH_BACK_H
	local backs = {}
	local function backOn(q, side)
		table.insert(backs, { faceRect(q, side, -bt, 0), side })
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
	if f.rail then
		local o = D.CAP_OVER
		for _, b in backs do
			local q = b[1]
			Kit.box(m, "CapRail", q[1] - o, q[2] - o, zBack, q[3] + o, q[4] + o, zBack + D.CAP_RAIL_T, f.rail.finish)
			local cx, cy, w = (q[1] + q[3]) / 2, (q[2] + q[4]) / 2, D.INLAY_W / 2
			local alongX = q[3] - q[1] > q[4] - q[2]
			local zi = zBack + D.CAP_RAIL_T
			Kit.box(m, "CapInlay", alongX and q[1] or cx - w, alongX and cy - w or q[2], zi, alongX and q[3] or cx + w,
				alongX and cy + w or q[4], zi + D.INLAY_STEP, f.rail.inlay, { decor = true })
		end
	end
	if f.pad then
		local pads = { { faceRect(inner, back, -D.BACK_PAD_T, 0), OPPOSITE[back] } }
		local below = inset(inner, back, D.BACK_PAD_T)
		for _, side in BESIDE[back] do
			table.insert(pads, { faceRect(below, side, -D.BACK_PAD_T, 0), OPPOSITE[side] })
		end
		for _, pd in pads do
			local q = pd[1]
			Kit.box(m, "BackPad", q[1], q[2], zSeat, q[3], q[4], zBack, f.pad)
			Fitout.tufts(m, q, pd[2], zSeat, zBack, f.tuft or f.pad)
		end
	end
	local zones = { { faceRect(inner, back, -deep, 0), OPPOSITE[back] } }
	for _, side in BESIDE[back] do
		table.insert(zones, { faceRect(inset(inner, back, deep), side, -deep, 0), OPPOSITE[side] })
	end
	for i, z in zones do
		local q, facing = z[1], z[2]
		local b = inset(q, facing, D.BASE_INSET)
		if f.plinth then
			local zk = zFloor + D.KICK_H
			Kit.box(m, "Frame", b[1], b[2], zk, b[3], b[4], zc, f.frame)
			local toe = inset(b, facing, D.KICK_D)
			Kit.box(m, "FrameToe", toe[1], toe[2], zFloor, toe[3], toe[4], zk, f.frame)
			if f.plinth.line then
				-- a side seat's line runs on toward the back, under the back seat's frame, to end on the back
				-- seat's line (its toe is BASE_INSET + KICK_D behind the side seat's end): a T, no gap
				local a0, a1
				if i > 1 then
					local run = D.BASE_INSET + D.KICK_D - D.CLUB_LINE
					local alongX = facing == "S" or facing == "N"
					a0, a1 = alongX and toe[1] or toe[2], alongX and toe[3] or toe[4]
					if back == "N" or back == "E" then
						a1 += run
					else
						a0 -= run
					end
				end
				local line = onFace(m, "ToeLine", toe, facing, 0, D.CLUB_LINE, zk - D.CLUB_LINE, zk, f.plinth.line,
					{ decor = true, CastShadow = false }, a0, a1)
				if i == 1 then
					Kit.light(line, f.plinth.light, Enum.NormalId.Bottom)
				end
			end
		else
			Kit.box(m, "Frame", b[1], b[2], zFloor, b[3], b[4], zc, f.frame)
		end
		local axis = (q[3] - q[1] >= q[4] - q[2]) and "x" or "y"
		local len = axis == "x" and q[3] - q[1] or q[4] - q[2]
		local n = math.floor(len / Plan.SEAT_PITCH)
		if f.welt then
			-- a side run's cushions stop COPLANAR_SET short of the open end: their welts (WELT_D proud, into the side
			-- back) would end within COPLANAR_TOL of the side back's end face
			local row = i > 1 and inset(q, OPPOSITE[back], D.COPLANAR_SET) or q
			Fitout.cushionRow(m, row, axis, n, zc, zSeat, FACING[facing], { seat = f.cushion, piping = f.welt })
		else
			seatRow(m, q, axis, n, zc, zSeat, FACING[facing], f.cushion)
		end
	end
	local c, h = Fitout.boothTable(r, back), Plan.BOOTH_TABLE_HALF
	local zTop = zFloor + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
	if f.rim then
		Fitout.roundTable(m, c[1], c[2], h, zFloor, zTop, Plan.TABLE_TOP_T, f.table, f.rim,
			f.top and { top = f.top, collar = f.trim, base = { trim = f.trim } })
		return m
	end
	local zUnder = zTop - Plan.TABLE_TOP_T
	local p = Plan.PEDESTAL_W / 2
	if f.top then
		Fitout.pedestal(m, c[1], c[2], zFloor, zUnder, f.table, f.trim, Plan.STOOL_HALF)
		Fitout.tableTop(m, c[1], c[2], { 2 * h, 2 * h }, zUnder, zTop, f.top)
		return m
	end
	Kit.box(m, "Pedestal", c[1] - p, c[2] - p, zFloor, c[1] + p, c[2] + p, zUnder, f.table)
	Kit.box(m, "TableTop", c[1] - h, c[2] - h, zUnder, c[1] + h, c[2] + h, zTop, f.table)
	return m
end

-- The layout of a horseshoe booth (brief 20: HWA lower's bar lounge) round plan (cx, cy), the middle of its opening
-- toward `open` (degrees anticlockwise from plan east, as Plan.LOUNGE_BOOTH_OPEN): its banquette wraps
-- LOUNGE_BOOTH_WRAP degrees from a0 to a1, centred on the far side; its LOUNGE_BOOTH_SEATS seats are evenly along it,
-- `per` degrees each, every seat's stretch in `facets` straight facets (the fewest that keep each facet, round the
-- back's outer face LOUNGE_BOOTH_R, no longer than HORSESHOE_FACET). angles: the facets' corners from a0 to a1
-- (degrees), a seam between seats at every `facets`-th. seats: per seat its plan point {x, y} at LOUNGE_BOOTH_SEAT_R
-- on its middle's `angle` (degrees), and its `yaw`, the plan yaw facing the centre.
function Fitout.horseshoeLayout(cx, cy, open)
	local wrap, n = Plan.LOUNGE_BOOTH_WRAP, Plan.LOUNGE_BOOTH_SEATS
	local a0 = open + (360 - wrap) / 2 -- the gap (a full turn less the wrap) centred on open
	local per = wrap / n
	local facets = math.ceil(math.rad(per) * Plan.LOUNGE_BOOTH_R / D.HORSESHOE_FACET)
	local angles, seats = {}, {}
	for i = 0, n * facets do
		table.insert(angles, a0 + i * per / facets)
	end
	local r = Plan.LOUNGE_BOOTH_SEAT_R
	for k = 1, n do
		local a = a0 + (k - 1 / 2) * per
		-- facing the centre: a seat facing west (plan direction 180, the centre from angle 0) turned by its angle
		seats[k] = { x = cx + r * math.cos(math.rad(a)), y = cy + r * math.sin(math.rad(a)), angle = a, yaw = FACING.W + a }
	end
	return { cx = cx, cy = cy, open = open, a0 = a0, a1 = a0 + wrap, per = per, facets = facets, angles = angles,
		seats = seats }
end

-- A horseshoe's end (Fitout.horseshoe) at its end angle e, whose next facet corner in is at e2 (degrees): h, half the
-- facet's turn (radians); v, the end facet's outward normal (its middle's direction); u, along the facet into the
-- banquette; q, the u coordinate (from the centre) of the end pieces' outer face, the plane square to the facet
-- through the seat front's corner at e, so the end pieces stay inside the plan's sector.
local function horseshoeEnd(e, e2)
	local s = e2 > e and 1 or -1
	local mid = math.rad((e + e2) / 2)
	local h = math.abs(math.rad(e2 - e)) / 2
	local v = { math.cos(mid), math.sin(mid) }
	return { h = h, v = v, u = { -s * v[2], s * v[1] }, q = -Plan.LOUNGE_BOOTH_FRONT_R * math.sin(h) }
end

-- The points of a run round a horseshoe centred on plan (cx, cy) through the facet corners `angles` (degrees, in
-- order) on radius r, and its end specs for Kit.run. Each end (ends[1] at the first angle, ends[2] at the last):
-- "seam", SEAM_W / 2 short of the radial line through it and mitred to it (between two seats' cushions); "cap", on the
-- inner face of the end pieces (HORSESHOE_END_T thick from horseshoeEnd's plane); "over", on to their outer face.
local function horseshoePoints(cx, cy, angles, r, ends)
	local n = #angles
	local pts, specs = {}, {}
	for i, a in angles do
		pts[i] = { r * math.cos(math.rad(a)), r * math.sin(math.rad(a)) }
	end
	for k, at in { { 1, 2, "start" }, { n, n - 1, "finish" } } do
		local i = at[1]
		if ends[k] == "seam" then
			local t = math.rad(angles[i])
			specs[at[3]] = { abut = D.SEAM_W, across = { math.cos(t), math.sin(t), 0 } }
		else
			-- along the end facet from its corner to the end pieces' outer face, and on through them for a cap
			local E = horseshoeEnd(angles[i], angles[at[2]])
			local s = (r - Plan.LOUNGE_BOOTH_FRONT_R) * math.sin(E.h) + (ends[k] == "cap" and D.HORSESHOE_END_T or 0)
			pts[i] = { pts[i][1] + E.u[1] * s, pts[i][2] + E.u[2] * s }
		end
	end
	for i, p in pts do
		pts[i] = { cx + p[1], cy + p[2] }
	end
	return pts, specs
end

-- One band of a horseshoe round plan (cx, cy), between radii r0 and r1 and from z0 to z1, through the facet corners
-- `angles` (degrees, in order), its ends as horseshoePoints': a Kit.run (the joint rule: mitred corners) through the
-- corners on the radius (r0 + r1) / 2, its section narrowed by the facets' half turn so its inner and outer faces'
-- corners lie on r0 and r1 (every band's faces meet the next band's on one line). opts passes Kit.finish's options.
-- Returns the parts.
local function horseshoeBand(m, name, cx, cy, angles, r0, r1, z0, z1, finish, ends, opts)
	local pts, specs = horseshoePoints(cx, cy, angles, (r0 + r1) / 2, ends)
	local o = table.clone(opts or {})
	o.start, o.finish = specs.start, specs.finish
	local h = math.abs(math.rad(angles[2] - angles[1])) / 2
	return Kit.run(m, name, pts, { across = (r1 - r0) * math.cos(h), z0 = z0, z1 = z1 }, finish, o)
end

-- A horseshoe booth (brief 20) round plan (cx, cy) on the floor zFloor, open toward `open` (Fitout.horseshoeLayout),
-- in finishes f {frame, seat, piping, table, top, trim}. The banquette, from the seat front LOUNGE_BOOTH_FRONT_R out to
-- the back's outer face LOUNGE_BOOTH_R, is loungeBanquette's section bent round its table, each band in the layout's
-- facets (horseshoeBand): an f.frame plinth up to the cushions on a toe recessed KICK_D at the front and KICK_H high;
-- per seat an f.seat seat cushion LOUNGE_BOOTH_SEAT deep up to SEAT_Z and a back cushion from the plinth to
-- CUSHION_TOP_GAP under the back's top, seat from seat on SEAM_W radial seams; the f.seat back frame
-- BANQUETTE_BACK_FRAME deep behind them from the floor to LOUNGE_BACK_H; f.piping brass piping: a cord
-- HORSESHOE_PIPING_R round on the seat front's top edge under the cushions, and a strip BRASS_LINE_D thick along the
-- back's top.
-- Each end is closed square to its last facet (horseshoeEnd), HORSESHOE_END_T thick, in f.seat: an arm up to SOFA_ARM_H
-- across the seat, and the back turned across the back cushion and frame to its full height, the back's piping running
-- on over it. Per seat an invisible Seat in the cushion's top (its top at SEAT_Z) facing the centre, as wide as the
-- seat's stretch of the front's chord less a seam and LOUNGE_BOOTH_SEAT deep. In the middle the round low table
-- (Fitout.roundTable): LOUNGE_BOOTH_TABLE_R, its top at LOUNGE_TABLE_H and LOUNGE_TOP_T thick with the A7 profile in
-- f.top, on a turned f.table pedestal with f.trim collars over a disc base with an f.trim rim on sabots; and its brass
-- lamp (Fitout.lamp "brass" in f.trim) LAMP_INSET in from the table's edge toward the opening, where no seat faces it.
-- Returns the layout.
function Fitout.horseshoe(m, cx, cy, open, zFloor, f)
	local L = Fitout.horseshoeLayout(cx, cy, open)
	local A = L.angles
	local rf, rr = Plan.LOUNGE_BOOTH_FRONT_R, Plan.LOUNGE_BOOTH_R
	local rs = rf + Plan.LOUNGE_BOOTH_SEAT -- the seat cushion's back: the back cushion's face
	local rb = rr - D.BANQUETTE_BACK_FRAME -- the back frame's inner face
	local zSeat = zFloor + Plan.SEAT_Z
	local zc = zSeat - D.CUSHION_T
	local zk = zFloor + D.KICK_H
	local zBack = zFloor + D.LOUNGE_BACK_H
	local cap = { "cap", "cap" }
	horseshoeBand(m, "Toe", cx, cy, A, rf + D.KICK_D, rb, zFloor, zk, f.frame, cap)
	horseshoeBand(m, "Plinth", cx, cy, A, rf, rb, zk, zc, f.frame, cap)
	horseshoeBand(m, "BackFrame", cx, cy, A, rb, rr, zFloor, zBack, f.seat, cap)
	horseshoeBand(m, "BackPiping", cx, cy, A, rb, rr, zBack, zBack + D.BRASS_LINE_D, f.piping, { "over", "over" },
		{ decor = true })
	-- the seat front's piping: a cord on the plinth's top front edge, under the cushions' fronts, a tube a facet
	local cord = horseshoePoints(cx, cy, A, rf, cap)
	for i = 1, #cord - 1 do
		Kit.tube(m, "SeatPiping", cord[i][1], cord[i][2], zc, cord[i + 1][1], cord[i + 1][2], zc, D.HORSESHOE_PIPING_R,
			f.piping, { decor = true })
	end
	local n = #L.seats
	local w = 2 * rf * math.sin(math.rad(L.per) / 2) - D.SEAM_W
	for k, s in L.seats do
		local arc = table.move(A, (k - 1) * L.facets + 1, k * L.facets + 1, 1, {})
		local ends = { k == 1 and "cap" or "seam", k == n and "cap" or "seam" }
		horseshoeBand(m, "SeatCushion", cx, cy, arc, rf, rs, zc, zSeat, f.seat, ends)
		horseshoeBand(m, "BackCushion", cx, cy, arc, rs, rb, zc, zBack - D.CUSHION_TOP_GAP, f.seat, ends)
		Kit.boxAt(m, "Seat", s.x, s.y, zSeat - D.PANEL_T / 2, w, Plan.LOUNGE_BOOTH_SEAT, D.PANEL_T, s.yaw, f.seat,
			{ className = "Seat", Transparency = P.Invisible.Transparency })
	end
	for _, e in { { L.a0, A[2] }, { L.a1, A[#A - 1] } } do
		local E = horseshoeEnd(e[1], e[2])
		local uc, c = E.q + D.HORSESHOE_END_T / 2, math.cos(E.h)
		local yaw = math.deg(math.atan2(E.v[2], E.v[1]))
		for _, piece in { { "EndArm", rf, rs, zFloor + D.SOFA_ARM_H }, { "EndBack", rs, rr, zBack } } do
			local vc = (piece[2] + piece[3]) / 2 * c
			Kit.boxAt(m, piece[1], cx + E.v[1] * vc + E.u[1] * uc, cy + E.v[2] * vc + E.u[2] * uc, (zFloor + piece[4]) / 2,
				(piece[3] - piece[2]) * c, D.HORSESHOE_END_T, piece[4] - zFloor, yaw, f.seat)
		end
	end
	local zTop = zFloor + Plan.LOUNGE_TABLE_H
	Fitout.roundTable(m, cx, cy, Plan.LOUNGE_BOOTH_TABLE_R, zFloor, zTop, D.LOUNGE_TOP_T, f.table, nil,
		{ top = f.top, collar = f.trim, base = { trim = f.trim } })
	local lamp, t = Plan.LOUNGE_BOOTH_TABLE_R - D.LAMP_INSET, math.rad(open)
	Fitout.lamp(m, cx + lamp * math.cos(t), cy + lamp * math.sin(t), zTop, f.trim, { kind = "brass" })
	return L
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
-- slot along its back edge, lit by a light of type glowLight (Kit.Light). opts.underGlow (phase 5c1): a lit
-- line of that finish (decor) CLUB_LINE thick under each shelf's front edge, glowing down on the bottles below.
-- opts.mirrors {mirror, frame} (phase 5c2, C5): mirror panels in frames on the back panel in the first MIRROR_LEVELS
-- levels from the cabinet top (above).
function Fitout.backBar(m, r, back, z0, zCab, z1, finish, glow, shelf, glowLight, opts)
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
		if opts and opts.underGlow then
			local zu = z - D.WALL_SHELF_T
			onFace(m, "UnderGlow", b, OPPOSITE[back], -D.CLUB_LINE, 0, zu - D.CLUB_LINE, zu, opts.underGlow,
				{ decor = true, CastShadow = false })
		end
	end
	if opts and opts.mirrors then
		-- C5: in each level, from the shelf under it (or the cabinet) to the glow under the shelf over it, mirror
		-- panels about MIRROR_BAY wide in the glow slot on the back panel's face, each in a frame from its shared corners
		local axis = (back == "S" or back == "N") and "x" or "y"
		local out = (back == "S" or back == "W") and 1 or -1
		local face = ({ S = s[2], N = s[4], W = s[1], E = s[3] })[back]
		local a0, a1 = faceSpan(s, back)
		local n = math.max(1, math.round((a1 - a0) / D.MIRROR_BAY))
		local w, fd, g = D.MIRROR_FRAME_W, 2 * D.MIRROR_T, D.MIRROR_GAP
		local lo = zCab
		for i, z in L.shelves do
			if i > D.MIRROR_LEVELS then
				break
			end
			local z0, z1 = lo + g, z - D.RECESS - D.DIFFUSER_T - g
			for j = 0, n - 1 do
				local b0, b1 = a0 + j * (a1 - a0) / n, a0 + (j + 1) * (a1 - a0) / n
				onFace(m, "Mirror", s, back, -D.MIRROR_T, 0, z0 + w, z1 - w, opts.mirrors.mirror, nil, b0 + w, b1 - w)
				Kit.trimFrame(m, "MirrorFrame", axis, b0, b1, face + out * fd / 2, z0, z1, w, fd, opts.mirrors.frame,
					{ decor = true })
			end
			lo = z
		end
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
-- with its top EMBER_PIT below the counter top, it and its TrenchEmber light tagged Kit.Motion.FlickerTag (the house's
-- ambient fire flicker, Build.Ambient); a flush brass rim (decor) round it from the bed up;
-- a Hood downdraft slot strip along each long side, its top RECESS below the counter top; and Grate
-- bars (decor) GRATE_BAR square along the trench at GRATE_PITCH across it, their tops GRATE_DROP
-- below the counter top. opts (phase 5c2, E2): liner (a trough in that finish lining the trench from the embers
-- up to the grate, LINER_T thick, Kit.trimRect), ledge (a raised shelf TRENCH_LEDGE_L long and TRENCH_LEDGE_H high
-- on the counter beyond each end of the rim, in that finish), hooks (at each end, a rail on two posts HOOK_RAIL_H
-- over the counter or the ledge, in that finish, with HOOK_TONGS stainless tongs hanging on it).
function Fitout.emberTrench(m, t, zBase, zTop, stone, opts)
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
	local ember = Kit.box(m, buildNames().Motion.Ember, t[1], t[2], zBed, t[3], t[4], zEmber, P.Ember, { decor = true, CastShadow = false })
	ember:AddTag(Kit.Motion.FlickerTag)
	Kit.light(ember, "TrenchEmber"):AddTag(Kit.Motion.FlickerTag)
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
	opts = opts or {}
	if opts.liner then
		-- a stainless trough lining the trench from the embers up under the grate, its sides from shared corners
		Kit.trimRect(m, "TrenchLiner", t, zEmber, zg - bar, D.LINER_T, opts.liner)
	end
	for _, side in L.along and { "W", "E" } or { "S", "N" } do
		local zb = zTop
		if opts.ledge then
			-- a raised shelf for plates on the counter beyond the rim's end
			local q = faceRect(L.rim, side, 0, D.TRENCH_LEDGE_L)
			zb = zTop + D.TRENCH_LEDGE_H
			Kit.box(m, "TrenchLedge", q[1], q[2], zTop, q[3], q[4], zb, opts.ledge)
		end
		if opts.hooks then
			-- the cooks' tongs on a rail across the end: two posts, the rail between them, HOOK_TONGS tongs hung on it
			local strip = faceRect(L.rim, side, D.TRENCH_LEDGE_L - D.HOOK_POST, D.TRENCH_LEDGE_L)
			local zr = zb + D.HOOK_RAIL_H
			local rail = strip
			for _, e in BESIDE[side] do
				local q = faceRect(strip, e, -D.HOOK_POST, 0)
				Kit.box(m, "HookPost", q[1], q[2], zb, q[3], q[4], zr, opts.hooks)
				rail = inset(rail, e, D.HOOK_POST)
			end
			Kit.box(m, "HookRail", rail[1], rail[2], zr - D.HOOK_POST, rail[3], rail[4], zr, opts.hooks)
			local r0, r1 = faceSpan(rail, side)
			local hang = faceRect(rail, OPPOSITE[side], 0, D.TONGS_T)
			for k = 1, D.HOOK_TONGS do
				local a = r0 + k * (r1 - r0) / (D.HOOK_TONGS + 1)
				local h = D.TONGS_W / 2
				local q = faceRect(hang, side, -D.TONGS_T, 0, a - h, a + h)
				Kit.box(m, "HookTongs", q[1], q[2], zr - D.HOOK_POST - D.TONGS_L, q[3], q[4], zr - D.HOOK_POST, P.Stainless,
					{ decor = true })
			end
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
-- DIFFUSER_T thick on the ledge behind the lip, hidden by it from the floor, lighting the ceiling. opts.light = false:
-- the strip glows without its Cove light (where a room's light budget is spent).
function Fitout.cove(m, axis, a0, a1, c, out, zCeil, finish, opts)
	local cd, t = D.COVE_D, D.COVE_T
	local zLedge = zCeil - D.COVE_DROP
	offFace(m, "CoveLedge", axis, a0, a1, c, out, 0, cd, zLedge, zLedge + t, finish)
	offFace(m, "CoveLip", axis, a0, a1, c, out, cd - t, cd, zLedge + t, zCeil - D.COVE_DROP / 2, finish)
	local glow = offFace(m, "CoveGlow", axis, a0, a1, c, out, cd - t - D.GLOW_W, cd - t, zLedge + t,
		zLedge + t + D.DIFFUSER_T, P.Glow, { decor = true })
	if not (opts and opts.light == false) then
		Kit.light(glow, "Cove")
	end
	return m, glow
end

-- Screen whose plane is centred on c (across plan `axis`, "x" or "y"), from a0 to a1 along the
-- axis and z0 to z1: a sill and a head rail MULLION square in F.ScreenFrame; stiles MULLION square
-- at both ends and spread evenly between, so no panel is wider than PANEL_W; and between each pair
-- of stiles a panel of F.Screen fabric FABRIC_T thick. opts.kumiko (phase 5c2, E3): a muntin grid in that finish on
-- each panel, KUMIKO_W square and KUMIKO_D deep (above).
function Fitout.screen(m, name, axis, a0, a1, c, z0, z1, opts)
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
			if opts and opts.kumiko then
				-- the panel's kumiko: a muntin up its middle, and rows KUMIKO_PITCH apart butting it from each stile
				local b0, b1 = s + mu, s + step
				local km, kw = (b0 + b1) / 2, D.KUMIKO_W / 2
				piece(name .. "Kumiko", km - kw, km + kw, D.KUMIKO_D, zs, zh, opts.kumiko)
				local rows = math.max(1, math.round((zh - zs) / D.KUMIKO_PITCH))
				for j = 1, rows - 1 do
					local z = zs + j * (zh - zs) / rows
					piece(name .. "Kumiko", b0, km - kw, D.KUMIKO_D, z - kw, z + kw, opts.kumiko)
					piece(name .. "Kumiko", km + kw, b1, D.KUMIKO_D, z - kw, z + kw, opts.kumiko)
				end
			end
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
	return Fitout.screenFrontGaps(m, axis, o0, o1, { { g0, g1 } }, c, side, i0, i1, z0, z1)
end

-- A room front with several walk-in gaps (phase 5c2), each {g0, g1} in order along the opening: Fitout.screenFront's
-- rule for each gap, its runs being the opening's pieces either side of it up to the next gap, and its leaf parking
-- inside the room clear of the neighbouring gaps (i0, i1 for the first and last); no two parked leaves overlap.
-- opts passes Fitout.screen's options (kumiko) to every screen and leaf. Returns the parked leaves' spans {b0, b1}.
function Fitout.screenFrontGaps(m, axis, o0, o1, gaps, c, side, i0, i1, z0, z1, opts)
	local lo = o0
	for _, g in gaps do
		if g[1] > lo then
			Fitout.screen(m, "Screen", axis, lo, g[1], c, z0, z1, opts)
		end
		lo = g[2]
	end
	if o1 > lo then
		Fitout.screen(m, "Screen", axis, lo, o1, c, z0, z1, opts)
	end
	local cl = c + side * (Plan.ROOM_WALL + D.MULLION) / 2
	local leaves = Fitout.screenLeaves(o0, o1, gaps, i0, i1)
	for _, l in leaves do
		Fitout.screen(m, "Leaf", axis, l[1], l[2], cl, z0, z1, opts)
	end
	return leaves
end

-- The parked leaves' spans {b0, b1} of a room front (Fitout.screenFrontGaps's arguments, the parking rule above), in
-- order along the opening.
function Fitout.screenLeaves(o0, o1, gaps, i0, i1)
	local leaves = {}
	for k, g in gaps do
		local g0, g1 = g[1], g[2]
		local w = g1 - g0
		local r0, r1 = k > 1 and gaps[k - 1][2] or o0, k < #gaps and gaps[k + 1][1] or o1
		local b0, b1 = k > 1 and gaps[k - 1][2] or i0, k < #gaps and gaps[k + 1][1] or i1
		local lowLonger = g0 - r0 >= r1 - g1
		if lowLonger and g0 - w >= b0 then
			table.insert(leaves, { g0 - w, g0 })
		elseif not lowLonger and g1 + w <= b1 then
			table.insert(leaves, { g1, g1 + w })
		else
			assert(g0 - w / 2 >= b0 and g1 + w / 2 <= b1, "Fitout.screenFront: the half leaves do not fit in the room")
			table.insert(leaves, { g0 - w / 2, g0 })
			table.insert(leaves, { g1, g1 + w / 2 })
		end
	end
	table.sort(leaves, function(p, q)
		return p[1] < q[1]
	end)
	for k = 2, #leaves do
		assert(leaves[k][1] >= leaves[k - 1][2], "Fitout.screenFrontGaps: two parked leaves overlap")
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
-- opts (phase 5c1; without it the table is as above): top {field, border, inlay}: the A7 profile
-- (Fitout.tableTop); collar: a turned pedestal (Fitout.pedestal) with collars in that finish; spider: a
-- plate in that finish SPIDER_T thick, half the top's radius, under the top; base {r, trim}: a disc base of
-- radius r (default STAND_BASE / 2) with a rim on sabots in trim (spider: with SPIDER_ARMS arms out to the
-- edge band); footring {z, finish}: a footring
-- FOOTRING_IN in from the top's edge at z on spokes from the pedestal.
function Fitout.roundTable(m, cx, cy, r, zFloor, zTop, topT, finish, rim, opts)
	if opts then
		local F = require(script.Parent.Furniture)
		local zUnder = zTop - topT
		local zPed = opts.spider and zUnder - D.SPIDER_T or zUnder
		if opts.spider then
			Kit.cylinder(m, "Spider", cx, cy, zPed, zUnder, r / 2, opts.spider)
			-- its arms out under the top's edge band
			local a0, a1 = r / 2, r - D.TOP_EDGE_IN
			for k = 0, D.SPIDER_ARMS - 1 do
				local th = TURN * (k + 1 / 2) / D.SPIDER_ARMS
				local mid = (a0 + a1) / 2
				Kit.boxAt(m, "SpiderArm", cx + mid * math.cos(th), cy + mid * math.sin(th), (zPed + zUnder) / 2, a1 - a0,
					D.STRETCHER, D.SPIDER_T, math.deg(th), opts.spider)
			end
		end
		local ring = opts.footring
		local zBase = Fitout.pedestal(m, cx, cy, zFloor, zPed, finish, opts.collar,
			opts.base and opts.base.r or D.STAND_BASE / 2, opts.base and opts.base.trim, ring and { ring.z })
		if ring then
			F.footring(m, cx, cy, ring.z, r - D.FOOTRING_IN, 0, ring.finish, true, Plan.PEDESTAL_W / 2 / 2)
		end
		if opts.top then
			Fitout.tableTop(m, cx, cy, r, zUnder, zTop, opts.top)
		else
			Kit.cylinder(m, "TableTop", cx, cy, zUnder, zTop, r, finish)
		end
		if rim then
			local d = D.BRASS_LINE_D
			Kit.cylinder(m, "TableRim", cx, cy, zUnder + d, zTop - d, r + d, rim, { decor = true })
		end
		return m, zBase
	end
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

-- Inlaid rug (U3), square of half-side h (or, with h a pair {hx, hy}, a rect hx by hy half: its lozenge and the
-- lozenge's tips only where they fit inside the band) centred on plan (0, 0) (Fitout.place turns and places it),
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
	local hx, hy = h, h
	if type(h) == "table" then
		hx, hy = h[1], h[2]
	end
	local sq = { -hx, -hy, hx, hy }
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
	-- a tip of the turned square: its corner (L/2, L/2) turned onto the axis
	local q = math.rad(turn)
	local tip = L / 2 * (math.cos(q) + math.sin(q))
	-- a rect rug leaves out the lozenge and its tips where they would reach past the inside of its band
	local lozenge = type(h) ~= "table" or tip + D.RUG_TIP <= math.min(hx, hy) - b
	if lozenge then
		Kit.boxAt(m, "RugLozenge", 0, 0, (z1 + z2) / 2, L, L, t, turn, f.band, o)
		Kit.boxAt(m, "RugLozenge", 0, 0, (z2 + z3) / 2, L2, L2, t, turn, f.line, o)
		Kit.boxAt(m, "RugLozenge", 0, 0, (z3 + z3 + t) / 2, L3, L3, t, turn, f.field, o)
	end
	local cx, cy = hx - b / 2, hy - b / 2
	local tips = { { cx, cy }, { -cx, cy }, { cx, -cy }, { -cx, -cy } }
	if lozenge then
		tips = { { tip, 0 }, { -tip, 0 }, { 0, tip }, { 0, -tip }, table.unpack(tips) }
	end
	for _, p in tips do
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
-- line (decor) BRASS_LINE high round its top, BRASS_LINE_D proud. Both are structure, locked
-- (Kit.structural); the sconces built into the same model are not.
function Fitout.pilaster(m, axis, a, c, out, z0, z1, finish, capital)
	local w, d = D.PILASTER_W / 2, D.BRASS_LINE_D
	Kit.structural(offFace(m, "Pilaster", axis, a - w, a + w, c, out, 0, D.PILASTER_D, z0, z1, finish))
	Kit.structural(offFace(m, "PilasterCapital", axis, a - w - d, a + w + d, c, out, 0, D.PILASTER_D + d,
		z1 - D.BRASS_LINE, z1, capital, { decor = true }))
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

-- ---------------------------------------------------------------- furniture families (phase 5c1)
-- Built first in ECLIPSE; every option is off unless given, so other zones switch details on per call.

-- The plan side a seat facing plan yaw `yaw` faces (FACING's inverse; -90 and 270 both face east).
local function facingSide(yaw)
	local full = math.deg(TURN)
	local y = yaw % full
	for side, v in FACING do
		if v % full == y then
			return side
		end
	end
	error("Fitout: no side faces yaw " .. tostring(yaw))
end
Fitout.facingSide = facingSide

-- Tufting buttons (A5) on the `face` side of the cushion or pad over rect q from z0 to z1: a grid as near
-- TUFT_PITCH as fills the face evenly, each a TUFT_R disc TUFT_D proud, in `finish` (decor).
function Fitout.tufts(m, q, face, z0, z1, finish)
	local a0, a1 = faceSpan(q, face)
	local cols = math.max(1, math.round((a1 - a0) / D.TUFT_PITCH))
	local rows = math.max(1, math.round((z1 - z0) / D.TUFT_PITCH))
	local f = faceRect(q, face, 0, D.TUFT_D)
	local alongX = face == "S" or face == "N"
	for i = 1, cols do
		local a = a0 + (i - 1 / 2) * (a1 - a0) / cols
		for j = 1, rows do
			local z = z0 + (j - 1 / 2) * (z1 - z0) / rows
			if alongX then
				Kit.tube(m, "Tuft", a, f[2], z, a, f[4], z, D.TUFT_R, finish, { decor = true })
			else
				Kit.tube(m, "Tuft", f[1], a, z, f[3], a, z, D.TUFT_R, finish, { decor = true })
			end
		end
	end
end

-- n A5 cushions (Furniture.cushion: body, top panel as the Seat, welts) from z0 to z1 filling rect r in a row
-- along plan `axis`, SEAM_W apart, each facing plan yaw `yaw`; finishes f {seat, piping}. Returns their rects.
function Fitout.cushionRow(m, r, axis, n, z0, z1, yaw, f)
	local Furniture = require(script.Parent.Furniture)
	local a0, a1 = axis == "x" and r[1] or r[2], axis == "x" and r[3] or r[4]
	local c0, c1 = axis == "x" and r[2] or r[1], axis == "x" and r[4] or r[3]
	local len = (a1 - a0) / n
	local out = {}
	for i = 1, n do
		local a = a0 + (i - 1 / 2) * len
		local c = (c0 + c1) / 2
		local x, y = axis == "x" and a or c, axis == "x" and c or a
		-- the cushion's own sx runs across its facing: along the row
		Furniture.cushion(m, x, y, yaw, len - D.SEAM_W, c1 - c0, z0, z1, f, true)
		local h = (len - D.SEAM_W) / 2
		table.insert(out, axis == "x" and { a - h, c0, a + h, c1 } or { c0, a - h, c1, a + h })
	end
	return out
end

-- A pedestal centred on plan (cx, cy) from zFloor to zTop in `finish`, on a disc base of radius baseR. With
-- `collar`, a turned post (Furniture.turnedPost) narrowing from PEDESTAL_W / 2 to half of it, with collars at
-- its foot, top and each z in `at`; else a plain PEDESTAL_W cylinder. With `trim`, the base is
-- Furniture.discBase (rim, sabots) in it; else a plain disc STAND_BASE_T thick. Returns the base's top.
function Fitout.pedestal(m, cx, cy, zFloor, zTop, finish, collar, baseR, trim, at)
	local Furniture = require(script.Parent.Furniture)
	local zBase
	if trim then
		zBase = Furniture.discBase(m, cx, cy, baseR, zFloor, 0, finish, trim)
	else
		zBase = zFloor + D.STAND_BASE_T
		Kit.cylinder(m, "TableBase", cx, cy, zFloor, zBase, baseR, finish)
	end
	local p = Plan.PEDESTAL_W / 2
	if collar then
		Furniture.turnedPost(m, cx, cy, zBase, zTop, p, p / 2, finish, collar, at)
	else
		Kit.cylinder(m, "Pedestal", cx, cy, zBase, zTop, p, finish)
	end
	return zBase
end

-- A table top with the A7 edge profile centred on plan (cx, cy), from zU to zTop: round of radius `size`, or
-- a rectangle {sx, sy}. Its lower half is an edge band TOP_EDGE_IN in from the edge in f.border; its upper
-- half the f.border border, a brass f.inlay line INLAY_W wide TOP_BORDER in from the edge, and the f.field
-- field inside it, each ring INLAY_STEP below the next one in. Returns the field.
function Fitout.tableTop(m, cx, cy, size, zU, zTop, f)
	local zm = (zU + zTop) / 2
	local st = D.INLAY_STEP
	local function piece(name, inset, z0, z1, finish, opts)
		if type(size) == "number" then
			return Kit.cylinder(m, name, cx, cy, z0, z1, size - inset, finish, opts)
		end
		local hx, hy = size[1] / 2 - inset, size[2] / 2 - inset
		return Kit.box(m, name, cx - hx, cy - hy, z0, cx + hx, cy + hy, z1, finish, opts)
	end
	piece("TopEdge", D.TOP_EDGE_IN, zU, zm, f.border)
	piece("TopBorder", 0, zm, zTop - 2 * st, f.border)
	piece("TopInlay", D.TOP_BORDER, zm, zTop - st, f.inlay, { decor = true })
	return piece("Top", D.TOP_BORDER + D.INLAY_W, zm, zTop, f.field)
end

-- A plan point and helpers for a run along an axis-aligned line (x0, y0)-(x1, y1) whose front faces plan yaw
-- `face`: at(a, o) is the plan point a along the run from its low end and o out toward the front.
local function runFrame(x0, y0, x1, y1, face)
	local side = facingSide(face)
	local alongX = y0 == y1
	local a0 = alongX and math.min(x0, x1) or math.min(y0, y1)
	local a1 = alongX and math.max(x0, x1) or math.max(y0, y1)
	local c = alongX and y0 or x0
	local s = (side == "N" or side == "E") and 1 or -1
	local function at(a, o)
		if alongX then
			return a, c + s * o
		end
		return c + s * o, a
	end
	local function box(m, name, b0, b1, o0, o1, z0, z1, finish, opts)
		local xa, ya = at(b0, o0)
		local xb, yb = at(b1, o1)
		return Kit.box(m, name, math.min(xa, xb), math.min(ya, yb), z0, math.max(xa, xb), math.max(ya, yb), z1, finish, opts)
	end
	return { a0 = a0, a1 = a1, at = at, box = box, side = side, alongX = alongX }
end

-- A leaning ledge (standing only) along the line (x0, y0)-(x1, y1) on a wall face or a rail line, LEDGE_D
-- deep toward plan yaw `face`, its top at zFloor + COUNTER_Z: a LEDGE_T board whose upper half runs the full
-- depth in f.top and whose lower half (f.frame) stands LEDGE_EDGE back from the front, a brass f.trim inlay
-- line along the top LEDGE_EDGE in from the front; supports about every LEDGE_STEP: opts.posts, a free-
-- standing LEDGE_POST post at the line with a brace to the board's front (for a rail line), else a wall
-- bracket (a plate on the wall, an arm under the board and a brace); and a brass f.trim foot rail
-- LEDGE_RAIL_R round, LEDGE_FOOT_SET out from the line with its top at FOOTREST_Z, on a standoff at each
-- support, with an end cap at each end. About 20 parts per 16 studs. opts.setDown: the top carries its set-down anchors
-- (Kit.setDowns, keyed by m's name), for a bare ledge with no seats.
function Fitout.ledge(m, x0, y0, x1, y1, face, zFloor, f, opts)
	opts = opts or {}
	local R = runFrame(x0, y0, x1, y1, face)
	local d, t, e = Plan.LEDGE_D, D.LEDGE_T, D.LEDGE_EDGE
	local zTop = zFloor + Plan.COUNTER_Z
	local zm, zb = zTop - t / 2, zTop - t
	local top = R.box(m, "LedgeTop", R.a0, R.a1, 0, d, zm, zTop, f.top)
	if opts.setDown then
		Kit.setDowns(top, m.Name)
	end
	R.box(m, "LedgeEdge", R.a0, R.a1, 0, d - e, zb, zm, f.frame)
	R.box(m, "LedgeInlay", R.a0, R.a1, d - e - D.INLAY_W, d - e, zTop, zTop + D.INLAY_STEP, f.trim, { decor = true })
	local rr = D.LEDGE_RAIL_R
	local zr = zFloor + Plan.FOOTREST_Z - rr
	local fo = Plan.LEDGE_FOOT_SET
	local w = opts.posts and D.LEDGE_POST or D.BRACKET_T
	local n = math.max(1, math.round((R.a1 - R.a0) / D.LEDGE_STEP))
	for i = 0, n do
		local a = R.a0 + w / 2 + i * (R.a1 - R.a0 - w) / n
		local p0, p1 = a - w / 2, a + w / 2
		local zLow
		if opts.posts then
			R.box(m, "LedgePost", p0, p1, 0, w, zFloor, zb, f.frame)
			zLow = zb - (d - e)
		else
			zLow = zb - (d - e)
			R.box(m, "BracketPlate", p0, p1, 0, D.BRACKET_T, zLow, zb, f.frame)
			R.box(m, "BracketArm", p0, p1, D.BRACKET_T, d - e, zb - D.BRACKET_T, zb, f.frame)
		end
		local xa, ya = R.at(a, w)
		local xb, yb = R.at(a, d - e)
		Kit.segment(m, "LedgeBrace", xa, ya, zLow, xb, yb, zb, D.BRACKET_T, f.frame)
		local sx, sy = R.at(a, opts.posts and w or 0)
		local rx, ry = R.at(a, fo)
		Kit.tube(m, "RailStandoff", sx, sy, zr, rx, ry, zr, rr / 2, f.trim)
	end
	local ca, cb = R.a0 + D.CAP_L, R.a1 - D.CAP_L
	local ax, ay = R.at(ca, fo)
	local bx, by = R.at(cb, fo)
	Kit.tube(m, "FootRail", ax, ay, zr, bx, by, zr, rr, f.trim)
	for _, pr in { { R.a0, ca }, { cb, R.a1 } } do
		local px, py = R.at(pr[1], fo)
		local qx, qy = R.at(pr[2], fo)
		Kit.tube(m, "RailCap", px, py, zr, qx, qy, zr, rr + D.COLLAR_D, f.trim)
	end
	return m
end

-- A drink-ledge ring round a round column centred on plan (cx, cy), from radius rIn (the column's face) to
-- rOut, its top at zFloor + COUNTER_Z: n segments (about RING_SEG long round the outer edge; their outer
-- corners meet) at evenly turned yaws, each a board as Fitout.ledge's (f.top over an f.frame lower half set
-- LEDGE_EDGE back from the outer edge) with a brass f.trim band BRASS_LINE high on its outer face;
-- RING_BRACKETS brackets from the column (a plate, an arm and a brace); and a brass f.trim foot rail of n
-- tubes LEDGE_FOOT_SET out from the column at FOOTREST_Z, on a standoff at each bracket. About 150 parts.
-- opts.arc {a0, a1} (brief 21): only the run from plan angle a0 to a1 (degrees anticlockwise from plan east), its
-- segments and brackets (RING_BRACKETS a turn, at least one) spread over it, its foot rail capped at each end.
-- opts.setDown: each segment's top carries its set-down anchors (Kit.setDowns, keyed by m's name and the segment's
-- number), for a bare ledge with no seats.
function Fitout.ledgeRing(m, cx, cy, rIn, rOut, zFloor, f, opts)
	local arc = opts and opts.arc
	local th0 = arc and math.rad(arc[1]) or 0
	local span = arc and math.rad(arc[2] - arc[1]) or TURN
	local n = math.max(arc and 1 or D.RING_BRACKETS, math.ceil(span * rOut / D.RING_SEG))
	local t, e = D.LEDGE_T, D.LEDGE_EDGE
	local zTop = zFloor + Plan.COUNTER_Z
	local zm, zb = zTop - t / 2, zTop - t
	local half = span / n / 2
	local L = 2 * rOut * math.sin(half)
	local function polar(r, th)
		return cx + r * math.cos(th), cy + r * math.sin(th)
	end
	for k = 0, n - 1 do
		local th = th0 + span * (k + (arc and 1 / 2 or 0)) / n
		local yaw = math.deg(th)
		local x, y = polar((rIn + rOut) / 2, th)
		local top = Kit.boxAt(m, "RingTop", x, y, (zm + zTop) / 2, rOut - rIn, L, zTop - zm, yaw, f.top)
		if opts ~= nil and opts.setDown then
			Kit.setDowns(top, m.Name .. "_" .. (k + 1))
		end
		x, y = polar((rIn + rOut - e) / 2, th)
		Kit.boxAt(m, "RingEdge", x, y, (zb + zm) / 2, rOut - rIn - e, L * (rOut - e) / rOut, zm - zb, yaw, f.frame)
		x, y = polar(rOut * math.cos(half) + D.BRASS_LINE_D / 2, th)
		-- an arc's free ends: the band stops COPLANAR_SET short of the top's end face, so the two don't share it
		local cut0 = arc and k == 0 and D.COPLANAR_SET or 0
		local cut1 = arc and k == n - 1 and D.COPLANAR_SET or 0
		local shift = (cut0 - cut1) / 2 -- along the segment's tangent, toward its higher angle
		x, y = x - shift * math.sin(th), y + shift * math.cos(th)
		-- its top COPLANAR_SET under the ring's top, so the two don't share it
		Kit.boxAt(m, "RingBrass", x, y, zTop - D.COPLANAR_SET - D.BRASS_LINE / 2, D.BRASS_LINE_D, L - cut0 - cut1,
			D.BRASS_LINE, yaw, f.trim, { decor = true })
	end
	local rr = D.LEDGE_RAIL_R
	local zr = zFloor + Plan.FOOTREST_Z - rr
	local rf = rIn + Plan.LEDGE_FOOT_SET
	for k = 0, n - 1 do
		local xa, ya = polar(rf, th0 + span * k / n)
		local xb, yb = polar(rf, th0 + span * (k + 1) / n)
		Kit.tube(m, "RingRail", xa, ya, zr, xb, yb, zr, rr, f.trim)
	end
	if arc then
		for _, th in { th0, th0 + span } do
			local x, y = polar(rf, th)
			Kit.cylinder(m, "RailCap", x, y, zr - rr - D.COLLAR_D, zr + rr + D.COLLAR_D, rr + D.COLLAR_D, f.trim)
		end
	end
	local reach = rOut - rIn - e
	local brackets = arc and math.max(1, math.round(D.RING_BRACKETS * span / TURN)) or D.RING_BRACKETS
	for k = 0, brackets - 1 do
		local th = th0 + span * (k + 1 / 2) / brackets
		local yaw = math.deg(th)
		local zLow = zb - reach
		local x, y = polar(rIn + D.BRACKET_T / 2, th)
		Kit.boxAt(m, "BracketPlate", x, y, (zLow + zb) / 2, D.BRACKET_T, D.BRACKET_T, zb - zLow, yaw, f.frame)
		x, y = polar(rIn + reach / 2, th)
		Kit.boxAt(m, "BracketArm", x, y, zb - D.BRACKET_T / 2, reach, D.BRACKET_T, D.BRACKET_T, yaw, f.frame)
		local xa, ya = polar(rIn, th)
		local xb, yb = polar(rIn + reach, th)
		Kit.segment(m, "BracketBrace", xa, ya, zLow, xb, yb, zb, D.BRACKET_T, f.frame)
		xb, yb = polar(rf, th)
		Kit.tube(m, "RailStandoff", xa, ya, zr, xb, yb, zr, rr / 2, f.trim)
	end
	return m
end

-- A low lounge banquette or sofa over rect r, its seats facing plan yaw `face` (its back on the other side),
-- on the floor zFloor, n Seats SEAT_Z up: a back frame BANQUETTE_BACK_FRAME deep from the floor to zFloor +
-- opts.backH (default LOUNGE_BACK_H) in f.frame; in front of it, opts.backD (the whole back's depth) less the
-- frame, a back cushion per seat from the seat up to CUSHION_TOP_GAP under the frame's top, with a welt
-- plate behind its face (f.seat, f.piping), tufted (Fitout.tufts) with opts.tuft; a plinth under the seats
-- on a toe recess KICK_H high set back KICK_D, with opts.toe {line, light}: a lit line under the overhang
-- and one light of kind `light` shining down; the seats as A5 cushions (Fitout.cushionRow). Ends (opts.lo,
-- opts.hi: the run's low and high ends along it): "arm" (an upholstered arm SOFA_ARM_W long up to
-- SOFA_ARM_H) or a number (a corner that long, cushioned but with no Seat, where two sofas of a U meet).
-- opts.shelf: a LEDGE_T shelf over the back frame in f.top, SHELF_OVER beyond its front, with an f.trim
-- inlay line; opts.throws: a throw cushion (f.throw) leaning on each seat's back cushion. Phase 5c2: opts.spans
-- ({a0, a1} each, along the run): Seats only over the spans, as many as fit at SEAT_PITCH, with a plain cushion
-- (and its back cushion) between them; opts.liftSeat (A10): a pull in that finish on the plinth's front under each
-- seat. Phase 5c3: opts.spanModels (with opts.spans, one model per span): each span's seat cushions, its Seats, are
-- built in that model instead of m (a grill table's, so its seating response sees them). Returns the seats' rects.
-- About 14 parts a seat.
function Fitout.loungeBanquette(m, r, face, zFloor, n, f, opts)
	opts = opts or {}
	local Furniture = require(script.Parent.Furniture)
	local facing = facingSide(face)
	local back = OPPOSITE[facing]
	local bf, bd = D.BANQUETTE_BACK_FRAME, opts.backD
	local zSeat = zFloor + Plan.SEAT_Z
	local zc = zSeat - D.CUSHION_T
	local zBack = zFloor + (opts.backH or D.LOUNGE_BACK_H)
	local zCush = zBack - D.CUSHION_TOP_GAP
	onFace(m, "BackFrame", r, back, -bf, 0, zFloor, zBack, f.frame)
	local front = inset(r, back, bf) -- the cushions' and the seats' zone
	local ends = BESIDE[back]
	local alongX = back == "N" or back == "S"
	local axis = alongX and "x" or "y"
	-- the plinth under everything in front of the frame
	local zk = zFloor + D.KICK_H
	Kit.box(m, "Plinth", front[1], front[2], zk, front[3], front[4], zc, f.frame)
	local toe = inset(front, facing, D.KICK_D)
	Kit.box(m, "PlinthToe", toe[1], toe[2], zFloor, toe[3], toe[4], zk, f.frame)
	if opts.toe then
		local line = onFace(m, "ToeLine", toe, facing, 0, D.CLUB_LINE, zk - D.CLUB_LINE, zk, opts.toe.line,
			{ decor = true, CastShadow = false })
		Kit.light(line, opts.toe.light, Enum.NormalId.Bottom)
	end
	-- the ends: arms or corners
	local run = front
	for i, side in ends do
		local kind = i == 1 and opts.lo or opts.hi
		if kind == "arm" then
			local q = faceRect(run, side, -D.SOFA_ARM_W, 0)
			Kit.box(m, "Arm", q[1], q[2], zc, q[3], q[4], zFloor + D.SOFA_ARM_H, f.seat)
			Kit.box(m, "ArmWelt", q[1] - D.WELT_D, q[2] - D.WELT_D, zFloor + D.SOFA_ARM_H - D.WELT_H / 2, q[3] + D.WELT_D,
				q[4] + D.WELT_D, zFloor + D.SOFA_ARM_H + D.WELT_H / 2, f.piping, { decor = true })
			run = inset(run, side, D.SOFA_ARM_W)
		elseif type(kind) == "number" then
			local q = faceRect(run, side, -kind, 0)
			local seatQ = inset(q, back, bd - bf)
			Furniture.cushion(m, (seatQ[1] + seatQ[3]) / 2, (seatQ[2] + seatQ[4]) / 2, FACING[facing],
				(alongX and seatQ[3] - seatQ[1] or seatQ[4] - seatQ[2]) - D.SEAM_W,
				alongX and seatQ[4] - seatQ[2] or seatQ[3] - seatQ[1], zc, zSeat, f, false)
			local bq = faceRect(q, back, -(bd - bf), 0)
			Kit.box(m, "BackCushion", bq[1], bq[2], zSeat, bq[3], bq[4], zCush, f.seat)
			if opts.tuft then
				Fitout.tufts(m, bq, facing, zSeat, zCush, f.piping)
			end
			run = inset(run, side, kind)
		end
	end
	-- per seat: the back cushion with its welt plate, the seat cushion, a throw
	local seatZone = inset(run, back, bd - bf)
	local seats, backs
	if opts.spans then
		-- Seats only over the spans (each as many as fit at SEAT_PITCH), a plain cushion between them
		seats, backs = {}, {}
		local function piece(b0, b1)
			return alongX and { b0, seatZone[2], b1, seatZone[4] } or { seatZone[1], b0, seatZone[3], b1 }
		end
		local function plain(b0, b1)
			if b1 - b0 > D.SEAM_W then
				local q = piece(b0, b1)
				Furniture.cushion(m, (q[1] + q[3]) / 2, (q[2] + q[4]) / 2, FACING[facing], b1 - b0 - D.SEAM_W,
					alongX and q[4] - q[2] or q[3] - q[1], zc, zSeat, f, false)
				local h = D.SEAM_W / 2
				table.insert(backs, piece(b0 + h, b1 - h))
			end
		end
		local lo, s1 = faceSpan(seatZone, facing)
		for i, sp in opts.spans do
			plain(lo, sp[1])
			local into = opts.spanModels and opts.spanModels[i] or m
			for _, q in Fitout.cushionRow(into, piece(sp[1], sp[2]), axis, math.max(1, math.floor((sp[2] - sp[1]) / Plan.SEAT_PITCH)),
				zc, zSeat, FACING[facing], f) do
				table.insert(seats, q)
				table.insert(backs, q)
			end
			lo = sp[2]
		end
		plain(lo, s1)
	else
		seats = Fitout.cushionRow(m, seatZone, axis, n, zc, zSeat, FACING[facing], f)
		backs = seats
	end
	local isSeat = {}
	for _, q in seats do
		isSeat[q] = true
		if opts.liftSeat then
			-- A10: a brass pull on the plinth's front under the seat, to lift it
			local a = alongX and (q[1] + q[3]) / 2 or (q[2] + q[4]) / 2
			local h, zp = D.LIFT_PULL_W / 2, (zk + zc) / 2
			onFace(m, "LiftPull", front, facing, 0, D.HANDLE_D, zp - D.HANDLE_H / 2, zp + D.HANDLE_H / 2, opts.liftSeat,
				{ decor = true }, a - h, a + h)
		end
	end
	local cz = faceRect(run, back, -(bd - bf), 0)
	local w = D.WELT_D
	for _, q in backs do
		local b = alongX and { q[1], cz[2], q[3], cz[4] } or { cz[1], q[2], cz[3], q[4] }
		Kit.box(m, "BackCushion", b[1], b[2], zSeat, b[3], b[4], zCush, f.seat)
		-- the welt: a plate as long and high as the cushion plus a welt each way, thinner than it, so it shows
		-- round the cushion's edges
		local pw = alongX and { b[1] - w, b[2] + w, b[3] + w, b[4] - w } or { b[1] + w, b[2] - w, b[3] - w, b[4] + w }
		Kit.box(m, "BackWelt", pw[1], pw[2], zSeat - w, pw[3], pw[4], zCush + w, f.piping, { decor = true })
		if opts.tuft then
			Fitout.tufts(m, b, facing, zSeat, zCush, f.piping)
		end
		if opts.throws and isSeat[q] then
			local a0 = faceSpan(q, facing)
			local a = a0 + D.THROW / 2 + D.SEAM_W
			local fr = faceRect(b, facing, 0, D.THROW_T)
			local cx = alongX and a or (fr[1] + fr[3]) / 2
			local cy = alongX and (fr[2] + fr[4]) / 2 or a
			local p = Kit.boxAt(m, "Throw", cx, cy, zSeat + D.THROW / 2, D.THROW, D.THROW_T, D.THROW, FACING[facing], f.throw,
				{ decor = true })
			-- leaning back against the cushion, its foot on the seat
			p.CFrame = p.CFrame * CFrame.Angles(math.atan2(D.THROW_T, D.THROW), 0, 0)
		end
	end
	if opts.shelf then
		local sh = faceRect(r, back, -(bf + D.SHELF_OVER), 0)
		Kit.box(m, "Shelf", sh[1], sh[2], zBack, sh[3], sh[4], zBack + D.LEDGE_T, f.top)
		local il = faceRect(sh, facing, -(D.LEDGE_EDGE + D.INLAY_W), -D.LEDGE_EDGE)
		local zt = zBack + D.LEDGE_T
		Kit.box(m, "ShelfInlay", il[1], il[2], zt, il[3], il[4], zt + D.INLAY_STEP, f.trim, { decor = true })
	end
	return seats
end

-- A counter-height table over rect r on the floor zFloor, its top at zTop (Fitout.tableTop with f.top's
-- {field, border, inlay}): TABLE_LEG legs in f.frame, one TABLE_LEG in from each long edge, about every
-- TABLE_LEG_STEP along it, on brass f.trim sabots with collars, a stretcher across each pair half way up to
-- the footrest; an APRON_H apron round under the top between them; with
-- opts.foot (a side), a brass f.trim foot rail LEDGE_RAIL_R round along that side under the top's edge with
-- its top at FOOTREST_Z, on a standoff from each leg on that side, and an end cap at each end. With opts.low
-- (phase 5c2: a side or card table), the stretchers a quarter of the way up the legs. About 36 parts per 20 studs.
function Fitout.counterTable(m, r, zFloor, zTop, f, opts)
	opts = opts or {}
	local zU = zTop - Plan.TABLE_TOP_T
	Fitout.tableTop(m, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, { r[3] - r[1], r[4] - r[2] }, zU, zTop, f.top)
	local alongX = r[3] - r[1] >= r[4] - r[2]
	local lg = D.TABLE_LEG
	local inner = { r[1] + lg, r[2] + lg, r[3] - lg, r[4] - lg }
	local za = zU - D.APRON_H
	for _, side in { "S", "N", "W", "E" } do
		onFace(m, "Apron", inner, side, -lg / 2, 0, za, zU, f.frame)
	end
	local a0, a1 = alongX and inner[1] or inner[2], alongX and inner[3] or inner[4]
	local n = math.max(1, math.round((a1 - a0) / D.TABLE_LEG_STEP))
	local z0 = zFloor + D.SABOT_H
	local legs = {}
	local zs = opts.low and zFloor + (za - zFloor) / 2 / 2 or zFloor + Plan.FOOTREST_Z / 2
	for i = 0, n do
		local a = a0 + i * (a1 - a0) / n
		local pair = alongX and { inner[2], inner[4] } or { inner[1], inner[3] }
		for _, c in pair do
			local x, y = alongX and a or c, alongX and c or a
			Kit.box(m, "Leg", x - lg / 2, y - lg / 2, z0, x + lg / 2, y + lg / 2, za, f.frame)
			local s = lg / 2 + D.COLLAR_D
			Kit.box(m, "Sabot", x - s, y - s, zFloor, x + s, y + s, z0, f.trim)
			Kit.box(m, "LegCollar", x - s, y - s, z0, x + s, y + s, z0 + D.COLLAR_H, f.trim, { decor = true })
			table.insert(legs, { x, y })
		end
		-- a stretcher across each pair, low
		local h = D.STRETCHER / 2
		if alongX then
			Kit.box(m, "Stretcher", a - h, pair[1], zs - h, a + h, pair[2], zs + h, f.frame)
		else
			Kit.box(m, "Stretcher", pair[1], a - h, zs - h, pair[2], a + h, zs + h, f.frame)
		end
	end
	if opts.foot then
		local rr = D.LEDGE_RAIL_R
		local zr = zFloor + Plan.FOOTREST_Z - rr
		local edge = ({ S = r[2] + rr, N = r[4] - rr, W = r[1] + rr, E = r[3] - rr })[opts.foot]
		local legLine = ({ S = inner[2], N = inner[4], W = inner[1], E = inner[3] })[opts.foot]
		local railX = opts.foot == "W" or opts.foot == "E"
		local b0, b1 = a0 - lg / 2, a1 + lg / 2
		local function pt(a)
			if railX then
				return edge, a
			end
			return a, edge
		end
		local ax, ay = pt(b0 + D.CAP_L)
		local bx, by = pt(b1 - D.CAP_L)
		Kit.tube(m, "FootRail", ax, ay, zr, bx, by, zr, rr, f.trim)
		for _, pr in { { b0, b0 + D.CAP_L }, { b1 - D.CAP_L, b1 } } do
			local px, py = pt(pr[1])
			local qx, qy = pt(pr[2])
			Kit.tube(m, "RailCap", px, py, zr, qx, qy, zr, rr + D.COLLAR_D, f.trim)
		end
		for _, l in legs do
			if (railX and l[1] == legLine) or (not railX and l[2] == legLine) then
				local tx, ty = railX and edge or l[1], railX and l[2] or edge
				Kit.tube(m, "RailStandoff", l[1], l[2], zr, tx, ty, zr, rr / 2, f.trim)
			end
		end
	end
	return m
end

-- The under-bar's work deck under a bar top at zTop: UNDERBAR_CLEAR under the top's underside.
function Fitout.barWorkZ(zTop)
	return zTop - D.TOP_T - D.UNDERBAR_CLEAR
end

-- A bar counter over rect r (C2) with its customer front on side `front`, on zFloor, its top at zTop: a top
-- TOP_T thick in f.top from the staff edge to BAR_OVERHANG beyond the front less the bumper; a padded f.bumper
-- bumper rail BUMPER_R round along the top's front edge; the body in f.body, its customer half to the top and,
-- with opts.underBar, its staff half (BAR_DEPTH / 2 of r's depth) only to the under-bar's work deck
-- UNDERBAR_CLEAR under the top's underside, set back SPEED_RAIL_D for the speed rail; on the front, a brass
-- f.kick kick plate KICK_PLATE_H high, reeds FLUTE_R round about every FLUTE_PITCH (half proud) up to a lit
-- f.led line GLOW_W high under the top with a light of kind opts.ledLight; with opts.edge "brass" (phase 5c2), an
-- f.kick brass line there instead, unlit (f.led and opts.ledLight unused). Returns the work deck's height.
function Fitout.barCounter(m, name, r, front, zFloor, zTop, f, opts)
	opts = opts or {}
	local staff = OPPOSITE[front]
	local depth = (front == "N" or front == "S") and r[4] - r[2] or r[3] - r[1]
	local ub = opts.underBar and depth / 2 or 0
	local zt = zTop - D.TOP_T
	local zWork = Fitout.barWorkZ(zTop)
	-- the top, from the staff edge out over the front
	local top = faceRect(r, front, -depth, D.BAR_OVERHANG - D.BUMPER_R)
	Kit.box(m, name .. "Top", top[1], top[2], zt, top[3], top[4], zTop, f.top)
	local a0, a1 = faceSpan(r, front)
	local bl = faceRect(r, front, D.BAR_OVERHANG - D.BUMPER_R, D.BAR_OVERHANG - D.BUMPER_R)
	local zbm = zTop - D.BUMPER_R
	if front == "N" or front == "S" then
		Kit.tube(m, name .. "Bumper", a0, bl[2], zbm, a1, bl[2], zbm, D.BUMPER_R, f.bumper)
	else
		Kit.tube(m, name .. "Bumper", bl[1], a0, zbm, bl[1], a1, zbm, D.BUMPER_R, f.bumper)
	end
	-- the body: the customer half full height, the staff half to the work deck
	local cust = faceRect(r, front, -(depth - ub), 0)
	Kit.box(m, name, cust[1], cust[2], zFloor, cust[3], cust[4], zt, f.body)
	if ub > 0 then
		local st = inset(faceRect(r, staff, -ub, 0), staff, D.SPEED_RAIL_D)
		Kit.box(m, name .. "UnderBar", st[1], st[2], zFloor, st[3], st[4], zWork, f.body)
	end
	-- the front: kick plate, reeds, the lit line under the top
	local zk = zFloor + D.KICK_PLATE_H
	onFace(m, name .. "KickPlate", r, front, 0, D.BRASS_LINE_D, zFloor, zk, f.kick)
	local zl = zt - D.GLOW_W
	if opts.edge == "brass" then
		onFace(m, name .. "BrassLine", r, front, 0, D.BRASS_LINE_D, zl, zt, f.kick, { decor = true })
	else
		local led = onFace(m, name .. "Led", r, front, 0, D.DIFFUSER_T, zl, zt, f.led, { decor = true, CastShadow = false })
		Kit.light(led, opts.ledLight, SIDE_FACE[front])
	end
	local n = math.max(1, math.round((a1 - a0) / D.FLUTE_PITCH))
	local fl = faceRect(r, front, 0, 0)
	for i = 1, n do
		local a = a0 + (i - 1 / 2) * (a1 - a0) / n
		local x, y = a, fl[2]
		if front == "W" or front == "E" then
			x, y = fl[1], a
		end
		Kit.cylinder(m, name .. "Reed", x, y, zk, zl, D.FLUTE_R, f.body)
	end
	return zWork
end

-- The under-bar (C3) behind bar counter r (Fitout.barCounter with opts.underBar) on its staff side `staff`,
-- its work deck at zWork: rail, the speed rail's strip SPEED_RAIL_D deep along the staff face and zRail its
-- bottom (SPEED_RAIL_H under the deck); cells, one per entry of `stations` in order along the bar, each
-- {kind, rect} on the deck (the staff half less the rail).
function Fitout.underBarLayout(r, staff, zWork, stations)
	local front = OPPOSITE[staff]
	local depth = (front == "N" or front == "S") and r[4] - r[2] or r[3] - r[1]
	local zone = faceRect(r, staff, -depth / 2, 0)
	local deck = inset(zone, staff, D.SPEED_RAIL_D)
	local a0, a1 = faceSpan(r, staff)
	local L = { rail = faceRect(r, staff, -D.SPEED_RAIL_D, 0), zRail = zWork - D.SPEED_RAIL_H, cells = {} }
	local alongX = staff == "N" or staff == "S"
	local w = (a1 - a0) / #stations
	for i, kind in stations do
		local b0, b1 = a0 + (i - 1) * w + D.SEAM_W, a0 + i * w - D.SEAM_W
		table.insert(L.cells, { kind = kind, rect = alongX and { b0, deck[2], b1, deck[4] } or { deck[1], b0, deck[3], b1 } })
	end
	return L
end

-- The under-bar's fixtures (Fitout.underBarLayout), finishes f {steel, mat, ice, frame}: the speed rail, a
-- SPEED_RAIL_T tray along the staff face at zRail with a lip half SPEED_RAIL_H high; per cell by kind:
-- "well" an ice well (a steel bin WELL_D high on the deck, ice heaped FOOD_H on it); "washer" a glass washer
-- (a steel door WASHER_H high on the cabinet's staff face under the deck, a handle, and a rack on the deck);
-- "garnish" a steel tray of GARNISH_CELLS compartments (the fruit is a prop); "mat" a bar mat with MAT_RIBS
-- ribs. Returns the layout.
function Fitout.underBar(m, r, staff, zWork, stations, f)
	local L = Fitout.underBarLayout(r, staff, zWork, stations)
	local q, zr = L.rail, L.zRail
	Kit.box(m, "SpeedRail", q[1], q[2], zr, q[3], q[4], zr + D.SPEED_RAIL_T, f.steel)
	onFace(m, "SpeedRailLip", q, staff, -D.SPEED_RAIL_T, 0, zr, zr + D.SPEED_RAIL_H / 2, f.steel)
	for _, c in L.cells do
		local b = c.rect
		if c.kind == "well" then
			Kit.box(m, "IceWell", b[1], b[2], zWork, b[3], b[4], zWork + D.WELL_D, f.steel)
			local s = D.SEAM_W
			Kit.box(m, "Ice", b[1] + s, b[2] + s, zWork + D.WELL_D, b[3] - s, b[4] - s, zWork + D.WELL_D + D.FOOD_H, f.ice,
				{ decor = true })
		elseif c.kind == "washer" then
			local a0, a1 = faceSpan(b, staff)
			local face = faceRect(r, staff, -(D.SPEED_RAIL_D + D.DOOR_T), -D.SPEED_RAIL_D, a0, a1)
			local z0 = zWork - D.WASHER_H
			Kit.box(m, "WasherDoor", face[1], face[2], z0, face[3], face[4], zWork - D.SEAM_W, f.steel)
			local hd = faceRect(face, staff, 0, D.HANDLE_D, a0 + D.HANDLE_INSET, a1 - D.HANDLE_INSET)
			local zh = zWork - D.SEAM_W - D.HANDLE_DROP
			Kit.box(m, "WasherHandle", hd[1], hd[2], zh - D.HANDLE_H, hd[3], hd[4], zh, f.steel, { decor = true })
			Kit.box(m, "WasherRack", b[1], b[2], zWork, b[3], b[4], zWork + D.RACK_T, f.mat)
		elseif c.kind == "garnish" then
			Kit.box(m, "GarnishTray", b[1], b[2], zWork, b[3], b[4], zWork + D.GN_H, f.steel)
		elseif c.kind == "mat" then
			Kit.box(m, "BarMat", b[1], b[2], zWork, b[3], b[4], zWork + D.MAT_T, f.mat)
			local alongX = staff == "N" or staff == "S"
			local z = zWork + D.MAT_T
			for k = 1, D.MAT_RIBS do
				local t = k / (D.MAT_RIBS + 1)
				local w = D.SEAM_W / 2
				if alongX then
					local y = b[2] + t * (b[4] - b[2])
					Kit.box(m, "MatRib", b[1], y - w, z, b[3], y + w, z + D.MAT_T, f.mat, { decor = true })
				else
					local x = b[1] + t * (b[3] - b[1])
					Kit.box(m, "MatRib", x - w, b[2], z, x + w, b[4], z + D.MAT_T, f.mat, { decor = true })
				end
			end
		end
	end
	return L
end

-- ---------------------------------------------------------------- HWA lower and UMBRA pieces (phase 5c2)
-- Every option is off unless given. Linear members that meet (frames, rims, rails, nosings, collars, trims) are
-- built from shared corner points through Kit.trimRun (Kit.trimRect, Kit.trimFrame): the joint rule.

-- A lounge armchair (A13, A14, A5, A6) over rect r, its back on the `back` side, on zFloor, its Seat's top at zSeat
-- and its back up to zBack: four f.trim sabots under a toe recessed KICK_D all round and KICK_H high; the f.frame
-- body over r up to the cushions; the back, opts.backT deep (default SOFA_BACK_T), in f.seat; an arm on each side
-- (opts.arms {w, z}, default SOFA_ARM_W wide up to SOFA_ARM_H): its body, a roll along its top, a front panel DOOR_T
-- proud up to the roll's top and an f.piping welt round the roll's seam; shape "wing": a wing on each side WING_D
-- deep in front of the back, from the arm's top to zBack; opts.n seats (default one; two: a sofa) side by side, each
-- an A5 cushion (Furniture.cushion) and a back cushion BACK_PAD_T thick from the seat to CUSHION_TOP_GAP under zBack
-- on an f.piping welt plate, tufted (Fitout.tufts) with opts.tuft; with opts.seatD each Seat only that deep against
-- the back (an invisible Seat in the cushion's plain top panel), so the avatar sits deep; opts.throw: a throw
-- cushion (f.throw) leaning on each back cushion; f.wear: an A6 panel on each seat. Built where r is: build it about
-- the origin and place it with Fitout.place to turn it. Returns the seats' rects. About 26 parts (28 wing).
function Fitout.loungeChair(m, r, back, zFloor, zSeat, zBack, f, opts)
	opts = opts or {}
	local Furniture = require(script.Parent.Furniture)
	local fore = OPPOSITE[back]
	local yaw = FACING[fore]
	local alongX = back == "N" or back == "S"
	local zc = zSeat - D.CUSHION_T
	local zk = zFloor + D.SABOT_H + D.KICK_H
	local toe = shrink(r, D.KICK_D)
	Kit.box(m, "Toe", toe[1], toe[2], zFloor + D.SABOT_H, toe[3], toe[4], zk, f.frame)
	local sb = D.STOOL_LEG_FOOT + 2 * D.COLLAR_D -- a sabot as a chair leg's
	for _, x in { toe[1], toe[3] - sb } do
		for _, y in { toe[2], toe[4] - sb } do
			Kit.box(m, "Sabot", x, y, zFloor, x + sb, y + sb, zFloor + D.SABOT_H, f.trim)
		end
	end
	Kit.box(m, "Body", r[1], r[2], zk, r[3], r[4], zc, f.frame)
	local bt = opts.backT or D.SOFA_BACK_T
	onFace(m, "Back", r, back, -bt, 0, zc, zBack, f.seat)
	local front = inset(r, back, bt)
	local aw = opts.arms and opts.arms.w or D.SOFA_ARM_W
	local zArm = opts.arms and opts.arms.z or zFloor + D.SOFA_ARM_H
	local zr = zArm - aw / 2
	local seat = front
	for _, side in BESIDE[back] do
		local q = faceRect(front, side, -aw, 0)
		Kit.box(m, "Arm", q[1], q[2], zc, q[3], q[4], zr, f.seat)
		local mx, my = (q[1] + q[3]) / 2, (q[2] + q[4]) / 2
		if alongX then
			Kit.tube(m, "ArmRoll", mx, q[2], zr, mx, q[4], zr, aw / 2, f.seat)
		else
			Kit.tube(m, "ArmRoll", q[1], my, zr, q[3], my, zr, aw / 2, f.seat)
		end
		onFace(m, "ArmFront", q, fore, 0, D.DOOR_T, zk, zArm, f.seat)
		Kit.box(m, "ArmWelt", q[1] - D.WELT_D, q[2] - D.WELT_D, zr - D.WELT_H / 2, q[3] + D.WELT_D, q[4] + D.WELT_D,
			zr + D.WELT_H / 2, f.piping, { decor = true })
		if opts.shape == "wing" then
			local wq = faceRect(faceRect(front, back, -D.WING_D, 0), side, -aw, 0)
			Kit.box(m, "Wing", wq[1], wq[2], zArm, wq[3], wq[4], zBack, f.seat)
		end
		seat = inset(seat, side, aw)
	end
	-- the seats side by side between the arms
	local n = opts.n or 1
	local a0, a1 = faceSpan(seat, fore)
	local zCush = zBack - D.CUSHION_TOP_GAP
	local cz = inset(seat, back, D.BACK_PAD_T)
	local depth = alongX and cz[4] - cz[2] or cz[3] - cz[1]
	local seats = {}
	for i = 1, n do
		local b0, b1 = a0 + (i - 1) * (a1 - a0) / n, a0 + i * (a1 - a0) / n
		local h = D.SEAM_W / 2
		local q = alongX and { b0 + h, cz[2], b1 - h, cz[4] } or { cz[1], b0 + h, cz[3], b1 - h }
		local x, y = (q[1] + q[3]) / 2, (q[2] + q[4]) / 2
		Furniture.cushion(m, x, y, yaw, b1 - b0 - D.SEAM_W, depth, zc, zSeat, f, not opts.seatD)
		if opts.seatD then
			local sq = faceRect(q, back, D.BACK_PAD_T - opts.seatD, D.BACK_PAD_T)
			sq = faceRect(sq, back, -opts.seatD, 0)
			local sx, sy = sq[3] - sq[1], sq[4] - sq[2]
			if not alongX then
				sx, sy = sy, sx
			end
			Kit.boxAt(m, "Seat", (sq[1] + sq[3]) / 2, (sq[2] + sq[4]) / 2, zSeat - D.PANEL_T / 2, sx, sy, D.PANEL_T, yaw, f.seat,
				{ className = "Seat", Transparency = P.Invisible.Transparency })
		end
		if f.wear then
			Furniture.wearPanel(m, x, y, yaw, b1 - b0 - D.SEAM_W, depth, zSeat, f.wear)
		end
		local bq = faceRect(alongX and { b0 + h, seat[2], b1 - h, seat[4] } or { seat[1], b0 + h, seat[3], b1 - h }, back,
			-D.BACK_PAD_T, 0)
		Kit.box(m, "BackCushion", bq[1], bq[2], zSeat, bq[3], bq[4], zCush, f.seat)
		local w = D.WELT_D
		local pw = alongX and { bq[1] - w, bq[2] + w, bq[3] + w, bq[4] - w } or { bq[1] + w, bq[2] - w, bq[3] - w, bq[4] + w }
		Kit.box(m, "BackWelt", pw[1], pw[2], zSeat - w, pw[3], pw[4], zCush + w, f.piping, { decor = true })
		if opts.tuft then
			Fitout.tufts(m, bq, fore, zSeat, zCush, f.piping)
		end
		if opts.throw then
			local fr = faceRect(bq, fore, 0, D.THROW_T)
			local p = Kit.boxAt(m, "Throw", (fr[1] + fr[3]) / 2, (fr[2] + fr[4]) / 2, zSeat + D.THROW / 2, D.THROW, D.THROW_T,
				D.THROW, yaw, f.throw, { decor = true })
			p.CFrame = p.CFrame * CFrame.Angles(math.atan2(D.THROW_T, D.THROW), 0, 0)
		end
		table.insert(seats, q)
	end
	return seats
end

-- A sideboard (E3 credenza) over rect r against a wall on its `back` side, on zFloor, its top at zTop: an f.top
-- top LEDGE_T thick over r with an f.trim line BRASS_LINE_D proud along its front; under it the f.body body set
-- back DOOR_T behind the fronts, on four slim tapered legs SIDEBOARD_LEG_H high (opts.legs; taperedLegs, f.trim
-- sabots) or on a kick set back KICK_D at the front and ends; along the front a row of opts.drawers drawer fronts
-- (default: as many as are nearest PANEL_W wide) SIDEBOARD_DRAWER_H high under the top, and opts.doors doors (default
-- as many) below them, SEAM_W apart, each with an f.pull pull. About 27 parts for 6 long, with legs.
function Fitout.sideboard(m, r, back, zFloor, zTop, f, opts)
	opts = opts or {}
	local fore = OPPOSITE[back]
	local zt = zTop - D.LEDGE_T
	local body = inset(r, fore, D.DOOR_T)
	local zb
	if opts.legs then
		zb = zFloor + D.SIDEBOARD_LEG_H
		taperedLegs(m, shrink(body, D.TABLE_BASE_INSET), zFloor, zb, D.STOOL_LEG, D.STOOL_LEG_FOOT,
			{ frame = f.body, trim = f.trim })
	else
		zb = zFloor + D.KICK_H
		local k = inset(body, fore, D.KICK_D)
		for _, side in BESIDE[back] do
			k = inset(k, side, D.KICK_D)
		end
		Kit.box(m, "Kick", k[1], k[2], zFloor, k[3], k[4], zb, f.body)
	end
	Kit.box(m, "Body", body[1], body[2], zb, body[3], body[4], zt, f.body)
	Kit.box(m, "Top", r[1], r[2], zt, r[3], r[4], zTop, f.top)
	onFace(m, "TopLine", r, fore, 0, D.BRASS_LINE_D, zTop - D.BRASS_LINE, zTop, f.trim, { decor = true })
	local a0, a1 = faceSpan(r, fore)
	local g = D.SEAM_W / 2
	local nd = opts.drawers or math.max(1, math.round((a1 - a0) / D.PANEL_W))
	local zd1 = zt - g
	local zd0 = zd1 - D.SIDEBOARD_DRAWER_H
	local function fronts(name, count, z0, z1, zPull)
		local w = (a1 - a0) / count
		for i = 0, count - 1 do
			local b0, b1 = a0 + i * w + g, a0 + (i + 1) * w - g
			onFace(m, name, r, fore, -D.DOOR_T, 0, z0, z1, f.body, nil, b0, b1)
			local c, h = (b0 + b1) / 2, D.LIFT_PULL_W / 2
			onFace(m, name .. "Pull", r, fore, 0, D.HANDLE_D, zPull - D.HANDLE_H / 2, zPull + D.HANDLE_H / 2, f.pull,
				{ decor = true }, c - h, c + h)
		end
	end
	fronts("Drawer", nd, zd0, zd1, (zd0 + zd1) / 2)
	fronts("Door", opts.doors or nd, zb + g, zd0 - D.SEAM_W, zd0 - D.SEAM_W - D.HANDLE_DROP)
	return m
end

-- A lit glass cabinet (vitrine: the aging cabinet, the fridges, the nook's case, the humidor) over rect r against a
-- wall on its `back` side, on zFloor, its top at zTop: an f.frame base VITRINE_BASE_H high (Fitout.block, a kick at
-- the front) and a cap VITRINE_CAP_H deep; an f.back back panel BACK_T thick between them; MULLION posts at the two
-- front corners; f.glass glass GLASS_T thick across the front between the posts and down each side, in the posts'
-- plane; inside, opts.shelves f.shelf shelves evenly between base and cap, and opts.rails stainless rails along it
-- under the cap (hanging cuts); a glow strip (f.glow, decor) along the front under the cap with a light of kind
-- `light` shining down (default CaseGlow). Roblox draws nothing transparent behind Glass: fill it with opaque
-- props. opts.base: the base's height (default VITRINE_BASE_H). Returns its inside (Fitout.vitrineLayout). About 12
-- parts with no shelves or rails.
function Fitout.vitrine(m, r, back, zFloor, zTop, f, light, opts)
	opts = opts or {}
	local fore = OPPOSITE[back]
	local zb, zc = zFloor + (opts.base or D.VITRINE_BASE_H), zTop - D.VITRINE_CAP_H
	Fitout.block(m, "VitrineBase", r, zFloor, zb, f.frame, { kick = { [fore] = true } })
	Kit.box(m, "VitrineCap", r[1], r[2], zc, r[3], r[4], zTop, f.frame)
	onFace(m, "VitrineBack", r, back, -D.BACK_T, 0, zb, zc, f.back)
	local mu, g = D.MULLION, D.GLASS_T
	local fr = faceRect(r, fore, -mu, 0)
	for _, side in BESIDE[back] do
		local q = faceRect(fr, side, -mu, 0)
		Kit.box(m, "VitrinePost", q[1], q[2], zb, q[3], q[4], zc, f.frame)
	end
	local a0, a1 = faceSpan(r, fore)
	onFace(m, "VitrineGlass", r, fore, -(mu + g) / 2, -(mu - g) / 2, zb, zc, f.glass, nil, a0 + mu, a1 - mu)
	local sideZone = inset(inset(r, fore, mu), back, D.BACK_T)
	for _, side in BESIDE[back] do
		onFace(m, "VitrineGlass", sideZone, side, -(mu + g) / 2, -(mu - g) / 2, zb, zc, f.glass)
	end
	local L = Fitout.vitrineLayout(r, back, zFloor, zTop, opts)
	local inner = L.rect
	for _, z in L.shelves do
		Kit.box(m, "VitrineShelf", inner[1], inner[2], z - D.WALL_SHELF_T, inner[3], inner[4], z, f.shelf)
	end
	local glow = faceRect(inner, fore, -D.GLOW_W, 0)
	local gp = Kit.box(m, "VitrineGlow", glow[1], glow[2], zc - D.DIFFUSER_T, glow[3], glow[4], zc, f.glow,
		{ decor = true, CastShadow = false })
	Kit.light(gp, light or "CaseGlow")
	for _, q in L.rails do
		Kit.tube(m, "VitrineRail", q[1], q[2], q[5], q[3], q[4], q[5], D.LEDGE_RAIL_R, P.Stainless)
	end
	return L
end

-- The inside of a Fitout.vitrine over rect r against a wall on its `back` side, on zFloor, its top at zTop, with
-- its opts (shelves, rails, base), for its props: {rect (inside the glass, the posts and the back), zFloor (the base's
-- top), zTop (the cap's underside), shelves (their tops, evenly between), rails ({x0, y0, x1, y1, z} each: evenly
-- across its depth, VITRINE_RAIL_DROP under the cap)}.
function Fitout.vitrineLayout(r, back, zFloor, zTop, opts)
	opts = opts or {}
	local fore = OPPOSITE[back]
	local zb, zc = zFloor + (opts.base or D.VITRINE_BASE_H), zTop - D.VITRINE_CAP_H
	local mu = D.MULLION
	local inner = inset(inset(r, fore, mu), back, D.BACK_T)
	for _, side in BESIDE[back] do
		inner = inset(inner, side, mu)
	end
	local L = { rect = inner, zFloor = zb, zTop = zc, shelves = {}, rails = {} }
	local n = opts.shelves or 0
	for i = 1, n do
		table.insert(L.shelves, zb + i * (zc - zb) / (n + 1))
	end
	local k = opts.rails or 0
	local zr = zc - D.VITRINE_RAIL_DROP
	local alongX = back == "N" or back == "S"
	for i = 1, k do
		local t = i / (k + 1)
		local x0, y0, x1, y1
		if alongX then
			x0, x1 = inner[1], inner[3]
			y0 = inner[2] + t * (inner[4] - inner[2])
			y1 = y0
		else
			y0, y1 = inner[2], inner[4]
			x0 = inner[1] + t * (inner[3] - inner[1])
			x1 = x0
		end
		table.insert(L.rails, { x0, y0, x1, y1, zr })
	end
	return L
end

-- Open wall shelving on a wall face at c (across plan `axis`) from a0 to a1, standing out in direction `out`
-- (+1/-1), from z0 to z1, opts.depth deep (default WALL_SHELF_D): f.frame uprights BACK_T thick about every
-- opts.bay (default SHELF_BAY) with one flush at each end, and between each pair f.board boards WALL_SHELF_T thick
-- at z0 and every opts.step (default WALL_SHELF_STEP) up to one flush with z1; with opts.ladder {a, frame, trim}
-- (the library), a rolling ladder parked flat against the shelves at a along them, hung from an f.trim rail along
-- the top front (Fitout.ladder). Returns the levels {b0, b1, z (the board's top), depth} for the props.
function Fitout.wallShelves(m, axis, a0, a1, c, out, z0, z1, f, opts)
	opts = opts or {}
	local L = Fitout.wallShelvesLayout(a0, a1, z0, z1, opts)
	local d, t, st = L.depth, D.BACK_T, D.WALL_SHELF_T
	for i, a in L.uprights do
		offFace(m, "Upright", axis, a - t / 2, a + t / 2, c, out, 0, d, z0, z1, f.frame)
		local bay = L.bays[i]
		if bay then
			for _, zt in L.boards do
				offFace(m, "Board", axis, bay[1], bay[2], c, out, 0, d, zt - st, zt, f.board)
			end
		end
	end
	if opts.ladder then
		Fitout.ladder(m, axis, a0, a1, opts.ladder.a, c + out * d, out, z0, z1, opts.ladder)
	end
	return L.levels
end

-- The layout of a Fitout.wallShelves run from a0 to a1 along its wall, from z0 to z1, with its opts (depth, bay,
-- step), for its props: {depth, uprights (their centres along the run, one flush at each end), bays ({b0, b1}
-- between each pair), boards (the boards' tops: z0 plus a board, every step, one flush with z1), levels ({b0, b1,
-- z (a board's top), depth} for every board under z1)}.
function Fitout.wallShelvesLayout(a0, a1, z0, z1, opts)
	opts = opts or {}
	local d = opts.depth or D.WALL_SHELF_D
	local t, st = D.BACK_T, D.WALL_SHELF_T
	local n = math.max(1, math.round((a1 - a0) / (opts.bay or D.SHELF_BAY)))
	local step = opts.step or D.WALL_SHELF_STEP
	local L = { depth = d, uprights = {}, bays = {}, boards = {}, levels = {} }
	local z = z0 + st
	while z <= z1 - st do
		table.insert(L.boards, z)
		z += step
	end
	table.insert(L.boards, z1)
	for i = 0, n do
		local a = a0 + t / 2 + i * (a1 - a0 - t) / n
		table.insert(L.uprights, a)
		if i < n then
			local b0, b1 = a + t / 2, a0 + t / 2 + (i + 1) * (a1 - a0 - t) / n - t / 2
			table.insert(L.bays, { b0, b1 })
			for _, zt in L.boards do
				if zt < z1 then
					table.insert(L.levels, { b0 = b0, b1 = b1, z = zt, depth = d })
				end
			end
		end
	end
	return L
end

-- A library's rolling ladder on a shelf front at c (across plan `axis`), its rail from a0 to a1 along it, standing out
-- in direction `out`: an f.trim rail LEDGE_RAIL_R round LADDER_RAIL_SET out from the front at z1 on a bracket at each
-- end; the ladder parked flat against the shelves at a along them, LADDER_W wide: two f.frame stiles from z0 to the
-- rail, rungs every LADDER_RUNG, two f.trim hooks over the rail and two wheels at the foot.
function Fitout.ladder(m, axis, a0, a1, a, c, out, z0, z1, f)
	local rr, set = D.LEDGE_RAIL_R, D.LADDER_RAIL_SET
	local zr = z1 - rr
	local function pt(b, o)
		if axis == "x" then
			return b, c + out * o
		end
		return c + out * o, b
	end
	local x0, y0 = pt(a0, set)
	local x1, y1 = pt(a1, set)
	Kit.tube(m, "LadderRail", x0, y0, zr, x1, y1, zr, rr, f.trim)
	for _, b in { a0, a1 } do
		offFace(m, "LadderBracket", axis, b - rr, b + rr, c, out, 0, set, zr - rr, zr + rr, f.trim)
	end
	local w, s = D.LADDER_W / 2, D.LADDER_STILE
	local zFoot = z0 + D.LADDER_WHEEL_R * 2
	for _, e in { -1, 1 } do
		local b = a + e * w
		offFace(m, "LadderStile", axis, b - s / 2, b + s / 2, c, out, set - s / 2, set + s / 2, zFoot, zr, f.frame)
		offFace(m, "LadderHook", axis, b - s / 2, b + s / 2, c, out, set - rr - s, set + rr + s, zr + rr, zr + rr + s, f.trim)
		local wx, wy = pt(b, set)
		local ux, uy = pt(b, set + s)
		Kit.tube(m, "LadderWheel", wx, wy, z0 + D.LADDER_WHEEL_R, ux, uy, z0 + D.LADDER_WHEEL_R, D.LADDER_WHEEL_R, f.trim)
	end
	local k = math.floor((zr - zFoot) / D.LADDER_RUNG)
	for i = 1, k do
		local zg = zFoot + i * (zr - zFoot) / (k + 1)
		offFace(m, "LadderRung", axis, a - w + s / 2, a + w - s / 2, c, out, set - s / 2 / 2, set + s / 2 / 2, zg - s / 2 / 2,
			zg + s / 2 / 2, f.frame)
	end
	return m
end

-- A slatted screen on a centre plane at c (across plan `axis`) from a0 to a1, from z0 to z1, HWA_SCREEN_T thick: an
-- f.plinth plinth KICK_H high set back KICK_D; above it an f.frame frame of MULLION members from its shared corners
-- (Kit.trimFrame); and in it f.slat slats SLAT_W wide and SLAT_T deep about SLAT_PITCH apart, from sill to head.
-- About 16 parts for 8 long.
function Fitout.slatScreen(m, axis, a0, a1, c, z0, z1, f)
	local t, k, mu = Plan.HWA_SCREEN_T, D.KICK_D, D.MULLION
	local zp = z0 + D.KICK_H
	offFace(m, "SlatPlinth", axis, a0 + k, a1 - k, c - t / 2 + k, 1, 0, t - 2 * k, z0, zp, f.plinth)
	Kit.trimFrame(m, "SlatFrame", axis, a0, a1, c, zp, z1, mu, t, f.frame)
	local b0, b1 = a0 + mu, a1 - mu
	local n = math.max(1, math.floor((b1 - b0) / D.SLAT_PITCH))
	for i = 1, n do
		local a = b0 + (i - 1 / 2) * (b1 - b0) / n
		offFace(m, "Slat", axis, a - D.SLAT_W / 2, a + D.SLAT_W / 2, c - D.SLAT_T / 2, 1, 0, D.SLAT_T, zp + mu, z1 - mu, f.slat)
	end
	return m
end

-- A planter box over rect r on zFloor, HWA_PLANTER_H high: an f.box kick KICK_H high set back KICK_D; walls
-- PLANTER_WALL thick from its shared corners (Kit.trimRect) up to a lip; the lip, PLANTER_WALL plus RECESS wide and
-- LEDGE_T high, RECESS proud all round (Kit.trimRect, f.lip); f.soil inside up to PLANTER_GRASS_DROP under the top;
-- and, with `tree` (Fitout.tree's spec), a tree standing in the soil at its centre, its canopy swaying (spec.sway).
-- Returns the soil's top.
function Fitout.planter(m, r, zFloor, f, tree)
	local w, zk = D.PLANTER_WALL, zFloor + D.KICK_H
	local zTop = zFloor + D.HWA_PLANTER_H
	local zl = zTop - D.LEDGE_T
	local k = shrink(r, D.KICK_D)
	Kit.box(m, "PlanterKick", k[1], k[2], zFloor, k[3], k[4], zk, f.box)
	Kit.trimRect(m, "PlanterWall", r, zk, zl, w, f.box)
	Kit.trimRect(m, "PlanterLip", shrink(r, -D.RECESS), zl, zTop, w + D.RECESS, f.lip)
	local inner = shrink(r, w)
	local zSoil = zTop - D.PLANTER_GRASS_DROP
	Kit.box(m, "Soil", inner[1], inner[2], zk, inner[3], inner[4], zSoil, f.soil)
	if tree then
		local spec = table.clone(tree)
		spec.sway = true
		Fitout.tree(m, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, zSoil, spec)
	end
	return zSoil
end

-- A floor lamp centred on plan (cx, cy) on zFloor, square (HWA lower stays square): an f.frame base plate
-- FLOOR_LAMP_BASE square, a stem FLOOR_LAMP_STEM square up to FLOOR_LAMP_H with an f.trim collar at its foot and top,
-- and an f.shade shade LAMP_SHADE square with an f.trim cap, its Lamp light inside (no shadow from the shade); with
-- `kind` a plan yaw, a reading lamp: the shade on an arm FLOOR_LAMP_ARM long reaching that way from the stem's top.
function Fitout.floorLamp(m, cx, cy, zFloor, f, kind)
	local b, st = D.FLOOR_LAMP_BASE / 2, D.FLOOR_LAMP_STEM / 2
	local zb = zFloor + D.STAND_BASE_T
	local zt = zFloor + D.FLOOR_LAMP_H
	Kit.box(m, "LampBase", cx - b, cy - b, zFloor, cx + b, cy + b, zb, f.frame)
	Kit.box(m, "LampStem", cx - st, cy - st, zb, cx + st, cy + st, zt, f.frame)
	local cl = st + D.COLLAR_D
	for _, z in { zb, zt - D.COLLAR_H } do
		Kit.box(m, "LampCollar", cx - cl, cy - cl, z, cx + cl, cy + cl, z + D.COLLAR_H, f.trim, { decor = true })
	end
	local sx, sy = cx, cy
	if type(kind) == "number" then
		local dx, dy = math.cos(math.rad(kind)), math.sin(math.rad(kind))
		sx, sy = cx + dx * D.FLOOR_LAMP_ARM, cy + dy * D.FLOOR_LAMP_ARM
		Kit.segment(m, "LampArm", cx, cy, zt - st, sx, sy, zt - st, D.FLOOR_LAMP_STEM, f.frame)
	end
	local s = D.LAMP_SHADE / 2
	local zs = zt - D.LAMP_SHADE_H
	local shade = Kit.box(m, "LampShade", sx - s, sy - s, zs, sx + s, sy + s, zt, f.shade, { decor = true, CastShadow = false })
	Kit.box(m, "LampCap", sx - s, sy - s, zt, sx + s, sy + s, zt + D.LAMP_CAP_T, f.trim, { decor = true })
	Kit.light(shade, "Lamp")
	return m
end

-- A picture light on a wall face at c (across plan `axis`), centred at a along it and z above the floor, standing
-- out in direction `out`: an f.frame wall plate PICTURE_PLATE square, an arm ROD square PICTURE_ARM out from the wall,
-- a bar PICTURE_BAR square and PICTURE_BAR_L long along the wall across the arm's end, and under the bar an f.glow
-- strip (decor) with its PictureLight shining down the wall.
function Fitout.pictureLight(m, axis, a, c, out, z, f)
	local p, h, br = D.PICTURE_PLATE / 2, D.ROD / 2, D.PICTURE_BAR
	local arm = D.PICTURE_ARM
	offFace(m, "PicturePlate", axis, a - p, a + p, c, out, 0, D.BRACKET_T, z - p, z + p, f.frame, { decor = true })
	offFace(m, "PictureArm", axis, a - h, a + h, c, out, D.BRACKET_T, arm, z - h, z + h, f.frame, { decor = true })
	local l = D.PICTURE_BAR_L / 2
	offFace(m, "PictureBar", axis, a - l, a + l, c, out, arm, arm + br, z - br / 2, z + br / 2, f.frame, { decor = true })
	local glow = offFace(m, "PictureGlow", axis, a - l, a + l, c, out, arm, arm + br, z - br / 2 - D.DIFFUSER_T, z - br / 2,
		f.glow, { decor = true, CastShadow = false })
	Kit.light(glow, "PictureLight")
	return m
end

-- A fireplace (F3) set against a wall face at c (across plan `axis`) from a0 to a1, standing out in direction `out`,
-- on zFloor: a raised f.hearth hearth FIRE_HEARTH_H high from the wall out opts.depth (the surround's, default
-- FIRE_SURROUND_D) plus opts.hearth (default FIRE_HEARTH_D); on it an f.surround surround opts.depth deep up to
-- FIRE_SURROUND_H over the hearth, as two jambs FIRE_JAMB wide and a header over a FIRE_OPEN_H opening; an f.firebox
-- back panel in the opening on the wall; an f.mantel shelf LEDGE_T thick on the surround, SHELF_OVER beyond its front
-- and ends. In the opening on the hearth: an Ember bed FIRE_BED_IN in from the jambs and the back panel, with its
-- Fireplace light, FIRE_LOGS f.log logs on it and two Grate bars across its front. The hearth, surround, back panel
-- and mantel are structure (Kit.structural); the fire is not. The ember bed and its light carry Kit.Motion.FlickerTag
-- (the client motion script flickers them). Returns the ember bed. About 13 parts.
function Fitout.fireplace(m, axis, a0, a1, c, out, zFloor, f, opts)
	opts = opts or {}
	local depth = opts.depth or D.FIRE_SURROUND_D
	local zh = zFloor + D.FIRE_HEARTH_H
	local zo = zh + D.FIRE_OPEN_H
	local zs = zh + D.FIRE_SURROUND_H
	local j = D.FIRE_JAMB
	Kit.structural(offFace(m, "Hearth", axis, a0, a1, c, out, 0, depth + (opts.hearth or D.FIRE_HEARTH_D), zFloor, zh, f.hearth))
	Kit.structural(offFace(m, "Jamb", axis, a0, a0 + j, c, out, 0, depth, zh, zo, f.surround))
	Kit.structural(offFace(m, "Jamb", axis, a1 - j, a1, c, out, 0, depth, zh, zo, f.surround))
	Kit.structural(offFace(m, "Header", axis, a0, a1, c, out, 0, depth, zo, zs, f.surround))
	Kit.structural(offFace(m, "FireboxBack", axis, a0 + j, a1 - j, c, out, 0, D.BACK_T, zh, zo, f.firebox))
	local so = D.SHELF_OVER
	Kit.structural(offFace(m, "Mantel", axis, a0 - so, a1 + so, c, out, 0, depth + so, zs, zs + D.LEDGE_T, f.mantel))
	local i = D.FIRE_BED_IN
	local b0, b1 = a0 + j + i, a1 - j - i
	local o0, o1 = D.BACK_T + i, depth - i
	local ember = offFace(m, "FireEmbers", axis, b0, b1, c, out, o0, o1, zh, zh + D.EMBER_T, P.Ember,
		{ decor = true, CastShadow = false })
	ember:AddTag(Kit.Motion.FlickerTag)
	Kit.light(ember, "Fireplace"):AddTag(Kit.Motion.FlickerTag)
	local function pt(b, o)
		if axis == "x" then
			return b, c + out * o
		end
		return c + out * o, b
	end
	local zl = zh + D.EMBER_T
	for k = 1, D.FIRE_LOGS do
		local o = o0 + (k - 1 / 2) * (o1 - o0) / D.FIRE_LOGS
		local r = D.FIRE_LOG_R
		local inset_ = (k % 2) * D.FIRE_BED_IN
		local xa, ya = pt(b0 + inset_, o)
		local xb, yb = pt(b1 - inset_, o)
		local zk = zl + r + (k % 2) * r
		Kit.tube(m, "Log", xa, ya, zk, xb, yb, zk, r, f.log, { decor = true })
	end
	for _, z in { zl + D.GRATE_BAR, zl + D.FIRE_LOG_R * 2 } do
		local xa, ya = pt(b0, o1)
		local xb, yb = pt(b1, o1)
		Kit.tube(m, "FireGrate", xa, ya, z, xb, yb, z, D.GRATE_BAR / 2, P.Grate, { decor = true })
	end
	return ember
end

-- A baby grand piano facing plan yaw `yaw` (the way its keyboard looks; the pianist faces back), its case PIANO_W
-- across and PIANO_L from the keyboard's edge to the tail, centred on plan (cx, cy), on zFloor; built about the origin
-- facing north in a Model "Piano" and placed (Fitout.place). The case's rim from PIANO_KEYS_Z less KEYBED_H up
-- PIANO_CASE_RISE over the keys, as PIANO_STEPS slices from the tail to the keybed, straight on the pianist's left
-- (bass) side and narrowing on the right to PIANO_TAIL of its width at the tail (a quarter sine); a lid on that
-- straight side's hinge, open PIANO_LID_OPEN degrees on a stick; the keybed PIANO_KEYS_D deep with f.keys white keys,
-- PIANO_SHARPS f.case sharps, two cheek blocks, a fallboard and a music desk; three tapered legs on f.trim casters
-- and a lyre (two rods, the pedal box, three pedals); and the bench in front of the keys, CHAIR_W by CHAIR_DEPTH, an
-- A5 cushion (f.seat, f.piping; its top panel the Seat at SEAT_Z) on four slim legs. Finishes f: case, keys, trim,
-- seat, piping. Returns the model. About 60 parts.
function Fitout.piano(m, cx, cy, yaw, zFloor, f)
	local Furniture = require(script.Parent.Furniture)
	local pm = Instance.new("Model")
	pm.Name = "Piano"
	pm.Parent = m
	local W, L = D.PIANO_W, D.PIANO_L
	local zKeys = zFloor + D.PIANO_KEYS_Z
	local z0 = zKeys - D.PIANO_KEYBED_H
	local z1 = zKeys + D.PIANO_CASE_RISE
	local ke = L / 2 - D.PIANO_KEYS_D -- the keybed's back edge (plan y, about the origin)
	-- the case: slices from the tail to the keybed, from the straight side (x = W / 2) in
	local n = D.PIANO_STEPS
	local function width(y)
		local t = (y + L / 2) / (ke + L / 2)
		return W * (D.PIANO_TAIL + (1 - D.PIANO_TAIL) * math.sin(t * TURN / 2 / 2))
	end
	for i = 1, n do
		local ya, yb = -L / 2 + (i - 1) * (ke + L / 2) / n, -L / 2 + i * (ke + L / 2) / n
		local w = width(yb)
		Kit.box(pm, "PianoCase", W / 2 - w, ya, z0, W / 2, yb, z1, f.case)
	end
	-- the lid on the straight side's hinge, its stick on the rim at the case's middle
	local th = math.rad(D.PIANO_LID_OPEN)
	local lid = Instance.new("Part")
	lid.Name = "PianoLid"
	lid.Size = Vector3.new(W, D.PIANO_LID_T, ke + L / 2)
	lid.CFrame = CFrame.new(Kit.world(W / 2, (ke - L / 2) / 2, z1)) * CFrame.Angles(0, 0, -th)
		* CFrame.new(-W / 2, D.PIANO_LID_T / 2, 0)
	Kit.finish(lid, f.case)
	lid.Parent = pm
	local reach = width(0) - D.MULLION
	local sx = W / 2 - reach
	Kit.segment(pm, "PianoStick", sx, 0, z1, sx, 0, z1 + reach / math.cos(th) * math.sin(th), D.FOOTRING_R * 2, f.case)
	-- the keybed and keys
	Kit.box(pm, "Keybed", -W / 2, ke, z0, W / 2, L / 2, zKeys - D.PIANO_KEY_T, f.case)
	local ch = D.PIANO_CHEEK
	Kit.box(pm, "WhiteKeys", -W / 2 + ch, ke + D.PIANO_FALL_T, zKeys - D.PIANO_KEY_T, W / 2 - ch, L / 2, zKeys, f.keys)
	for _, e in { -1, 1 } do
		local x0 = e < 0 and -W / 2 or W / 2 - ch
		Kit.box(pm, "Cheek", x0, ke, zKeys - D.PIANO_KEY_T, x0 + ch, L / 2, zKeys + D.PIANO_SHARP_H, f.case)
	end
	Kit.box(pm, "Fallboard", -W / 2 + ch, ke, zKeys, W / 2 - ch, ke + D.PIANO_FALL_T, z1, f.case)
	local sd = D.PIANO_KEYS_D / 2
	local kw = (W - 2 * ch) / D.PIANO_SHARPS
	for k = 1, D.PIANO_SHARPS do
		local x = -W / 2 + ch + (k - 1 / 2) * kw
		Kit.box(pm, "Sharp", x - kw / 2 / 2, ke + D.PIANO_FALL_T, zKeys, x + kw / 2 / 2, ke + D.PIANO_FALL_T + sd, zKeys + D.PIANO_SHARP_H,
			f.case)
	end
	local desk = Kit.boxAt(pm, "MusicDesk", 0, ke - D.PIANO_DESK_SET, z1 + D.PIANO_DESK_H / 2, W / 2, D.PIANO_LID_T,
		D.PIANO_DESK_H, 0, f.case)
	desk.CFrame = desk.CFrame * CFrame.Angles(-math.rad(D.PIANO_DESK_TILT), 0, 0)
	-- legs and casters: two under the keybed's ends, one under the tail
	local li = D.PIANO_LEG_IN
	for _, p in { { -W / 2 + li, (ke + L / 2) / 2 }, { W / 2 - li, (ke + L / 2) / 2 }, { W / 2 - width(-L / 2) / 2, -L / 2 + li } } do
		local zc = zFloor + D.PIANO_CASTER_R * 2
		local nseg = D.STOOL_POST_SEGS
		for i = 1, nseg do
			local za, zb = zc + (i - 1) * (z0 - zc) / nseg, zc + i * (z0 - zc) / nseg
			local s = D.PIANO_LEG_FOOT + (D.PIANO_LEG - D.PIANO_LEG_FOOT) * (i - 1 / 2) / nseg
			Kit.boxAt(pm, "PianoLeg", p[1], p[2], (za + zb) / 2, s, s, zb - za, 0, f.case)
		end
		Kit.tube(pm, "Caster", p[1] - D.PIANO_CASTER_R, p[2], zFloor + D.PIANO_CASTER_R, p[1] + D.PIANO_CASTER_R, p[2],
			zFloor + D.PIANO_CASTER_R, D.PIANO_CASTER_R, f.trim)
	end
	-- the lyre under the keybed's middle: two rods, the pedal box, three pedals
	local ly = ke - D.PIANO_LEG_IN
	local zp = zFloor + D.PIANO_PEDAL_Z
	for _, e in { -1, 1 } do
		Kit.segment(pm, "LyreRod", e * D.PIANO_LYRE_W / 2, ly, zp, e * D.PIANO_LYRE_W / 2, ly, z0, D.FOOTRING_R * 2, f.trim)
	end
	local lw = D.PIANO_LYRE_W
	Kit.box(pm, "PedalBox", -lw / 2 - D.PIANO_LEG, ly - D.PIANO_LEG, zp - D.PIANO_LEG, lw / 2 + D.PIANO_LEG, ly + D.PIANO_LEG,
		zp, f.case)
	for k = -1, 1 do
		local x = k * lw / 2
		Kit.box(pm, "Pedal", x - D.FOOTRING_R * 2, ly + D.PIANO_LEG, zp - D.PIANO_LEG / 2 - D.FOOTRING_R, x + D.FOOTRING_R * 2,
			ly + D.PIANO_LEG + D.PIANO_PEDAL_L, zp - D.PIANO_LEG / 2 + D.FOOTRING_R, f.trim)
	end
	-- the bench in front of the keys, the pianist facing the piano (south, about the origin)
	local by = L / 2 + Plan.CHAIR_DEPTH / 2
	local zSeat = zFloor + Plan.SEAT_Z
	local zc = zSeat - D.STOOL_CUSHION_H
	local bw, bd = Plan.CHAIR_W / 2, Plan.CHAIR_DEPTH / 2
	local q = { -bw + D.STOOL_LEG_INSET, by - bd + D.STOOL_LEG_INSET, bw - D.STOOL_LEG_INSET, by + bd - D.STOOL_LEG_INSET }
	taperedLegs(pm, q, zFloor, zc, D.STOOL_LEG, D.STOOL_LEG_FOOT, { frame = f.case, trim = f.trim, apron = true })
	Furniture.cushion(pm, 0, by, 180, 2 * bw, 2 * bd, zc, zSeat, f, true)
	Fitout.place(pm, cx, cy, yaw)
	return pm
end

-- A wicker ceiling fan (F7, K5) centred on plan (cx, cy) under the ceiling zCeil: an f.frame canopy, a rod ROD
-- square down FAN_DROP, a motor housing FAN_MOTOR_R round and FAN_MOTOR_H high with its cap; and FAN_BLADES blades
-- in a Model "Blades" (tagged Kit.Motion.FanTag, its "Pivot" attribute the CFrame the client motion script turns
-- them about): each an f.frame arm from the motor to FAN_ARM_IN and a blade from there to FAN_R, an f.blade wicker
-- panel in an f.frame edge from its shared corners (Kit.trimRun). About 33 parts.
function Fitout.ceilingFan(m, cx, cy, zCeil, f)
	Kit.cylinder(m, "FanCanopy", cx, cy, zCeil - D.CANOPY_T, zCeil, D.CANOPY_R, f.frame)
	local zm = zCeil - D.FAN_DROP
	local h = D.ROD / 2
	Kit.box(m, "FanRod", cx - h, cy - h, zm, cx + h, cy + h, zCeil - D.CANOPY_T, f.frame)
	local zb = zm - D.FAN_MOTOR_H
	Kit.cylinder(m, "FanMotor", cx, cy, zb, zm, D.FAN_MOTOR_R, f.frame)
	Kit.cylinder(m, "FanCap", cx, cy, zb - D.CANOPY_T, zb, D.FAN_MOTOR_R / 2, f.frame)
	local blades = Instance.new("Model")
	blades.Name = "Blades"
	blades:AddTag(Kit.Motion.FanTag)
	local zBlade = (zb + zm) / 2
	blades:SetAttribute(buildNames().Motion.Pivot, CFrame.new(Kit.world(cx, cy, zBlade)))
	local fw, bw = D.FAN_FRAME_W, D.FAN_BLADE_W / 2
	for k = 0, D.FAN_BLADES - 1 do
		local a = TURN * k / D.FAN_BLADES
		local ux, uy = math.cos(a), math.sin(a)
		local vx, vy = -uy, ux
		local function at(u, v)
			return cx + ux * u + vx * v, cy + uy * u + vy * v
		end
		local ax, ay = at(D.FAN_MOTOR_R, 0)
		local bx, by = at(D.FAN_ARM_IN, 0)
		Kit.segment(blades, "FanArm", ax, ay, zBlade, bx, by, zBlade, D.FAN_FRAME_W * 2, f.frame, { decor = true })
		local u0, u1 = D.FAN_ARM_IN, D.FAN_R
		local pts = {}
		for _, c in { { u0 + fw / 2, -bw + fw / 2 }, { u1 - fw / 2, -bw + fw / 2 }, { u1 - fw / 2, bw - fw / 2 }, { u0 + fw / 2, bw - fw / 2 } } do
			local x, y = at(c[1], c[2])
			table.insert(pts, { x, y, zBlade })
		end
		Kit.trimRun(blades, "FanBladeEdge", pts, { 0, 0, 1 }, fw, D.FAN_BLADE_T, f.frame, { closed = true, decor = true })
		local mx, my = at((u0 + u1) / 2, 0)
		Kit.boxAt(blades, "FanBlade", mx, my, zBlade, u1 - u0 - 2 * fw, 2 * bw - 2 * fw, D.FAN_BLADE_T / 2, math.deg(a), f.blade,
			{ decor = true })
	end
	blades.Parent = m
	return blades
end

-- An extraction duct (E5) over plan rect x0..x1, y0..y1 along its longer side, hung under the ceiling zCeil: its
-- top DUCT_HANG under the ceiling and DUCT_H deep (the least that houses a louvre panel or a downlight's trim);
-- segments about DUCT_SEG long (or between the joints at opts.joints, positions along it in order), each a top, two
-- sides and an underside DUCT_SKIN thick, the underside left open over opts.holes (plan rects: the louvres, the
-- downlights); an end cap at each end, between the top and the underside; an f.collar collar COLLAR_D proud and
-- DUCT_COLLAR_W wide round each joint (Kit.trimFrame in the section's plane); f.hanger hangers HANGER square from the
-- ceiling at each end and joint (standing on its collar), DUCT_HANGER_IN in at the ends. Body f.body. The whole duct
-- is structure (Kit.structural). Returns its underside's height.
function Fitout.duct(m, x0, y0, x1, y1, zCeil, f, opts)
	opts = opts or {}
	local Surfaces = require(script.Parent.Surfaces)
	local alongX = x1 - x0 >= y1 - y0
	local a0, a1 = alongX and x0 or y0, alongX and x1 or y1
	local c0, c1 = alongX and y0 or x0, alongX and y1 or x1
	local zt = zCeil - D.DUCT_HANG
	local zb = zt - D.DUCT_H
	local sk = D.DUCT_SKIN
	local function box(name, b0, b1, d0, d1, za, zz, finish)
		local p
		if alongX then
			p = Kit.box(m, name, b0, d0, za, b1, d1, zz, finish)
		else
			p = Kit.box(m, name, d0, b0, za, d1, b1, zz, finish)
		end
		return Kit.structural(p)
	end
	local cuts = { a0 }
	if opts.joints then
		table.move(opts.joints, 1, #opts.joints, 2, cuts)
	else
		local n = math.max(1, math.round((a1 - a0) / D.DUCT_SEG))
		for i = 1, n - 1 do
			table.insert(cuts, a0 + i * (a1 - a0) / n)
		end
	end
	table.insert(cuts, a1)
	local holes = opts.holes or {}
	for i = 1, #cuts - 1 do
		local b0, b1 = cuts[i], cuts[i + 1]
		box("DuctTop", b0, b1, c0, c1, zt - sk, zt, f.body)
		box("DuctSide", b0, b1, c0, c0 + sk, zb, zt - sk, f.body)
		box("DuctSide", b0, b1, c1 - sk, c1, zb, zt - sk, f.body)
		local under = alongX and { b0, c0 + sk, b1, c1 - sk } or { c0 + sk, b0, c1 - sk, b1 }
		for _, q in Surfaces.minus(under, holes) do
			Kit.structural(Kit.box(m, "DuctUnder", q[1], q[2], zb, q[3], q[4], zb + sk, f.body))
		end
		if i > 1 then
			local cd = D.COLLAR_D
			for _, p in Kit.trimFrame(m, "DuctCollar", alongX and "y" or "x", c0 - cd, c1 + cd, b0, zb - cd, zt + cd, cd, D.DUCT_COLLAR_W,
				f.collar) do
				Kit.structural(p)
			end
		end
	end
	for _, e in { { a0, a0 + sk }, { a1 - sk, a1 } } do
		box("DuctEnd", e[1], e[2], c0 + sk, c1 - sk, zb + sk, zt - sk, f.body)
	end
	local hh = D.HANGER / 2
	local cm = (c0 + c1) / 2
	for i, c in cuts do
		local a = i == 1 and a0 + D.DUCT_HANGER_IN or i == #cuts and a1 - D.DUCT_HANGER_IN or c
		-- at a joint the hanger stands on its collar
		local z0 = (i == 1 or i == #cuts) and zt or zt + D.COLLAR_D
		box("DuctHanger", a - hh, a + hh, cm - hh, cm + hh, z0, zCeil, f.hanger)
	end
	return zb
end

-- A louvred panel (E7) over plan rect r, its underside at z (in a duct's underside or a ceiling): an f.frame frame
-- LOUVRE_FRAME wide and LOUVRE_H deep from its shared corners (Kit.trimRect), and in it f.blade blades LOUVRE_T thick
-- along the longer side, about LOUVRE_PITCH apart, each tilted LOUVRE_TILT degrees. Structure (Kit.structural).
function Fitout.louvre(m, r, z, f)
	local fw = D.LOUVRE_FRAME
	for _, p in Kit.trimRect(m, "LouvreFrame", r, z, z + D.LOUVRE_H, fw, f.frame) do
		Kit.structural(p)
	end
	local alongX = r[3] - r[1] >= r[4] - r[2]
	local inner = shrink(r, fw)
	local c0, c1 = alongX and inner[2] or inner[1], alongX and inner[4] or inner[3]
	local n = math.max(1, math.round((c1 - c0) / D.LOUVRE_PITCH))
	local len = alongX and inner[3] - inner[1] or inner[4] - inner[2]
	for i = 1, n do
		local c = c0 + (i - 1 / 2) * (c1 - c0) / n
		local x, y = alongX and (inner[1] + inner[3]) / 2 or c, alongX and c or (inner[2] + inner[4]) / 2
		local p = Kit.boxAt(m, "LouvreBlade", x, y, z + D.LOUVRE_H / 2, len, D.LOUVRE_T, D.LOUVRE_H, alongX and 0 or 90, f.blade)
		p.CFrame = p.CFrame * CFrame.Angles(math.rad(D.LOUVRE_TILT), 0, 0)
		Kit.structural(p)
	end
	return m
end

-- A hidden downlight (item 5) centred on plan (cx, cy) under a ceiling (or a duct's underside) at zCeil: a square
-- f.ring trim ring DOWNLIGHT_RING wide and DOWNLIGHT_H deep from its shared corners (Kit.trimRect), DOWNLIGHT square
-- outside, and in it, up at the ceiling, an f.glow diffuser (decor) with its light of kind `kind` (default HwaDown)
-- shining down: a lit square recessed in a black ring. Not structure: a fitting that gives light. In a duct's
-- underside (Fitout.duct, its hole left open), pass zCeil as the underside plus DOWNLIGHT_H, so the ring sits inside
-- the duct flush with its underside.
function Fitout.downlight(m, cx, cy, zCeil, f, kind)
	local s = D.DOWNLIGHT / 2
	local r = { cx - s, cy - s, cx + s, cy + s }
	Kit.trimRect(m, "DownlightRing", r, zCeil - D.DOWNLIGHT_H, zCeil, D.DOWNLIGHT_RING, f.ring)
	local q = shrink(r, D.DOWNLIGHT_RING)
	local glow = Kit.box(m, "DownlightGlow", q[1], q[2], zCeil - D.DIFFUSER_T, q[3], q[4], zCeil, f.glow,
		{ decor = true, CastShadow = false })
	Kit.light(glow, kind or "HwaDown")
	return glow
end

-- A ceiling service (I6) of kind `kind` centred on plan (cx, cy) under a ceiling at zCeil, each piece SERVICE_T deep
-- below the last: "sprinkler", an f.trim escutcheon SERVICE_R in radius and a pendant head half as wide under it;
-- "detector", an f.body disc SERVICE_R in radius, twice as deep; "speaker", an f.body plate SERVICE_GRILLE square and
-- a round f.grille grille under it, SERVICE_RIM in from its edges; "diffuser", an f.body plate SERVICE_GRILLE square,
-- an f.grille face SERVICE_RIM in from its edges under it, and a core half the plate's side under that. Structure
-- (Kit.structural): fixed to the ceiling face. Returns the model.
function Fitout.ceilingService(m, kind, cx, cy, zCeil, f)
	local t, g = D.SERVICE_T, D.SERVICE_GRILLE
	local z = zCeil
	-- the next piece down, SERVICE_T deep under the last, `side` across, square or round
	local function layer(name, side, finish, round)
		local p = round and Kit.cylinder(m, name, cx, cy, z - t, z, side / 2, finish)
			or Kit.boxAt(m, name, cx, cy, z - t / 2, side, side, t, 0, finish)
		z -= t
		return Kit.structural(p)
	end
	if kind == "sprinkler" then
		layer("SprinklerPlate", 2 * D.SERVICE_R, f.trim, true)
		layer("SprinklerHead", D.SERVICE_R, f.trim, true)
	elseif kind == "detector" then
		Kit.structural(Kit.cylinder(m, "Detector", cx, cy, zCeil - 2 * t, zCeil, D.SERVICE_R, f.body))
	elseif kind == "speaker" then
		layer("SpeakerPlate", g, f.body)
		layer("SpeakerGrille", g - 2 * D.SERVICE_RIM, f.grille, true)
	elseif kind == "diffuser" then
		layer("DiffuserPlate", g, f.body)
		layer("DiffuserFace", g - 2 * D.SERVICE_RIM, f.grille)
		layer("DiffuserCore", g / 2, f.grille)
	else
		error("Fitout.ceilingService: no kind " .. tostring(kind))
	end
	return m
end

-- A byeongpung (A17), a folding screen of BYEONG_PANELS panels standing in a zigzag in rect r against a wall on its
-- `back` side, on zFloor, BYEONG_H high: the panels' edges alternate between the back and the front of r (inset
-- half a frame), each panel an f.frame frame BYEONG_FRAME wide and deep from its shared corners (Kit.trimRun) round
-- an f.panel painted panel FABRIC_T thick. About 30 parts. opts.art (brief 21): a painting on the panels' room-side
-- faces, called once per panel as art(m, plane), plane {origin (world, the face's lower-left corner seen from the
-- room), u (world unit along the face), n (world unit out of it), width, height, s0, s1 (the panel's share of the
-- screen's length, 0 to 1, left to right seen from the room)}.
function Fitout.byeongpung(m, r, back, zFloor, f, opts)
	local alongX = back == "N" or back == "S"
	local a0, a1 = alongX and r[1] or r[2], alongX and r[3] or r[4]
	local fw = D.BYEONG_FRAME
	local wall = ({ S = r[2], N = r[4], W = r[1], E = r[3] })[back]
	local out = (back == "S" or back == "W") and 1 or -1
	local depth = alongX and r[4] - r[2] or r[3] - r[1]
	local o0, o1 = fw / 2, depth - fw / 2
	local z0, z1 = zFloor, zFloor + D.BYEONG_H
	local function pt(a, o)
		if alongX then
			return a, wall + out * o
		end
		return wall + out * o, a
	end
	local n = D.BYEONG_PANELS
	for i = 0, n - 1 do
		local xa, ya = pt(a0 + fw / 2 + i * (a1 - a0 - fw) / n, i % 2 == 0 and o0 or o1)
		local xb, yb = pt(a0 + fw / 2 + (i + 1) * (a1 - a0 - fw) / n, i % 2 == 0 and o1 or o0)
		local dx, dy = xb - xa, yb - ya
		local len = math.sqrt(dx * dx + dy * dy)
		local nx, ny = -dy / len, dx / len
		local h = fw / 2
		-- every other panel (frame, panel and art) tops out COPLANAR_SET lower: at each fold the two frames' top rails
		-- both run through the shared corner, and their tops would share it (their bottoms stand on the floor)
		local top = z1 - i % 2 * D.COPLANAR_SET
		Kit.trimRun(m, "ByeongFrame", { { xa, ya, z0 + h }, { xb, yb, z0 + h }, { xb, yb, top - h }, { xa, ya, top - h } },
			{ nx, ny, 0 }, fw, fw, f.frame, { closed = true })
		Kit.boxAt(m, "ByeongPanel", (xa + xb) / 2, (ya + yb) / 2, (z0 + top) / 2, len - fw, D.FABRIC_T, top - z0 - 2 * fw,
			math.deg(math.atan2(dy, dx)), f.panel)
		if opts and opts.art then
			-- the face toward the room (away from the wall), read left to right from there
			local sx, sy = nx, ny
			if (alongX and sy or sx) * out < 0 then
				sx, sy = -sx, -sy
			end
			local ux, uy = dx / len, dy / len
			local pa, pb = { xa, ya }, { xb, yb }
			if ux * sy - uy * sx > 0 then -- u runs to the right of a viewer facing the face (along -n)
				ux, uy, pa, pb = -ux, -uy, pb, pa
			end
			local w = len - fw
			local ox = (pa[1] + pb[1]) / 2 - ux * w / 2 + sx * D.FABRIC_T / 2
			local oy = (pa[2] + pb[2]) / 2 - uy * w / 2 + sy * D.FABRIC_T / 2
			local reversed = pa[1] ~= xa or pa[2] ~= ya
			local s0, s1 = i / n, (i + 1) / n
			opts.art(m, {
				origin = Kit.world(ox, oy, z0 + fw), u = Kit.world(ux, uy, 0) - Kit.world(0, 0, 0),
				n = Kit.world(sx, sy, 0) - Kit.world(0, 0, 0), width = w, height = top - z0 - 2 * fw,
				s0 = reversed and 1 - s1 or s0, s1 = reversed and 1 - s0 or s1,
			})
		end
	end
	return m
end

-- A standing coat rack centred on plan (cx, cy) on zFloor, inside ROOM_COAT_RACK square: an f.frame base plate
-- COAT_RACK_BASE square, a post COAT_RACK_POST square up to COAT_RACK_H (a standing avatar's height) with an f.trim
-- cap, four f.trim hooks out from the post COAT_HOOK_DROP under its top, and coats (Kit.Finish.Coats in turn) on the
-- hooks of COAT_RACK_COATS sides, hanging COAT_L down. About 9 parts.
function Fitout.coatRack(m, cx, cy, zFloor, f)
	local b, p = D.COAT_RACK_BASE / 2, D.COAT_RACK_POST / 2
	local zb = zFloor + D.STAND_BASE_T
	local zt = zFloor + D.COAT_RACK_H
	Kit.box(m, "RackBase", cx - b, cy - b, zFloor, cx + b, cy + b, zb, f.frame)
	Kit.box(m, "RackPost", cx - p, cy - p, zb, cx + p, cy + p, zt, f.frame)
	local cp = p + D.COLLAR_D
	Kit.box(m, "RackCap", cx - cp, cy - cp, zt, cx + cp, cy + cp, zt + D.COLLAR_H, f.trim)
	local zh = zt - D.COAT_HOOK_DROP
	for k = 0, D.COAT_HOOKS - 1 do
		local a = TURN * k / D.COAT_HOOKS
		local dx, dy = math.cos(a), math.sin(a)
		Kit.segment(m, "RackHook", cx + dx * p, cy + dy * p, zh, cx + dx * (p + D.COAT_HOOK_L), cy + dy * (p + D.COAT_HOOK_L),
			zh + D.HANGER_HOOK, D.FOOTRING_R * 2, f.trim, { decor = true })
		if k < D.COAT_RACK_COATS then
			local coat = Kit.Finish.Coats[k + 1]
			local o = p + D.COAT_T / 2
			Kit.boxAt(m, "Coat", cx + dx * o, cy + dy * o, zh - D.COAT_L / 2, D.COAT_T, D.COAT_W, D.COAT_L, math.deg(a), coat,
				{ decor = true })
		end
	end
	return m
end

-- A raised floor platform (A16: a bangseok, ondol style) over plan rect r, its top `rise` over the floor z, flush on
-- the sides not in opts.open (walls) and stepped on those in it (a set of sides): an f.kick kick KICK_H high set back
-- KICK_D on the open sides; the f.riser body over r, set back NOSING_OVER behind the nosing on the open sides, up to
-- the deck; f.deck boards PLATFORM_BOARD wide (JOINT apart) along its longer side, inside the nosing; and along
-- the open edges an f.nosing nosing NOSING_W wide and NOSING_H deep, its top flush with the deck, from the shared
-- corners where the open edges meet (Kit.trimRun), its free ends on the walls. Structure (Kit.structural): raised floor
-- people walk on. Returns its top. About 10 parts.
function Fitout.platform(m, r, z, rise, f, opts)
	opts = opts or {}
	local open = opts.open or {}
	local zt = z + rise
	local nw = D.NOSING_W
	local function minusOpen(q, d)
		for side in open do
			q = inset(q, side, d)
		end
		return q
	end
	local k = minusOpen(r, D.KICK_D)
	Kit.structural(Kit.box(m, "PlatformKick", k[1], k[2], z, k[3], k[4], z + D.KICK_H, f.kick))
	local b = minusOpen(r, D.NOSING_OVER)
	Kit.structural(Kit.box(m, "PlatformRiser", b[1], b[2], z + D.KICK_H, b[3], b[4], zt - D.FINISH_T, f.riser))
	local deck = minusOpen(r, nw)
	local alongX = deck[3] - deck[1] >= deck[4] - deck[2]
	local c0, c1 = alongX and deck[2] or deck[1], alongX and deck[4] or deck[3]
	local n = math.max(1, math.round((c1 - c0) / D.PLATFORM_BOARD))
	for i = 0, n - 1 do
		local d0, d1 = c0 + i * (c1 - c0) / n, c0 + (i + 1) * (c1 - c0) / n - D.JOINT
		local q = alongX and { deck[1], d0, deck[3], d1 } or { d0, deck[2], d1, deck[4] }
		Kit.structural(Kit.box(m, "PlatformBoard", q[1], q[2], zt - D.FINISH_T, q[3], q[4], zt, f.deck))
	end
	-- the nosing runs: walk the sides in turn from a wall, gathering each run of open sides
	local order = { "S", "E", "N", "W" }
	local c = shrink(r, nw / 2)
	local corner = { { c[1], c[2] }, { c[3], c[2] }, { c[3], c[4] }, { c[1], c[4] } } -- each side's start corner
	local edge = { { r[1], c[2] }, { c[3], r[2] }, { r[3], c[4] }, { c[1], r[4] } } -- its start on the wall before it
	local stop = { { r[3], c[2] }, { c[3], r[4] }, { r[1], c[4] }, { c[1], r[2] } } -- its end on the wall after it
	local first
	for i, side in order do
		if not open[side] then
			first = i
			break
		end
	end
	local zn = zt - D.NOSING_H / 2
	if not first then
		for _, p in Kit.trimRect(m, "PlatformNosing", r, zt - D.NOSING_H, zt, nw, f.nosing) do
			Kit.structural(p)
		end
		return zt
	end
	local run = nil
	for j = 1, #order do
		local i = (first + j - 1) % #order + 1
		if open[order[i]] then
			if not run then
				run = { { edge[i][1], edge[i][2], zn } }
			end
			local nxt = i % #order + 1
			if open[order[nxt]] then
				table.insert(run, { corner[nxt][1], corner[nxt][2], zn })
			else
				table.insert(run, { stop[i][1], stop[i][2], zn })
				for _, p in Kit.trimRun(m, "PlatformNosing", run, { 0, 0, 1 }, nw, D.NOSING_H, f.nosing) do
					Kit.structural(p)
				end
				run = nil
			end
		end
	end
	return zt
end

-- The geometry (Furniture.tableGeometry) of a soban over plan rect r standing on z (Fitout.soban): a 4-seat grill
-- table's (phase 5c3: a `seats`-seat one's, when given), its long axis along r's longer side, its floor
-- SOBAN_Z - TABLE_TOP_Z off z so its top's underside is SOBAN_Z over z. Its setting and its hood (hung from that floor,
-- as over a table) read it.
function Fitout.sobanGeometry(r, z, seats)
	local Furniture = require(script.Parent.Furniture)
	return Furniture.tableGeometry((r[1] + r[3]) / 2, (r[2] + r[4]) / 2, z + Plan.SOBAN_Z - Plan.TABLE_TOP_Z,
		{ rot = r[4] - r[2] > r[3] - r[1], seats = seats or 2 * 2 })
end

-- A soban (A16's low table) over plan rect r, a 4-seat grill table's top in plan, standing on z (the platform), its
-- top's underside SOBAN_Z over it and TABLE_TOP_T thick: the top in the A7 profile (Furniture.wellTop, f.field,
-- f.border, f.inlay), with opts.grill round a square well GRILL_WELL_MARGIN beyond the grill: an f.well well plate
-- with the grill's hole and the grill (Furniture.grill); under it four short legs tapering from SOBAN_LEG to
-- SOBAN_LEG_FOOT on carved f.frame feet, TABLE_BASE_INSET in from the top's corners, an apron and stretchers a quarter
-- of the way up. Returns its geometry (Furniture.tableGeometry, the long axis along r's longer side) for the setting
-- and the hood. Phase 5c3: opts.seats, a soban as that many seats' table top (Fitout.sobanGeometry; default 4);
-- opts.motion, the grill's ember flicker and smoke (Furniture.grill). About 30 parts with the grill.
function Fitout.soban(m, r, z, f, opts)
	opts = opts or {}
	local Furniture = require(script.Parent.Furniture)
	local g = Fitout.sobanGeometry(r, z, opts.seats)
	local cx, cy = g.cx, g.cy
	local sx, sy = r[3] - r[1], r[4] - r[2]
	local o = D.CSG_OVERRUN
	if opts.grill then
		local wh = g.grillR + D.GRILL_WELL_MARGIN
		local well = { cx - wh, cy - wh, cx + wh, cy + wh }
		Furniture.wellTop(m, cx, cy, sx, sy, g.zU, g.zTop, well, f)
		Kit.subtract(m, "WellPlate", Kit.box(nil, "WellPlate", well[1], well[2], g.zU, well[3], well[4], g.zTop, f.well),
			{ Kit.cylinder(nil, "Cut", cx, cy, g.zU - o, g.zTop + o, g.grillR, f.well) }, f.well)
		Furniture.grill(m, g, opts.motion)
	else
		Fitout.tableTop(m, cx, cy, { sx, sy }, g.zU, g.zTop, f)
	end
	local q = shrink(r, D.TABLE_BASE_INSET)
	taperedLegs(m, q, z, g.zU, D.SOBAN_LEG, D.SOBAN_LEG_FOOT, { frame = f.frame, trim = f.frame, apron = true,
		stretcher = (g.zU - z) / 2 / 2 })
	return g
end

-- A floor cushion (A16) centred on plan (cx, cy) facing plan yaw `yaw`, on z: an A5 cushion FLOOR_CUSHION square and
-- FLOOR_CUSHION_H high (Furniture.cushion: body, its top panel the Seat, welts; f.seat, f.piping) and an f.tassel
-- tassel TASSEL long hanging at each corner. 8 parts.
function Fitout.floorCushion(m, cx, cy, yaw, z, f)
	local Furniture = require(script.Parent.Furniture)
	local s = Plan.FLOOR_CUSHION
	Furniture.cushion(m, cx, cy, yaw, s, s, z, z + Plan.FLOOR_CUSHION_H, f, true)
	local h = s / 2 + D.WELT_D
	for _, u in { -1, 1 } do
		for _, v in { -1, 1 } do
			local x, y = local2(cx, cy, yaw, u * h, v * h)
			Kit.boxAt(m, "Tassel", x, y, z + Plan.FLOOR_CUSHION_H / 2, D.TASSEL_W, D.TASSEL_W, D.TASSEL, yaw, f.tassel,
				{ decor = true })
		end
	end
	return m
end

-- Shared with Build.Club: a box off a wall face, a side's face and the side a direction looks toward.
Fitout.offFace = offFace
Fitout.inset = inset
Fitout.SIDE_FACE = SIDE_FACE
Fitout.outSide = outSide
Fitout.OPPOSITE = OPPOSITE
Fitout.FACING = FACING

return Fitout
