--!strict
-- The coordinated-firing play recipes' precondition (brief 85 round 2, coord.limits): the head limits the client runs
-- against the ones the checkout's Kit gives, since a Play once ran a stale SeoulShowPlan page (the HANMADANG review's
-- finding 7). Pure: the server reads Kit and the client's reply and hands both in.
--   Limits.Inputs   Kit's head inputs: panHalfTurns (Kit.ClubLife.Show.PanHalfTurns), panSpeed, tiltSpeed, accel and
--                   tiltPastDown (Kit.ClubLife.Rave.Cones' MomentPanSpeed, MomentTiltSpeed, MomentAccel, HeadTiltPastDown,
--                   degrees), headPanSpeed, headTiltSpeed, headTiltMax (Kit.Detail's HEAD_*) and momentSpeed (Cones')
--   Limits.inputs(kit) -> Inputs   those inputs read from a Kit table (the server's, the client's, a test's)
--   Limits.stadium(inputs) -> { [string]: number }   SeoulShowPlan.Production.HeadLimits as its generator
--     (studio/context/seoul_production_client.py head_limits) makes it from those inputs: PanMin, PanMax, TiltMin,
--     PanVelocity, TiltVelocity, PanAcceleration, TiltAcceleration. TiltMax is left out: its source is a generator
--     constant, not Kit
--   Limits.eclipse(inputs) -> { [string]: number }   the inputs ECLIPSE's head caps are made from (EclipseManifest's
--     limits), by name, so the client's are compared with Kit's
--   Limits.compare(label, got, want, tolerance) -> Verdict   every field of want present in got and within tolerance;
--     the evidence lists each field's got and want
--   Limits.PageRound   the stadium page's rounding (it writes radians to the thousandth): half its last place
-- Test: tests/playkit_recipe_coord_limits.luau. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCoordLimits.
-- Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLimits.luau.
local Rules = require("./PlayKitRecipeCoordRules")

type Verdict = Rules.Verdict

export type Inputs = {
	panHalfTurns: number,
	panSpeed: number,
	tiltSpeed: number,
	accel: number,
	tiltPastDown: number,
	headPanSpeed: number,
	headTiltSpeed: number,
	headTiltMax: number,
	momentSpeed: number,
}

local QUARTER = math.pi / 2
local MISSING = "missing"

local Limits = {}
Limits.PageRound = 0.0005

function Limits.inputs(kit: any): Inputs
	local cones, detail = kit.ClubLife.Rave.Cones, kit.Detail
	return {
		panHalfTurns = kit.ClubLife.Show.PanHalfTurns,
		panSpeed = cones.MomentPanSpeed,
		tiltSpeed = cones.MomentTiltSpeed,
		accel = cones.MomentAccel,
		tiltPastDown = cones.HeadTiltPastDown,
		headPanSpeed = detail.HEAD_PAN_SPEED,
		headTiltSpeed = detail.HEAD_TILT_SPEED,
		headTiltMax = detail.HEAD_TILT_MAX,
		momentSpeed = cones.MomentSpeed,
	}
end

function Limits.stadium(k: Inputs): { [string]: number }
	local pan = k.panHalfTurns * math.pi
	return {
		PanMin = -pan,
		PanMax = pan,
		TiltMin = -(QUARTER + math.rad(k.tiltPastDown)),
		PanVelocity = math.rad(k.panSpeed),
		TiltVelocity = math.rad(k.tiltSpeed),
		PanAcceleration = math.rad(k.accel),
		TiltAcceleration = math.rad(k.accel),
	}
end

function Limits.eclipse(k: Inputs): { [string]: number }
	return {
		PanHalfTurns = k.panHalfTurns,
		HeadPanSpeed = k.headPanSpeed,
		HeadTiltSpeed = k.headTiltSpeed,
		HeadTiltMax = k.headTiltMax,
		MomentSpeed = k.momentSpeed,
		MomentAccel = k.accel,
	}
end

function Limits.compare(label: string, got: { [string]: any }, want: { [string]: number }, tolerance: number): Verdict
	local names: { string } = {}
	for name in want do
		table.insert(names, name)
	end
	table.sort(names)
	local parts: { string } = {}
	local ok = true
	for _, name in names do
		local value = got[name]
		local same = type(value) == "number" and math.abs(value - want[name]) <= tolerance
		ok = ok and same
		table.insert(
			parts,
			string.format(
				"%s %s%s %.4f",
				name,
				if type(value) == "number" then string.format("%.4f", value) else MISSING,
				if same then " =" else " != Kit's",
				want[name]
			)
		)
	end
	return Rules.verdict(ok, string.format("%s: %s", label, table.concat(parts, "; ")))
end

return table.freeze(Limits)
