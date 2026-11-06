--!strict
-- ECLIPSE's names (Architecture pattern P2): the club's one frozen table of the names more than one club file uses,
-- each written here once. The client tables (ClubClientNames, DanceHudNames, RaveRigNames, DjGear's own) keep the names
-- only their files use and re-export these from here; ClubLifeNames (ServerScriptService) keeps its own copies, which
-- the offline test (studio/club/tests/clubnames.luau) checks are spelled the same. Pure Luau, no Roblox API, so that
-- test reads it and checks Config against Kit.ClubLife.Client.
--   ClubNames.Inst.ClubLife    -- ReplicatedStorage.ClubLife, the Configuration ClubLife.server publishes the club's
--                              -- client values on (Kit.ClubLife.Client, Geometry, the Anim_ ids)
--   ClubNames.Inst.DalbitClub  -- the club's module folders (ReplicatedStorage.DalbitClub, ServerScriptService.DalbitClub);
--                              -- the ServerStorage folder of the club's state is Kit.ClubLife.Event.folder
--   ClubNames.Config.<n>       -- ReplicatedStorage.ClubLife's attributes that are Kit.ClubLife.Client's keys, those more
--                              -- than one club file reads (same name as the key)
--   ClubNames.Geometry.<n>     -- ReplicatedStorage.ClubLife's attributes ClubLife.server sets itself: the club box, the
--                              -- vestibule, the pit's centre and radii
--   ClubNames.AnimPrefix       -- the prefix of ClubLife's Anim_<Name> attributes (one per Kit.ClubLife.Anim id)
--   ClubNames.Signal.<n>       -- the Rig model's attributes ClubRig writes as it runs: Drop (the drop count), Beat (the
--                              -- bass pulse), Swell (the swell's lift), Burst (true through a burst); the rig's Cue
--                              -- attribute is BuildNames.Rig.Cue. A rig with no ClubRig has Swell alone, from
--                              -- VenueRigSession
--   ClubNames.Cue.<c>          -- the Rig's Cue values besides the default: Scan, Strobe, Hold, Off. The default cue
--                              -- (the music's show) is BuildNames.Rig.CueDefault, read from BuildNames
--   ClubNames.Player.<n>       -- the local player's attributes the club owns: ClubShakeScale (the DANCE HUD's shake
--                              -- slider sets it, ClubShake reads it)
--   ClubNames.Module.ClubStickTool -- the glowsticks' hotbar Tool's owner module in ServerScriptService.DalbitClub,
--                              -- found by this name (the player system's Emotes.server calls it)
--   ClubNames.Tool.Glowsticks  -- the name of each player's glowsticks Tool (ClubStickTool makes it)
--   ClubNames.ListSep, .PairSep -- how Kit.ClubLife.Client joins a list ("a,b") and a map's pairs ("a=1")
-- export type ClubNames: this table's shape.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubNames. Mirror of studio/club/client/ClubNames.luau in the project
-- folder.

local ClubNames = table.freeze({
	Inst = table.freeze({
		ClubLife = "ClubLife",
		DalbitClub = "DalbitClub",
	}),
	Config = table.freeze({
		-- the player attribute that holds the reduce motion setting
		ReduceMotion = "ReduceMotion",
		-- the SkySync attribute that is true while the club event is on
		EventAttribute = "EventAttribute",
		-- the attribute ClubRig writes its wash colour to, on its own client's ClubLife
		StickWashAttribute = "StickWashAttribute",
		-- the DJs' roles and gear
		DjRole = "DjRole",
		DjPrimary = "DjPrimary",
		DjGearUntil = "DjGearUntil",
		-- ClubLife's bodies
		CrowdFolder = "CrowdFolder",
		-- the music's timing
		BarBeats = "BarBeats",
		PhraseBeats = "PhraseBeats",
		LockTick = "LockTick",
		SeekJump = "SeekJump",
		CueLead = "CueLead",
		-- the shake slider's default (ClubShake's scale while ClubShakeScale is unset)
		ShakeSliderDefault = "ShakeSliderDefault",
	}),
	Geometry = table.freeze({
		ClubMin = "ClubMin",
		ClubMax = "ClubMax",
		VestibuleMin = "VestibuleMin",
		VestibuleMax = "VestibuleMax",
		PitCenter = "PitCenter",
		PitRadii = "PitRadii",
	}),
	AnimPrefix = "Anim_",
	Signal = table.freeze({
		Drop = "Drop",
		Beat = "Beat",
		Swell = "Swell",
		Burst = "Burst",
	}),
	Cue = table.freeze({
		Scan = "Scan",
		Strobe = "Strobe",
		Hold = "Hold",
		Off = "Off",
	}),
	Player = table.freeze({
		ClubShakeScale = "ClubShakeScale",
	}),
	Module = table.freeze({
		ClubStickTool = "ClubStickTool",
	}),
	Tool = table.freeze({
		Glowsticks = "Glowsticks",
	}),
	ListSep = ",",
	PairSep = "=",
})

export type ClubNames = typeof(ClubNames)

return ClubNames
