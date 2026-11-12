--!strict
-- The crowd NPCs' holds on the stadium's sliding doors (brief 65 answer 1): the one shared state between the walkers and
-- the doors, one counted hold per entrance (DoorHold, the house's counted hold), so walkers passing together share it.
-- Owner: the door server (ServerScriptService.DalbitClub.StadiumDoorState), which reads held() and listens for each
-- entrance's first take and last give; the venue crowd's door pass (StadiumDoorPass) is the one writer, through take and
-- give. A listener runs at once, inside the take or give that turned the hold, so a walker that has just taken a hold
-- reads the door's new motion straight after.
--
--   StadiumDoorHolds.take(entrance)    -- one more walker holds the entrance's doors (its Entrance name)
--   StadiumDoorHolds.give(entrance)    -- one walker lets go; nothing when none holds it
--   StadiumDoorHolds.held(entrance) -> boolean -- whether any walker holds it now
--   StadiumDoorHolds.listen(callback) -> () -> ()
--       -- callback(entrance) as an entrance's hold turns (its first taker, its last giver); returns its removal
-- ModuleScript at ServerScriptService.DalbitClub.StadiumDoorHolds. Mirror of studio/club/StadiumDoorHolds.luau in the
-- project folder. Tested by studio/club/tests/stadiumdoors.luau.
local DoorHold = require("./DoorHold")

local StadiumDoorHolds = {}

-- the shared state (owned by the door server, written by the door pass): each entrance's hold, and the listeners
local holds: { [string]: DoorHold.Hold } = {}
local listeners: { (entrance: string) -> () } = {}

local function told(entrance: string)
	for _, callback in table.clone(listeners) do
		callback(entrance)
	end
end

local function holdOf(entrance: string): DoorHold.Hold
	local hold = holds[entrance]
	if hold == nil then
		hold = DoorHold.new(function()
			told(entrance)
		end, function()
			told(entrance)
		end)
		holds[entrance] = hold
	end
	return hold
end

function StadiumDoorHolds.take(entrance: string)
	holdOf(entrance).take()
end

function StadiumDoorHolds.give(entrance: string)
	local hold = holds[entrance]
	if hold ~= nil then
		hold.give()
	end
end

function StadiumDoorHolds.held(entrance: string): boolean
	local hold = holds[entrance]
	return hold ~= nil and hold.count() > 0
end

function StadiumDoorHolds.listen(callback: (entrance: string) -> ()): () -> ()
	table.insert(listeners, callback)
	return function()
		local i = table.find(listeners, callback)
		if i ~= nil then
			table.remove(listeners, i)
		end
	end
end

return table.freeze(StadiumDoorHolds)
