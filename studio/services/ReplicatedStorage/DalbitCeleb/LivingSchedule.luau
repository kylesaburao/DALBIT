--!strict
-- Which held photocards move (docs/DIRECTOR-HANDOFF.md "Next session's scope", answer 15): pure Luau, so the offline
-- test (studio/services/ReplicatedStorage/DalbitCeleb/tests/living.luau) drives it. Cards within a radius of the camera
-- move, the nearest first, at most a cap of them; the rest hold their pose. Values: Kit.Celeb.Living's radius and cap.
--
--   LivingSchedule.pick(entries, radius, cap) -> { [K]: true }   the keys of the entries that move: each entry is
--       { key, distance } (studs from the camera); those within radius (inclusive), nearest first, at most cap
-- ModuleScript at ReplicatedStorage.DalbitCeleb.LivingSchedule. Mirror of
-- studio/services/ReplicatedStorage/DalbitCeleb/LivingSchedule.luau in the project folder.
local LivingSchedule = {}

export type Entry<K> = { key: K, distance: number }

function LivingSchedule.pick<K>(entries: { Entry<K> }, radius: number, cap: number): { [K]: true }
	local near: { Entry<K> } = {}
	for _, e in entries do
		if e.distance <= radius then
			table.insert(near, e)
		end
	end
	table.sort(near, function(a: Entry<K>, b: Entry<K>): boolean
		return a.distance < b.distance
	end)
	local live: { [K]: true } = {}
	for i = 1, math.min(cap, #near) do
		live[near[i].key] = true
	end
	return live
end

return table.freeze(LivingSchedule)
