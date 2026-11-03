--!strict
-- ECLIPSE's 12 moving heads and today's ClubRig scan values, for baselinegolden.luau (not a suite). Copied, not read:
-- the test runs as plain luau (no Kit text) and b1's EclipseManifest is not on this branch. Sources:
--   - heads, pit and VIP boxes, inverse cases: b1-41:docs/detail-notes/show-control/tools/heads_golden.out (ClubRig's
--     maths in doubles from the Build's Plan and Kit values; six places for positions, nine for angles);
--   - kit: studio/build/Kit.luau Kit.Detail (HEAD_PAN_SPEED 1863 to HEAD_VIP_PERIOD 1870, MOTION_SMOOTH 1888,
--     HEAD_EASE 1891) and b1-41's Kit.ClubLife.Show (AlternateDuty, AlternateBlend = HEAD_EASE, PanHalfTurns) and
--     Kit.ClubLife.Rave.Cones (MomentSpeed = MomentPanSpeed / HEAD_PAN_SPEED, MomentAccel), the values b1's
--     EclipseManifest and EclipseShow read.
-- Each head: its build number n (ClubRig's sorted rank, so its scan phase is (n - 1) / #heads), its tilt axis (the aim
-- origin) and its mount's plan yaw in degrees; vip names its VipLo..VipHi box. Each case: ClubRig's inverse from
-- current pose (phi, theta) to (phi, theta) for a target, with whether today's range or tilt clamp moved it.
export type V = { x: number, y: number, z: number }
export type Head = { n: number, name: string, origin: V, yaw: number, vipLo: V?, vipHi: V? }
export type Case = {
	name: string,
	head: number,
	target: V,
	vip: boolean,
	phi: number,
	theta: number,
	clamped: boolean,
}

local AXIS_Y = 11.879358711

local function v(x: number, y: number, z: number): V
	return { x = x, y = y, z = z }
end

local heads: { Head } = {
	{ n = 1, name = "Head_1", origin = v(210, AXIS_Y, -170), yaw = 90 },
	{ n = 2, name = "Head_2", origin = v(195, AXIS_Y, -200), yaw = 180 },
	{ n = 3, name = "Head_3", origin = v(180, AXIS_Y, -170), yaw = -90 },
	{
		n = 4,
		name = "Head_4",
		origin = v(195, AXIS_Y, -140),
		yaw = 0,
		vipLo = v(166, 1, -126),
		vipHi = v(206, 1, -95.766081),
	},
	{ n = 5, name = "Head_5", origin = v(200.656854, AXIS_Y, -175.656854), yaw = 135 },
	{ n = 6, name = "Head_6", origin = v(189.343146, AXIS_Y, -175.656854), yaw = -135 },
	{
		n = 7,
		name = "Head_7",
		origin = v(189.343146, AXIS_Y, -164.343146),
		yaw = -45,
		vipLo = v(166, 1, -126),
		vipHi = v(206, 1, -116.880138),
	},
	{ n = 8, name = "Head_8", origin = v(200.656854, AXIS_Y, -164.343146), yaw = 45 },
	{ n = 9, name = "Head_9", origin = v(208.858193, AXIS_Y, -181.480503), yaw = 101.700920 },
	{ n = 10, name = "Head_10", origin = v(181.141807, AXIS_Y, -181.480503), yaw = -101.700920 },
	{ n = 11, name = "Head_11", origin = v(181.141807, AXIS_Y, -158.519497), yaw = -78.299080 },
	{ n = 12, name = "Head_12", origin = v(208.858193, AXIS_Y, -158.519497), yaw = 78.299080 },
}

local cases: { Case } = {
	{
		name = "A pit centre",
		head = 1,
		target = v(195, -2, -170),
		vip = false,
		phi = 0,
		theta = 0.824182935,
		clamped = false,
	},
	{
		name = "B mirror",
		head = 1,
		target = v(195, -2, -170),
		vip = false,
		phi = -3.141592654,
		theta = -0.824182935,
		clamped = false,
	},
	{
		name = "D1 beside the nadir",
		head = 1,
		target = v(208, -2, -170),
		vip = false,
		phi = 0,
		theta = 0.143113742,
		clamped = false,
	},
	{
		name = "D2 the other side",
		head = 1,
		target = v(212, -2, -170),
		vip = false,
		phi = 0,
		theta = -0.143113742,
		clamped = false,
	},
	{
		name = "E past HeadRange",
		head = 1,
		target = v(280, -2, -170),
		vip = false,
		phi = 0,
		theta = -1.337359344,
		clamped = true,
	},
	{
		name = "F past tiltMax",
		head = 4,
		target = v(215, AXIS_Y, -140),
		vip = false,
		phi = -1.570796327,
		theta = 1.483529864,
		clamped = true,
	},
	{
		name = "G VIP box middle",
		head = 4,
		target = v(186, 1, -110.883041),
		vip = true,
		phi = -0.299782734,
		theta = -1.227917605,
		clamped = false,
	},
	{
		name = "H yawed inner head to the pit corner",
		head = 5,
		target = v(179, -2, -203),
		vip = false,
		phi = 1.455266321,
		theta = -1.192094007,
		clamped = false,
	},
}

return table.freeze({
	heads = heads,
	cases = cases,
	pitMin = v(179, -2, -203),
	pitMax = v(211, -2, -137),
	kit = table.freeze({
		HEAD_PAN_SPEED = 120,
		HEAD_TILT_SPEED = 90,
		HEAD_SPEED_MIN = 0.3,
		HEAD_TILT_MAX = 85,
		HEAD_SCAN_PERIOD = 7,
		HEAD_SCAN_RATIO = 1.5,
		HEAD_SPREAD_MIN = 0.4,
		HEAD_VIP_PERIOD = 16,
		MOTION_SMOOTH = 1.5,
		HEAD_EASE = 0.25,
		HEAD_RANGE = 60,
		ALTERNATE_DUTY = 0.5,
		PAN_HALF_TURNS = 3,
		MOMENT_SPEED = 3,
		MOMENT_ACCEL = 1800,
	}),
})
