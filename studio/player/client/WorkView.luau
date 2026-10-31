-- The WORK HUDs' rules (phase 6c2; docs/detail-notes/6c/6c2-plan.md "Slice 2 contract"; 6c-design.md decisions 5, 8-11
-- and 14): what the WORK panel, the ON SHIFT pill, the job card, the station prompts, the PASS card, the mixer and the
-- HOST panel show for a State, decided on plain values. Pure Luau, no game access and no requires, so the offline tests
-- drive it (studio/player/tests/work.luau).
-- T is Kit.Work.Client read by name (a table in the tests, Config's attributes on a client); items is MenuData.items.
-- Every reader takes the server's JSON as it comes and keeps only what has the right shape, so a field the server
-- leaves out reads as absent, never as an error.
--   WorkView.FOLDER, WorkView.CONFIG       -- ReplicatedStorage's folder and its Configuration (Kit.Work.Client's
--                                          -- Folder and Config, which the tests check): every other name is in it
--   WorkView.list(text)                    -- a comma-separated Config list as { string }
--   WorkView.chips(raw)                    -- Config's Chips JSON, decoded: { { id, group, word } }, the well-formed
--   WorkView.state(raw)                    -- a State, decoded: { open, chips = { { id, state } }, shift = { chip,
--                                          -- since }?, job?, host?, line? } or nil when raw is no State
--   WorkView.groups(view, chips, T)        -- the WORK panel: { { group, word, chips = { { id, word, state, look, tap } } } }
--                                          -- in T.Groups' order, a group without chips left out; look "Lit" (the
--                                          -- chip on shift), "Rest" (OPEN) or "Disabled" (FULL); tap "ClockIn" (an
--                                          -- OPEN chip off shift), "Switch" (an OPEN chip on another shift: clock out,
--                                          -- then in) or nil
--   WorkView.chipWord(chips, id)           -- a chip's word, or nil
--   WorkView.line(view)                    -- the passing line on show: job.line, else the State's own line
--   WorkView.lineNew(prev, now)            -- the line to show now: now when it is words and not the last one shown
--   WorkView.pillTop(T)                    -- the ON SHIFT pill's top, px under the topbar at the HUD scale 1: under
--                                          -- the toast's and the banner's band, a RowGap below the taller, up to Unit
--   WorkView.offerWord(offer, T)           -- a station prompt's ActionText: Step_<step>, Verb_<verb>, then T[verb]
--                                          -- (Deliver), then the verb itself
--   WorkView.offerHold(offer, T)           -- its HoldDuration: the offer's hold, else Hold_<step>, else 0 (a tap)
--   WorkView.offerPoint(offer)             -- its point { x, y, z } (a list or x, y, z keys), or nil
--   WorkView.offerKey(offer, T)            -- a signature of what the prompt shows: a change rebuilds it
--   WorkView.diff(shown, offers, T)        -- the prompts to change: { add = { offer }, change = { offer },
--                                          -- remove = { id } } from shown { [id] = key } to the offers (each by its id)
--   WorkView.dishWord(key, items, T)       -- a dish's words: the menu item's name, a kitchen class's Class_ word, else
--                                          -- the key
--   WorkView.tableWord(t, T)               -- a table's words: TableFormat with its number, else its key
--   WorkView.stepAt(card)                  -- the card's current step's index: a number, or a step's name in steps
--   WorkView.card(card, items, T)          -- the job card: { title, dish?, table?, look?, steps = { { word, look } } }
--                                          -- (a step done "Disabled", the current "Lit", the rest "Rest"); table its
--                                          -- number's words, else the card's key
--   WorkView.pass(pass, picked, items, T)  -- the PASS card: { plates = { { id, word, look } }, tickets = { { id, word,
--                                          -- table, called } }, picked } (picked kept only while that plate is there;
--                                          -- a ticket's table its number's words, else its key; called by the pass's
--                                          -- called list of ids or the ticket's own flag)
--   WorkView.pick(picked, kind, id)        -- a tap on the PASS card: kind "Plate" picks (or unpicks) a plate; kind
--                                          -- "Ticket" with a plate picked returns that plate and nil (the match to
--                                          -- send); returns the picked plate after the tap, and the plate to match
--   WorkView.tap(taps, key, max)           -- the mixer's taps after a back-bar tap: a copy with key added, unchanged
--                                          -- at max
--   WorkView.untap(taps)                   -- after a tap on the taps so far: a copy without the last
--   WorkView.recipe(recipes, drink, T)     -- the drink's recipe as words (its taps' Bar_ words, then its method's),
--                                          -- or nil; recipes is Config's Recipes JSON, decoded (by item, or a list of
--                                          -- { item, taps, method })
--   WorkView.host(host, T)                 -- the HOST panel: { open, parties = { { id, party, size, tables = { { key,
--                                          -- word } } } } }; a table is a key or { key, number }
--   WorkView.panelWidth(cellW, cols, T)    -- a panel cols chips cellW wide across, RowGap apart, inside PanelPadding
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkView. Mirror of studio/player/client/WorkView.luau in the project
-- folder.
local WorkView = {}

-- Kit.Work.Client's Folder and Config: the two names a client must know before it can read Config (the tests check
-- them against Kit)
WorkView.FOLDER = "DalbitWork"
WorkView.CONFIG = "Config"

local function str(v): string?
	return if type(v) == "string" and v ~= "" then v else nil
end
local function num(v): number?
	return if type(v) == "number" and v == v then v else nil
end
local function id(v): (string | number)?
	return str(v) or num(v)
end
local function tbl(v): { [any]: any }?
	return if type(v) == "table" then v else nil
end
local function words(T, name: string): string?
	return str(T[name])
end

function WorkView.list(text: any): { string }
	local out = {}
	if type(text) == "string" then
		for _, s in string.split(text, ",") do
			if s ~= "" then
				table.insert(out, s)
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------- Config and State

function WorkView.chips(raw: any)
	local out = {}
	for _, c in tbl(raw) or {} do
		if type(c) == "table" and str(c.id) and str(c.group) and str(c.word) then
			table.insert(out, { id = c.id, group = c.group, word = c.word })
		end
	end
	return out
end

local function point(at: any): { number }?
	local t = tbl(at)
	if not t then
		return nil
	end
	local x, y, z = num(t[1] or t.x), num(t[2] or t.y), num(t[3] or t.z)
	if x and y and z then
		return { x, y, z }
	end
	return nil
end

local function offers(raw: any)
	local out = {}
	for _, o in tbl(raw) or {} do
		if type(o) == "table" and id(o.id) and str(o.verb) and point(o.at) then
			table.insert(out, { id = o.id, verb = o.verb, step = str(o.step), at = point(o.at), hold = num(o.hold) })
		end
	end
	return out
end

local function job(raw: any)
	local j = tbl(raw)
	if not j then
		return nil
	end
	local card = tbl(j.card)
	local pass = tbl(j.pass)
	local mix = tbl(j.mix)
	return {
		offers = offers(j.offers),
		card = if card and str(card.verb) then card else nil,
		pass = pass,
		mix = if mix then { drink = str(mix.drink) } else nil,
		line = str(j.line),
	}
end

function WorkView.state(raw: any)
	local s = tbl(raw)
	if not s then
		return nil
	end
	local chips = {}
	for _, c in tbl(s.chips) or {} do
		if type(c) == "table" and str(c.id) and str(c.state) then
			table.insert(chips, { id = c.id, state = c.state })
		end
	end
	local shift = tbl(s.shift)
	return {
		open = s.open == true,
		chips = chips,
		shift = if shift and str(shift.chip) then { chip = shift.chip, since = num(shift.since) } else nil,
		job = job(s.job),
		host = tbl(s.host),
		line = str(s.line),
	}
end

-- ---------------------------------------------------------------- the WORK panel

function WorkView.chipWord(chips, chipId: string?): string?
	for _, c in chips do
		if c.id == chipId then
			return c.word
		end
	end
	return nil
end

function WorkView.groups(view, chips, T)
	local byId = {}
	for _, c in chips do
		byId[c.id] = c
	end
	local current = view and view.shift and view.shift.chip
	local open = words(T, "Open")
	local out = {}
	for _, group in WorkView.list(T.Groups) do
		local g = { group = group, word = words(T, "Group_" .. group) or group, chips = {} }
		for _, s in (view and view.chips) or {} do
			local c = byId[s.id]
			if c and c.group == group then
				local isOpen = s.state == "Open"
				local look = if s.id == current then "Lit" elseif isOpen then "Rest" else "Disabled"
				local tap = nil
				if isOpen and s.id ~= current then
					tap = if current then "Switch" else "ClockIn"
				end
				table.insert(g.chips, {
					id = s.id,
					word = c.word,
					state = if isOpen then open else words(T, "Full"),
					look = look,
					tap = tap,
				})
			end
		end
		if #g.chips > 0 then
			table.insert(out, g)
		end
	end
	return out
end

-- ---------------------------------------------------------------- lines and the pill

function WorkView.line(view): string?
	if not view then
		return nil
	end
	return (view.job and view.job.line) or view.line
end

function WorkView.lineNew(prev: string?, now: string?): string?
	if now and now ~= prev then
		return now
	end
	return nil
end

function WorkView.pillTop(T): number
	local toast = T.ChipHeight + 2 * T.RingWidth
	local banner = T.MessageTextSize * T.LineHeight + 2 * T.BannerPaddingY + 2 * T.RingWidth
	return math.ceil((T.ScreenMargin + math.max(toast, banner) + T.RowGap) / T.Unit) * T.Unit
end

-- ---------------------------------------------------------------- the station prompts

function WorkView.offerWord(offer, T): string
	if offer.step and words(T, "Step_" .. offer.step) then
		return words(T, "Step_" .. offer.step) :: string
	end
	return words(T, "Verb_" .. offer.verb) or words(T, offer.verb) or string.upper(offer.verb)
end

function WorkView.offerHold(offer, T): number
	return offer.hold or (offer.step and num(T["Hold_" .. offer.step])) or 0
end

function WorkView.offerPoint(offer): { number }?
	return point(offer.at)
end

function WorkView.offerKey(offer, T): string
	local p = point(offer.at) or { 0, 0, 0 }
	return string.format("%s|%s|%s|%s|%s|%s", WorkView.offerWord(offer, T), tostring(WorkView.offerHold(offer, T)),
		tostring(p[1]), tostring(p[2]), tostring(p[3]), offer.verb)
end

function WorkView.diff(shown: { [any]: string }, list, T)
	local add, change, remove = {}, {}, {}
	local seen = {}
	for _, o in list do
		if not seen[o.id] then
			seen[o.id] = true
			local key = WorkView.offerKey(o, T)
			if shown[o.id] == nil then
				table.insert(add, o)
			elseif shown[o.id] ~= key then
				table.insert(change, o)
			end
		end
	end
	for oid in shown do
		if not seen[oid] then
			table.insert(remove, oid)
		end
	end
	table.sort(remove, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return { add = add, change = change, remove = remove }
end

-- ---------------------------------------------------------------- the job card

function WorkView.dishWord(key: any, items, T): string?
	local k = str(key)
	if not k then
		return nil
	end
	for _, item in items or {} do
		if item.key == k then
			return item.name
		end
	end
	return words(T, "Class_" .. k) or string.upper(k)
end

function WorkView.tableWord(t: any, T): string?
	local n = num(t) or (str(t) and tonumber(t))
	if n then
		return string.format(T.TableFormat, tostring(n))
	end
	return str(t)
end

function WorkView.stepAt(card): number?
	local steps = tbl(card.steps)
	if num(card.step) then
		return card.step
	end
	if steps and str(card.step) then
		return table.find(steps, card.step)
	end
	return nil
end

function WorkView.card(card, items, T)
	if not card then
		return nil
	end
	local at = WorkView.stepAt(card)
	local steps = {}
	for i, step in tbl(card.steps) or {} do
		if str(step) then
			local look = if at == nil then "Rest" elseif i < at then "Disabled" elseif i == at then "Lit" else "Rest"
			table.insert(steps, { word = words(T, "Step_" .. step) or string.upper(step), look = look })
		end
	end
	return {
		title = words(T, "Verb_" .. card.verb) or words(T, card.verb) or string.upper(card.verb),
		dish = WorkView.dishWord(card.dish, items, T),
		table = WorkView.tableWord(card.table, T) or str(card.key),
		look = str(card.look) and words(T, "Look_" .. card.look) or nil,
		steps = steps,
	}
end

-- ---------------------------------------------------------------- the PASS card

function WorkView.pass(pass, picked: any, items, T)
	if not pass then
		return nil
	end
	local plates, tickets = {}, {}
	local keep = nil
	local called = {} -- the tickets called: the pass's list of ids, or a ticket's own flag
	for _, cid in tbl(pass.called) or {} do
		called[cid] = true
	end
	for _, p in tbl(pass.plates) or {} do
		if type(p) == "table" and id(p.id) then
			local lit = p.id == picked
			if lit then
				keep = picked
			end
			table.insert(plates, { id = p.id, word = WorkView.dishWord(p.dish, items, T) or "", look = if lit
				then "Lit"
				else "Rest" })
		end
	end
	for _, t in tbl(pass.tickets) or {} do
		if type(t) == "table" and id(t.id) then
			table.insert(tickets, {
				id = t.id,
				word = WorkView.dishWord(t.dish, items, T),
				table = WorkView.tableWord(t.table, T) or str(t.key),
				called = t.called == true or called[t.id] == true,
			})
		end
	end
	return { plates = plates, tickets = tickets, picked = keep }
end

function WorkView.pick(picked: any, kind: string, tapped: any): (any, any)
	if kind == "Plate" then
		return if picked == tapped then nil else tapped, nil
	end
	if kind == "Ticket" and picked ~= nil then
		return nil, picked
	end
	return picked, nil
end

-- ---------------------------------------------------------------- the mixer

function WorkView.tap(taps: { string }, key: string, max: number): { string }
	local out = table.clone(taps)
	if #out < max then
		table.insert(out, key)
	end
	return out
end

function WorkView.untap(taps: { string }): { string }
	local out = table.clone(taps)
	table.remove(out)
	return out
end

function WorkView.recipe(recipes: any, drink: string?, T): { string }?
	local all = tbl(recipes)
	if not (all and drink) then
		return nil
	end
	local r = all[drink]
	if r == nil then
		for _, e in all do
			if type(e) == "table" and e.item == drink then
				r = e
				break
			end
		end
	end
	if type(r) ~= "table" or type(r.taps) ~= "table" or not str(r.method) then
		return nil
	end
	local out = {}
	for _, tap in r.taps do
		table.insert(out, words(T, "Bar_" .. tostring(tap)) or string.upper(tostring(tap)))
	end
	table.insert(out, words(T, "Bar_" .. r.method) or string.upper(r.method))
	return out
end

-- ---------------------------------------------------------------- the HOST panel

function WorkView.host(host, T)
	if not host then
		return nil
	end
	local parties = {}
	for _, p in tbl(host.pending) or {} do
		if type(p) == "table" and id(p.id) then
			local tables = {}
			for _, t in tbl(p.tables) or {} do
				local key = if type(t) == "table" then id(t.key) else id(t)
				if key then
					local n = if type(t) == "table" then t.number else nil
					table.insert(tables, { key = key, word = WorkView.tableWord(n, T) or tostring(key) })
				end
			end
			table.insert(parties, {
				id = p.id,
				party = str(p.party) or "",
				size = if num(p.size) then string.format(T.SizeFormat, p.size) else nil,
				tables = tables,
			})
		end
	end
	return { open = host.open == true, parties = parties }
end

-- ---------------------------------------------------------------- layout

function WorkView.panelWidth(cellW: number, cols: number, T): number
	return cols * cellW + (cols - 1) * T.RowGap + 2 * T.PanelPadding
end

return WorkView
