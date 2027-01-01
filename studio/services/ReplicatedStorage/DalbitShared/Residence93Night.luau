--!strict
-- Low wash lights share the room's settings. The NIGHT preset sets their
-- maximum output. An explicit brightness step trims that output even in
-- daylight, until another scene is selected.
local Lighting = require("./Residence93Names").Lighting
local Scene = Lighting.Scene
local RATING = Lighting.level(Scene.Night, nil, 1)

-- The house's Blue to Dawn interval wraps through local midnight.
local function dark(clock: number, dusk: number, dawn: number): boolean
	return clock >= dusk or clock < dawn
end

local function level(scene: string, manual: number?, isDark: boolean): number
	if manual ~= nil then
		return RATING * manual
	end
	return if scene == Scene.Night or (scene == Scene.Auto and isDark) then RATING else 0
end

return table.freeze({ dark = dark, level = level })
