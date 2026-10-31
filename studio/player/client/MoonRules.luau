-- The MOON panel's rules (phase 6c1; docs/detail-notes/6c-design.md decisions 17, 20, 21, 22, 26, 28 and 29; README
-- section 30): pure Luau on plain values, so MoonHud draws from it and the offline tests (studio/player/tests/moon.luau)
-- drive it. `T` is Kit.Moon (read by name: its words, formats and the spacing system).
--   MoonRules.number(n, sep)               -- a whole number with `sep` between its groups of three digits ("1,240")
--   MoonRules.total(balance, T)            -- the total at the top: TotalFormat with the balance ("MOON 1,240")
--   MoonRules.price(price, T)              -- a price chip's words: PriceFormat with the price ("MOON 300")
--   MoonRules.state(raw)                   -- the one decoding of State's JSON (after JSONDecode): the player's view
--                                          -- (ProfileRules.view's fields the panel reads, each checked, a missing or
--                                          -- wrongly typed one its default) with saving, welcome and held; nil when
--                                          -- raw isn't a table
--   MoonRules.catalogue(raw)               -- the catalogue's JSON (Catalogue's Slots, Title, Played and List): { slots,
--                                          -- title, played, list, byId }; nil when it isn't one
--   MoonRules.statGroups(stats, groups)    -- Kit.Profile.Stats and StatGroups' JSON as ProfileRules.statRows' R
--                                          -- ({ stats, statGroups }); nil when either isn't one
--   MoonRules.stars(raw)                   -- the star roster's JSON (Kit.Celeb.Stars: id -> { name, kind, group?,
--                                          -- role? }): the stars with a name; empty when it isn't one
--   MoonRules.tabs(order, ready, always)   -- the tab chips in order: { name, enabled }; `always` (the EVENTS tab) is
--                                          -- enabled always, the profile tabs once a State has arrived (`ready`)
--   MoonRules.tab(chosen, order, ready, always)
--                                          -- the tab shown: the player's chosen tab while it is enabled, else the
--                                          -- first enabled one
--   MoonRules.shop(cat, view, T)           -- SHOP's rows by slot: { heading = slot } then its priced items
--                                          -- { item, name, price, chip, owned, buy, gift }: BUY while not owned and
--                                          -- affordable, GIFT while affordable (the server refuses a gift its
--                                          -- recipient owns); an earned title (no price) isn't sold
--   MoonRules.owned(cat, view, T)          -- OWNED's rows by slot: { heading = slot } then its owned items
--                                          -- { item, name, slot, worn, equip, from }: `equip` false in a played slot
--                                          -- (MOVE, EMOTE: played, never equipped), `from` the gift's ribbon line
--   MoonRules.album(stars, view, T)        -- ALBUM's sections: the stars without a group, then each group's members
--                                          -- as a set { group, set (SetFormat), cards }; each card { id, name,
--                                          -- detail, count, back, collected, held }, ordered by name
--   MoonRules.stats(rows, T)               -- STATS' lines from ProfileRules.statRows: { heading } at each group, then
--                                          -- { label, value }
--   MoonRules.ring(open, live, welcome, still)
--                                          -- the disc's ring: "Lit" while the panel is open, or an event is on or the
--                                          -- welcome pulse runs with `still` (reduce motion); "Pulse" while either
--                                          -- runs; else "Rest"
--   MoonRules.welcomeUntil(now, T)         -- when the welcome pulse ends: PulseBreaths breaths of PulsePeriod
--   MoonRules.queue(), MoonRules.push(q, words, now, busy, T)
--                                          -- the points toasts, one at a time: each starts when the one before has
--                                          -- faded and the top of the screen is free (`busy`, MoonRules.bannerUntil),
--                                          -- shows ToastSeconds, then fades over ToastFade: { words, start, hide,
--                                          -- gone }
--   MoonRules.bannerUntil(at, T)           -- when the staff banner sent at `at` (SkySync's BannerAt) has faded: at +
--                                          -- BannerHold + BannerFade; 0 without one
--   MoonRules.chipWidth(textW, T)          -- a chip round words textW px wide: ChipPaddingX each side, up to Unit
--   MoonRules.panelWidth(chipW, count, T)  -- the panel's width: PanelWidth, or `count` tab chips chipW wide RowGap
--                                          -- apart inside PanelPadding when that is wider
--   MoonRules.grid(contentW, T)            -- an ALBUM card's width and height: AlbumColumns across contentW RowGap
--                                          -- apart, CardAspect tall, each down to Unit
--   MoonRules.giftTargets(players, self)   -- the gift picker's players ({ id, name }): everyone but `self`, by name
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonRules. Mirror of studio/player/client/MoonRules.luau in the
-- project folder.
local MoonRules = {}

local GROUP = 3 -- digits between a number's separators

-- ---------------------------------------------------------------- numbers

function MoonRules.number(n: number, sep: string): string
	local digits = tostring(math.floor(math.max(0, n)))
	local head = #digits % GROUP
	local parts = {}
	if head > 0 then
		table.insert(parts, string.sub(digits, 1, head))
	end
	for i = head + 1, #digits, GROUP do
		table.insert(parts, string.sub(digits, i, i + GROUP - 1))
	end
	return table.concat(parts, sep)
end

function MoonRules.total(balance: number, T): string
	return string.format(T.TotalFormat, MoonRules.number(balance, T.Thousands))
end

function MoonRules.price(price: number, T): string
	return string.format(T.PriceFormat, MoonRules.number(price, T.Thousands))
end

-- ---------------------------------------------------------------- decoding

-- a finite number at or above 0, else nil
local function count(x: any): number?
	if type(x) == "number" and x == x and x >= 0 and x ~= math.huge then
		return x
	end
	return nil
end
local function isTrue(v: any): boolean?
	return if v == true then true else nil
end
local function isString(v: any): string?
	return if type(v) == "string" then v else nil
end
-- the string keys of `raw` whose values pass `check`, as `check` returns them
local function mapOf(raw: any, check: (any) -> any): { [string]: any }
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
-- the strings of a list, in order
local function strings(raw: any): { string }?
	if type(raw) ~= "table" then
		return nil
	end
	local out = {}
	for _, v in ipairs(raw) do
		if type(v) ~= "string" then
			return nil
		end
		table.insert(out, v)
	end
	return out
end

export type View = {
	balance: number,
	owned: { [string]: boolean },
	gifts: { [string]: string },
	equipped: { [string]: string },
	album: { [string]: number },
	stats: { [string]: number },
	shifts: { [string]: number },
	best: { [string]: number },
	visits: { [string]: boolean },
	met: { [string]: boolean },
	umbra: number?,
	saving: boolean,
	welcome: boolean,
	held: string?,
}

function MoonRules.state(raw: any): View?
	if type(raw) ~= "table" then
		return nil
	end
	return {
		balance = count(raw.balance) or 0,
		owned = mapOf(raw.owned, isTrue),
		gifts = mapOf(raw.gifts, isString),
		equipped = mapOf(raw.equipped, isString),
		album = mapOf(raw.album, count),
		stats = mapOf(raw.stats, count),
		shifts = mapOf(raw.shifts, count),
		best = mapOf(raw.best, count),
		visits = mapOf(raw.visits, isTrue),
		met = mapOf(raw.met, isTrue),
		umbra = count(raw.umbra),
		saving = raw.saving ~= false, -- saving unless State says it is off
		welcome = raw.welcome == true,
		held = isString(raw.held),
	}
end

export type Item = { id: string, name: string, slot: string, price: number? }
export type Catalogue = {
	slots: { string },
	title: string?,
	played: { [string]: boolean },
	list: { Item },
	byId: { [string]: Item },
}

function MoonRules.catalogue(raw: any): Catalogue?
	if type(raw) ~= "table" then
		return nil
	end
	local slots = strings(raw.Slots)
	if not slots or type(raw.List) ~= "table" then
		return nil
	end
	local list, byId = {}, {}
	for _, item in ipairs(raw.List) do
		if type(item) == "table" and type(item.id) == "string" and type(item.name) == "string"
			and type(item.slot) == "string" then
			local it = { id = item.id, name = item.name, slot = item.slot, price = count(item.price) }
			table.insert(list, it)
			byId[it.id] = it
		end
	end
	return { slots = slots, title = isString(raw.Title), played = mapOf(raw.Played, isTrue), list = list, byId = byId }
end

function MoonRules.statGroups(stats: any, groups: any)
	local order = strings(groups)
	if not order or type(stats) ~= "table" then
		return nil
	end
	local out = {}
	for _, group in order do
		out[group] = strings(stats[group])
		if not out[group] then
			return nil
		end
	end
	return { stats = out, statGroups = order }
end

export type Star = { name: string, kind: string?, group: string?, role: string? }

function MoonRules.stars(raw: any): { [string]: Star }
	local out = {}
	if type(raw) == "table" then
		for id, star in raw do
			if type(id) == "string" and type(star) == "table" and type(star.name) == "string" then
				out[id] = { name = star.name, kind = isString(star.kind), group = isString(star.group),
					role = isString(star.role) }
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------- the tabs

function MoonRules.tabs(order: { string }, ready: boolean, always: string): { { name: string, enabled: boolean } }
	local out = {}
	for _, name in order do
		table.insert(out, { name = name, enabled = ready or name == always })
	end
	return out
end

function MoonRules.tab(chosen: string?, order: { string }, ready: boolean, always: string): string?
	local first = nil
	for _, t in MoonRules.tabs(order, ready, always) do
		if t.enabled then
			if t.name == chosen then
				return chosen
			end
			first = first or t.name
		end
	end
	return first
end

-- ---------------------------------------------------------------- SHOP and OWNED

function MoonRules.shop(cat: Catalogue, view: View, T)
	local rows = {}
	for _, slot in cat.slots do
		local headed = false
		for _, item in cat.list do
			if item.slot == slot and item.price then
				if not headed then
					table.insert(rows, { heading = slot })
					headed = true
				end
				local owned = view.owned[item.id] == true
				local affordable = view.balance >= item.price
				table.insert(rows, {
					item = item.id,
					name = item.name,
					price = item.price,
					chip = if owned then T.Owned else MoonRules.price(item.price, T),
					owned = owned,
					buy = affordable and not owned,
					gift = affordable,
				})
			end
		end
	end
	return rows
end

function MoonRules.owned(cat: Catalogue, view: View, T)
	local rows = {}
	for _, slot in cat.slots do
		local headed = false
		for _, item in cat.list do
			if item.slot == slot and view.owned[item.id] then
				if not headed then
					table.insert(rows, { heading = slot })
					headed = true
				end
				local from = view.gifts[item.id]
				table.insert(rows, {
					item = item.id,
					name = item.name,
					slot = slot,
					worn = view.equipped[slot] == item.id,
					equip = not cat.played[slot],
					from = if from then string.format(T.GiftFrom, from) else nil,
				})
			end
		end
	end
	return rows
end

-- ---------------------------------------------------------------- ALBUM

local function card(id: string, star: Star, view: View, T)
	local n = view.album[id] or 0
	return {
		id = id,
		name = star.name,
		detail = string.upper(star.role or star.kind or ""),
		count = n,
		back = string.format(T.CardCount, n),
		collected = n > 0,
		held = view.held == id,
	}
end
local function byName(a, b)
	if a.name ~= b.name then
		return a.name < b.name
	end
	return a.id < b.id
end

function MoonRules.album(stars: { [string]: Star }, view: View, T)
	local solo, groups, names = {}, {}, {}
	for id, star in stars do
		local c = card(id, star, view, T)
		if star.group then
			if not groups[star.group] then
				groups[star.group] = {}
				table.insert(names, star.group)
			end
			table.insert(groups[star.group], c)
		else
			table.insert(solo, c)
		end
	end
	table.sort(solo, byName)
	table.sort(names)
	local sections = {}
	if #solo > 0 then
		table.insert(sections, { cards = solo })
	end
	for _, group in names do
		local cards = groups[group]
		table.sort(cards, byName)
		local have = 0
		for _, c in cards do
			have += if c.collected then 1 else 0
		end
		table.insert(sections, { group = group, set = string.format(T.SetFormat, have, #cards), cards = cards })
	end
	return sections
end

-- ---------------------------------------------------------------- STATS

function MoonRules.stats(rows: { { group: string, name: string, value: number } }, T)
	local yesNo = {}
	for _, name in string.split(T.YesNoStats, ",") do
		yesNo[name] = true
	end
	local lines, group = {}, nil
	for _, r in rows do
		if r.group ~= group then
			group = r.group
			table.insert(lines, { heading = T["Group_" .. r.group] })
		end
		local value = if yesNo[r.name] then (if r.value > 0 then T.Yes else T.No) else MoonRules.number(r.value,
			T.Thousands)
		table.insert(lines, { label = T["Stat_" .. r.name], value = value })
	end
	return lines
end

-- ---------------------------------------------------------------- the disc and the toast

function MoonRules.ring(open: boolean, live: boolean, welcome: boolean, still: boolean): string
	local running = live or welcome
	if open or (running and still) then
		return "Lit"
	elseif running then
		return "Pulse"
	end
	return "Rest"
end

function MoonRules.welcomeUntil(now: number, T): number
	return now + T.PulseBreaths * T.PulsePeriod
end

export type Toast = { words: string, start: number, hide: number, gone: number }
export type Queue = { free: number }

function MoonRules.queue(): Queue
	return { free = -math.huge }
end

function MoonRules.push(q: Queue, words: string, now: number, busy: number, T): Toast
	local start = math.max(now, q.free, busy)
	local hide = start + T.ToastSeconds
	local gone = hide + T.ToastFade
	q.free = gone
	return { words = words, start = start, hide = hide, gone = gone }
end

function MoonRules.bannerUntil(at: any, T): number
	if type(at) ~= "number" then
		return 0
	end
	return at + T.BannerHold + T.BannerFade
end

-- ---------------------------------------------------------------- layout

function MoonRules.chipWidth(textW: number, T): number
	return math.ceil((textW + 2 * T.ChipPaddingX) / T.Unit) * T.Unit
end

function MoonRules.panelWidth(chipW: number, n: number, T): number
	return math.max(T.PanelWidth, n * chipW + (n - 1) * T.RowGap + 2 * T.PanelPadding)
end

function MoonRules.grid(contentW: number, T): (number, number)
	local cols = T.AlbumColumns
	local w = math.floor((contentW - (cols - 1) * T.RowGap) / cols / T.Unit) * T.Unit
	local h = math.floor(w * T.CardAspect / T.Unit) * T.Unit
	return w, h
end

function MoonRules.giftTargets(players: { { id: number, name: string } }, self: number)
	local out = {}
	for _, p in players do
		if p.id ~= self then
			table.insert(out, p)
		end
	end
	table.sort(out, function(a, b)
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.id < b.id
	end)
	return out
end

return MoonRules
