-- The player profile's rules (phase 6c1; docs/detail-notes/6c-design.md decisions 17-30): pure Luau on plain values,
-- no Roblox API. Shared by the profile server (what a grant, a purchase or an equip may be; what a save writes) and the
-- MOON panel (the stats rows, what is owned), and driven by the offline tests
-- (studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau). Its values come in through `new` (Kit.Profile,
-- ServerStorage.DalbitBuild.Catalogue and Kit.Celeb.Stars); it requires only ProfileStoreFields.
--
-- The model: a session is the value stored at load (or nil: nothing stored, or the load failed) plus this session's
-- LEDGER of deltas: entries (each with a grant id: points earned or spent, an item gained, stat increments, a set
-- addition) and the latest equip per slot. `merge(stored, ledger, R)` is the one function the save's UpdateAsync
-- transform calls, on whatever value the store hands it: counters add, sets union, `earned` only grows, equips take
-- the session's latest. The balance runs through the entries in order from the stored balance: each adds its points,
-- and a purchase (a BUY or a GIFT's payment) made while the store was known is charged only when the running balance
-- covers it, else it is refused there (no item, no charge; the save warns). A purchase made while the load had failed
-- (`blind`) is kept and the balance floors at 0 (DECISIONS b25-15), as it does for a rule's debit (SPILL).
-- Every entry's id is remembered in the stored `grants` (newest GrantMemory kept), so a ledger merged twice, or an
-- entry already merged by an earlier save, counts once. Once-ever grants (a visit, a card, UMBRA, the day's DAILY) are
-- also checked against the stored sets, so a session whose load failed can't earn them a second time. A successful
-- save drops the entries it covered (`saved`). What the player sees is `view`: the ledger merged onto the stored value.
--
-- The grant rules each take the session, the event, the time and R, add an entry when the grant holds and return
-- (true, entry) or (false, reason). Reasons: "event" (a malformed event), "granted" (that grant id already counted),
-- "bites", "seating", "shift", "short", "jobs", "stat", "area", "once", "day", "star", "night", "item", "earned",
-- "owned", "balance", "self", "slot", "checked", "pieces", "burnt", "free".
-- CHEF and SPILL (brief 22 item 43, interfaces C7) are grant rules too: CHEF earns, SPILL takes MOON back as a ledger
-- entry with a price, like a purchase, never more than the balance it sees.
-- The Robux store (brief 61; ServerScriptService.DalbitProfile.Store builds the entries through `record`) adds five stored
-- fields, each changed only by ledger entries (ProfileStoreFields): passes, receipts, pendingGifts, owedMoments and lastFreeMoment. An
-- entry with `receipt` counts only when that id is not in `receipts`, and records it in the same merge; `bought` is MOON
-- bought with Robux (added to the balance, never to `earned`). A first-ever profile written by one of these entries (a
-- gift to a player who has never joined) gets the welcome MOON in that same merge, as any first write does, and shows no
-- welcome when they first join.
-- The play multiplier (ProfileMultiplier, Kit.Store.Multiplier): a grant of a kind earned by play (ProfileKinds.Multiplied)
-- is credited with its points already multiplied, by the factor the server gives the session (`setFactor`), so the entry
-- and the toast carry the final points; the merge adds them as they are. `fixed` and `play` are the grants other systems
-- make through ProfileApi (a fixed reward, never multiplied; a play earning, multiplied), each counted once per id.
-- `sections` (ProfileSections) are saved sub-tables another system keeps: `section` and `setSection`.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau in the project folder.
local ProfileStoreFields = require("./ProfileStoreFields")
local ProfileKinds = require("./ProfileKinds")
local ProfileMultiplier = require("./ProfileMultiplier")
local ProfileSections = require("./ProfileSections")

local ProfileRules = {}

-- the stored formats older than Kit.Profile.Version, each upgraded one step: [v] = function(raw) -> raw in format v + 1
ProfileRules.Upgrades = {}

-- the ledger kinds of the CHEF and SPILL rules (Kit.Profile.ToastWords' keys)
ProfileRules.KIND = table.freeze({ Chef = ProfileKinds.Kind.Chef, Spill = ProfileKinds.Kind.Spill })
local KIND = ProfileKinds.Kind

-- the stats the rules themselves write (each must be one of Kit.Profile.Counters or Best; `new` checks)
local MEALS, TOASTS, NIGHTS_OUT, SKY_NIGHTS = "meals", "toasts", "nightsOut", "skyGardenNights"
local TOAST_TABLE = "toastTable"
local MINUTE = 60 -- seconds in a minute: Kit.Profile.Shift.MinMinutes against os.time's seconds

-- the stored table's fields this format knows; any other is kept as it is (a newer server's data)
local KNOWN = {
	v = true,
	balance = true,
	earned = true,
	owned = true,
	gifts = true,
	equipped = true,
	stats = true,
	shifts = true,
	best = true,
	visits = true,
	album = true,
	met = true,
	umbra = true,
	lastDaily = true,
	grants = true,
	passes = true,
	receipts = true,
	pendingGifts = true,
	owedMoments = true,
	sections = true,
	lastFreeMoment = true,
}

local function set(list)
	local s = {}
	for _, v in list do
		s[v] = true
	end
	return s
end

local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local t = {}
	for k, x in v do
		t[k] = deepCopy(x)
	end
	return t
end

-- a finite number at or above 0, else nil
local function count(x)
	if type(x) == "number" and x == x and x >= 0 and x ~= math.huge then
		return x
	end
	return nil
end

-- The rules' values: Kit.Profile (K), the catalogue (Catalogue: Items, Slots, Title, Played) and the stars
-- (Kit.Celeb.Stars: id -> { group, ... }; nil until the roster lands, when no card or star rule can hold).
function ProfileRules.new(K, catalogue, stars, vipPass: string?, store: any?)
	local R = {
		version = K.Version,
		earn = K.Earn,
		spend = K.Spend,
		chef = K.Chef,
		spill = K.Spill,
		meal = K.Meal,
		shift = K.Shift,
		daySeconds = K.DaySeconds,
		grantMemory = K.GrantMemory,
		areas = set(K.VisitAreas),
		counters = set(K.Counters),
		best = set(K.Best),
		stats = K.Stats,
		statGroups = K.StatGroups,
		items = catalogue.Items,
		slots = set(catalogue.Slots),
		played = catalogue.Played,
		stars = stars or {},
		sale = catalogue.Sale or {},
		vipPass = vipPass,
		multiplier = if store ~= nil then ProfileMultiplier.new(store) else nil,
	}
	for _, name in { MEALS, TOASTS, NIGHTS_OUT, SKY_NIGHTS } do
		assert(R.counters[name], "ProfileRules: " .. name .. " is not in Kit.Profile.Counters")
	end
	assert(R.best[TOAST_TABLE], "ProfileRules: " .. TOAST_TABLE .. " is not in Kit.Profile.Best")
	return R
end

-- ---------------------------------------------------------------- the stored value

-- an empty profile: no points, nothing owned, nothing counted
function ProfileRules.fresh()
	return {
		balance = 0,
		earned = 0,
		owned = {},
		gifts = {},
		equipped = {},
		stats = {},
		shifts = {},
		best = {},
		visits = {},
		album = {},
		met = {},
		umbra = nil,
		lastDaily = nil,
		grants = {},
		extra = {},
		passes = {},
		receipts = {},
		pendingGifts = {},
		owedMoments = {},
		sections = {},
		lastFreeMoment = nil,
	}
end

local function mapOf(raw, check)
	local out = {}
	if type(raw) == "table" then
		for k, v in raw do
			if type(k) == "string" then
				local ok = check(v)
				if ok ~= nil then
					out[k] = ok
				end
			end
		end
	end
	return out
end
local function isTrue(v)
	return if v == true then true else nil
end
local function isString(v)
	return if type(v) == "string" then v else nil
end

-- The profile in a stored value: nil when nothing is stored; a fresh profile when the value isn't a table (never a
-- first-ever profile, so it gets no welcome). An older format is upgraded first (Upgrades); a newer one is read as
-- this one. A missing or wrongly typed field becomes its default; an unknown field is kept in `extra` and written back.
function ProfileRules.decode(raw, R)
	if raw == nil then
		return nil
	end
	local p = ProfileRules.fresh()
	if type(raw) ~= "table" then
		return p
	end
	local v = if type(raw.v) == "number" then raw.v else R.version
	for step = v, R.version - 1 do
		local up = ProfileRules.Upgrades[step]
		if up then
			raw = up(raw)
		end
	end
	p.balance = count(raw.balance) or 0
	p.earned = count(raw.earned) or 0
	p.owned = mapOf(raw.owned, isTrue)
	p.gifts = mapOf(raw.gifts, isString)
	p.equipped = mapOf(raw.equipped, isString)
	p.stats = mapOf(raw.stats, count)
	p.shifts = mapOf(raw.shifts, count)
	p.best = mapOf(raw.best, count)
	p.visits = mapOf(raw.visits, isTrue)
	p.album = mapOf(raw.album, count)
	p.met = mapOf(raw.met, isTrue)
	ProfileStoreFields.decode(raw, p)
	p.umbra = count(raw.umbra)
	p.lastDaily = count(raw.lastDaily)
	if type(raw.grants) == "table" then
		for _, id in raw.grants do
			if type(id) == "string" then
				table.insert(p.grants, id)
			end
		end
	end
	for k, x in raw do
		if not KNOWN[k] then
			p.extra[k] = deepCopy(x)
		end
	end
	return p
end

-- the stored value of a profile: { v = Kit.Profile.Version, the fields, the unknown fields as they came }
function ProfileRules.encode(p, R)
	local t = deepCopy(p.extra)
	for k, x in p do
		if k ~= "extra" then
			t[k] = deepCopy(x)
		end
	end
	t.v = R.version
	return t
end

-- ---------------------------------------------------------------- titles and stats

-- whether an earned title's rule (Catalogue's `earn`) holds for a profile
function ProfileRules.holds(p, rule, R): boolean
	if rule.stat then
		return (p.stats[rule.stat] or 0) >= rule.at
	elseif rule.shifts then
		return (p.shifts[rule.shifts] or 0) >= rule.at
	elseif rule.best then
		return (p.best[rule.best] or 0) >= rule.at
	elseif rule.flag == "umbra" then
		return p.umbra ~= nil
	elseif rule.cards or rule.met then
		-- every star of the group (or every star) is in the album (or met); none at all never holds
		local any = false
		for id, star in R.stars do
			if rule.met or star.group == rule.cards then
				any = true
				if not (if rule.met then p.met[id] else p.album[id]) then
					return false
				end
			end
		end
		return any
	end
	return false
end

-- the earned titles a profile's rules hold that it doesn't own yet, in the catalogue's order
function ProfileRules.unlocked(p, R): { string }
	local ids = {}
	for id, item in R.items do
		if item.earn and not p.owned[id] and ProfileRules.holds(p, item.earn, R) then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return R.items[a].order < R.items[b].order
	end)
	return ids
end

local function size(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- a STATS row's value (Kit.Profile.Stats): shifts sums the roles; venues, celebsMet, photocards and umbraFound count
-- the visits, the stars met, the album and the UMBRA discovery; any other is its counter
function ProfileRules.stat(p, name: string): number
	if name == "shifts" then
		local n = 0
		for _, k in p.shifts do
			n += k
		end
		return n
	elseif name == "venues" then
		return size(p.visits)
	elseif name == "celebsMet" then
		return size(p.met)
	elseif name == "photocards" then
		return size(p.album)
	elseif name == "umbraFound" then
		return if p.umbra then 1 else 0
	end
	return p.stats[name] or 0
end

-- the STATS tab's rows in order: { group, name, value }
function ProfileRules.statRows(p, R)
	local rows = {}
	for _, group in R.statGroups do
		for _, name in R.stats[group] do
			table.insert(rows, { group = group, name = name, value = ProfileRules.stat(p, name) })
		end
	end
	return rows
end

-- ---------------------------------------------------------------- what a player may use

-- Whether a profile may use an item (equip it, wear it, play it): one it owns, an item of the VIP set (Catalogue.Sale.Vip)
-- while the profile holds the VIP pass, or, for a STAFF player (brief 25 answer 3: the sky's staff grant), any item the
-- shop sells (wearables, table flair, moves, emotes, bought titles, premium items). A STAFF
-- player's use is never ownership: nothing is stored as owned and no MOON is spent, so revoking STAFF takes the items
-- away; earned titles, cards and the album are only ever the profile's own.
function ProfileRules.usable(p, id: string, staff: boolean?, R): boolean
	if p.owned[id] then
		return true
	end
	local item = R.items[id]
	if item == nil then
		return false
	end
	if staff == true and (item.price ~= nil or item.sale ~= nil) then
		return true
	end
	-- an item of the VIP set is usable while the VIP pass is held (the profile's `passes`)
	return item.sale ~= nil and item.sale == R.sale.Vip and R.vipPass ~= nil and p.passes[R.vipPass] ~= nil
end

-- whether a profile may hold a star's photocard (decision 29): a card in its album
function ProfileRules.canHold(p, star): boolean
	return type(star) == "string" and p.album[star] ~= nil
end

-- ---------------------------------------------------------------- the merge

-- whether an entry still applies to `out` (a once-ever grant not yet there, an item not yet owned), marking it there
local function claim(out, e): boolean
	if
		(e.once and out[e.once.set][e.once.key] ~= nil)
		or (e.day and out.lastDaily and out.lastDaily >= e.day)
		or (e.umbra and out.umbra)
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
local function checked(e): boolean
	return e.price ~= nil and (e.item ~= nil or e.gave ~= nil) and e.blind ~= true
end

-- The stored value after a session: the ledger's entries merged onto `stored` (a decoded profile, or nil when the
-- store holds none), whether this merge granted the welcome, and the purchases it refused (their entries in order: a
-- stored balance that can't cover them, as when another server spent it meanwhile; their ids are remembered, so a
-- refused purchase is never charged later). A first-ever profile (stored nil) gets the welcome, whether or not the
-- session's load succeeded: the save's transform sees what the store really holds. An equip applies when the item is
-- usable (usable): owned, or, in a STAFF player's view (`staff`), sold in the shop; the save merges without `staff`, so
-- an equip of an item not owned (a refused purchase's too) is never stored. `stored` is never changed.
function ProfileRules.merge(stored, ledger, R, staff: boolean?)
	local out = if stored then deepCopy(stored) else ProfileRules.fresh()
	local earned = 0
	local refused = {}
	local welcomed = stored == nil
	if welcomed then
		earned += R.earn.Welcome
	end
	local balance = out.balance + earned
	local seen = set(out.grants)
	for _, e in ledger.entries do
		if seen[e.id] then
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
		if not claim(out, e) then
			continue
		end
		local points, price = e.points or 0, e.price or 0
		if checked(e) and balance + points < price then
			table.insert(refused, e)
			continue
		end
		earned += points
		-- a refund gives MOON back, and bought MOON arrives, without earning it
		balance += points - price + (e.refund or 0) + (e.bought or 0)
		ProfileStoreFields.apply(out, e)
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
	for _, id in ProfileRules.unlocked(out, R) do
		out.owned[id] = true
	end
	for slot, id in ledger.equips do
		if id == false then
			out.equipped[slot] = nil
		elseif ProfileRules.usable(out, id, staff, R) then
			out.equipped[slot] = id
		end
	end
	local extra = #out.grants - R.grantMemory
	if extra > 0 then
		out.grants = table.move(out.grants, extra + 1, #out.grants, 1, {})
	end
	return out, welcomed, refused
end

-- ---------------------------------------------------------------- the session

-- A player's session: `id` unique across servers and joins (the server's JobId, the UserId and the join time), the
-- decoded stored value (nil: none stored, or the load failed) and whether the load succeeded.
function ProfileRules.session(id: string, stored, loaded: boolean)
	return {
		id = id,
		stored = stored,
		ledger = { loaded = loaded, entries = {}, equips = {} },
		-- this session's memory, never stored: each seat's last sitting ({ left, granted }), the meals (by meal id)
		-- that earned a toast, the shift on, the entry count for grant ids, the gifts held for their payment (gift), the
		-- play multiplier's function (setFactor)
		memory = { seats = {}, toasted = {}, shift = nil, seq = 0, gifts = {}, factor = nil },
	}
end

-- a background load succeeded after a failed one: the stored value is known now
function ProfileRules.loaded(session, stored)
	session.stored = stored
	session.ledger.loaded = true
end

-- A save succeeded with `stored` (merge's result) covering the ledger's first `covered` entries (its length when the
-- save began, taken before UpdateAsync yields): those leave the ledger, later ones stay for the next save. The equips
-- stay (the latest still holds). The store is known from then on, so a background load stops; a failed-load session's
-- save onto a store that held nothing grants the welcome there. The save's transform is
-- function(old) return encode(merge(decode(old, R), ledger, R), R) end, safe to run more than once: merge changes
-- neither its arguments. `refused` is merge's third value. Returns what the save settled (review F3-03, the user's
-- answer): { notEnough = a purchase or a gift's payment was refused (the server toasts Kit.Profile.RefusedToast),
-- deliver = the held gifts whose payment landed (each { recipient, entry }: the server hands the entry to the
-- recipient, deliver), cancelled = the held gifts whose payment was refused (the recipient gets nothing) }.
function ProfileRules.saved(session, stored, covered: number, refused)
	local entries = session.ledger.entries
	local outcome = { notEnough = false, deliver = {}, cancelled = {} }
	local refusedIds = {}
	for _, e in refused or {} do
		refusedIds[e.id] = true
		outcome.notEnough = true
	end
	local held = session.memory.gifts
	for i = 1, covered do
		local g = held[entries[i].id]
		if g ~= nil then
			held[entries[i].id] = nil
			table.insert(if refusedIds[entries[i].id] then outcome.cancelled else outcome.deliver, g)
		end
	end
	session.ledger.entries = table.move(entries, covered + 1, #entries, 1, {})
	session.stored = stored
	session.ledger.loaded = true
	return outcome
end

-- What the player has now (merge's values): the ledger merged onto the stored value, and whether that shows the
-- welcome; `staff` a STAFF player's view (their equips of items they don't own show). A session whose load hasn't
-- succeeded can't know whether the store holds a profile, so it views its ledger on an empty one: no welcome until the
-- store answers (a load, or a save that merged onto nothing).
function ProfileRules.view(session, R, staff: boolean?)
	local stored = session.stored
	if stored == nil and not session.ledger.loaded then
		stored = ProfileRules.fresh()
	end
	return ProfileRules.merge(stored, session.ledger, R, staff)
end

-- STAFF revoked: the session's equips of items it doesn't own are dropped, so each such slot shows its stored equip
-- again (always an owned item, or none). Returns whether any was dropped.
function ProfileRules.revoke(session, R): boolean
	local view = ProfileRules.view(session, R)
	local dropped = false
	for slot, id in session.ledger.equips do
		if id ~= false and not ProfileRules.usable(view, id, false, R) then
			session.ledger.equips[slot] = nil
			dropped = true
		end
	end
	return dropped
end

-- whether a grant id is counted already: stored, or in this session's ledger
local function known(session, id: string): boolean
	for _, e in session.ledger.entries do
		if e.id == id then
			return true
		end
	end
	if session.stored then
		for _, g in session.stored.grants do
			if g == id then
				return true
			end
		end
	end
	return false
end

-- a grant id of this session's own: unique across servers by the session's id
local function newId(session, kind: string): string
	session.memory.seq += 1
	return session.id .. ":" .. kind .. ":" .. session.memory.seq
end

local function add(session, e)
	table.insert(session.ledger.entries, e)
	return true, e
end

-- The play multiplier's factor of a session: `factor()` is called at each credit and gives the number the session's
-- play points are multiplied by now (the server's: ProfileMultiplier.of on the passes held and STAFF). Without one, 1.
function ProfileRules.setFactor(session, factor: (() -> number)?)
	session.memory.factor = factor
end

-- an entry added with its points multiplied when its kind is earned by play
local function credit(session, e, R)
	local factor = session.memory.factor
	if e.points ~= nil and R.multiplier ~= nil and factor ~= nil then
		e.points = R.multiplier.scale(e.kind, e.points, factor())
	end
	return add(session, e)
end

-- An entry of the Robux store's (see the header): `fields` are its fields (receipt, bought, passes, intent and the
-- rest), `kind` its ledger kind, `id` its grant id (a receipt's is its own: `receipt:<PurchaseId>`, so the same receipt
-- is never added twice), else a session-unique one. Returns (true, entry), or (false, "granted") when that id counts.
function ProfileRules.record(session, kind: string, fields, id: string?)
	local e = table.clone(fields)
	e.kind = kind
	if id ~= nil then
		if known(session, id) then
			return false, "granted"
		end
		e.id = id
	else
		e.id = newId(session, string.lower(kind))
	end
	return add(session, e)
end

-- ---------------------------------------------------------------- the grants

-- MEAL (decision 18), on builder2's MealComplete: ev = { id = mealId, seat = the seat's key, bites = n, start = the
-- sitting's start (s), left = when the player left the seat (s; a meal kept for its carried tools completes later,
-- brief 37 answer 80) }. The sitting ended at `left`, or at `now` when it is missing, not a number or after now. The
-- meal's toast memory goes with it (toast's `meal`). A sitting that starts AwaySeconds or more after the last one at
-- that seat ended is a new seating; one MEAL per seating, at MinBites bites or more. Every sitting is remembered,
-- granted or not.
function ProfileRules.meal(session, ev, now: number, R)
	if type(ev) ~= "table" or type(ev.id) ~= "string" or type(ev.seat) ~= "string" then
		return false, "event"
	end
	-- the meal has ended: no toast names it again
	session.memory.toasted[ev.id] = nil
	local id = "meal:" .. ev.id
	if known(session, id) then
		return false, "granted"
	end
	local seats = session.memory.seats
	local prev = seats[ev.seat]
	local start = if type(ev.start) == "number" then ev.start else now
	local granted = prev ~= nil and start - prev.left < R.meal.AwaySeconds and prev.granted
	local left = if type(ev.left) == "number" and ev.left <= now then ev.left else now
	local sitting = { left = left, granted = granted }
	seats[ev.seat] = sitting
	if (count(ev.bites) or 0) < R.meal.MinBites then
		return false, "bites"
	end
	if granted then
		return false, "seating"
	end
	sitting.granted = true
	return credit(
		session,
		{ id = id, kind = KIND.Meal, points = R.earn.Meal, stats = { [MEALS] = 1 }, tableKey = ev.seat },
		R
	)
end

-- CHEF (brief 22 item 43, interfaces C7), on MealComplete: ev = { id = mealId, checked = the check was asked for,
-- grilled = pieces taken off the grill done, burnt = pieces burnt (each piece the last placer's or flipper's) }. Chef
-- MOON once per meal, when checked, with Chef.MinPieces grilled at least and none burnt.
function ProfileRules.chef(session, ev, _now: number, R)
	if type(ev) ~= "table" or type(ev.id) ~= "string" then
		return false, "event"
	end
	local grilled, burnt = count(ev.grilled), count(ev.burnt)
	if grilled == nil or burnt == nil then
		return false, "event"
	end
	if ev.checked ~= true then
		return false, "checked"
	end
	if grilled < R.chef.MinPieces then
		return false, "pieces"
	end
	if burnt > 0 then
		return false, "burnt"
	end
	local id = "chef:" .. ev.id
	if known(session, id) then
		return false, "granted"
	end
	return credit(session, { id = id, kind = KIND.Chef, points = R.earn.Chef }, R)
end

-- SPILL (brief 22 item 43, interfaces C7), on each spill in a meal: ev = { id = mealId, count = the meal's spills so
-- far }. Spill.Free spills cost nothing; the next (count Spill.Free + 1) takes Spend.Spill back, once per meal, never
-- below 0: the price is at most the balance the session sees (view), and nothing is taken from an empty balance
-- ("balance"). Later spills in the meal cost nothing more ("free" before the charge, "granted" after).
function ProfileRules.spill(session, ev, _now: number, R)
	if type(ev) ~= "table" or type(ev.id) ~= "string" or count(ev.count) == nil then
		return false, "event"
	end
	if ev.count ~= R.spill.Free + 1 then
		return false, if ev.count > R.spill.Free then "granted" else "free"
	end
	local id = "spill:" .. ev.id
	if known(session, id) then
		return false, "granted"
	end
	local price = math.min(R.spend.Spill, ProfileRules.view(session, R).balance)
	if price <= 0 then
		return false, "balance"
	end
	return add(session, { id = id, kind = KIND.Spill, price = price })
end

-- a toast (decision 17): ev = { meal = the toaster's meal id (the MealComplete id it will end with) while their meal
-- has been served, else nil; atTable = the number toasting at the table }. Every toast counts (toasts; the best
-- toastTable for FULL TABLE); only a toast during a meal earns Toast, the first one of each meal.
function ProfileRules.toast(session, ev, now: number, R)
	if type(ev) ~= "table" then
		return false, "event"
	end
	local e = { id = newId(session, "toast"), kind = KIND.Toast, points = 0, stats = { [TOASTS] = 1 } }
	local at = count(ev.atTable)
	if at then
		e.best = { [TOAST_TABLE] = at }
		e.people = at
	end
	if type(ev.meal) == "string" and not session.memory.toasted[ev.meal] then
		session.memory.toasted[ev.meal] = true
		e.points = R.earn.Toast
	end
	return credit(session, e, R)
end

-- clocking in for a role (Kit.Npc.Staff's role names)
function ProfileRules.clockIn(session, role: string, now: number)
	if session.memory.shift then
		return false, "shift"
	end
	session.memory.shift = { role = role, start = now, jobs = 0 }
	return true
end

-- a job done on shift: Job MOON, and its stat (a counter: traysCarried, drinksMixed, guestsSeated, tracksPlayed) when
-- ev.stat names one
function ProfileRules.job(session, ev, now: number, R)
	local shift = session.memory.shift
	if not shift then
		return false, "shift"
	end
	local stat = type(ev) == "table" and ev.stat or nil
	if stat ~= nil and not R.counters[stat] then
		return false, "stat"
	end
	shift.jobs += 1
	return credit(session, {
		id = newId(session, "job"),
		kind = KIND.Job,
		points = R.earn.Job,
		stats = if stat then { [stat] = 1 } else nil,
	}, R)
end

-- clocking out (or the idle clock-out): SHIFT (decision 18) when clocked in MinMinutes with MinJobs jobs at least,
-- counted for the role. The jobs' points have counted already either way.
function ProfileRules.clockOut(session, now: number, R)
	local shift = session.memory.shift
	if not shift then
		return false, "shift"
	end
	session.memory.shift = nil
	if now - shift.start < R.shift.MinMinutes * MINUTE then
		return false, "short"
	end
	if shift.jobs < R.shift.MinJobs then
		return false, "jobs"
	end
	return credit(
		session,
		{ id = newId(session, "shift"), kind = KIND.Shift, points = R.earn.Shift, shifts = { [shift.role] = 1 } },
		R
	)
end

-- VISIT (decision 18): each of Kit.Profile.VisitAreas once ever
function ProfileRules.visit(session, area: string, now: number, R)
	if not R.areas[area] then
		return false, "area"
	end
	if ProfileRules.view(session, R).visits[area] then
		return false, "once"
	end
	return credit(session, {
		id = newId(session, "visit"),
		kind = KIND.Visit,
		points = R.earn.Visit,
		once = { set = "visits", key = area },
	}, R)
end

-- the UTC day number of a time: turns at 00:00 UTC
function ProfileRules.day(now: number, R): number
	return math.floor(now / R.daySeconds)
end

-- DAILY (decision 18), on joining: the first join each UTC day; it also counts a night out
function ProfileRules.daily(session, now: number, R)
	local day = ProfileRules.day(now, R)
	local id = "daily:" .. day
	local last = ProfileRules.view(session, R).lastDaily
	if known(session, id) or (last and last >= day) then
		return false, "day"
	end
	return credit(
		session,
		{ id = id, kind = KIND.Daily, points = R.earn.Daily, day = day, stats = { [NIGHTS_OUT] = 1 } },
		R
	)
end

-- meeting a celebrity (decision 17: an autograph or a toast with them): Celeb MOON once per star per server night
-- (`server` the server's JobId, `night` its night count), so a rejoin the same night counts nothing more
function ProfileRules.celeb(session, star: string, server: string, night: number, now: number, R)
	if not R.stars[star] then
		return false, "star"
	end
	local id = "celeb:" .. server .. ":" .. night .. ":" .. star
	if known(session, id) then
		return false, "night"
	end
	return credit(session, { id = id, kind = KIND.Celeb, points = R.earn.Celeb, met = { star } }, R)
end

-- a photocard for the album (decision 29), on builder4's CardGranted: once per star, kept with the time
function ProfileRules.card(session, star: string, now: number, R)
	if not R.stars[star] then
		return false, "star"
	end
	if ProfileRules.view(session, R).album[star] then
		return false, "once"
	end
	return credit(
		session,
		{ id = newId(session, "card"), kind = KIND.Card, once = { set = "album", key = star, value = now } },
		R
	)
end

-- UMBRA found (decision 30): Umbra MOON once ever; the UMBRA INITIATE title follows from its rule
function ProfileRules.umbra(session, now: number, R)
	if ProfileRules.view(session, R).umbra then
		return false, "once"
	end
	return credit(session, { id = newId(session, "umbra"), kind = KIND.Umbra, points = R.earn.Umbra, umbra = now }, R)
end

-- a night in the Sky Garden (CLOUD WATCHER): once per server night
function ProfileRules.skyGarden(session, server: string, night: number, now: number, R)
	local id = "sky:" .. server .. ":" .. night
	if known(session, id) then
		return false, "night"
	end
	return add(session, { id = id, stats = { [SKY_NIGHTS] = 1 } })
end

-- a counted stat with no points (perfectPieces, burntPieces, refills and the like): n more. Callers batch a sitting's
-- counts into one call, so a long session's entries stay well inside Kit.Profile.GrantMemory.
function ProfileRules.count(session, stat: string, n: number, now: number, R)
	if not R.counters[stat] or not count(n) or n == 0 then
		return false, "stat"
	end
	return add(session, { id = newId(session, "count"), stats = { [stat] = n } })
end

-- A grant another system makes (ProfileApi.grantFixed and grantPlay): ev = { id, points, word }, a whole number of MOON
-- above 0 and the toast's word; counted once per id and kind ("granted" after), "event" when malformed.
local function outside(session, kind: string, ev, R)
	if type(ev) ~= "table" or type(ev.id) ~= "string" or ev.id == "" or type(ev.word) ~= "string" then
		return false, "event"
	end
	local points = count(ev.points)
	if points == nil or points <= 0 or points ~= math.floor(points) then
		return false, "event"
	end
	local id = string.lower(kind) .. ":" .. ev.id
	if known(session, id) then
		return false, "granted"
	end
	return credit(session, { id = id, kind = kind, points = points, word = ev.word }, R)
end

-- a fixed reward (a goal's, FIRST NIGHT, a rank-up, a set, a NIGHTS OUT milestone): never multiplied
function ProfileRules.fixed(session, ev, R)
	return outside(session, KIND.Fixed, ev, R)
end

-- a play earning of another system (a team's, a job's): multiplied like the rules' own
function ProfileRules.play(session, ev, R)
	return outside(session, KIND.Play, ev, R)
end

-- an earned Catalogue title given by another system: the title is owned from then on. Refused ("item") for an id that
-- is not an earned title of the catalogue, ("owned") for one held already.
function ProfileRules.title(session, id: string, R)
	local item = R.items[id]
	if item == nil or item.earn == nil then
		return false, "item"
	end
	if ProfileRules.view(session, R).owned[id] ~= nil then
		return false, "owned"
	end
	return ProfileRules.record(session, KIND.Title, { item = id })
end

-- a section's saved table as the session sees it: a copy, nil when none is saved
function ProfileRules.section(session, name: string, R)
	local data = ProfileRules.view(session, R).sections[name]
	return if data ~= nil then ProfileSections.copy(data) else nil
end

-- save a section: a JSON-safe table under a name, replacing the section whole when it differs from what is saved
-- ("event" for a bad name or value, "same" when nothing would change)
function ProfileRules.setSection(session, name: string, data, R)
	if type(name) ~= "string" or name == "" or type(data) ~= "table" or not ProfileSections.safe(data) then
		return false, "event"
	end
	local current = ProfileRules.view(session, R).sections[name]
	if current ~= nil and ProfileSections.equal(current, data) then
		return false, "same"
	end
	return ProfileRules.record(session, KIND.Section, { sections = { [name] = ProfileSections.copy(data) } })
end

-- ---------------------------------------------------------------- the shop

-- an item that can be bought: known and priced
local function priced(id, R)
	local item = R.items[id]
	if not item then
		return nil, "item"
	end
	if not item.price then
		return nil, if item.sale ~= nil then "sale" else "earned"
	end
	return item
end

-- BUY (decision 26): a priced item not owned, with the balance to cover it
function ProfileRules.buy(session, id: string, now: number, R)
	local item, why = priced(id, R)
	if not item then
		return false, why
	end
	local v = ProfileRules.view(session, R)
	if v.owned[id] then
		return false, "owned"
	end
	if v.balance < item.price then
		return false, "balance"
	end
	local blind = not session.ledger.loaded -- bought while the load had failed: merge keeps it (b25-15)
	return add(session, { id = newId(session, "buy"), kind = KIND.Buy, item = id, price = item.price, blind = blind })
end

-- GIFT (decision 28): the sender pays; the item lands in the recipient's ledger with the sender's name (the ribbon);
-- never to oneself, never an item the recipient owns. With `hold` (the server has a store) and a sender whose load
-- succeeded, the recipient's entry is held in the sender's memory until the payment's save settles (saved): delivered
-- when the payment lands, cancelled when the stored balance refuses it (review F3-03, the user's answer: a refused
-- gift is cancelled, no payment and no item). Otherwise (no store, or a failed load, whose payment merge never
-- refuses) it lands at once. Returns (true, the sender's entry, the recipient's entry, whether it is held).
function ProfileRules.gift(sender, recipient, id: string, fromName: string, now: number, R, hold: boolean?)
	if sender == recipient then
		return false, "self"
	end
	local item, why = priced(id, R)
	if not item then
		return false, why
	end
	if ProfileRules.view(recipient, R).owned[id] then
		return false, "owned"
	end
	if ProfileRules.view(sender, R).balance < item.price then
		return false, "balance"
	end
	local blind = not sender.ledger.loaded -- paid while the sender's load had failed: merge keeps it (b25-15)
	local _, paid =
		add(sender, { id = newId(sender, "gave"), kind = KIND.Gift, price = item.price, gave = id, blind = blind })
	local got = { id = newId(recipient, "gift"), kind = KIND.Gifted, item = id, from = fromName }
	if hold == true and not blind then
		sender.memory.gifts[paid.id] = { recipient = recipient, entry = got, price = item.price }
		return true, paid, got, true
	end
	add(recipient, got)
	return true, paid, got, false
end

-- a held gift whose payment landed (saved's deliver): its entry into the recipient's ledger
function ProfileRules.deliver(recipient, entry)
	return add(recipient, entry)
end

-- A held gift whose payment landed after its recipient left (the user: the gift is cancelled): the payment comes
-- back to the giver as a ledger entry of its own, `refund` MOON added to the balance and not to `earned`, counted once
-- by its grant id like any entry. `g` is saved's deliver record.
function ProfileRules.refund(sender, g)
	return add(sender, { id = newId(sender, "refund"), kind = KIND.Refund, refund = g.price })
end

-- EQUIP (decision 26): a usable item (usable: owned, or sold in the shop for a STAFF player, `staff`) in its own
-- slot, one per slot (titles too); `id` nil takes the slot's item off. The played slots (Catalogue.Played) are never
-- equipped.
function ProfileRules.equip(session, slot: string, id: string?, now: number, R, staff: boolean?)
	if not R.slots[slot] or R.played[slot] then
		return false, "slot"
	end
	if id == nil then
		session.ledger.equips[slot] = false
		return true
	end
	local item = R.items[id]
	if not item or item.slot ~= slot then
		return false, "item"
	end
	if not ProfileRules.usable(ProfileRules.view(session, R), id, staff, R) then
		return false, "owned"
	end
	session.ledger.equips[slot] = id
	return true
end

return ProfileRules
