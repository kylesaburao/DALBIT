--!strict
-- Which street bodies step aside from a sky car, and where to (brief 69 item 15, "Bump cars, people dodge (Rec)":
-- pedestrians step aside as a sky car comes low, and it can't hit or harm anyone). Pure Luau over plain values: the
-- Streets script passes in the cars (read from Workspace[Kit.SkyCar.Names.CarFolder] once a tick), the bodies' feet and
-- Kit.Streets.SkyCarDodge, and the offline tests (studio/streets/tests/streetdodge.luau) drive it.
--
-- The rule: a car that is moving (its speed at least cfg.StillUnder) threatens the bodies whose feet stand within
-- cfg.LowOver below its Root (the car's soles) and no more than cfg.LowUnder above it, inside its projected
-- footprint: the capsule swept by a circle of the car's footprint radius plus cfg.AsideRoom, from where the car is
-- to where it will be cfg.AheadTime seconds on at its present horizontal velocity. A threatened body steps to the
-- capsule's edge, straight out from its axis on the body's own side first, then on the far side; a spot inside
-- another threatening car's capsule is dropped. A body at the axis steps to the right of the car's travel (to +x for
-- a car with no horizontal travel). A car that is still (parked, landed, hovering in place) orders no one aside;
-- it is a keep-out instead: a walking body whose way (from its feet to the end of the piece it walks) passes within the
-- car's footprint radius plus cfg.PassRoom of a still car whose Root is no more than cfg.StillOver over its feet (under
-- its head) and no more than cfg.LowUnder under them is routed round it without stopping, through one waypoint: where
-- the tangents to that circle from its feet and from its way's end meet, on the side its way passes nearer (to the
-- right of its way when it runs through the centre), so both legs only touch the circle. A body inside the circle
-- steps straight out to its edge; a way whose end is inside it gets no waypoint (nothing to route round to); with
-- several still cars the first the way meets is routed round, and the next pass routes round the next.
-- Sky-car (brief 69) maintains this module until the streets have an owner.
--
--   StreetDodge.band(bodies, cfg) -> (lo, hi)?  -- the Root heights a car must be within to threaten any of bodies (nil
--                                               -- when there are none): the cheap cut before a car is measured
--   StreetDodge.moving(car, cfg) -> boolean     -- whether car moves fast enough to threaten anyone
--   StreetDodge.asides(cars, bodies, cfg) -> { [K]: { Spot } } -- per threatened body (bodies' keys), its spots to step
--                                               -- to, best first; an empty list when every spot is in another capsule
--   StreetDodge.around(cars, from, to, cfg) -> Spot? -- the waypoint round the first still car on the way from body
--                                               -- from to spot to, or nil when no still car is on it
-- A Car's y is its Root's height; x and z are its footprint's centre; v its velocity; r its footprint's radius. A Body
-- is a feet point. Spots are flat (x, z); the caller stands them on the body's floor.
-- ModuleScript at ServerScriptService.DalbitStreets.StreetDodge. Mirror of studio/streets/StreetDodge.luau in the
-- project folder.
local StreetDodge = {}

export type Config = {
	LowOver: number, -- studs: a car's Root this far above a body's feet, at most, threatens it
	LowUnder: number, -- studs: a car's Root this far below a body's feet, at most, threatens it
	AsideRoom: number, -- studs a body stands clear of a car's footprint radius
	AheadTime: number, -- seconds ahead a moving car's footprint is projected
	StillUnder: number, -- studs a second: a car slower than this is still
	StillOver: number, -- studs: a still car's Root this far above a body's feet, at most, is in its way
	PassRoom: number, -- studs a routed body passes clear of a still car's footprint radius
}
export type Car = { x: number, y: number, z: number, vx: number, vy: number, vz: number, r: number }
export type Body = { x: number, y: number, z: number }
export type Spot = { x: number, z: number }

-- a car's capsule in the flat: its axis from (ax, az) to (bx, bz) and its radius
type Capsule = { ax: number, az: number, bx: number, bz: number, rad: number, car: Car }

-- the axis is shorter than this (studs): the car has no horizontal travel to project or step right of
local EPS = 1e-3
-- the two sides a body may step to: its own side of the axis, then the far side
local SIDES = table.freeze({ 1, -1 })

function StreetDodge.band(bodies: { [any]: Body }, cfg: Config): (number?, number?)
	local lo, hi = math.huge, -math.huge
	for _, b in bodies do
		lo = math.min(lo, b.y - cfg.LowUnder)
		hi = math.max(hi, b.y + cfg.LowOver)
	end
	if lo > hi then
		return nil, nil
	end
	return lo, hi
end

function StreetDodge.moving(car: Car, cfg: Config): boolean
	return car.vx * car.vx + car.vy * car.vy + car.vz * car.vz >= cfg.StillUnder * cfg.StillUnder
end

local function capsuleOf(car: Car, cfg: Config): Capsule
	return {
		ax = car.x,
		az = car.z,
		bx = car.x + car.vx * cfg.AheadTime,
		bz = car.z + car.vz * cfg.AheadTime,
		rad = car.r + cfg.AsideRoom,
		car = car,
	}
end

-- the point of c's axis nearest (x, z), and the axis' direction there (unit, or 0, 0 when it has no length)
local function nearest(c: Capsule, x: number, z: number): (number, number, number, number)
	local dx, dz = c.bx - c.ax, c.bz - c.az
	local len2 = dx * dx + dz * dz
	if len2 < EPS * EPS then
		return c.ax, c.az, 0, 0
	end
	local t = math.clamp(((x - c.ax) * dx + (z - c.az) * dz) / len2, 0, 1)
	local len = math.sqrt(len2)
	return c.ax + dx * t, c.az + dz * t, dx / len, dz / len
end

-- how far (x, z) is inside c (positive inside), and the unit direction out from c's axis on its side
local function depth(c: Capsule, x: number, z: number): (number, number, number, number, number)
	local qx, qz, ux, uz = nearest(c, x, z)
	local ox, oz = x - qx, z - qz
	local d = math.sqrt(ox * ox + oz * oz)
	local nx, nz
	if d > EPS then
		nx, nz = ox / d, oz / d
	elseif ux ~= 0 or uz ~= 0 then
		-- the right of the travel, with x east and z south (Roblox's flat axes): (ux, uz) turned a quarter clockwise
		nx, nz = -uz, ux
	else
		nx, nz = 1, 0
	end
	return c.rad - d, qx, qz, nx, nz
end

local function threatens(c: Capsule, b: Body, cfg: Config): boolean
	local dy = c.car.y - b.y
	return dy <= cfg.LowOver and dy >= -cfg.LowUnder
end

local function inside(caps: { Capsule }, b: Body, s: Spot, cfg: Config, skip: Capsule): boolean
	for _, c in caps do
		if c ~= skip and threatens(c, b, cfg) and (depth(c, s.x, s.z)) > 0 then
			return true
		end
	end
	return false
end

function StreetDodge.asides<K>(cars: { Car }, bodies: { [K]: Body }, cfg: Config): { [K]: { Spot } }
	local out: { [K]: { Spot } } = {}
	local caps: { Capsule } = {}
	for _, car in cars do
		if StreetDodge.moving(car, cfg) then
			table.insert(caps, capsuleOf(car, cfg))
		end
	end
	if #caps == 0 then
		return out
	end
	for k, b in bodies do
		-- the capsule the body is deepest inside
		local worst: Capsule?, most, qx, qz, nx, nz = nil, 0, 0, 0, 0, 0
		for _, c in caps do
			if threatens(c, b, cfg) then
				local dep, cx, cz, dx, dz = depth(c, b.x, b.z)
				if dep > most then
					worst, most, qx, qz, nx, nz = c, dep, cx, cz, dx, dz
				end
			end
		end
		if worst ~= nil then
			local spots: { Spot } = {}
			for _, side in SIDES do
				local s = { x = qx + nx * worst.rad * side, z = qz + nz * worst.rad * side }
				if not inside(caps, b, s, cfg, worst) then
					table.insert(spots, s)
				end
			end
			out[k] = spots
		end
	end
	return out
end

-- the unit tangent from (x, z) to the circle (cx, cz, rad) passing it on side (nx, nz): of the two, the one turned
-- further toward that side; nil when (x, z) is not outside the circle
local function tangent(
	x: number,
	z: number,
	cx: number,
	cz: number,
	rad: number,
	nx: number,
	nz: number
): (number?, number?)
	local ax, az = cx - x, cz - z
	local d = math.sqrt(ax * ax + az * az)
	if d <= rad then
		return nil, nil
	end
	local ux, uz = ax / d, az / d
	local sn = rad / d
	local cs = math.sqrt(1 - sn * sn)
	local t1x, t1z = ux * cs - uz * sn, ux * sn + uz * cs
	local t2x, t2z = ux * cs + uz * sn, uz * cs - ux * sn
	if t1x * nx + t1z * nz >= t2x * nx + t2z * nz then
		return t1x, t1z
	end
	return t2x, t2z
end

-- the still car the way from (px, pz) to (gx, gz) meets first within its keep-out, with the way's nearest point to it
local function firstInWay(cars: { Car }, from: Body, gx: number, gz: number, cfg: Config): (Car?, number, number)
	local px, pz = from.x, from.z
	local dx, dz = gx - px, gz - pz
	local len2 = dx * dx + dz * dz
	local first: Car?, firstT, qx, qz = nil, math.huge, 0, 0
	for _, car in cars do
		local dy = car.y - from.y
		if not StreetDodge.moving(car, cfg) and dy <= cfg.StillOver and dy >= -cfg.LowUnder then
			local t = if len2 > EPS * EPS then math.clamp(((car.x - px) * dx + (car.z - pz) * dz) / len2, 0, 1) else 0
			local cx, cz = px + dx * t, pz + dz * t
			local ox, oz = cx - car.x, cz - car.z
			-- within the keep-out by more than EPS: a way along a tangent only touches it
			local rad = car.r + cfg.PassRoom - EPS
			if ox * ox + oz * oz < rad * rad and t < firstT then
				first, firstT, qx, qz = car, t, cx, cz
			end
		end
	end
	return first, qx, qz
end

function StreetDodge.around(cars: { Car }, from: Body, to: Spot, cfg: Config): Spot?
	local car, qx, qz = firstInWay(cars, from, to.x, to.z, cfg)
	if car == nil then
		return nil
	end
	local rad = car.r + cfg.PassRoom
	local gx, gz = to.x, to.z
	if (gx - car.x) * (gx - car.x) + (gz - car.z) * (gz - car.z) <= rad * rad then
		return nil
	end
	-- the side: from the car's centre toward the way's nearest point, else the right of the way
	local nx, nz = qx - car.x, qz - car.z
	local n = math.sqrt(nx * nx + nz * nz)
	if n > EPS then
		nx, nz = nx / n, nz / n
	else
		local wx, wz = gx - from.x, gz - from.z
		local w = math.sqrt(wx * wx + wz * wz)
		nx, nz = -wz / w, wx / w
	end
	local tpx, tpz = tangent(from.x, from.z, car.x, car.z, rad, nx, nz)
	if tpx == nil or tpz == nil then
		-- inside the keep-out: straight out to its edge
		local ox, oz = from.x - car.x, from.z - car.z
		local o = math.sqrt(ox * ox + oz * oz)
		if o > EPS then
			nx, nz = ox / o, oz / o
		end
		return { x = car.x + nx * rad, z = car.z + nz * rad }
	end
	local tgx, tgz = tangent(gx, gz, car.x, car.z, rad, nx, nz)
	if tgx == nil or tgz == nil then
		return nil
	end
	-- where from + s * tp meets to + u * tg; tangents too near parallel to meet near the car fall back to the circle's
	-- edge on the side, from where the next pass routes on
	local cross = tpx * tgz - tpz * tgx
	local s = if math.abs(cross) > EPS then ((gx - from.x) * tgz - (gz - from.z) * tgx) / cross else -1
	if s <= 0 then
		return { x = car.x + nx * rad, z = car.z + nz * rad }
	end
	return { x = from.x + tpx * s, z = from.z + tpz * s }
end

return table.freeze(StreetDodge)
