-- The ground district's car model (phase 5o), pure: where every car of DistrictPlan.CARS is at a
-- server time t, as district_plan.py's car_state (discrete) and car_pose (smooth) compute it. Each
-- loop's lane polyline is resampled as the plan resamples it (TRAFFIC.loops[id].n samples, evenly
-- along its length, numbered from the anchor stop line at sample k0); a car's front sits at
-- s = S(t - delay) - back along it, its front axle MOTION.overhang[1] x len behind the front, its
-- rear axle on the tractrix that trails the front axle at the wheelbase (a table per sample, two laps
-- from a start behind the first sample, built once per loop and wheelbase). Used by Traffic (the
-- parked t = 0 slots), CarMotion (each client) and tests/carmodel.luau. Also the signals' phase schedule
-- (CarModel.signals, CarModel.phase): CarMotion lights the lamps by it, StreetSound beeps the crossings by it.
-- Mirror of studio/context/CarModel.luau in the project folder.
local CarModel = {}
CarModel.__index = CarModel

-- One loop's samples from its exported polyline: xs, ys in anchor order (index 1 is sample k0).
local function resample(L, n, k0)
	local pts = L.points
	local m = #pts
	local seg = table.create(m)
	local total = 0
	for i = 1, m do
		local a, b = pts[i], pts[i % m + 1]
		seg[i] = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		total += seg[i]
	end
	local ds = total / n
	local px, py = table.create(n), table.create(n)
	local i, acc = 1, 0
	for k = 0, n - 1 do
		local s = k * ds
		while i < m and acc + seg[i] < s do
			acc += seg[i]
			i += 1
		end
		local a, b = pts[i], pts[i % m + 1]
		local f = if seg[i] > 0 then (s - acc) / seg[i] else 0
		px[k + 1] = a[1] + (b[1] - a[1]) * f
		py[k + 1] = a[2] + (b[2] - a[2]) * f
	end
	local xs, ys = table.create(n), table.create(n)
	for k = 0, n - 1 do
		local j = (k0 + k) % n + 1
		xs[k + 1], ys[k + 1] = px[j], py[j]
	end
	return xs, ys
end

-- Audio needs only this mapping, without profile resampling or wheel trails.
function CarModel.slots(cars)
	local indices, slots = {}, {}
	for i, c in cars do
		local row = indices[c.loop] or {}
		indices[c.loop] = row
		table.insert(row, i)
		slots[i] = #row
	end
	return indices, slots
end

function CarModel.lookup(indices, loop: string, slot: number): number?
	local row = indices[loop]
	return if row then row[slot] else nil
end

export type Presentation = {
	visible: boolean?,
	lastX: number?,
	lastY: number?,
	lastH: number?,
	lastS: number?,
}

-- Each fleet record owns its last successful body and spoke pose. Always place before reveal.
function CarModel.present(
	car: Presentation,
	visible: boolean,
	place: (Presentation, number, number, number, number) -> (),
	show: (Presentation, boolean) -> (),
	x: number,
	y: number,
	h: number,
	s: number
)
	if visible and (car.visible ~= true or car.lastX ~= x or car.lastY ~= y or car.lastH ~= h or car.lastS ~= s) then
		place(car, x, y, h, s)
		car.lastX, car.lastY, car.lastH, car.lastS = x, y, h, s
	end
	if car.visible ~= visible then
		show(car, visible)
		car.visible = visible
	end
end

-- The model of a DistrictPlan table.
function CarModel.new(plan)
	local self = setmetatable({ plan = plan, loops = {}, cars = {} }, CarModel)
	local OV = plan.MOTION.overhang
	for _, L in plan.LOOPS do
		local T = plan.TRAFFIC.loops[L.id]
		local xs, ys = resample(L, T.n, T.k0)
		local rows = #L.profile
		local t0, s0, v0, a, dur =
			table.create(rows), table.create(rows), table.create(rows), table.create(rows), table.create(rows)
		for i, r in L.profile do
			t0[i], s0[i], v0[i], a[i], dur[i] = r[1], r[2], r[3], r[4], r[5]
		end
		self.loops[L.id] = {
			id = L.id,
			length = L.length,
			period = L.period,
			start = L.start,
			n = T.n,
			ds = L.length / T.n,
			xs = xs,
			ys = ys,
			t0 = t0,
			s0 = s0,
			v0 = v0,
			a = a,
			dur = dur,
			rows = rows,
			trail = {},
		}
	end
	local indices, slots = CarModel.slots(plan.CARS)
	self.indices = indices
	for i, c in plan.CARS do
		local ty = plan.CAR_TYPES[c.type]
		local L = self.loops[c.loop]
		local of = OV[1] * ty.len
		local wb = ty.len * (1 - OV[1] - OV[2])
		self.cars[i] = {
			index = i,
			loop = L,
			type = c.type,
			len = ty.len,
			delay = c.delay,
			back = c.back,
			of = of,
			wb = wb,
			slot = slots[i],
			trail = self:trail(L, wb),
		}
	end
	return self
end

-- The rear-axle table of a loop at a wheelbase: rx, ry per sample (district_plan.py's tractrix).
function CarModel:trail(L, wb)
	local key = string.format("%.2f", wb)
	if L.trail[key] then
		return L.trail[key]
	end
	local xs, ys, n = L.xs, L.ys, L.n
	local hd = math.atan2(ys[2] - ys[n], xs[2] - xs[n])
	local rx, ry = xs[1] - wb * math.cos(hd), ys[1] - wb * math.sin(hd)
	local ox, oy = table.create(n), table.create(n)
	for lap = 1, 2 do
		for i = 1, n do
			local dx, dy = xs[i] - rx, ys[i] - ry
			local d = math.sqrt(dx * dx + dy * dy)
			rx, ry = xs[i] - dx / d * wb, ys[i] - dy / d * wb
			if lap == 2 then
				ox[i], oy[i] = rx, ry
			end
		end
	end
	L.trail[key] = { x = ox, y = oy }
	return L.trail[key]
end

-- The leader's front (unwrapped arc length from the anchor line) at time u.
function CarModel.S(L, u: number): number
	local tau = u - L.start
	local k = math.floor(tau / L.period)
	tau -= k * L.period
	local t0 = L.t0
	local lo, hi = 1, L.rows
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if t0[mid] <= tau then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local dt = math.min(tau - t0[lo], L.dur[lo])
	return k * L.length + L.s0[lo] + L.v0[lo] * dt + L.a[lo] * dt * dt / 2
end

-- Car i at time t: its front point (plan x, y), heading (plan radians, counter-clockwise from +x)
-- and front arc length s. smooth interpolates between path samples (car_pose); otherwise the
-- sample below (car_state). No allocation.
function CarModel:pose(i: number, t: number, smooth: boolean?): (number, number, number, number)
	local c = self.cars[i]
	local L = c.loop
	local s = CarModel.S(L, t - c.delay) - c.back
	local u = ((s - c.of) % L.length) / L.ds
	local k = math.floor(u)
	local f = if smooth then u - k else 0
	k %= L.n
	local k1 = (k + 1) % L.n + 1
	k += 1
	local xs, ys, tx, ty = L.xs, L.ys, c.trail.x, c.trail.y
	local ax, ay = xs[k] + (xs[k1] - xs[k]) * f, ys[k] + (ys[k1] - ys[k]) * f
	local bx, by = tx[k] + (tx[k1] - tx[k]) * f, ty[k] + (ty[k1] - ty[k]) * f
	local h = math.atan2(ay - by, ax - bx)
	return ax + math.cos(h) * c.of, ay + math.sin(h) * c.of, h, s
end

-- The frame of a car whose front is at plan (x, y) heading h (Roblox only: a CFrame): the road under
-- the body's centre, its x along the heading. World X = plan x, world Z = -plan y, world Y = GROUND_Z
-- + the road's height; a plan yaw is a positive turn about world +Y (as Kit.yaw).
function CarModel.frame(plan, x: number, y: number, h: number, len: number)
	local cx, cy = x - math.cos(h) * len / 2, y - math.sin(h) * len / 2
	return CFrame.new(cx, plan.GROUND_Z + plan.GROUND.road_z, -cy) * CFrame.Angles(0, h, 0)
end

-- The signal schedule of a DistrictPlan table: the cycle (seconds), each phase's window by name (start: seconds into
-- the cycle; green and amber: the ends of its green and its amber, seconds from its start; the all-red follows) in
-- SIGNALS.phases' order, and every node's offset (seconds) by id.
function CarModel.signals(plan)
	local phases, acc = {}, 0
	for _, ph in plan.SIGNALS.phases do
		phases[ph.name] = { start = acc, green = ph.green, amber = ph.green + ph.amber }
		acc += ph.green + ph.amber + ph.allred
	end
	local offsets = {}
	for _, nd in plan.NODES do
		offsets[nd.id] = nd.offset
	end
	return { cycle = plan.SIGNALS.cycle, phases = phases, offsets = offsets }
end

-- Phase ph (a CarModel.signals window) at a node of offset `off` at time t: "green", "amber" or "red" (its all-red
-- and the other phases), and the seconds since the phase's start (negative before it in the cycle). No allocation.
function CarModel.phase(sig, off: number, ph, t: number): (string, number)
	local rel = (t - off) % sig.cycle - ph.start
	if rel >= 0 and rel < ph.green then
		return "green", rel
	elseif rel >= ph.green and rel < ph.amber then
		return "amber", rel
	end
	return "red", rel
end

-- The CARS index of a loop's slot (1-based, in CARS order).
function CarModel:index(loop: string, slot: number): number?
	return CarModel.lookup(self.indices, loop, slot)
end

return CarModel
