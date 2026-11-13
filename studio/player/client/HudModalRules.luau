--!strict
-- The free mouse's rule (HudModal draws it): a set of keys, one per open panel, and the mouse is free while any key
-- holds. Pure Luau: no Roblox API, no requires.
--   HudModalRules.new() -> Holds
--   HudModalRules.hold(holds, key, on) -> (boolean, boolean)
--                                          holds or releases `key` (idempotent: a key held twice is held once, and one
--                                          release frees it); returns whether the free mouse changed, then whether
--                                          this was a release of a key that never held (a no-op)
--   HudModalRules.isFree(holds) -> boolean          whether any key holds
local HudModalRules = {}

export type Holds = { keys: { [string]: boolean }, count: number }

function HudModalRules.new(): Holds
	return { keys = {}, count = 0 }
end

function HudModalRules.isFree(holds: Holds): boolean
	return holds.count > 0
end

function HudModalRules.hold(holds: Holds, key: string, on: boolean): (boolean, boolean)
	local was = holds.count > 0
	local isHeld = holds.keys[key] == true
	if on and not isHeld then
		holds.keys[key] = true
		holds.count += 1
	elseif not on and isHeld then
		holds.keys[key] = nil
		holds.count -= 1
	end
	return was ~= (holds.count > 0), not on and not isHeld
end

return table.freeze(HudModalRules)
