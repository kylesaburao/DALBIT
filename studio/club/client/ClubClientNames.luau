--!strict
-- The names ECLIPSE's small client scripts (ClubShake, DanceBounce, StickColor) and DanceTempo use, written here once
-- so none of them writes a name as a literal. Pure Luau: no Roblox API, so the offline test
-- (studio/club/tests/clubclient.luau) reads it and checks Config, Anim and Emotes against Kit.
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
--   ClubClientNames.ListSep, .PairSep -- how Kit.ClubLife.Client joins a list ("a,b") and a map's pairs ("a=1")
-- Modules are required by the string form (require("./X")), so none is named here. The music player's attributes
-- (Track, TrackStart, PausedAt) are SoundNames.Attr's (studio/sound), which DanceTempo reads from that module.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubClientNames. Mirror of studio/club/client/ClubClientNames.luau in
-- the project folder.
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
	ShakeSliderDefault = "ShakeSliderDefault",
	-- the DJs' roles and the drop hands-up (ClubShake)
	DjRole = "DjRole",
	DjPrimary = "DjPrimary",
	DjGearUntil = "DjGearUntil",
	-- the player's reduce motion setting: the player attribute it names
	ReduceMotion = "ReduceMotion",
	-- ClubLife's bodies
	CrowdFolder = "CrowdFolder",
	-- the bounce (DanceBounce)
	BounceScan = "BounceScan",
	-- the glowsticks (StickColor)
	StickName = "StickName",
	StickScan = "StickScan",
	StickFade = "StickFade",
	StickColor = "StickColor",
	StickLightColor = "StickLightColor",
	StickWashAttribute = "StickWashAttribute",
	-- the dances' tempo (DanceTempo)
	TempoFoldMin = "TempoFoldMin",
	TempoFoldMax = "TempoFoldMax",
	HardTracks = "HardTracks",
	HardCycle = "HardCycle",
	MaxRate = "MaxRate",
	BarBeats = "BarBeats",
	SliderSteps = "SliderSteps",
	DoubleStep = "DoubleStep",
	LockGain = "LockGain",
	LockClamp = "LockClamp",
	LockTolerance = "LockTolerance",
	BounceDepth = "BounceDepth",
	BounceAttack = "BounceAttack",
	BounceDecay = "BounceDecay",
	BounceSkip = "BounceSkip",
})

ClubClientNames.Geometry = table.freeze({
	ClubMin = "ClubMin",
	ClubMax = "ClubMax",
	VestibuleMin = "VestibuleMin",
	VestibuleMax = "VestibuleMax",
	PitCenter = "PitCenter",
	PitRadii = "PitRadii",
})

ClubClientNames.AnimPrefix = "Anim_"
ClubClientNames.Anim = table.freeze({
	DjgHandsUp = "DjgHandsUp",
	DjHandsUp = "DjHandsUp",
})

ClubClientNames.Rig = table.freeze({
	Drop = "Drop",
	Beat = "Beat",
	Swell = "Swell",
})

ClubClientNames.Player = table.freeze({ ClubShakeScale = "ClubShakeScale" })

ClubClientNames.Emotes = table.freeze({
	TempoPrefix = "TempoPrefix",
	CueMapPrefix = "CueMapPrefix",
})

ClubClientNames.Inst = table.freeze({
	ClubLife = "ClubLife",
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
ClubClientNames.ListSep = ","
ClubClientNames.PairSep = "="

return table.freeze(ClubClientNames)
