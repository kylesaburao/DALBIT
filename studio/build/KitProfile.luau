--!strict
-- Kit.Profile's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitProfile)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitProfile
-- (studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau), found by KitForward under PlaceNames.KitProfile.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitProfile.
-- Mirror of studio/build/KitProfile.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitProfile))

return require(KitForward.shared(PlaceNames.KitProfile)) :: Api
