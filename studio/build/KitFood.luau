--!strict
-- Kit.Food's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitFood)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitFood
-- (studio/services/ReplicatedStorage/DalbitShared/KitFood.luau), found by KitForward under PlaceNames.KitFood.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitFood.
-- Mirror of studio/build/KitFood.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitFood))

return require(KitForward.shared(PlaceNames.KitFood)) :: Api
