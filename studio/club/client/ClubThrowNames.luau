--!strict
-- The glowstick throw's names (ClubThrow, ServerScriptService.DalbitClub): every string the throw, its callers and the
-- clients that read its floor use as a name, written here once. Pure Luau: no Roblox API, so the offline test
-- (studio/club/tests/clubthrow.luau) reads it.
--
--   ClubThrowNames.Module.ClubThrow -- the owner module in ServerScriptService.DalbitClub, found by this name (the
--                                   -- player system's sticks remote calls ClubThrow.throw)
--   ClubThrowNames.Module.<m>       -- the modules ClubThrow finds by name: ClubThrowFlight, ClubStickFloor and ClubNpcThrow in
--                                   -- ReplicatedStorage.DalbitClub, NpcAnimSlots and NpcAnimNames in
--                                   -- ServerScriptService.DalbitNpcs
--   ClubThrowNames.Inst.Floor       -- the Workspace folder of the thrown sticks on any show venue's floor; each stick in it is
--                                   -- a Part named Kit.ClubLife.StickName, as the held sticks are
--   ClubThrowNames.Attr.Gap         -- the folder's attribute: the seconds between one player's throws (ClubThrowConfig's
--                                   -- Gap, which ClubThrow publishes for the DANCE HUD's cooldown)
--   ClubThrowNames.Attr.Throw       -- the string attribute on an NPC thrower's model with the client animation switch on:
--                                   -- its last throw packed by ClubNpcThrow (the stamp and the aim), which each client
--                                   -- releases on its own clock (ClubNpcSticks)
--   ClubThrowNames.Marker.Release   -- the throw animation's keyframe marker where the stick leaves the hand
--   ClubThrowNames.Class.<c>        -- class names made or found (FindFirstChildOfClass, IsA)
--   ClubThrowNames.AssetPrefix      -- an uploaded animation's id prefix
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubThrowNames. Mirror of studio/club/client/ClubThrowNames.luau in the
-- project folder.
local ClubThrowNames = {}

ClubThrowNames.Module = table.freeze({
	ClubThrow = "ClubThrow",
	ClubThrowFlight = "ClubThrowFlight",
	ClubStickFloor = "ClubStickFloor",
	ClubNpcThrow = "ClubNpcThrow",
	NpcAnimSlots = "NpcAnimSlots",
	NpcAnimNames = "NpcAnimNames",
})
ClubThrowNames.Inst = table.freeze({ Floor = "ClubFloorSticks" })
ClubThrowNames.Attr = table.freeze({ Gap = "ThrowGap", Throw = "NpcThrow" })
ClubThrowNames.Marker = table.freeze({ Release = "Release" })
ClubThrowNames.Class = table.freeze({
	Folder = "Folder",
	Model = "Model",
	Humanoid = "Humanoid",
	Animator = "Animator",
	Animation = "Animation",
	BasePart = "BasePart",
	PointLight = "PointLight",
})
ClubThrowNames.AssetPrefix = "rbxassetid://"

return table.freeze(ClubThrowNames)
