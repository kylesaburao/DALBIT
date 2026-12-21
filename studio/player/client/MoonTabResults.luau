--!strict
-- One subscription registry per tab host. MoonPane forwards its validated
-- answers here. Subscribers own the lifetime and matching of their offer.
local Rules = require("./MoonPaneRules")
type Payload = Rules.Answer
type Handler = (Payload) -> ()
export type Registry = { subscribe: (Handler) -> () -> (), publish: Handler }
local Results = {}
function Results.new(): Registry
	local listeners: { [number]: Handler } = {}
	local nextId = 0
	local function subscribe(handler: Handler): () -> ()
		nextId += 1
		local id = nextId
		listeners[id] = handler
		return function()
			listeners[id] = nil
		end
	end
	local function publish(payload: Payload)
		for id, handler in table.clone(listeners) do
			if listeners[id] ~= nil then
				handler(payload)
			end
		end
	end
	return { subscribe = subscribe, publish = publish }
end
return table.freeze(Results)
