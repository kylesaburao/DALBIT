--!strict
-- Kit.Venues's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitVenues)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitVenues
-- (studio/services/ReplicatedStorage/DalbitShared/KitVenues.luau), found by KitForward under PlaceNames.KitVenues.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitVenues.
-- Mirror of studio/build/KitVenues.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitVenues))

return require(KitForward.shared(PlaceNames.KitVenues)) :: Api
