--!strict
-- luau studio/player/tests/moon_tab_results.luau
local Results = require("../client/MoonTabResults")
local Profile = require("../../services/ReplicatedStorage/DalbitProfile/ProfileResult")
local registry = Results.new()
local count = 0
local off = registry.subscribe(function(answer)
	assert(answer.reason == Profile.Reason.Cancelled, "cancelled status")
	count += 1
end)
local payload = Profile.payload({
	action = "BuyRobux",
	status = Profile.Status.Failed,
	reason = Profile.Reason.Cancelled,
	item = "fixture",
})
Results.new().publish(payload)
registry.publish(payload)
off()
registry.publish(payload)
assert(count == 1, "subscription lifetime")
print("PASS moon tab results")
