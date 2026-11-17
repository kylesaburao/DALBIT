--!strict
-- The attribute reads of ClubLightsRig, pure so the offline test (studio/club/tests/clublightsread.luau) drives them:
-- an attribute value is used only when it has the type the rule needs, else it reads as absent. Values in, values out.
--   ClubLightsRead.number(value) -> number?   the value when it is a number, else nil (a CueLead, BarBeats, Tempo_ or
--                                             an At, Until, ConfettiAt or FogAt that is not a number reads as absent)
--   ClubLightsRead.text(value) -> string?     the value when it is a string, else nil (a CueMap_)
--   ClubLightsRead.published(kind, at, untilAt) -> Published
--                                             the cue ClubLights publishes, each field typed as above
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubLightsRead. Mirror of studio/club/client/ClubLightsRead.luau in the
-- project folder.
local Rules = require("./ClubLightsRules")

local ClubLightsRead = {}

function ClubLightsRead.number(value: any): number?
	return if type(value) == "number" then value else nil
end

function ClubLightsRead.text(value: any): string?
	return if type(value) == "string" then value else nil
end

function ClubLightsRead.published(kind: any, at: any, untilAt: any): Rules.Published
	return {
		kind = ClubLightsRead.text(kind),
		at = ClubLightsRead.number(at),
		untilAt = ClubLightsRead.number(untilAt),
	}
end

return table.freeze(ClubLightsRead)
