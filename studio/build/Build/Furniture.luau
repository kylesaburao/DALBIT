-- Furniture constructors: chair, stool, grill table (with a hood hanging from the raft or a
-- terrace vent on posts) and its geometry, and cabana.
-- Mirror of studio/build/Build/Furniture.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Furniture = {}

-- BuildNames (the grill table's part names, the Ember and the template's), required when first used, so the offline
-- gates load this module with Kit alone
local function buildNames()
	return require(script.Parent.Parent.BuildNames)
end

local TURN = 2 * math.pi -- a full turn, in radians

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local koreanChair -- defined below, after the cushion it reuses

-- Chair centred on plan (cx, cy), facing plan yaw `yaw` (0 faces north), standing on
-- zFloor: seat (a Seat) with its top at zSeat, back up to zBackTop, base under the seat; all in
-- `finish` (default Oak). kind (phase 5c2; default the 3-part chair above): "korean" or "korean_arm",
-- the Korean modern chair (A1, A2) with finishes f (see koreanChair below); `finish` is then unused.
-- opts.seat = false: the seat is a plain part, not a Seat (a chair a booster stands on: the booster's is the place's
-- one Seat).
function Furniture.chair(parent, name, cx, cy, yaw, zFloor, zSeat, zBackTop, finish, kind, f, opts)
	local seated = not (opts and opts.seat == false)
	if kind == "korean" or kind == "korean_arm" then
		local m = model(parent, name)
		koreanChair(m, cx, cy, yaw, zFloor, zSeat, zBackTop, f, kind == "korean_arm", seated)
		return m
	end
	finish = finish or P.Oak
	local m = model(parent, name)
	local fx, fy = -math.sin(math.rad(yaw)), math.cos(math.rad(yaw))
	local depth, w = Plan.CHAIR_DEPTH, Plan.CHAIR_W
	local seatD = depth - D.BACK_T
	local baseD = seatD - D.BASE_INSET
	local zSeatLow = zSeat - D.SEAT_T
	-- offsets along the facing direction from the chair centre
	local seatAt = (depth - seatD) / 2
	local backAt = -(depth - D.BACK_T) / 2
	local baseAt = -depth / 2 + D.BACK_T + baseD / 2
	Kit.boxAt(m, "Seat", cx + fx * seatAt, cy + fy * seatAt, zSeat - D.SEAT_T / 2, w, seatD, D.SEAT_T, yaw, finish,
		seated and { className = "Seat" } or nil)
	Kit.boxAt(m, "Back", cx + fx * backAt, cy + fy * backAt, (zFloor + zBackTop) / 2, w, D.BACK_T, zBackTop - zFloor,
		yaw, finish)
	Kit.boxAt(m, "Base", cx + fx * baseAt, cy + fy * baseAt, (zFloor + zSeatLow) / 2, w - 2 * D.BASE_INSET, baseD,
		zSeatLow - zFloor, yaw, finish)
	return m
end

-- Plan point at (u, v) in the frame of a piece centred on (cx, cy) facing plan yaw `yaw`: v along its facing,
-- u to the right of someone facing that way.
local function local2(cx, cy, yaw, u, v)
	local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	return cx + u * c - v * s, cy + u * s + v * c
end

-- A cushion's A5 construction over plan rect-free sizes, centred on (cx, cy) turned by plan yaw `yaw`: a body
-- from z0 up to PANEL_T under z1, a top panel up to z1 (a Seat when `seat`, else a plain part), and a welt band
-- WELT_D proud and WELT_H high round the seam under the panel and round the body's foot. Round with sy = nil
-- (sx is the radius; the Seat is the square inscribed in it, hidden in the panel: a Seat must be a box).
-- Finishes f: seat (body, panel), piping (welts).
local function cushion(m, cx, cy, yaw, sx, sy, z0, z1, f, seat)
	local zp, w, wh = z1 - D.PANEL_T, D.WELT_D, D.WELT_H
	if sy then
		Kit.boxAt(m, "Cushion", cx, cy, (z0 + zp) / 2, sx, sy, zp - z0, yaw, f.seat)
		Kit.boxAt(m, seat and "Seat" or "CushionPanel", cx, cy, (zp + z1) / 2, sx, sy, D.PANEL_T, yaw, f.seat,
			seat and { className = "Seat" } or nil)
		Kit.boxAt(m, "Welt", cx, cy, zp, sx + 2 * w, sy + 2 * w, wh, yaw, f.piping, { decor = true })
		-- the foot welt COPLANAR_SET up the body, so its underside is not the body's
		Kit.boxAt(m, "Welt", cx, cy, z0 + D.COPLANAR_SET + wh / 2, sx + 2 * w, sy + 2 * w, wh, yaw, f.piping,
			{ decor = true })
		return
	end
	Kit.cylinder(m, "Cushion", cx, cy, z0, zp, sx, f.seat)
	Kit.cylinder(m, "CushionPanel", cx, cy, zp, z1, sx, f.seat)
	Kit.cylinder(m, "Welt", cx, cy, zp - wh / 2, zp + wh / 2, sx + w, f.piping, { decor = true })
	Kit.cylinder(m, "Welt", cx, cy, z0 + D.COPLANAR_SET, z0 + D.COPLANAR_SET + wh, sx + w, f.piping, { decor = true })
	if seat then
		local s = math.sqrt(2 * sx * sx) -- the inscribed square's side
		Kit.boxAt(m, "Seat", cx, cy, (zp + z1) / 2, s, s, D.PANEL_T, yaw, f.seat,
			{ className = "Seat", Transparency = P.Invisible.Transparency })
	end
end
Furniture.cushion = cushion

-- A ring of FOOTRING_SEGS straight tubes FOOTRING_R round, radius `r` about (cx, cy) at z, starting at plan yaw
-- `yaw`, in `finish`; with `spokes`, FOOTRING_SPOKES tubes from radius r0 out to it. Decor-free: it collides.
local function footring(m, cx, cy, z, r, yaw, finish, spokes, r0)
	local n = D.FOOTRING_SEGS
	local function p(k)
		local a = math.rad(yaw) + TURN * k / n
		return cx + r * math.cos(a), cy + r * math.sin(a)
	end
	for k = 0, n - 1 do
		local x0, y0 = p(k)
		local x1, y1 = p(k + 1)
		Kit.tube(m, "Footring", x0, y0, z, x1, y1, z, D.FOOTRING_R, finish)
	end
	if spokes then
		for k = 0, D.FOOTRING_SPOKES - 1 do
			local a = math.rad(yaw) + TURN * (k + 1 / 2) / D.FOOTRING_SPOKES
			Kit.tube(m, "FootringSpoke", cx + r0 * math.cos(a), cy + r0 * math.sin(a), z, cx + r * math.cos(a),
				cy + r * math.sin(a), z, D.FOOTRING_R, finish)
		end
	end
end
Furniture.footring = footring

-- A turned post of STOOL_POST_SEGS sections about (cx, cy) from z0 to z1, its radius narrowing from r0 at the
-- foot to r1 at the top, in `finish`; brass `collar`s COLLAR_H high, COLLAR_D proud, at its foot and top and at
-- each z in `at`.
local function turnedPost(m, cx, cy, z0, z1, r0, r1, finish, collar, at)
	local n = D.STOOL_POST_SEGS
	local h = (z1 - z0) / n
	local function radius(z)
		return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
	end
	for i = 1, n do
		Kit.cylinder(m, "Post", cx, cy, z0 + (i - 1) * h, z0 + i * h, radius(z0 + (i - 1) * h + h / 2), finish)
	end
	local ch = D.COLLAR_H
	local zs = { z0 + ch / 2, z1 - ch / 2 }
	for _, z in at or {} do
		table.insert(zs, z)
	end
	for _, z in zs do
		Kit.cylinder(m, "Collar", cx, cy, z - ch / 2, z + ch / 2, radius(z) + D.COLLAR_D, collar, { decor = true })
	end
end
Furniture.turnedPost = turnedPost

-- A disc base of radius r about (cx, cy) on zFloor, STOOL_BASE_T thick, raised SABOT_H on SABOTS `trim` sabots
-- set SABOT_SET in from its edge (the first toward plan yaw `yaw`), with a `trim` rim band BRASS_LINE_D proud
-- round the middle half of its edge. Returns its top.
local function discBase(m, cx, cy, r, zFloor, yaw, finish, trim)
	local z0 = zFloor + D.SABOT_H
	local z1 = z0 + D.STOOL_BASE_T
	Kit.cylinder(m, "Base", cx, cy, z0, z1, r, finish)
	local q = D.STOOL_BASE_T / 2 / 2
	Kit.cylinder(m, "BaseRim", cx, cy, z0 + q, z1 - q, r + D.BRASS_LINE_D, trim, { decor = true })
	for k = 0, D.SABOTS - 1 do
		local a = math.rad(yaw) + TURN * (k + 1 / 2) / D.SABOTS
		local s = r - D.SABOT_SET
		Kit.cylinder(m, "Sabot", cx + s * math.cos(a), cy + s * math.sin(a), zFloor, z0, D.SABOT_R, trim)
	end
	return z1
end
Furniture.discBase = discBase

-- An A6 sit-zone panel in `finish` (decor) on a cushion top at z centred on (cx, cy) turned by plan yaw `yaw`:
-- the top sx by sy (or round, radius sx, with sy nil) less WEAR_INSET each side, INLAY_STEP proud.
local function wearPanel(m, cx, cy, yaw, sx, sy, z, finish)
	local i = D.WEAR_INSET
	if sy then
		Kit.boxAt(m, "Wear", cx, cy, z + D.INLAY_STEP / 2, sx - 2 * i, sy - 2 * i, D.INLAY_STEP, yaw, finish, { decor = true })
	else
		Kit.cylinder(m, "Wear", cx, cy, z, z + D.INLAY_STEP, sx - i, finish, { decor = true })
	end
end
Furniture.wearPanel = wearPanel

-- The Korean modern chair (A1; with arms, A2) centred on plan (cx, cy) facing plan yaw `yaw`, inside CHAIR_W by
-- CHAIR_DEPTH, standing on zFloor: its Seat (the seat cushion's top panel) has its top at zSeat, and its crest
-- rail stops at zBackTop (README section 11: the table top). Four legs tapering in STOOL_POST_SEGS sections from
-- STOOL_LEG under the seat to STOOL_LEG_FOOT on brass sabots, the back two running on up as the back stiles in
-- two sections; apron rails under the seat; an H of stretchers a quarter of the way up (two sides and a cross)
-- and a front stretcher half way up, with A3 through-tenons and wedges where the side stretchers pierce the
-- legs; the seat cushion (A5) with an A6 sit-zone panel; a back cushion with its welt over a mid rail; a crest
-- rail curved back through CREST_ARC of a turn in CREST_SEGS mitred pieces, inside the chair's depth. With arms:
-- an arm post on each front leg, an arm back to the stile and a padded cap. Finishes f: frame, seat, piping,
-- trim (sabots), joinery (the tenon ends; none without it), wear (the A6 panel; none without it). About 48 parts
-- (54 with arms). seated false: the seat cushion's top panel is a plain part (Furniture.chair's opts.seat).
function koreanChair(m, cx, cy, yaw, zFloor, zSeat, zBackTop, f, arms, seated)
	local w, depth = Plan.CHAIR_W, Plan.CHAIR_DEPTH
	local leg, foot = D.STOOL_LEG, D.STOOL_LEG_FOOT
	local au = w / 2 - D.STOOL_LEG_INSET - leg / 2 -- the legs' centres across the chair
	local vf = depth / 2 - D.STOOL_LEG_INSET - leg / 2 -- the front legs' centres forward of the chair's centre
	local vb = -vf -- the back legs'
	local zc = zSeat - D.STOOL_CUSHION_H -- the cushion's underside: the aprons' and the legs' top
	local za = zc - D.STOOL_APRON_H
	local z0 = zFloor + D.SABOT_H
	local zCrest = zBackTop - D.CREST_H
	local function at(u, v)
		return local2(cx, cy, yaw, u, v)
	end
	-- a leg's side at height z, tapering from the foot to the top
	local function legAt(z)
		return foot + (leg - foot) * (z - z0) / (zc - z0)
	end
	local n = D.STOOL_POST_SEGS
	for _, su in { -1, 1 } do
		for _, v in { vf, vb } do
			local x, y = at(su * au, v)
			for i = 1, n do
				local zb, zt = z0 + (i - 1) * (zc - z0) / n, z0 + i * (zc - z0) / n
				local s = legAt((zb + zt) / 2)
				Kit.boxAt(m, "Leg", x, y, (zb + zt) / 2, s, s, zt - zb, yaw, f.frame)
			end
			local s = foot + 2 * D.COLLAR_D
			Kit.boxAt(m, "Sabot", x, y, zFloor + D.SABOT_H / 2, s, s, D.SABOT_H, yaw, f.trim)
			if v == vb then
				local zm = (zc + zCrest) / 2
				for _, span in { { zc, zm }, { zm, zCrest } } do
					Kit.boxAt(m, "Stile", x, y, (span[1] + span[2]) / 2, leg, leg, span[2] - span[1], yaw, f.frame)
				end
			end
		end
	end
	-- aprons between the leg tops
	for _, a in { { 0, vf, 2 * au - leg, D.STRETCHER }, { 0, vb, 2 * au - leg, D.STRETCHER },
		{ au, 0, D.STRETCHER, vf - vb - leg }, { -au, 0, D.STRETCHER, vf - vb - leg } } do
		local x, y = at(a[1], a[2])
		Kit.boxAt(m, "Apron", x, y, (za + zc) / 2, a[3], a[4], zc - za, yaw, f.frame)
	end
	-- the H and the front stretcher; the side stretchers run into the legs, their tenons out of the legs' faces
	local zs = zFloor + (zc - zFloor) / 2 / 2
	local zFront = zFloor + (zc - zFloor) / 2
	local lw = legAt(zs)
	for _, su in { -1, 1 } do
		local x, y = at(su * au, 0)
		Kit.boxAt(m, "Stretcher", x, y, zs, D.STRETCHER, vf - vb, D.STRETCHER, yaw, f.frame)
		if f.joinery then
			for _, sv in { -1, 1 } do
				local tx, ty = at(su * au, sv * (vf + lw / 2 + D.TENON / 2))
				Kit.boxAt(m, "Tenon", tx, ty, zs, D.STRETCHER, D.TENON, D.STRETCHER, yaw, f.joinery, { decor = true })
				local wx, wy = at(su * au, sv * (vf + lw / 2 + D.TENON))
				Kit.boxAt(m, "Wedge", wx, wy, zs, D.WEDGE_W, D.WEDGE_W, D.STRETCHER - 2 * D.COPLANAR_SET, yaw, f.frame,
					{ decor = true })
			end
		end
	end
	-- the H's cross stretcher ends on the side stretchers' inner faces (run into them it shares their top and bottom)
	local x, y = at(0, 0)
	Kit.boxAt(m, "Stretcher", x, y, zs, 2 * au - D.STRETCHER, D.STRETCHER, D.STRETCHER, yaw, f.frame)
	x, y = at(0, vf)
	Kit.boxAt(m, "Stretcher", x, y, zFront, 2 * au - legAt(zFront), D.STRETCHER, D.STRETCHER, yaw, f.frame)
	-- the seat cushion (its top panel the Seat) from the stiles' front faces to the front legs' front faces
	local sx, sy = 2 * au + leg, vf - vb
	x, y = at(0, leg / 2)
	cushion(m, x, y, yaw, sx, sy, zc, zSeat, f, seated ~= false)
	if f.wear then
		wearPanel(m, x, y, yaw, sx, sy, zSeat, f.wear)
	end
	-- the mid rail and the back cushion between the stiles
	local bw = 2 * au - leg
	local zr = zSeat + D.BACK_RAIL_H
	x, y = at(0, vb)
	Kit.boxAt(m, "BackRail", x, y, (zSeat + zr) / 2, bw, D.STRETCHER, zr - zSeat, yaw, f.frame)
	x, y = at(0, vb + leg / 2 + D.BACK_PAD_T / 2)
	Kit.boxAt(m, "BackCushion", x, y, (zr + zCrest) / 2, bw, D.BACK_PAD_T, zCrest - zr, yaw, f.seat)
	Kit.boxAt(m, "BackWelt", x, y, (zr + zCrest) / 2, bw + 2 * D.WELT_D, D.BACK_PAD_T - 2 * D.WELT_D,
		zCrest - zr + 2 * D.WELT_D, yaw, f.piping, { decor = true })
	-- the crest rail: an arc from stile top to stile top, bowed back, each piece run on by its mitre
	local h = TURN * D.CREST_ARC / 2
	local R = au / math.sin(h)
	local vc = vb + R * math.cos(h)
	local step = 2 * h / D.CREST_SEGS
	local len = 2 * R * math.sin(step / 2) + D.CREST_T * math.tan(step / 2)
	for k = 1, D.CREST_SEGS do
		local th = -h + (k - 1 / 2) * step
		local px, py = at(R * math.sin(th) * math.cos(step / 2), vc - R * math.cos(th) * math.cos(step / 2))
		-- every second piece COPLANAR_SET inside its neighbours' top and bottom, where their run-on ends overlap
		local hh = D.CREST_H - (k % 2 == 0 and 2 * D.COPLANAR_SET or 0)
		Kit.boxAt(m, "Crest", px, py, (zCrest + zBackTop) / 2, len, D.CREST_T, hh, yaw + math.deg(th), f.frame)
	end
	if arms then
		local zArm = zSeat + D.CHAIR_ARM_RISE
		local zt = zArm - D.ARM_CAP_T
		for _, su in { -1, 1 } do
			x, y = at(su * au, vf)
			Kit.boxAt(m, "ArmPost", x, y, (zc + zt - D.ARM_T) / 2, foot, foot, zt - D.ARM_T - zc, yaw, f.frame)
			x, y = at(su * au, 0)
			Kit.boxAt(m, "Arm", x, y, zt - D.ARM_T / 2, D.ARM_W, vf - vb, D.ARM_T, yaw, f.frame)
			Kit.boxAt(m, "ArmCap", x, y, zt + D.ARM_CAP_T / 2, D.ARM_W, vf - vb, D.ARM_CAP_T, yaw, f.seat)
		end
	end
end

-- Detailed bar-height stool (kind "bar": round seat, turned post, disc base). See Furniture.stool.
local function barStool(m, cx, cy, yaw, zFloor, zSeat, f, opts)
	local r = Plan.STOOL_HALF
	local zc = zSeat - D.STOOL_CUSHION_H
	cushion(m, cx, cy, yaw, r, nil, zc, zSeat, f, true)
	if opts.wear then
		wearPanel(m, cx, cy, yaw, r, nil, zSeat, opts.wear)
	end
	local zPan = zc - D.STOOL_PAN_T
	Kit.cylinder(m, "SeatPan", cx, cy, zPan, zc, r - D.STOOL_PAN_INSET, f.frame)
	local zTop = zPan
	if opts.swivel ~= false then
		Kit.cylinder(m, "Swivel", cx, cy, zPan - D.SWIVEL_T, zPan, D.SWIVEL_R, f.frame)
		Kit.cylinder(m, "SwivelBearing", cx, cy, zPan - 2 * D.SWIVEL_T, zPan - D.SWIVEL_T, D.SWIVEL_R / 2, f.trim)
		zTop = zPan - 2 * D.SWIVEL_T
	end
	local zBase = discBase(m, cx, cy, D.STOOL_BASE / 2, zFloor, yaw, f.frame, f.trim)
	local zRing = zSeat - Plan.SEAT_Z
	local ring = opts.footring ~= false
	turnedPost(m, cx, cy, zBase, zTop, D.STOOL_POST_FOOT_R, D.STOOL_POST_R, f.frame, f.trim, ring and { zRing } or nil)
	if ring then
		footring(m, cx, cy, zRing, r - D.FOOTRING_IN, yaw, f.trim, true, D.STOOL_POST_FOOT_R)
	end
	if opts.back then
		local zb = zSeat + D.STOOL_BACK_H
		local ph = D.STOOL_BACK_H / 2
		local rear = -(r - D.STOOL_PAN_INSET)
		for _, s in { -1, 1 } do
			local x, y = local2(cx, cy, yaw, s * r / 2, rear)
			-- each post rises from COPLANAR_SET inside the seat's underside (its foot buried, not sharing that face)
			local z0 = zPan + D.COPLANAR_SET
			Kit.boxAt(m, "BackPost", x, y, (z0 + zb - ph) / 2, D.STOOL_BACK_POST, D.STOOL_BACK_POST, zb - ph - z0, yaw,
				f.frame)
		end
		local x, y = local2(cx, cy, yaw, 0, rear - D.STOOL_BACK_T / 2)
		Kit.boxAt(m, "BackPad", x, y, zb - ph / 2, r, D.STOOL_BACK_T, ph, yaw, f.seat)
		-- the welt COPLANAR_SET thinner each side than the pad less its welts, clear of the posts' faces
		Kit.boxAt(m, "BackWelt", x, y, zb - ph / 2, r + 2 * D.WELT_D, D.STOOL_BACK_T - 2 * D.WELT_D - 2 * D.COPLANAR_SET,
			ph + 2 * D.WELT_D, yaw, f.piping, { decor = true })
	end
end

-- Detailed counter stool (kind "counter": square seat on four splayed, tapered legs). See Furniture.stool.
local function counterStool(m, cx, cy, yaw, zFloor, zSeat, f, opts)
	local h = Plan.STOOL_HALF
	local zc = zSeat - D.STOOL_CUSHION_H
	cushion(m, cx, cy, yaw, 2 * h, 2 * h, zc, zSeat, f, true)
	if opts.wear then
		wearPanel(m, cx, cy, yaw, 2 * h, 2 * h, zSeat, opts.wear)
	end
	local a = h - D.STOOL_LEG_INSET - D.STOOL_LEG / 2
	local zPan = zc - D.STOOL_PAN_T
	Kit.boxAt(m, "SeatPan", cx, cy, (zPan + zc) / 2, 2 * a, 2 * a, D.STOOL_PAN_T, yaw, f.frame)
	if opts.swivel then
		Kit.cylinder(m, "Swivel", cx, cy, zPan - D.SWIVEL_T, zPan, D.SWIVEL_R, f.frame)
	end
	local zApron = zc - D.STOOL_APRON_H
	local foot = a + D.STOOL_SPLAY
	local z0 = zFloor + D.SABOT_H
	-- a leg's centre at height z: from its top (a, a) under the seat pan to its foot (foot, foot) on the sabot
	local function legAt(su, sv, z)
		local k = (zPan - z) / (zPan - z0)
		local d = a + (foot - a) * k
		return local2(cx, cy, yaw, su * d, sv * d)
	end
	local n = D.STOOL_POST_SEGS
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			for i = 1, n do
				local za, zb = zPan - (i - 1) * (zPan - z0) / n, zPan - i * (zPan - z0) / n
				local xa, ya = legAt(su, sv, za)
				local xb, yb = legAt(su, sv, zb)
				local w = D.STOOL_LEG + (D.STOOL_LEG_FOOT - D.STOOL_LEG) * (i - 1 / 2) / n
				Kit.segment(m, "Leg", xa, ya, za, xb, yb, zb, w, f.frame)
			end
			local x, y = legAt(su, sv, z0)
			local s = D.STOOL_LEG_FOOT + 2 * D.COLLAR_D
			Kit.boxAt(m, "Sabot", x, y, zFloor + D.SABOT_H / 2, s, s, D.SABOT_H, yaw, f.trim)
		end
	end
	-- corner blocks inside the leg tops, under the seat pan
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			local x, y = local2(cx, cy, yaw, su * (a - D.STOOL_LEG), sv * (a - D.STOOL_LEG))
			Kit.boxAt(m, "CornerBlock", x, y, (zApron + zPan) / 2, D.STOOL_LEG, D.STOOL_LEG, zPan - zApron, yaw, f.frame)
		end
	end
	-- apron rails between the leg tops, under the seat pan
	for _, side in { { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } } do
		local x, y = local2(cx, cy, yaw, side[1] * a, side[2] * a)
		local alongU = side[1] == 0
		Kit.boxAt(m, "Apron", x, y, (zApron + zPan) / 2, alongU and 2 * a - D.STOOL_LEG or D.STRETCHER,
			alongU and D.STRETCHER or 2 * a - D.STOOL_LEG, zPan - zApron, yaw, f.frame)
	end
	-- stretchers at the footrest's height (the front one, under the knees, in trim), with through-tenons and
	-- wedges on the legs' outer faces when opts.joinery gives their finish
	local zRing = type(opts.stretchers) == "number" and zFloor + opts.stretchers or zSeat - Plan.SEAT_Z
	for _, side in opts.stretchers ~= false and { { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } } or {} do
		local ends = {}
		for _, s in { -1, 1 } do
			local su, sv = side[1] ~= 0 and side[1] or s, side[2] ~= 0 and side[2] or s
			local x, y = legAt(su, sv, zRing)
			table.insert(ends, { x, y })
		end
		local front = side[2] > 0
		Kit.segment(m, "Stretcher", ends[1][1], ends[1][2], zRing, ends[2][1], ends[2][2], zRing, D.STRETCHER,
			front and f.trim or f.frame)
		if opts.joinery then
			local dx, dy = ends[2][1] - ends[1][1], ends[2][2] - ends[1][2]
			local len = math.sqrt(dx * dx + dy * dy)
			local ux, uy = dx / len, dy / len
			local o = D.STOOL_LEG_FOOT / 2 + D.TENON / 2
			for i, e in ends do
				local s = i == 1 and -1 or 1
				local tx, ty = e[1] + s * ux * o, e[2] + s * uy * o
				Kit.segment(m, "Tenon", tx - ux * D.TENON / 2, ty - uy * D.TENON / 2, zRing, tx + ux * D.TENON / 2,
					ty + uy * D.TENON / 2, zRing, D.STRETCHER, opts.joinery, { decor = true })
				local wx, wy = tx + s * ux * D.TENON / 2, ty + s * uy * D.TENON / 2
				Kit.segment(m, "Wedge", wx, wy, zRing - D.STRETCHER / 2 + D.COPLANAR_SET, wx, wy,
					zRing + D.STRETCHER / 2 - D.COPLANAR_SET, D.WEDGE_W,
					f.frame, { decor = true })
			end
		end
	end
	if opts.back then
		local zb = zSeat + D.STOOL_BACK_H
		local ph = D.STOOL_BACK_H / 2
		for _, su in { -1, 1 } do
			local x, y = local2(cx, cy, yaw, su * a, -a)
			-- rising from COPLANAR_SET inside the cushion's underside
			local z0 = zc + D.COPLANAR_SET
			Kit.boxAt(m, "BackPost", x, y, (z0 + zb) / 2, D.STOOL_LEG_FOOT, D.STOOL_LEG_FOOT, zb - z0, yaw, f.frame)
		end
		local x, y = local2(cx, cy, yaw, 0, -a)
		Kit.boxAt(m, "BackPad", x, y, zb - ph / 2, 2 * a - D.STOOL_LEG_FOOT, D.STOOL_BACK_T, ph, yaw, f.seat)
		Kit.boxAt(m, "BackWelt", x, y, zb - ph / 2, 2 * a - D.STOOL_LEG_FOOT + 2 * D.WELT_D,
			D.STOOL_BACK_T - 2 * D.WELT_D - 2 * D.COPLANAR_SET, ph + 2 * D.WELT_D, yaw, f.piping, { decor = true })
	end
end

-- Stool centred on plan (cx, cy), facing plan yaw `yaw`, standing on zFloor, its seat's top at zSeat.
-- Kinds "post" and "block" (the first builds; finishes {seat, post}): a square Seat 2 x STOOL_HALF, SEAT_T
-- thick, in finishes.seat; under it, "post" (bar height): a STOOL_POST-square post on a STOOL_BASE-square base
-- plate STOOL_BASE_T thick, both in finishes.post; "block" (low): a block set back BASE_INSET under the seat,
-- in finishes.seat.
-- The detailed family (phase 5c1, A2 A4 A5 A15; finishes {seat, piping, frame, trim}), any seat height:
--   "bar"      a round STOOL_HALF cushion (body, top panel, welts; its Seat the inscribed square, unseen in
--              the panel), a seat pan, a swivel plate on a brass bearing, a turned post of STOOL_POST_SEGS
--              sections narrowing upward with brass collars at its foot, top and footring, a brass footring
--              FOOTRING_IN in from the seat's edge at zSeat - SEAT_Z (the feet hang as from a chair) on
--              spokes, a disc base STOOL_BASE across with a brass rim on brass sabots: about 40 parts;
--   "counter"  a square cushion (body, its top panel the Seat, welts), a seat pan, four splayed legs tapering
--              in STOOL_POST_SEGS sections onto brass sabots, apron rails, stretchers at the footrest height
--              (the front one brass), corner blocks: about 33 parts.
-- opts (detailed kinds only): back (a low backrest on two posts; C8: none in ECLIPSE), footring (bar; default
-- on), swivel (bar: default on; counter: default off), joinery (counter: the finish of through-tenon ends,
-- with wedges, where the stretchers pierce the legs: A3, for wood frames); phase 5c2: stretchers (counter: false
-- for none, or a height above zFloor; default the footrest's height, zSeat - SEAT_Z), wear (the finish of an A6
-- sit-zone panel on the cushion; none without it).
function Furniture.stool(parent, name, cx, cy, yaw, zFloor, zSeat, kind, finishes, opts)
	local m = model(parent, name)
	if kind == "bar" then
		barStool(m, cx, cy, yaw, zFloor, zSeat, finishes, opts or {})
		return m
	elseif kind == "counter" then
		counterStool(m, cx, cy, yaw, zFloor, zSeat, finishes, opts or {})
		return m
	end
	local h = Plan.STOOL_HALF
	local zUnder = zSeat - D.SEAT_T
	Kit.boxAt(m, "Seat", cx, cy, zSeat - D.SEAT_T / 2, 2 * h, 2 * h, D.SEAT_T, yaw, finishes.seat, { className = "Seat" })
	if kind == "post" then
		local b, p = D.STOOL_BASE / 2, D.STOOL_POST / 2
		local zBase = zFloor + D.STOOL_BASE_T
		Kit.box(m, "Base", cx - b, cy - b, zFloor, cx + b, cy + b, zBase, finishes.post)
		Kit.box(m, "Post", cx - p, cy - p, zBase, cx + p, cy + p, zUnder, finishes.post)
	else
		local b = h - D.BASE_INSET
		Kit.box(m, "Base", cx - b, cy - b, zFloor, cx + b, cy + b, zUnder, finishes.seat)
	end
	return m
end

-- Child booster seat (A2) centred on plan (cx, cy), facing plan yaw `yaw`, standing on a chair seat at zBase:
-- a box of four BOOSTER_T boards BOOSTER_W square up to its cushion, the cushion (A5, its top panel the Seat)
-- with its top BOOSTER_H above zBase, a back board BOOSTER_BACK_H above the seat with a padded face, and side
-- rails BOOSTER_ARM_H above it. Finishes f: frame, seat, piping; opts.joinery: the finish of through-tenon
-- ends on the side boards where the back board meets them (A3). About 13 parts (17 with joinery).
function Furniture.booster(parent, name, cx, cy, yaw, zBase, f, opts)
	opts = opts or {}
	local m = model(parent, name)
	local h, t = D.BOOSTER_W / 2, D.BOOSTER_T
	local zSeat = zBase + D.BOOSTER_H
	local zc = zSeat - D.STOOL_CUSHION_H
	for _, b in { { 0, h - t / 2, D.BOOSTER_W, t }, { 0, -h + t / 2, D.BOOSTER_W, t }, { h - t / 2, 0, t, D.BOOSTER_W - 2 * t },
		{ -h + t / 2, 0, t, D.BOOSTER_W - 2 * t } } do
		local x, y = local2(cx, cy, yaw, b[1], b[2])
		Kit.boxAt(m, "BoosterBoard", x, y, (zBase + zc) / 2, b[3], b[4], zc - zBase, yaw, f.frame)
	end
	local inner = D.BOOSTER_W - 2 * t
	local cxs, cys = local2(cx, cy, yaw, 0, t / 2)
	cushion(m, cxs, cys, yaw, inner, inner - t, zc, zSeat, f, true)
	local zb = zSeat + D.BOOSTER_BACK_H
	local bx, by = local2(cx, cy, yaw, 0, -h + t / 2)
	Kit.boxAt(m, "BoosterBack", bx, by, (zc + zb) / 2, D.BOOSTER_W, t, zb - zc, yaw, f.frame)
	local px, py = local2(cx, cy, yaw, 0, -h + t + D.WELT_H / 2)
	Kit.boxAt(m, "BoosterBackPad", px, py, (zSeat + zb) / 2, inner, D.WELT_H, zb - zSeat - t, yaw, f.seat)
	local za = zSeat + D.BOOSTER_ARM_H
	for _, s in { -1, 1 } do
		local x, y = local2(cx, cy, yaw, s * (h - t / 2), 0)
		Kit.boxAt(m, "BoosterRail", x, y, (zc + za) / 2, t, D.BOOSTER_W - 2 * t, za - zc, yaw, f.frame)
		if opts.joinery then
			for _, z in { zSeat, (zSeat + zb) / 2 } do
				local tx, ty = local2(cx, cy, yaw, s * (h + D.TENON / 2), -h + t / 2)
				Kit.boxAt(m, "Tenon", tx, ty, z, D.TENON, t, t, yaw, opts.joinery, { decor = true })
			end
		end
	end
	return m
end

-- Round high-top table `name` centred on plan (cx, cy), its top of radius r at zTop over a floor at zFloor
-- (Fitout.roundTable with the A7 profile, a turned pedestal with brass collars, a spider plate under the
-- top, a disc base with a brass rim on sabots and a brass footring at FOOTREST_Z). Finishes f: field, border,
-- inlay (the top's profile), frame (pedestal and base), trim (collars, footring, rim, sabots). opts.stools:
-- the stools round it, each {x, y, yaw faced}, built as Furniture.stool kind opts.stool.kind with
-- opts.stool.finishes and opts.stool.opts, seats at opts.stool.zSeat. Returns the model (about 40 parts with
-- no stools).
function Furniture.highTop(parent, name, cx, cy, r, zFloor, zTop, f, opts)
	opts = opts or {}
	local Fitout = require(script.Parent.Fitout)
	local m = model(parent, name)
	Fitout.roundTable(m, cx, cy, r, zFloor, zTop, Plan.TABLE_TOP_T, f.frame, nil, {
		top = { field = f.field, border = f.border, inlay = f.inlay }, collar = f.trim, spider = f.frame,
		base = { r = r - D.FOOTRING_IN, trim = f.trim }, footring = { z = zFloor + Plan.FOOTREST_Z, finish = f.trim },
	})
	local s = opts.stool
	for i, q in opts.stools or {} do
		Furniture.stool(m, "Stool_" .. i, q[1], q[2], q[3], zFloor, s.zSeat, s.kind, s.finishes, s.opts)
	end
	return m
end

-- Hood over (cx, cy) on a floor at zFloor, hanging by a rod from zRaft, with its light
-- (HoodLight). detailed (item 7, phase 5c2; same size and light): an inner baffle ring under the diffuser, a
-- filter grille of Grate bars HOOD_FILTER_PITCH apart under it, HOOD_DUCT_SECTIONS telescoping duct sections up
-- the rod's line over half the hood's top to zRaft, each HOOD_DUCT_STEP narrower, with a collar at each joint,
-- all in the HoodAssembly (they move with the hood; only the Rod stretches); and a ceiling canopy at zRaft in
-- `parent` (it stays put).
local function hood(parent, cx, cy, r, zFloor, zRaft, detailed)
	local G = buildNames().GrillTables
	local m = model(parent, G.Hood)
	local z0, z1 = zFloor + Plan.HOOD_Z[1], zFloor + Plan.HOOD_Z[2]
	local o, rIn = D.CSG_OVERRUN, r - D.HOOD_WALL
	local zCavity = z0 + D.HOOD_CAVITY
	local body = Kit.subtract(m, G.HoodBody,
		Kit.cylinder(nil, G.HoodBody, cx, cy, z0 + Plan.HOOD_RING_T, z1, r, P.Hood),
		{ Kit.cylinder(nil, "Cut", cx, cy, z0 - o, zCavity, rIn, P.Hood) }, P.Hood)
	Kit.light(body, G.HoodLight)
	Kit.subtract(m, "HoodRing",
		Kit.cylinder(nil, "HoodRing", cx, cy, z0, z0 + Plan.HOOD_RING_T, r + D.RECESS, P.Brass),
		{ Kit.cylinder(nil, "Cut", cx, cy, z0 - o, z0 + Plan.HOOD_RING_T + o, rIn, P.Brass) }, P.Brass, { decor = true })
	Kit.cylinder(m, "GlowDiffuser", cx, cy, zCavity - D.DIFFUSER_T, zCavity, rIn, P.Glow, { decor = true, CastShadow = false })
	local h = D.ROD / 2
	Kit.box(m, G.Rod, cx - h, cy - h, z1, cx + h, cy + h, zRaft, P.Hood, { decor = true })
	m.PrimaryPart = body
	if detailed then
		local zb = zCavity - D.DIFFUSER_T
		local zf = zb - D.HOOD_BAFFLE_H
		local rb = rIn - D.HOOD_BAFFLE_W
		Kit.subtract(m, "HoodBaffle", Kit.cylinder(nil, "HoodBaffle", cx, cy, zf, zb, rIn, P.Hood),
			{ Kit.cylinder(nil, "Cut", cx, cy, zf - o, zb + o, rb, P.Hood) }, P.Hood, { decor = true })
		local bar = D.GRATE_BAR
		local k = math.floor((rb - bar / 2) / D.HOOD_FILTER_PITCH)
		for i = -k, k do
			local d = i * D.HOOD_FILTER_PITCH
			local len = 2 * math.sqrt(rb ^ 2 - (math.abs(d) + bar / 2) ^ 2)
			Kit.box(m, "HoodFilter", cx - len / 2, cy + d - bar / 2, zf - bar, cx + len / 2, cy + d + bar / 2, zf, P.Grate,
				{ decor = true, CastShadow = false })
		end
		local n = D.HOOD_DUCT_SECTIONS
		local L = (zRaft - z1) / 2 / n
		for i = 1, n do
			local za = z1 + (i - 1) * L
			local rd = D.HOOD_DUCT_R - (i - 1) * D.HOOD_DUCT_STEP
			Kit.cylinder(m, "HoodDuct", cx, cy, za, za + L, rd, P.Hood, { decor = true })
			if i > 1 then
				local rc = D.HOOD_DUCT_R - (i - 2) * D.HOOD_DUCT_STEP + D.COLLAR_D
				Kit.cylinder(m, "HoodDuctCollar", cx, cy, za - D.COLLAR_H / 2, za + D.COLLAR_H / 2, rc, P.Brass, { decor = true })
			end
		end
		Kit.cylinder(parent, "HoodCanopy", cx, cy, zRaft - D.CANOPY_T, zRaft, D.CANOPY_R, P.Hood, { decor = true })
	end
	return m
end
Furniture.hood = hood

-- Terrace vent along the long axis of the table with geometry g (Furniture.tableGeometry) on
-- two posts standing on its top.
local function vent(parent, g, zFloor, ends)
	local G = buildNames().GrillTables
	local m = model(parent, G.Vent)
	local cx, cy, ux, uy = g.cx, g.cy, g.along[1], g.along[2]
	local ventLen, zTop, size = g.ventLen, g.zTop, g.size
	local zv = zFloor + Plan.VENT_Z
	local sx, sy = size(ventLen, Plan.VENT_W)
	m.PrimaryPart = Kit.boxAt(m, "Vent", cx, cy, (zv + D.VENT_BRASS + zv + Plan.VENT_T) / 2, sx, sy, Plan.VENT_T - D.VENT_BRASS, 0, P.Hood)
	sx, sy = size(ventLen - 2 * D.RECESS, Plan.VENT_W - 2 * D.RECESS)
	Kit.boxAt(m, "VentBrass", cx, cy, zv + D.VENT_BRASS / 2, sx, sy, D.VENT_BRASS, 0, P.Brass, { decor = true })
	local at = g.postAt
	for i, s in { -1, 1 } do
		Kit.boxAt(m, G.PostPrefix .. ends[i], cx + ux * s * at, cy + uy * s * at, (zTop + zv) / 2, Plan.VENT_W, Plan.VENT_W,
			zv - zTop, 0, P.Hood)
	end
	return m
end

-- Geometry of a grill table centred on plan (cx, cy) on a floor at zFloor, with opts.rot and
-- opts.seats as Furniture.grillTable takes them; shared by grillTable and the table settings
-- (Build.Props):
--   cx, cy               the table's centre
--   per, length, depth   places per long side; the top's length and depth
--   hoodR, grillR, rIn   hood radius; grill hole (the rim's outer edge) and the rim's inner radius
--   along, size          unit {ux, uy} of the long axis; size(a, b) maps (along, across) sizes to
--                        (plan x, plan y)
--   zU, zTop             the top's underside and its top surface
--   ventLen, postAt      terrace vent length; its posts' offset from the centre along the axis
--   places               per long side s (1: +y, +x when rot; 2: the other) and place i from the
--                        low end of the axis: {side = s, sign = +1 / -1 across, label, a (offset
--                        along the axis), x, y (the chair's centre), yaw (its facing)}
function Furniture.tableGeometry(cx, cy, zFloor, opts)
	local per = (opts.seats or 6) // 2
	local hoodR = per == 3 and Plan.HOOD_R or Plan.HOOD_R_SMALL
	local g = {
		cx = cx,
		cy = cy,
		per = per,
		length = Plan.SEAT_PITCH * per,
		depth = per == 3 and Plan.TABLE_DEPTH or Plan.TABLE_DEPTH_SMALL,
		hoodR = hoodR,
		grillR = hoodR * Plan.GRILL_R,
		along = opts.rot and { 0, 1 } or { 1, 0 },
		zU = zFloor + Plan.TABLE_TOP_Z,
		places = {},
	}
	g.rIn = g.grillR - D.RIM_T
	g.zTop = g.zU + Plan.TABLE_TOP_T
	g.ventLen = g.length - 2 * Plan.VENT_INSET
	g.postAt = g.ventLen / 2 - Plan.VENT_INSET
	local ux, uy = g.along[1], g.along[2]
	function g.size(a, b)
		return ux ~= 0 and a or b, ux ~= 0 and b or a
	end
	local names = opts.rot and { "E", "W" } or { "N", "S" }
	local reach = g.depth / 2 + Plan.CHAIR_GAP + Plan.CHAIR_DEPTH / 2
	for s, sign in { 1, -1 } do
		-- across = +y (or +x when rot) for sign 1; the chair faces back across
		local yaw = opts.rot and (sign > 0 and 90 or -90) or (sign > 0 and 180 or 0)
		for i = 0, per - 1 do
			local a = (i - (per - 1) / 2) * Plan.SEAT_PITCH
			table.insert(g.places, {
				side = s, sign = sign, label = names[s] .. (i + 1), a = a,
				x = cx + ux * a + uy * sign * reach, y = cy + uy * a + ux * sign * reach, yaw = yaw,
			})
		end
	end
	return g
end

-- The grill set into a top with geometry g (Furniture.tableGeometry, or any table with cx, cy, grillR, rIn, zU, zTop,
-- along, size): a flush brass rim round the hole, the Grate pan, the Ember bed EMBER_PIT under the top with its
-- EmberLight, and the Grate bars GRATE_PITCH apart under the top. motion (phase 5c3; off unless given): true or
-- "flicker", the ember bed and its light carry Kit.Motion.FlickerTag; true also gives a smoke ParticleEmitter "Smoke"
-- (the default texture, off as built, tagged Kit.Motion.SmokeTag) rising off the ember bed's top into a hood ("flicker"
-- alone: a terrace grill, under a downdraft vent). The client motion script flickers them and runs the smoke.
-- The floor of the pit a grill's pan stands in (the pan's foot is COPLANAR_SET over it): what stands under the top
-- (a gas cabinet, a pedestal) is cut away to here inside the grill's radius, so nothing meets the pan or the ember
-- bed's faces (brief 22 item 20: the cabinet's top met the ember's).
local function grillPit(g)
	return g.zTop - D.EMBER_PIT - D.EMBER_T - D.PAN_T - D.COPLANAR_SET
end

-- The base under a grill's top, minus the grill's pit (grillPit): `body` (an unparented part) cut by a cylinder of
-- the grill's radius from the pit's floor up through the top's underside.
local function aroundPit(m, name, body, g, finish)
	local o = D.CSG_OVERRUN
	return Kit.subtract(m, name, body, { Kit.cylinder(nil, "Cut", g.cx, g.cy, grillPit(g), g.zU + o, g.grillR, finish) },
		finish)
end

local function grill(m, g, motion)
	local cx, cy, grillR, rIn, size = g.cx, g.cy, g.grillR, g.rIn, g.size
	local ux, uy = g.along[1], g.along[2]
	local zU, zTop = g.zU, g.zTop
	local o = D.CSG_OVERRUN
	local sx, sy
	Kit.subtract(m, "GrillRim",
		Kit.cylinder(nil, "GrillRim", cx, cy, zU, zTop, grillR, Kit.Finish.GrillRim),
		{ Kit.cylinder(nil, "Cut", cx, cy, zU - o, zTop + o, rIn, Kit.Finish.GrillRim) }, Kit.Finish.GrillRim,
		{ decor = true })
	local emberTop = zTop - D.EMBER_PIT
	local emberBot = emberTop - D.EMBER_T
	Kit.cylinder(m, "GrillPan", cx, cy, emberBot - D.PAN_T, emberBot, rIn, P.Grate, { decor = true })
	local ember = Kit.cylinder(m, buildNames().Motion.Ember, cx, cy, emberBot, emberTop, rIn, P.Ember, { decor = true, CastShadow = false })
	local light = Kit.light(ember, "EmberLight")
	if motion then
		ember:AddTag(Kit.Motion.FlickerTag)
		light:AddTag(Kit.Motion.FlickerTag)
	end
	if motion == true then
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "Smoke"
		smoke.EmissionDirection = Enum.NormalId.Right -- a Kit.cylinder's local X is up: it rises off the Right face
		smoke.Enabled = false
		smoke:AddTag(Kit.Motion.SmokeTag)
		smoke.Parent = ember
	end
	local bar = D.GRATE_BAR
	local k = math.floor((rIn - bar / 2) / D.GRATE_PITCH)
	for i = -k, k do
		local d = i * D.GRATE_PITCH
		local len = 2 * math.sqrt(rIn ^ 2 - (math.abs(d) + bar / 2) ^ 2)
		sx, sy = size(len, bar)
		Kit.boxAt(m, "GrateBar", cx + uy * d, cy + ux * d, zTop - D.GRATE_DROP - bar / 2, sx, sy, bar, 0, P.Grate,
			{ decor = true })
	end
end
Furniture.grill = grill

-- A table top sx by sy centred on plan (cx, cy) from zU to zTop in the A7 profile (Fitout.tableTop's layers: an
-- f.border edge band TOP_EDGE_IN in from the edge under the f.border border, an f.inlay brass line TOP_BORDER in, the
-- f.field field), each layer built as the boxes round the plan rect `well` it leaves open (no CSG).
function Furniture.wellTop(m, cx, cy, sx, sy, zU, zTop, well, f)
	local Surfaces = require(script.Parent.Surfaces)
	local zm, st = (zU + zTop) / 2, D.INLAY_STEP
	-- each layer under the field stands back from the well by `back` (a step of COPLANAR_SET per layer), so at the
	-- well's edge only the field's face shows and no two layers share it
	local function layer(name, inset, back, z0, z1, finish, opts)
		local q = { cx - sx / 2 + inset, cy - sy / 2 + inset, cx + sx / 2 - inset, cy + sy / 2 - inset }
		local w = { well[1] - back, well[2] - back, well[3] + back, well[4] + back }
		for _, p in Surfaces.minus(q, { w }) do
			Kit.box(m, name, p[1], p[2], z0, p[3], p[4], z1, finish, opts)
		end
	end
	local cs = D.COPLANAR_SET
	layer("TopEdge", D.TOP_EDGE_IN, 0, zU, zm, f.border)
	layer("TopBorder", 0, 2 * cs, zm, zTop - 2 * st, f.border)
	layer("TopInlay", D.TOP_BORDER, cs, zm, zTop - st, f.inlay, { decor = true })
	layer("TopField", D.TOP_BORDER + D.INLAY_W, 0, zm, zTop, f.field)
end

-- The detailed grill table's top and base (A7, A8, A9, A10; phase 5c2) for geometry g (Furniture.tableGeometry) on
-- zFloor, in place of the plain top and pedestal: the top in the A7 profile (Fitout.tableTop's layers: edge band,
-- border, brass inlay line, field), each layer four boxes round a square well GRILL_WELL_MARGIN beyond the grill
-- hole (no CSG); a stainless well plate filling the square, with the grill's round hole (a union); a Grate ring
-- round the grate; a gas cabinet in place of the pedestal (its footprint), on a brass kick set back KICK_D, with a
-- door and its handle on its high end and a vent strip and two burner knobs with bezels on its low end; a drawer
-- front with a brass pull under each unseated end of the top (A9); and a brass bag hook under the top's long
-- edge at every place (A10). The grill's rim, pan, embers and bars are grillTable's. Finishes f: field, border,
-- inlay, well, cabinet, trim. Returns the well plate. About 49 parts for a 4-seat table.
local function detailTable(m, g, zFloor, f)
	local cx, cy, size = g.cx, g.cy, g.size
	local ux, uy = g.along[1], g.along[2]
	local zU, zTop = g.zU, g.zTop
	local o = D.CSG_OVERRUN
	local sx, sy = size(g.length, g.depth)
	local wh = g.grillR + D.GRILL_WELL_MARGIN
	local well = { cx - wh, cy - wh, cx + wh, cy + wh }
	Furniture.wellTop(m, cx, cy, sx, sy, zU, zTop, well, f)
	local plate = Kit.subtract(m, "WellPlate", Kit.box(nil, "WellPlate", well[1], well[2], zU, well[3], well[4], zTop, f.well),
		{ Kit.cylinder(nil, "Cut", cx, cy, zU - o, zTop + o, g.grillR, f.well) }, f.well)
	local zg = zTop - D.GRATE_DROP
	Kit.subtract(m, "GrateRing", Kit.cylinder(nil, "GrateRing", cx, cy, zg - D.GRATE_BAR, zg, g.rIn, P.Grate),
		{ Kit.cylinder(nil, "Cut", cx, cy, zg - D.GRATE_BAR - o, zg + o, g.rIn - D.GRATE_BAR, P.Grate) }, P.Grate,
		{ decor = true })
	-- the gas cabinet on its kick, as the pedestal's footprint: a (along the axis) by c (across)
	local a, c = Plan.PEDESTAL_W / 2, D.PEDESTAL_D / 2
	local zk = zFloor + D.KICK_H
	local function box(name, a0, a1, c0, c1, z0, z1, finish, opts, loose)
		-- a box from a0 to a1 along the table's axis and c0 to c1 across it (loose: not parented, for a CSG body)
		local x0, y0 = cx + ux * a0 + uy * c0, cy + uy * a0 + ux * c0
		local x1, y1 = cx + ux * a1 + uy * c1, cy + uy * a1 + ux * c1
		return Kit.box(if loose then nil else m, name, x0, y0, z0, x1, y1, z1, finish, opts)
	end
	local k = D.KICK_D
	aroundPit(m, "Cabinet", box("Cabinet", -a, a, -c, c, zk, zU, f.cabinet, nil, true), g, f.cabinet)
	box("CabinetKick", -a + k, a - k, -c + k, c - k, zFloor, zk, f.trim)
	local sw = D.SEAM_W
	box("CabinetDoor", a, a + D.DOOR_T, -c + sw, c - sw, zk + sw, zU - sw, f.cabinet)
	local zh = zU - sw - D.HANDLE_DROP
	box("CabinetHandle", a + D.DOOR_T, a + D.DOOR_T + D.HANDLE_D, -c + D.HANDLE_INSET, c - D.HANDLE_INSET, zh - D.HANDLE_H, zh,
		f.trim, { decor = true })
	box("CabinetVent", -a - D.RECESS, -a, -c + D.HANDLE_INSET, c - D.HANDLE_INSET, zk + sw, zk + sw + D.GLOW_W, P.Grate,
		{ decor = true })
	local zKnob = zU - D.GRILL_KNOB_SET
	for _, s in { -1, 1 } do
		local kc = s * c / 2
		local px, py = cx - ux * a + uy * kc, cy - uy * a + ux * kc
		local ex, ey = px - ux * D.GRILL_KNOB_L, py - uy * D.GRILL_KNOB_L
		Kit.tube(m, "KnobBezel", px, py, zKnob, px - ux * D.DOOR_T, py - uy * D.DOOR_T, zKnob, D.GRILL_KNOB_R + D.COLLAR_D,
			f.trim, { decor = true })
		Kit.tube(m, "Knob", px, py, zKnob, ex, ey, zKnob, D.GRILL_KNOB_R, f.cabinet, { decor = true })
	end
	-- the drawer fronts under the unseated ends, and their pulls
	local e = g.length / 2 - D.TOP_EDGE_IN
	local dc = g.depth / 2 - D.GRILL_DRAWER_INSET
	local zd = zU - D.GRILL_DRAWER_H
	for _, s in { -1, 1 } do
		local a0, a1 = s * (e - D.GRILL_DRAWER_D), s * e
		-- its top COPLANAR_SET under the cabinet's
		box("Drawer", math.min(a0, a1), math.max(a0, a1), -dc, dc, zd, zU - D.COPLANAR_SET, f.border)
		local zp = (zd + zU) / 2
		box("DrawerPull", s > 0 and e or -e - D.HANDLE_D, s > 0 and e + D.HANDLE_D or -e, -dc / 2, dc / 2, zp - D.HANDLE_H / 2,
			zp + D.HANDLE_H / 2, f.trim, { decor = true })
	end
	-- a bag hook under the long edge at each place: a plate under the top, a prong down from it
	local hw = D.BAG_HOOK_W / 2
	local hc = g.depth / 2 - D.TOP_EDGE_IN - D.BAG_HOOK_W
	for _, p in g.places do
		local cc = p.sign * hc
		box("BagHookPlate", p.a - hw, p.a + hw, cc - hw, cc + hw, zU - D.BRASS_LINE_D, zU, f.trim, { decor = true })
		local t = D.FOOTRING_R
		box("BagHook", p.a - t, p.a + t, cc - t, cc + t, zU - D.BAG_HOOK_DROP, zU - D.BRASS_LINE_D, f.trim, { decor = true })
	end
	return plate
end

-- Grill table centred on plan (cx, cy) on a floor at zFloor (geometry from
-- Furniture.tableGeometry). opts:
--   rot           long axis north-south (default east-west)
--   seats         6 (12 x 6 top, HOOD_R) or 4 (8 x 5 top, HOOD_R_SMALL); default 6
--   sides         {high, low}: what seats the +y (+x when rot) and -y (-x) long sides: true for
--                 chairs, false for none, or a function(model, label, x, y, yaw) called for each
--                 place in place of a chair (label e.g. "N1", (x, y) the chair's centre, yaw its
--                 facing), to seat it with something the caller builds into the table's model
--   cover         "hood" (hangs from zRaft) or "vent"
--   zRaft         hood rod top
--   seatResponse  add the seating-response script (Build.SeatResponse)
--   chairFinish   the chairs' finish (default Oak)
-- phase 5c2 (each off unless given):
--   chairKind     the chairs' kind (Furniture.chair: "korean", "korean_arm"), with chairF their finishes
--   detail        the detailed table (detailTable above) with these finishes
--   hood          "detailed": the detailed hood (hood above)
-- phase 5c3 (off unless given):
--   motion        the grill's ember flicker and smoke: true, or "flicker" for the flicker alone (grill above)
function Furniture.grillTable(folder, name, cx, cy, zFloor, opts)
	local m, flush = Kit.chunk(name)
	local g = Furniture.tableGeometry(cx, cy, zFloor, opts)
	local length, depth, grillR, rIn, size = g.length, g.depth, g.grillR, g.rIn, g.size
	local ux, uy = g.along[1], g.along[2]
	local zU, zTop = g.zU, g.zTop
	local o = D.CSG_OVERRUN
	-- top with the grill hole, pedestal (or the detailed top and base), rim, pan, embers, grate
	local sx, sy = size(length, depth)
	if opts.detail then
		m.PrimaryPart = detailTable(m, g, zFloor, opts.detail)
	else
		m.PrimaryPart = Kit.subtract(m, "Top",
			Kit.boxAt(nil, "Top", cx, cy, (zU + zTop) / 2, sx, sy, Plan.TABLE_TOP_T, 0, P.BlackStone),
			{ Kit.cylinder(nil, "Cut", cx, cy, zU - o, zTop + o, grillR, P.BlackStone) }, P.BlackStone)
		sx, sy = size(Plan.PEDESTAL_W, D.PEDESTAL_D)
		aroundPit(m, "Pedestal", Kit.boxAt(nil, "Pedestal", cx, cy, (zFloor + zU) / 2, sx, sy, zU - zFloor, 0, P.BlackStone),
			g, P.BlackStone)
	end
	grill(m, g, opts.motion)
	-- chairs (or the caller's seats) at the places along both long sides
	local sides = opts.sides or { true, true }
	for _, p in g.places do
		local seat = sides[p.side]
		if type(seat) == "function" then
			seat(m, p.label, p.x, p.y, p.yaw)
		elseif seat then
			Furniture.chair(m, "Chair_" .. p.label, p.x, p.y, p.yaw, zFloor, zFloor + Plan.SEAT_Z, zTop, opts.chairFinish,
				opts.chairKind, opts.chairF)
		end
	end
	if opts.cover == "hood" then
		hood(m, cx, cy, g.hoodR, zFloor, opts.zRaft, opts.hood == "detailed")
	else
		vent(m, g, zFloor, opts.rot and { "S", "N" } or { "W", "E" })
	end
	if opts.seatResponse then
		Furniture.seatResponse(m, g)
	end
	return flush(folder)
end

-- The seating-response script (Build.SeatResponse) in model m, enabled: it moves m's HoodAssembly while any Seat in m
-- is occupied (a grill table's, or the soban's with its floor cushions), and raises the grill's sizzle. The grill's
-- geometry g (Furniture.tableGeometry) gives its top's centre, which m carries as SizzleAt for Build.sizzle.
function Furniture.seatResponse(m, g)
	local N = buildNames()
	m:SetAttribute(N.GrillTables.SizzleAt, Kit.world(g.cx, g.cy, g.zTop))
	local s = script.Parent[N.Templates.SeatResponse]:Clone()
	s.Enabled = true
	s.Parent = m
	return s
end

-- Cabana: CABANA square centred on plan (cx, cy), posts from the slab zSlab up to an
-- oak band whose top is CABANA above the floor zFloor, a fabric canopy under the band,
-- and pleated drapes on the sides listed in `drapes` ("W", "E") from DRAPE_HEM above
-- the ground zGround up to the canopy.
function Furniture.cabana(folder, name, cx, cy, zSlab, zFloor, zGround, drapes)
	local m, flush = Kit.chunk(name)
	local half, post = Plan.CABANA / 2, D.POST
	local x0, y0, x1, y1 = cx - half, cy - half, cx + half, cy + half
	local zTop = zFloor + Plan.CABANA
	local zBand = zTop - Plan.CABANA_BAND
	for _, c in { { x0, y0 }, { x1 - post, y0 }, { x0, y1 - post }, { x1 - post, y1 - post } } do
		Kit.box(m, "Post", c[1], c[2], zSlab, c[1] + post, c[2] + post, zBand, P.Oak)
	end
	Kit.box(m, "BandS", x0, y0, zBand, x1, y0 + post, zTop, P.Oak)
	Kit.box(m, "BandN", x0, y1 - post, zBand, x1, y1, zTop, P.Oak)
	Kit.box(m, "BandW", x0, y0 + post, zBand, x0 + post, y1 - post, zTop, P.Oak)
	Kit.box(m, "BandE", x1 - post, y0 + post, zBand, x1, y1 - post, zTop, P.Oak)
	local fabric = { decor = true, CastShadow = true }
	local zCanopy = zBand - D.FABRIC_T
	Kit.box(m, "Canopy", x0 + post, y0 + post, zCanopy, x1 - post, y1 - post, zBand, P.Fabric, fabric)
	local zHem = zGround + D.DRAPE_HEM
	for _, side in drapes do
		local x = side == "W" and x0 + post / 2 or x1 - post / 2
		local inward = side == "W" and 1 or -1
		local i, y = 0, y0 + post
		while y + D.PLEAT_W <= y1 - post do
			Kit.boxAt(m, "Drape" .. side, x + inward * (i % 2) * D.PLEAT_STEP, y + D.PLEAT_W / 2, (zHem + zCanopy) / 2,
				D.FABRIC_T, D.PLEAT_W, zCanopy - zHem, 0, P.Fabric, fabric)
			i += 1
			y += D.PLEAT_W
		end
	end
	return flush(folder)
end

return Furniture
