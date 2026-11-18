--!strict
-- Kit.SwingDoors's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitSwingDoors)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitSwingDoors
-- (studio/services/ReplicatedStorage/DalbitShared/KitSwingDoors.luau), found by KitForward under PlaceNames.KitSwingDoors.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitSwingDoors.
-- Mirror of studio/build/KitSwingDoors.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitSwingDoors))

return require(KitForward.shared(PlaceNames.KitSwingDoors)) :: Api
