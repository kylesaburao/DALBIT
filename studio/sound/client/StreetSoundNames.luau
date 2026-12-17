--!strict
-- The street soundscape's names (brief 34 item 3; README sections 14 and 23): every string the street sound scripts
-- (ServerScriptService.DalbitSound.StreetAmbience, the district's StreetSound client script and the pure
-- StreetSoundRules) use as a name, so none of them writes one as a literal. It is the single owner of the street and
-- traffic sound names: the district's context scripts (DistrictSound and Context, which write the attributes, CarMotion,
-- TaxiMotion and StreetSound, which read them) take them from here too. Pure Luau, no Roblox API.
--   StreetSoundNames.Module.<m> -- this system's street modules (ReplicatedStorage.DalbitSound and
--                               -- ServerScriptService.DalbitSound), and CarModel and DistrictPlan, the district's
--                               -- copies beside the StreetSound script (as Traffic names them)
--   StreetSoundNames.Inst.<i>   -- the Workspace folder StreetAmbience builds the street's emitters in, and the
--                               -- instances the scripts make: a siren's filter (after its key and Separator), a
--                               -- car's hum emitter, a crossing's chime
--   StreetSoundNames.Zone.<z>   -- the street zones: each zone's cell models are named Prefix.Cell, the zone, Separator
--                               -- and the cell's key; its carriers the zone, Separator and an index
--   StreetSoundNames.Asset.<a> -- the keys of StreetSoundConfig.Assets (each also a player's name)
--   StreetSoundNames.Cue.<c>    -- what a crossing plays on a beat (StreetSoundRules.crossingCue)
--   StreetSoundNames.Attr.<a>   -- attributes the StreetSound script reads, as DistrictSound and Traffic write them:
--                               -- its own (the hum and crossing values), a crossing carrier's Node and Phase, a car
--                               -- model's Loop and Slot
--   StreetSoundNames.Prefix.<p> -- per-index attribute prefixes (HumAsset<i>, HumVolume<i>), the hum players'
--                               -- (Hum<i>) and the cell models' prefixes
--   StreetSoundNames.Class.<c>  -- Roblox class names the scripts find children by
--   StreetSoundNames.Separator  -- what joins a zone to its cell key or carrier index
--   StreetSoundNames.AssetUri   -- an AudioPlayer's Asset before its id (the Mixer reads the id after it)
-- ModuleScript at ReplicatedStorage.DalbitSound.StreetSoundNames. Mirror of studio/sound/client/StreetSoundNames.luau
-- in the project folder.
local StreetSoundNames = {}

StreetSoundNames.Module = table.freeze({
	Names = "StreetSoundNames",
	Config = "StreetSoundConfig",
	Rules = "StreetSoundRules",
	Ambience = "StreetAmbience",
	CarModel = "CarModel",
	DistrictPlan = "DistrictPlan",
})

StreetSoundNames.Inst = table.freeze({
	Folder = "DalbitStreetSound",
	HumEmitter = "HumEmitter",
	Filter = "Filter",
	Chime = "CrossingChime",
})

StreetSoundNames.Zone = table.freeze({
	Market = "Market",
	Stalls = "Stalls",
	Pool = "Pool",
	Street = "Street",
	Siren = "Siren",
})

StreetSoundNames.Asset = table.freeze({
	MarketChatter = "MarketChatter",
	Siren = "Siren",
	CrossingChime = "CrossingChime",
	StallSizzle = "StallSizzle",
})

StreetSoundNames.Cue = table.freeze({
	Chime = "Chime",
	Tick = "Tick",
	Flash = "Flash",
})

StreetSoundNames.Attr = table.freeze({
	HumMode = "HumMode",
	HumNear = "HumNear",
	HumFar = "HumFar",
	CrossingTag = "CrossingTag",
	CrossingSteady = "CrossingSteady",
	Node = "Node",
	Phase = "Phase",
	InRange = "TrafficInRange", -- local visibility published by CarMotion
	Loop = "Loop",
	Slot = "Slot",
})

StreetSoundNames.Prefix = table.freeze({
	HumAsset = "HumAsset",
	HumVolume = "HumVolume",
	Hum = "Hum",
	Cell = "StreetSound_",
})

StreetSoundNames.Class = table.freeze({
	AudioPlayer = "AudioPlayer",
	AudioEmitter = "AudioEmitter",
	Model = "Model",
})

StreetSoundNames.Separator = "_"
StreetSoundNames.AssetUri = "rbxassetid://"

return table.freeze(StreetSoundNames)
