--!strict
-- Kit.ClientGate's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitClientGate)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitClientGate
-- (studio/services/ReplicatedStorage/DalbitShared/KitClientGate.luau), found by KitForward under PlaceNames.KitClientGate.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitClientGate.
-- Mirror of studio/build/KitClientGate.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitClientGate))

return require(KitForward.shared(PlaceNames.KitClientGate)) :: Api
