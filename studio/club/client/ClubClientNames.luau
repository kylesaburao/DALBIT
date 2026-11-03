--!strict
-- The names ECLIPSE's small client scripts (ClubShake, DanceBounce, StickColor) and DanceTempo use, so none of them
-- writes a name as a literal. The names other club files use too are ClubNames' (studio/club/client/ClubNames.luau),
-- re-exported here under this table's field names; the rest are written here once. Pure Luau: no Roblox API, so the
-- offline test (studio/club/tests/clubclient.luau) reads it and checks Config, Anim and Emotes against Kit.
--   ClubClientNames.Config.<n>    -- attributes of ReplicatedStorage.ClubLife: Kit.ClubLife.Client's keys (ClubLife
--                                 -- publishes them, same name and value)
--   ClubClientNames.Geometry.<n>  -- attributes of ReplicatedStorage.ClubLife that ClubLife.server sets itself: the
--                                 -- club box, the vestibule, the pit's centre and radii
--   ClubClientNames.AnimPrefix    -- the prefix of ClubLife's Anim_<Name> attributes (one per Kit.ClubLife.Anim id)
--   ClubClientNames.Anim.<n>      -- the Kit.ClubLife.Anim keys ClubShake plays (the primary DJ's drop hands-up)
--   ClubClientNames.Rig.<n>       -- the Rig model's attributes ClubRig writes (studio/build/Build/ClubRig.client)
--   ClubClientNames.Player.<n>    -- the local player's attributes others own: ClubShakeScale (the DANCE HUD's shake
--                                 -- slider sets it)
--   ClubClientNames.Emotes.<n>    -- attributes of ReplicatedStorage.DalbitPlayer.Emotes: Kit.Emotes' keys
--   ClubClientNames.Inst.<n>      -- instances found by name: folders, the club's rig, the Configurations
--   ClubClientNames.Character.<n> -- a character's parts and joint (Roblox's names)
--   ClubClientNames.Class.<n>     -- class names found or checked (FindFirstChildOfClass, IsA, Instance.new)
--   ClubClientNames.Bind.<n>      -- ClubShake's render-step bindings
--   ClubClientNames.AssetPrefix   -- an uploaded animation's id prefix
--   ClubClientNames.CueMapPrefix, .TempoPrefix -- the per-track attributes' prefixes on ReplicatedStorage.ClubLife
--   ClubClientNames.Venue.<v>     -- the shared beat's venue ids (ClubBeatPlace.source)
--   ClubClientNames.ListSep, .PairSep -- how Kit.ClubLife.Client joins a list ("a,b") and a map's pairs ("a=1")
-- Modules are required by the string form (require("./X")), so none is named here. The music player's attributes
-- (Track, TrackStart, PausedAt) are SoundNames.Attr's (studio/sound), which DanceTempo reads from that module.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubClientNames. Mirror of studio/club/client/ClubClientNames.luau in
-- the project folder.
local ClubNames = require("./ClubNames")

local Shared = ClubNames.Config
local ClubClientNames = {}

ClubClientNames.Config = table.freeze({
	-- the camera shake (ClubShake)
	ShakeClub = "ShakeClub",
	ShakePit = "ShakePit",
	ShakeRim = "ShakeRim",
	ShakeAngle = "ShakeAngle",
	ShakeMove = "ShakeMove",
	ShakeFreq = "ShakeFreq",
	ShakeSwellMin = "ShakeSwellMin",
	ShakeDrop = "ShakeDrop",
	ShakeDropDecay = "ShakeDropDecay",
	ShakeSliderDefault = Shared.ShakeSliderDefault,
	-- the DJs' roles and the drop hands-up (ClubShake)
	DjRole = Shared.DjRole,
	DjPrimary = Shared.DjPrimary,
	DjGearUntil = Shared.DjGearUntil,
	-- the player's reduce motion setting: the player attribute it names
	ReduceMotion = Shared.ReduceMotion,
	-- ClubLife's bodies
	CrowdFolder = Shared.CrowdFolder,
	-- the bounce (DanceBounce)
	BounceScan = "BounceScan",
	-- the glowsticks (StickColor)
	StickName = "StickName",
	StickScan = "StickScan",
	StickFade = "StickFade",
	StickColor = "StickColor",
	StickLightColor = "StickLightColor",
	StickWashAttribute = Shared.StickWashAttribute,
	-- the dances' tempo (DanceTempo)
	TempoFoldMin = "TempoFoldMin",
	TempoFoldMax = "TempoFoldMax",
	HardTracks = "HardTracks",
	HardCycle = "HardCycle",
	MaxRate = "MaxRate",
	BarBeats = Shared.BarBeats,
	SliderSteps = "SliderSteps",
	DoubleStep = "DoubleStep",
	LockGain = "LockGain",
	LockClamp = "LockClamp",
	LockTolerance = "LockTolerance",
	BounceDepth = "BounceDepth",
	BounceAttack = "BounceAttack",
	BounceDecay = "BounceDecay",
	BounceSkip = "BounceSkip",
	-- the shared beat's switches (ClubBeat's consumers: Kit.ClubLife.ShowBeat)
	ShowBeatShake = "ShowBeatShake",
	ShowBeatDjs = "ShowBeatDjs",
	ShowBeatDancers = "ShowBeatDancers",
	ShowBeatNpcs = "ShowBeatNpcs",
	ShowBeatEnergyStep = "ShowBeatEnergyStep",
	ShowBeatMaxLate = "ShowBeatMaxLate",
	-- the rig's beat pulse fade (ClubRig's live attribute of the same name)
	BeatDecay = "BeatDecay",
})

ClubClientNames.Geometry = ClubNames.Geometry

ClubClientNames.AnimPrefix = ClubNames.AnimPrefix
ClubClientNames.Anim = table.freeze({
	DjgHandsUp = "DjgHandsUp",
	DjHandsUp = "DjHandsUp",
})

ClubClientNames.Rig = table.freeze({
	Drop = ClubNames.Signal.Drop,
	Beat = ClubNames.Signal.Beat,
	Swell = ClubNames.Signal.Swell,
})

ClubClientNames.Player = ClubNames.Player

ClubClientNames.Emotes = table.freeze({
	TempoPrefix = "TempoPrefix",
	CueMapPrefix = "CueMapPrefix",
})

ClubClientNames.Inst = table.freeze({
	ClubLife = ClubNames.Inst.ClubLife,
	Dalbit = "Dalbit",
	Building = "Building",
	Rig = "Rig",
	ClubRig = "ClubRig",
	DalbitPlayer = "DalbitPlayer",
	Emotes = "Emotes",
	DalbitSound = "DalbitSound",
})

ClubClientNames.Character = table.freeze({
	RootPart = "HumanoidRootPart",
	LowerTorso = "LowerTorso",
	RootJoint = "Root", -- R15's LowerTorso joint to the HumanoidRootPart
})

ClubClientNames.Class = table.freeze({
	Model = "Model",
	Humanoid = "Humanoid",
	Animator = "Animator",
	Animation = "Animation",
	Motor6D = "Motor6D",
	AnimationConstraint = "AnimationConstraint",
	BasePart = "BasePart",
	PointLight = "PointLight",
	ParticleEmitter = "ParticleEmitter",
	ObjectValue = "ObjectValue",
	AudioPlayer = "AudioPlayer",
})

ClubClientNames.Bind = table.freeze({
	Undo = "ClubShakeUndo",
	Apply = "ClubShake",
})

ClubClientNames.AssetPrefix = "rbxassetid://"
-- the prefixes of ReplicatedStorage.ClubLife's per-track attributes: CueMap_<key> and Tempo_<key>
-- (Kit.ClubLife.CueMapAttribute and TempoAttribute)
ClubClientNames.CueMapPrefix = "CueMap_"
ClubClientNames.TempoPrefix = "Tempo_"
-- the venues a shared-beat source is built for (ClubBeatPlace); Eclipse is Kit.ClubLife.SoundZone
ClubClientNames.Venue = table.freeze({ Eclipse = "Eclipse" })
ClubClientNames.ListSep = ClubNames.ListSep
ClubClientNames.PairSep = ClubNames.PairSep

return table.freeze(ClubClientNames)
