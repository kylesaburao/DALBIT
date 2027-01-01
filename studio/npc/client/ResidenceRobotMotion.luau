--!strict
-- Footprints and work poses in upper GUST metres. The drive has a fixed
-- reach, with three sliding sections on the pond skimmer. Only an actual
-- streamed target supplies the surface under a tool. Tests in
-- studio/npc/tests/residence_robot.luau.
local M = require("./DataCentreRobotMotion")
type Leg = typeof(require(game.ReplicatedStorage.DalbitShared.ResidenceStaff).rounds[1].route[1])
export type Pose = { u: number, v: number, yaw: number }
export type Task = "Skim" | "Dust" | "Dial" | "Valve"
export type Target = { depth: number, height: number }
export type Clock = { at: number, last: number, speed: number, stop: number? }
export type Stroke = {
	length: number,
	pitch: number,
	depth: number,
	height: number,
	shoulder: number,
	elbow: number,
	wrist: number,
	focus: number,
}
local Motion = {}
local function ease(x: number): number
	return (1 - math.cos(math.pi * math.clamp(x, 0, 1))) / 2
end

local function blend(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function between(leg: Leg, at: number): Pose
	local a, b = leg.a, leg.b
	local t = math.clamp(at / leg.count, 0, 1)
	return { u = blend(a.u, b.u, t), v = blend(a.v, b.v, t), yaw = blend(a.yaw, b.yaw, t) }
end

-- Ease only the first and final half-stride. Each planted foot stays at
-- the same station in world space until the opposite heel is down.
function Motion.gait(leg: Leg, t: number): (Pose, Pose, Pose, number, number)
	local endAt = leg.count
	local at = t * endAt
	local edge = math.min(at, endAt - at)
	if edge < 0.5 then
		local eased = edge * ease(edge * 2)
		at = if at < 0.5 then eased else endAt - eased
	end
	local step = math.min(math.floor(at), endAt - 1)
	local phase = at - step
	local side = if step % 2 == 0 then -1 else 1
	local lift = M.Lift * math.sin(math.pi * phase) ^ 2
	local dx, dv = leg.b.u - leg.a.u, leg.b.v - leg.a.v
	local lateral = dx * math.cos(leg.a.yaw) + dv * math.sin(leg.a.yaw)
	if math.abs(lateral) > 0.01 then
		-- Lead with the foot on the travel side, then bring its mate
		-- level. A passing stride here would cross the two boots.
		local first = step - step % 2
		local support = if side < 0 then first else first + 2
		local leading = -side * math.sign(lateral)
		return between(leg, at), between(leg, support), between(leg, first + 2 * ease(phase)), leading, lift
	end
	local planted = between(leg, step + 0.5)
	local a = if step < 2 then 0 else step - 0.5
	local b = if step + 2 >= endAt then endAt else step + 1.5
	-- The first stance begins at home. The last stance finishes there.
	if step == 0 or step == endAt - 1 then
		planted = if step == 0 then leg.a else leg.b
	end
	local swing = between(leg, blend(a, b, ease(phase)))
	return between(leg, at), planted, swing, side, lift
end

-- Metres from the avatar edge to the waist axis. An extended tool
-- needs the same room on first sight as during an observed stroke.
function Motion.clearance(leg: Leg?): number
	return if leg and leg.task then 1.36 else 0.62
end

-- Reserve one stride to set the raised boot down. Inside the hard
-- limit an unexpected arrival stops the rig immediately.
local BRAKE = 0.42
local RECOVERY = 1.15
local MAX_STEP = 0.12
function Motion.advance(clock: Clock, leg: Leg, t: number, now: number, gap: number)
	local dt = math.max(0, now - clock.last)
	clock.last = now
	local limit = Motion.clearance(leg)
	if gap <= limit then
		clock.stop = clock.at
	elseif gap <= limit + BRAKE and leg.count > 0 then
		if not clock.stop then
			local step = t * leg.count
			clock.stop = clock.at + (math.ceil(step) - step) * leg.time / leg.count
		end
	else
		clock.stop = nil
	end
	if clock.stop then
		local remaining = clock.stop - clock.at
		clock.speed = math.min(1, math.sqrt(math.max(0, remaining) * 6))
		clock.at = math.min(clock.stop, clock.at + math.min(dt, MAX_STEP) * clock.speed)
	else
		local late = now - dt - clock.at > 1e-5 or clock.speed < 1
		local speed = if late then RECOVERY else 1
		clock.speed = math.min(speed, clock.speed + math.min(dt, MAX_STEP) * 2.5)
		local step = if late or gap < math.huge then math.min(dt, MAX_STEP) else dt
		clock.at = math.min(now, clock.at + step * clock.speed)
	end
end

local LENGTH = table.freeze({ Skim = 0.60, Dust = 0.695, Dial = 0.35, Valve = 0.35 })
Motion.Length = LENGTH
Motion.Extended = 1.17

local function tip(job: Task, t: number, surface: Target?): (number, number, number, number, number)
	local skim, dust = job == "Skim", job == "Dust"
	local length = LENGTH[job]
	local d = if skim then 0.31 else 0.265
	local h = if skim then 0.42 elseif dust then 0.33 else 0.64
	local pitch = if dust then 0.02 else 0.11
	if surface == nil then
		return d, h, pitch, length, 0
	end
	local edge = math.min(t, 1 - t)
	local extend = ease(edge / 0.2)
	local sweep = math.clamp((t - 0.2) / 0.6, 0, 1)
	local y, z = surface.height, surface.depth
	local angle = if job == "Dial" then math.pi / 2 else 0.92
	if skim then
		-- Draw the submerged mesh towards the bank, lift and return above the surface.
		local cycle = (sweep * 2) % 1
		local pull = ease(cycle / 0.61) - ease((cycle - 0.66) / 0.34)
		z += 0.38 - 0.235 * pull
		y += 0.17 - 0.179 * (ease(cycle / 0.17) - ease((cycle - 0.47) / 0.15))
		angle = 0.74 - 0.17 * pull
		length = blend(length, Motion.Extended, extend)
	elseif dust then
		local stroke = (1 - math.cos(sweep * 6 * math.pi)) / 2
		z += 0.067 + 0.174 * stroke
		y += 0.13 * (1 - ease((edge - 0.2) / 0.05))
		angle = 0.48 + 0.18 * stroke
	else
		-- Stop on the pivot, withdraw the transducer to read, then verify.
		z -= 0.065 * math.sin(sweep * math.pi) ^ 4
	end
	return blend(d, z, extend), blend(h, y, extend), blend(pitch, angle, extend), length, ease(edge / 0.12)
end

function Motion.work(job: Task, t: number, surface: Target?): Stroke
	local d, h, pitch, length, focus = tip(job, t, surface)
	local x = d - length * math.sin(pitch)
	local y = M.Shoulder - h - length * math.cos(pitch)
	local a, b = M.Upper, M.Fore
	local elbow = math.acos(math.clamp((x * x + y * y - a * a - b * b) / (2 * a * b), -1, 1))
	local shoulder = math.atan2(x, y) - math.atan2(b * math.sin(elbow), a + b * math.cos(elbow))
	return {
		depth = d,
		height = h,
		pitch = pitch,
		length = length,
		shoulder = shoulder,
		elbow = elbow,
		wrist = pitch - shoulder - elbow,
		focus = focus,
	}
end

return table.freeze(Motion)
