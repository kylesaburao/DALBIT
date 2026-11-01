--!strict
-- The updraft's names: every name the updraft's scripts (ServerScriptService.DalbitPlayer.Updraft and
-- ReplicatedStorage.DalbitPlayer.Updraft) use to publish or find an instance that Kit.Updraft doesn't name, so none of
-- them writes one as a literal. The zones' kinds, the edges' owners and axes are UpdraftRules' (UpdraftRules.Kind,
-- .Owner, .Axis). A module is required by its own name written out, so the type checker resolves it. Pure Luau: no
-- Roblox API, so the offline tests read it (studio/player/tests/updraft.luau).
--   UpdraftNames.Attr.<a>    -- attributes on the published Configuration (Kit.Updraft.Config): NetBottom
--   UpdraftNames.Class.<c>   -- the classes the scripts find a character's children by (FindFirstChildOfClass)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftNames. Mirror of studio/player/client/UpdraftNames.luau in the
-- project folder.
local UpdraftNames = {}

UpdraftNames.Attr = table.freeze({
	NetBottom = "NetBottom",
})

UpdraftNames.Class = table.freeze({
	Humanoid = "Humanoid",
})

return table.freeze(UpdraftNames)
