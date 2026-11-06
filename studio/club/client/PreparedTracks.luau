--!strict
-- Lazy published-data access. The generated index owns source coverage; this loader checks the runtime contract.
local Index = require("./PreparedData/Index")
local Types = require("./PreparedTrackTypes")
local PreparedTracks = {}
function PreparedTracks.get(venueId: string, trackKey: string): Types.PreparedTrack?
	local data = Index.get(venueId, trackKey)
	if data == nil then
		return nil
	end
	assert(
		data.schemaVersion == Types.SchemaVersion and data.inputVersion == Types.InputVersion,
		"PreparedTracks: stale published show"
	)
	assert(data.venueId == venueId and data.trackKey == trackKey, "PreparedTracks: published key mismatch")
	return data
end
return table.freeze(PreparedTracks)
