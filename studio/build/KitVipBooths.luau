--!strict
-- Kit.VipBooths's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitVipBooths)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitVipBooths
-- (studio/services/ReplicatedStorage/DalbitShared/KitVipBooths.luau), found by KitForward under PlaceNames.KitVipBooths.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitVipBooths.
-- Mirror of studio/build/KitVipBooths.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitVipBooths))

return require(KitForward.shared(PlaceNames.KitVipBooths)) :: Api
