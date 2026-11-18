--!strict
-- Kit.StadiumDoors's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitStadiumDoors)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitStadiumDoors
-- (studio/services/ReplicatedStorage/DalbitShared/KitStadiumDoors.luau), found by KitForward under PlaceNames.KitStadiumDoors.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitStadiumDoors.
-- Mirror of studio/build/KitStadiumDoors.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitStadiumDoors))

return require(KitForward.shared(PlaceNames.KitStadiumDoors)) :: Api
