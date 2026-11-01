--!strict
-- The seated poses' Config (brief 34, b3-features-design section 1; the director's ruling: the pose ids live here, not
-- in Kit.Npc.Anim). Read by the emote wheel's pose page (SeatPosePlayer) and, from the server, by b1's NPC diners.
-- Pure Luau, no Roblox API: offline tests require it too.
--   SeatPoses.Ids[pose]       -- each pose's uploaded animation id (the user's uploads of SeatPoseNames.Upload[pose]);
--                                a pose whose id is 0 shows dimmed and doesn't play
--   SeatPoses.Order           -- the poses in the wheel's order (SeatPoseNames.Pose keys)
--   SeatPoses.Labels[pose]    -- each pose's full name (upper case, Kit.Display's screen text)
--   SeatPoses.Short[pose]     -- a pose's shorter name on the wheel's chip, where it has one (the user's, 2026-11-01:
--                                the full name doesn't fit the chip on one row at the Label size); else its Labels name
--   SeatPoses.PageLabel       -- the pose page's name on the wheel's hub
--   SeatPoses.FadeSeconds     -- seconds a pose takes to blend in and out
--   SeatPoses.AssetPrefix     -- the content prefix an id goes after in an AnimationId
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SeatPoses. Mirror of studio/player/client/SeatPoses.luau in the
-- project folder.
local N = require("./SeatPoseNames")
local P = N.Pose

export type Config = {
	Ids: { [string]: number },
	Order: { string },
	Labels: { [string]: string },
	Short: { [string]: string },
	PageLabel: string,
	FadeSeconds: number,
	AssetPrefix: string,
}

local SeatPoses: Config = table.freeze({
	Ids = table.freeze({
		[P.LeanBack] = 125056385163316,
		[P.CrossLegs] = 79664252472524,
		[P.ChinRest] = 95661740797183,
		[P.ArmOverBack] = 124760329345704,
	}),
	Order = table.freeze({ P.LeanBack, P.CrossLegs, P.ChinRest, P.ArmOverBack }),
	Labels = table.freeze({
		[P.LeanBack] = "LEAN BACK",
		[P.CrossLegs] = "CROSS LEGS",
		[P.ChinRest] = "CHIN ON HAND",
		[P.ArmOverBack] = "ARM OVER BACK",
	}),
	Short = table.freeze({
		[P.ChinRest] = "CHIN REST",
		[P.ArmOverBack] = "ARM BACK",
	}),
	PageLabel = "POSES",
	FadeSeconds = 0.4,
	AssetPrefix = "rbxassetid://",
})

return SeatPoses
