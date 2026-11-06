--!strict
-- Lazy published-data access. The generated index owns source coverage; this loader checks the runtime contract.
local Index = require("./PreparedNumerics/Index")
local Types = require("./PreparedSceneData")
local PreparedTracks = {}
function PreparedTracks.get(venueId: string, trackKey: string): Types.TrackNumerics?
	local data = Index.get(venueId, trackKey)
	if data == nil then
		return nil
	end
	assert(data.kind == Types.Kind, "PreparedTracks: expected compact scene-numerics contract")
	assert(
		data.schemaVersion == Types.SchemaVersion and data.inputVersion == Types.InputVersion,
		"PreparedTracks: stale published scene numerics"
	)
	assert(data.venueId == venueId and data.trackKey == trackKey, "PreparedTracks: published key mismatch")
	return data
end
return table.freeze(PreparedTracks)
