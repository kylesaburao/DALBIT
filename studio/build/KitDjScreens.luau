--!strict
-- Kit.DjScreens's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitDjScreens)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitDjScreens
-- (studio/services/ReplicatedStorage/DalbitShared/KitDjScreens.luau), found by KitForward under PlaceNames.KitDjScreens.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitDjScreens.
-- Mirror of studio/build/KitDjScreens.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitDjScreens))

return require(KitForward.shared(PlaceNames.KitDjScreens)) :: Api
