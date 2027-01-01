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

-- A pair of steps carries an eighth turn. Phase both sides of a
-- waypoint together so the waist turns fastest as it passes the corner.
local function turns(d: number): number
	if math.abs(d) < 0.001 then
		return 0
	end
	return 2 * math.max(1, math.round(math.abs(d) / (math.pi / 4)))
end

local function heading(leg: Leg, at: number, entry: number, exit: number): number
	local course = leg.heading
	if at < entry then
		local t = at / entry
		return blend(leg.a.yaw, course, if leg.launch then ease(t) else math.sin(t * math.pi / 2))
	elseif at > exit then
		local t = (leg.count - at) / (leg.count - exit)
		return blend(leg.b.yaw, course, if leg.arrive then ease(t) else math.sin(t * math.pi / 2))
	end
	return course
end

-- Both feet and waist follow the same curve. The derivative of the
-- lateral smoothstep steers the shell through each native waypoint.
local function between(leg: Leg, at: number, entry: number, exit: number): Pose
	local t = at / leg.count
	local yaw = heading(leg, at, entry, exit)
	local u, v = blend(leg.a.u, leg.b.u, t), blend(leg.a.v, leg.b.v, t)
	local arc = if t < 0.5 then leg.into else leg.out
	local edge = math.min(t, 1 - t) * leg.time
	if arc ~= nil and edge < arc.time then
		local w = (1 - edge / arc.time) ^ 2
		return { u = u + arc.u * w, v = v + arc.v * w, yaw = yaw }
	end
	local path = leg.path
	if path == nil then
		return { u = u, v = v, yaw = yaw }
	end
	local i = 1
	while i < #path - 1 and path[i + 1].t < t do
		i += 1
	end
	local a, b = path[i], path[i + 1]
	local f = (t - a.t) / (b.t - a.t)
	local w = f * f * (3 - 2 * f)
	return {
		u = u + blend(a.u, b.u, w),
		v = v + blend(a.v, b.v, w),
		yaw = yaw + math.atan(a.slope * 6 * f * (1 - f)),
	}
end

-- Ease only when leaving or reaching a task or a charging plate. Each
-- planted foot stays at its world station until the opposite heel is down.
function Motion.gait(leg: Leg, t: number): (Pose, Pose, Pose, number, number)
	local endAt = leg.count
	local at = math.clamp(t, 0, 1) * endAt
	if leg.launch and at < 0.5 then
		at *= ease(at * 2)
	elseif leg.arrive and at > endAt - 0.5 then
		local edge = endAt - at
		at = endAt - edge * ease(edge * 2)
	end
	local entry = math.min(endAt, turns(leg.a.yaw - leg.heading))
	local exit = math.max(entry, endAt - turns(leg.b.yaw - leg.heading))
	local step = math.min(math.floor(at), endAt - 1)
	local phase = at - step
	local side = if step % 2 == 0 then -1 else 1
	local lift = M.Lift * math.sin(math.pi * phase) ^ 2
	local dx, dv = leg.b.u - leg.a.u, leg.b.v - leg.a.v
	local first = step - step % 2
	local yaw = heading(leg, first + 1, entry, exit)
	local lateral = dx * math.cos(yaw) + dv * math.sin(yaw)
	local base = between(leg, at, entry, exit)
	if step < entry or step >= exit or math.abs(lateral) > 0.01 then
		-- Lead with the foot on the travel side, then bring its mate
		-- level. A passing stride here would cross the two boots.
		local support = if side < 0 then first else first + 2
		local leading = if lateral > 0 then -side else side
		local swing = between(leg, first + 2 * ease(phase), entry, exit)
		return base, between(leg, support, entry, exit), swing, leading, lift
	end
	local support = if step == entry then entry elseif step == exit - 1 then exit else step + 0.5
	local a = if step < entry + 2 then entry else step - 0.5
	local b = if step + 2 >= exit then exit else step + 1.5
	local swing = between(leg, blend(a, b, ease(phase)), entry, exit)
	return base, between(leg, support, entry, exit), swing, side, lift
end

-- Plan radius about the waist axis for route separation. A working
-- attendant needs room for the extended tool as well as the shell.
function Motion.clearance(leg: Leg): number
	return if leg.task ~= nil then 1.36 else 0.62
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
