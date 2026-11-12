--!strict
-- The shift HUDs' rules (6c-design.md decisions 5, 8 to 12 and 14): what the WORK panel, the ON SHIFT pill, the job card,
-- the station prompts, the PASS card, the mixer, the HOST panel and the DECKS panel show for a State from the shift
-- server, decided on plain values. Pure Luau: no Roblox API, the names and the values passed in, so the offline tests
-- drive it (studio/player/tests/work.luau). Every reader takes the server's JSON as it was decoded (unknown) and keeps
-- only what has the right shape, so a field the server leaves out reads as absent, never as an error.
--   WorkView.new(N, T, chips) -> Rules
--     N      WorkNames (ReplicatedStorage.DalbitWork, which a pure module here can't require): its State and Prefix
--     T      WorkConfig.Client, by name (the words and sizes the rules read)
--     chips  WorkConfig.Chips
--   rules.list(text)                       a comma-separated Client list as { string }
--   rules.state(raw) -> View?              a State decoded: { open, chips = { { id, state, lock? } }, locks = { { key, moon,
--                                          robux, pass } }, shift = { chip, since, rank? }?, job?, host?, deck?, line? };
--                                          nil when raw is no State
--   rules.groups(view, barred?) -> { Group }   the WORK panel: each group in T.Groups' order with its chips { id, word,
--                                          state, look (a HudNames state: Lit the chip on shift, Rest an OPEN chip,
--                                          Unavailable a FULL or a LOCKED chip: T.Locked), tap (a Tap name, or nil) }; a group
--                                          without chips left out. A chip in N.State.Line (the line chip, always) reads
--                                          T.JoinLine at rest and its tap is ClockIn from any shift (the server sends it to
--                                          the line); while the player is barred from the line after a skip (barred: the bar's
--                                          clock, mm:ss) it reads T.BackIn with that clock, Unavailable, with no tap
--   rules.lockRow(view, row, money, words) -> LockModel   a lock's rows (the States board, brief 61 item 157 BC-DJ-21):
--                                          the heading (T.JoinLine over the line chip's lock, else the role's word,
--                                          T[Lock_<key>]); with the balance known and under the price, BALANCE and the balance,
--                                          and the MOON chip unavailable as T.NeedMore with the shortfall; else UNLOCK with its
--                                          price (Spend), whose tap asks first: while money.confirming, the confirm instead
--                                          (T.UnlockQuestion with the role's word, PRICE and the price, CONFIRM with the price,
--                                          CANCEL; CONFIRM takes no tap until money.askedFor reaches words.guard). The pass chip is the pass's name (words.passName) with its Robux price, or
--                                          T.PassUnavailable with no Id; none while money.canBuy is false (Robux purchases
--                                          hidden by policy). words: passName, price(n), robux(n), number(n), confirm, cancel, guard
--   rules.shiftWord(view) -> string?       the ON SHIFT pill's role word: the chip's word, with the rank word before it
--                                          (T.RankFormat) when the State carries one
--   rules.chipWord(id) -> string?          a chip's word
--   rules.line(view) -> string?            the passing line on show: job.line, else the State's own line
--   rules.lineNew(prev, now) -> string?    now when it is words and not the last one shown
--   rules.offerWord(offer) / offerHold(offer) / offerPoint(offer) / offerKey(offer)
--                                          a station prompt's ActionText (Step_<step>, Verb_<verb>, then T[verb] for
--                                          Deliver, else the verb), its HoldDuration (the offer's hold, else Hold_<step>,
--                                          else a tap), its point and a signature of what it shows
--   rules.diff(shown, offers) -> Diff      the prompts to change { add, change, remove } from shown { [id] = key }
--   rules.prompted(offers) -> { OfferRaw }  the offers that keep a ProximityPrompt: those with no target (a targeted one
--                                          is a work tool's press on its pick box, WorkTools')
--   rules.cardShown(view) -> boolean       whether the job and PASS card show: not while the job's live offers are all
--                                          targeted (COOK, PASS and the tray roles), and not on a PASS card with no offer
--                                          (PASS's MATCH and CALL are the tools' too); shown for every other role
--   rules.stepTarget(view, step) -> string?   the target key of the job's Step offer for a LINE step (THE LINE's rim
--                                          finds its dish by it), nil off shift or with none
--   (names: { [menu item key]: its name })
--   rules.dishWord(key, names) / tableWord(t) / stepAt(card) / card(card, names) / pass(pass, picked, names)
--                                          the job card and the PASS card as the HUD draws them
--   rules.pick(picked, kind, id) -> (picked, match)   a tap on the PASS card: a Plate picks or unpicks it; a Ticket with
--                                          a plate picked returns nil and the plate to match
--   rules.tap(taps, key) / untap(taps)     the mixer's taps after a back-bar tap (at most T.MaxTaps) or a tap on those held
--   rules.recipe(recipes, drink) -> { string }?   a drink's recipe as words (its taps, then its method)
--   rules.host(host) -> Host?              the HOST panel: { open, parties = { { id, party, size?, tables } } }
--   rules.deck(raw) -> Deck?               the DECKS panel's view of a State's deck (with line: a refused press's word)
--   rules.panelWidth(cellW, cols) -> number   a panel cols chips cellW wide across, RowGap apart, inside PanelPadding
-- Types: Names, Values, Recipe, ChipRow, View, Group, GroupChip, OfferRaw, Diff, Card, CardStep, PassView, Host, Party, Deck, Rules.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkView. Mirror of studio/player/client/WorkView.luau in the project
-- folder.
local HudNames = require("./HudNames")
local WorkClientNames = require("./WorkClientNames")

local WorkView = {}

local CHIP, PICK, TAP = HudNames.State, WorkClientNames.Pick, WorkClientNames.Tap

export type Values = { [string]: any }
export type Recipe = { taps: { string }, method: string, ordered: boolean? }
export type ChipRow = {
	id: string,
	group: string,
	word: string,
	names: { string },
	jobs: { string },
	uniform: string,
	deck: string?,
	role: string?,
	fade: boolean?,
	seat: boolean?,
	line: boolean?,
}
export type Names = typeof(require("../DalbitWork/WorkNames"))
export type OfferRaw = {
	id: string,
	verb: string,
	step: string?,
	at: { number },
	hold: number?,
	tool: string?, -- the WorkGearNames.Tool the press takes; nil: any tool
	target: string?, -- the WorkGearRules.targetKey a work tool presses it on; nil: it keeps its prompt
}
export type Job = {
	offers: { OfferRaw },
	card: { [any]: any }?,
	pass: { [any]: any }?,
	mix: { drink: string? }?,
	line: string?,
}
export type LockRow = { key: string, moon: number, robux: number, pass: boolean }
export type View = {
	open: boolean,
	chips: { { id: string, state: string, lock: string? } },
	locks: { LockRow },
	shift: { chip: string, since: number?, rank: string? }?,
	job: Job?,
	host: { [any]: any }?,
	deck: { [any]: any }?,
	line: string?,
}
export type GroupChip = { id: string, word: string, state: string, look: string, tap: string? }
-- a lock row's chip: its word, its state (a price or nothing), its look (a HudNames state) and whether a tap acts
export type LockChip = { word: string, state: string, look: HudNames.State, tap: boolean }
-- a lock's rows: its heading; the balance row (while short); the MOON chip and the pass chip (nil when hidden by policy);
-- or, while asked, the confirm: its question, its price, CONFIRM (with the price) and CANCEL
export type LockConfirm = {
	question: string,
	priceLabel: string,
	price: string,
	confirm: string,
	cancel: string,
	ready: boolean, -- CONFIRM takes a tap: the guard since it appeared has passed (a double tap on UNLOCK never spends)
}
export type LockModel = {
	key: string,
	heading: string,
	balance: { label: string, value: string }?,
	unlock: LockChip,
	pass: LockChip?,
	confirm: LockConfirm?,
}
-- what the lock row reads besides the State: the balance (nil until the profile says), whether Robux purchases are
-- allowed, and whether this row's UNLOCK is asking
export type LockMoney = { balance: number?, canBuy: boolean, confirming: boolean, askedFor: number? }
-- the words and formats the lock row takes from Kit (the pass's name, MoonRules' price formats, Kit.MoonPanel's
-- CONFIRM and CANCEL)
export type LockWords = {
	passName: string,
	price: (n: number) -> string,
	robux: (n: number) -> string,
	number: (n: number) -> string,
	confirm: string,
	cancel: string,
	guard: number, -- seconds CONFIRM takes no tap after it appears (Kit.MoonPanel.ConfirmGuardSeconds)
}
export type Group = { group: string, word: string, chips: { GroupChip } }
export type Diff = { add: { OfferRaw }, change: { OfferRaw }, remove: { string } }
export type CardStep = { word: string, look: string }
export type Card = { title: string, dish: string?, table: string?, look: string?, steps: { CardStep } }
export type PlateView = { id: number, word: string, look: string }
export type TicketView = { id: number, player: boolean, word: string?, table: string?, called: boolean }
export type PassView = { plates: { PlateView }, tickets: { TicketView }, picked: number? }
export type Party = {
	id: string | number,
	party: string,
	size: string?,
	tables: { { key: string | number, word: string } },
}
export type Host = { open: boolean, parties: { Party } }
export type Deck = {
	zone: string?,
	track: string?,
	title: string?,
	start: number?,
	length: number?,
	paused: number?,
	list: { string },
	titles: { [string]: string },
	next: string?,
	pads: { [string]: number },
	hypeAt: number?,
	fade: number?,
	line: string?,
}
export type Rules = {
	list: (text: unknown) -> { string },
	state: (raw: unknown) -> View?,
	groups: (view: View?, barred: string?) -> { Group },
	lockRow: (view: View?, row: LockRow, money: LockMoney, words: LockWords) -> LockModel,
	chipWord: (chipId: string?) -> string?,
	shiftWord: (view: View?) -> string?,
	line: (view: View?) -> string?,
	lineNew: (prev: string?, now: string?) -> string?,
	offerWord: (offer: OfferRaw) -> string,
	offerHold: (offer: OfferRaw) -> number,
	offerPoint: (offer: OfferRaw) -> { number },
	offerKey: (offer: OfferRaw) -> string,
	diff: (shown: { [string]: string }, offers: { OfferRaw }) -> Diff,
	prompted: (offers: { OfferRaw }) -> { OfferRaw },
	cardShown: (view: View?) -> boolean,
	stepTarget: (view: View?, step: string) -> string?,
	dishWord: (key: unknown, names: { [string]: string }) -> string?,
	tableWord: (t: unknown) -> string?,
	stepAt: (card: { [any]: any }) -> number?,
	card: (card: { [any]: any }?, names: { [string]: string }) -> Card?,
	pass: (pass: { [any]: any }?, picked: number?, names: { [string]: string }) -> PassView?,
	pick: (picked: number?, kind: string, tapped: number) -> (number?, number?),
	tap: (taps: { string }, key: string) -> { string },
	untap: (taps: { string }) -> { string },
	recipe: (recipes: { [string]: Recipe }, drink: string?) -> { string }?,
	host: (host: { [any]: any }?) -> Host?,
	deck: (raw: { [any]: any }?) -> Deck?,
	panelWidth: (cellW: number, cols: number) -> number,
}

local function str(v: unknown): string?
	if type(v) == "string" and v ~= "" then
		return v
	end
	return nil
end
local function num(v: unknown): number?
	if type(v) == "number" and v == v then
		return v
	end
	return nil
end
local function key(v: unknown): (string | number)?
	local s = str(v)
	if s ~= nil then
		return s
	end
	return num(v)
end
local function tbl(v: unknown): { [any]: any }?
	if type(v) == "table" then
		return v :: { [any]: any }
	end
	return nil
end

-- the rows of a decoded list or map, none when it is neither
local function rows(v: unknown): { [any]: any }
	local t = tbl(v)
	if t == nil then
		return {}
	end
	return t
end

local function point(raw: unknown): { number }?
	local t = tbl(raw)
	if t == nil then
		return nil
	end
	local x, y, z = num(t[1]), num(t[2]), num(t[3])
	if x ~= nil and y ~= nil and z ~= nil then
		return { x, y, z }
	end
	return nil
end

local function offersOf(raw: unknown): { OfferRaw }
	local out: { OfferRaw } = {}
	for _, o in rows(raw) do
		local row = tbl(o)
		local at = if row ~= nil then point(row.at) else nil
		if row ~= nil and str(row.id) ~= nil and str(row.verb) ~= nil and at ~= nil then
			table.insert(out, {
				id = row.id,
				verb = row.verb,
				step = str(row.step),
				at = at,
				hold = num(row.hold),
				tool = str(row.tool),
				target = str(row.target),
			})
		end
	end
	return out
end

local function jobOf(raw: unknown): Job?
	local j = tbl(raw)
	if j == nil then
		return nil
	end
	local card, pass, mix = tbl(j.card), tbl(j.pass), tbl(j.mix)
	return {
		offers = offersOf(j.offers),
		card = if card ~= nil and str(card.verb) ~= nil then card else nil,
		pass = pass,
		mix = if mix ~= nil then { drink = str(mix.drink) } else nil,
		line = str(j.line),
	}
end

local function deckOf(raw: { [any]: any }?): Deck?
	if raw == nil then
		return nil
	end
	local list: { string } = {}
	for _, k in rows(raw.list) do
		if str(k) ~= nil then
			table.insert(list, k)
		end
	end
	local titles: { [string]: string } = {}
	for k, title in rows(raw.titles) do
		if str(k) ~= nil and str(title) ~= nil then
			titles[k] = title
		end
	end
	local pads: { [string]: number } = {}
	for name, ends in rows(raw.pads) do
		if str(name) ~= nil and num(ends) ~= nil then
			pads[name] = ends
		end
	end
	return {
		zone = str(raw.zone),
		track = str(raw.track),
		title = str(raw.title),
		start = num(raw.start),
		length = num(raw.length),
		paused = num(raw.paused),
		list = list,
		titles = titles,
		next = str(raw.next),
		pads = pads,
		hypeAt = num(raw.hypeAt),
		fade = num(raw.fade),
		line = str(raw.line),
	}
end

local function stateOf(raw: unknown): View?
	local s = tbl(raw)
	if s == nil then
		return nil
	end
	local chips: { { id: string, state: string, lock: string? } } = {}
	for _, c in rows(s.chips) do
		if type(c) == "table" and str(c.id) ~= nil and str(c.state) ~= nil then
			table.insert(chips, { id = c.id, state = c.state, lock = str(c.lock) })
		end
	end
	local locks: { LockRow } = {}
	for _, l in rows(s.locks) do
		if type(l) == "table" and str(l.key) ~= nil and num(l.moon) ~= nil and num(l.robux) ~= nil then
			table.insert(locks, { key = l.key, moon = l.moon, robux = l.robux, pass = l.pass == true })
		end
	end
	local shift = tbl(s.shift)
	return {
		open = s.open == true,
		chips = chips,
		locks = locks,
		shift = if shift ~= nil and str(shift.chip) ~= nil
			then { chip = shift.chip, since = num(shift.since), rank = str(shift.rank) }
			else nil,
		job = jobOf(s.job),
		host = tbl(s.host),
		deck = tbl(s.deck),
		line = str(s.line),
	}
end

local function listOf(text: unknown): { string }
	local out: { string } = {}
	if type(text) == "string" then
		for _, s in string.split(text, ",") do
			if s ~= "" then
				table.insert(out, s)
			end
		end
	end
	return out
end

-- a WORK chip's look: Lit on shift, Rest when OPEN, else Unavailable (FULL)
local function chipLook(onShift: boolean, isOpen: boolean): string
	if onShift then
		return CHIP.Lit
	elseif isOpen then
		return CHIP.Rest
	end
	return CHIP.Unavailable
end

function WorkView.new(N: Names, T: Values, chips: { ChipRow }): Rules
	local R = {} :: Rules
	local P = N.Prefix

	local function words(name: string): string?
		return str(T[name])
	end

	R.list = listOf
	R.state = stateOf
	R.deck = function(raw)
		return deckOf(raw)
	end

	function R.chipWord(chipId: string?): string?
		for _, c in chips do
			if c.id == chipId then
				return c.word
			end
		end
		return nil
	end

	function R.groups(view: View?, barred: string?): { Group }
		local byId: { [string]: ChipRow } = {}
		for _, c in chips do
			byId[c.id] = c
		end
		local current = if view ~= nil and view.shift ~= nil then view.shift.chip else nil
		local viewChips: { { id: string, state: string, lock: string? } } = if view ~= nil then view.chips else {}
		local out: { Group } = {}
		for _, group in listOf(T.Groups) do
			local g: Group = { group = group, word = words(P.Group .. group) or group, chips = {} }
			for _, s in viewChips do
				local c = byId[s.id]
				if c ~= nil and c.group == group then
					local locked = s.lock ~= nil
					local isLine = s.state == N.State.Line and not locked
					local isOpen = s.state == N.State.Open and not locked
					local look = chipLook(s.id == current, isOpen or isLine)
					local tap: string? = nil
					local isBarred = isLine and barred ~= nil
					if isBarred then
						look = CHIP.Unavailable
					elseif isLine and s.id ~= current then
						tap = TAP.ClockIn -- joining the line keeps the shift the player is on
					elseif isOpen and s.id ~= current then
						tap = if current ~= nil then TAP.Switch else TAP.ClockIn
					end
					local state = if locked
						then T.Locked
						elseif isBarred then string.format(T.BackIn, barred)
						elseif isLine then T.JoinLine
						elseif isOpen then T.Open
						else T.Full
					local entry: GroupChip = { id = s.id, word = c.word, state = state, look = look, tap = tap }
					table.insert(g.chips, entry)
				end
			end
			if #g.chips > 0 then
				table.insert(out, g)
			end
		end
		return out
	end

	function R.shiftWord(view: View?): string?
		local shift = if view ~= nil then view.shift else nil
		if shift == nil then
			return nil
		end
		local word = R.chipWord(shift.chip) or shift.chip
		if shift.rank ~= nil then
			return string.format(T.RankFormat, shift.rank, word)
		end
		return word
	end

	function R.line(view: View?): string?
		if view == nil then
			return nil
		end
		if view.job ~= nil and view.job.line ~= nil then
			return view.job.line
		end
		return view.line
	end

	function R.lineNew(prev: string?, now: string?): string?
		if now ~= nil and now ~= prev then
			return now
		end
		return nil
	end

	function R.offerWord(offer: OfferRaw): string
		local step = if offer.step ~= nil then words(P.Step .. offer.step) else nil
		if step ~= nil then
			return step
		end
		return words(P.Verb .. offer.verb) or words(offer.verb) or string.upper(offer.verb)
	end

	function R.offerHold(offer: OfferRaw): number
		if offer.hold ~= nil then
			return offer.hold
		end
		local held = if offer.step ~= nil then num(T[P.Hold .. offer.step]) else nil
		return if held ~= nil then held else 0
	end

	function R.offerPoint(offer: OfferRaw): { number }
		return offer.at
	end

	function R.offerKey(offer: OfferRaw): string
		local p = offer.at
		return string.format(
			"%s|%s|%s|%s|%s|%s",
			R.offerWord(offer),
			tostring(R.offerHold(offer)),
			tostring(p[1]),
			tostring(p[2]),
			tostring(p[3]),
			offer.verb
		)
	end

	function R.diff(shown: { [string]: string }, offers: { OfferRaw }): Diff
		local d: Diff = { add = {}, change = {}, remove = {} }
		local seen: { [string]: boolean } = {}
		for _, o in offers do
			if seen[o.id] == nil then
				seen[o.id] = true
				local sig = R.offerKey(o)
				if shown[o.id] == nil then
					table.insert(d.add, o)
				elseif shown[o.id] ~= sig then
					table.insert(d.change, o)
				end
			end
		end
		for id in shown do
			if seen[id] == nil then
				table.insert(d.remove, id)
			end
		end
		table.sort(d.remove)
		return d
	end

	function R.prompted(offers: { OfferRaw }): { OfferRaw }
		local out: { OfferRaw } = {}
		for _, o in offers do
			if o.target == nil then
				table.insert(out, o)
			end
		end
		return out
	end

	function R.cardShown(view: View?): boolean
		local job = if view ~= nil and view.shift ~= nil then view.job else nil
		if job == nil then
			return false
		end
		if #job.offers == 0 then
			return job.pass == nil
		end
		return #R.prompted(job.offers) > 0
	end

	function R.stepTarget(view: View?, step: string): string?
		local job = if view ~= nil and view.shift ~= nil then view.job else nil
		if job == nil then
			return nil
		end
		for _, o in job.offers do
			if o.verb == N.Offer.Step and o.step == step and o.target ~= nil then
				return o.target
			end
		end
		return nil
	end

	function R.dishWord(k: unknown, names: { [string]: string }): string?
		local name = str(k)
		if name == nil then
			return nil
		end
		local dish = names[name]
		if dish ~= nil then
			return dish
		end
		return words(P.Class .. name) or string.upper(name)
	end

	function R.tableWord(t: unknown): string?
		local n = num(t)
		if n == nil and type(t) == "string" then
			n = tonumber(t)
		end
		if n ~= nil then
			return string.format(T.TableFormat, tostring(n))
		end
		return str(t)
	end

	function R.stepAt(card: { [any]: any }): number?
		local at = num(card.step)
		if at ~= nil then
			return at
		end
		local steps = tbl(card.steps)
		if steps ~= nil and str(card.step) ~= nil then
			return table.find(steps, card.step)
		end
		return nil
	end

	function R.card(card: { [any]: any }?, names: { [string]: string }): Card?
		if card == nil then
			return nil
		end
		local at = R.stepAt(card)
		local steps: { CardStep } = {}
		for i, step in rows(card.steps) do
			if str(step) ~= nil then
				local look: string = CHIP.Rest
				if at ~= nil and i < at then
					look = CHIP.Unavailable
				elseif at == i then
					look = CHIP.Lit
				end
				table.insert(steps, { word = words(P.Step .. step) or string.upper(step), look = look })
			end
		end
		local verb: string = card.verb
		local lookWord = if str(card.look) ~= nil then words(P.Look .. card.look) else nil
		return {
			title = words(P.Verb .. verb) or words(verb) or string.upper(verb),
			dish = R.dishWord(card.dish, names),
			table = R.tableWord(card.table) or str(card.key),
			look = lookWord,
			steps = steps,
		}
	end

	function R.pass(pass: { [any]: any }?, picked: number?, names: { [string]: string }): PassView?
		if pass == nil then
			return nil
		end
		local plates: { PlateView } = {}
		local tickets: { TicketView } = {}
		local keep: number? = nil
		local called: { [any]: boolean } = {}
		for _, cid in rows(pass.called) do
			called[cid] = true
		end
		for _, p in rows(pass.plates) do
			if type(p) == "table" and num(p.id) ~= nil then
				local lit = p.id == picked
				if lit then
					keep = picked
				end
				local look: string = if lit then CHIP.Lit else CHIP.Rest
				table.insert(plates, { id = p.id, word = R.dishWord(p.dish, names) or "", look = look })
			end
		end
		for _, t in rows(pass.tickets) do
			if type(t) == "table" and num(t.id) ~= nil then
				table.insert(tickets, {
					id = t.id,
					player = t.player == true,
					word = R.dishWord(t.dish, names),
					table = R.tableWord(t.table) or str(t.key),
					called = t.called == true or called[t.id] == true,
				})
			end
		end
		return { plates = plates, tickets = tickets, picked = keep }
	end

	function R.pick(picked: number?, kind: string, tapped: number): (number?, number?)
		if kind == PICK.Plate then
			if picked == tapped then
				return nil, nil
			end
			return tapped, nil
		end
		if kind == PICK.Ticket and picked ~= nil then
			return nil, picked
		end
		return picked, nil
	end

	function R.tap(taps: { string }, k: string): { string }
		local out = table.clone(taps)
		if #out < T.MaxTaps then
			table.insert(out, k)
		end
		return out
	end

	function R.untap(taps: { string }): { string }
		local out = table.clone(taps)
		table.remove(out)
		return out
	end

	function R.recipe(recipes: { [string]: Recipe }, drink: string?): { string }?
		if drink == nil then
			return nil
		end
		local r = recipes[drink]
		if r == nil then
			return nil
		end
		local out: { string } = {}
		for _, t in r.taps do
			table.insert(out, words(P.Bar .. t) or string.upper(t))
		end
		table.insert(out, words(P.Bar .. r.method) or string.upper(r.method))
		return out
	end

	function R.host(host: { [any]: any }?): Host?
		if host == nil then
			return nil
		end
		local parties: { Party } = {}
		for _, p in rows(host.pending) do
			if type(p) == "table" and key(p.id) ~= nil then
				local tables: { { key: string | number, word: string } } = {}
				for _, t in rows(p.tables) do
					local tk = if type(t) == "table" then key(t.key) else key(t)
					if tk ~= nil then
						local n = if type(t) == "table" then t.number else nil
						table.insert(tables, { key = tk, word = R.tableWord(n) or tostring(tk) })
					end
				end
				local size = num(p.size)
				table.insert(parties, {
					id = p.id,
					party = str(p.party) or "",
					size = if size ~= nil then string.format(T.SizeFormat, size) else nil,
					tables = tables,
				})
			end
		end
		return { open = host.open == true, parties = parties }
	end

	-- the lock's heading: the line chip's words when it is the line chip the lock holds, else the role's word
	local function lockHeading(view: View?, lockKey: string): string
		if view ~= nil then
			for _, c in view.chips do
				if c.lock == lockKey and c.state == N.State.Line then
					return T.JoinLine
				end
			end
		end
		return words(P.Lock .. lockKey) or lockKey
	end

	function R.lockRow(view: View?, row: LockRow, money: LockMoney, w: LockWords): LockModel
		local short = money.balance ~= nil and money.balance < row.moon
		local model: LockModel = {
			key = row.key,
			heading = lockHeading(view, row.key),
			balance = nil,
			unlock = { word = T.Unlock, state = w.price(row.moon), look = CHIP.Rest, tap = true },
			pass = nil,
			confirm = nil,
		}
		if short then
			local need = row.moon - (money.balance :: number)
			model.balance = { label = T.Balance, value = w.price(money.balance :: number) }
			model.unlock =
				{ word = string.format(T.NeedMore, w.number(need)), state = "", look = CHIP.Unavailable, tap = false }
		elseif money.confirming then
			local role = words(P.Lock .. row.key) or row.key
			model.confirm = {
				question = string.format(T.UnlockQuestion, role),
				priceLabel = T.Price,
				price = w.price(row.moon),
				confirm = w.confirm,
				cancel = w.cancel,
				ready = (money.askedFor or 0) >= w.guard,
			}
		end
		if money.canBuy and row.pass then
			model.pass = { word = w.passName, state = w.robux(row.robux), look = CHIP.Rest, tap = true }
		elseif money.canBuy then
			model.pass =
				{ word = w.passName, state = T.PassUnavailable :: string, look = CHIP.Unavailable, tap = false }
		end
		return model
	end

	function R.panelWidth(cellW: number, cols: number): number
		return cols * cellW + (cols - 1) * T.RowGap + 2 * T.PanelPadding
	end

	return R
end

return WorkView
