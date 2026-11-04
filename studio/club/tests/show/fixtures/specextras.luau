--!strict
-- A test helper for the family extras suites (tidal, pendulum, spiral, crowns, march): a copy of a scene spec with
-- the given extras (SceneSpec.extras), frozen, so a suite can run a family at a non-default shape from its usual row.
-- Required by those suites; it has no run command of its own.
local ShowTypes = require("../../../client/Show/ShowTypes")

type SceneSpec = ShowTypes.SceneSpec

local SpecExtras = {}

function SpecExtras.with(spec: SceneSpec, extras: { [string]: number }): SceneSpec
	local copy = table.clone(spec)
	copy.extras = table.freeze(table.clone(extras))
	return table.freeze(copy)
end

return table.freeze(SpecExtras)
