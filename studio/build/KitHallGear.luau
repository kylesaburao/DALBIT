--!strict
-- Kit.HallGear's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitHallGear)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitHallGear
-- (studio/services/ReplicatedStorage/DalbitShared/KitHallGear.luau), found by KitForward under PlaceNames.KitHallGear.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitHallGear.
-- Mirror of studio/build/KitHallGear.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitHallGear))

return require(KitForward.shared(PlaceNames.KitHallGear)) :: Api
