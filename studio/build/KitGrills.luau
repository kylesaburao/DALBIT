--!strict
-- Kit.Grills's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitGrills)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitGrills
-- (studio/services/ReplicatedStorage/DalbitShared/KitGrills.luau), found by KitForward under PlaceNames.KitGrills.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitGrills.
-- Mirror of studio/build/KitGrills.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitGrills))

return require(KitForward.shared(PlaceNames.KitGrills)) :: Api
