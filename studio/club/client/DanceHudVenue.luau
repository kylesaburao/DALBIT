--!strict
-- The show venue the local player is in, for the DANCE HUD (brief 46 item 42): thin glue over VenueHere and
-- DanceHudRules.venueAttributes. It keeps the LocalPlayer's attributes: DanceHudNames.Attr.VenueHere (the venue id, unset
-- outside the venues; its changed signal is every venue change, a direct one between venues included) and each venue's
-- Names.InVenue, true inside that venue alone (ECLIPSE's is Kit.ClubLife.Client.InClubAttribute, the stadium's
-- InHanmadang); the InVenue attributes are written first, so a reader woken by the signal sees them current.
--   DanceHudVenue.new(deps) -> Venue   deps: { player; life (ReplicatedStorage.ClubLife); houseEventOn and
--                                      houseEventChanged (DancePlay.eventOf's two results) }. All outside the venues to
--                                      begin with
--   venue.id() -> string?              the venue the player is in
--   venue.beat() -> string             the venue a dance follows: id(), else ECLIPSE
--   venue.life() -> Instance           beat()'s published Configuration; ReplicatedStorage.ClubLife, warned once, while
--                                      a venue's has gone
--   venue.music() -> Instance?         beat()'s zone AudioPlayer (VenueMusic.of's reader for each venue)
--   venue.hard() -> { string }?        beat()'s own hard set (VenueSets.hardOf, as the bounce's); nil for ECLIPSE, whose
--                                      published one DanceTempo.hyped takes
--   venue.eventOn() -> boolean         beat()'s event: ECLIPSE's the house's; another venue's its own (VenueSets.eventOf,
--                                      as the bounce's rule)
--   venue.eventChanged                 fires when beat()'s event changes
--   venue.changed                      the signal above
--   venue.check(position?)             what the attributes say from now on: the venue position is in (VenueHere.at); nil
--                                      position, no character: outside them
--   venue.destroy()                    ends the music readers' and the events' watches (their scope)
-- The venue rule's pure part is tested by studio/club/tests/dancehud.luau; the rest needs the place.
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudVenue. Mirror of studio/club/client/DanceHudVenue.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubWarn = require("./ClubWarn")
local DanceHudNames = require("./DanceHudNames")
local DanceHudRules = require("./DanceHudRules")
local VenueHere = require("./VenueHere")
local VenueMusic = require("./VenueMusic")
local VenueNames = require("./VenueNames")
local VenueSets = require("./VenueSets")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local VenueCrowdRules = require("../DalbitSky/VenueCrowdRules")

local ATTRIBUTE = DanceHudNames.Attr.VenueHere
local BINDABLE = "BindableEvent"
local warnOnce = ClubWarn.new("DanceHudVenue", warn)

export type Deps = {
	player: Player,
	life: Instance,
	houseEventOn: () -> boolean,
	houseEventChanged: RBXScriptSignal,
}
export type Venue = {
	id: () -> string?,
	beat: () -> string,
	life: () -> Instance,
	music: () -> Instance?,
	hard: () -> { string }?,
	eventOn: () -> boolean,
	eventChanged: RBXScriptSignal,
	changed: RBXScriptSignal,
	check: (position: Vector3?) -> (),
	destroy: () -> (),
}

local DanceHudVenue = {}

function DanceHudVenue.new(deps: Deps): Venue
	local player = deps.player
	local scope = Scope.new()
	local readers: { [string]: () -> Instance? } = {}
	local hards: { [string]: { string } } = {}
	for id, entry in Kit.ShowVenues do
		if VenueHere.configName(id) ~= nil then
			readers[id] = VenueMusic.of(id, scope)
			if id ~= VenueNames.Default then
				hards[id] = VenueSets.hardOf(entry, Kit.Sound.Party)
			end
		end
	end

	local function write(here: string?)
		for name, on in DanceHudRules.venueAttributes(Kit.ShowVenues, here) do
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

	-- each venue's own event attribute; the one relay of the house's and the venues' event changes
	local eventAttributes: { [string]: string } = {}
	for owner in hards do
		eventAttributes[owner] = VenueCrowdRules.eventAttribute(Kit.ShowCrowd, owner)
	end
	local relay = Instance.new(BINDABLE) :: BindableEvent
	local alive = true
	scope:add(deps.houseEventChanged:Connect(function()
		if beat() == VenueNames.Default then
			relay:Fire()
		end
	end))
	-- the sky server's Configuration may not have arrived, so it is waited for in its own thread
	task.spawn(function()
		local crowd = Kit.ShowCrowd
		local config = ReplicatedStorage:WaitForChild(crowd.folder):WaitForChild(crowd.name)
		if not alive then
			return
		end
		for owner, attribute in eventAttributes do
			scope:add(config:GetAttributeChangedSignal(attribute):Connect(function()
				if beat() == owner then
					relay:Fire()
				end
			end))
		end
	end)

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
		hard = function(): { string }?
			return hards[beat()]
		end,
		eventOn = function(): boolean
			local attribute = eventAttributes[beat()]
			if attribute == nil then
				return deps.houseEventOn()
			end
			return VenueSets.eventOf(ReplicatedStorage, Kit.ShowCrowd, attribute, warnOnce)
		end,
		eventChanged = relay.Event,
		changed = player:GetAttributeChangedSignal(ATTRIBUTE),
		check = function(position: Vector3?)
			local here = if position ~= nil then VenueHere.at(position) else nil
			if here ~= id() then
				write(here)
			end
		end,
		destroy = function()
			alive = false
			scope:clean()
			relay:Destroy()
		end,
	}
end

return table.freeze(DanceHudVenue)
