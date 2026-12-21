--!strict
-- Run: luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/vip_request.luau
local Vip = require("../VipRequest")
local pass = { action = "purchase", kind = "pass", item = "access", failed = "rejected" }
local request = Vip.new(pass)
local reply: Vip.Answer =
	{ action = pass.action, kind = pass.kind, item = pass.item, recipient = nil, status = pass.failed }
assert(Vip.begin(request), "first purchase")
assert(not Vip.begin(request), "blocked duplicate")
for key, value in { item = "other", action = "gift", kind = "other", recipient = 9, status = "processing" } do
	local other = table.clone(reply)
	other[key] = value
	Vip.answer(request, other)
	assert(not Vip.begin(request), "unrelated or nonterminal result " .. tostring(key))
end
Vip.answer(request, reply)
assert(Vip.begin(request), "retry after authoritative refusal")
reply.status = "accepted"
Vip.answer(request, reply)
assert(not Vip.begin(request), "wait for access after success")
assert(Vip.begin(Vip.new(pass)), "separate owner")
print("PASS VIP request")
