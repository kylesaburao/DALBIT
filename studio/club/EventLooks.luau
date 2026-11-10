--!strict
-- The club event's looks (phase 5q, brief 18 §5 items 3, 7 and 8): the upscale rave and clubbing looks (ClubLookData's
-- EVENT_LOOKS) the VIP floor's dancers (ClubLife) and the Life script's VIP event dancers wear. Server only.
-- Each look has ClubLooks' Look shape (NpcLooks.Look's, its skin ClubLooks.Skin), role EventLooks.EVENT; each
-- wearer takes the least-worn look (HouseRules.roster and takeLook), so every look is worn once before any twice.
--
--   EventLooks.LOOKS         -- { Look }: the event's looks, 8 women then 4 men
--   EventLooks.CROWD_LOOKS   -- the same list under the look data modules' crowd name (ClubLifeNames.LookList), for a
--                            -- venue whose Crowd.Looks names this module (none does: ECLIPSE's pit extras wear
--                            -- RaveLookData's)
--   EventLooks.build(look)   -- a fresh character for look, unparented, at rest pose, in its garments (ClubLooks.build)
-- Mirror of studio/club/EventLooks.luau in the project folder.
-- string requires never wait (a missing module errors at once): the Life script requires this inside its controller
-- pass, which must never hang
local ClubLooks = require("./ClubLooks")
local ClubLookData = require("./ClubLookData")

local EventLooks = {}

export type Look = ClubLooks.Look

EventLooks.EVENT = ClubLookData.EVENT

-- annotated, not cast: ClubLookData's event looks are ClubLooks' Look shape
local LOOKS: { Look } = ClubLookData.EVENT_LOOKS
EventLooks.LOOKS = LOOKS
EventLooks.CROWD_LOOKS = LOOKS

function EventLooks.build(look: Look): Model
	return ClubLooks.build(look)
end

return table.freeze(EventLooks)
