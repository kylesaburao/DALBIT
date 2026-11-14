--!strict
-- The sky car HUD's one model on this client (brief 68; docs/ops/rules.md "Code quality": shared state in one explicit
-- module that names its owner). Owner: SkyCarClient (ReplicatedStorage.DalbitSkyCar.SkyCarClient), which sets its view,
-- opens its pick view from the landed panel's RIDE, lays the server's Failed answers on it and wires its actions to the
-- remote. The sky car HUD (SkyCarHud) requires this module and binds to the model through SkyCarHudModel's API alone
-- (onChanged, view, pick, result, slot, go, skip, ride, choose, and clearResult when a result's hold is over).
-- Its slot is the lift HUD's place (item 65): Kit.Lifts.Hud's Side, SmallBelow and SmallBottom, by those names.
-- Until SkyCarClient wires the actions, a press warns and does nothing.
--   SkyCarHudState.model: SkyCarHudModel.Model
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarHudState. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudState.luau.
local Kit = require("../DalbitShared/Kit")
local SkyCarHudModel = require("./SkyCarHudModel")

local LIFT = Kit.Lifts.Hud

local function unwired()
	warn("SkyCarHudState: a sky car HUD press before SkyCarClient wired the actions; it does nothing")
end

local model = SkyCarHudModel.new({ Side = LIFT.Side, SmallBelow = LIFT.SmallBelow, SmallBottom = LIFT.SmallBottom }, {
	go = unwired,
	skip = unwired,
	ride = unwired,
	choose = function(_key: string)
		unwired()
	end,
})

return table.freeze({ model = model })
