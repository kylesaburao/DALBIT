--!strict
-- A venue's crowd level (brief 42 answer 39 item 8): how many dancers a venue holds at its resolved level. The sky
-- server resolves the level (its own rule for time of day, event nights and staff events) and publishes it per venue;
-- this module only maps that resolved level to a count. Pure: no Roblox API, no Kit, no state. The caller passes the
-- level's value table (Kit.ShowCrowd's, the attribute's four values) and the venue's counts (Kit.ShowVenues[id].Crowd
-- .Counts), so the offline tests (studio/club/tests/crowdflow.luau) drive it.
--
--   CrowdLevel.target(level, counts, levels) -> (number, Reason?)
--       -- the dancers wanted: levels.Off 0, levels.Low counts.Low, levels.Night counts.Night, levels.Full
--       -- counts.Full. A nil level (the attribute unset) is Low with Reason.Unset; any other value is Low with
--       -- Reason.Unknown. The caller warns once per reason it gets back (a level read every tick would repeat it).
--   CrowdLevel.Reason.<r>  -- target's reasons: Unset, Unknown
-- Mirror of studio/club/CrowdLevel.luau in the project folder.

local CrowdLevel = {}

-- the resolved level's values, as the sky server publishes them (Kit.ShowCrowd's table, passed in)
export type Levels = { Off: string, Low: string, Night: string, Full: string }
-- a venue's dancer counts per level (Kit.ShowVenues[id].Crowd.Counts)
export type Counts = { Low: number, Night: number, Full: number }
export type Reason = string

CrowdLevel.Reason = table.freeze({
	Unset = "Unset",
	Unknown = "Unknown",
})
local REASON = CrowdLevel.Reason

function CrowdLevel.target(level: string?, counts: Counts, levels: Levels): (number, Reason?)
	if level == nil then
		return counts.Low, REASON.Unset
	elseif level == levels.Off then
		return 0, nil
	elseif level == levels.Low then
		return counts.Low, nil
	elseif level == levels.Night then
		return counts.Night, nil
	elseif level == levels.Full then
		return counts.Full, nil
	end
	return counts.Low, REASON.Unknown
end

return table.freeze(CrowdLevel)
