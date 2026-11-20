--!strict
-- Kit.Settings's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitSettings)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitSettings
-- (studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau), found by KitForward under PlaceNames.KitSettings.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitSettings.
-- Mirror of studio/build/KitSettings.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitSettings))

return require(KitForward.shared(PlaceNames.KitSettings)) :: Api
