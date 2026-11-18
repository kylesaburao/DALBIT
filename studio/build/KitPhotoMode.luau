--!strict
-- Kit.PhotoMode's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitPhotoMode)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitPhotoMode
-- (studio/services/ReplicatedStorage/DalbitShared/KitPhotoMode.luau), found by KitForward under PlaceNames.KitPhotoMode.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitPhotoMode.
-- Mirror of studio/build/KitPhotoMode.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitPhotoMode))

return require(KitForward.shared(PlaceNames.KitPhotoMode)) :: Api
