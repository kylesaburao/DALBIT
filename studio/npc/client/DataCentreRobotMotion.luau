--!strict
-- Optical inspection in every hall. Dimensions in upper-grid metres, joint turns
-- in radians. The left arm swings in the vertical plane through the comb.
local Motion = {}

export type Arm = { shoulder: number, elbow: number, wrist: number, roll: number, grip: number }
export type Gaze = { yaw: number, pitch: number }
export type Foot = { side: number, yaw: number, lift: number }
export type Step = {
	seconds: number,
	waist: number?,
	gaze: Gaze?,
	arm: Arm?,
	hold: number?,
	foot: Foot?,
	pelvis: number?,
}
export type Target = { depth: number, x: number, height: number }

Motion.RootSize = 0.04
Motion.Waist = 1.045
Motion.Shoulder = 1.415
Motion.Eye = 1.705
Motion.LensOffset = 0.036 -- toward the working side of the cowl
Motion.Upper = 0.335
Motion.Fore = 0.31
Motion.Palm = 0.09
Motion.Finger = 0.06
Motion.Tip = 0.04
Motion.Knuckle = 0.036
Motion.Spacing = 0.024
Motion.PadWidth = 0.021
Motion.Insert = 0.005
Motion.Drawers = table.freeze({ 4, 6 })

local SCAN_GAP = 0.08 -- keep the pads off the strain relief
local TURN = math.rad(18)
local OPEN = math.rad(15)
local CLOSED = math.rad(-5)
local ROLL = math.rad(38)
local READY = table.freeze({
	shoulder = math.rad(-11),
	elbow = math.rad(55),
	wrist = math.rad(-9),
	roll = ROLL,
	grip = OPEN,
})
local TUCK = table.freeze({
	shoulder = math.rad(18),
	elbow = math.rad(100),
	wrist = math.rad(-28),
	roll = ROLL,
	grip = OPEN,
})
local HOME = table.freeze({ yaw = 0, pitch = math.rad(-9) })
local AISLE = -math.pi
local SIDE = table.freeze({ yaw = AISLE / 2, pitch = 0 })
Motion.Lift = 0.055
local PAIRS = 4
Motion.READY = READY
Motion.TUCK = TUCK
Motion.HOME = HOME
Motion.TURN = TURN
Motion.AISLE = AISLE
Motion.OPEN = OPEN
Motion.CLOSED = CLOSED
Motion.ROLL = ROLL
Motion.Tag = "NaraeOpticalInspector"
Motion.Ordinal = "StationNumber"
Motion.Phase = "InspectionPhase"
Motion.Epoch = "InspectionEpoch"
Motion.Combs = table.freeze({ "UpperComb", "LowerComb" })

-- The optic is off-axis. Subtract its angular offset so its ray, rather
-- than the centre of the housing, follows the numbered separator.
function Motion.sight(depth: number, x: number, height: number): Gaze
	local range = math.sqrt(depth ^ 2 + x ^ 2)
	return {
		yaw = math.atan2(x, depth) - math.asin(Motion.LensOffset / range),
		pitch = math.atan2(height - Motion.Eye, math.sqrt(range ^ 2 - Motion.LensOffset ^ 2)),
	}
end

-- Solve for a level palm with the elbow below the shoulder-wrist line.
function Motion.reach(depth: number, height: number): Arm
	local forward = depth - SCAN_GAP - Motion.Palm - Motion.Finger - Motion.Tip
	local rise = height - Motion.Shoulder
	local a, b = Motion.Upper, Motion.Fore
	local elbow = math.acos((forward ^ 2 + rise ^ 2 - a ^ 2 - b ^ 2) / (2 * a * b))
	local shoulder = math.atan2(forward, -rise) - math.atan2(b * math.sin(elbow), a + b * math.cos(elbow))
	return {
		shoulder = shoulder,
		elbow = elbow,
		wrist = math.pi / 2 - shoulder - elbow,
		roll = ROLL,
		grip = OPEN,
	}
end

-- Each foot swings about the centre of the stance on its own bearing.
-- The pelvic yoke bisects the two leg angles. The torso has a separate
-- bearing so the scan stays fixed while the undercarriage catches up.
function Motion.halfTurn(steps: { Step }, from: number, to: number)
	local heading = table.freeze({ yaw = to, pitch = 0 })
	table.insert(steps, { seconds = 0.64, gaze = SIDE })
	table.insert(steps, { seconds = 0.76, waist = SIDE.yaw, gaze = heading })
	table.insert(steps, { seconds = 0.76, waist = to, gaze = heading, hold = 0.35 })
	local lead = math.sign(from - to)
	local delta = (to - from) / PAIRS
	for i = 1, PAIRS do
		local start = from + (i - 1) * delta
		local finish = from + i * delta
		for _, side in { lead, -lead } do
			local pelvis = if side == lead then (start + finish) / 2 else finish
			table.insert(steps, { seconds = 0.13, foot = { side = side, yaw = start, lift = Motion.Lift } })
			table.insert(
				steps,
				{ seconds = 0.24, foot = { side = side, yaw = finish, lift = Motion.Lift }, pelvis = pelvis }
			)
			table.insert(steps, { seconds = 0.13, foot = { side = side, yaw = finish, lift = 0 } })
		end
	end
	steps[#steps].hold = 1.5
end

-- Gaze is relative to the station, so it locks before and during the
-- waist slew. Fold the elbow first on both strokes to clear the loom.
function Motion.read(steps: { Step }, target: Target): number
	local gaze = Motion.sight(target.depth, target.x, target.height)
	local extended = Motion.reach(target.depth, target.height)
	local inspect = table.clone(extended)
	inspect.roll = 0
	inspect.grip = CLOSED
	table.insert(steps, { seconds = 0.55, gaze = gaze, hold = 0.3 })
	table.insert(steps, { seconds = 0.8, waist = 0, gaze = gaze, arm = TUCK })
	table.insert(steps, { seconds = 1.15, arm = extended })
	table.insert(steps, { seconds = 0.55, arm = inspect, hold = 1.7 })
	local grasp = #steps
	table.insert(steps, { seconds = 0.5, arm = extended })
	table.insert(steps, { seconds = 1.1, arm = TUCK })
	table.insert(steps, { seconds = 0.9, waist = TURN, gaze = HOME, arm = READY, hold = 1.2 })
	return grasp
end

function Motion.cycle(targets: { Target }): { Step }
	local steps: { Step } = { { seconds = 0, waist = TURN, gaze = HOME, arm = READY, hold = 1.4 } }
	for _, target in targets do
		Motion.read(steps, target)
	end
	table.insert(steps, { seconds = 0.52, waist = 0, gaze = HOME })
	Motion.halfTurn(steps, 0, AISLE)
	Motion.halfTurn(steps, AISLE, 0)
	table.insert(steps, { seconds = 0.52, waist = TURN, gaze = HOME })
	return steps
end

function Motion.target(shoulderX: number, offset: number, plane: number, height: number): Target
	return { x = shoulderX, depth = offset - plane, height = height }
end

-- Compile sparse keyframes once. Retain references to unchanged joint
-- targets so joining in a hold needs no replay or per-joint track search.
export type Frame = {
	start: number,
	seconds: number,
	finish: number,
	waist: number,
	gaze: Gaze,
	arm: Arm,
	pelvis: number,
	left: Foot,
	right: Foot,
}
function Motion.frames(steps: { Step }): { Frame }
	local frames: { Frame } = {}
	local time = 0
	local waist, gaze, arm, pelvis = TURN, HOME, READY, 0
	local left: Foot = { side = -1, yaw = 0, lift = 0 }
	local right: Foot = { side = 1, yaw = 0, lift = 0 }
	for _, step in steps do
		local foot = step.foot
		if foot ~= nil then
			if foot.side < 0 then
				left = foot
			else
				right = foot
			end
		end
		waist = step.waist or waist
		gaze = step.gaze or gaze
		arm = step.arm or arm
		pelvis = step.pelvis or pelvis
		local finish = time + step.seconds + (step.hold or 0)
		table.insert(frames, {
			start = time,
			seconds = step.seconds,
			finish = finish,
			waist = waist,
			gaze = gaze,
			arm = arm,
			pelvis = pelvis,
			left = left,
			right = right,
		})
		time = finish
	end
	return frames
end

-- The same sine ease drives every moving joint on a stroke. The phase
-- is a fraction of the station's complete work programme.
function Motion.sample(frames: { Frame }, now: number, phase: number): (number, number)
	local length = frames[#frames].finish
	local t = (now + phase * length) % length
	local first, last = 1, #frames
	while first < last do
		local mid = math.floor((first + last) / 2)
		if t < frames[mid].finish then
			last = mid
		else
			first = mid + 1
		end
	end
	local frame = frames[first]
	if t >= frame.start + frame.seconds then
		return first, 1
	end
	return first, (1 - math.cos(math.pi * (t - frame.start) / frame.seconds)) / 2
end

-- Metres from the camera. Reveal the shell across the last six metres
-- of the approach and retain it through the same distance on retreat.
local ENTER = 30
local BAND = 6
function Motion.visibility(distance: number, aboveFloor: number, built: boolean): (boolean, number)
	if aboveFloor < 0 or distance >= ENTER + (if built then BAND else 0) then
		return false, 0
	end
	return true, math.clamp((ENTER - distance) / BAND, 0, 1)
end

return table.freeze(Motion)
