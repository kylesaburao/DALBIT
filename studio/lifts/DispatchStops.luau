--!strict
-- Dispatch's car calls and assigned halls. busy reads the live sets without
-- allocating. copy gives routing and estimates their own mutable stop sets.
-- Tested by tests/dispatch_stops.luau.
local DispatchStops = {}
DispatchStops.WAYS = table.freeze({ 1, -1 })
export type Stops = { calls: { [number]: boolean }, halls: { [number]: { [number]: boolean } } }
type Halls = { [number]: { [number]: number } }

function DispatchStops.copy(assigned: Halls, index: number, calls: { [number]: boolean }): Stops
	local halls: { [number]: { [number]: boolean } } = { [1] = {}, [-1] = {} }
	for _, way in DispatchStops.WAYS do
		for i, n in assigned[way] do
			if n == index then
				halls[way][i] = true
			end
		end
	end
	return { calls = table.clone(calls), halls = halls }
end

function DispatchStops.busy(assigned: Halls, index: number, calls: { [number]: boolean }): boolean
	if next(calls) ~= nil then
		return true
	end
	for _, way in DispatchStops.WAYS do
		for _, n in assigned[way] do
			if n == index then
				return true
			end
		end
	end
	return false
end

return table.freeze(DispatchStops)
