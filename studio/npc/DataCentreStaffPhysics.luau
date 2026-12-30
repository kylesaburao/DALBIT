--!strict
-- prepare(model) before parenting a completed NARAE worker. Humanoids can
-- restore torso collisions on entry, so the group protects every player
-- even with CanCollide on. SkyCarBodies owns player group registration.
local Physics = game:GetService("PhysicsService")
local Scripts = game:GetService("ServerScriptService")
local Storage = game:GetService("ReplicatedStorage")
type BodiesApi = typeof(require(Scripts.DalbitSkyCar.SkyCarBodies))
type KitApi = typeof(require(Storage.DalbitShared.Kit))
local MODULE = table.freeze({
	SkyCar = "DalbitSkyCar",
	Bodies = "SkyCarBodies",
	Shared = "DalbitShared",
	Kit = "Kit",
})
local Bodies = require(Scripts:WaitForChild(MODULE.SkyCar):WaitForChild(MODULE.Bodies)) :: BodiesApi
local Kit = require(Storage:WaitForChild(MODULE.Shared):WaitForChild(MODULE.Kit)) :: KitApi
local GROUP = "NaraeStaff"
local groups = Kit.SkyCar.Bodies.Groups

Bodies.register()
if not Physics:IsCollisionGroupRegistered(GROUP) then
	Physics:RegisterCollisionGroup(GROUP)
end
for _, other in { "Default", groups.Characters, groups.Leaving, GROUP } do
	Physics:CollisionGroupSetCollidable(GROUP, other, false)
end

local function prepare(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = GROUP
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		end
	end
end

return table.freeze({ prepare = prepare })
