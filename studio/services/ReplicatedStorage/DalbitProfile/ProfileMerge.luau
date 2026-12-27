--!strict
-- ProfileRules' deterministic merge. Only a durable write may spend and publish
-- progress awards. A view projects goals but defers their funds and wrap discoveries.
-- Offline: see tests/profile.luau and ServerScriptService/DalbitFood/tests/wrap_recovery.luau.
local ProfileStoreFields = require("./ProfileStoreFields")
local ProfileGrantMemory = require("./ProfileGrantMemory")
local KIND = require("./ProfileKinds").Kind
local Payments = require("./ProfilePayments")
local ProfileOwed = require("./ProfileOwed")
local Progress = require("./ProfileProgress")
local ProfileMerge = {}
export type Deps = {
	fresh: () -> any,
	unlocked: (any, any) -> { string },
	usable: (any, string, boolean?, any) -> boolean,
	set: ({ string }) -> { [string]: boolean },
	copy: (any) -> any,
}

-- whether an entry still applies to `out` (a once-ever grant not yet there, an item not yet owned), marking it there
local function claim(out: any, e: any): boolean
	if
		(e.once and out[e.once.set][e.once.key] ~= nil)
		or (e.day and out.lastDaily and out.lastDaily >= e.day)
		or (e.umbra and out.umbra)
		or (e.unlock and out.unlocked[e.unlock]) -- a role lock opened already: no charge
		or (e.item and out.owned[e.item]) -- owned already (bought or given on another server meanwhile): no charge,
	then -- no ribbon
		return false
	end
	if e.once then
		out[e.once.set][e.once.key] = if e.once.value ~= nil then e.once.value else true
	end
	if e.day then
		out.lastDaily = e.day
	end
	if e.umbra then
		out.umbra = e.umbra
	end
	return true
end

-- whether an entry is a purchase checked against the stored balance: a BUY or a GIFT's payment made while the store
-- was known (not `blind`)
local function checked(e: any): boolean
	return e.price ~= nil and (e.item ~= nil or e.gave ~= nil or e.unlock ~= nil) and e.blind ~= true
end

-- The stored value after a session: the ledger's entries merged onto `stored` (a decoded profile, or nil when the store
-- holds none), whether this merge granted the welcome, and the purchases it refused. The grants and refusals lists
-- each retain their newest R.grantMemory IDs independently. A retained refusal still rejects a retried BUY or
-- balance-checked purchase after its grant expires, without refreshing either list. A first-ever
-- profile (stored nil) gets the welcome, whether or not the session's load succeeded: the save's transform sees what
-- the store really holds. An equip applies when the item is usable (usable): owned, or, in a STAFF player's view
-- (`staff`), sold in the shop; the save merges without `staff`, so an equip of an item not owned (a refused purchase's
-- too) is never stored. `stored` is never changed.
function ProfileMerge.run(
	d: Deps,
	stored: any,
	ledger: any,
	R: any,
	staff: boolean?,
	projection: boolean
): (any, boolean, { any }, { any })
	local out = if stored ~= nil then d.copy(stored) else d.fresh()
	local earned = 0
	local refused = {}
	local welcomed = stored == nil
	if welcomed then
		earned += R.earn.Welcome
	end
	local balance = out.balance + earned
	local seen, wasRefused = d.set(out.grants), d.set(out.refusals)
	local effects: { any } = {}
	Progress.prepare(out, seen, R)
	for _, e in ledger.entries do
		if e.wrap ~= nil or e.goal ~= nil then
			local amount = Progress.apply(out, e, seen, effects, R, projection)
			earned += amount
			balance += amount
			continue
		end
		if e.sections ~= nil then
			e = Progress.snapshot(out, e, R)
		end
		local delta = Payments.apply(out, e, balance, R, refused)
		if delta ~= nil then
			balance += delta
			continue
		end
		if seen[e.id] or (wasRefused[e.id] and (e.kind == KIND.Buy or checked(e))) then
			if wasRefused[e.id] then
				table.insert(refused, e) -- refused where it was first merged: refused again, never read as paid
			end
			continue
		end
		if
			e.receipt ~= nil
			and e.item ~= nil
			and e.skipOwned == true
			and out.owned[e.item] ~= nil
			and out.receipts[e.receipt] == nil
		then
			continue -- a gift the stored profile already owns: no receipt, no grant (the store sends it to the buyer)
		end
		seen[e.id] = true
		table.insert(out.grants, e.id)
		if e.receipt ~= nil then
			if out.receipts[e.receipt] ~= nil then
				continue -- a receipt already granted: nothing more
			end
			out.receipts[e.receipt] = true
		end
		if e.item ~= nil and e.ownedBought ~= nil and out.owned[e.item] ~= nil then
			-- a paid item the stored profile already owns: its MOON instead (decided against what the store holds)
			e = table.clone(e)
			e.item, e.from = nil, nil
			e.bought = e.ownedBought
		end
		if ProfileOwed.settling(e) then
			e = ProfileOwed.take(out, e) -- settled from the stored record, or nothing when it is gone
			if e == nil then
				continue
			end
		end
		if not claim(out, e) then
			if e.kind == KIND.Buy then
				table.insert(refused, e)
				table.insert(out.refusals, e.id)
			end
			ProfileOwed.dropped(out, e) -- a dropped MOON gift: its giver is owed (ProfileOwed)
			continue
		end
		local points, price = e.points or 0, e.price or 0
		if checked(e) and balance + points < price then
			table.insert(refused, e)
			table.insert(out.refusals, e.id)
			continue
		end
		earned += points
		-- a refund gives MOON back, and bought MOON arrives, without earning it
		balance += points - price + (e.refund or 0) + (e.bought or 0)
		local acknowledged = Payments.sections(out, e, R)
		ProfileStoreFields.apply(out, e)
		if acknowledged ~= nil then
			out.sections[R.purchaseSection][R.purchaseField] = acknowledged
		end
		if e.kind == KIND.Buy and Payments.enabled(R) then
			out.purchaseCredits[e.id] = { item = e.item, gift = false }
		end
		if e.item then
			out.owned[e.item] = true
			out.gifts[e.item] = e.from
		end
		for name, n in e.stats or {} do
			out.stats[name] = (out.stats[name] or 0) + n
		end
		for role, n in e.shifts or {} do
			out.shifts[role] = (out.shifts[role] or 0) + n
		end
		for name, n in e.best or {} do
			out.best[name] = math.max(out.best[name] or 0, n)
		end
		for _, star in e.met or {} do
			out.met[star] = true
		end
	end
	out.balance = math.max(0, balance)
	out.earned += earned
	for _, id in d.unlocked(out, R) do
		out.owned[id] = true
	end
	for slot, id in ledger.equips do
		if id == false then
			out.equipped[slot] = nil
		elseif d.usable(out, id, staff, R) then
			out.equipped[slot] = id
		end
	end
	ProfileGrantMemory.trim(out, R.grantMemory)
	return out, welcomed, refused, effects
end
return table.freeze(ProfileMerge)
