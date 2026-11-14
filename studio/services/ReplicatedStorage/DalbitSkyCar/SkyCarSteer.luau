--!strict
-- A fleet car steering round a player's car (brief 69 item 17, "Fleet steers around (Rec)"): it eases up or down off
-- its planned flight to pass a piloted car clear, then eases back onto it, so its riders' trip stays smooth. Pure Luau,
-- no Roblox API; Kit.SkyCar comes in as cfg (SkyCarTypes.Config: its SteerRound, LiftTime and DescentTime). The server
-- (SkyCarSteering) decides and publishes each ease; the server's own pose and every client's (SkyCarMotion) add the same
-- offset, by SkyCarSteer.offset at the server clock, to SkyCarPath.pose's height.
-- An Ease is one move of the height offset: from `from` (studs) leaving at `rate` (studs/s) at the server clock `at`, to
-- `to` over SteerRound.PassEase seconds, a cubic Hermite arriving with no speed. Each new ease starts from the curve's height and
-- rate at its own start, so the offset and its speed are continuous across every change (the riders feel no jolt).
--   SkyCarSteer.offset(cur, prev, start, now, cfg) -> (number, number)   the offset (studs) and its rate (studs/s) at
--       now on a flight that started at start: prev's curve until cur.at, cur's after; an ease from before start
--       (an earlier flight's) counts as none, and none gives 0
--   SkyCarSteer.allowed(since, duration, cfg) -> boolean   whether this point of a flight may steer: only in the glide,
--       past the lift's LiftTime, and early enough that an ease back (decided up to two SteerRound.LookEvery later, starting
--       SteerRound.EaseLead after its decision) is done before the descent's DescentTime, so the offset is exactly 0 through the
--       lift, the descent and the touchdown
--   SkyCarSteer.target(samples, count, others, held, cfg) -> number   the offset wanted: the first count samples are
--       the car's planned positions (no offset) SteerRound.LookStep apart from now, with each one's height over the nearer pad;
--       others are the piloted cars, each moved on along its velocity to the sample's time. One is in the way where it
--       is within SteerRound.PassReach flat and SteerRound.PassClear in height of a sample; then the offset passes every such car by
--       SteerRound.PassClear, above or below: the side held already (held's sign), else the nearer; below only where no sample
--       then falls under SteerRound.PassFloor over its pad. Capped at SteerRound.PassMost either way; 0 with none in the way (rejoin)
--   SkyCarSteer.next(cur, prev, start, now, target, cfg) -> Ease?   the ease to publish for target, starting
--       SteerRound.EaseLead after now from the curve there; nil when the current ease's end is within SteerRound.EaseSettle of target
--       (unless target is 0 and it is not: a return to the route always goes out)
-- Types: Ease, Sample, Other.
-- Test: tests/skycar_steer.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarSteer. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSteer.luau.
local SkyCarTypes = require("./SkyCarTypes")

type Config = SkyCarTypes.Config

export type Ease = { at: number, from: number, rate: number, to: number }
-- a planned position (world studs) and its height over the nearer pad (SkyCarPath.Motion.height)
export type Sample = { x: number, y: number, z: number, height: number }
-- a piloted car's position and velocity (world studs and studs/s)
export type Other = { x: number, y: number, z: number, vx: number, vy: number, vz: number }

local SkyCarSteer = {}

-- an ease's offset and rate at now (its from before it starts, its to after it ends)
local function along(e: Ease, now: number, span: number): (number, number)
	local u = if span > 0 then (now - e.at) / span else 1
	if u <= 0 then
		return e.from, e.rate
	elseif u >= 1 then
		return e.to, 0
	end
	local u2, u3 = u * u, u * u * u
	local m = e.rate * span
	local p = (2 * u3 - 3 * u2 + 1) * e.from + (u3 - 2 * u2 + u) * m + (-2 * u3 + 3 * u2) * e.to
	local d = (6 * u2 - 6 * u) * e.from + (3 * u2 - 4 * u + 1) * m + (-6 * u2 + 6 * u) * e.to
	return p, d / span
end

function SkyCarSteer.offset(cur: Ease?, prev: Ease?, start: number, now: number, cfg: Config): (number, number)
	local span = cfg.SteerRound.PassEase
	local hasPrev = prev ~= nil and prev.at >= start
	-- cur from its start, or before it with no earlier ease this flight (its from is then the route's 0)
	if cur ~= nil and cur.at >= start and (now >= cur.at or not hasPrev) then
		return along(cur, now, span)
	end
	if prev ~= nil and hasPrev then
		return along(prev, now, span)
	end
	return 0, 0
end

function SkyCarSteer.allowed(since: number, duration: number, cfg: Config): boolean
	local s = cfg.SteerRound
	return since >= cfg.LiftTime and since + 2 * s.LookEvery + s.EaseLead + s.PassEase <= duration - cfg.DescentTime
end

function SkyCarSteer.target(samples: { Sample }, count: number, others: { Other }, held: number, cfg: Config): number
	local s = cfg.SteerRound
	local up, down, lowest = -math.huge, math.huge, math.huge
	for k = 1, count do
		local p = samples[k]
		local dt = (k - 1) * s.LookStep
		for _, o in others do
			local dx, dz = o.x + o.vx * dt - p.x, o.z + o.vz * dt - p.z
			local oy = o.y + o.vy * dt
			if dx * dx + dz * dz < s.PassReach * s.PassReach and math.abs(oy - p.y) < s.PassClear then
				up = math.max(up, oy + s.PassClear - p.y)
				down = math.min(down, oy - s.PassClear - p.y)
				lowest = math.min(lowest, p.height)
			end
		end
	end
	if up == -math.huge then
		return 0
	end
	local canDown = lowest + down >= s.PassFloor
	local goUp
	if held > 0 or not canDown then
		goUp = true
	elseif held < 0 then
		goUp = false
	else
		goUp = up <= -down
	end
	return math.clamp(if goUp then up else down, -s.PassMost, s.PassMost)
end

function SkyCarSteer.next(cur: Ease?, prev: Ease?, start: number, now: number, target: number, cfg: Config): Ease?
	local s = cfg.SteerRound
	local held = if cur ~= nil and cur.at >= start then cur.to else 0
	if math.abs(target - held) < s.EaseSettle and not (target == 0 and held ~= 0) then
		return nil
	end
	local at = now + s.EaseLead
	local from, rate = SkyCarSteer.offset(cur, prev, start, at, cfg)
	return { at = at, from = from, rate = rate, to = target }
end

return table.freeze(SkyCarSteer)
