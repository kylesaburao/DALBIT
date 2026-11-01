--!strict
-- The seated poses' names (brief 34, b3-features-design section 1): every string the pose modules use as a name, so
-- none writes one as a literal. Pure Luau, no Roblox API; its one require is PlayerNames (the player system's shared
-- names), whose names it re-exports under the keys its readers use.
--   SeatPoseNames.Pose.<p>       -- the four poses' keys, the keys of SeatPoses' Ids and Labels
--   SeatPoseNames.Upload.<p>     -- each pose's upload name (the Animation's name, docs/ops/rules.md "Asset names")
--   SeatPoseNames.Decision.<d>   -- what SeatPoseRules.pick decides for a picked pose
--   SeatPoseNames.Module.<m>     -- the pose modules, by name, in ReplicatedStorage.DalbitPlayer (PlayerNames.Module)
--   SeatPoseNames.PageKey        -- the emote wheel's pose page's group key
--   SeatPoseNames.Others.<o>     -- the names other systems own that the pose player finds: the shared folder
--                                -- (PlayerNames.Shared.Folder) and its Kit (PlaceNames.Kit, which the offline test
--                                -- checks this against)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SeatPoseNames. Mirror of studio/player/client/SeatPoseNames.luau in
-- the project folder.

local PlayerNames = require("./PlayerNames")
local MODULE = PlayerNames.Module

local Pose = table.freeze({
	LeanBack = "LeanBack",
	CrossLegs = "CrossLegs",
	ChinRest = "ChinRest",
	ArmOverBack = "ArmOverBack",
})

local SeatPoseNames = table.freeze({
	Pose = Pose,
	Upload = table.freeze({
		[Pose.LeanBack] = "SeatLeanBack",
		[Pose.CrossLegs] = "SeatCrossLegs",
		[Pose.ChinRest] = "SeatChinRest",
		[Pose.ArmOverBack] = "SeatArmOverBack",
	}),
	Decision = table.freeze({
		Play = "Play", -- start the pose (another one playing stops)
		Stop = "Stop", -- the pose playing was picked again: it stops
		Unknown = "Unknown", -- not one of the poses
		Unready = "Unready", -- its animation isn't uploaded yet (id 0)
		NotSeated = "NotSeated", -- the character isn't seated
		Holding = "Holding", -- the character holds something
	}),
	Module = table.freeze({
		SeatPoses = MODULE.SeatPoses,
		SeatPoseRules = MODULE.SeatPoseRules,
		SeatPosePlayer = MODULE.SeatPosePlayer,
	}),
	PageKey = "SeatPoses",
	Others = table.freeze({
		Shared = PlayerNames.Shared.Folder,
		Kit = "Kit",
	}),
})

export type SeatPoseNames = typeof(SeatPoseNames)

return SeatPoseNames
