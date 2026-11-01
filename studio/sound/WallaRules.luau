--!strict
-- The walla's pure rules (DECISIONS 5d-11, README section 14; Kit.Sound.Walla): which zones have a walla, the level a
-- zone's WallaLevel value stands for, and the murmur's volume at a level. Pure Luau, no Roblox API: Ambience (the
-- server's walla owner) passes Kit.Sound.Walla's values in, and the offline tests (studio/sound/tests/wallarules.luau)
-- drive it.
--   WallaRules.isZone(zones, zone)    -- true when zone is a key of zones (Kit.Sound.Walla.zones: zone -> its sound key)
--   WallaRules.isLevel(value)         -- true when value is unset (nil) or a number: what a WallaLevel may hold
--   WallaRules.level(value)           -- the level 0..1 a value stands for: a number clamped to 0..1; anything else
--                                     -- (unset, not a number, NaN) is 0, the floor
--   WallaRules.volume(level, floor, full) -- the murmur's fader volume at a level: floor + level * (full - floor)
-- ModuleScript at ServerScriptService.DalbitSound.WallaRules. Mirror of studio/sound/WallaRules.luau in the project
-- folder.

local WallaRules = {}

function WallaRules.isZone(zones: { [string]: string }, zone: string): boolean
	return zones[zone] ~= nil
end

function WallaRules.isLevel(value: unknown): boolean
	return value == nil or type(value) == "number"
end

function WallaRules.level(value: unknown): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(value, 0, 1)
end

function WallaRules.volume(level: number, floor: number, full: number): number
	return floor + level * (full - floor)
end

return table.freeze(WallaRules)
