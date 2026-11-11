--!strict
-- ProfileResult: the profile server's answers to the buying client, the contract of the Result remote (brief 61 items
-- 109, 110 and 123; the MOON panel's states P, Q, R and S). Pure Luau with no Roblox API, read by the server
-- (ServerScriptService.DalbitProfile's ProfileResultRules and ProfileResultRuntime) and by the MOON panel's clients.
--   The remote: a RemoteEvent named Names.Remote under ReplicatedStorage.DalbitProfile (Kit.Profile.Client.Folder), made
--     by the profile server, server to the requesting player only. Each message is one Payload table. A client that
--     doesn't listen loses nothing: State and Toast carry what they always did.
--   The request: the Request remote's action Names.GiftTargets, ("GiftTargets", key, kind?): kind nil for a MOON
--     catalogue item, else Kit.Store.Kinds' Item or Pack for a Robux gift. It is admitted and rate-limited as every
--     other Request action (ProfileRequests), and answered on this remote.
--   Payload { action, status, item?, kind?, recipient?, reason?, targets? }:
--     action     the Request action answered: Kit.Profile.Actions' Buy, Gift or BuyRobux, or Names.GiftTargets
--     status     one of Status
--     item       the catalogue id (Buy, Gift, GiftTargets) or the Kit.Store key (BuyRobux, GiftTargets with a kind)
--     kind       Kit.Store.Kinds' kind of a BuyRobux answer or a Robux GiftTargets answer, nil for MOON
--     recipient  the gift's recipient's UserId (Gift; a gifted BuyRobux)
--     reason     one of Reason, present exactly when status is Failed
--     targets    GiftTargets' Ok answer: the UserIds of the players here the item can go to (never the asker, never an
--                owner of the item, never a player whose policy refuses a Robux gift), in the server's player order
--   Status: Pending (a held MOON gift waits for its payment's save; a Robux prompt is open), Ok (bought: the item or
--     MOON is the buyer's; GiftTargets answered), Failed (with a reason; nothing was spent), Sent (the gift landed with
--     its recipient), Left (the recipient is not here: nothing was spent, or the paid MOON came back).
--   Reason: Limited (sent again within the action's gap), Unknown (no such item), NotSold (not sold for this currency
--     or not on sale yet), Owned (the buyer owns it), Short (not enough MOON, now or at the save), Self (a gift to
--     oneself), RecipientOwns, NotReady (the profile hasn't loaded), NotSaving (the gift's intent didn't save: no
--     prompt), BuyOff and GiftOff (PolicyService), NoGiftPass, NotGiftable (a pass or a moment), MomentFull (the
--     moments' queue refuses it), Cancelled (Roblox's prompt was closed).
--
--   ProfileResult.payload(p) -> Payload   p checked (valid) and frozen; errors on a malformed one (a server bug)
--   ProfileResult.valid(x) -> boolean     whether x is a well-formed Payload: the client's check of what arrives
-- Names: Names, Status, Reason. Types: Payload. Owner: the profile server. Offline test: tests/profile_result.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileResult. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileResult.luau.
local ProfileResult = {}

ProfileResult.Names = table.freeze({
	Remote = "Result",
	GiftTargets = "GiftTargets",
})

ProfileResult.Status = table.freeze({
	Pending = "Pending",
	Ok = "Ok",
	Failed = "Failed",
	Sent = "Sent",
	Left = "Left",
})

ProfileResult.Reason = table.freeze({
	Limited = "Limited",
	Unknown = "Unknown",
	NotSold = "NotSold",
	Owned = "Owned",
	Short = "Short",
	Self = "Self",
	RecipientOwns = "RecipientOwns",
	NotReady = "NotReady",
	NotSaving = "NotSaving",
	BuyOff = "BuyOff",
	GiftOff = "GiftOff",
	NoGiftPass = "NoGiftPass",
	NotGiftable = "NotGiftable",
	MomentFull = "MomentFull",
	Cancelled = "Cancelled",
})

export type Payload = {
	action: string,
	status: string,
	item: string?,
	kind: string?,
	recipient: number?,
	reason: string?,
	targets: { number }?,
}

local function isWhole(x: unknown): boolean
	return type(x) == "number" and x == math.floor(x)
end

local function isNamed(x: unknown, names: { [string]: string }): boolean
	return type(x) == "string" and names[x] == x
end

local function optional(x: unknown, kind: string): boolean
	return x == nil or type(x) == kind
end

local function validTargets(x: unknown): boolean
	if x == nil then
		return true
	end
	if type(x) ~= "table" then
		return false
	end
	for i, id in x :: { [unknown]: unknown } do
		if not isWhole(i) or not isWhole(id) then
			return false
		end
	end
	return true
end

function ProfileResult.valid(x: unknown): boolean
	if type(x) ~= "table" then
		return false
	end
	local p = x :: { [string]: unknown }
	if type(p.action) ~= "string" or not isNamed(p.status, ProfileResult.Status) then
		return false
	end
	local failed = p.status == ProfileResult.Status.Failed
	if failed ~= (p.reason ~= nil) or (failed and not isNamed(p.reason, ProfileResult.Reason)) then
		return false
	end
	if not (optional(p.item, "string") and optional(p.kind, "string")) then
		return false
	end
	return (p.recipient == nil or isWhole(p.recipient)) and validTargets(p.targets)
end

function ProfileResult.payload(p: Payload): Payload
	assert(ProfileResult.valid(p), "ProfileResult: a malformed payload")
	if p.targets ~= nil then
		table.freeze(p.targets)
	end
	return table.freeze(p)
end

return table.freeze(ProfileResult)
