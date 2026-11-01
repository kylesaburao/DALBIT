--!strict
-- Kit.Palette's forwarder for the server's and Edit's copy of Kit (ServerStorage.DalbitBuild.Kit), whose
-- `require(script.Parent.KitPalette)` lands here: it returns the one Palette module,
-- ReplicatedStorage.DalbitShared.KitPalette (studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau), which
-- holds the values and the Swatch type beside the clients' copy of Kit. It holds no values itself. Both are in place
-- before any script runs (Rojo's project), so the lookup doesn't wait; a missing one is an error naming it.
-- ModuleScript at ServerStorage.DalbitBuild.KitPalette. Mirror of studio/build/KitPalette.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlaceNames = require(script.Parent.PlaceNames)

-- the Palette module's type, from its fixed path (types only, never run)
type KitPaletteApi = typeof(require(ReplicatedStorage.DalbitShared.KitPalette))

local shared = ReplicatedStorage:FindFirstChild(PlaceNames.Shared)
if shared == nil then
	error(`KitPalette: ReplicatedStorage has no {PlaceNames.Shared}, so Kit.Palette has no values`)
end
local palette = shared:FindFirstChild(PlaceNames.KitPalette)
if palette == nil or not palette:IsA("ModuleScript") then
	error(`KitPalette: {PlaceNames.Shared} has no ModuleScript {PlaceNames.KitPalette}, so Kit.Palette has no values`)
end

return require(palette) :: KitPaletteApi
