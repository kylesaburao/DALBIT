--!strict
-- The district's signal timing for walkers (phase 5o, the ground pedestrians). Pure Luau over DistrictPlan.SIGNALS
-- (studio/context/district_plan.py: one cycle for every signalised node, offsets 0, phases in order from 0), so the
-- offline tests drive it. Time is the server's clock (workspace:GetServerTimeNow()), taken mod the cycle.
--
-- Walkers cross only in the walk phase (Kit.Streets.WalkPhase, the plan's all-walk scramble): its green is the walk,
-- its amber the flashing don't-walk, its all-red the clearance. The plan's rule (DistrictPlan's header): at a crossing,
-- wait for the walk, and start only while walk + flash left >= the crossing's length / the walking speed.
--
--   StreetSignal.window(signals, name)  -- start, greenEnd, amberEnd, finish of phase name, in cycle seconds
--   StreetSignal.walkLeft(signals, name, t) -- seconds of name's walk and flash left at time t (0 outside them)
--   StreetSignal.waitFor(signals, name, t, length, speed) -- seconds to wait at the curb before a crossing of length
--                                       -- at speed: 0 when it may start now, else until name's next start
-- Mirror of studio/streets/StreetSignal.luau in the project folder.
local StreetSignal = {}

-- a signal phase and the schedule (DistrictPlan.SIGNALS' shape): phases in order from 0, each green, amber, all-red
export type Phase = { name: string, green: number, amber: number, allred: number }
export type Signals = { cycle: number, phases: { Phase } }

-- a time this close to a phase's start counts as its start (the cycle's float remainder)
local EPS = 1e-6

function StreetSignal.window(signals: Signals, name: string): (number, number, number, number)
	local t = 0
	for _, p in signals.phases do
		if p.name == name then
			return t, t + p.green, t + p.green + p.amber, t + p.green + p.amber + p.allred
		end
		t += p.green + p.amber + p.allred
	end
	error("StreetSignal: no phase " .. tostring(name))
end

-- seconds from the start of name's phase in the current cycle to t, in [0, cycle)
local function since(signals: Signals, name: string, t: number): number
	local start = StreetSignal.window(signals, name)
	local d = (t - start) % signals.cycle
	if signals.cycle - d < EPS then
		d = 0
	end
	return d
end

function StreetSignal.walkLeft(signals: Signals, name: string, t: number): number
	local start, _, amberEnd = StreetSignal.window(signals, name)
	return math.max(0, (amberEnd - start) - since(signals, name, t))
end

function StreetSignal.waitFor(signals: Signals, name: string, t: number, length: number, speed: number): number
	if StreetSignal.walkLeft(signals, name, t) >= length / speed then
		return 0
	end
	return signals.cycle - since(signals, name, t)
end

return StreetSignal
