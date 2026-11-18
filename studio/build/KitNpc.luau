--!strict
-- Kit.Npc's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitNpc)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitNpc
-- (studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau), found by KitForward under PlaceNames.KitNpc.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitNpc.
-- Mirror of studio/build/KitNpc.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitNpc))

return require(KitForward.shared(PlaceNames.KitNpc)) :: Api
