--!strict
-- Guard GET VIP for the session, across tab changes. Only an authoritative
-- rejection permits another request. Success waits for the entitlement to
-- replace GET VIP. No timer can resolve an unknown purchase.
-- Offline coverage: tests/vip_request.luau
local VipRequest = {}
export type Pass = { action: string, kind: string, item: string, failed: string }
export type Answer = { action: string, kind: string?, item: string?, recipient: number?, status: string }
export type Request = { pass: Pass, waiting: boolean }
function VipRequest.new(pass: Pass): Request
	return { pass = pass, waiting = false }
end
function VipRequest.begin(request: Request): boolean
	if request.waiting then
		return false
	end
	request.waiting = true
	return true
end
function VipRequest.answer(request: Request, reply: Answer)
	local pass = request.pass
	if
		reply.action == pass.action
		and reply.kind == pass.kind
		and reply.item == pass.item
		and reply.recipient == nil
		and reply.status == pass.failed
	then
		request.waiting = false
	end
end
return table.freeze(VipRequest)
