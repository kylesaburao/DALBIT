--!strict
-- The show core's scene registry (brief 41 item 15): each head motion Pattern's PatternFamily (SceneTypes), and the
-- check of a SceneSpec's shared fields. Each family lives in its own module, `<Name>Family.luau`, which returns its
-- PatternFamily; this module is the one place a pattern is mapped to it.
--
-- API:
--   Scenes.family(pattern) -> PatternFamily?     nil for a pattern no family is registered for yet
--   Scenes.valid(spec, zones) -> boolean         the spec's zone exists; durationBeats finite and positive;
--                                                spreadShare and activeShare in (0, 1]; groups a whole number >= 1
--                                                (Groupings.validGroups); the envelope's fields (Envelopes.valid); a
--                                                registered pattern whose family's valid passes
-- Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames, SceneTypes, Envelopes, Groupings, Vec and each family.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Scenes. Mirror of studio/club/client/Show/Scenes.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local Envelopes = require("./Envelopes")
local Groupings = require("./Groupings")
local Vec = require("./Vec")
local OrbitFamily = require("./OrbitFamily")
local HoldFanFamily = require("./HoldFanFamily")
local HoldFamily = require("./HoldFamily")
local DriftingArcsFamily = require("./DriftingArcsFamily")
local TidalFamily = require("./TidalFamily")
local PendulumFamily = require("./PendulumFamily")
local MechanicalMarchFamily = require("./MechanicalMarchFamily")
local ConvergingSpiralFamily = require("./ConvergingSpiralFamily")
local BreathingCrownFamily = require("./BreathingCrownFamily")
local RadialCrownFamily = require("./RadialCrownFamily")

type SceneSpec = ShowTypes.SceneSpec
type Zone = ShowTypes.Zone
type Pattern = ShowTypes.Pattern
type PatternFamily = SceneTypes.PatternFamily

local PATTERN = ShowNames.Pattern
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1

-- each registered pattern's family, one line a pattern
local function registry(): { [string]: PatternFamily }
	local families: { [string]: PatternFamily } = {}
	families[PATTERN.Orbit] = OrbitFamily
	families[PATTERN.HoldFan] = HoldFanFamily
	families[PATTERN.Hold] = HoldFamily
	families[PATTERN.DriftingArcs] = DriftingArcsFamily
	families[PATTERN.Tidal] = TidalFamily
	families[PATTERN.Pendulum] = PendulumFamily
	families[PATTERN.MechanicalMarch] = MechanicalMarchFamily
	families[PATTERN.ConvergingSpiral] = ConvergingSpiralFamily
	families[PATTERN.BreathingCrown] = BreathingCrownFamily
	families[PATTERN.RadialCrown] = RadialCrownFamily
	return table.freeze(families)
end

local FAMILIES = registry()

local Scenes = {}

function Scenes.family(pattern: Pattern): PatternFamily?
	return FAMILIES[pattern]
end

local function share(x: number): boolean
	return x > SHARE_MIN and x <= SHARE_MAX
end

function Scenes.valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	local family = FAMILIES[spec.pattern]
	return family ~= nil
		and zones[spec.zoneId] ~= nil
		and Vec.finite(spec.durationBeats)
		and spec.durationBeats > 0
		and share(spec.spreadShare)
		and share(spec.activeShare)
		and Groupings.validGroups(spec.groups)
		and Envelopes.valid(spec)
		and family.valid(spec, zones)
end

return table.freeze(Scenes)
