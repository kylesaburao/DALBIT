--!strict
-- HandArmRules: where the seated arm reaches (brief 74 item 40, the user: "the arm only moves when it hovers over something
-- that could be picked up or when placing down"). Pure Luau with no Roblox API, so the offline tests drive it. Every
-- point is in the table's frame (HandAim's: studs, y up from the table top); the shoulder is a steady point (the root's
-- shoulder offset, never the leaning arm), and the body (Body) is the arm's length and the shoulder's height over the
-- waist the lean turns about.
--   The arm rests (the hand low over your plate, RestAhead ahead of the shoulder, RestIn toward your middle, RestLift over
-- the top) while the cursor is on nothing usable. Over something usable (an item the hand may take, or holding
-- something a spot that takes it) within reach, the blend eases to 1 over ReachEase and the hand goes to HandAim's
-- point; off it the blend eases back to 0 over RestEase (EaseLeft of the gap left by then, as HandAim's ease). Every
-- point the arm is given lies inside the shoulder's cone (ConeAngle degrees round the forward, dipped ConeDip degrees
-- down); the body leans forward (up to LeanMax degrees at the waist) only as far as the arm needs to reach it, and the
-- point stays within the arm's length of the leant shoulder, so it never stretches or reaches behind. A point no lean
-- brings within the arm's length is out of reach: not usable. The elbow's pole stands PoleOut to
-- the arm's side and PoleDown below the upper torso's centre: the elbow bends down and out, never backwards.
--
--   HandArmRules.armLength(chain, t) -> number                  the chain's length (upper arm, lower arm, half the
--                                                     hand) times ArmLength
--   HandArmRules.leaned(s, body, share, t) -> x, y, z           the shoulder leant share (0..1) of LeanMax at the waist
--   HandArmRules.leanFor(s, body, x, y, z, t) -> share, reachable   the least lean (share of LeanMax, in LEAN_STEPS)
--                                                     that brings the point within the arm's length; 1, false when none
--   HandArmRules.rest(s, side, t) -> x, y, z                     the rest point (side: 1 right hand, -1 left)
--   HandArmRules.clamp(s, x, y, z, reach, t) -> x, y, z          the point inside the cone and within reach of s
--   HandArmRules.ease(blend, usable, dt, t) -> number            the blend's next value, 0..1
--   HandArmRules.point(s, body, side, aim, blend, t) -> x, y, z, share   the arm's target: rest to the aim by the
--                                                     blend, inside the cone and the arm's length; and its lean
--   HandArmRules.pole(side, t) -> x, y, z                        the pole in the upper torso's frame (R15: ahead is -z)
--   HandArmRules.tapHolds(now, tappedAt, t) -> boolean          a phone (no hover): the last tap still holds the reach,
--                                                     TapHold seconds (tappedAt nil: no tap yet)
-- t is Kit.Food.Hand.Seated with Kit.Food.Hand.EaseLeft (Tuning).
-- ModuleScript at ReplicatedStorage.DalbitFood.HandArmRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandArmRules.luau.

local HandArmRules = {}

-- a direction this close to straight behind the cone's axis has no plane to turn in (rounding, not a real side)
local BEHIND = 1e-9
-- the lean's search steps from none to LeanMax (a step of LeanMax / LEAN_STEPS degrees is finer than shows)
local LEAN_STEPS = 12

export type Tuning = {
	RestAhead: number,
	RestIn: number,
	RestLift: number,
	ReachEase: number,
	RestEase: number,
	EaseLeft: number,
	ConeAngle: number,
	ConeDip: number,
	ArmLength: number,
	LeanMax: number,
	PoleOut: number,
	PoleDown: number,
	TapHold: number,
}

-- The shoulder (x, y, z) and the way the seat faces (fx, fz, flat, unit length), in the table's frame.
export type Shoulder = { x: number, y: number, z: number, fx: number, fz: number }

-- The body: the arm's length (armLength's) and the shoulder's height over the waist the lean turns about.
export type Body = { arm: number, lift: number }

-- A point in the table's frame (HandAim's State x, y, z fits it).
export type Point = { x: number, y: number, z: number }

function HandArmRules.armLength(chain: number, t: Tuning): number
	return chain * t.ArmLength
end

function HandArmRules.leaned(s: Shoulder, body: Body, share: number, t: Tuning): (number, number, number)
	local a = math.rad(math.clamp(share, 0, 1) * t.LeanMax)
	local ahead, drop = body.lift * math.sin(a), body.lift * (1 - math.cos(a))
	return s.x + s.fx * ahead, s.y - drop, s.z + s.fz * ahead
end

function HandArmRules.leanFor(s: Shoulder, body: Body, x: number, y: number, z: number, t: Tuning): (number, boolean)
	local r2 = body.arm * body.arm
	for i = 0, LEAN_STEPS do
		local share = i / LEAN_STEPS
		local sx, sy, sz = HandArmRules.leaned(s, body, share, t)
		local dx, dy, dz = x - sx, y - sy, z - sz
		if dx * dx + dy * dy + dz * dz <= r2 then
			return share, true
		end
	end
	return 1, false
end

function HandArmRules.rest(s: Shoulder, side: number, t: Tuning): (number, number, number)
	-- the seat's right on the table top: forward x up (-fz, fx)
	local rx, rz = -s.fz, s.fx
	local inward = -side * t.RestIn
	return s.x + s.fx * t.RestAhead + rx * inward, t.RestLift, s.z + s.fz * t.RestAhead + rz * inward
end

-- the cone's axis: the forward dipped ConeDip down
local function axis(s: Shoulder, t: Tuning): (number, number, number)
	local dip = math.rad(t.ConeDip)
	local c = math.cos(dip)
	return s.fx * c, -math.sin(dip), s.fz * c
end

function HandArmRules.clamp(
	s: Shoulder,
	x: number,
	y: number,
	z: number,
	reach: number,
	t: Tuning
): (number, number, number)
	local dx, dy, dz = x - s.x, y - s.y, z - s.z
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	if len <= 0 then
		return x, y, z
	end
	local ux, uy, uz = dx / len, dy / len, dz / len
	local ax, ay, az = axis(s, t)
	local cosA = math.clamp(ux * ax + uy * ay + uz * az, -1, 1)
	local cone = math.rad(t.ConeAngle)
	local angle = math.acos(cosA)
	if angle > cone then
		-- turn the direction back onto the cone's edge, in the plane of the axis and the direction
		local px, py, pz = ux - ax * cosA, uy - ay * cosA, uz - az * cosA
		local plen = math.sqrt(px * px + py * py + pz * pz)
		if plen <= BEHIND then
			-- straight behind: no plane, so the axis itself
			ux, uy, uz = ax, ay, az
		else
			local c, sn = math.cos(cone), math.sin(cone)
			ux, uy, uz = ax * c + px / plen * sn, ay * c + py / plen * sn, az * c + pz / plen * sn
		end
	end
	local d = math.min(len, reach)
	return s.x + ux * d, s.y + uy * d, s.z + uz * d
end

function HandArmRules.ease(blend: number, usable: boolean, dt: number, t: Tuning): number
	local goal = if usable then 1 else 0
	local time = if usable then t.ReachEase else t.RestEase
	if dt <= 0 then
		return blend
	end
	if time <= 0 then
		return goal
	end
	local a = 1 - t.EaseLeft ^ (dt / time)
	return blend + (goal - blend) * a
end

function HandArmRules.point(
	s: Shoulder,
	body: Body,
	side: number,
	aim: Point,
	blend: number,
	t: Tuning
): (number, number, number, number)
	local rx, ry, rz = HandArmRules.rest(s, side, t)
	local b = math.clamp(blend, 0, 1)
	local x, y, z = rx + (aim.x - rx) * b, ry + (aim.y - ry) * b, rz + (aim.z - rz) * b
	x, y, z = HandArmRules.clamp(s, x, y, z, math.huge, t) -- the cone alone
	local share = HandArmRules.leanFor(s, body, x, y, z, t)
	local lx, ly, lz = HandArmRules.leaned(s, body, share, t)
	local dx, dy, dz = x - lx, y - ly, z - lz
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	if len > body.arm then
		local k = body.arm / len
		x, y, z = lx + dx * k, ly + dy * k, lz + dz * k
	end
	return x, y, z, share
end

function HandArmRules.pole(side: number, t: Tuning): (number, number, number)
	return side * t.PoleOut, -t.PoleDown, 0
end

function HandArmRules.tapHolds(now: number, tappedAt: number?, t: Tuning): boolean
	return tappedAt ~= nil and now - tappedAt <= t.TapHold
end

return table.freeze(HandArmRules)
