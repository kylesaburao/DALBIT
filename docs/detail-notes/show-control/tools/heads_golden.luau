-- Golden cases for ECLIPSE's moving heads, from the code's own maths (brief 41 item 10 part B).
-- Plain luau (no Roblox types): a tiny Vector3 / yaw-CFrame shim in doubles. Roblox's Vector3 and CFrame are float32,
-- so compare against these with a tolerance (~1e-5 rad, ~1e-4 stud).
-- Repo: /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b1-41 (read only). Every formula below cites its source line.

local TURN = 2 * math.pi

---------------------------------------------------------------- values (copied; source cited)
-- Kit.Detail (studio/build/Kit.luau)
local CLAMP_T, HANG_BOLT_L = 0.08, 0.15 -- 1830, 1834
local HEAD_BASE_H, HEAD_BEARING_H = 0.4, 0.1 -- 1840, 1842
local HEAD_YOKE_T, HEAD_ARM_W, HEAD_ARM_H = 0.15, 0.5, 1 -- 1843-1845
local HEAD_BODY_H, HEAD_BODY_D, HEAD_SNOUT_H = 0.9, 0.8, 0.2 -- 1848, 1847, 1851
local HEAD_SNOUT_R, HEAD_BEZEL, HEAD_LENS_R, HEAD_LENS_T = 0.38, 0.05, 0.3, 0.05 -- 1850, 1852-1854
local HEAD_FIN_H = 0.1 -- 1857
local HEAD_PAN_SPEED, HEAD_TILT_SPEED, HEAD_SPEED_MIN, HEAD_TILT_MAX = 120, 90, 0.3, 85 -- 1863-1866
local HEAD_EASE = 0.25 -- 1891
local HALO_LIFT = 0.1 -- 1926
local HALO_FLOODS = { 22.5, 157.5, 202.5, 337.5 } -- 1875
local HEAD_VIP_HEADS, HEAD_VIP_REACH = 2, 0.9 -- 1876, 1878
local HEAD_RANGE = 60 -- Kit.Light.ClubHead.Range, 488
local MOMENT_PAN_SPEED, MOMENT_ACCEL = 360, 1800 -- Kit.ClubLife.Rave.Cones, 6783, 6786
local MOMENT_SPEED = MOMENT_PAN_SPEED / HEAD_PAN_SPEED -- 7082
-- Plan (studio/build/Plan.luau)
local CLUB_RIG_MIN_Z = 11.0 -- 121
local HALO_INNER = { 195.0, 170.0, 8, 8 } -- 228
local HALO_INNER_HEADS = { 45, 135, 225, 315 } -- 230
local HALO_OUTER = { 195.0, 170.0, 15, 30 } -- 232
local HALO_OUTER_HEADS = { 0, 90, 180, 270 } -- 234
local DANCE, DANCE_STEP, PIT_DEPTH, Z_LOWER = { 176, 134, 214, 206 }, 3, 2, 0 -- 173, 174, 359, 569
local VIP_LEDGE, VIP_RISE = { 166, 82, 206, 126 }, 1 -- 514, 523
local Y0 = 0 -- Kit.Y0, Kit.luau 17

-- derived as Kit derives them (Kit.luau 2333-2346)
local belowAxis = HEAD_BODY_H / 2 + HEAD_SNOUT_H
local HEAD_SWING = math.max(math.sqrt((HEAD_SNOUT_R + HEAD_BEZEL) ^ 2 + belowAxis ^ 2),
	math.sqrt(HEAD_LENS_R ^ 2 + (belowAxis + HEAD_LENS_T) ^ 2),
	math.sqrt((HEAD_BODY_D / 2) ^ 2 + (HEAD_BODY_H / 2 + HEAD_FIN_H) ^ 2))
local HEAD_HANG = CLAMP_T + HANG_BOLT_L + HEAD_BASE_H + HEAD_BEARING_H + HEAD_YOKE_T + HEAD_ARM_H - HEAD_ARM_W / 2
	+ HEAD_SWING
local HALO_Z = CLUB_RIG_MIN_Z + HEAD_HANG + HALO_LIFT

---------------------------------------------------------------- shim
local function v3(x, y, z) return { X = x, Y = y, Z = z } end
local function sub(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
local function add(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
local function mul(a, s) return v3(a.X * s, a.Y * s, a.Z * s) end
local function mag(a) return math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z) end
local function unit(a) return mul(a, 1 / mag(a)) end
-- 3x3 rotations as rows; Roblox CFrame.Angles conventions (right-handed, X then Y then Z for Angles(x,y,z))
local function mat(r) return r end
local function Rx(a) local c, s = math.cos(a), math.sin(a) return mat({ { 1, 0, 0 }, { 0, c, -s }, { 0, s, c } }) end
local function Ry(a) local c, s = math.cos(a), math.sin(a) return mat({ { c, 0, s }, { 0, 1, 0 }, { -s, 0, c } }) end
local function Rz(a) local c, s = math.cos(a), math.sin(a) return mat({ { c, -s, 0 }, { s, c, 0 }, { 0, 0, 1 } }) end
local function mm(A, B)
	local C = {}
	for i = 1, 3 do
		C[i] = {}
		for j = 1, 3 do
			C[i][j] = A[i][1] * B[1][j] + A[i][2] * B[2][j] + A[i][3] * B[3][j]
		end
	end
	return C
end
local function mv(A, v)
	return v3(A[1][1] * v.X + A[1][2] * v.Y + A[1][3] * v.Z, A[2][1] * v.X + A[2][2] * v.Y + A[2][3] * v.Z,
		A[3][1] * v.X + A[3][2] * v.Y + A[3][3] * v.Z)
end
local function mtv(A, v) -- A^T v: CFrame:VectorToObjectSpace
	return v3(A[1][1] * v.X + A[2][1] * v.Y + A[3][1] * v.Z, A[1][2] * v.X + A[2][2] * v.Y + A[3][2] * v.Z,
		A[1][3] * v.X + A[2][3] * v.Y + A[3][3] * v.Z)
end

---------------------------------------------------------------- build (Kit / Club / Build.init)
local function world(x, y, z) return v3(x, Y0 + z, -y) end -- Kit.luau 19-21
local function toward(x, y, tx, ty) return math.deg(math.atan2(ty - y, tx - x)) end -- Club.luau 56-58
local function oval(o, th) -- Club.luau 291-293
	return o[1] + o[3] * math.cos(th), o[2] + o[4] * math.sin(th), toward(0, 0, -o[3] * math.sin(th), o[4] * math.cos(th))
end
-- Club.movingHead (Club.luau 159-215) with ringMount (275-286): local heights in the head's frame cf
local zTop = -CLAMP_T - HANG_BOLT_L -- ringMount 282
local zY = zTop - HEAD_BASE_H - HEAD_BEARING_H -- 177, 181
local zAxis = zY - HEAD_YOKE_T - HEAD_ARM_H + HEAD_ARM_W / 2 -- 186-187
-- the lens's beam in the tilt frame: post(...) = at(..) * DOWN, DOWN = Angles(0,0,-TURN/4) (Club.luau 33, 88), light
-- Face Right = lens local +X (Kit.Light.ClubHead, ClubRig 172)
local DOWN = Rz(-TURN / 4)
local LENS_AIM = mv(DOWN, v3(1, 0, 0))

local heads = {}
local function addHead(o, deg)
	local x, y, yaw = oval(o, math.rad(deg))
	local n = #heads + 1
	local base = world(x, y, HALO_Z)
	local R = Ry(math.rad(yaw)) -- Kit.yaw (Kit.luau 25-27)
	heads[n] = { name = "Head_" .. n, deg = deg, x = x, y = y, yaw = yaw, R = R,
		panPos = add(base, v3(0, zY, 0)), origin = add(base, v3(0, zAxis, 0)) }
end
-- Club.halo order (Club.luau 401-476): outer ring heads, inner ring heads, then every ring's floods (outer only)
for _, deg in HALO_OUTER_HEADS do addHead(HALO_OUTER, deg) end
for _, deg in HALO_INNER_HEADS do addHead(HALO_INNER, deg) end
for _, deg in HALO_FLOODS do addHead(HALO_OUTER, deg) end

-- the pit and VIP boxes (Build/init.luau 3693-3697)
local inner = { DANCE[1] + DANCE_STEP, DANCE[2] + DANCE_STEP, DANCE[3] - DANCE_STEP, DANCE[4] - DANCE_STEP }
local function box(r, z)
	local a, b = world(r[1], r[2], z), world(r[3], r[4], z)
	return v3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z)), v3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
end
local zL = Z_LOWER
local pitMin, pitMax = box(inner, zL - PIT_DEPTH)
local vipMin, vipMax = box(VIP_LEDGE, Z_LOWER + VIP_RISE)
-- vipReach (Build/init.luau 3528-3551)
local function vipReach(origin, lo, hi, range)
	local up = origin.Y - lo.Y
	assert(range > up)
	local r = math.sqrt(range * range - up * up)
	local best, bestArea
	for _, axes in { { "X", "Z" }, { "Z", "X" } } do
		local k, o = axes[1], axes[2]
		local k0, k1 = math.max(lo[k], origin[k] - r), math.min(hi[k], origin[k] + r)
		local far = math.max(math.abs(k0 - origin[k]), math.abs(k1 - origin[k]))
		local reach = math.sqrt(math.max(r * r - far * far, 0))
		local o0, o1 = math.max(lo[o], origin[o] - reach), math.min(hi[o], origin[o] + reach)
		local area = (k1 - k0) * (o1 - o0)
		if k1 > k0 and o1 > o0 and not (bestArea and bestArea >= area) then
			local b0, b1 = { Y = lo.Y }, { Y = hi.Y }
			b0[k], b1[k], b0[o], b1[o] = k0, k1, o0, o1
			best, bestArea = { v3(b0.X, b0.Y, b0.Z), v3(b1.X, b1.Y, b1.Z) }, area
		end
	end
	return best[1], best[2]
end
-- the VIP heads (Build/init.luau 3702-3722): ring heads only (not floods), nearest the ledge's middle, ties to lower deg
local vipMidX, vipMidY = (VIP_LEDGE[1] + VIP_LEDGE[3]) / 2, (VIP_LEDGE[2] + VIP_LEDGE[4]) / 2
local near = {}
for _, ring in { { HALO_OUTER, HALO_OUTER_HEADS }, { HALO_INNER, HALO_INNER_HEADS } } do
	for _, deg in ring[2] do
		local x, y = oval(ring[1], math.rad(deg))
		table.insert(near, { n = #near + 1, deg = deg, d = math.sqrt((x - vipMidX) ^ 2 + (y - vipMidY) ^ 2) })
	end
end
table.sort(near, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.deg < q.deg end)
for k = 1, HEAD_VIP_HEADS do
	local h = heads[near[k].n]
	h.vipLo, h.vipHi = vipReach(h.origin, vipMin, vipMax, HEAD_RANGE * HEAD_VIP_REACH)
end

---------------------------------------------------------------- ClubRig's maths (studio/build/Build/ClubRig.client.luau)
local panSpeed, tiltSpeed, tiltMax = math.rad(HEAD_PAN_SPEED), math.rad(HEAD_TILT_SPEED), math.rad(HEAD_TILT_MAX) -- 119-120
local function wrap(x) return (x + TURN / 2) % TURN - TURN / 2 end -- 330-332

-- inverse: target -> (phi, theta), from current (cur.phi, cur.theta); ClubRig 597-610
local function aim(h, target, vip, cur)
	local out = {}
	local reach = sub(target, h.origin) -- 597
	local flat = v3(reach.X, 0, reach.Z) -- 598
	local reachFlat = math.sqrt(math.max(HEAD_RANGE * HEAD_RANGE - reach.Y * reach.Y, 0)) -- 599
	out.rangeClamped = false
	if not vip and mag(flat) > reachFlat then -- 600-602
		target = add(add(h.origin, v3(0, reach.Y, 0)), mul(unit(flat), reachFlat))
		out.rangeClamped = true
	end
	out.target = target
	local d = mtv(h.R, sub(target, h.origin)) -- 603: e.panRest:VectorToObjectSpace
	local phi = math.atan2(-d.X, -d.Z) -- 604
	local raw = math.atan2(math.sqrt(d.X * d.X + d.Z * d.Z), -d.Y)
	local theta = math.min(raw, tiltMax) -- 605
	out.tiltClamped = raw > tiltMax
	local phi2 = wrap(phi + TURN / 2) -- 607
	out.mirrored = false
	if math.abs(wrap(phi2 - cur.phi)) + math.abs(-theta - cur.theta) < math.abs(wrap(phi - cur.phi)) + math.abs(theta - cur.theta) then -- 608
		phi, theta = phi2, -theta -- 609
		out.mirrored = true
	end
	out.phi, out.theta = phi, theta
	return out
end

-- forward: the lens's beam in world, built as ClubRig poses the parts (626-627): panCF = panRest * Angles(0, phi, 0);
-- tiltCF = panCF * tiltOff * Angles(theta, 0, 0); tiltOff is a pure translation (both pivots share cf's rotation,
-- Club.luau 183, 195); the lens's rotation relative to the tilt pivot is DOWN, its beam its local +X (Face Right)
local function forward(h, phi, theta)
	local Rt = mm(mm(h.R, Ry(phi)), Rx(theta))
	return mv(Rt, LENS_AIM)
end

-- one frame of ClubRig's ease under the speed cap (579, 611, 615-616)
local function easeStep(phi0, theta0, phi, theta, dt, speed)
	local ease = 1 - math.exp(-dt / HEAD_EASE) -- 579
	local vp, vt = panSpeed * speed * dt, tiltSpeed * speed * dt -- 611
	local p = wrap(phi0 + math.clamp(wrap(phi - phi0) * ease, -vp, vp)) -- 615
	local t = theta0 + math.clamp((theta - theta0) * ease, -vt, vt) -- 616
	return p, t, ease, vp, vt
end

-- RaveMoments.slew (studio/club/client/RaveMoments.luau 229-240)
local function slew(err, vel, maxRate, accel, dt)
	if dt <= 0 then return 0, vel end
	local want = math.sign(err) * math.min(maxRate, math.sqrt(2 * accel * math.abs(err)), math.abs(err) / dt)
	vel += math.clamp(want - vel, -accel * dt, accel * dt)
	local step = vel * dt
	if err * step >= 0 and math.abs(step) >= math.abs(err) then return err, vel end
	return step, vel
end

---------------------------------------------------------------- output
local function f(x) return string.format("%.9f", x) end
local function fv(v) return string.format("(%.6f, %.6f, %.6f)", v.X, v.Y, v.Z) end

print(string.format("HEAD_SWING=%.9f HEAD_HANG=%.9f HALO_Z=%.9f zY=%.4f zAxis=%.4f", HEAD_SWING, HEAD_HANG, HALO_Z, zY, zAxis))
print("check origin.Y = CLUB_RIG_MIN_Z + HALO_LIFT + HEAD_SWING:", f(heads[1].origin.Y), f(CLUB_RIG_MIN_Z + HALO_LIFT + HEAD_SWING))
print("pitMin", fv(pitMin), "pitMax", fv(pitMax), "vipMin", fv(vipMin), "vipMax", fv(vipMax))
print("LENS_AIM in tilt frame", fv(LENS_AIM))
print("\n## manifest")
for _, h in heads do
	print(string.format("%s deg=%.1f plan=(%.6f, %.6f) yaw=%.6f panPivot=%s origin(tilt axis)=%s%s", h.name, h.deg, h.x, h.y,
		h.yaw, fv(h.panPos), fv(h.origin), h.vipLo and (" VipLo=" .. fv(h.vipLo) .. " VipHi=" .. fv(h.vipHi)) or ""))
end

print("\n## sign probes (Head_1, yaw 90)")
for _, q in { { 0, 0 }, { 0, 0.1 }, { 0.1, 0.1 } } do
	print(string.format("phi=%.1f theta=%.1f beam=%s", q[1], q[2], fv(forward(heads[1], q[1], q[2]))))
end
for _, n in { 3, 5 } do
	print(string.format("%s yaw=%.1f phi=0 theta=0.1 beam=%s", heads[n].name, heads[n].yaw, fv(forward(heads[n], 0, 0.1))))
end

local cases = {}
local h1, h4, h5 = heads[1], heads[4], heads[5]
local pitC = v3((pitMin.X + pitMax.X) / 2, pitMin.Y, (pitMin.Z + pitMax.Z) / 2)
table.insert(cases, { "A pit centre", h1, pitC, false, { phi = 0, theta = 0 } })
table.insert(cases, { "B mirror (cur phi=pi)", h1, pitC, false, { phi = math.pi, theta = 0 } })
table.insert(cases, { "C directly below", h1, v3(h1.origin.X, pitMin.Y, h1.origin.Z), false, { phi = 0, theta = 0 } })
local Cp = v3(h1.origin.X - 2, pitMin.Y, h1.origin.Z) -- 2 studs world -X of under the head
table.insert(cases, { "D1 2 studs one side of below", h1, Cp, false, { phi = 0, theta = 0 } })
table.insert(cases, { "E past HeadRange (pit level, 70 studs +X)", h1, v3(h1.origin.X + 70, pitMin.Y, h1.origin.Z), false, { phi = 0, theta = 0 } })
table.insert(cases, { "F tiltMax (level target, 20 studs)", h4, v3(h4.origin.X + 20, h4.origin.Y, h4.origin.Z), false, { phi = 0, theta = 0 } })
table.insert(cases, { "G VIP box middle (vip, no range clamp)", h4, mul(add(h4.vipLo, h4.vipHi), 0.5), true, { phi = 0, theta = 0 } })
table.insert(cases, { "H yawed inner head to pit corner", h5, pitMin, false, { phi = 0, theta = 0 } })
print("\n## inverse cases")
local results = {}
for _, c in cases do
	local r = aim(c[2], c[3], c[4], c[5])
	results[c[1]] = r
	local beam = forward(c[2], r.phi, r.theta)
	local want = unit(sub(r.target, c[2].origin))
	local res = mag(sub(beam, want))
	print(string.format("%s | %s origin=%s target=%s vip=%s cur=(%s,%s) -> phi=%s (%.6f deg) theta=%s (%.6f deg) mirrored=%s range=%s tiltMax=%s aimTarget=%s beam=%s |beam-unit(reach)|=%.3e",
		c[1], c[2].name, fv(c[2].origin), fv(c[3]), tostring(c[4]), f(c[5].phi), f(c[5].theta), f(r.phi), math.deg(r.phi), f(r.theta),
		math.deg(r.theta), tostring(r.mirrored), tostring(r.rangeClamped), tostring(r.tiltClamped), fv(r.target), fv(beam), res))
end
-- D2: the same distance the other side, from D1's result: the mirror holds the pan and drives tilt through zero
do
	local d1 = results["D1 2 studs one side of below"]
	local tgt = v3(h1.origin.X + 2, pitMin.Y, h1.origin.Z)
	local r = aim(h1, tgt, false, { phi = d1.phi, theta = d1.theta })
	local beam = forward(h1, r.phi, r.theta)
	print(string.format("D2 2 studs the other side, cur=D1 | target=%s cur=(%s,%s) -> phi=%s (%.6f deg) theta=%s (%.6f deg) mirrored=%s beam=%s |res|=%.3e",
		fv(tgt), f(d1.phi), f(d1.theta), f(r.phi), math.deg(r.phi), f(r.theta), math.deg(r.theta), tostring(r.mirrored), fv(beam),
		mag(sub(beam, unit(sub(tgt, h1.origin))))))
	-- and without the mirror's memory (cur = 0,0)
	local r0 = aim(h1, tgt, false, { phi = 0, theta = 0 })
	print(string.format("D2' same target cur=(0,0) -> phi=%s theta=%s mirrored=%s", f(r0.phi), f(r0.theta), tostring(r0.mirrored)))
end

print("\n## ease under the speed cap")
local A = results["A pit centre"]
for _, s in { { 1 / 60, 1 }, { 1 / 60, HEAD_SPEED_MIN }, { 0.5, 1 } } do
	local p, t, ease, vp, vt = easeStep(0, 0, A.phi, A.theta, s[1], s[2])
	print(string.format("cur=(0,0) target=(%s,%s) dt=%s speed=%s ease=%s vp=%s vt=%s -> next=(%s,%s)", f(A.phi), f(A.theta), f(s[1]),
		f(s[2]), f(ease), f(vp), f(vt), f(p), f(t)))
end
do -- a pan step across the wrap
	local p, t = easeStep(3.0, 0.2, -3.0, 0.25, 1 / 60, 1)
	print(string.format("wrap: cur=(3.0,0.2) target=(-3.0,0.25) dt=1/60 speed=1 -> next=(%s,%s)", f(p), f(t)))
end

print("\n## slew (moments)")
local maxPan, maxTilt, accel = panSpeed * MOMENT_SPEED, tiltSpeed * MOMENT_SPEED, math.rad(MOMENT_ACCEL)
print("maxPan", f(maxPan), "maxTilt", f(maxTilt), "accel", f(accel))
for _, q in { { 1.0, 0, maxPan, 1 / 60 }, { 1.0, 3.0, maxPan, 1 / 60 }, { 0.01, 1.0, maxPan, 1 / 60 }, { -0.5, 0, maxTilt, 1 / 60 } } do
	local step, vel = slew(q[1], q[2], q[3], accel, q[4])
	print(string.format("err=%s vel=%s maxRate=%s accel=%s dt=%s -> step=%s vel=%s", f(q[1]), f(q[2]), f(q[3]), f(accel), f(q[4]), f(step), f(vel)))
end
