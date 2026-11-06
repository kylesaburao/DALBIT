--!strict
-- The show venue the local player is in, for the DANCE HUD (brief 46 item 42): thin glue over VenueHere and
-- DanceHudRules.venueAttributes. It keeps the LocalPlayer's attributes: DanceHudNames.Attr.VenueHere (the venue id, unset
-- outside the venues; its changed signal is every venue change, a direct one between venues included) and each venue's
-- Names.InVenue, true inside that venue alone (ECLIPSE's is Kit.ClubLife.Client.InClubAttribute, the stadium's
-- InHanmadang); the InVenue attributes are written first, so a reader woken by the signal sees them current.
--   DanceHudVenue.new(deps) -> Venue   deps: { player; life (ReplicatedStorage.ClubLife); showVenues (Kit.ShowVenues);
--                                      musicOf (DancePlay.musicOf) }. All outside the venues to begin with
--   venue.id() -> string?              the venue the player is in
--   venue.beat() -> string             the venue a dance follows: id(), else ECLIPSE
--   venue.life() -> Instance           beat()'s published Configuration; ReplicatedStorage.ClubLife, warned once, while
--                                      a venue's has gone
--   venue.music() -> Instance?         beat()'s zone AudioPlayer (DancePlay.musicOf's reader for each venue)
--   venue.changed                      the signal above
--   venue.check(position?)             what the attributes say from now on: the venue position is in (VenueHere.at); nil
--                                      position, no character: outside them
--   venue.destroy()                    ends the music readers' watches
-- The venue rule's pure part is tested by studio/club/tests/dancehud.luau; the rest needs the place.
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudVenue. Mirror of studio/club/client/DanceHudVenue.luau in the
-- project folder.
local DanceHudNames = require("./DanceHudNames")
local DanceHudRules = require("./DanceHudRules")
local VenueHere = require("./VenueHere")
local VenueNames = require("./VenueNames")

local ATTRIBUTE = DanceHudNames.Attr.VenueHere

export type Deps = {
	player: Player,
	life: Instance,
	showVenues: { [string]: DanceHudRules.VenueEntry },
	musicOf: (venue: string?) -> (() -> Instance?, () -> ()),
}
export type Venue = {
	id: () -> string?,
	beat: () -> string,
	life: () -> Instance,
	music: () -> Instance?,
	changed: RBXScriptSignal,
	check: (position: Vector3?) -> (),
	destroy: () -> (),
}

local DanceHudVenue = {}

function DanceHudVenue.new(deps: Deps): Venue
	local player = deps.player
	local readers: { [string]: () -> Instance? } = {}
	local stops: { () -> () } = {}
	for id in deps.showVenues do
		if VenueHere.configName(id) ~= nil then
			local reader, stop = deps.musicOf(id)
			readers[id] = reader
			table.insert(stops, stop)
		end
	end

	local function write(here: string?)
		for name, on in DanceHudRules.venueAttributes(deps.showVenues, here) do
			player:SetAttribute(name, on)
		end
		player:SetAttribute(ATTRIBUTE, here)
	end
	write(nil)

	local function id(): string?
		local value = player:GetAttribute(ATTRIBUTE)
		return if type(value) == "string" then value else nil
	end
	local function beat(): string
		local here = id()
		return if here ~= nil then here else VenueNames.Default
	end

	local lifeWarned = false
	return {
		id = id,
		beat = beat,
		life = function(): Instance
			local here = beat()
			local config = if here == VenueNames.Default then deps.life else VenueHere.config(here)
			if config ~= nil then
				return config
			end
			if not lifeWarned then
				lifeWarned = true
				warn("DanceHudVenue: " .. here .. "'s Configuration has gone, so dances read ECLIPSE's tempos there")
			end
			return deps.life
		end,
		music = function(): Instance?
			local reader = readers[beat()]
			return if reader ~= nil then reader() else nil
		end,
		changed = player:GetAttributeChangedSignal(ATTRIBUTE),
		check = function(position: Vector3?)
			local here = if position ~= nil then VenueHere.at(position) else nil
			if here ~= id() then
				write(here)
			end
		end,
		destroy = function()
			for _, stop in stops do
				stop()
			end
			table.clear(stops)
		end,
	}
end

return table.freeze(DanceHudVenue)
