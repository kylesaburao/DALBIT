--!strict
-- A venue's music player, for the client scripts that follow its song (ClubShake, DanceBounce; brief 46 item 42).
--   VenueMusic.of(venue: string, scope: Scope.Scope) -> () -> Instance?
--       -- a reader of the venue's AudioPlayer, nil while it isn't there. ECLIPSE (VenueNames.Default): DancePlay.musicOf's,
--       -- the Music value of its Rig. Any other: the player tagged Kit.Sound.PlacedTag whose Kit.Sound.PlacedZoneAttribute
--       -- is the entry's Zone (Kit.ShowVenues), kept current as tagged players stream in and out; the connections are
--       -- scope's. May yield (DalbitPlayer's arrival), so a caller's setup runs in its own thread; the reader does not
--       -- yield. An id with no Kit.ShowVenues entry is an error.
-- State: each reader's own; the module holds none.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueMusic. Mirror of studio/club/client/VenueMusic.luau in the project
-- folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./ClubClientNames")
local VenueNames = require("./VenueNames")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local VenueMusic = {}

function VenueMusic.of(venue: string, scope: Scope.Scope): () -> Instance?
	if venue == VenueNames.Default then
		ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer)
		-- required once its folder has arrived (a string require does not wait for replication)
		local DancePlay = require("../DalbitPlayer/DancePlay")
		local reader = DancePlay.musicOf()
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

return table.freeze(VenueMusic)
