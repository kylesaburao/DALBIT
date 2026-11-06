--!strict
-- The show venues' own events, as the MOON panel reads them (brief 46 item 54): the venues of Kit.ShowCrowd.Venues with
-- ownEvent (the stadium's), each read through VenueSets.eventOf on its VenueCrowdRules.eventAttribute. One reading for
-- the disc (MoonRing) and the EVENTS tab (MoonEventsTab).
--   MoonVenueEvents.new(crowd) -> Venues
--       crowd Kit.ShowCrowd. The Configuration not there yet reads as off, warned once
--   venues.list                     { { label, attribute } } in Venues' order
--   venues.isOn(venue) -> boolean   a venue of list's: its event is on now
--   venues.anyOn() -> boolean       any of them is on now
--   venues.watch(connections, changed)
--       calls changed() whenever one of their events turns on or off, the Configuration watched once it is there
--   MoonVenueEvents.watchAttributes(folderName, name, attributes, connections, changed)
--       calls changed() when one of the attributes on ReplicatedStorage.<folderName>.<name> changes, and once when the
--       instance is found (its folder, then the instance, may come later). Every connection goes in `connections`, for
--       the caller's lifetime
-- Each Venues holds its own values; the module holds none. ModuleScript at ReplicatedStorage.DalbitPlayer.MoonVenueEvents.
-- Mirror of studio/player/client/MoonVenueEvents.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubWarn = require("../DalbitClub/ClubWarn")
local VenueSets = require("../DalbitClub/VenueSets")
local VenueCrowdRules = require("../DalbitSky/VenueCrowdRules")

export type Venue = { label: string, attribute: string }
export type Venues = {
	list: { Venue },
	isOn: (venue: Venue) -> boolean,
	anyOn: () -> boolean,
	watch: (connections: { RBXScriptConnection }, changed: () -> ()) -> (),
}

local MoonVenueEvents = {}

function MoonVenueEvents.watchAttributes(
	folderName: string,
	name: string,
	attributes: { string },
	connections: { RBXScriptConnection },
	changed: () -> ()
)
	local watched = false
	local function watch(c: Instance)
		if watched then
			return
		end
		watched = true
		for _, attribute in attributes do
			table.insert(connections, c:GetAttributeChangedSignal(attribute):Connect(changed))
		end
		changed()
	end
	local function folderFound(f: Instance)
		local c = f:FindFirstChild(name)
		if c ~= nil then
			watch(c)
		end
		table.insert(
			connections,
			f.ChildAdded:Connect(function(child: Instance)
				if child.Name == name then
					watch(child)
				end
			end)
		)
	end
	local f = ReplicatedStorage:FindFirstChild(folderName)
	if f ~= nil then
		folderFound(f)
		return
	end
	local added: RBXScriptConnection? = nil
	added = ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
		if child.Name == folderName and added ~= nil then
			added:Disconnect()
			folderFound(child)
		end
	end)
	table.insert(connections, added :: RBXScriptConnection)
end

function MoonVenueEvents.new(crowd: VenueCrowdRules.Rules): Venues
	local list: { Venue } = {}
	local attributes: { string } = {}
	for _, venue in crowd.Venues do
		if venue.ownEvent then
			local attribute = VenueCrowdRules.eventAttribute(crowd, venue.id)
			table.insert(list, table.freeze({ label = venue.label, attribute = attribute }))
			table.insert(attributes, attribute)
		end
	end
	local warnOnce = ClubWarn.new("MoonVenueEvents", warn)
	local function isOn(venue: Venue): boolean
		return VenueSets.eventOf(ReplicatedStorage, crowd, venue.attribute, warnOnce)
	end
	return table.freeze({
		list = list,
		isOn = isOn,
		anyOn = function(): boolean
			for _, venue in list do
				if isOn(venue) then
					return true
				end
			end
			return false
		end,
		watch = function(connections: { RBXScriptConnection }, changed: () -> ())
			if #attributes > 0 then
				MoonVenueEvents.watchAttributes(crowd.folder, crowd.name, attributes, connections, changed)
			end
		end,
	})
end

return table.freeze(MoonVenueEvents)
