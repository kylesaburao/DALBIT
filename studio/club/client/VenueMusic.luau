--!strict
-- A venue's music, for the client scripts that follow its song (brief 46 item 42; the deck on air, brief 61 item 193.5).
--   VenueMusic.of(venue: string, scope: Scope.Scope) -> () -> Instance?
--       -- a reader of the venue's house AudioPlayer, nil while it isn't there. ECLIPSE (VenueNames.Default):
--       -- DancePlay.musicOf's, the Music value of its Rig. Any other: the player tagged Kit.Sound.PlacedTag whose
--       -- Kit.Sound.PlacedZoneAttribute is the entry's Zone (Kit.ShowVenues), kept current as tagged players stream in
--       -- and out; the connections are scope's. May yield (DalbitPlayer's arrival), so a caller's setup runs in its own
--       -- thread; the reader does not yield. An id with no Kit.ShowVenues entry is an error. DanceHudVenue hands it to
--       -- DancePlay, which composes the deck on air itself
--   VenueMusic.song(venue: string, scope: Scope.Scope, warn: ClubWarn.Warner) -> ClubMusic.Song
--       -- the song the venue's readers follow (ClubShake, DanceBounce, DjScreens, DjGear): ClubMusic.song over of's
--       -- reader, the player DJ's on-air composer for the entry's Zone (PlayerOnAir.new: while a player DJ holds the
--       -- venue's music, the deck on air with its key, TimePosition, PlaybackSpeed and paused) and the house track:
--       -- DanceTempo.track's key and seconds, paused while SoundNames' PausedAt is a number. The composer's watches are
--       -- scope's. It is made by PlayerOnAir.await (DalbitMix waited for while MixOnAir is there) under ClubMusic.onAirOf:
--       -- a place with no DalbitPlayer.MixOnAir, or one that fails to load, warns once through warn (by venue) and the
--       -- reader follows the house alone. May yield (as of does, for DalbitSound's arrival and DalbitMix's), so a
--       -- caller's setup runs in its own thread (each reader's VenueSets setup does)
-- State: each reader's own; the module holds none.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueMusic. Mirror of studio/club/client/VenueMusic.luau in the project
-- folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./ClubClientNames")
local ClubMusic = require("./ClubMusic")
local ClubWarn = require("./ClubWarn")
local DanceTempo = require("./DanceTempo")
local PlayerOnAir = require("./PlayerOnAir")
local VenueNames = require("./VenueNames")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local VenueMusic = {}

function VenueMusic.of(venue: string, scope: Scope.Scope): () -> Instance?
	if venue == VenueNames.Default then
		ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer)
		-- required once its folder has arrived (a string require does not wait for replication)
		local DancePlay = require("../DalbitPlayer/DancePlay")
		local reader, release = DancePlay.musicOf()
		scope:add(release)
		return reader
	end
	local entry = Kit.ShowVenues[venue]
	if entry == nil then
		error("VenueMusic: no venue " .. venue)
	end
	local zone: string = entry.Zone
	local music: Instance? = nil
	local function take(inst: Instance)
		if inst:GetAttribute(Kit.Sound.PlacedZoneAttribute) == zone then
			music = inst
		end
	end
	for _, inst in CollectionService:GetTagged(Kit.Sound.PlacedTag) do
		take(inst)
	end
	scope:add(CollectionService:GetInstanceAddedSignal(Kit.Sound.PlacedTag):Connect(take))
	scope:add(CollectionService:GetInstanceRemovedSignal(Kit.Sound.PlacedTag):Connect(function(inst: Instance)
		if inst == music then
			music = nil
		end
	end))
	return function(): Instance?
		return music
	end
end

function VenueMusic.song(venue: string, scope: Scope.Scope, warn: ClubWarn.Warner): ClubMusic.Song
	local house = VenueMusic.of(venue, scope)
	ReplicatedStorage:WaitForChild(N.Inst.DalbitSound)
	-- required once its folder has arrived (a string require does not wait for replication)
	local SoundNames = require("../DalbitSound/SoundNames")
	local pausedAt = SoundNames.Attr.PausedAt
	local function track(player: Instance): (string?, number?, boolean)
		local key, seconds = DanceTempo.track(player)
		return key, seconds, type(player:GetAttribute(pausedAt)) == "number"
	end
	local zone: string = Kit.ShowVenues[venue].Zone
	local onAir = ClubMusic.onAirOf(function(): (ClubMusic.OnAir?, string?)
		return PlayerOnAir.await(zone, scope)
	end, warn, venue)
	return ClubMusic.song(house, onAir, track)
end

return table.freeze(VenueMusic)
