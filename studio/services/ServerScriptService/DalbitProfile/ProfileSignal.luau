--!strict
-- ProfileSignal: a minimal typed signal for the profile's published events (ProfileApi.granted, stat, purchased). Pure
-- Luau with no Roblox API, so the offline tests drive it. Handlers run in the order they connected, each inside pcall: a
-- handler that errors is warned and never stops the others or the grant that fired it. A handler must not yield.
--
--   ProfileSignal.new<T...>(report?) -> Signal<T...>   report(message) takes a handler's failure (default: warn)
--   signal:Connect(fn) -> Connection         fn(T...) runs on every Fire; keep the Connection and Disconnect it
--   signal:Fire(T...)                        calls every connected handler with the arguments
--   connection:Disconnect()                  stops the handler; Connected turns false
-- Types: Connection, Signal. Owner: ProfileApi. Offline test: tests/profile_api.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileSignal. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileSignal.luau.
local ProfileSignal = {}

export type Connection = { Connected: boolean, Disconnect: (self: Connection) -> () }
export type Signal<T...> = {
	Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
}

type Slot<T...> = { fn: (T...) -> (), connection: Connection }

function ProfileSignal.new<T...>(report: ((message: string) -> ())?): Signal<T...>
	local slots: { Slot<T...> } = {}
	local signal: Signal<T...>
	signal = {
		Connect = function(_self: Signal<T...>, fn: (T...) -> ()): Connection
			local connection: Connection
			connection = {
				Connected = true,
				Disconnect = function(self: Connection)
					self.Connected = false
					for i, slot in slots do
						if slot.connection == connection then
							table.remove(slots, i)
							break
						end
					end
				end,
			}
			table.insert(slots, { fn = fn, connection = connection })
			return connection
		end,
		Fire = function(_self: Signal<T...>, ...: T...)
			for _, slot in table.clone(slots) do
				if slot.connection.Connected then
					local failure: string? = nil
					xpcall(slot.fn, function(err: any)
						failure = tostring(err)
					end, ...)
					if failure ~= nil then
						local message = "DalbitProfile: a ProfileApi handler failed: " .. failure
						if report ~= nil then
							report(message)
						else
							warn(message)
						end
					end
				end
			end
		end,
	}
	return signal
end

return table.freeze(ProfileSignal)
