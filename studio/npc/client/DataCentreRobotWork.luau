--!strict
-- Compile one repeatable inspection programme per station. The clock can
-- enter anywhere in the ring without replaying a random stream. Each job
-- starts and finishes with both soles planted and the arm in READY.
local Motion = require("./DataCentreRobotMotion")
local Work = {}

type Steps = { Motion.Step }
type Target = Motion.Target
type Job = (Target, Target) -> Steps

local function ready(): Steps
	return { { seconds = 0, waist = Motion.TURN, gaze = Motion.HOME, arm = Motion.READY } }
end

local function look(steps: Steps, target: Target, travel: number, dwell: number)
	local gaze = Motion.sight(target.depth, target.x, target.height)
	table.insert(steps, { seconds = travel, gaze = gaze, hold = dwell })
end

local function centre(a: Target, b: Target): Target
	return { depth = (a.depth + b.depth) / 2, x = (a.x + b.x) / 2, height = (a.height + b.height) / 2 }
end

local function release(steps: Steps)
	table.insert(steps, { seconds = 0.65, gaze = Motion.HOME, hold = 0.7 })
end

-- The intermediate comb is an optical target only. The head stops on
-- each separator on the outward pass and sweeps back for a second look.
local function raster(a: Target, b: Target): Steps
	local steps = ready()
	look(steps, a, 0.55, 1.1)
	look(steps, centre(a, b), 0.92, 0.85)
	look(steps, b, 0.92, 1.6)
	look(steps, a, 0.74, 0.6)
	release(steps)
	return steps
end

-- Square the torso under an already locked sensor. Back away from
-- the second tag before releasing the lock, without raising the hand.
local function compare(a: Target, b: Target): Steps
	local steps = ready()
	look(steps, a, 0.6, 0.28)
	table.insert(steps, { seconds = 0.85, waist = 0, gaze = steps[#steps].gaze, hold = 1.5 })
	look(steps, b, 1.45, 1.25)
	table.insert(steps, { seconds = 0.85, waist = Motion.TURN, gaze = steps[#steps].gaze, hold = 0.42 })
	release(steps)
	return steps
end

local function spot(a: Target, b: Target): Steps
	local steps = ready()
	look(steps, a, 0.6, 0.9)
	look(steps, centre(a, b), 0.42, 0.5)
	Motion.read(steps, b)
	return steps
end

local function serial(a: Target, b: Target): Steps
	local steps = ready()
	Motion.read(steps, a)
	Motion.read(steps, b)
	return steps
end

local function mismatch(a: Target, b: Target): Steps
	local steps = ready()
	Motion.read(steps, a)
	look(steps, b, 0.48, 1.45)
	Motion.read(steps, a)
	return steps
end

-- A short first reading triggers a second exposure. Reuse the exact
-- open/close stroke at full reach before folding the elbow.
local function pulse(a: Target, b: Target): Steps
	local steps = ready()
	local grasp = Motion.read(steps, a)
	local confirm = table.clone(steps[grasp])
	steps[grasp].hold = 0.42
	table.insert(steps, grasp + 1, table.clone(steps[grasp + 1]))
	table.insert(steps, grasp + 2, confirm)
	look(steps, b, 0.58, 0.95)
	release(steps)
	return steps
end

local function trace(a: Target, b: Target): Steps
	local steps = ready()
	Motion.read(steps, a)
	look(steps, centre(a, b), 0.65, 1.15)
	look(steps, b, 0.45, 0.65)
	look(steps, a, 1.2, 1.05)
	release(steps)
	return steps
end

local function reacquire(a: Target, b: Target): Steps
	local steps = Motion.cycle({ a })
	look(steps, b, 0.58, 0.85)
	Motion.read(steps, a)
	return steps
end

-- Alternate a complete two-tag audit with a hands-down aisle watch.
local function patrol(a: Target, b: Target): Steps
	if a.height > b.height then
		return Motion.cycle({ a, b })
	end
	local steps = Motion.cycle({})
	look(steps, a, 0.75, 1.35)
	look(steps, b, 1.35, 1.15)
	release(steps)
	return steps
end

local RACK_JOBS: { Job } = table.freeze({ raster, compare, spot, serial, mismatch, pulse, trace })
local MODULUS = 2147483647 -- Park-Miller prime
local DWELL_VARIATION = 0.2 -- vary exposure by up to a fifth, keeping the short pulse distinct

function Work.make(targets: { Target }, ordinal: number): Steps
	local jobs = table.clone(RACK_JOBS)
	-- Local Park-Miller sequence so rebuilding one station cannot disturb
	-- any other inspector or the game's random stream.
	local seed = ordinal
	for i = #jobs, 2, -1 do
		seed = (seed * 48271) % MODULUS
		local j = 1 + seed % i
		jobs[i], jobs[j] = jobs[j], jobs[i]
	end

	-- Space out aisle turns with two banks of rack work. Reverse each
	-- odd bank on the refill so the most recent work stays out of play,
	-- including at the loop seam. The odd round length flips the first
	-- comb for every job as attention alternates across the whole ring.
	local steps: Steps = {}
	local a, b = targets[1], targets[2]
	if ordinal % 2 == 0 then
		a, b = b, a
	end
	local function append(job: Job)
		local batch = job(a, b)
		table.move(batch, 1, #batch, #steps + 1, steps)
		a, b = b, a
	end
	local middle = (#jobs + 1) / 2
	for _, direction in { 1, -1 } do
		for i = 1, middle - 1 do
			append(jobs[if direction == 1 then i else middle - i])
		end
		append(reacquire)
		append(jobs[middle])
		for i = 1, middle - 1 do
			append(jobs[if direction == 1 then middle + i else #jobs + 1 - i])
		end
		append(patrol)
	end
	-- Give each inspector a different loop period without changing the
	-- travel of a joint or the timing of a planted-foot turn.
	local exposure = 1 + DWELL_VARIATION * (2 * seed / MODULUS - 1)
	for _, step in steps do
		if step.arm ~= nil and step.arm.grip == Motion.CLOSED and step.hold ~= nil then
			step.hold *= exposure
		end
	end
	return steps
end

return table.freeze(Work)
