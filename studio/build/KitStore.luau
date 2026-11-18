--!strict
-- Kit.Store's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitStore)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitStore
-- (studio/services/ReplicatedStorage/DalbitShared/KitStore.luau), found by KitForward under PlaceNames.KitStore.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitStore.
-- Mirror of studio/build/KitStore.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitStore))

return require(KitForward.shared(PlaceNames.KitStore)) :: Api
