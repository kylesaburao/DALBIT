--!strict
-- The updraft's names: every name the updraft's scripts (ServerScriptService.DalbitPlayer.Updraft and
-- ReplicatedStorage.DalbitPlayer.Updraft) use to publish or find an instance that Kit.Updraft doesn't name, so none of
-- them writes one as a literal. The zones' kinds, the edges' owners and axes are UpdraftRules' (UpdraftRules.Kind,
-- .Owner, .Axis). A module is required by its own name written out, so the type checker resolves it. Pure Luau: no
-- Roblox API, so the offline tests read it (studio/player/tests/updraft.luau).
--   UpdraftNames.Attr.<a>    -- attributes on the published Configuration (Kit.Updraft.Config): NetBottom
--   UpdraftNames.Class.<c>   -- the classes the scripts find a character's children by (FindFirstChildOfClass):
--                            -- PlayerNames.Roblox's (the player system's shared names)
--   UpdraftNames.Instance.<i> -- the names the scripts give their own instances: the carry's attachment and its
--                             -- LinearVelocity (Updraft), the gust's AudioPlayer and AudioEmitter, a streak, and the
--                             -- prefix of an edge's piece Configurations (Piece1, Piece2, ...), and the Folder of
--                             -- the owners' frames under the published Configuration (a Configuration per owner,
--                             -- named by its UpdraftRules.Owner key)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.UpdraftNames. Mirror of studio/player/client/UpdraftNames.luau in the
-- project folder.
local PlayerNames = require("./PlayerNames")

local UpdraftNames = {}

UpdraftNames.Attr = table.freeze({
	NetBottom = "NetBottom",
})

UpdraftNames.Class = table.freeze({
	Humanoid = PlayerNames.Roblox.Humanoid,
})

UpdraftNames.Instance = table.freeze({
	UpdraftAttachment = "UpdraftAttachment",
	Updraft = "Updraft",
	UpdraftGust = "UpdraftGust",
	UpdraftGustEmitter = "UpdraftGustEmitter",
	Streak = "Streak",
	Piece = "Piece",
	Frames = "Frames",
})

return table.freeze(UpdraftNames)
