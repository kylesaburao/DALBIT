--!strict
-- ProfileStoreFields: the stored fields the Robux store adds to a profile (brief 61), split from ProfileRules: how they
-- decode from a stored value and how a ledger entry changes them in a merge. Pure Luau with no Roblox API.
--   `passes` { [pass key] = true } the game passes held as the last ownership check found them; `receipts` { [PurchaseId]
--   = true } the purchases granted (only grows, so a receipt delivered again grants nothing; kept whole because a
--   purchase is rare and a forgotten id would grant twice); `pendingGifts` { [product id] = { recipient = userId, from =
--   the buyer's name? } } the gift a buyer is about to pay for, one per product, the latest wins; `owedMoments` a list of
--   { kind, purchaseId }: the moments paid for and not yet shown; `lastFreeMoment` the UTC day number of the
--   VIP's last free daily moment (only grows); `unlocked` { [lock key] = true } the role locks opened with MOON (brief 61
--   item 35; Kit.Profile.RoleLocks' keys); `owedOut` and `owedMoon`, the MOON owed back to a dropped gift's giver
--   (ProfileOwed's).
--
--   ProfileStoreFields.decode(raw, p)   reads the five fields, `lastFreeMoment`, `unlocked`, `sections` (ProfileSections) and ProfileOwed's, of a stored value `raw`
--                                       into the decoded profile `p`; a missing or wrongly typed field becomes empty
--   ProfileStoreFields.apply(out, e)    applies an entry's store fields to the profile being merged: `passes` { [key] =
--                                       held } sets or clears passes, `intent` { product, recipient, from } sets a gift
--                                       intent and `intentClear` (a product id) clears one, `owed` { kind, purchaseId }
--                                       adds an owed moment and `owedDone` (a purchaseId) removes it, and
--                                       `sections` { [name] = data } replaces each named section whole, and
--                                       `freeMomentDay` raises lastFreeMoment to that day, `unlock` (a lock key) opens a role lock,
--                                       and ProfileOwed.apply's `owedIn` and `owedSent`
-- Owner: ProfileRules (the profile's merge). Offline test: tests/profile.luau and the store's (tests/store.luau).
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileStoreFields. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau.
local ProfileOwed = require("./ProfileOwed")
local ProfileSections = require("./ProfileSections")

local ProfileStoreFields = {}

local function isCount(x: any): boolean
	return type(x) == "number" and x == x and x >= 0 and x ~= math.huge
end

-- a set of text keys whose values are true
local function setOf(raw: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(raw) == "table" then
		for k, v in raw do
			if type(k) == "string" and v == true then
				out[k] = true
			end
		end
	end
	return out
end

local function intentsOf(raw: any): { [string]: any }
	local out: { [string]: any } = {}
	if type(raw) == "table" then
		for k, v in raw do
			if type(k) == "string" and type(v) == "table" and isCount(v.recipient) then
				out[k] = {
					id = if type(v.id) == "string" then v.id else nil,
					recipient = v.recipient,
					from = if type(v.from) == "string" then v.from else nil,
				}
			end
		end
	end
	return out
end

local function momentsOf(raw: any): { any }
	local list = {}
	if type(raw) == "table" then
		for _, m in raw do
			if type(m) == "table" and type(m.kind) == "string" and type(m.purchaseId) == "string" then
				table.insert(list, { kind = m.kind, purchaseId = m.purchaseId })
			end
		end
	end
	return list
end

function ProfileStoreFields.decode(raw: any, p: any)
	p.passes = setOf(raw.passes)
	p.receipts = setOf(raw.receipts)
	p.pendingGifts = intentsOf(raw.pendingGifts)
	p.owedMoments = momentsOf(raw.owedMoments)
	p.sections = ProfileSections.decode(raw.sections)
	p.unlocked = setOf(raw.unlocked)
	p.lastFreeMoment = if isCount(raw.lastFreeMoment) then raw.lastFreeMoment else nil
	ProfileOwed.decode(raw, p)
end

function ProfileStoreFields.apply(out: any, e: any)
	if e.sections ~= nil then
		for name, data in e.sections do
			out.sections[name] = ProfileSections.copy(data) -- the later entry replaces the whole section
		end
	end
	if e.unlock ~= nil then
		out.unlocked[e.unlock] = true
	end
	if e.passes ~= nil then
		for key, held in e.passes do
			out.passes[key] = if held then true else nil
		end
	end
	if e.intent ~= nil then
		out.pendingGifts[e.intent.product] = { id = e.id, recipient = e.intent.recipient, from = e.intent.from }
	end
	if
		e.intentClear ~= nil
		and (
			e.route == nil
			or (
				out.pendingGifts[e.intentClear] ~= nil
				and out.pendingGifts[e.intentClear].id == e.route.intentId
				and out.pendingGifts[e.intentClear].recipient == e.route.recipient
			)
		)
	then
		out.pendingGifts[e.intentClear] = nil
	end
	if e.owed ~= nil then
		table.insert(out.owedMoments, { kind = e.owed.kind, purchaseId = e.owed.purchaseId })
	end
	if e.freeMomentDay ~= nil and (out.lastFreeMoment == nil or out.lastFreeMoment < e.freeMomentDay) then
		out.lastFreeMoment = e.freeMomentDay
	end
	if e.owedDone ~= nil then
		for i = #out.owedMoments, 1, -1 do
			if out.owedMoments[i].purchaseId == e.owedDone then
				table.remove(out.owedMoments, i)
			end
		end
	end
	ProfileOwed.apply(out, e)
end

return table.freeze(ProfileStoreFields)
