--!strict
-- Kit.Party's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitParty)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitParty
-- (studio/services/ReplicatedStorage/DalbitShared/KitParty.luau), found by KitForward under PlaceNames.KitParty.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitParty.
-- Mirror of studio/build/KitParty.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitParty))

return require(KitForward.shared(PlaceNames.KitParty)) :: Api
