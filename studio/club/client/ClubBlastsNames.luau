--!strict
-- ECLIPSE's blasts (README "ECLIPSE blasts"): the names ClubBlasts and its client script use that no other club table
-- exports, in one frozen table. Pure Luau, no Roblox API. The ClubLife attributes and instances already named are
-- ClubClientNames' (the reduce motion and wash attributes, ClubLife) and RaveRigNames' (the cue map prefix, the sound
-- system's folder); the music player's attributes SoundNames'; the player system's modules EmoteNames'.
--   ClubBlastsNames.Made.<m>   -- what ClubBlasts makes on this client: its folder in Workspace, the nozzle parts (by
--                              -- prefix and number), the confetti part, the fog points and the emitters
--   ClubBlastsNames.Life.<l>   -- the ReplicatedStorage.ClubLife attributes read here (Kit.ClubLife.Client's SeekJump,
--                              -- ClubNames.Config's)
--   ClubBlastsNames.Module.<m> -- the player system's folder and its names module, found by name before requiring
--   ClubBlastsNames.Class.<c>  -- class names checked with IsA
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubBlastsNames. Mirror of studio/club/client/ClubBlastsNames.luau in
-- the project folder.
local ClubNames = require("./ClubNames")

local ClubBlastsNames = table.freeze({
	Made = table.freeze({
		Folder = "ClubBlasts",
		NozzlePrefix = "Co2Nozzle_",
		Jet = "Co2Jet",
		Confetti = "Confetti",
		ConfettiWhite = "ConfettiWhite",
		ConfettiAccent = "ConfettiAccent",
		Fog = "BlastFog",
		FogBlast = "BlastFogStream",
		FogPuff = "BlastFogPuff",
	}),
	Life = table.freeze({ SeekJump = ClubNames.Config.SeekJump }),
	Module = table.freeze({ PlayerFolder = "DalbitPlayer", EmoteNames = "EmoteNames" }),
	Class = table.freeze({ AudioPlayer = "AudioPlayer" }),
})

return ClubBlastsNames
