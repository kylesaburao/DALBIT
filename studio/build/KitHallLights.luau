--!strict
-- Kit.HallLights's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitHallLights)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitHallLights
-- (studio/services/ReplicatedStorage/DalbitShared/KitHallLights.luau), found by KitForward under PlaceNames.KitHallLights.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitHallLights.
-- Mirror of studio/build/KitHallLights.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitHallLights))

return require(KitForward.shared(PlaceNames.KitHallLights)) :: Api
