--!strict
-- The show venues' crowd levels and their own events on the server (brief 42 answers 34, 36, 37, 49 and 50; README
-- section 15), for ServerScriptService.DalbitSky.Sky, the one writer of the venues' crowd Configuration
-- (ReplicatedStorage.<Kit.ShowCrowd folder>.<name>; the folder found, or made where it is missing, and never removed:
-- the show system may share it). The show system's crowds read it; nothing else writes it.
--   SkyVenueCrowd.start(deps) -> VenueCrowd   (after SkySync's NightDark and Event are first set)
--     Makes the Configuration (an old one from a restart replaced) with, per venue of Kit.ShowCrowd.Venues, its
--     Setting_<id> at Kit.ShowCrowd.default, its Level_<id> resolved (VenueCrowdRules.resolve) and, for a venue with
--     its own event, Event_<id> false. Every venue's level is resolved again when SkySync's NightDark or Event changes
--     (the night tick and the house's event mode, which write them) and when the venue's setting or own event changes.
--     venueCrowd.setting(id, setting): the staff's setting for the venue (StaffRules.venue checked both).
--     venueCrowd.event(id, on): a venue's own event on or off (the stadium's; the house's events and event nights never
--       touch it). On, the venue zone's party list (deps.party[zone], Kit.Sound.Party) is put in force through
--       deps.playlists().setList; off, its normal list (deps.rotation[zone], Kit.Sound.Rotation), the same calls the
--       house event makes. Nothing changes when it already is as asked. A list that can't be switched (no playlists
--       module, no list for the zone) warns and the event still goes on or off.
--     venueCrowd.ids: every venue's id; venueCrowd.eventIds: those with their own event, the requests' ids.
--     venueCrowd.stop(): disconnects and removes the Configuration (the script's end).
--   SkyVenueCrowd.target(ids, words, set) -> Target
--     a show venue's staff request, "<id> <word>" (StaffRules.venue with VenueCrowdRules.SEPARATOR): ok and chat read
--     the value (the same words, no chat command of its own), control is its id (each venue paced on its own), and set
--     calls set(id, word).
-- Types: Deps, Lists, VenueCrowd, Target.
-- ModuleScript at ServerScriptService.DalbitSky.SkyVenueCrowd. Mirror of studio/sky/SkyVenueCrowd.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VenueCrowdRules = require(ReplicatedStorage.DalbitSky.VenueCrowdRules)
local StaffRules = require("./StaffRules")

-- the zone playlists' calls a venue's own event makes (ServerScriptService.DalbitSound.Playlists)
export type Lists = {
	setList: (zone: string, keys: { string }) -> (),
}

export type Deps = {
	show: VenueCrowdRules.Rules, -- Kit.ShowCrowd
	sync: Instance, -- ReplicatedStorage.SkySync
	darkAttribute: string, -- SkySync's NightDark (Kit.Atmosphere.EventNights.DarkAttribute)
	eventAttribute: string, -- SkySync's Event (the house's event mode)
	party: { [string]: { string } }, -- Kit.Sound.Party
	rotation: { [string]: { string } }, -- Kit.Sound.Rotation
	playlists: () -> Lists?, -- the zone playlists, nil where they are absent (the caller warns of that)
}

export type VenueCrowd = {
	setting: (id: string, setting: string) -> (),
	event: (id: string, on: boolean) -> (),
	ids: { string },
	eventIds: { string },
	stop: () -> (),
}

-- a staff request's reading and its entry point, as Sky's targets take them
export type Target = {
	ok: (string) -> string?,
	chat: (string) -> string?,
	set: (string, Player) -> (),
	control: ((string) -> string?)?,
}

local SkyVenueCrowd = {}

local WARN = "SkyVenueCrowd: "

-- the venues' crowd Configuration, an old one replaced, its folder found or made
local function configOf(C: VenueCrowdRules.Rules): (Configuration, Instance)
	local folder = ReplicatedStorage:FindFirstChild(C.folder)
	if folder == nil then
		local made = Instance.new("Folder")
		made.Name = C.folder
		made.Parent = ReplicatedStorage
		folder = made
	end
	local home = folder :: Instance
	local old = home:FindFirstChild(C.name)
	if old ~= nil then
		old:Destroy()
	end
	local config = Instance.new("Configuration")
	config.Name = C.name
	return config, home
end

-- the venue's music switched for its own event: its party list on, its normal list off
local function switchMusic(deps: Deps, venue: VenueCrowdRules.Venue, on: boolean)
	local lists = deps.playlists()
	local zone = venue.zone
	local keys = if on then deps.party[zone] else deps.rotation[zone]
	if lists == nil or keys == nil then
		warn(WARN .. "no playlists or no list for " .. zone .. "; " .. venue.id .. "'s event leaves its music as it is")
		return
	end
	lists.setList(zone, keys)
end

function SkyVenueCrowd.start(deps: Deps): VenueCrowd
	local C, sync = deps.show, deps.sync
	local config, home = configOf(C)
	local byId: { [string]: VenueCrowdRules.Venue } = {}
	local ids, eventIds = {}, {}
	for _, venue in C.Venues do
		byId[venue.id] = venue
		table.insert(ids, venue.id)
		if venue.ownEvent then
			table.insert(eventIds, venue.id)
			config:SetAttribute(VenueCrowdRules.eventAttribute(C, venue.id), false)
		end
		config:SetAttribute(VenueCrowdRules.settingAttribute(C, venue.id), C.default)
	end

	local function resolve(venue: VenueCrowdRules.Venue)
		local setting = config:GetAttribute(VenueCrowdRules.settingAttribute(C, venue.id))
		local own = config:GetAttribute(VenueCrowdRules.eventAttribute(C, venue.id))
		local sky: VenueCrowdRules.Sky = {
			nightDark = sync:GetAttribute(deps.darkAttribute) == true,
			houseEvent = sync:GetAttribute(deps.eventAttribute) == true,
			ownEvent = if type(own) == "boolean" then own else nil,
		}
		local level = if type(setting) == "string" then VenueCrowdRules.resolve(C, venue, setting, sky) else nil
		if level == nil then
			warn(WARN .. venue.id .. "'s setting " .. tostring(setting) .. " resolves to no level; its level stays")
			return
		end
		config:SetAttribute(VenueCrowdRules.levelAttribute(C, venue.id), level)
	end
	local function resolveAll()
		for _, venue in C.Venues do
			resolve(venue)
		end
	end
	resolveAll()
	config.Parent = home

	local connections = {
		sync:GetAttributeChangedSignal(deps.darkAttribute):Connect(resolveAll),
		sync:GetAttributeChangedSignal(deps.eventAttribute):Connect(resolveAll),
	}
	return {
		setting = function(id: string, setting: string)
			local venue = byId[id]
			if venue == nil or VenueCrowdRules.setting(C, setting) == nil then
				warn(WARN .. "no venue " .. id .. " or no setting " .. setting .. "; nothing changes")
				return
			end
			config:SetAttribute(VenueCrowdRules.settingAttribute(C, id), setting)
			resolve(venue)
		end,
		event = function(id: string, on: boolean)
			local venue = byId[id]
			if venue == nil or not venue.ownEvent then
				warn(WARN .. id .. " has no event of its own; nothing changes")
				return
			end
			local attribute = VenueCrowdRules.eventAttribute(C, id)
			if (config:GetAttribute(attribute) == true) == on then
				return -- already as asked
			end
			switchMusic(deps, venue, on)
			config:SetAttribute(attribute, on)
			resolve(venue)
		end,
		ids = ids,
		eventIds = eventIds,
		stop = function()
			for _, c in connections do
				c:Disconnect()
			end
			config:Destroy()
		end,
	}
end

function SkyVenueCrowd.target(ids: { string }, words: { string }, set: (id: string, word: string) -> ()): Target
	local function read(value: string): (string?, string?)
		return StaffRules.venue(value, ids, words, VenueCrowdRules.SEPARATOR)
	end
	local function ok(value: string): string?
		return if read(value) ~= nil then value else nil
	end
	return {
		ok = ok,
		chat = ok,
		control = function(value: string): string?
			return (read(value))
		end,
		set = function(value: string)
			local id, word = read(value)
			if id ~= nil and word ~= nil then
				set(id, word)
			end
		end,
	}
end

return table.freeze(SkyVenueCrowd)
