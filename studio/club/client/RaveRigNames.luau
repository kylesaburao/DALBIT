--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): every instance and attribute name RaveRig reads off the place that no other
-- module exports, in one frozen table, so RaveRig writes none as a literal; the names other club files use too are
-- ClubNames' (studio/club/client/ClubNames.luau), re-exported here under this table's field names. Pure Luau, no
-- Roblox API. The rave's own
-- names (levels, scopes, drive modes, the Rave_ values) are RaveNames'; the music player's attributes SoundNames'; the
-- loop's rings HaloShow.RINGS.
--   RaveRigNames.Place.<p>   -- the building's root folders in Workspace (Build's)
--   RaveRigNames.Module.<m>  -- the modules RaveRig finds outside its own folder (the sound system's names)
--   RaveRigNames.Sky.<s>     -- Sky.server's ReplicatedStorage folder (its event flag is ClubLife's EventAttribute)
--   RaveRigNames.Life.<l>    -- ReplicatedStorage.ClubLife and the attributes RaveRig reads on it by name
--                            -- (Kit.ClubLife.Client): the event flag's and reduce motion's names, and the per-track
--                            -- prefixes (Kit.ClubLife.CueMapAttribute, TempoAttribute)
--   RaveRigNames.Haze.<h>    -- the haze machines' puff values on ClubLife (Kit.ClubLife.Rave.Haze, published as
--                            -- RaveHaze_<Name>)
--   RaveRigNames.Rig.<r>     -- the club rig's instances (Build's Rig model and Club's fixtures), by name
--   RaveRigNames.RigAttr.<a> -- the ClubRig script's build attributes RaveRig reads
--   RaveRigNames.PartAttr.<a> -- attributes on the rig's parts: a laser beam target's Index, a head tilt's Pivot, a
--                            -- VIP head's VipLo
--   RaveRigNames.Live.<a>    -- the attributes ClubRig keeps on the Rig model as it runs (and the staff's Cue)
--   RaveRigNames.Made.<m>    -- what RaveRig makes: each haze machine's puff emitter
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigNames. Mirror of studio/club/client/RaveRigNames.luau in the
-- project folder.

local ClubNames = require("./ClubNames")

local RaveRigNames = table.freeze({
	Place = table.freeze({ Root = "Dalbit", Building = "Building" }),
	Module = table.freeze({ SoundFolder = "DalbitSound", SoundNames = "SoundNames" }),
	Sky = table.freeze({ Sync = "SkySync" }),
	Life = table.freeze({
		Folder = ClubNames.Inst.ClubLife,
		EventAttribute = ClubNames.Config.EventAttribute,
		ReduceMotion = ClubNames.Config.ReduceMotion,
		CueMapPrefix = "CueMap_",
		TempoPrefix = "Tempo_",
	}),
	Haze = table.freeze({
		Prefix = "RaveHaze_",
		Burst = "Burst",
		PeakBurst = "PeakBurst",
		Tone = "Tone",
		PuffSpeed = "PuffSpeed",
		PuffDrag = "PuffDrag",
		PuffSpread = "PuffSpread",
		PuffGrow = "PuffGrow",
		Emission = "Emission",
	}),
	Rig = table.freeze({
		Model = "Rig",
		Script = "ClubRig",
		Halo = "Halo",
		RingPrefix = "Ring_",
		Corona = "Corona",
		Glow = "Glow",
		Lasers = "Lasers",
		Lens = "Lens",
		Origin = "Origin",
		Heads = "Heads",
		Pan = "Pan",
		Tilt = "Tilt",
		Pars = "Pars",
		Wash = "Wash",
		Haze = "Haze",
		Nozzle = "Nozzle",
		Music = "Music",
		DjLight = "DjLight",
	}),
	RigAttr = table.freeze({
		Dim = "Dim",
		GlowMin = "GlowMin",
		CoronaGlow = "CoronaGlow",
		CoronaBrightness = "CoronaBrightness",
		FlashOn = "FlashOn",
		FlashMaxRate = "FlashMaxRate",
		DropTime = "DropTime",
		LaserT = "LaserT",
		LaserFan = "LaserFan",
		LaserRise = "LaserRise",
		LaserTilt = "LaserTilt",
		LaserSweep = "LaserSweep",
		LaserMax = "LaserMax",
		LaserMinY = "LaserMinY",
		BeamFadeSteps = "BeamFadeSteps",
		White = "White",
		LensWhite = "LensWhite",
		WashA = "WashA",
		LensA = "LensA",
		PitMin = "PitMin",
		PitMax = "PitMax",
		VipPeriod = "VipPeriod",
	}),
	PartAttr = table.freeze({ Index = "Index", Pivot = "Pivot", VipLo = "VipLo" }),
	Live = table.freeze({
		Cue = "Cue",
		Beat = ClubNames.Signal.Beat,
		Drop = ClubNames.Signal.Drop,
		Burst = ClubNames.Signal.Burst,
		Swell = ClubNames.Signal.Swell,
	}),
	Made = table.freeze({ Puff = "Puff" }),
})

return RaveRigNames
