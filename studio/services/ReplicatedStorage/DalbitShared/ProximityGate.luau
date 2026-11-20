--!strict
-- ProximityGate: the decision a per-frame client script makes about whether its work can be seen, so a system far from
-- the camera costs a clock check instead of a frame. Pure Luau with no Roblox API (numbers in, numbers out), so the
-- offline tests drive it with plain tables. The caller measures (the camera's distance to its subject) and applies the
-- answer; each value (range, margin, interval) is the caller's Kit.ClientGate entry.
--
--   ProximityGate.boxDistance(x, y, z, hx, hy, hz) -> number
--       the distance from the point (x, y, z), given in the box's own frame (its centre the origin), to the box whose
--       half sizes are hx, hy, hz; 0 on or inside it
--   ProximityGate.decide(active, distance, range, hysteresis) -> boolean
--       whether the subject is active now: it wakes at distance <= range, sleeps only beyond range + hysteresis, and
--       keeps its state in between; no distance (not measurable yet) is active, so an unknown never hides anything
--   ProximityGate.due(now, last, interval) -> boolean
--       whether interval seconds have passed from last to now
--   ProximityGate.new(range, hysteresis, interval) -> Gate
--       a gate that starts active and measures on its first step
--   ProximityGate.step(gate, dt, measure) -> (boolean, boolean)
--       advances gate by dt seconds; once each interval it calls measure() (a distance, or nil when it can't say) and
--       decides. Returns whether the subject is active and whether that changed in this step
-- State: each Gate is its caller's own record (active, elapsed, and the three values); the module holds none.
-- Test: studio/services/ReplicatedStorage/DalbitShared/tests/proximitygate.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.ProximityGate. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/ProximityGate.luau.

export type Gate = {
	active: boolean,
	elapsed: number,
	range: number,
	hysteresis: number,
	interval: number,
}

local ProximityGate = {}

-- how far a coordinate lies outside the interval -half..half: 0 inside it
local function outside(v: number, half: number): number
	return math.max(math.abs(v) - half, 0)
end

function ProximityGate.boxDistance(x: number, y: number, z: number, hx: number, hy: number, hz: number): number
	local dx, dy, dz = outside(x, hx), outside(y, hy), outside(z, hz)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function ProximityGate.decide(active: boolean, distance: number?, range: number, hysteresis: number): boolean
	if distance == nil or distance <= range then
		return true
	end
	if distance > range + hysteresis then
		return false
	end
	return active
end

function ProximityGate.due(now: number, last: number, interval: number): boolean
	return now - last >= interval
end

function ProximityGate.new(range: number, hysteresis: number, interval: number): Gate
	-- elapsed starts at a full interval, so the first step measures
	return { active = true, elapsed = interval, range = range, hysteresis = hysteresis, interval = interval }
end

function ProximityGate.step(gate: Gate, dt: number, measure: () -> number?): (boolean, boolean)
	gate.elapsed += dt
	if not ProximityGate.due(gate.elapsed, 0, gate.interval) then
		return gate.active, false
	end
	gate.elapsed = 0
	local was = gate.active
	local active = ProximityGate.decide(was, measure(), gate.range, gate.hysteresis)
	gate.active = active
	return active, active ~= was
end

return table.freeze(ProximityGate)
