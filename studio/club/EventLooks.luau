-- The club event's looks (phase 5q, brief 18 §5 item 3): the rave and clubbing looks the event-only dancers wear.
-- Server only. Each look has ClubLooks' Look shape (NpcLooks.Look); the Life script brings the event dancers in and
-- wears each look on one of them at a time while there are enough, again once every look is worn.
--
--   EventLooks.LOOKS         -- { Look }: the event's looks, role EventLooks.EVENT
--   EventLooks.build(look)   -- a fresh character for look, unparented, at rest pose (ClubLooks.build)
--
-- PLACEHOLDERS: the entries below are four of the club's dancer looks (ClubLooks.LOOKS) under their own names, so an
-- event dancer never shares a model name with a regular. The real rave and clubbing catalogue picks replace them
-- after a Studio look-check.
-- Rojo syncs it with studio/club into ReplicatedStorage.DalbitClub; it requires ClubLooks from
-- ServerScriptService.DalbitClub (erroring when it is absent), so it loads on the server only.
-- Mirror of studio/club/EventLooks.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")

-- found, not waited for: the Life script requires this inside its controller pass, which must never hang
local club = ServerScriptService:FindFirstChild("DalbitClub")
local ClubLooks = require(assert(club and club:FindFirstChild("ClubLooks"), "EventLooks: no ClubLooks") :: ModuleScript)

local EventLooks = {}

export type Look = ClubLooks.Look

EventLooks.EVENT = "Event"

-- placeholder: a club dancer's look under the event's name for it
local function placeholder(from: string, name: string): Look
	for _, look in ClubLooks.LOOKS do
		if look.name == from then
			local copy = table.clone(look)
			copy.name = name
			copy.role = EventLooks.EVENT
			return table.freeze(copy)
		end
	end
	error("EventLooks: no club look " .. from)
end

-- PLACEHOLDERS (see the header)
EventLooks.LOOKS = table.freeze({
	placeholder("Seoyeon", "EventSeoyeon"),
	placeholder("Yui", "EventYui"),
	placeholder("Mei", "EventMei"),
	placeholder("Minjun", "EventMinjun"),
}) :: { Look }

function EventLooks.build(look: Look): Model
	return ClubLooks.build(look)
end

return table.freeze(EventLooks)
