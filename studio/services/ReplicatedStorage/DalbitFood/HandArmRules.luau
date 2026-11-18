--!strict
-- HandArmRules: where the seated arm reaches (brief 74 item 40, the user: "the arm only moves when it hovers over something
-- that could be picked up or when placing down"). Pure Luau with no Roblox API, so the offline tests drive it. Every
-- point is in the table's frame (HandAim's: studs, y up from the table top); the shoulder is a steady point (the root's
-- shoulder offset, never the leaning arm), so the lean never moves what counts as in reach.
--   The arm rests (the hand low over your plate, RestAhead ahead of the shoulder, RestIn toward your middle, RestLift over
-- the top) while the cursor is on nothing usable. Over something usable (an item the hand may take, or holding
-- something a spot that takes it) within reach, the blend eases to 1 over ReachEase and the hand goes to HandAim's
-- point; off it the blend eases back to 0 over RestEase (EaseLeft of the gap left by then, as HandAim's ease). Every
-- point the arm is given lies inside the shoulder's cone (ConeAngle degrees round the forward, dipped ConeDip degrees
-- down) and within reach, so it never stretches past its length or reaches behind. The elbow's pole stands PoleOut to
-- the arm's side and PoleDown below the upper torso's centre: the elbow bends down and out, never backwards.
--
--   HandArmRules.reach(chain, factor, lift, leanMax) -> number   studs the hand reaches from the shoulder: the chain's
--                                                     length (upper arm, lower arm, half the hand) times ArmLength, plus
--                                                     the lean's forward shift (lift: the shoulder over the waist)
--   HandArmRules.inReach(s, x, y, z, reach) -> boolean          the point lies within reach of the shoulder
--   HandArmRules.rest(s, side, t) -> x, y, z                     the rest point (side: 1 right hand, -1 left)
--   HandArmRules.clamp(s, x, y, z, reach, t) -> x, y, z          the point inside the cone and within reach
--   HandArmRules.ease(blend, usable, dt, t) -> number            the blend's next value, 0..1
--   HandArmRules.point(s, side, aim, blend, reach, t) -> x, y, z the arm's target: rest to the aim by the blend, clamped
--   HandArmRules.pole(side, t) -> x, y, z                        the pole in the upper torso's frame (R15: ahead is -z)
--   HandArmRules.tapHolds(now, tappedAt, t) -> boolean          a phone (no hover): the last tap still holds the reach,
--                                                     TapHold seconds (tappedAt nil: no tap yet)
-- t is Kit.Food.Hand.Seated with Kit.Food.Hand.EaseLeft (Tuning).
-- ModuleScript at ReplicatedStorage.DalbitFood.HandArmRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandArmRules.luau.

local HandArmRules = {}

-- a direction this close to straight behind the cone's axis has no plane to turn in (rounding, not a real side)
local BEHIND = 1e-9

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
	PoleOut: number,
	PoleDown: number,
	TapHold: number,
}

-- The shoulder (x, y, z) and the way the seat faces (fx, fz, flat, unit length), in the table's frame.
export type Shoulder = { x: number, y: number, z: number, fx: number, fz: number }

-- A point in the table's frame (HandAim's State x, y, z fits it).
export type Point = { x: number, y: number, z: number }

function HandArmRules.reach(chain: number, factor: number, lift: number, leanMax: number): number
	return chain * factor + math.max(0, lift) * math.sin(math.rad(leanMax))
end

function HandArmRules.inReach(s: Shoulder, x: number, y: number, z: number, reach: number): boolean
	local dx, dy, dz = x - s.x, y - s.y, z - s.z
	return dx * dx + dy * dy + dz * dz <= reach * reach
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
	side: number,
	aim: Point,
	blend: number,
	reach: number,
	t: Tuning
): (number, number, number)
	local rx, ry, rz = HandArmRules.rest(s, side, t)
	local b = math.clamp(blend, 0, 1)
	local x, y, z = rx + (aim.x - rx) * b, ry + (aim.y - ry) * b, rz + (aim.z - rz) * b
	return HandArmRules.clamp(s, x, y, z, reach, t)
end

function HandArmRules.pole(side: number, t: Tuning): (number, number, number)
	return side * t.PoleOut, -t.PoleDown, 0
end

function HandArmRules.tapHolds(now: number, tappedAt: number?, t: Tuning): boolean
	return tappedAt ~= nil and now - tappedAt <= t.TapHold
end

return table.freeze(HandArmRules)
