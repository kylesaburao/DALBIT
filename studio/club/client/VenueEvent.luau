--!strict
-- A show venue's own event as this client sees it (brief 46 item 51): the sky server's attribute
-- VenueCrowdRules.eventAttribute (Event_<id>) on Kit.ShowCrowd's Configuration, for the lights' level and the blasts'
-- event night. Thin glue with no yield, so a per-frame caller may use it.
--   VenueEvent.new(venueId) -> Event
--   VenueEvent.on(e) -> boolean
--     whether the venue's event is on. false until the Configuration arrives: the sky hasn't published an event yet, so
--     nothing is lost. Found once with FindFirstChild, kept while it stays in the place
-- State: each record's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.VenueEvent. Mirror of
-- studio/club/client/VenueEvent.luau. Test: stadium_render_session stands in for it (a Configuration read); the rule is
-- VenueCrowdRules'.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require("../DalbitShared/Kit")
local VenueCrowdRules = require("../DalbitSky/VenueCrowdRules")

export type Event = { attribute: string, crowd: Instance? }

local VenueEvent = {}

function VenueEvent.new(venueId: string): Event
	return { attribute = VenueCrowdRules.eventAttribute(Kit.ShowCrowd, venueId), crowd = nil }
end

-- the crowd's Configuration, nil while it hasn't arrived
local function crowdOf(e: Event): Instance?
	local crowd = e.crowd
	if crowd ~= nil and crowd.Parent ~= nil then
		return crowd
	end
	local C = Kit.ShowCrowd
	local folder = ReplicatedStorage:FindFirstChild(C.folder)
	local found = if folder ~= nil then folder:FindFirstChild(C.name) else nil
	e.crowd = found
	return found
end

function VenueEvent.on(e: Event): boolean
	local crowd = crowdOf(e)
	return crowd ~= nil and crowd:GetAttribute(e.attribute) == true
end

return table.freeze(VenueEvent)
