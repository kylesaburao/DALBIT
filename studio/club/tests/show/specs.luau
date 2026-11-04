--!strict
-- The show tests' scene specs (not a suite; the scene tests require it): the catalogue's heads rows
-- (fixtures/scenespecs.luau) made into SceneSpecs with the tests' own venue knobs, so a family tests against the
-- catalogue's numbers on the tests' rig (rig.luau).
--   Specs.row(sceneId) -> SceneSpecRow                         the catalogue's row (error when absent)
--   Specs.spec(sceneId, zoneId, mirror?) -> SceneSpec          the row with KNOBS added
--   Specs.KNOBS                                                 spreadShare, groups, pulseEvery, pulseWidth: the
--                                                               pulse knobs are docs/12's paired-pulse example (a one
--                                                               beat period, 0.22 beat wide)
--   Specs.rigMirror() -> MirrorPlane                           the rig's HAMMER plane
local ShowTypes = require("../../client/Show/ShowTypes")
local Rows = require("./fixtures/scenespecs")
local Rig = require("./rig")

type SceneId = ShowTypes.SceneId
type SceneSpec = ShowTypes.SceneSpec
type MirrorPlane = ShowTypes.MirrorPlane
type SceneSpecRow = Rows.SceneSpecRow

local Specs = {}

Specs.KNOBS = table.freeze({ spreadShare = 0.7, groups = 4, pulseEvery = 1, pulseWidth = 0.22 })

function Specs.row(sceneId: SceneId): SceneSpecRow
	for _, row in Rows do
		if row.sceneId == sceneId then
			return row
		end
	end
	error("no catalogue row for " .. sceneId)
end

function Specs.rigMirror(): MirrorPlane
	local hammer = Rig.config({}).hammer
	return {
		point = hammer.planePoint,
		normal = hammer.planeNormal,
		centerTolerance = hammer.centerTolerance,
		maximumMismatch = hammer.maximumMismatch,
	}
end

function Specs.spec(sceneId: SceneId, zoneId: string, mirror: MirrorPlane?): SceneSpec
	local row = Specs.row(sceneId)
	return {
		pattern = row.pattern,
		grouping = row.grouping,
		periodBeats = row.periodBeats,
		envelope = row.envelope,
		floor = row.floor,
		peak = row.peak,
		activeShare = row.activeShare,
		entry = row.entry,
		exit = row.exit,
		durationBeats = row.durationBeats,
		rare = row.rare,
		zoneId = zoneId,
		spreadShare = Specs.KNOBS.spreadShare,
		groups = Specs.KNOBS.groups,
		pulseEvery = Specs.KNOBS.pulseEvery,
		pulseWidth = Specs.KNOBS.pulseWidth,
		mirror = mirror,
	}
end

return table.freeze(Specs)
