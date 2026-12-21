--!strict
-- luau studio/services/ReplicatedStorage/DalbitFood/tests/partyclient.luau
local Party = require("../PartyClient")
local active = true
local requests = 0
local host: Party.Host = {
	location = "HOME",
	live = function()
		return active
	end,
	show = function() end,
	back = function() end,
}
Party.openJoin(host)
local function receive(h: Party.Host)
	assert(h == host, "owning menu")
	requests += 1
end
local release = Party.bind(receive)
Party.openJoin(host)
assert(requests == 2, "early and active JOIN")
release()
Party.openJoin(host)
active = false
local old = Party.bind(receive)
Party.openJoin(host)
assert(requests == 2, "dismissed menu")
local fresh = Party.bind(function()
	requests += 2
end)
old()
active = true
Party.openJoin(host)
assert(requests == 4, "former owner release")
fresh()
print("PASS partyclient")
