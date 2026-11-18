--!strict
-- Kit.Player's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitPlayer)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitPlayer
-- (studio/services/ReplicatedStorage/DalbitShared/KitPlayer.luau), found by KitForward under PlaceNames.KitPlayer.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitPlayer.
-- Mirror of studio/build/KitPlayer.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitPlayer))

return require(KitForward.shared(PlaceNames.KitPlayer)) :: Api
