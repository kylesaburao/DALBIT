--!strict
-- NPC walking's counts since the server started (NpcWalk.stats, the header's stats there), shared by NpcWalk and the
-- modules it is built from (NpcCast, NpcSense, NpcApproach, NpcParty), so each counts into the one table. Pure Luau:
-- no Roblox API, so it loads in the offline tests. NpcWalk re-exports both names; callers use NpcWalk's.
--
--   WalkStats.stats                  -- name -> count (NpcWalk's header lists the names)
--   WalkStats.count(name, group)     -- one more of stats[name], and of stats[name .. "_" .. group] for a group
-- Mirror of studio/npc/WalkStats.luau in the project folder.
local WalkStats = {}

export type Stats = { [string]: number }

-- the one table every walking module counts into (owner: this module)
local stats: Stats = {
	walkTicks = 0,
	slowTicks = 0,
	stuck = 0,
	noPath = 0,
	direct = 0,
	paths = 0,
	pathHits = 0,
	planHits = 0,
	raycasts = 0,
	floorHits = 0,
	overlaps = 0,
	approaches = 0,
	stepOuts = 0,
	sidesteps = 0,
	yields = 0,
	follows = 0,
	crowd = 0,
	plain = 0,
	narrowed = 0,
	released = 0,
	sightHolds = 0,
	sidestepRefused = 0,
	stalls = 0,
	widened = 0,
	narrowPlans = 0,
	finalLegs = 0,
	shortPaths = 0,
	stepBacks = 0,
}
WalkStats.stats = stats

function WalkStats.count(name: string, group: string?)
	stats[name] += 1
	if group ~= nil then
		local key = name .. "_" .. group
		stats[key] = (stats[key] or 0) + 1
	end
end

return table.freeze(WalkStats)
