--!strict
-- The sound system's names (README section 14): every string the DalbitSound scripts use as a name for something the
-- system owns (its modules and folder, the instances it makes, the attributes it publishes), so no sound script writes
-- one as a literal. Pure Luau, no Roblox API: the server (ServerScriptService.DalbitSound), the clients and the offline
-- tests (studio/sound/tests/soundnames.luau) read one table.
--   SoundNames.Module.<m>  -- the folder (DalbitSound, in ReplicatedStorage and ServerScriptService) and its modules
--   SoundNames.Inst.<i>    -- instances the system makes or finds by name: ReplicatedStorage.SoundSync and its
--                          -- Footsteps Configuration (Materials, Groups), a character's Running sound (the engine's
--                          -- RbxCharacterSounds name, which an NPC's own copies) and an NPC's RunningEmitter
--   SoundNames.Class.<c>   -- Roblox class names the scripts find children by (FindFirstChildOfClass) or check (IsA)
--   SoundNames.Attr.<a>    -- attributes: a playlist player's (Track, TrackStart, NextStart, PausedAt, NextAsset, and
--                          -- Zone: its Kit.Sound.Playlists zone, set with the tag; a placed player's
--                          -- Kit.Sound.PlacedZoneAttribute is this name too),
--                          -- SoundSync's (Tag, TailTag, Tolerance), SoundSync.Footsteps' (Interval, Probe, NpcTag, the Npc
--                          -- values), a footstep group's (Volume, Speed) and a footstep sound's own volume and speed
--                          -- as Footsteps first saw them (OwnVolume, OwnSpeed; set on this client only)
--   SoundNames.Prefix.<p>  -- the prefixes of names built per zone or per key: SoundSync's Track_, Paused_, List_,
--                          -- Crossfade_ (a zone's overlap in seconds, absent when none) and Handed_ (true while the
--                          -- zone's music is handed to a player DJ's decks, Playlists.hand)
--                          -- <zone> for the STAFF panel, and Npc<Key> per Kit.Sound.Footsteps.Npc key
--   SoundNames.ListSeparator -- what joins a zone's list in SoundSync's List_<zone>
--   SoundNames.npc(key)    -- the Footsteps attribute holding Kit.Sound.Footsteps.Npc[key]: Npc and the key
--                          -- capitalised (asset: NpcAsset)
-- ModuleScript at ReplicatedStorage.DalbitSound.SoundNames. Mirror of studio/sound/client/SoundNames.luau in the
-- project folder.
local SoundNames = {}

SoundNames.Module = table.freeze({
	Folder = "DalbitSound",
	Names = "SoundNames",
	Playlists = "Playlists",
	Ambience = "Ambience",
	Shuffle = "Shuffle",
	Transport = "Transport",
	MusicState = "MusicState",
	PlaylistRules = "PlaylistRules",
	RoomAt = "RoomAt",
})

SoundNames.Inst = table.freeze({
	SoundSync = "SoundSync",
	Footsteps = "Footsteps",
	Materials = "Materials",
	Groups = "Groups",
	Running = "Running",
	RunningEmitter = "RunningEmitter",
})

SoundNames.Class = table.freeze({
	Humanoid = "Humanoid",
	AudioPlayer = "AudioPlayer",
})

SoundNames.Prefix = table.freeze({
	Track = "Track_",
	Paused = "Paused_",
	List = "List_",
	Crossfade = "Crossfade_",
	Handed = "Handed_",
	HandAt = "HandAt_", -- server time of the transition to the decks, absent while the house plays
	LocalDj = "LocalDj_", -- MixEngine's client-only immediate monitoring override
	Npc = "Npc",
})

SoundNames.Attr = table.freeze({
	Track = "Track",
	TrackStart = "TrackStart",
	NextStart = "NextStart",
	PausedAt = "PausedAt",
	NextAsset = "NextAsset",
	Tag = "Tag",
	TailTag = "TailTag",
	Tolerance = "Tolerance",
	Interval = "Interval",
	Probe = "Probe",
	NpcTag = "NpcTag",
	NpcAsset = "NpcAsset",
	NpcVolume = "NpcVolume",
	NpcSpeed = "NpcSpeed",
	NpcMode = "NpcMode",
	NpcNear = "NpcNear",
	NpcFar = "NpcFar",
	NpcMoving = "NpcMoving",
	Volume = "Volume",
	Speed = "Speed",
	OwnVolume = "OwnVolume",
	OwnSpeed = "OwnSpeed",
	Zone = "Zone",
})

SoundNames.ListSeparator = ","

function SoundNames.npc(key: string): string
	return SoundNames.Prefix.Npc .. string.upper(string.sub(key, 1, 1)) .. string.sub(key, 2)
end

return table.freeze(SoundNames)
