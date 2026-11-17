--!strict
-- The sky car's collision groups (brief 69 item 73: "player characters and NPCs never hold the car off; props and
-- structure still do"): the car's underside never collides with a character, so a person under a descending car is
-- never a prop that holds it up, while the cabin floor, the doors and the dome still carry and stop people. Pure Luau,
-- no Roblox API: the names and the rule as data, so the offline test reads them and any system reads the names.
-- The sky car owns these names because its underside is the only reason the groups exist; another system that needs a
-- character in the group (the NPCs) calls ServerScriptService.DalbitSkyCar.SkyCarBodies.join and never sets a group
-- itself, and one that only needs a name reads it here.
--   SkyCarBodyGroups.Group                 the group names: Underside (the car's underside parts) and Characters
--                                          (every player's and NPC's character parts)
--   SkyCarBodyGroups.Groups                the names in the order they are registered
--   SkyCarBodyGroups.Rules                 { { a, b, collide } }: each pair of groups and whether they collide; any
--                                          pair not listed keeps the engine's default (they collide)
--   SkyCarBodyGroups.Underside             the underside's part names from SkyCarNames.Part: the belly shell
--                                          (Body.Shell), each pod's and cruise thruster's Nozzle and each leg's Strut
--                                          and Pad; never the cabin floor, the doors or the dome
--   SkyCarBodyGroups.isUnderside(name) -> boolean   whether a part of that name is underside
-- Types: Rule.
-- Test: tests/skycar_body_groups.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarBodyGroups. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarBodyGroups.luau.
local SkyCarNames = require("./SkyCarNames")

export type Rule = { a: string, b: string, collide: boolean }

local PART = SkyCarNames.Part

local Group = table.freeze({
	Underside = "SkyCarUnderside",
	Characters = "Characters",
})

local function underside(): { string }
	local list = { PART.Body.Shell }
	for _, group in { PART.Pods, PART.Cruise } do
		for _, t in group do
			table.insert(list, t.Nozzle)
		end
	end
	for _, l in PART.Legs do
		table.insert(list, l.Strut)
		table.insert(list, l.Pad)
	end
	return table.freeze(list)
end

local UNDERSIDE = underside()
local IS_UNDERSIDE: { [string]: boolean } = {}
for _, name in UNDERSIDE do
	IS_UNDERSIDE[name] = true
end
table.freeze(IS_UNDERSIDE)

local SkyCarBodyGroups = {
	Group = Group,
	Groups = table.freeze({ Group.Underside, Group.Characters }),
	Rules = table.freeze({
		table.freeze({ a = Group.Underside, b = Group.Characters, collide = false }) :: Rule,
	}),
	Underside = UNDERSIDE,
}

function SkyCarBodyGroups.isUnderside(name: string): boolean
	return IS_UNDERSIDE[name] == true
end

return table.freeze(SkyCarBodyGroups)
