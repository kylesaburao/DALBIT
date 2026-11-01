--!strict
-- The lift client's reckoning on plain values (LiftClient's parts read the server's attributes and pass them here):
-- how far a car's doors are open, the floor number a ride's counter shows, list attributes and the held strips' pulse.
-- Pure Luau, no Roblox API, so the offline tests (studio/lifts/tests/liftread.luau) drive it.
--
--   LiftRead.doorFrac(state, from, t0, duration, t, door) -> number   the fraction a car's doors are open at time t:
--       1 Open; Opening from `from` (the fraction open at t0) to 1, Closing from `from` to 0, linear over duration (at
--       once with none); 0 otherwise. door: the door state names (LiftNames.Door's)
--   LiftRead.rideNumber(na, nb, t0, duration, t) -> number   the floor number a ride from floor number na to nb shows
--       at time t: rounded, running linearly over duration
--   LiftRead.listed(list, key, sep) -> boolean   whether key is one of list's keys (joined by sep); false for no key
--   LiftRead.set(list, sep) -> { [string]: boolean }   list's keys (joined by sep) as a set
--   LiftRead.pulse(t, period) -> number   0 to 1 and back every period seconds (a cosine, 0 at t = 0)
-- Types: Doors (the door state names it compares).
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftRead. Mirror of studio/lifts/client/LiftRead.luau in the project
-- folder.
local LiftRead = {}

export type Doors = { Open: string, Opening: string, Closing: string }

function LiftRead.doorFrac(
	state: string?,
	from: number?,
	t0: number?,
	duration: number?,
	t: number,
	door: Doors
): number
	if state == door.Open then
		return 1
	elseif state == door.Opening or state == door.Closing then
		local f = if from ~= nil then from else 0
		local start = if t0 ~= nil then t0 else t
		local d = if duration ~= nil then duration else 0
		local k = if d > 0 then math.clamp((t - start) / d, 0, 1) else 1
		return if state == door.Opening then f + (1 - f) * k else f * (1 - k)
	end
	return 0
end

function LiftRead.rideNumber(na: number, nb: number, t0: number, duration: number, t: number): number
	return math.round(na + (nb - na) * math.clamp((t - t0) / duration, 0, 1))
end

function LiftRead.listed(list: string, key: string?, sep: string): boolean
	return key ~= nil and string.find(sep .. list .. sep, sep .. key .. sep, 1, true) ~= nil
end

function LiftRead.set(list: string, sep: string): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, key in string.split(list, sep) do
		out[key] = true
	end
	return out
end

function LiftRead.pulse(t: number, period: number): number
	return (1 - math.cos(2 * math.pi * t / period)) / 2
end

return table.freeze(LiftRead)
