--!strict
-- The sky cars' collision groups in the world (brief 69 item 73, brief 75), thin server glue over SkyCarBodyGroups' rule
-- with Kit.SkyCar.Bodies.Groups' names. It is the groups' one owner: it registers them with PhysicsService, sets their
-- pairs, and alone puts parts in them. Registering is idempotent (a group already registered is kept), so whichever
-- call comes first registers and nothing depends on script order.
--   SkyCarBodies.register()                     the groups registered (SkyCarBodyGroups.order) and each pair of
--                                               SkyCarBodyGroups.rules set apart
--   SkyCarBodies.car(parts)                     each collidable one of a car's parts (its hull and Seats) put in its
--                                               group (SkyCarBodyGroups.groupOf: the underside, the interior, or the
--                                               cabin floor left in the default group); a part that doesn't collide is
--                                               left as it is
--   SkyCarBodies.join(character) -> RBXScriptConnection   every BasePart in character put in Groups.Characters, now
--                                               and as parts are added (an appearance or accessory loading later); the
--                                               returned connection is the caller's to keep in the character's scope
--                                               and disconnect when the character goes (destroying the character also
--                                               ends it)
--   SkyCarBodies.leaving(character, on)         every BasePart in character put in Groups.Leaving (on) or back in
--                                               Groups.Characters (brief 75's walk out; SkyCarLeavers times it)
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarBodies. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodies.luau.
local PhysicsService = game:GetService("PhysicsService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarBodyGroups = require("./SkyCarBodyGroups")

local GROUPS: SkyCarBodyGroups.Groups = Kit.SkyCar.Bodies.Groups
local BASE_PART = SkyCarNames.Class.BasePart

local SkyCarBodies = {}

function SkyCarBodies.register()
	for _, name in SkyCarBodyGroups.order(GROUPS) do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	for _, rule in SkyCarBodyGroups.rules(GROUPS) do
		PhysicsService:CollisionGroupSetCollidable(rule.a, rule.b, rule.collide)
	end
end

function SkyCarBodies.car(parts: { BasePart })
	SkyCarBodies.register()
	for _, part in parts do
		local group = if part.CanCollide then SkyCarBodyGroups.groupOf(part.Name, GROUPS) else nil
		if group ~= nil then
			part.CollisionGroup = group
		end
	end
end

-- every BasePart in character put in group
local function put(character: Model, group: string)
	for _, inst in character:GetDescendants() do
		if inst:IsA(BASE_PART) then
			(inst :: BasePart).CollisionGroup = group
		end
	end
end

function SkyCarBodies.join(character: Model): RBXScriptConnection
	SkyCarBodies.register()
	put(character, GROUPS.Characters)
	return character.DescendantAdded:Connect(function(inst: Instance)
		if inst:IsA(BASE_PART) then
			(inst :: BasePart).CollisionGroup = GROUPS.Characters
		end
	end)
end

function SkyCarBodies.leaving(character: Model, on: boolean)
	SkyCarBodies.register()
	put(character, if on then GROUPS.Leaving else GROUPS.Characters)
end

return table.freeze(SkyCarBodies)
