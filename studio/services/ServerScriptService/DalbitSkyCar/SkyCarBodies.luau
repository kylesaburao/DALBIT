--!strict
-- The sky car's collision groups in the world (brief 69 item 73), thin server glue over SkyCarBodyGroups' names and rule.
-- It is the groups' one owner: it registers them with PhysicsService and sets their pair rule, and it alone puts parts
-- in them. Registering is idempotent (a group already registered is kept), so whichever of underside and join runs
-- first registers, and nothing depends on script order.
--   SkyCarBodies.register()                     the groups (SkyCarBodyGroups.Groups) registered and each of
--                                               SkyCarBodyGroups.Rules set
--   SkyCarBodies.underside(parts)               each of parts (a car's collision hull, SkyCarBuild.hull) whose name is
--                                               underside (SkyCarBodyGroups.isUnderside) put in Group.Underside
--   SkyCarBodies.join(character) -> RBXScriptConnection   every BasePart in character put in Group.Characters, now and
--                                               as parts are added (an appearance or accessory loading later); the
--                                               returned connection is the caller's to keep in the character's scope
--                                               and disconnect when the character goes (destroying the character also
--                                               ends it)
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarBodies. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodies.luau.
local PhysicsService = game:GetService("PhysicsService")

local SkyCarBodyGroups = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarBodyGroups")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")

local GROUP = SkyCarBodyGroups.Group
local BASE_PART = SkyCarNames.Class.BasePart

local SkyCarBodies = {}

function SkyCarBodies.register()
	for _, name in SkyCarBodyGroups.Groups do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	for _, rule in SkyCarBodyGroups.Rules do
		PhysicsService:CollisionGroupSetCollidable(rule.a, rule.b, rule.collide)
	end
end

function SkyCarBodies.underside(parts: { BasePart })
	SkyCarBodies.register()
	for _, part in parts do
		if SkyCarBodyGroups.isUnderside(part.Name) then
			part.CollisionGroup = GROUP.Underside
		end
	end
end

local function joinPart(inst: Instance)
	if inst:IsA(BASE_PART) then
		(inst :: BasePart).CollisionGroup = GROUP.Characters
	end
end

function SkyCarBodies.join(character: Model): RBXScriptConnection
	SkyCarBodies.register()
	for _, inst in character:GetDescendants() do
		joinPart(inst)
	end
	return character.DescendantAdded:Connect(joinPart)
end

return table.freeze(SkyCarBodies)
