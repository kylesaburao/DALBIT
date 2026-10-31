-- The club event's looks (phase 5q, brief 18 §5 items 3, 7 and 8): the upscale rave and clubbing looks (ClubLookData's
-- EVENT_LOOKS) the VIP floor's dancers (ClubLife) and the club event's extras (the Life script) wear. Server only.
-- Each look has ClubLooks' Look shape (NpcLooks.Look), role EventLooks.EVENT; each wearer takes the least-worn look
-- (HouseRules.roster and takeLook), so every look is worn once before any twice.
--
--   EventLooks.LOOKS         -- { Look }: the event's looks, 8 women then 4 men
--   EventLooks.build(look)   -- a fresh character for look, unparented, at rest pose, in its garments (ClubLooks.build)
-- Mirror of studio/club/EventLooks.luau in the project folder.
-- found, not waited for: the Life script requires this inside its controller pass, which must never hang
local ClubLooks = require(assert(script.Parent:FindFirstChild("ClubLooks"), "EventLooks: no ClubLooks") :: ModuleScript)
local ClubLookData =
	require(assert(script.Parent:FindFirstChild("ClubLookData"), "EventLooks: no ClubLookData") :: ModuleScript)

local EventLooks = {}

export type Look = ClubLooks.Look

EventLooks.EVENT = ClubLookData.EVENT

EventLooks.LOOKS = ClubLookData.EVENT_LOOKS :: { Look }

function EventLooks.build(look: Look): Model
	return ClubLooks.build(look)
end

return table.freeze(EventLooks)
