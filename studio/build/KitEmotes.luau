--!strict
-- Kit.Emotes's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitEmotes)` lands here: it returns the one module, ReplicatedStorage.DalbitShared.KitEmotes
-- (studio/services/ReplicatedStorage/DalbitShared/KitEmotes.luau), found by KitForward under PlaceNames.KitEmotes.
-- It holds no values itself. ModuleScript at ServerStorage.DalbitBuild.KitEmotes.
-- Mirror of studio/build/KitEmotes.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitForward = require(script.Parent.KitForward)
local PlaceNames = require(script.Parent.PlaceNames)

-- the module's type, from its fixed path (types only, never run)
type Api = typeof(require(ReplicatedStorage.DalbitShared.KitEmotes))

return require(KitForward.shared(PlaceNames.KitEmotes)) :: Api
