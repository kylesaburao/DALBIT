--!strict
-- The show core's family extras (brief 41 item 15): a family's shape values in SceneSpec.extras, keyed by
-- ShowNames.Extra, so a venue tunes a family's shape from its own values (the adapter fills them) and the core reads no
-- Kit. Each family declares its extras once as frozen ExtraDefs (a name, the default a missing key reads, and the
-- valid range), checks them in its valid and reads them at prepare or compile, never per frame.
--   - a missing key, or extras nil, reads the def's default;
--   - SceneExtras.valid is false (so Scenes.valid fails and ShowCore.new reports InvalidInput) when a key isn't one of
--     the family's defs, or its value isn't finite or lies outside the def's range. min and max bound the range, each
--     end open (excluded) or closed (included); UNBOUNDED as an open max leaves it unbounded above.
--
-- API:
--   SceneExtras.OPEN, SceneExtras.CLOSED                                     a range end excluded or included
--   SceneExtras.UNBOUNDED                                                    math.huge, an open max with no bound
--   SceneExtras.def(name, default, min, max, minOpen, maxOpen) -> ExtraDef   frozen; errors when default is outside
--   SceneExtras.within(def, x) -> boolean                                    x finite and in the def's range
--   SceneExtras.valid(spec, defs) -> boolean                                 every key a def's, every value within
--   SceneExtras.value(spec, def) -> number                                   the spec's value, or the default
-- Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames and Vec. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.SceneExtras. Mirror of studio/club/client/Show/SceneExtras.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type Extra = ShowNames.Extra

-- one extra: its name, the value a missing key reads, and its range from min to max, each end excluded when open
export type ExtraDef = {
	name: Extra,
	default: number,
	min: number,
	max: number,
	minOpen: boolean,
	maxOpen: boolean,
}

local SceneExtras = {}

SceneExtras.OPEN = true
SceneExtras.CLOSED = false
SceneExtras.UNBOUNDED = math.huge

-- x lies in [min, max], each end excluded when open; a non-finite x is never within
local function inRange(def: ExtraDef, x: number): boolean
	if not Vec.finite(x) then
		return false
	end
	local aboveMin = if def.minOpen then x > def.min else x >= def.min
	local belowMax = if def.maxOpen then x < def.max else x <= def.max
	return aboveMin and belowMax
end

function SceneExtras.def(
	name: Extra,
	default: number,
	min: number,
	max: number,
	minOpen: boolean,
	maxOpen: boolean
): ExtraDef
	local def: ExtraDef = { name = name, default = default, min = min, max = max, minOpen = minOpen, maxOpen = maxOpen }
	if not inRange(def, default) then
		error(string.format("SceneExtras.def: %s's default %s is outside its range", name, tostring(default)))
	end
	return table.freeze(def)
end

function SceneExtras.within(def: ExtraDef, x: number): boolean
	return inRange(def, x)
end

-- the def named key, or nil when the family has none by that name
local function defNamed(defs: { ExtraDef }, key: string): ExtraDef?
	for _, def in defs do
		if def.name == key then
			return def
		end
	end
	return nil
end

function SceneExtras.valid(spec: SceneSpec, defs: { ExtraDef }): boolean
	local extras = spec.extras
	if extras == nil then
		return true
	end
	for key, x in extras do
		local def = defNamed(defs, key)
		if def == nil or not inRange(def, x) then
			return false
		end
	end
	return true
end

function SceneExtras.value(spec: SceneSpec, def: ExtraDef): number
	local extras = spec.extras
	local x = if extras ~= nil then extras[def.name] else nil
	return if x ~= nil then x else def.default
end

return table.freeze(SceneExtras)
