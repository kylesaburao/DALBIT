--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/residence93_night.luau
local Names = require("../Residence93Names")
local Night = require("../Residence93Night")
local Rules = require("../Residence93Rules")
local Scene = Names.Lighting.Scene
local hall = Rules.room(Names.Room.Gallery)
local bath = Rules.room(Names.Room.PrimaryBath)
local rating = Rules.level(Scene.Night, nil, 1)
local function level(room: Rules.Room, dark: boolean): number
	return Night.level(room.scene, room.manual, dark)
end

-- Artificial clock to exercise both boundaries independently of sky timings.
local dusk, dawn = 20, 4
assert(not Night.dark(dawn, dusk, dawn) and not Night.dark((dusk + dawn) / 2, dusk, dawn), "day")
assert(Night.dark(dusk, dusk, dawn) and Night.dark(0, dusk, dawn), "midnight crossing")
assert(level(hall, false) == 0 and level(hall, true) == rating, "automatic gallery light")
for _, scene in { Scene.Evening, Scene.Read, Scene.Night, Scene.Auto } do
	Rules.select(bath, scene)
	assert(level(bath, false) == (if scene == Scene.Night then rating else 0), "daytime " .. scene)
	local on = scene == Scene.Night or scene == Scene.Auto
	assert(level(bath, true) == (if on then rating else 0), "nighttime " .. scene)
	Rules.control(bath, Names.Control.Brightness)
	local manual = assert(bath.manual, "bathroom override")
	assert(level(bath, false) == rating * manual and level(bath, true) == rating * manual, "manual " .. scene)
	assert(level(hall, true) == rating and hall.manual == nil, "isolated bathroom control")
end
Rules.select(bath, Scene.Auto)
assert(level(bath, false) == 0 and level(bath, true) == rating, "central reset restores auto")
print("PASS residence93 night boundary, scene selection, manual brightness and isolation")
