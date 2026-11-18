--!strict
-- Kit.MoonPanel's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitMoonPanel)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitMoonPanel
-- (studio/services/ReplicatedStorage/DalbitShared/KitMoonPanel.luau), found by KitForward under PlaceNames.KitMoonPanel.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitMoonPanel.
-- Mirror of studio/build/KitMoonPanel.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitMoonPanel))

return require(KitForward.shared(PlaceNames.KitMoonPanel)) :: Api
