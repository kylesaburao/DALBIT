--!strict
-- The sitting steps of MOONLIGHT's room of GUST (brief 66 answers 21.18 and 21.23; docs/detail-notes/66/gust-room.html's
-- DATA, design section 4: tier, astep, sjoint, pad): five tiers on the west face, wrapping onto the north face to the
-- corridor, with walking aisles, riser joints and the players' seat pads. Built in the Room system's Steps zone
-- (Zones.Room.Steps), inside the Kit.Room.KeepOut steps volumes. Values are Kit.Room.Steps' (its derived tiers, aisle
-- lines, runs and pad rule), names Kit.Room.Names', and the types, face helper, spans and writer Build/Room's.
--   RoomSteps.steps() -> {Room.PartSpec}   -- the steps' specs (pure): elements Kit.Room.Names.Model.StepsW and StepsN
--   RoomSteps.build(f) -> {Instance}       -- Zones.Room.Steps: Room.write(f, RoomSteps.steps())
-- Allocation: each call builds its tables. State: none. ModuleScript at ServerStorage.DalbitBuild.Build.RoomSteps.
-- Mirror of studio/build/Build/RoomSteps.luau.
local Room = require("./Room")

local RoomSteps = {}

-- The steps package fills it.
function RoomSteps.steps(): { Room.PartSpec }
	return {}
end

function RoomSteps.build(f: Instance): { Instance }
	return Room.write(f, RoomSteps.steps())
end

return table.freeze(RoomSteps)
