--!strict
-- Kit.Celeb's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitCeleb)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitCeleb
-- (studio/services/ReplicatedStorage/DalbitShared/KitCeleb.luau), found by KitForward under PlaceNames.KitCeleb.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitCeleb.
-- Mirror of studio/build/KitCeleb.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitCeleb))

return require(KitForward.shared(PlaceNames.KitCeleb)) :: Api
