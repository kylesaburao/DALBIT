--!strict
-- Client rendezvous for JOIN. The menu supplies a session-bound host so the
-- guest picker shares its window, back path, anchor and seat lifetime.
-- State: this module owns the active PartyHud opener and one early JOIN.
local Page = require("./DiningPage")
export type Host = { show: (Page.Page) -> (), back: () -> (), live: () -> boolean, location: string }
type Opener = (Host) -> ()
local PartyClient = {}
local opener: Opener? = nil
local waiting: Host? = nil
function PartyClient.openJoin(host: Host)
	local open = opener
	if open == nil then
		waiting = host
	elseif host.live() then
		open(host)
	end
end
function PartyClient.bind(fn: Opener): () -> ()
	opener = fn
	local host = waiting
	waiting = nil
	if host ~= nil and host.live() then
		fn(host)
	end
	return function()
		if opener == fn then
			opener = nil
		end
	end
end
return table.freeze(PartyClient)
