--!strict
-- Kit.CityScreen's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitCityScreen)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitCityScreen
-- (studio/services/ReplicatedStorage/DalbitShared/KitCityScreen.luau), found by KitForward under PlaceNames.KitCityScreen.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitCityScreen.
-- Mirror of studio/build/KitCityScreen.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitCityScreen))

return require(KitForward.shared(PlaceNames.KitCityScreen)) :: Api
