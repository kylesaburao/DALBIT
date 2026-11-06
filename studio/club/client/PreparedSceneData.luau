--!strict
-- Compact published numerical results from each family's existing prepareData contract.
-- Config, grouping, cue planning, transitions, room planning and live state stay with their original owners.
local FamilyDataTypes = require("./Show/FamilyDataTypes")
export type ContractKind = "scene-numerics"
local KIND: ContractKind = "scene-numerics"
export type SceneNumerics = { [string]: FamilyDataTypes.SceneData }
export type TrackNumerics = {
	kind: ContractKind,
	schemaVersion: number,
	inputVersion: number,
	venueId: string,
	trackKey: string,
	duration: number,
	analysisRevision: number,
	scenes: SceneNumerics,
}
return table.freeze({ Kind = KIND, SchemaVersion = 1, InputVersion = 1 })
