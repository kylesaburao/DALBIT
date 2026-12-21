--!strict
-- Client lifetime bridge. Every toast and status block competes in the same
-- solve as panels, movement and chat. Each name is registered exactly once.
local HudHost = require("./HudHost")
local Kit = require("../DalbitShared/Kit")
local HudToastStack = require("./HudToastStack")
local TopStackRules = require("./TopStackRules")
local HudToastStackHost = {}
local started = false

function HudToastStackHost.start()
	if started then
		return
	end
	started = true
	local stack = HudToastStack.shared()
	stack.bind(HudHost.invalidate)
	for name, order in HudToastStack.Order do
		HudHost.claim("Stack:" .. name, function(screen)
			local minimum = if name == HudToastStack.Name.Status
				then screen.safe.top + TopStackRules.firstTop(Kit.Display, screen.scale)
				else nil
			return stack.measure(name, HudHost.Priority.Toast + order, minimum)
		end, function(box)
			stack.apply(name, box)
		end)
	end
end
return table.freeze(HudToastStackHost)
