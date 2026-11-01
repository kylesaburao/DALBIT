-- ECLIPSE club constructors (phase 5c1): the halo (nested bronze rings on fine cables, a glow line along
-- each, carrying fixtures on ring clamps); the corona (a thin LED oval flush under the ceiling round the halo,
-- with its lights on hidden carriers); moving heads (a base on a ring clamp, a yoke that pans, a head
-- that tilts, a lens with its SpotLight) and strobes hung under the halo; flown line arrays on cables,
-- ceiling and wall speakers, booth monitors and the DJ's speaker stacks; the DJ gear on the club console; LED
-- walls of named panels; the lasers and the heads' burst beams (item 17); haze machines and the colour
-- wash's haze over the pit (item 17); the pit's lit
-- nosings; the flush door's HWA face (LED frame, violet leak, backlit plaque); thin LED lines on a facade
-- run's mullions and sill; the table pucks (item 15). Each builds into the model it is given, or returns a new Model the caller parents;
-- the caller chunks one object per model. Every size comes from Kit.Detail, every finish from Kit.Finish;
-- positions are the caller's (Plan). Fixtures that move (heads) and parts that glow (panels, lines, lenses,
-- beams) are built at rest: Build.ClubRig moves and dims them on each client.
-- Local frames: a fixture is built in frame(x, y, z, yaw), whose local a runs along plan yaw `yaw`,
-- b along yaw + 90 (plan left), z up; at(cf, a, b, z) is a point in it, block() a box in it.
-- Mirror of studio/build/Build/Club.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Fitout = require(script.Parent.Fitout)
local Props = require(script.Parent.Props)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Club = {}

-- BuildNames (the Pivot attribute), required when first used, so the offline gates load this module with Kit alone
local function buildNames()
	return require(script.Parent.Parent.BuildNames)
end

local TURN = 2 * math.pi -- a full turn, in radians
local CYLINDER = Enum.PartType.Cylinder
-- A cylinder's axis is its local X: ALONG turns it onto CFrame.lookAt's forward (local -Z), which is
-- also a frame's b; DOWN points it down.
local ALONG = CFrame.Angles(0, TURN / 4, 0)
local DOWN = CFrame.Angles(0, 0, -TURN / 4)
-- small decor (gear, cables, lenses, lit lines): no collision, no touch, no shadow; a lens or a lit part
-- with its light inside casts no shadow, or it would box the light in
local DECOR = { decor = true, CastShadow = false }
-- The halo's glow at rest, as a fraction of full: its Glow lines' Transparency as Kit.finish builds them (F.ClubLine,
-- DECOR), on Build.ClubRig's scale (Transparency LED_DIM * (1 - glow)). The corona's rest follows it.
local HALO_REST_GLOW = 1 - (DECOR.Transparency or F.ClubLine.Transparency or 0) / D.LED_DIM
-- the plan yaw that turns a frame's a toward each plan side
local SIDE_YAW = { E = 0, N = 90, W = 180, S = -90 }
Club.SIDE_YAW = SIDE_YAW

-- ---------------------------------------------------------------- frames and pieces
local function frame(x, y, z, yaw)
	return CFrame.new(Kit.world(x, y, z)) * Kit.yaw(yaw or 0)
end

local function at(cf, a, b, z)
	return cf * CFrame.new(a, z, -b)
end

local function pt(cf, a, b, z)
	return cf * Vector3.new(a, z, -b)
end

-- The plan yaw (degrees) from plan (x, y) toward plan (tx, ty).
local function toward(x, y, tx, ty)
	return math.deg(math.atan2(ty - y, tx - x))
end
Club.toward = toward

local function part(m, name, cf, size, finish, opts, shape)
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	Kit.finish(p, finish, opts)
	p.Parent = m
	return p
end

-- Box centred on (a, b, z) of frame cf: la along a, lb along b, lz high.
local function block(m, name, cf, a, b, z, la, lb, lz, finish, opts)
	return part(m, name, at(cf, a, b, z), Vector3.new(la, lz, lb), finish, opts)
end

-- Cylinder of radius r and length len along the X axis of CFrame cf, centred on it.
local function rod(m, name, cf, len, r, finish, opts)
	return part(m, name, cf, Vector3.new(len, 2 * r, 2 * r), finish, opts, CYLINDER)
end

-- Vertical cylinder centred on (a, b, z) of frame cf.
local function post(m, name, cf, a, b, z, len, r, finish, opts)
	return rod(m, name, at(cf, a, b, z) * DOWN, len, r, finish, opts)
end

-- Cylinder of radius r between world points p and q.
local function tube(m, name, p, q, r, finish, opts)
	local d = q - p
	-- lookAt needs an up vector off the axis
	local up = math.abs(d.X) + math.abs(d.Z) < math.abs(d.Y) and Vector3.xAxis or Vector3.yAxis
	return rod(m, name, CFrame.lookAt((p + q) / 2, q, up) * ALONG, d.Magnitude, r, finish, opts)
end

local function model(name)
	local m = Instance.new("Model")
	m.Name = name
	return m
end

-- ---------------------------------------------------------------- moving heads and strobes
-- A head's burst beams (item 17) on its Lens (a cylinder whose local X is its aim): an Attachment Origin on the
-- lens's face (`face` out along X, the ClubHead light's Face) and one End `len` beyond it, and two Beams between
-- them, Core (BEAM_CORE_W times the lens's width at its root, BEAM_T) and Glow (BEAM_GLOW_W times as wide,
-- BEAM_GLOW_T, carrying HAZE_TEXTURE so its edges fade), each widening to the ClubHead
-- cone at End and fading to nothing there: additive (LightEmission 1) and self-lit, facing the camera, straight,
-- in the wash's first colour (LightColorUv), built dark (disabled). Build.ClubRig opens them on bursts, moves End
-- to the beam's visible end and widens, fades and colours them.
local function headBeams(lens, face, len)
	local origin = Instance.new("Attachment")
	origin.Name = "Origin"
	origin.Position = Vector3.new(face, 0, 0)
	origin.Parent = lens
	local stop = Instance.new("Attachment")
	stop.Name = "End"
	stop.Position = Vector3.new(face + len, 0, 0)
	stop.Parent = lens
	local w0 = 2 * D.HEAD_LENS_R * D.BEAM_CORE_W
	local w1 = w0 + 2 * len * math.tan(math.rad(Kit.Light.ClubHead.Angle) / 2)
	for _, spec in { { "Core", 1, D.BEAM_T }, { "Glow", D.BEAM_GLOW_W, D.BEAM_GLOW_T } } do
		local beam = Instance.new("Beam")
		beam.Name = spec[1]
		beam.Attachment0 = origin
		beam.Attachment1 = stop
		beam.Color = ColorSequence.new(Kit.LightColorUv)
		beam.Width0 = w0 * spec[2]
		beam.Width1 = w1 * spec[2]
		beam.Transparency = NumberSequence.new(spec[3], 1)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = D.BEAM_BRIGHTNESS
		beam.FaceCamera = true
		beam.Segments = 1
		if spec[1] == "Glow" then
			-- the glow's edges fade (the smoke texture stretched once along it), so no flat panel reads from below
			beam.Texture = D.HAZE_TEXTURE
			beam.TextureMode = Enum.TextureMode.Stretch
			beam.TextureLength = 1
		end
		beam.Enabled = false
		beam.Parent = lens
	end
end

-- A moving head `name` hung under zUnder at plan (x, y), its base along plan yaw `yaw`, at rest pointing
-- straight down: what it hangs from (mount(m, cf) builds it in the head's frame cf at zUnder and returns
-- the base's top, local z, and anchor(a), where a safety cable ties on a along the base; see ringMount);
-- the base (display, vent, a carry handle on each end, a safety cable up to the mount); the pan bearing;
-- Model "Pan" (the yoke: a crossbar and two arms with tilt hubs), with a CFrame attribute Pivot on the pan
-- axis at the yoke's top; inside it Model "Tilt" (the head: body, axle, side panels, cooling fins on its
-- back, snout, bezel and the Lens with its ClubHead SpotLight and its burst beams (headBeams, built at rest
-- straight down to BEAM_HEAD_CLEAR over the pit floor)), with Pivot on the tilt axis, its X along the
-- axis. Build.ClubRig turns Pan about its pivot's Y and Tilt about its pivot's X. Kit.Detail.HEAD_HANG is
-- how far it hangs below zUnder with a ring clamp. Returns the model.
function Club.movingHead(name, x, y, zUnder, yaw, mount)
	local m = model(name)
	local cf = frame(x, y, zUnder, yaw)
	local zTop, anchor = mount(m, cf)
	local bl, bw, bh = D.HEAD_BASE_L, D.HEAD_BASE_W, D.HEAD_BASE_H
	local l = D.CLUB_LINE
	local zBase = zTop - bh / 2
	block(m, "Base", cf, 0, 0, zBase, bl, bw, bh, F.ClubFixture)
	block(m, "Display", cf, 0, bw / 2 + l / 2, zBase, D.HEAD_DISPLAY_W, l, D.HEAD_DISPLAY_H, F.ClubLens, DECOR)
	block(m, "Vent", cf, 0, -bw / 2 - l / 2, zBase, bl / 2, l, bh / 2, F.ClubMetal, DECOR)
	for _, s in { -1, 1 } do
		block(m, "Handle", cf, s * (bl / 2 + D.HANDLE_D), 0, zBase, D.HANDLE_H, bw / 2, D.HANDLE_H, F.ClubMetal)
		for _, u in { -1, 1 } do
			-- each post COPLANAR_SET inside the handle's top and bottom, clear of its faces
			block(m, "HandlePost", cf, s * (bl / 2 + D.HANDLE_D / 2), u * bw / 2 / 2, zBase, D.HANDLE_D, D.HANDLE_H,
				D.HANDLE_H - 2 * D.COPLANAR_SET, F.ClubMetal)
		end
	end
	tube(m, "SafetyCable", pt(cf, bl / 2 - D.HANDLE_INSET, 0, zTop), anchor(bl / 2), D.RIG_CABLE_R, F.ClubCable,
		DECOR)
	local zB = zTop - bh
	post(m, "PanBearing", cf, 0, 0, zB - D.HEAD_BEARING_H / 2, D.HEAD_BEARING_H, D.HEAD_BEARING_R, F.ClubMetal)
	local zY = zB - D.HEAD_BEARING_H
	local pan = model("Pan")
	pan:SetAttribute(buildNames().Motion.Pivot, at(cf, 0, 0, zY))
	local yt, aw = D.HEAD_YOKE_T, D.HEAD_ARM_W
	local armA = D.HEAD_BODY_L / 2 + D.HEAD_GAP + yt / 2
	block(pan, "YokeBar", cf, 0, 0, zY - yt / 2, 2 * armA + yt, aw, yt, F.ClubFixture)
	local zArm = zY - yt
	local zAxis = zArm - D.HEAD_ARM_H + aw / 2
	for _, s in { -1, 1 } do
		block(pan, "YokeArm", cf, s * armA, 0, zArm - D.HEAD_ARM_H / 2, yt, aw, D.HEAD_ARM_H, F.ClubFixture)
		rod(pan, "TiltHub", at(cf, s * (armA + yt / 2 + D.HEAD_HUB_T / 2), 0, zAxis), D.HEAD_HUB_T, D.HEAD_HUB_R,
			F.ClubMetal)
	end
	local tilt = model("Tilt")
	tilt:SetAttribute(buildNames().Motion.Pivot, at(cf, 0, 0, zAxis))
	local hl, hd, hh = D.HEAD_BODY_L, D.HEAD_BODY_D, D.HEAD_BODY_H
	block(tilt, "Head", cf, 0, 0, zAxis, hl, hd, hh, F.ClubFixture)
	rod(tilt, "Axle", at(cf, 0, 0, zAxis), hl + 2 * D.HEAD_GAP, D.HEAD_HUB_R / 2, F.ClubMetal)
	for _, s in { -1, 1 } do
		block(tilt, "SidePanel", cf, 0, s * (hd / 2 + l / 2), zAxis, hl - 2 * D.HEAD_GAP, l, hh / 2, F.ClubMetal)
	end
	for _, a in Props.spread(-hl / 2, hl / 2, D.HEAD_FINS) do
		block(tilt, "Fin", cf, a, 0, zAxis + hh / 2 + D.HEAD_FIN_H / 2, D.HEAD_FIN_T, hd, D.HEAD_FIN_H, F.ClubMetal)
	end
	local zS = zAxis - hh / 2
	post(tilt, "Snout", cf, 0, 0, zS - D.HEAD_SNOUT_H / 2, D.HEAD_SNOUT_H, D.HEAD_SNOUT_R, F.ClubFixture)
	local zN, lt = zS - D.HEAD_SNOUT_H, D.HEAD_LENS_T
	post(tilt, "Bezel", cf, 0, 0, zN + lt / 2, lt, D.HEAD_SNOUT_R + D.HEAD_BEZEL, F.ClubFixture)
	local lens = post(tilt, "Lens", cf, 0, 0, zN - lt / 2, lt, D.HEAD_LENS_R, F.ClubLens, DECOR)
	Kit.light(lens, "ClubHead")
	headBeams(lens, lt / 2, zUnder + zN - lt - (Plan.Z_LOWER - Plan.PIT_DEPTH + D.BEAM_HEAD_CLEAR))
	tilt.Parent = pan
	pan.Parent = m
	return m
end

-- A strobe `name` hung like a moving head (mount as Club.movingHead's), firing straight down: a housing
-- STROBE_L along yaw with an end cap on each end and two cooling fins on top, and under it the Lens bar
-- (STROBE_CAP in from the housing's ends and sides) with its ClubStrobe light. Returns the model.
function Club.strobe(name, x, y, zUnder, yaw, mount)
	local m = model(name)
	local cf = frame(x, y, zUnder, yaw)
	local zTop = mount(m, cf)
	local l, w, h, c = D.STROBE_L, D.STROBE_W, D.STROBE_H, D.STROBE_CAP
	local zH = zTop - h / 2
	block(m, "Housing", cf, 0, 0, zH, l, w, h, F.ClubFixture)
	for _, s in { -1, 1 } do
		block(m, "EndCap", cf, s * (l / 2 + c / 2), 0, zH, c, w + c, h + c, F.ClubMetal)
		block(m, "Fin", cf, 0, s * w / 2 / 2, zTop + D.HEAD_FIN_H / 2, l - 2 * c, D.HEAD_FIN_T, D.HEAD_FIN_H, F.ClubMetal)
	end
	local lens = block(m, "Lens", cf, 0, 0, zTop - h - D.CLUB_LINE / 2, l - 2 * c, w - 2 * c, D.CLUB_LINE, F.ClubLens,
		DECOR)
	Kit.light(lens, "ClubStrobe")
	return m
end

-- A colour wash par can `name` (item 17) hung like a moving head (mount as Club.movingHead's), shining straight
-- down: a can PAR_R round and PAR_L long under the mount, a bezel round its foot and the Lens (ClubUv) with its
-- ClubPar SpotLight. Build.ClubRig colours and breathes it. Returns the model.
function Club.washPar(name, x, y, zUnder, yaw, mount)
	local m = model(name)
	local cf = frame(x, y, zUnder, yaw)
	local zTop = mount(m, cf)
	local l, r, lt = D.PAR_L, D.PAR_R, D.HEAD_LENS_T
	post(m, "Can", cf, 0, 0, zTop - l / 2, l, r, F.ClubFixture)
	local zFoot = zTop - l
	post(m, "Bezel", cf, 0, 0, zFoot - lt / 2, lt, r + D.HEAD_BEZEL, F.ClubFixture)
	local lens = post(m, "Lens", cf, 0, 0, zFoot - lt - lt / 2, lt, r, F.ClubUv, DECOR)
	Kit.light(lens, "ClubPar")
	return m
end

-- ---------------------------------------------------------------- the halo
-- A ring clamp round a halo band (HALO_W wide, HALO_D deep) in frame cf at the band's underside, its a along
-- the band: a bottom and a top plate and a side plate on each side, CLAMP_W along the band and CLAMP_T thick.
-- With zCable (cf's local z of the ceiling), a gripper on the top plate and a fine steel cable from it up to a
-- ceiling cup.
local function ringClamp(m, cf, zCable)
	local w, dd, ct, cw = D.HALO_W, D.HALO_D, D.CLAMP_T, D.CLAMP_W
	for _, z in { -ct / 2, dd + ct / 2 } do
		block(m, "RingClamp", cf, 0, 0, z, cw, w + 2 * ct, ct, F.ClubHalo)
	end
	for _, s in { -1, 1 } do
		block(m, "RingClamp", cf, 0, s * (w / 2 + ct / 2), dd / 2, cw, ct, dd, F.ClubHalo)
	end
	if zCable then
		local zg, gl = dd + ct, D.HANG_BOLT_L
		post(m, "CableGrip", cf, 0, 0, zg + gl / 2, gl, D.HANG_BOLT_R, F.ClubHalo)
		local zCup = zCable - D.HALO_CUP_H
		tube(m, "Cable", pt(cf, 0, 0, zg + gl), pt(cf, 0, 0, zCup), D.RIG_CABLE_R, F.ClubCable, DECOR)
		post(m, "CeilingCup", cf, 0, 0, zCup + D.HALO_CUP_H / 2, D.HALO_CUP_H, D.HALO_CUP_R, F.ClubCable)
	end
end

-- A fixture's mount on a halo ring (for Club.movingHead and Club.strobe): the ring clamp (with its cable when
-- zCable is given) and a bolt down from its bottom plate; the fixture's top is the bolt's foot
-- (Kit.Detail.HEAD_HANG stacks the same pieces), and a safety cable ties on the band's underside.
local function ringMount(zCable)
	return function(m, cf)
		ringClamp(m, cf, zCable)
		local c, bolt = D.CLAMP_T, D.HANG_BOLT_L
		post(m, "HangBolt", cf, 0, 0, -c - bolt / 2, bolt, D.HANG_BOLT_R, F.ClubHalo)
		return -c - bolt, function(a)
			return pt(cf, a, 0, 0)
		end
	end
end

-- The point of oval o {cx, cy, rx, ry} at parametric angle th (radians), and its tangent's plan yaw (degrees),
-- running counter-clockwise.
local function oval(o, th)
	return o[1] + o[3] * math.cos(th), o[2] + o[4] * math.sin(th), toward(0, 0, -o[3] * math.sin(th), o[4] * math.cos(th))
end
Club.oval = oval

-- The cuts round oval o, from parametric angle 0, counter-clockwise: a list of {th (radians), collar}. The
-- oval is cut into segments of equal length, the fewest that keep each within HALO_SEG, and each segment
-- into equal pieces, as few as keep every piece's chord within HALO_SAG of the curve where the segment
-- bends tightest (a chord c strays c^2 / (8 R) at radius of curvature R); collar marks a segment's first
-- cut. The arc length is sampled HALO_ARC_STEPS times for each shortest piece the longest radius's circle
-- would need, and each cut found between its two samples.
local function ovalCuts(o)
	local rx, ry = o[3], o[4]
	-- the longest chord within HALO_SAG of the curve at parametric angle th
	local function chordAt(th)
		local q = (rx * math.sin(th)) ^ 2 + (ry * math.cos(th)) ^ 2
		return 2 * math.sqrt(2 * D.HALO_SAG * q * math.sqrt(q) / (rx * ry))
	end
	local shortest = math.min(chordAt(0), chordAt(TURN / 4))
	local m = D.HALO_ARC_STEPS * math.ceil(TURN * math.max(rx, ry) / shortest)
	local arc, ths, px, py = { 0 }, { 0 }, oval(o, 0)
	for i = 1, m do
		ths[i + 1] = TURN * i / m
		local x, y = oval(o, ths[i + 1])
		arc[i + 1] = arc[i] + math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
		px, py = x, y
	end
	local total = arc[m + 1]
	-- the parametric angle at arc length s: found by halving between the samples
	local function thAt(s)
		local lo, hi = 1, m
		while lo < hi do
			local mid = (lo + hi + 1) // 2
			if arc[mid] <= s then
				lo = mid
			else
				hi = mid - 1
			end
		end
		return ths[lo] + (ths[lo + 1] - ths[lo]) * (s - arc[lo]) / (arc[lo + 1] - arc[lo])
	end
	local n = math.ceil(total / D.HALO_SEG)
	local cuts = {}
	for j = 0, n - 1 do
		local s0, s1 = total * j / n, total * (j + 1) / n
		local lim = math.min(chordAt(thAt(s0)), chordAt(thAt(s1)))
		for k = 1, m do
			if arc[k] > s0 and arc[k] < s1 then
				lim = math.min(lim, chordAt(ths[k]))
			end
		end
		local pieces = math.ceil((s1 - s0) / lim)
		for k = 0, pieces - 1 do
			table.insert(cuts, { th = thAt(s0 + (s1 - s0) * k / pieces), collar = k == 0 })
		end
	end
	return cuts
end

-- The straight pieces round oval o, one between each two neighbouring cuts (ovalCuts): a list of {p (its first
-- joint, plan {x, y}), L (its chord's length), yaw (the chord's plan yaw), ta and tb (the tangents of half the
-- turn at its first and last joint), collar (its first cut's)}. A piece w wide centred on its chord and mitred
-- so its outer edge meets the next spans -w / 2 * ta to L + w / 2 * tb along the chord; its inner edge, w / 2 * ta
-- to L - w / 2 * tb.
local function ovalPieces(o)
	local cuts = ovalCuts(o)
	local pts = {}
	for j, c in cuts do
		pts[j] = { oval(o, c.th) }
	end
	local n = #pts
	local yaws = {}
	for j = 1, n do
		local p, q = pts[j], pts[j % n + 1]
		yaws[j] = toward(p[1], p[2], q[1], q[2])
	end
	-- the tangent of half the (leftward) turn at joint j, from chord j - 1 to chord j
	local function half(j)
		local turn = math.rad(yaws[j] - yaws[(j - 2) % n + 1])
		return math.tan(((turn + TURN / 2) % TURN - TURN / 2) / 2)
	end
	local pieces = {}
	for j = 1, n do
		local p, q = pts[j], pts[j % n + 1]
		pieces[j] = { p = p, L = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2), yaw = yaws[j], ta = half(j),
			tb = half(j % n + 1), collar = cuts[j].collar }
	end
	return pieces
end

-- A model built here, parented into `parent` and yielded on, as Kit.chunk's flush does.
local function flushInto(m, parent)
	m.Parent = parent
	task.wait()
	return m
end

-- The halo (item 13): nested rings over the dance pit, their undersides at zUnder, hung from the ceiling
-- zCeil. Each ring is {oval = {cx, cy, rx, ry}, heads, strobes, cables, pars (optional)}, the lists of parametric
-- angles (degrees) round its oval. In Model "Halo" in rig, per ring a chunk Ring_i: the dark bronze band in
-- short straight pieces (ovalPieces), each mitred so its outer edge meets the next; a joint collar at every
-- segment's first joint, square to the joint's bisector; along the inner face's lower edge, GLOW_W high, a LedWhite Glow line
-- that Build.ClubRig breathes with the music's swell (a lit part, no light); and a ring clamp with its cable
-- at each cable angle that carries no fixture. The heads (Club.movingHead) go into a chunk Heads in rig and
-- the strobes (Club.strobe) into Strobes, each on a ring clamp at its angle, its run along the ring's tangent;
-- a fixture at a cable angle carries that cable on its clamp. Heads and strobes are numbered on through the
-- rings in order; a ring's floods (optional: moving heads like the rest, filling the pit, brief 18 item 38) are
-- numbered on after every ring's heads. Returns the Halo model.
function Club.halo(rig, rings, zUnder, zCeil)
	local halo, flushHalo = Kit.chunk("Halo")
	flushHalo(rig)
	local heads, flushHeads = Kit.chunk("Heads")
	flushHeads(rig)
	local strobes, flushStrobes = Kit.chunk("Strobes")
	flushStrobes(rig)
	local pars, flushPars = Kit.chunk("Pars")
	flushPars(rig)
	local w, dd, ct, g = D.HALO_W, D.HALO_D, D.CLAMP_T, D.CLUB_LINE
	local zCable = zCeil - zUnder
	local nHead, nStrobe, nPar = 0, 0, 0
	local floods = {}
	for i, ring in rings do
		local o = ring.oval
		local m, flush = Kit.chunk("Ring_" .. i)
		local pieces = ovalPieces(o)
		for k, pc in pieces do
			local p, L, ta, tb = pc.p, pc.L, pc.ta, pc.tb
			local cf = frame(p[1], p[2], zUnder, pc.yaw)
			-- the band spans its outer edge's mitred length; the glow, on the inner face, the inner edge's. Every
			-- second band stands COPLANAR_SET inside its neighbours' top and bottom, where their mitred ends overlap (the
			-- last of an odd ring twice that, as it meets the first)
			local a0, a1 = -w / 2 * ta, L + w / 2 * tb
			local set = k % 2 == 0 and 1 or (k == #pieces and k > 1 and 2 or 0)
			local bd = dd - 2 * set * D.COPLANAR_SET
			block(m, "Band", cf, (a0 + a1) / 2, 0, dd / 2, a1 - a0, w, bd, F.ClubHalo)
			local g0, g1 = w / 2 * ta, L - w / 2 * tb
			block(m, "Glow", cf, (g0 + g1) / 2, w / 2 + g / 2, D.GLOW_W / 2, g1 - g0, g, D.GLOW_W, F.ClubLine, DECOR)
			if pc.collar then
				block(m, "Collar", frame(p[1], p[2], zUnder, pc.yaw - math.deg(math.atan(ta))), 0, 0, dd / 2,
					D.HALO_COLLAR, w + ct, dd + ct, F.ClubHalo)
			end
		end
		local cabled = {}
		for _, deg in ring.cables do
			cabled[deg] = true
		end
		local function fixture(deg)
			local x, y, yaw = oval(o, math.rad(deg))
			local mount = ringMount(cabled[deg] and zCable or nil)
			cabled[deg] = nil
			return x, y, yaw, mount
		end
		for _, deg in ring.heads do
			nHead += 1
			local x, y, yaw, mount = fixture(deg)
			flushInto(Club.movingHead("Head_" .. nHead, x, y, zUnder, yaw, mount), heads)
		end
		for _, deg in ring.strobes do
			nStrobe += 1
			local x, y, yaw, mount = fixture(deg)
			flushInto(Club.strobe("Strobe_" .. nStrobe, x, y, zUnder, yaw, mount), strobes)
		end
		for _, deg in ring.pars or {} do
			nPar += 1
			local x, y, yaw, mount = fixture(deg)
			flushInto(Club.washPar("Par_" .. nPar, x, y, zUnder, yaw, mount), pars)
		end
		-- the floods (brief 18 item 38): moving heads like the rest, numbered after every ring's heads
		for _, deg in ring.floods or {} do
			local x, y, yaw, mount = fixture(deg)
			table.insert(floods, { x = x, y = y, yaw = yaw, mount = mount })
		end
		for _, deg in ring.cables do
			if cabled[deg] then
				local x, y, yaw = oval(o, math.rad(deg))
				ringClamp(m, frame(x, y, zUnder, yaw), zCable)
			end
		end
		flush(halo)
	end
	for _, q in floods do
		nHead += 1
		flushInto(Club.movingHead("Head_" .. nHead, q.x, q.y, zUnder, q.yaw, q.mount), heads)
	end
	return halo
end

-- The corona (item 14): a thin LED oval flush under the ceiling zCeil round the halo, on oval o {cx, cy, rx, ry},
-- with a light at each parametric angle (degrees) in `lights`. In Model "Corona" in rig (a chunk): the oval in
-- LedWhite Glow pieces GLOW_W wide and DIFFUSER_T thick, its top on the ceiling, cut as the halo's bands are
-- (ovalPieces, each within HALO_SAG of the curve) and mitred so each outer edge meets the next; and at each light
-- angle a hidden Carrier (a GLOW_W square, DIFFUSER_T thick, just under the oval, along its tangent; not
-- queryable, so no ray (a laser's) stops on it) with its Kit.Light Corona. Build.ClubRig breathes the pieces and the lights with the halo's glow, at CORONA_GLOW of it;
-- they are built at rest, at CORONA_GLOW of the halo's glow at rest (HALO_REST_GLOW). Returns the model.
function Club.corona(rig, o, lights, zCeil)
	local m, flush = Kit.chunk("Corona")
	local w, t = D.GLOW_W, D.DIFFUSER_T
	local glow = D.CORONA_GLOW * HALO_REST_GLOW
	local lit = { decor = true, CastShadow = false, Transparency = D.LED_DIM * (1 - glow) }
	for _, pc in ovalPieces(o) do
		local a0, a1 = -w / 2 * pc.ta, pc.L + w / 2 * pc.tb
		block(m, "Glow", frame(pc.p[1], pc.p[2], zCeil, pc.yaw), (a0 + a1) / 2, 0, -t / 2, a1 - a0, w, t, F.ClubLine,
			lit)
	end
	for _, deg in lights do
		local x, y, yaw = oval(o, math.rad(deg))
		local carrier = block(m, "Carrier", frame(x, y, zCeil, yaw), 0, 0, -t - t / 2, w, w, t, F.ClubLine,
			{ decor = true, CastShadow = false, Transparency = 1 })
		carrier.CanQuery = false
		Kit.light(carrier, "Corona").Brightness = Kit.Light.Corona.Brightness * glow
	end
	flush(rig)
	return m
end

-- ---------------------------------------------------------------- speakers
-- A speaker cabinet in CFrame cf (its centre; its front toward cf's local a): a body `dep` deep, `w` wide,
-- `h` high; a baffle panel on its front SEAM_W in from the body's edges, GRILLE_T proud; and on the
-- baffle, with opts.horn, a horn mouth (HORN_W by HORN_H, its throat proud of it) in the upper half, and
-- below it (or over the whole baffle without a horn) either a grille panel (opts.grille) or opts.cones
-- woofer cones side by side (a surround and a dust cap each), as large as fit.
local function cabinet(m, cf, w, h, dep, opts)
	local g, s = D.GRILLE_T, D.SEAM_W
	block(m, "Cabinet", cf, 0, 0, 0, dep, w, h, F.ClubFixture)
	local front = dep / 2 + g
	block(m, "Baffle", cf, dep / 2 + g / 2, 0, 0, g, w - 2 * s, h - 2 * s, F.ClubCone)
	local zLow, hLow = 0, h
	if opts.horn then
		block(m, "Horn", cf, front + g / 2, 0, h / 2 / 2, g, D.HORN_W, D.HORN_H, F.ClubMetal, DECOR)
		block(m, "HornThroat", cf, front + g, 0, h / 2 / 2, g, D.HORN_W / 2, D.HORN_H / 2, F.ClubFixture, DECOR)
		zLow, hLow = -h / 2 / 2, h / 2
	end
	if opts.grille then
		block(m, "Grille", cf, front + g / 2, 0, zLow, g, w - 2 * 2 * s, hLow - 2 * 2 * s, F.ClubMetal, DECOR)
	elseif opts.cones then
		local n = opts.cones
		local r = math.min((w - 2 * s) / n, hLow - 2 * s) / 2 - s
		local ct = D.CONE_T
		for _, b in Props.spread(-w / 2, w / 2, n) do
			rod(m, "Cone", at(cf, front + ct / 2, b, zLow), ct, r, F.ClubCone, DECOR)
			rod(m, "DustCap", at(cf, front + ct + ct / 2, b, zLow), ct, r / 2, F.ClubMetal, DECOR)
		end
	end
	return m
end

-- The half-diagonal of a cabinet's side profile: how far it reaches from its centre at any pitch.
local function reach(h, dep)
	return math.sqrt((h / 2) ^ 2 + (dep / 2) ^ 2)
end

-- A yoke holding a cabinet (w wide) on the tilt axis at frame cf: a bar across `gap` beyond the axis (above
-- it when hung, behind it toward the wall when `wall`), an arm on each side from the bar to the axis, and
-- a hub on each arm's outer face.
local function yoke(m, cf, w, gap, wall)
	local t = D.HEAD_YOKE_T
	local bw = w + 2 * t
	if wall then
		block(m, "YokeBar", cf, -gap - t / 2, 0, 0, t, bw, t, F.ClubFixture)
	else
		block(m, "YokeBar", cf, 0, 0, gap + t / 2, t, bw, t, F.ClubFixture)
	end
	for _, s in { -1, 1 } do
		local b = s * (w / 2 + t / 2)
		if wall then
			block(m, "YokeArm", cf, -gap / 2, b, 0, gap, t, t, F.ClubFixture)
		else
			block(m, "YokeArm", cf, 0, b, gap / 2, t, t, gap, F.ClubFixture)
		end
		rod(m, "YokeHub", at(cf, 0, s * (w / 2 + t + D.HEAD_HUB_T / 2), 0) * ALONG, D.HEAD_HUB_T, D.HEAD_HUB_R, F.ClubMetal)
	end
end

-- A ceiling-hung speaker `name` at plan (x, y) under the ceiling zCeil, aimed at plan point aim {x, y, z}:
-- a ceiling plate, a rod SPK_DROP down to a yoke, and a SPK_W x SPK_H x SPK_D cabinet (horn and grille)
-- on the yoke's tilt axis, pitched down at the aim. Returns the model.
function Club.ceilingSpeaker(name, x, y, zCeil, aim)
	local m = model(name)
	local cf = frame(x, y, 0, toward(x, y, aim[1], aim[2]))
	local cp, t = D.CEILING_PLATE_T, D.HEAD_YOKE_T
	block(m, "CeilingPlate", cf, 0, 0, zCeil - cp / 2, D.CEILING_PLATE, D.CEILING_PLATE, cp, F.ClubRigging)
	local zY = zCeil - cp - D.SPK_DROP
	post(m, "Rod", cf, 0, 0, zCeil - cp - D.SPK_DROP / 2, D.SPK_DROP, D.HANG_BOLT_R, F.ClubMetal)
	local gap = reach(D.SPK_H, D.SPK_D)
	local zc = zY - t - gap
	local axis = at(cf, 0, 0, zc)
	yoke(m, axis, D.SPK_W, gap, false)
	local hd = math.sqrt((aim[1] - x) ^ 2 + (aim[2] - y) ^ 2)
	local pitch = math.atan2(zc - aim[3], hd)
	cabinet(m, axis * CFrame.Angles(0, 0, -pitch), D.SPK_W, D.SPK_H, D.SPK_D, { horn = true, grille = true })
	return m
end

-- A wall speaker `name` on the wall face at plan (x, y), aimed at plan point aim {x, y, z} (out from the
-- wall), its lowest point at zBottom: a wall plate, a bracket arm SPK_ARM out, a yoke and the cabinet
-- (horn and grille) on its tilt axis, pitched down at the aim. Returns the model.
function Club.wallSpeaker(name, x, y, zBottom, aim)
	local m = model(name)
	local gap = reach(D.SPK_H, D.SPK_D)
	local zc = zBottom + gap
	local cf = frame(x, y, zc, toward(x, y, aim[1], aim[2]))
	local t, arm = D.HEAD_YOKE_T, D.SPK_ARM
	block(m, "WallPlate", cf, t / 2, 0, 0, t, D.CEILING_PLATE, D.CEILING_PLATE, F.ClubRigging)
	block(m, "BracketArm", cf, t + arm / 2, 0, 0, arm, t, t, F.ClubMetal)
	local ac = t + arm + t + gap
	local axis = at(cf, ac, 0, 0)
	yoke(m, axis, D.SPK_W, gap, true)
	local hd = math.sqrt((aim[1] - x) ^ 2 + (aim[2] - y) ^ 2) - ac
	cabinet(m, axis * CFrame.Angles(0, 0, -math.atan2(zc - aim[3], hd)), D.SPK_W, D.SPK_H, D.SPK_D,
		{ horn = true, grille = true })
	return m
end

-- A booth monitor wedge `name` on the floor z at plan (x, y), its front toward plan yaw `yaw`, leaning back
-- MONITOR_TILT on its back edge, a foot under its front edge; horn and grille. Returns the model.
function Club.monitor(name, x, y, z, yaw)
	local m = model(name)
	local w, h, dep = D.MONITOR_W, D.MONITOR_H, D.MONITOR_D
	local tilt = math.rad(D.MONITOR_TILT)
	local zc = dep / 2 * math.sin(tilt) + h / 2 * math.cos(tilt)
	local cf = frame(x, y, z, yaw)
	cabinet(m, at(cf, 0, 0, zc) * CFrame.Angles(0, 0, tilt), w, h, dep, { horn = true, grille = true })
	-- the front edge's bottom corner, where the foot stands
	local fa = dep / 2 * math.cos(tilt) + h / 2 * math.sin(tilt)
	local fz = zc + dep / 2 * math.sin(tilt) - h / 2 * math.cos(tilt)
	block(m, "Foot", cf, fa - D.HANDLE_D / 2, 0, fz / 2, D.HANDLE_D, w, fz, F.ClubMetal)
	return m
end

-- A flown line array `name` at plan (x, y), its bumper's top at zTop, its front toward plan (ax, ay): a pair
-- of fine steel cables from ceiling plates under the ceiling zCeil down to the bumper, then ARRAY_CABS
-- cabinets ARRAY_CAB_W x ARRAY_CAB_H x ARRAY_CAB_D in a J curve, each hinged on the back edge of the one
-- above (the top one down ARRAY_TILT, each next ARRAY_SPLAY more): a body, a grille over its front with a
-- waveguide slot down its middle, and a rigging plate on each side. Returns the model.
function Club.lineArray(name, x, y, zTop, zCeil, ax, ay)
	local m = model(name)
	local cf = frame(x, y, zTop, toward(x, y, ax, ay))
	local w, dep, ch = D.ARRAY_CAB_W, D.ARRAY_CAB_D, D.ARRAY_CAB_H
	local g, s = D.GRILLE_T, D.SEAM_W
	local cp, zc = D.CEILING_PLATE_T, zCeil - zTop
	for _, u in { -1, 1 } do
		local b = u * w / 2 / 2
		tube(m, "Cable", pt(cf, 0, b, 0), pt(cf, 0, b, zc - cp), D.RIG_CABLE_R, F.ClubCable, DECOR)
		block(m, "CeilingPlate", cf, 0, b, zc - cp / 2, D.CEILING_PLATE, D.CEILING_PLATE, cp, F.ClubRigging)
	end
	local bt = D.ARRAY_BUMPER_T
	block(m, "Bumper", cf, 0, 0, -bt / 2, dep, w, bt, F.ClubMetal)
	local hinge = at(cf, -dep / 2, 0, -bt) * CFrame.Angles(0, 0, -math.rad(D.ARRAY_TILT))
	for i = 1, D.ARRAY_CABS do
		if i > 1 then
			hinge *= CFrame.Angles(0, 0, -math.rad(D.ARRAY_SPLAY))
		end
		block(m, "Cabinet", hinge, dep / 2, 0, -ch / 2, dep, w, ch, F.ClubFixture)
		block(m, "Grille", hinge, dep + g / 2, 0, -ch / 2, g, w - 2 * s, ch - 2 * s, F.ClubMetal, DECOR)
		block(m, "Waveguide", hinge, dep + g + g / 2, 0, -ch / 2, g, D.HORN_W / 2, ch - 2 * s, F.ClubFixture, DECOR)
		for _, u in { -1, 1 } do
			block(m, "RiggingPlate", hinge, dep / 2, u * (w / 2 + D.ARRAY_PLATE_T / 2), -ch / 2, dep, D.ARRAY_PLATE_T, ch,
				F.ClubMetal)
		end
		hinge *= CFrame.new(0, -ch, 0)
	end
	return m
end

-- A DJ speaker stack `name` filling plan rect r from z0 to z1, its fronts on side `front`: STACK_SUBS sub
-- cabinets (STACK_CONES woofer cones each) under STACK_TOPS full-range cabinets (horn and grille), each
-- the stack's height over their number. Returns the model.
function Club.speakerStack(name, r, z0, z1, front)
	local m = model(name)
	local alongX = front == "N" or front == "S"
	local w = alongX and r[3] - r[1] or r[4] - r[2]
	local dep = alongX and r[4] - r[2] or r[3] - r[1]
	local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local n = D.STACK_SUBS + D.STACK_TOPS
	local h = (z1 - z0) / n
	for i = 1, n do
		local cf = frame(cx, cy, z0 + (i - 1) * h + h / 2, SIDE_YAW[front])
		local sub = i <= D.STACK_SUBS
		cabinet(m, cf, w, h, dep, sub and { cones = D.STACK_CONES } or { horn = true, grille = true })
	end
	return m
end

-- ---------------------------------------------------------------- DJ gear
-- The DJ gear's layout in its frame (a along the row, b toward the room, z up from the console top), shared by
-- Club.djGear (its parts) and Club.djGearPoints (the hands' targets), so the two cannot drift apart. The players
-- stand at a = side * cdjA: side -1 is player A, +1 player B (at the club's yaw 90, A is the south one).
local PLAYER_SIDE = { A = -1, B = 1 }
local function gearLayout()
	local dd, ei, ft = D.DECK_D, D.EQUIP_INSET, D.FADER_T
	local L = { dd = dd, ei = ei, ft = ft, h = D.CDJ_H }
	-- the mixer's body top (Props.mixer's body, MIXER_H high; its brass strip FADER_T on it)
	L.mixerTop = D.MIXER_H
	L.channels = Props.spread(-D.MIXER_W / 2, D.MIXER_W / 2, D.MIXER_CHANNELS)
	L.faderB = -dd / 2 + ei + D.CHANNEL_FADER / 2
	-- the knob rows from the DJ outward (Kit.ClubLife.Gear.KnobRows names them)
	L.knobB = Props.spread(0, dd / 2 - ei, D.MIXER_KNOBS)
	-- the headphone cue buttons, as on a real mixer between the knob rows and the channel faders: midway between
	-- the fader slots' far ends and the nearest knob row's near edge
	L.cueB = ((L.faderB + D.CHANNEL_FADER / 2) + (L.knobB[1] - D.KNOB_R)) / 2
	L.cdjA = D.MIXER_W / 2 + D.DECK_GAP + D.CDJ_W / 2
	L.jogB = -dd / 2 + ei + D.JOG_R
	-- each player's two buttons on its inner end: PLAY nearest the DJ, CUE beyond it
	L.playB = -dd / 2 + ei
	L.cueBtnB = L.playB + 2 * D.BUTTON_R + D.SEAM_W
	L.buttonInset = D.CDJ_W / 2 - ei / 2
	L.outer = L.cdjA + D.CDJ_W / 2 + D.LAPTOP_GAP
	L.laptopA = L.outer + D.LAPTOP_W / 2
	L.laptopTop = D.LAPTOP_STAND_H + 2 * D.LAPTOP_T
	L.phonesA, L.phonesB = -(L.outer + D.PHONES_R), -dd / 2 / 2
	return L
end

-- Where Build puts the club DJ's gear: on the club console's top (the DJ plinth's top, Plan.Z_LOWER + DJ_PLINTH, and
-- COUNTER_Z up: Build's clubConsole), centred along the console (Plan.DJ_CLUB), its row along it (north) and its far
-- side toward the room (west). Its near side stands EQUIP_INSET in from the console's DJ edge (east), as an appliance
-- does on a work top, so the DJs reach the mixer's knob rows (brief 18 item 52). Returns x, y, z, yaw for
-- Club.djGear, Club.djGearPoints and Club.djGearBoxes.
function Club.djGearSite()
	local c = Plan.DJ_CLUB
	return c[3] - D.EQUIP_INSET - D.DECK_D / 2, (c[2] + c[4]) / 2, Plan.Z_LOWER + Plan.DJ_PLINTH + Plan.COUNTER_Z,
		SIDE_YAW.N
end

-- The named points the DJ's hands touch on the gear Club.djGear builds at (x, y, z, yaw), each the top face's
-- centre of its control, in world studs as { x, y, z }: JogA_Center and JogB_Center (the hub's top), JogA_Edge and
-- JogB_Edge (the platter's top toward the DJ, midway between the hub and the rim: the nudge), PlayA, CueA, PlayB,
-- CueB, PitchA and PitchB; Fader1 to Fader4 (the slots' centres, channel 1 at the row's start: the south one at yaw
-- 90); Knob<ch>_<Row> for each Kit.ClubLife.Gear.KnobRows row (from the DJ outward); MixCue1 to MixCue4 (the
-- headphone cue buttons); Laptop_Pad and Laptop_Key (the centres of the base's DJ-facing and far halves); Phones
-- (the headphones' band, where its two halves meet). Pure.
function Club.djGearPoints(x, y, z, yaw)
	local L = gearLayout()
	local r = math.rad(yaw or 0)
	local c, s = math.cos(r), math.sin(r)
	local out = {}
	local function put(name, a, b, h)
		local v = Kit.world(x + a * c - b * s, y + a * s + b * c, z + h)
		out[name] = { x = v.X, y = v.Y, z = v.Z }
	end
	local ft, h = L.ft, L.h
	for p, side in PLAYER_SIDE do
		local a = side * L.cdjA
		put("Jog" .. p .. "_Center", a, L.jogB, h + 2 * D.JOG_T)
		put("Jog" .. p .. "_Edge", a, L.jogB - (D.JOG_R + D.JOG_R / 2) / 2, h + D.JOG_T)
		local ba = a - side * L.buttonInset
		put("Play" .. p, ba, L.playB, h + ft)
		put("Cue" .. p, ba, L.cueBtnB, h + ft)
		put("Pitch" .. p, a + side * L.buttonInset, L.jogB, h + ft)
	end
	local rows = Kit.ClubLife.Gear.KnobRows
	assert(#rows == #L.knobB, "Club.djGearPoints: Kit.ClubLife.Gear.KnobRows does not name every knob row")
	for i, a in L.channels do
		put("Fader" .. i, a, L.faderB, L.mixerTop + ft)
		put("MixCue" .. i, a, L.cueB, L.mixerTop + ft)
		for k, b in L.knobB do
			put("Knob" .. i .. "_" .. rows[k], a, b, L.mixerTop + D.KNOB_H)
		end
	end
	put("Laptop_Pad", L.laptopA, -D.LAPTOP_D / 4, L.laptopTop)
	put("Laptop_Key", L.laptopA, D.LAPTOP_D / 4, L.laptopTop)
	put("Phones", L.phonesA, L.phonesB + D.PHONES_R, D.PHONES_CUP_T + D.HANDLE_H / 2)
	return out
end

-- The gear's solid boxes a hand keeps out of, as Club.djGear builds them at (x, y, z, yaw): each { centre = { x,
-- y, z } in world studs, size = { a, b, z } along the gear's row, toward the room and up, yaw }: Mixer, PlayerA,
-- PlayerB and Laptop (its stand and base as one box). Pure.
function Club.djGearBoxes(x, y, z, yaw)
	local L = gearLayout()
	local r = math.rad(yaw or 0)
	local c, s = math.cos(r), math.sin(r)
	local out = {}
	local function put(name, a, b, la, lb, lz)
		local v = Kit.world(x + a * c - b * s, y + a * s + b * c, z + lz / 2)
		out[name] = { centre = { x = v.X, y = v.Y, z = v.Z }, size = { la, lb, lz }, yaw = yaw or 0 }
	end
	put("Mixer", 0, 0, D.MIXER_W, L.dd, L.mixerTop)
	for p, side in PLAYER_SIDE do
		put("Player" .. p, side * L.cdjA, 0, D.CDJ_W, L.dd, L.h)
	end
	put("Laptop", L.laptopA, 0, D.LAPTOP_W, D.LAPTOP_D, L.laptopTop)
	return out
end

-- The club DJ's gear standing on z, centred on plan (x, y), its row along plan yaw `yaw` and its far side
-- (b > 0) toward the room, the DJ on the near side: a four-channel mixer (Props.mixer, with channel
-- faders, headphone cue buttons, knob rows and a level meter); a player either side (body, jog wheel and hub,
-- screen, play and cue buttons, pitch fader); beyond them a laptop open on its stand on one side and headphones on
-- the other; cables from the players and the laptop to the mixer's back. Every position comes from gearLayout, as
-- Club.djGearPoints' do. Decor. Returns m.
function Club.djGear(m, x, y, z, yaw)
	local cf = frame(x, y, z, yaw)
	local L = gearLayout()
	local dd, ei, ft = L.dd, L.ei, L.ft
	local top = Props.mixer(m, x, y, z, yaw) - z
	assert(math.abs(top - (L.mixerTop + ft)) < 1e-9, "Club.djGear: Props.mixer's top is not the layout's")
	local mixerTop = L.mixerTop
	for _, a in L.channels do
		block(m, "ChannelFader", cf, a, L.faderB, mixerTop + ft / 2, D.FADER_W, D.CHANNEL_FADER, ft, F.ClubMetal, DECOR)
		for _, b in L.knobB do
			post(m, "Knob", cf, a, b, mixerTop + D.KNOB_H / 2, D.KNOB_H, D.KNOB_R, F.ClubCable, DECOR)
		end
		post(m, "MixCue", cf, a, L.cueB, mixerTop + ft / 2, ft, D.BUTTON_R, F.ClubLens, DECOR)
	end
	block(m, "LevelMeter", cf, 0, dd / 2 - ei / 2, mixerTop + ft / 2, D.MIXER_W - 2 * ei, D.CLUB_LINE, ft, F.ClubLens, DECOR)
	local h = L.h
	local cdjA = L.cdjA
	local jogB = L.jogB
	for _, s in { -1, 1 } do
		local a = s * cdjA
		block(m, "Player", cf, a, 0, h / 2, D.CDJ_W, dd, h, F.ClubFixture, DECOR)
		post(m, "Jog", cf, a, jogB, h + D.JOG_T / 2, D.JOG_T, D.JOG_R, F.ClubCable, DECOR)
		post(m, "JogHub", cf, a, jogB, h + D.JOG_T + D.JOG_T / 2, D.JOG_T, D.JOG_R / 2, F.ClubFixture, DECOR)
		block(m, "Screen", cf, a, dd / 2 - ei - D.CDJ_SCREEN_D / 2, h + ft / 2, D.CDJ_SCREEN_W, D.CDJ_SCREEN_D, ft, F.ClubLens,
			DECOR)
		local ba = a - s * L.buttonInset
		for _, b in { L.playB, L.cueBtnB } do
			post(m, "Button", cf, ba, b, h + ft / 2, ft, D.BUTTON_R, F.ClubLens, DECOR)
		end
		block(m, "PitchFader", cf, a + s * L.buttonInset, jogB, h + ft / 2, D.FADER_W, 2 * D.JOG_R, ft, F.ClubMetal,
			DECOR)
		local cb = dd / 2 + D.CABLE_R
		tube(m, "Cable", pt(cf, a, cb, D.CABLE_R), pt(cf, s * D.MIXER_W / 2 / 2, cb, D.CABLE_R), D.CABLE_R, F.ClubCone, DECOR)
	end
	-- laptop stand and laptop, its lid hinged on the far edge and open LAPTOP_OPEN, its screen toward the DJ
	local la, lw, ld, lt, sh = L.laptopA, D.LAPTOP_W, D.LAPTOP_D, D.LAPTOP_T, D.LAPTOP_STAND_H
	for _, s in { -1, 1 } do
		block(m, "StandLeg", cf, la + s * (lw / 2 - D.HANDLE_H / 2), 0, sh / 2, D.HANDLE_H, ld, sh, F.ClubMetal, DECOR)
	end
	block(m, "StandTop", cf, la, 0, sh + lt / 2, lw, ld, lt, F.ClubMetal, DECOR)
	block(m, "Laptop", cf, la, 0, sh + lt + lt / 2, lw, ld, lt, F.ClubCable, DECOR)
	local open = math.rad(D.LAPTOP_OPEN)
	local zHinge = sh + lt + lt
	local lid = at(cf, la, ld / 2 - ld / 2 * math.cos(open), zHinge + ld / 2 * math.sin(open)) * CFrame.Angles(-open, 0, 0)
	block(m, "LaptopLid", lid, 0, 0, 0, lw, ld, lt, F.ClubCable, DECOR)
	block(m, "LaptopScreen", lid, 0, 0, -lt / 2 - D.CLUB_LINE / 2, lw - 2 * D.SEAM_W, ld - 2 * D.SEAM_W, D.CLUB_LINE,
		F.ClubLens, DECOR)
	local cb = dd / 2 + D.CABLE_R
	tube(m, "Cable", pt(cf, la - lw / 2, ld / 2 - D.SEAM_W, sh), pt(cf, la - lw / 2, cb, D.CABLE_R), D.CABLE_R, F.ClubCone,
		DECOR)
	tube(m, "Cable", pt(cf, la - lw / 2, cb, D.CABLE_R), pt(cf, D.MIXER_W / 2 / 2, cb, D.CABLE_R), D.CABLE_R, F.ClubCone,
		DECOR)
	-- headphones lying on the console: two cups and a band over them
	local pa, pr, pb = L.phonesA, D.PHONES_R, L.phonesB
	local ct = D.PHONES_CUP_T
	for _, s in { -1, 1 } do
		post(m, "EarCup", cf, pa + s * pr, pb, ct / 2, ct, D.PHONES_CUP_R, F.ClubFixture, DECOR)
		tube(m, "Band", pt(cf, pa + s * pr, pb, ct), pt(cf, pa, pb + pr, ct), D.HANDLE_H / 2, F.ClubFixture, DECOR)
	end
	-- its cable along the console's near edge, in front of the player, to the mixer
	local nb = -dd / 2 - D.CABLE_R
	tube(m, "Cable", pt(cf, pa - pr, pb, D.CABLE_R), pt(cf, pa, nb, D.CABLE_R), D.CABLE_R, F.ClubCone, DECOR)
	tube(m, "Cable", pt(cf, pa, nb, D.CABLE_R), pt(cf, -D.MIXER_W / 2, nb, D.CABLE_R), D.CABLE_R, F.ClubCone, DECOR)
	return m
end

-- ---------------------------------------------------------------- LED walls, lasers, haze
-- An LED wall on a wall face at c (across plan `axis`) from a0 to a1 and z0 to z1, standing out `out`: a black
-- backing `depth` deep (default LED_BACK_T) with the light `light` (a Kit.Light kind, or none) on its room
-- face; a grid of Panel parts (columns and rows as near `pitch` as fill it evenly, LED_GAP apart,
-- CLUB_LINE thick) with Col and Row attributes, and Cols and Rows on m; a MULLION frame round them, proud of
-- the panels by a line. Returns m.
function Club.ledWall(m, axis, a0, a1, c, out, z0, z1, pitch, light, depth)
	local off = Fitout.offFace
	local mu, bt, g, l = D.MULLION, depth or D.LED_BACK_T, D.LED_GAP, D.CLUB_LINE
	local back = off(m, "LedBacking", axis, a0, a1, c, out, 0, bt, z0, z1, F.ClubFixture)
	if light then
		Kit.light(back, light, Fitout.SIDE_FACE[Fitout.outSide(axis, out)])
	end
	local b0, b1, zb0, zb1 = a0 + mu, a1 - mu, z0 + mu, z1 - mu
	local cols = math.max(1, math.round((b1 - b0) / pitch))
	local rows = math.max(1, math.round((zb1 - zb0) / pitch))
	local cw, rh = (b1 - b0) / cols, (zb1 - zb0) / rows
	for i = 1, cols do
		for j = 1, rows do
			local p = off(m, "Panel", axis, b0 + (i - 1) * cw + g / 2, b0 + i * cw - g / 2, c, out, bt, bt + l,
				zb0 + (j - 1) * rh + g / 2, zb0 + j * rh - g / 2, F.ClubLens, DECOR)
			p:SetAttribute("Col", i)
			p:SetAttribute("Row", j)
		end
	end
	m:SetAttribute("Cols", cols)
	m:SetAttribute("Rows", rows)
	local fd = bt + 2 * l
	off(m, "LedFrame", axis, a0, a1, c, out, bt, fd, z0, zb0, F.ClubFixture)
	off(m, "LedFrame", axis, a0, a1, c, out, bt, fd, zb1, z1, F.ClubFixture)
	off(m, "LedFrame", axis, a0, b0, c, out, bt, fd, zb0, zb1, F.ClubFixture)
	off(m, "LedFrame", axis, b1, a1, c, out, bt, fd, zb0, zb1, F.ClubFixture)
	return m
end

-- Distance from plan (x, y) along plan direction (dx, dy) to the edge of rect r that it leaves through.
local function toEdge(r, x, y, dx, dy)
	local t = math.huge
	if dx > 0 then
		t = math.min(t, (r[3] - x) / dx)
	elseif dx < 0 then
		t = math.min(t, (r[1] - x) / dx)
	end
	if dy > 0 then
		t = math.min(t, (r[4] - y) / dy)
	elseif dy < 0 then
		t = math.min(t, (r[2] - y) / dy)
	end
	return t
end

-- A laser `name` standing on z at plan (x, y), aimed along plan yaw `yaw`: a base plate, a U yoke, the emitter (cooling
-- fins on top) and its lens (ClubBlue as built; Build.ClubRig and RaveRig light it in its beams' colour while they fire
-- and dim it while they are off), raised on a LASER_STAND post should the lens's
-- centre stand below zMin; on the lens's front face an Attachment Origin and per beam an Attachment Target
-- (Index attribute), the fan's beams spread evenly over LASER_FAN and tilted LASER_RISE up (the fan never
-- points down), each ending at rest where it leaves the plan rect `bounds` (the club's walls and glass) or
-- meets the ceiling zCeil, whichever is nearer, with a thin LightColorBlue Beam from Origin to it, built dark
-- (disabled): the fan's rest is its idle state. Build.ClubRig fires the fan on bursts, sweeps, spreads and tilts
-- it (upward only) and ends each beam where a ray along it hits; RaveRig colours the beams white or the accent.
-- Returns the model.
function Club.laser(name, x, y, z, yaw, bounds, zMin, zCeil)
	local m = model(name)
	local l, w, h, t = D.LASER_L, D.LASER_W, D.LASER_H, D.HEAD_YOKE_T
	local zc = t + h / 2
	local lift = math.max(0, zMin - (z + zc))
	if lift > 0 then
		local s = D.LASER_STAND / 2
		Kit.box(m, "Stand", x - s, y - s, z, x + s, y + s, z + lift, F.ClubFixture)
	end
	local cf = frame(x, y, z + lift, yaw)
	block(m, "Base", cf, 0, 0, t / 2, l, w + 2 * t, t, F.ClubFixture)
	for _, s in { -1, 1 } do
		block(m, "YokeArm", cf, 0, s * (w / 2 + t / 2), zc, l / 2, t, h, F.ClubFixture)
		block(m, "Fin", cf, 0, s * w / 2 / 2, t + h + D.HEAD_FIN_H / 2, l, D.HEAD_FIN_T, D.HEAD_FIN_H, F.ClubMetal)
	end
	block(m, "Emitter", cf, 0, 0, zc, l, w, h, F.ClubFixture)
	local lens = block(m, "Lens", cf, l / 2 + D.CLUB_LINE / 2, 0, zc, D.CLUB_LINE, D.LASER_LENS, D.LASER_LENS, F.ClubBlue,
		DECOR)
	-- the beams start on the lens's front face, outside every part (the lens's X points along the aim)
	local face = Vector3.new(D.CLUB_LINE / 2, 0, 0)
	local origin = Instance.new("Attachment")
	origin.Name = "Origin"
	origin.Position = face
	origin.Parent = lens
	local n, fan, rise = D.LASER_BEAMS, math.rad(D.LASER_FAN), math.rad(D.LASER_RISE)
	local up = zCeil - (z + lift + zc)
	for k = 1, n do
		local phi = fan * (k - 1) / (n - 1) - fan / 2
		local th = math.rad(yaw) + phi
		local reach = math.min(toEdge(bounds, x, y, math.cos(th), math.sin(th)) / math.cos(rise), up / math.sin(rise),
			D.LASER_MAX_REACH)
		local target = Instance.new("Attachment")
		target.Name = "Target"
		target:SetAttribute("Index", k)
		target.Position = face
			+ Vector3.new(math.cos(rise) * math.cos(phi), math.sin(rise), -math.cos(rise) * math.sin(phi)) * reach
		target.Parent = lens
		local beam = Instance.new("Beam")
		beam.Attachment0 = origin
		beam.Attachment1 = target
		beam.Color = ColorSequence.new(Kit.LightColorBlue)
		beam.Width0 = D.LASER_WIDTH
		beam.Width1 = D.LASER_WIDTH
		beam.Transparency = NumberSequence.new(D.LASER_T)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Enabled = false
		beam.Parent = lens
	end
	return m
end

-- A haze machine `name` standing on z at plan (x, y), its nozzle toward plan yaw `yaw`: four feet, a body,
-- a carry handle on top, a display on its back and the nozzle; with `haze`, a very faint ParticleEmitter
-- (default texture, HAZE_* values) out of the nozzle. Returns the model.
function Club.hazeMachine(name, x, y, z, yaw, haze)
	local m = model(name)
	local cf = frame(x, y, z, yaw)
	local l, w, h, f = D.HAZE_L, D.HAZE_W, D.HAZE_H, D.HAZE_FOOT
	for _, sa in { -1, 1 } do
		for _, sb in { -1, 1 } do
			block(m, "Foot", cf, sa * (l / 2 - f), sb * (w / 2 - f), f / 2, f, f, f, F.ClubMetal)
		end
	end
	local zc = f + h / 2
	block(m, "Body", cf, 0, 0, zc, l, w, h, F.ClubFixture)
	local zt = f + h
	block(m, "Handle", cf, 0, 0, zt + D.HANDLE_D, l / 2, D.HANDLE_H, D.HANDLE_H, F.ClubMetal)
	for _, s in { -1, 1 } do
		-- each post COPLANAR_SET narrower each side across the handle than the handle, clear of its faces
		block(m, "HandlePost", cf, s * l / 2 / 2, 0, zt + D.HANDLE_D / 2, D.HANDLE_H, D.HANDLE_H - 2 * D.COPLANAR_SET,
			D.HANDLE_D, F.ClubMetal)
	end
	block(m, "Display", cf, -l / 2 - D.CLUB_LINE / 2, 0, zc, D.CLUB_LINE, D.HEAD_DISPLAY_W, D.HEAD_DISPLAY_H, F.ClubLens,
		DECOR)
	local nozzle = rod(m, "Nozzle", at(cf, l / 2 + D.HAZE_NOZZLE_L / 2, 0, zc), D.HAZE_NOZZLE_L, D.HAZE_NOZZLE_R,
		F.ClubMetal)
	if haze then
		local e = Instance.new("ParticleEmitter")
		e.Name = "Haze"
		e.EmissionDirection = Enum.NormalId.Right -- out of the nozzle: its axis is its local X
		e.Rate = D.HAZE_RATE
		e.Lifetime = NumberRange.new(D.HAZE_LIFE)
		e.Speed = NumberRange.new(D.HAZE_SPEED)
		e.Size = NumberSequence.new(D.HAZE_SIZE)
		e.Transparency = NumberSequence.new(D.HAZE_T)
		e.Color = ColorSequence.new(Kit.LightColorLed)
		e.LightEmission = 0
		e.Texture = D.HAZE_TEXTURE
		e.Parent = nozzle
	end
	return m
end

-- A haze box (item 17): in m an invisible box HazeWash over plan rect r from z0 to z1 (no collision, touch,
-- query, sound or shadow, so no ray, laser, beam or sound path stops on it), with a ParticleEmitter `name` filling its volume at
-- `rate` puffs a second: broad soft puffs (HAZE_SIZE, HAZE_TEXTURE, living HAZE_LIFE to half of it) that drift and
-- turn slowly and fade in and out over their life (HAZE_WASH_FADE) to transparency t, additive and self-lit
-- (LightEmission 1, LightInfluence 0) in `color` at `brightness`, on when `on`. The colour wash's boxes (name Haze)
-- are built off in LightColorUv: Build.ClubRig turns them on, colours them and breathes them with the set; the
-- white mist's (name Mist) are built on and run by themselves. Returns the box.
function Club.hazeBox(m, name, r, z0, z1, rate, t, color, brightness, on)
	local box = Kit.box(m, "HazeWash", r[1], r[2], z0, r[3], r[4], z1, P.Invisible, { decor = true, CastShadow = false })
	box.CanQuery = false
	box.AudioCanCollide = false
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = rate
	e.Lifetime = NumberRange.new(D.HAZE_LIFE / 2, D.HAZE_LIFE)
	e.Speed = NumberRange.new(0, D.HAZE_WASH_DRIFT)
	-- any direction: the puffs wander, they don't stream
	e.SpreadAngle = Vector2.new(math.deg(TURN / 2), math.deg(TURN / 2))
	e.Size = NumberSequence.new(D.HAZE_SIZE)
	e.Rotation = NumberRange.new(0, math.deg(TURN))
	e.RotSpeed = NumberRange.new(-D.HAZE_WASH_SPIN, D.HAZE_WASH_SPIN)
	local f = D.HAZE_WASH_FADE
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(f, t),
		NumberSequenceKeypoint.new(1 - f, t), NumberSequenceKeypoint.new(1, 1),
	})
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = brightness
	e.Texture = D.HAZE_TEXTURE
	e.Enabled = on
	e.Parent = box
	return box
end

-- ---------------------------------------------------------------- lit lines
local function free(a0, a1, spans)
	table.sort(spans, function(p, q)
		return p[1] < q[1]
	end)
	local out, pos = {}, a0
	for _, s in spans do
		if s[1] > pos then
			table.insert(out, { pos, math.min(s[1], a1) })
		end
		pos = math.max(pos, s[2])
	end
	if pos < a1 then
		table.insert(out, { pos, a1 })
	end
	return out
end

-- The dance pit's lit nosings (no lights): over rect dn with a step `st` wide at zStep and its rim at
-- zRim, a CLUB_LINE ClubLine line along the top of every step riser (round the pit floor's edge) and of
-- the rim riser's face (`rimT` in from the rim) wherever no rail of `rails` ({x0, y0, x1, y1} on the rim)
-- stands. Builds into m.
function Club.pitNosings(m, dn, st, zRim, zStep, rails, rimT)
	local l = D.CLUB_LINE
	local function line(x0, y0, x1, y1, z)
		Kit.box(m, "Nosing", x0, y0, z - l, x1, y1, z, F.ClubLine, DECOR)
	end
	local i = { dn[1] + st, dn[2] + st, dn[3] - st, dn[4] - st }
	line(i[1], i[2], i[3], i[2] + l, zStep)
	line(i[1], i[4] - l, i[3], i[4], zStep)
	line(i[1], i[2] + l, i[1] + l, i[4] - l, zStep)
	line(i[3] - l, i[2] + l, i[3], i[4] - l, zStep)
	local r = { dn[1] + rimT, dn[2] + rimT, dn[3] - rimT, dn[4] - rimT }
	-- each rim side: its fixed coordinate on the rim, whether it runs along x, its face line and the
	-- line's offset into the pit
	for _, s in { { dn[2], true, r[2], l }, { dn[4], true, r[4], -l }, { dn[1], false, r[1], l }, { dn[3], false, r[3], -l } } do
		local spans = {}
		for _, q in rails do
			if s[2] and q[2] == s[1] and q[4] == s[1] then
				table.insert(spans, { math.min(q[1], q[3]), math.max(q[1], q[3]) })
			elseif not s[2] and q[1] == s[1] and q[3] == s[1] then
				table.insert(spans, { math.min(q[2], q[4]), math.max(q[2], q[4]) })
			end
		end
		local c0, c1 = s[3], s[3] + s[4]
		for _, f in free(s[2] and r[1] or r[2], s[2] and r[3] or r[4], spans) do
			if s[2] then
				line(f[1], math.min(c0, c1), f[2], math.max(c0, c1), zRim)
			else
				line(math.min(c0, c1), f[1], math.max(c0, c1), f[2], zRim)
			end
		end
	end
	return m
end

-- The VIP dance inlay into m, filling the hole r ({x0, y0, x1, y1}, Plan.CLUB_VIP_DANCE) cut in the VIP ledge from z0
-- up to its top zTop: a well floor in the ledge's finish up to VIP_DANCE_T under zTop, and on it a grid of
-- Plan.VIP_DANCE_TILES ClubLine tiles (DanceTile), one per Plan.VIP_DANCE_TILE cell, each VIP_DANCE_JOINT / 2 in from
-- its cell's edges so a dark joint shows between them, their tops flush with zTop. The tiles are walked on (collidable),
-- built unlit (LED_DIM, as an unlit LED panel); Build.ClubRig lights them on each client. No lights. Returns m.
function Club.vipDanceFloor(m, r, z0, zTop)
	local t, h, s = D.VIP_DANCE_T, D.VIP_DANCE_JOINT / 2, Plan.VIP_DANCE_TILE
	Kit.box(m, "DanceWell", r[1], r[2], z0, r[3], r[4], zTop - t, F.EclipseFloor)
	for i = 0, Plan.VIP_DANCE_TILES[1] - 1 do
		for j = 0, Plan.VIP_DANCE_TILES[2] - 1 do
			local x, y = r[1] + i * s, r[2] + j * s
			Kit.box(m, "DanceTile", x + h, y + h, zTop - t, x + s - h, y + s - h, zTop, F.ClubLine,
				{ Transparency = D.LED_DIM })
		end
	end
	return m
end

-- A backlit plaque on a wall face at c (across plan `axis`) looking `out`, over a0..a1 centred zp, hh half
-- high: a ClubLine halo PLAQUE_HALO beyond it on the wall, the ClubPlaque plaque PLAQUE_STANDOFF off it on a
-- spacer, `text` in LedWhite textH high on its `face` (built-in font, unlit by the room, so it reads as
-- backlit). Returns the plaque.
local function plaque(m, axis, a0, a1, c, out, zp, hh, text, textH, face)
	local off, l = Fitout.offFace, D.CLUB_LINE
	local h, so = D.PLAQUE_HALO, D.PLAQUE_STANDOFF
	off(m, "PlaqueHalo", axis, a0 - h, a1 + h, c, out, 0, l, zp - hh - h, zp + hh + h, F.ClubLine, DECOR)
	off(m, "PlaqueSpacer", axis, a0 + h, a1 - h, c, out, l, so, zp - hh + h, zp + hh - h, F.ClubPlaque, DECOR)
	local p = off(m, "Plaque", axis, a0, a1, c, out, so, so + D.PLAQUE_T, zp - hh, zp + hh, F.ClubPlaque,
		{ decor = true })
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = D.PLAQUE_PPS
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = text
	label.Font = Kit.Detail.SIGN_FONT
	label.TextSize = textH * D.PLAQUE_PPS
	label.TextColor3 = F.ClubLine[2]
	label.Parent = gui
	gui.Parent = p
	return p
end

-- The flush door's face from outside, on a wall face at c (across plan `axis`) looking `out`, round the
-- opening a0..a1 from zFloor to zHead: CLUB_LINE ClubLine lines up both jambs and across the head; the
-- ClubUv leak line LEAK_H high on the floor along the opening, its ClubDoorLeak light toward `out`; and
-- an "ECLIPSE" plaque (the backlit plaque above) over `span` {a0, a1} centred PLAQUE_Z up, PLAQUE_H high.
-- Builds into m; returns the leak line.
function Club.doorFace(m, axis, c, out, a0, a1, zFloor, zHead, span)
	local off, l = Fitout.offFace, D.CLUB_LINE
	local face = Fitout.SIDE_FACE[Fitout.outSide(axis, out)]
	off(m, "DoorFrame", axis, a0 - l, a0, c, out, 0, l, zFloor, zHead + l, F.ClubLine, DECOR)
	off(m, "DoorFrame", axis, a1, a1 + l, c, out, 0, l, zFloor, zHead + l, F.ClubLine, DECOR)
	off(m, "DoorFrame", axis, a0, a1, c, out, 0, l, zHead, zHead + l, F.ClubLine, DECOR)
	local leak = off(m, "DoorLeak", axis, a0, a1, c, out, 0, l, zFloor, zFloor + D.LEAK_H, F.ClubUv, DECOR)
	Kit.light(leak, "ClubDoorLeak", face)
	plaque(m, axis, span[1], span[2], c, out, zFloor + D.PLAQUE_Z, D.PLAQUE_H / 2, "ECLIPSE", D.PLAQUE_TEXT, face)
	return leak
end

-- Thin LED lines (Neon, no lights) on a facade run's room faces: the run along plan `axis` with its glass
-- centre line at c, from a0 to a1, the room toward `inward` (+1/-1 across); mullions every `pitch` from
-- `origin` (MULLION wide, MULLION_D deep) from z0 to z1, the sill MULLION high. A line CLUB_LINE square,
-- proud of the room face, along the sill's top edge and up each mullion's centre line between the sill
-- and the head: one Kit.run per Order (a mullion and the bay before it, 1, 2, ... along the run, for
-- Build.ClubRig's chase). A bay's line turns up its mullion, running on under the upright to its far
-- edge (Kit.Joint.plan's butt corner); the next bay's line butts against that end; the first starts on
-- a0 and the last runs to a1 (free ends). Returns { { order, points, section, opts } } in plan
-- coordinates (pure: the joint test plans and audits them offline).
function Club.glassLineRuns(axis, c, inward, a0, a1, origin, pitch, z0, z1)
	local l, mu = D.CLUB_LINE, D.MULLION
	local cc = c + inward * (D.MULLION_D + l) / 2 -- the lines' centre plane, l proud of the room face
	local zc, zh = z0 + mu - l / 2, z1 - mu
	local function pt(a, z)
		return axis == "x" and { a, cc, z } or { cc, a, z }
	end
	local section = { across = l, depth = l, normal = axis == "x" and { 0, 1, 0 } or { 1, 0, 0 } }
	local stops = { a0 }
	local a = origin + math.ceil((a0 - origin) / pitch) * pitch
	while a < a1 do
		if a > a0 then
			table.insert(stops, a)
		end
		a += pitch
	end
	table.insert(stops, a1)
	local runs = {}
	for i = 1, #stops - 1 do
		local points = { pt(stops[i], zc), pt(stops[i + 1], zc) }
		if i < #stops - 1 then
			table.insert(points, pt(stops[i + 1], zh))
		end
		local opts = table.clone(DECOR)
		if i > 1 then
			-- against the end of the line before, which runs on under its upright
			opts.start = { abut = l, across = Kit.Joint.UP }
		end
		table.insert(runs, { order = i, points = points, section = section, opts = opts })
	end
	return runs
end

-- Builds Club.glassLineRuns into m: parts named Line (with an Order attribute). Returns m.
function Club.glassLines(m, axis, c, inward, a0, a1, origin, pitch, z0, z1)
	for _, r in Club.glassLineRuns(axis, c, inward, a0, a1, origin, pitch, z0, z1) do
		for _, p in Kit.run(m, "Line", r.points, r.section, F.ClubLine, r.opts) do
			p:SetAttribute("Order", r.order)
		end
	end
	return m
end

-- ---------------------------------------------------------------- joint runs (phase 5j)
-- The lower floor's railed and glazed runs that turn corners, as pure functions of Plan and Kit (the
-- joint test, studio/gates/tests/joints_club_test.luau, plans and audits them offline): the pit rim
-- rails, the VIP rails and their LED strips, and the glass bar's glass. A run spec is
-- { name, points, section, finish, opts } for Kit.run; Build builds each.

-- Plan segments {x0, y0, x1, y1} joined end to end where they share a point, in the order given: a
-- list of point lists {x, y}.
local function chains(segs)
	local used, out = {}, {}
	local function same(p, x, y)
		return p[1] == x and p[2] == y
	end
	-- the other end of an unused segment with an end on p, marked used
	local function follow(p)
		for i, s in segs do
			if not used[i] then
				if same(p, s[1], s[2]) then
					used[i] = true
					return { s[3], s[4] }
				elseif same(p, s[3], s[4]) then
					used[i] = true
					return { s[1], s[2] }
				end
			end
		end
		return nil
	end
	for i, s in segs do
		if not used[i] then
			used[i] = true
			local ch = { { s[1], s[2] }, { s[3], s[4] } }
			local q = follow(ch[#ch])
			while q do
				table.insert(ch, q)
				q = follow(q)
			end
			q = follow(ch[1])
			while q do
				table.insert(ch, 1, q)
				q = follow(q)
			end
			table.insert(out, ch)
		end
	end
	return out
end

-- The dance pit's rim rails: Plan.PIT_RAILS (lines on the rim) joined where they share a corner, each
-- line set SHOE_D / 2 into the pit, so the shoe's outer face stands on the rim. A list of point lists.
function Club.pitRailLines()
	local dn, sd = Plan.DANCE, D.SHOE_D / 2
	local cx, cy = (dn[1] + dn[3]) / 2, (dn[2] + dn[4]) / 2
	local out = {}
	for _, ch in chains(Plan.PIT_RAILS) do
		local pts = {}
		for i, p in ch do
			local x, y = p[1], p[2]
			for _, j in { i - 1, i + 1 } do
				local q = ch[j]
				if q and q[1] == p[1] then
					x = p[1] + (p[1] < cx and sd or -sd)
				elseif q and q[2] == p[2] then
					y = p[2] + (p[2] < cy and sd or -sd)
				end
			end
			pts[i] = { x, y }
		end
		table.insert(out, pts)
	end
	return out
end

-- The VIP ledge's rails: the centre lines of Plan.VIP_RAILS (each rect one rail's footprint, the side
-- rects owning the corner squares), joined where a side rect and a north rect touch: both lines run to
-- the crossing of their centre lines. A list of point lists.
function Club.vipRailLines()
	local rails, lines = Plan.VIP_RAILS, {}
	local upright = {}
	for i, r in rails do
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		upright[i] = r[3] - r[1] < r[4] - r[2]
		lines[i] = upright[i] and { cx, r[2], cx, r[4] } or { r[1], cy, r[3], cy }
	end
	-- the end of line s nearer (x, y) moved onto it
	local function snap(s, x, y)
		if (s[1] - x) ^ 2 + (s[2] - y) ^ 2 <= (s[3] - x) ^ 2 + (s[4] - y) ^ 2 then
			s[1], s[2] = x, y
		else
			s[3], s[4] = x, y
		end
	end
	for i, a in rails do
		for j, b in rails do
			if upright[i] and not upright[j] and a[1] <= b[3] and b[1] <= a[3] and a[2] <= b[4] and b[2] <= a[4] then
				local x, y = lines[i][1], lines[j][2]
				snap(lines[i], x, y)
				snap(lines[j], x, y)
			end
		end
	end
	return chains(lines)
end

-- The VIP rails' LED strips: GLOW_W wide and DIFFUSER_T thick on the glass's top zRail, along a rail's
-- points (Club.vipRailLines), so they turn its corners with it.
function Club.vipStripRun(points, zRail)
	return { name = "RailStrip", points = points,
		section = { across = D.GLOW_W, z0 = zRail, z1 = zRail + D.DIFFUSER_T }, finish = P.LedWhite,
		opts = { decor = true } }
end

-- The glass bar's glass: Plan.BAR_GLASS, its glass BAR_GLASS_T / 2 in from the west, north and east
-- edges, one run from the south wall round the three sides, z0 to z1. The north line runs through both
-- corners to the side glasses' outer faces and the sides stop on its inner face. Facade.glassLine
-- builds each line (the north one carries the door, the parked leaves and the end mullions, which so
-- stand on the side lines' planes), so this returns the run spec and the lines it sizes:
-- { { name, line = { axis, c, a0, a1, lo, hi } } }, west, north and east.
function Club.glassBarLines(z0, z1)
	local bg, bt = Plan.BAR_GLASS, Plan.BAR_GLASS_T
	local xw, xe, yn = bg[1] + bt / 2, bg[3] - bt / 2, bg[4] - bt / 2
	local run = { name = "Glass", points = { { xw, bg[2] }, { xw, yn }, { xe, yn }, { xe, bg[2] } },
		section = { across = D.GLASS_T, z0 = z0, z1 = z1 }, finish = Kit.Finish.BarGlass,
		opts = { through = { [2] = "out", [3] = "in" } } }
	local names = { "GlassWest", "GlassNorth", "GlassEast" }
	local lines = {}
	for _, s in Kit.Joint.plan(run.points, run.section, run.opts) do
		if s.role == "member" then
			local k = math.abs(s.x[1]) > math.abs(s.x[2]) and 1 or 2 -- the plan axis it runs along
			local h = s.size[1] / 2
			table.insert(lines, { name = names[s.index], line = { axis = k == 1 and "x" or "y", c = s.centre[3 - k],
				a0 = s.centre[k] - h, a1 = s.centre[k] + h, lo = k == 1 and "W" or "S", hi = k == 1 and "E" or "N" } })
		end
	end
	return run, lines
end

-- ---------------------------------------------------------------- club dressing (phase 5c1)
-- The plan side's yaw and the plan axis a wall face runs along, for a face looking plan yaw `face`.
local function faceAxis(face)
	local side = Fitout.facingSide(face)
	local axis = (side == "N" or side == "S") and "x" or "y"
	return axis, (side == "N" or side == "E") and 1 or -1, side
end
Club.faceAxis = faceAxis

-- A lectern (a host stand or a security podium) over plan rect r on zFloor, its host on side `host`, finishes
-- f {body, top, trim, screen}: a block (Fitout.block, kick round, a brass line on the guest's face) up to
-- LECTERN_RISE under COUNTER_Z; a top board sloping down toward the host by LECTERN_RISE across its depth,
-- with a brass lip on its low edge; on the guest's face a raised panel in a brass frame; a tablet on the
-- top; with opts.lamp, a banker's lamp at the top's far corner (base, stem, arm, shade, a glowing diffuser
-- under it). About 17 parts.
function Club.lectern(m, r, host, zFloor, f, opts)
	opts = opts or {}
	local guest = Fitout.OPPOSITE[host]
	local zLow = zFloor + Plan.COUNTER_Z - D.LECTERN_RISE
	Fitout.block(m, "Lectern", r, zFloor, zLow, f.body, { kick = { S = true, N = true, W = true, E = true }, brass = guest,
		lineFinish = f.trim })
	local alongHost = host == "N" or host == "S"
	local depth = alongHost and r[4] - r[2] or r[3] - r[1]
	local width = alongHost and r[3] - r[1] or r[4] - r[2]
	local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local cf = frame(cx, cy, zLow, SIDE_YAW[host])
	local slope = math.atan2(D.LECTERN_RISE, depth)
	local len = math.sqrt(depth * depth + D.LECTERN_RISE * D.LECTERN_RISE)
	local tilt = at(cf, 0, 0, D.LECTERN_RISE / 2 + D.TOP_T / 2) * CFrame.Angles(0, 0, -slope)
	block(m, "LecternTop", tilt, 0, 0, 0, len, width, D.TOP_T, f.top)
	block(m, "LecternLip", tilt, len / 2 - D.LECTERN_LIP / 2, 0, D.TOP_T / 2 + D.LECTERN_LIP / 2, D.LECTERN_LIP, width,
		D.LECTERN_LIP, f.trim, DECOR)
	-- the tablet in the middle of the top, its screen lit
	block(m, "Tablet", tilt, 0, 0, D.TOP_T / 2 + D.TABLET_T / 2, D.TABLET_D, D.TABLET_W, D.TABLET_T, f.body, DECOR)
	block(m, "TabletScreen", tilt, 0, 0, D.TOP_T / 2 + D.TABLET_T + D.FOOT_H / 2, D.TABLET_D - 2 * D.SEAM_W,
		D.TABLET_W - 2 * D.SEAM_W, D.FOOT_H, f.screen, DECOR)
	-- the guest's face: a raised panel in a brass frame, between the kick and the brass line
	local off = Fitout.offFace
	local axis, out = faceAxis(Fitout.FACING[guest])
	local face = ({ S = r[2], N = r[4], W = r[1], E = r[3] })[guest]
	local a0, a1 = alongHost and r[1] or r[2], alongHost and r[3] or r[4]
	local w = D.BRASS_LINE_D
	local z0, z1 = zFloor + D.KICK_H + D.SEAM_W, zLow - D.BRASS_LINE - D.SEAM_W
	local b0, b1 = a0 + D.HANDLE_INSET, a1 - D.HANDLE_INSET
	off(m, "LecternPanel", axis, b0, b1, face, out, 0, D.DOOR_T, z0, z1, f.body)
	off(m, "PanelFrame", axis, b0 - w, b0, face, out, 0, D.DOOR_T, z0, z1, f.trim, DECOR)
	off(m, "PanelFrame", axis, b1, b1 + w, face, out, 0, D.DOOR_T, z0, z1, f.trim, DECOR)
	off(m, "PanelFrame", axis, b0 - w, b1 + w, face, out, 0, D.DOOR_T, z0 - w, z0, f.trim, DECOR)
	off(m, "PanelFrame", axis, b0 - w, b1 + w, face, out, 0, D.DOOR_T, z1, z1 + w, f.trim, DECOR)
	if opts.lamp then
		-- at the high (far) edge, toward the low end of its width, its arm reaching over the top
		local la, lb = -depth / 2 + D.CORDLESS_R, -width / 2 + D.CORDLESS_R
		local zb = D.LECTERN_RISE + D.TOP_T
		post(m, "LampFoot", cf, la, lb, zb + D.FOOT_H / 2, D.FOOT_H, D.CORDLESS_R, f.trim, DECOR)
		local zt = zb + D.LAMP_ARM
		post(m, "LampStem", cf, la, lb, (zb + zt) / 2, zt - zb, D.CORDLESS_STEM_R, f.trim, DECOR)
		tube(m, "LampArm", pt(cf, la, lb, zt), pt(cf, la + D.LAMP_ARM, lb, zt), D.CORDLESS_STEM_R, f.trim, DECOR)
		local sx = la + D.LAMP_ARM
		block(m, "LampShade", cf, sx, lb, zt - D.CORDLESS_SHADE_H / 2, D.LAMP_SHADE, D.LAMP_SHADE / 2, D.CORDLESS_SHADE_H,
			f.trim, DECOR)
		block(m, "LampGlow", cf, sx, lb, zt - D.CORDLESS_SHADE_H - D.FOOT_H / 2, D.LAMP_SHADE - 2 * D.SEAM_W,
			D.LAMP_SHADE / 2 - 2 * D.SEAM_W, D.FOOT_H, f.screen, DECOR)
	end
	return m
end

-- A decor door (no prompt) on a wall face at c (across plan `axis`) looking `out`, over a0..a1 from zFloor
-- to zHead, finishes f {casing, leaf, trim}: a casing MULLION wide and MULLION_D proud up both jambs and
-- across the head; the leaf DOOR_T proud between them; a brass kick plate KICK_PLATE_DOOR high on it; a brass
-- pull bar DOOR_PULL_L long on two standoffs DOOR_PULL_SET out, DOOR_PULL_IN in from the leaf's a1 edge,
-- centred COUNTER_Z up (a hand's height); and a backlit plaque (CLUB_PLAQUE_W wide, centred, PLAQUE_Z up)
-- reading `text` on the leaf. About 13 parts.
function Club.decorDoor(m, axis, a0, a1, c, out, zFloor, zHead, f, text)
	local off, mu, md = Fitout.offFace, D.MULLION, D.MULLION_D
	off(m, "Casing", axis, a0 - mu, a0, c, out, 0, md, zFloor, zHead + mu, f.casing)
	off(m, "Casing", axis, a1, a1 + mu, c, out, 0, md, zFloor, zHead + mu, f.casing)
	off(m, "Casing", axis, a0, a1, c, out, 0, md, zHead, zHead + mu, f.casing)
	local t = D.DOOR_T
	off(m, "DoorLeaf", axis, a0, a1, c, out, 0, t, zFloor, zHead, f.leaf)
	off(m, "KickPlate", axis, a0, a1, c, out, t, t + D.BRASS_LINE_D, zFloor, zFloor + D.KICK_PLATE_DOOR, f.trim, DECOR)
	local face = c + out * t
	local pa = a1 - D.DOOR_PULL_IN
	local zc, hl = zFloor + Plan.COUNTER_Z, D.DOOR_PULL_L / 2
	local function wp(a, o, z)
		if axis == "x" then
			return Kit.world(a, face + out * o, z)
		end
		return Kit.world(face + out * o, a, z)
	end
	local set = D.DOOR_PULL_SET
	tube(m, "PullBar", wp(pa, set, zc - hl), wp(pa, set, zc + hl), D.DOOR_PULL_R, f.trim, DECOR)
	for _, z in { zc - hl + D.DOOR_PULL_R, zc + hl - D.DOOR_PULL_R } do
		tube(m, "PullStandoff", wp(pa, 0, z), wp(pa, set, z), D.DOOR_PULL_R / 2, f.trim, DECOR)
	end
	local mid, w = (a0 + a1) / 2, Plan.CLUB_PLAQUE_W / 2
	plaque(m, axis, mid - w, mid + w, face, out, zFloor + D.PLAQUE_Z, D.PLAQUE_H / 2, text, D.PLAQUE_TEXT,
		Fitout.SIDE_FACE[Fitout.outSide(axis, out)])
	return m
end

-- The bottle spots {x, y, z} of a bottle wall (Club.bottleWall's arguments): one per cell, on its shelf, half
-- way out.
function Club.bottleWallSpots(axis, a0, a1, c, out, z0, rows)
	local cols = math.max(1, math.round((a1 - a0) / D.CHAMPAGNE_CELL))
	local cw = (a1 - a0) / cols
	local spots = {}
	for j = 1, rows do
		local zs = z0 + (j - 1) * D.WALL_SHELF_STEP + D.WALL_SHELF_T
		for i = 1, cols do
			local a = a0 + (i - 1 / 2) * cw
			local o = c + out * (D.BACK_T + D.WALL_SHELF_D) / 2
			table.insert(spots, axis == "x" and { a, o, zs } or { o, a, zs })
		end
	end
	return spots
end

-- A lit bottle wall on a wall face at c (across plan `axis`) looking `out`, over a0..a1 from z0 with `rows`
-- shelves WALL_SHELF_STEP apart, WALL_SHELF_D deep, finishes f {frame, glow}: a back panel BACK_T thick; the
-- shelves WALL_SHELF_T thick (the bottom one and one per row's top); dividers BACK_T thick into cells about
-- CHAMPAGNE_CELL wide; along each row's back a glow line GLOW_W high on the panel (the back glow), and on the
-- lowest one a light of kind `light` toward the room. The bottles are props (Club.bottleWallSpots).
function Club.bottleWall(m, axis, a0, a1, c, out, z0, rows, f, light)
	local off, bt, st, sd = Fitout.offFace, D.BACK_T, D.WALL_SHELF_STEP, D.WALL_SHELF_D
	local z1 = z0 + rows * st
	off(m, "WallBack", axis, a0, a1, c, out, 0, bt, z0, z1, f.frame)
	local cols = math.max(1, math.round((a1 - a0) / D.CHAMPAGNE_CELL))
	local cw = (a1 - a0) / cols
	for j = 0, rows do
		local z = z0 + j * st
		off(m, "WallShelf", axis, a0, a1, c, out, bt, sd, z, z + D.WALL_SHELF_T, f.frame)
	end
	for i = 0, cols do
		local a = a0 + i * cw
		off(m, "WallDivider", axis, math.max(a0, a - bt / 2), math.min(a1, a + bt / 2), c, out, bt, sd, z0, z1, f.frame)
	end
	local face = Fitout.SIDE_FACE[Fitout.outSide(axis, out)]
	for j = 1, rows do
		local zs = z0 + (j - 1) * st + D.WALL_SHELF_T
		local g = off(m, "WallGlow", axis, a0, a1, c, out, bt, bt + D.DIFFUSER_T, zs, zs + D.GLOW_W, f.glow, DECOR)
		if j == 1 then
			Kit.light(g, light, face)
		end
	end
	return m
end

-- A coat check counter over plan rect r on zFloor, its guests on side `front`, finishes f {body, top, trim,
-- rail, coats (a list, in turn)}: a block (kick round) up to TOP_T under COUNTER_Z and a top BAR_OVERHANG
-- beyond the front with a brass line along its front edge; on the front a raised panel in a brass frame
-- (Club.lectern's); behind it, on the wall line wallC (across), a brass coat rail COAT_RAIL_Z up on two
-- standoffs from the wall, with HANGERS hangers (a hook and a bar) and a coat on every COAT_EVERY-th hanger.
-- About 50 parts.
function Club.coatCheck(m, r, front, zFloor, wallC, f)
	local zTop = zFloor + Plan.COUNTER_Z
	local zt = zTop - D.TOP_T
	Fitout.block(m, "CoatCounter", r, zFloor, zt, f.body, { kick = { S = true, N = true, W = true, E = true } })
	local alongX = front == "N" or front == "S"
	local ov = D.BAR_OVERHANG
	local sgn = (front == "N" or front == "E") and 1 or -1
	local top = { r[1], r[2], r[3], r[4] }
	local edge = ({ S = 2, N = 4, W = 1, E = 3 })[front]
	top[edge] += sgn * ov
	Kit.box(m, "CoatCounterTop", top[1], top[2], zt, top[3], top[4], zTop, f.top)
	local axis, out = alongX and "x" or "y", sgn
	local a0, a1 = alongX and r[1] or r[2], alongX and r[3] or r[4]
	local off = Fitout.offFace
	off(m, "CoatCounterBrass", axis, a0, a1, top[edge], out, 0, D.BRASS_LINE_D, zTop - D.BRASS_LINE, zTop, f.trim, DECOR)
	local face = r[edge]
	local w = D.BRASS_LINE_D
	local z0, z1 = zFloor + D.KICK_H + D.SEAM_W, zt - D.SEAM_W
	local p0, p1 = a0 + D.HANDLE_INSET, a1 - D.HANDLE_INSET
	local np = math.max(1, math.round((p1 - p0) / D.PANEL_W))
	local pw = (p1 - p0) / np
	for k = 1, np do
		local b0, b1 = p0 + (k - 1) * pw + w + D.SEAM_W / 2, p0 + k * pw - w - D.SEAM_W / 2
		off(m, "CoatPanel", axis, b0, b1, face, out, 0, D.DOOR_T, z0, z1, f.body)
		off(m, "PanelFrame", axis, b0 - w, b0, face, out, 0, D.DOOR_T, z0, z1, f.trim, DECOR)
		off(m, "PanelFrame", axis, b1, b1 + w, face, out, 0, D.DOOR_T, z0, z1, f.trim, DECOR)
		off(m, "PanelFrame", axis, b0 - w, b1 + w, face, out, 0, D.DOOR_T, z0 - w, z0, f.trim, DECOR)
		off(m, "PanelFrame", axis, b0 - w, b1 + w, face, out, 0, D.DOOR_T, z1, z1 + w, f.trim, DECOR)
	end
	-- the coat rail, half way between the counter's back and the wall
	local rc = (r[({ S = 4, N = 2, W = 3, E = 1 })[front]] + wallC) / 2
	local zr = zFloor + D.COAT_RAIL_Z
	local function wp(a, cc, z)
		if alongX then
			return Kit.world(a, cc, z)
		end
		return Kit.world(cc, a, z)
	end
	tube(m, "CoatRail", wp(a0, rc, zr), wp(a1, rc, zr), D.COAT_RAIL_R, f.trim)
	for _, a in { a0 + D.HANDLE_INSET, a1 - D.HANDLE_INSET } do
		tube(m, "CoatRailStandoff", wp(a, rc, zr), wp(a, wallC, zr), D.COAT_RAIL_R, f.trim)
	end
	for i, a in Props.spread(a0, a1, D.HANGERS) do
		tube(m, "HangerHook", wp(a, rc, zr - D.COAT_RAIL_R), wp(a, rc, zr + D.HANGER_HOOK), D.COAT_RAIL_R / 2, f.trim, DECOR)
		local zb = zr - D.COAT_RAIL_R - D.HANDLE_H
		local hx = D.HANGER_W / 2
		tube(m, "HangerBar", wp(a - hx, rc, zb), wp(a + hx, rc, zb), D.COAT_RAIL_R / 2, f.trim, DECOR)
		if i % D.COAT_EVERY == 0 then
			local coat = f.coats[(i // D.COAT_EVERY - 1) % #f.coats + 1]
			local cw, ct = D.COAT_W / 2, D.COAT_T / 2
			local q = alongX and { a - cw, rc - ct, a + cw, rc + ct } or { rc - ct, a - cw, rc + ct, a + cw }
			Kit.box(m, "Coat", q[1], q[2], zb - D.COAT_L, q[3], q[4], zb, coat, { decor = true })
		end
	end
	return m
end

-- The vestibule's photo wall on a wall face at c (across plan `axis`) looking `out`, over a0..a1 from zFloor
-- to z1, finishes f {panel, halo, mark, markInner}: a halo sheet (lit; its light of kind `light` toward the
-- room) on the wall PLAQUE_HALO beyond a black panel PLAQUE_STANDOFF off it on a spacer, "ECLIPSE" PHOTO_TEXT
-- high on the panel (built-in font, unlit, so it reads as backlit); and a floor mark PHOTO_MARK square
-- PHOTO_MARK_SET out from the wall at the panel's middle (a brass square with a black one inside it).
function Club.photoWall(m, axis, a0, a1, c, out, zFloor, z1, f, light)
	local off, h, so, l = Fitout.offFace, D.PLAQUE_HALO, D.PLAQUE_STANDOFF, D.CLUB_LINE
	local face = Fitout.SIDE_FACE[Fitout.outSide(axis, out)]
	local halo = off(m, "PhotoHalo", axis, a0, a1, c, out, 0, l, zFloor + h, z1, f.halo, DECOR)
	Kit.light(halo, light, face)
	off(m, "PhotoSpacer", axis, a0 + 2 * h, a1 - 2 * h, c, out, l, so, zFloor + 2 * h, z1 - h, f.panel)
	local p = off(m, "PhotoPanel", axis, a0 + h, a1 - h, c, out, so, so + D.PLAQUE_T, zFloor + 2 * h, z1 - h, f.panel)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = D.PLAQUE_PPS
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = "ECLIPSE"
	label.Font = Kit.Detail.SIGN_FONT
	label.TextSize = D.PHOTO_TEXT * D.PLAQUE_PPS
	label.TextColor3 = f.halo[2]
	label.Parent = gui
	gui.Parent = p
	local mid, s = (a0 + a1) / 2, D.PHOTO_MARK / 2
	local mc = c + out * D.PHOTO_MARK_SET
	local mx, my = axis == "x" and mid or mc, axis == "x" and mc or mid
	local t = D.MARK_T
	Kit.box(m, "FloorMark", mx - s, my - s, zFloor, mx + s, my + s, zFloor + t, f.mark, { decor = true })
	local i = s - D.BRASS_LINE_D
	Kit.box(m, "FloorMarkInner", mx - i, my - i, zFloor + t, mx + i, my + i, zFloor + 2 * t, f.markInner, { decor = true })
	return m
end

-- Acoustic panels (D9) on a wall face at c (across plan `axis`) looking `out`, over a0..a1 from z0 to z1, in
-- `finish`: a grid of panels about ACOUSTIC_PANEL square, ACOUSTIC_GAP apart, alternately ACOUSTIC_D and
-- twice that deep in a checker. One part each.
function Club.acousticPanels(m, axis, a0, a1, c, out, z0, z1, finish)
	local cols = math.max(1, math.round((a1 - a0) / D.ACOUSTIC_PANEL))
	local rows = math.max(1, math.round((z1 - z0) / D.ACOUSTIC_PANEL))
	local cw, rh, g = (a1 - a0) / cols, (z1 - z0) / rows, D.ACOUSTIC_GAP / 2
	for i = 1, cols do
		for j = 1, rows do
			local d = (i + j) % 2 == 0 and D.ACOUSTIC_D or 2 * D.ACOUSTIC_D
			Fitout.offFace(m, "AcousticPanel", axis, a0 + (i - 1) * cw + g, a0 + i * cw - g, c, out, 0, d,
				z0 + (j - 1) * rh + g, z0 + j * rh - g, finish)
		end
	end
	return m
end

-- Mirror panels in a facade run's bays (the run along plan `axis` with its glass centre line at c, the room
-- toward `inward`, mullions every `pitch` from `origin`, MULLION wide, from z0 to z1): in every `every`-th
-- bay wholly inside a0..a1, from the first, a `finish` panel MIRROR_T thick on the mullions' room face line,
-- between the mullions and from the sill's top to the head's underside (MULLION each), clear of the lit lines
-- on the mullions and the sill (Club.glassLines).
function Club.mirrorPanels(m, axis, c, inward, a0, a1, origin, pitch, z0, z1, every, finish)
	local mu = D.MULLION
	local face = c + inward * D.MULLION_D / 2
	local k, i = math.ceil((a0 - origin) / pitch), 0
	while origin + (k + 1) * pitch <= a1 do
		local s0, s1 = origin + k * pitch, origin + (k + 1) * pitch
		if i % every == 0 then
			Fitout.offFace(m, "Mirror", axis, s0 + mu / 2, s1 - mu / 2, face, inward, 0, D.MIRROR_T, z0 + mu, z1 - mu, finish)
		end
		k += 1
		i += 1
	end
	return m
end

-- Lit nosing lines (no lights) along the rim of a sunken rect r (its rim at zRim) on each side in `sides`,
-- a CLUB_LINE line on the riser's top edge just inside the rim, wherever no rect of `covers` (furniture
-- against the riser) touches that side. Builds into m.
function Club.rimLines(m, r, zRim, sides, covers)
	local l, t = D.CLUB_LINE, D.FINISH_T
	for _, side in sides do
		local alongX = side == "S" or side == "N"
		local c = ({ S = r[2], N = r[4], W = r[1], E = r[3] })[side]
		local inward = (side == "S" or side == "W") and 1 or -1
		local spans = {}
		for _, q in covers do
			local near = alongX and (math.abs(q[2] - c) <= t or math.abs(q[4] - c) <= t)
				or (not alongX and (math.abs(q[1] - c) <= t or math.abs(q[3] - c) <= t))
			if near then
				table.insert(spans, alongX and { q[1], q[3] } or { q[2], q[4] })
			end
		end
		local c0, c1 = c + inward * t, c + inward * (t + l)
		for _, f in free(alongX and r[1] or r[2], alongX and r[3] or r[4], spans) do
			if alongX then
				Kit.box(m, "Nosing", f[1], math.min(c0, c1), zRim - l, f[2], math.max(c0, c1), zRim, F.ClubLine, DECOR)
			else
				Kit.box(m, "Nosing", math.min(c0, c1), f[1], zRim - l, math.max(c0, c1), f[2], zRim, F.ClubLine, DECOR)
			end
		end
	end
	return m
end

-- A beer tower (C1, C4) standing on z at plan (x, y), its taps toward plan yaw `yaw`, finishes f {steel, mat,
-- handles (a list, in turn)}: a drip tray with a grate, a column TOWER_R round TOWER_H high, a head across it
-- and TAPS taps TAP_PITCH apart, each a spout and a plain (unbranded) handle. About 12 parts.
function Club.beerTower(m, x, y, z, yaw, f)
	local cf = frame(x, y, z, yaw)
	local w = (D.TAPS + 1) * D.TAP_PITCH
	block(m, "DripTray", cf, D.TOWER_R, 0, D.DRIP_T / 2, 2 * D.TOWER_R + 2 * D.TAP_PITCH, w, D.DRIP_T, f.steel)
	block(m, "DripGrate", cf, D.TOWER_R + D.TAP_PITCH, 0, D.DRIP_T + D.FOOT_H / 2, 2 * D.TAP_PITCH - 2 * D.SEAM_W,
		w - 2 * D.SEAM_W, D.FOOT_H, f.mat, DECOR)
	local zh = D.DRIP_T + D.TOWER_H
	post(m, "TowerColumn", cf, 0, 0, D.DRIP_T + D.TOWER_H / 2, D.TOWER_H, D.TOWER_R, f.steel)
	tube(m, "TowerHead", pt(cf, 0, -w / 2 + D.TAP_PITCH / 2, zh), pt(cf, 0, w / 2 - D.TAP_PITCH / 2, zh), D.TOWER_R, f.steel)
	for k, b in Props.spread(-w / 2 + D.TAP_PITCH / 2, w / 2 - D.TAP_PITCH / 2, D.TAPS) do
		tube(m, "TapSpout", pt(cf, 0, b, zh), pt(cf, D.TAP_PITCH, b, zh - D.TOWER_R), D.TOWER_R / 2 / 2, f.steel, DECOR)
		block(m, "TapHandle", cf, D.TOWER_R, b, zh + D.TOWER_R + D.TAP_HANDLE_H / 2, D.TAP_HANDLE_W, D.TAP_HANDLE_W,
			D.TAP_HANDLE_H, f.handles[(k - 1) % #f.handles + 1], DECOR)
	end
	return m
end


-- ---------------------------------------------------------------- table pucks (item 15)
-- A table puck standing on a top at zTop at plan (x, y), PUCK_R round and PUCK_H high: a black foot FOOT_H high, a
-- violet line FOOT_H high over it (the club's accent), an opaque LedWhite diffuser holding a light of each fixture
-- type in `kinds` ({"TablePuck"} on bar-height tops, {"TablePuckLow", "TablePuckUp"} on low tables), a black cap
-- FOOT_H high (it hides the source from above: the glow leaves by the sides). All opaque, so it draws behind the
-- VIP rail's Glass. Four parts and one light per kind, all decor. Returns the diffuser.
function Club.tablePuck(m, x, y, zTop, kinds)
	local r, f = D.PUCK_R, D.FOOT_H
	local z1 = zTop + D.PUCK_H
	Kit.cylinder(m, "PuckFoot", x, y, zTop, zTop + f, r, F.ClubFurniture, DECOR)
	Kit.cylinder(m, "PuckLine", x, y, zTop + f, zTop + 2 * f, r, F.ClubUv, DECOR)
	local diffuser = Kit.cylinder(m, "PuckDiffuser", x, y, zTop + 2 * f, z1 - f, r, F.ClubLens, DECOR)
	Kit.cylinder(m, "PuckCap", x, y, z1 - f, z1, r, F.ClubFurniture, DECOR)
	for _, kind in kinds do
		Kit.light(diffuser, kind)
	end
	return diffuser
end

-- The plan point beside a tea light at (x, y) where a puck stands: PUCK_SET along plan yaw `away` (the way the
-- guests at that table face, so their drinks stand between them and the light).
function Club.puckBeside(x, y, away)
	local a = math.rad(away)
	return x - D.PUCK_SET * math.sin(a), y + D.PUCK_SET * math.cos(a)
end

return Club
