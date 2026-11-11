--!strict
-- LineRush: ORDER RUSH's rule (brief 61 item 52): a look only, no timer, no penalty. Pure hysteresis over the count of
-- tickets on the kitchen's rail, plus a thin reader of the rail behind a dep (the runtime passes
-- studio/npc/Kitchen.luau's Kitchen.rail). On at LineConfig.Rush.On or more, off at Rush.Off or fewer, unchanged between.
-- ReplicatedStorage.DalbitLine.LineRush; requires LineConfig only.
--
--   LineRush.next(on, count)           -> boolean   the light's state after count tickets
--   LineRush.count(kitchen, deps)      -> number    tickets on the rail (deps.rail)
--   LineRush.update(on, kitchen, deps) -> (boolean, boolean)  the new state, and whether it just came on (play the chime)
-- Types: Deps.
local LineConfig = require("./LineConfig")

export type Deps<K> = { rail: (kitchen: K) -> { unknown } }

local LineRush = {}

function LineRush.next(on: boolean, count: number): boolean
	if count >= LineConfig.Rush.On then
		return true
	elseif count <= LineConfig.Rush.Off then
		return false
	end
	return on
end

function LineRush.count<K>(kitchen: K, deps: Deps<K>): number
	return #deps.rail(kitchen)
end

function LineRush.update<K>(on: boolean, kitchen: K, deps: Deps<K>): (boolean, boolean)
	local after = LineRush.next(on, LineRush.count(kitchen, deps))
	return after, after and not on
end

return LineRush
