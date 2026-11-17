--!strict
-- The sky cars' collision rule (brief 69 item 73, brief 75), pure Luau with no Roblox API so the offline test reads it;
-- the group names are Kit.SkyCar.Bodies.Groups' (Groups), passed in, and SkyCarBodies applies the rule in the world.
--   - the underside (the belly shell, each pod's and cruise thruster's Nozzle, each leg's Strut and Pad) never meets a
--     character, leaving or not: people never hold a car off (item 73: "props and structure still do");
--   - the interior (every other collidable part of the car, the hull's, but the cabin floor: the dome, its spine and
--     hoops, the doors' panels and glass) never meets a leaving character, so one out of a seat walks out of the door
--     (brief 75); everyone else meets it as before;
--   - the cabin floor stays in the default group, so nobody falls through it.
-- Any pair the rules don't list keeps the engine's default: they collide.
--   SkyCarBodyGroups.Underside              the underside's part names (from SkyCarNames.Part)
--   SkyCarBodyGroups.order(groups) -> { string }   the group names in the order they are registered
--   SkyCarBodyGroups.rules(groups) -> { Rule }     each pair of groups that does not collide
--   SkyCarBodyGroups.groupOf(name, groups) -> string?   the group of a collision hull part of that name: Underside,
--                                           Interior, or nil for the cabin floor (left in the default group)
-- Types: Groups, Rule.
-- Test: tests/skycar_bodies.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarBodyGroups. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodyGroups.luau.
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")

export type Groups = { Underside: string, Interior: string, Characters: string, Leaving: string }
export type Rule = { a: string, b: string, collide: boolean }

local PART = SkyCarNames.Part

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

local SkyCarBodyGroups = { Underside = UNDERSIDE }

function SkyCarBodyGroups.order(groups: Groups): { string }
	return { groups.Underside, groups.Interior, groups.Characters, groups.Leaving }
end

function SkyCarBodyGroups.rules(groups: Groups): { Rule }
	return {
		{ a = groups.Underside, b = groups.Characters, collide = false },
		{ a = groups.Underside, b = groups.Leaving, collide = false },
		{ a = groups.Interior, b = groups.Leaving, collide = false },
	}
end

function SkyCarBodyGroups.groupOf(name: string, groups: Groups): string?
	if IS_UNDERSIDE[name] == true then
		return groups.Underside
	elseif name == PART.Body.Floor then
		return nil
	end
	return groups.Interior
end

return table.freeze(SkyCarBodyGroups)
