--!strict
-- Kit.Events's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitEvents)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitEvents
-- (studio/services/ReplicatedStorage/DalbitShared/KitEvents.luau), found by KitForward under PlaceNames.KitEvents.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitEvents.
-- Mirror of studio/build/KitEvents.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitEvents))

return require(KitForward.shared(PlaceNames.KitEvents)) :: Api
