--!strict
-- Compact published numerical results from each family's existing prepareData contract.
-- Config, grouping, cue planning, transitions, room planning and live state stay with their original owners.
local FamilyDataTypes = require("./Show/FamilyDataTypes")
export type SceneNumerics = { [string]: FamilyDataTypes.SceneData }
export type TrackNumerics = {
	schemaVersion: number,
	inputVersion: number,
	venueId: string,
	trackKey: string,
	duration: number,
	analysisRevision: number,
	scenes: SceneNumerics,
}
return table.freeze({ SchemaVersion = 1, InputVersion = 1 })
