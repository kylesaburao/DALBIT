--!strict
-- Exercise ToolReissue through the actual ToolActs and ToolStore, using an offline Backpack and timer.
-- luau studio/services/ServerScriptService/DalbitFood/tests/tool_reissue.luau
local Stage = require("./tool_stage")
local FoodState = require("../FoodState")

local function fixture()
	local w = Stage.newWorld()
	local char = Stage.player("a")
	local tools = Stage.toolsOf(w)
	local meal = FoodState.newMeal(Stage.KEY, 1, 1)
	w.world.originAt = function()
		return meal.origin
	end
	local glass = w.entry("SojuGlass", "Glass", { FoodItem = "Soju", Fill = 0.5 })
	assert(w.api.handPick(char, Stage.KEY, glass.Name), "glass picked")
	local item = Stage.carried(w, char)
	item.tool.gone = true
	return w, char, tools, item, meal
end

for _, throws in { true, false } do
	local w, char, tools, item, meal = fixture()
	local make = w.world.makeTool
	local attempts = 0
	w.world.makeTool = function(record)
		attempts += 1
		if attempts == 1 then
			if throws then
				error("unavailable")
			end
			return nil
		end
		return make(record)
	end
	tools.heal(char)
	tools.reissue(char.owner)
	assert(attempts == 1 and item.tool == nil, "heal and reissue coalesced")
	assert(tools.carries(char.owner, meal.origin, item.entry), "pending origin kept")
	assert(item.entry.attrs.Fill == 0.5, "fill kept")
	w.tick()
	assert(item.tool ~= nil and item.tool.attrs.fill == 0.5, "retry restored fill")
	tools.reissue(char.owner)
	assert(#w.tools == 2, "one replacement")
end

do
	local w, char, tools, item = fixture()
	w.clock += 1
	local piece = w.entry("Piece", "Piece", { Frozen = true, FoodItem = "Brisket" })
	assert(w.api.handPick(char, Stage.KEY, piece.Name), "piece picked")
	local good = Stage.carried(w, char)
	local live = good.tool
	item.tool.gone = true
	w.noTools = true
	tools.reissue(char.owner)
	w.tick()
	assert(item.tool == nil and item.entry.Parent ~= nil, "permanent failure preserves food")
	assert(#w.timers == 0 and #w.warnings > 0, "retry bounded and warned")
	assert(good.tool == live and live.gone ~= true, "live sibling survives")
	w.noTools = false
	tools.reissue(char.owner)
	assert(item.tool ~= nil and good.tool == live, "later reissue repairs only the failed item")
end

for _, event in { "leave", "respawn", "backpack", "consume" } do
	local w, char, tools, item = fixture()
	w.noTools = true
	tools.reissue(char.owner)
	w.noTools = false
	if event == "leave" then
		tools.forget(char.owner)
	elseif event == "respawn" then
		char.owner.char = Stage.player("b")
	elseif event == "backpack" then
		w.world.backpackOf = function()
			return {}
		end
	else
		w.world.consume(item.entry)
	end
	w.tick()
	assert(#w.tools == 1, "stale retry after " .. event)
end

print("7 passed, 0 failed")
