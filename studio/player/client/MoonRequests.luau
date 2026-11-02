--!strict
-- The MOON panel's requests to the profile server (README section 30): sent through its Request RemoteEvent
-- (ReplicatedStorage.<Folder>.<Request>, Kit.MoonPanel's names; MoonHud finds it and hands it here) in order, at most one
-- each RequestGap (SettingsRules.wait), so a quick BUY then GIFT both go: the server applies at most one of an action
-- each Kit.Profile.Client.ServerGap, a little under RequestGap, so jitter never drops a queued one. A request made
-- before the profile server's Request is there is dropped with a warning, once per action, as the profile tabs are
-- Disabled until its State arrives.
--   MoonRequests.new(gap) -> Requests   gap Kit.MoonPanel.RequestGap
--   requests.send(action, ...)          queues a request (the profile server's action name and its arguments)
--   requests.setRemote(remote)          the Request RemoteEvent, once found
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonRequests. Mirror of studio/player/client/MoonRequests.luau in the
-- project folder.
local SettingsRules = require("./SettingsRules")

local MoonRequests = {}

export type Requests = {
	send: (action: string, ...any) -> (),
	setRemote: (remote: RemoteEvent) -> (),
}

function MoonRequests.new(gap: number): Requests
	local remote: RemoteEvent? = nil
	local outbox: { { n: number, [number]: any } } = {}
	local lastSent, sending = -math.huge, false
	local warned: { [string]: boolean } = {}

	-- the queue sent one each gap, until it is empty
	local function drain()
		while #outbox > 0 do
			local wait = SettingsRules.wait(lastSent, os.clock(), gap)
			if wait > 0 then
				task.wait(wait)
			end
			local args = table.remove(outbox, 1) :: { n: number, [number]: any }
			local r = remote
			if r ~= nil then
				r:FireServer(table.unpack(args, 1, args.n))
			end
			lastSent = os.clock()
		end
		sending = false
	end

	local requests = {} :: Requests
	function requests.send(action: string, ...: any)
		if remote == nil then
			if not warned[action] then
				warned[action] = true
				warn("MoonRequests: the profile server's Request isn't here; dropped a " .. action .. " request")
			end
			return
		end
		table.insert(outbox, table.pack(action, ...))
		if sending then
			return
		end
		sending = true
		task.spawn(drain)
	end
	function requests.setRemote(r: RemoteEvent)
		remote = r
	end
	return requests
end

return table.freeze(MoonRequests)
