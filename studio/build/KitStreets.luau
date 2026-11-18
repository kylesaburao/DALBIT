--!strict
-- Kit.Streets's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitStreets)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitStreets
-- (studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau), found by KitForward under PlaceNames.KitStreets.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitStreets.
-- Mirror of studio/build/KitStreets.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitStreets))

return require(KitForward.shared(PlaceNames.KitStreets)) :: Api
