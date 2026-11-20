--!strict
-- Kit.Loading's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitLoading)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitLoading
-- (studio/services/ReplicatedStorage/DalbitShared/KitLoading.luau), found by KitForward under PlaceNames.KitLoading.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitLoading.
-- Mirror of studio/build/KitLoading.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitLoading))

return require(KitForward.shared(PlaceNames.KitLoading)) :: Api
