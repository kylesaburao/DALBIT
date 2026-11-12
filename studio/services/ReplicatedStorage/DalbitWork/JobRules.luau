--!strict
-- The roles' jobs as rules (6c-design.md decisions 8-11): a ticket's cook method and its steps, a step's check, the
-- pass's plates and rail, and a drink's mix and how it looks. Pure Luau on plain values, no game access; its only
-- requires are WorkNames, WorkGearRules and WorkGearNames (the offers' tools and targets) and WorkConfig (types only), so the
-- offline tests drive it
-- (studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau).
-- ModuleScript at ReplicatedStorage.DalbitWork.JobRules.
--
-- config is WorkConfig's (Cook, Bar, Verbs); menu maps an item key to its menu class (MenuData's items); food is Kit.Food
-- (its Table.KitchenClass maps a menu class to the kitchen's, its Kitchen.Classes give each kitchen class's cook
-- seconds). A ticket is Kitchen's (items: kitchen class -> count; payload: a player's { basket = { [itemKey] = n } } or
-- nil).
--
--   JobRules.cookMethod(ticket, menu, config, food) -- method (a config.Cook.Methods key), item (the basket's item it
--                                           -- cooks, nil for an NPC party's ticket), or nil when nothing on it is
--                                           -- cooked: the ticket's slowest cooked class decides, and of a basket's
--                                           -- items of that class the first by key
--   JobRules.steps(method, config)          -- its steps in order and its station (a config.Cook.Stations key); a method
--                                           -- the config doesn't have is an error
--   JobRules.newCook(method)                -- a cook's progress { method, i = 1 }
--   JobRules.step(progress, step, config)   -- ok (the expected step), done (that was the last)
--   JobRules.isNext(progress, step, config) -- whether `step` is the cook's current step (advances nothing)
--   JobRules.holdOf(step, config)           -- a step's hold in seconds, or nil for a tap
--   JobRules.dish(ticket, menu)             -- the word a ticket shows as a plate: its basket's first item by key, or
--                                           -- its first kitchen class by name for an NPC party's
--   JobRules.plates(tickets, seed)          -- the pass's plates: the Ready tickets' ids in a shuffled order (the match
--                                           -- is the job: the rail keeps the tickets' own order), stable for a seed. The
--                                           -- seed is the pass's (Jobs holds one), so every PASS worker sees one pass
--   JobRules.match(plateId, ticketId)       -- a plate goes with its own ticket
--   JobRules.mix(item, taps, method, config) -- how the drink comes out: WorkNames.Look's Right, Off (the taps are
--                                           -- wrong) or Cloudy (only the method is); an item with no recipe is Right
--   JobRules.drinkOf(ticket, config)        -- the first item of a player's basket with a recipe, or nil
--   JobRules.named(taps, method, config)    -- free mixing (no drink ordered): the first recipe by key whose taps these
--                                           -- are, and how it came out (Right, or Cloudy for another method); nil when
--                                           -- they make no recipe
-- The station prompts (Jobs builds a player's from these each pass):
--   JobRules.skip(kind, opts)               -- Service.take's skip for a press: passes over every job but an open one
--                                           -- of kind, a waiting one (a tray still riding), one of another ticket
--                                           -- (opts.ticket) and one opts.can(job) refuses (a table with no place)
--   JobRules.offers(s, config)              -- the prompts to show: s = { verbs (the chip's, a set of WorkNames.Verb),
--                                           -- job (the one held, or nil), cook (its progress), open = { [kind] =
--                                           -- true } (an open job of that kind the player may take), glow (a called
--                                           -- tray at the pickup), at = { rail, lift, pickup, bar, desk, table,
--                                           -- station = fn(key) } }; each { id, verb (a WorkNames.Offer), step?, at,
--                                           -- hold?, glow? }, where a place is nil none is offered. Holding a job: its
--                                           -- next step (a cook step at its station, DELIVER at the table, MIX at the
--                                           -- bar); else COOK at the rail, RUN at the lift, TAKE TRAY at the pickup
--                                           -- while one is open, MIX at the bar and GREET at the desk always (free
--                                           -- mixing; a greeting finds its own arrival). TABLESIDE GRILL (s.grill = { tables
--                                           -- = { { key, at, start } }, held = { key, at, turn, take, acted }? }): with no job
--                                           -- and the Grill verb, GRILL at each table with start; holding a GrillFor job, TURN
--                                           -- and TAKE at its table as held.turn and held.take say, and GRILL DONE once
--                                           -- held.acted; each of these carries key.
--                                           -- The tools (brief 61 item 88; mech-design.md sections 2 and 3): an offer slice 1
--                                           -- converts names its target (a WorkGearRules.targetKey) and its tool
--                                           -- (WorkGearRules.toolFor; nil when any work tool does): COOK on any Slip; a step on
--                                           -- Food:<ticket> with its method's tool; RUN in two presses, TRAY on
--                                           -- PassTray:<ticket> for each of s.runTickets (the open Lift jobs' tickets; its id is
--                                           -- the target key, at the rail) and, holding the Lift job, TRAY on the LiftRack at the
--                                           -- lift; TAKE TRAY by s.carry (CarryOpen: pass a PassTray offer, rack a LiftRack one,
--                                           -- each id its target key; prompt the untargeted one, id Carry); DELIVER on
--                                           -- Table:<s.tableKey> (an id-less Table when the ticket has no table key) when
--                                           -- s.heldFrom (the held ticket's JobRules.carryFrom) is set; a bar lane's DELIVER
--                                           -- (heldFrom nil) keeps its prompt, as its TAKE TRAY does. RUN's and
--                                           -- DELIVER's offers carry ticket. Every other offer has no target and no tool, so it
--                                           -- keeps its prompt; s.runTickets nil gives one untargeted RUN at the lift, s.carry nil
--                                           -- one untargeted TAKE TRAY
--   JobRules.carryFrom(ticket, kitchenZone) -- the target kind a Carry of this ticket is taken at: LiftRack for a tray
--                                           -- that rides the service lift (ticket.lift), PassTray for the kitchen's lane
--                                           -- (ticket.lane == kitchenZone), nil for a bar lane's (its prompt stays)
--   JobRules.handTickets(kind, ticket, kitchenZone) -- the tickets a player's tray hand carries for a job of kind on
--                                           -- ticket (nil: gone from the kitchen), and lift (true for a Lift's): a Lift's
--                                           -- ticket, a Carry's when carryFrom names its pickup (the pass or the rack); a
--                                           -- bar lane's Carry and every other kind carry none
--   JobRules.card(job, ticket, cook, menu, config, number, extra) -- the job card: { verb, dish, steps?, step?, table?,
--                                           -- key?, look?, called?, done? } (extra: { look, called, done }), nil with no job;
--                                           -- a held GRILL FOR GUESTS reads the Grill verb with its table's number, done once
--                                           -- the player has acted (DONE may be pressed)
--   JobRules.passCard(ready, menu, seed, numberOf, picked, called) -- the PASS card from the Ready tickets in the rail's
--                                           -- order: plates { { id, dish } } shuffled (JobRules.plates), tickets
--                                           -- { { id, dish, table?, key?, player } } in order (player: the ticket's table holds a
--                                           -- player), picked, called (a list of ids)
-- The DJ's jobs:
--   JobRules.djPays(change)                 -- whether a zone's track change pays the DJ a job: only WorkNames.DeckChange's
--                                           -- Next (a track the DJ queued with NEXT that played); a SKIP, the staff's pick
--                                           -- and the list's own turn never pay
--   JobRules.dropLanded(phrases, pressAt, padSeconds, tolerance) -- a RISER pressed at song second pressAt, its effect
--                                           -- running padSeconds, lands on a phrase start when one of phrases (the song
--                                           -- seconds of each phrase start) is within tolerance seconds of where it ends
-- Types: Ticket, Menu, Progress, Job, Offer, AtPlaces, GrillTable, GrillHeld, GrillState, CarryOpen, OfferState, Extra,
-- Card, Plate, RailTicket, PassCard.
local WorkConfig = require("./WorkConfig")
local WorkGearNames = require("./WorkGearNames")
local WorkGearRules = require("./WorkGearRules")
local WorkNames = require("./WorkNames")

local Kind, Verb, OfferName, OfferId = WorkNames.Kind, WorkNames.Verb, WorkNames.Offer, WorkNames.OfferId
local Target = WorkGearNames.Target
local targetKey, toolFor = WorkGearRules.targetKey, WorkGearRules.toolFor

local JobRules = {}

export type Ticket = {
	id: number,
	key: any?,
	items: { [string]: number }?,
	payload: any?,
	isPlayer: boolean?,
	lift: boolean?,
	lane: string?,
}
export type Menu = { [string]: string }
export type Progress = { method: string, i: number }
export type Job = { kind: string, ticket: number?, waiting: boolean? }
export type Offer = {
	id: string,
	verb: string,
	at: any,
	step: string?,
	hold: number?,
	glow: boolean?,
	key: string?,
	tool: string?,
	target: string?,
	ticket: number?,
}
export type AtPlaces = {
	rail: any?,
	lift: any?,
	pickup: any?,
	bar: any?,
	desk: any?,
	table: any?,
	station: ((string) -> any)?,
}
export type GrillTable = { key: string, at: any, start: boolean }
export type GrillHeld = { key: string, at: any, turn: boolean, take: boolean, acted: boolean }
export type GrillState = { tables: { GrillTable }, held: GrillHeld? }
-- the open Carries a player may take, by where they are taken: at the pass, off the lift's rack, or by its prompt (no target)
export type CarryOpen = { pass: boolean, rack: boolean, prompt: boolean }
export type OfferState = {
	verbs: { [string]: boolean },
	job: Job?,
	cook: Progress?,
	open: { [string]: boolean }?,
	glow: boolean?,
	at: AtPlaces?,
	grill: GrillState?,
	runTickets: { number }?,
	carry: CarryOpen?,
	tableKey: string?,
	heldFrom: string?,
}
export type Extra = { look: string?, called: boolean?, done: boolean? }
export type Card = {
	verb: string,
	table: number?,
	dish: string?,
	key: string?,
	steps: { string }?,
	step: number?,
	look: string?,
	called: boolean?,
	done: boolean?,
}
export type Plate = { id: number, dish: string? }
export type RailTicket = { id: number, dish: string?, table: number?, key: string?, player: boolean }
export type PassCard = { plates: { Plate }, tickets: { RailTicket }, picked: number?, called: { number } }
type CookConfig = { Cook: WorkConfig.CookSection }
type BarConfig = { Bar: WorkConfig.BarSection }
type Food = { Kitchen: { Classes: { [string]: { cook: number? } } }, Table: { KitchenClass: { [string]: string } } }

local function sortedKeys(t: { [string]: any }): { string }
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	table.sort(keys)
	return keys
end

local function basketOf(ticket: Ticket): { [string]: number }?
	local payload = ticket.payload
	if type(payload) ~= "table" then
		return nil
	end
	local basket = payload.basket
	if type(basket) ~= "table" then
		return nil
	end
	return basket
end

-- a kitchen class's cook seconds, nil for a fast class (no cook step)
local function cookTime(food: Food, class: string): number?
	local c = food.Kitchen.Classes[class]
	if c == nil then
		return nil
	end
	return c.cook
end

function JobRules.cookMethod(ticket: Ticket, menu: Menu, config: CookConfig, food: Food): (string?, string?)
	-- the slowest cooked class on the ticket
	local slowest, best = nil, -1
	for _, class in sortedKeys(ticket.items or {}) do
		local t = cookTime(food, class)
		if t ~= nil and t > best then
			slowest, best = class, t
		end
	end
	if slowest == nil then
		return nil, nil
	end
	local basket = basketOf(ticket)
	if basket ~= nil then
		for _, key in sortedKeys(basket) do
			local class = menu[key]
			if class ~= nil and food.Table.KitchenClass[class] == slowest then
				local method = config.Cook.Items[key]
				if method == nil then
					method = config.Cook.Classes[slowest]
				end
				return method, key
			end
		end
	end
	return config.Cook.Classes[slowest], nil
end

function JobRules.steps(method: string, config: CookConfig): ({ string }, string)
	local m = assert(config.Cook.Methods[method], "JobRules.steps: no cook method")
	return m.steps, m.station
end

function JobRules.newCook(method: string): Progress
	return { method = method, i = 1 }
end

function JobRules.isNext(progress: Progress, step: string, config: CookConfig): boolean
	local steps = JobRules.steps(progress.method, config)
	return steps[progress.i] == step
end

function JobRules.step(progress: Progress, step: string, config: CookConfig): (boolean, boolean)
	local steps = JobRules.steps(progress.method, config)
	if steps[progress.i] ~= step then
		return false, false
	end
	progress.i += 1
	return true, progress.i > #steps
end

function JobRules.holdOf(step: string, config: CookConfig): number?
	return config.Cook.Holds[step]
end

function JobRules.dish(ticket: Ticket, menu: Menu): string?
	local basket = basketOf(ticket)
	if basket ~= nil then
		for _, key in sortedKeys(basket) do
			if menu[key] ~= nil then
				return key
			end
		end
	end
	return sortedKeys(ticket.items or {})[1]
end

-- a small deterministic shuffle (a linear congruential step per swap, the C library's rand constants: any full-period
-- pair would do), so a client and a test agree for a seed
local LCG_MUL, LCG_ADD, LCG_MOD = 1103515245, 12345, 2147483648

function JobRules.plates(tickets: { Ticket }, seed: number): { number }
	local ids = {}
	for _, t in tickets do
		table.insert(ids, t.id)
	end
	local s = seed
	for i = #ids, 2, -1 do
		s = (s * LCG_MUL + LCG_ADD) % LCG_MOD
		local j = s % i + 1
		ids[i], ids[j] = ids[j], ids[i]
	end
	return ids
end

function JobRules.match(plateId: number, ticketId: number): boolean
	return plateId == ticketId
end

local function sameSet(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	local count: { [string]: number } = {}
	for _, x in a do
		count[x] = (count[x] or 0) + 1
	end
	for _, x in b do
		local left = count[x]
		if left == nil or left == 0 then
			return false
		end
		count[x] = left - 1
	end
	return true
end

local function sameList(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i, x in a do
		if b[i] ~= x then
			return false
		end
	end
	return true
end

function JobRules.mix(item: string, taps: { string }, method: string, config: BarConfig): string
	local r = config.Bar.Recipes[item]
	if r == nil then
		return WorkNames.Look.Right
	end
	local right = if r.ordered == true then sameList(r.taps, taps) else sameSet(r.taps, taps)
	if not right then
		return WorkNames.Look.Off
	end
	return if method == r.method then WorkNames.Look.Right else WorkNames.Look.Cloudy
end

function JobRules.drinkOf(ticket: Ticket, config: BarConfig): string?
	local basket = basketOf(ticket)
	if basket == nil then
		return nil
	end
	for _, key in sortedKeys(basket) do
		if config.Bar.Recipes[key] ~= nil then
			return key
		end
	end
	return nil
end

function JobRules.named(taps: { string }, method: string, config: BarConfig): (string?, string?)
	for _, key in sortedKeys(config.Bar.Recipes) do
		local look = JobRules.mix(key, taps, method, config)
		if look ~= WorkNames.Look.Off then
			return key, look
		end
	end
	return nil, nil
end

-- ---------------------------------------------------------------- the station prompts

function JobRules.skip(kind: string, opts: { ticket: number?, can: ((Job) -> boolean)? }?): (Job) -> boolean
	return function(job: Job): boolean
		if job.kind ~= kind or job.waiting == true then
			return true
		end
		if opts == nil then
			return false
		end
		if opts.ticket ~= nil and job.ticket ~= opts.ticket then
			return true
		end
		return opts.can ~= nil and not opts.can(job)
	end
end

local function offerAt(out: { Offer }, id: string, verb: string, where: any?, extra: { [string]: any }?)
	if where == nil then
		return
	end
	local o: Offer = { id = id, verb = verb, at = where }
	if extra ~= nil then
		o.step, o.hold, o.glow, o.key = extra.step, extra.hold, extra.glow, extra.key
		o.tool, o.target, o.ticket = extra.tool, extra.target, extra.ticket
	end
	table.insert(out, o)
end

-- the next prompt of the job in hand: its next cook step, DELIVER at the table, RUN's load at the lift, MIX at the bar
local function heldOffers(out: { Offer }, s: OfferState, job: Job, at: AtPlaces, config: CookConfig)
	if job.kind == Kind.Cook and s.cook ~= nil then
		local steps, station = JobRules.steps(s.cook.method, config)
		local step = steps[s.cook.i]
		if step ~= nil and at.station ~= nil then
			offerAt(
				out,
				string.format(OfferId.Step, tostring(job.ticket), s.cook.i),
				OfferName.Step,
				at.station(station),
				{
					step = step,
					hold = JobRules.holdOf(step, config),
					tool = toolFor(OfferName.Step, step, s.cook.method),
					target = targetKey(Target.Food, tostring(job.ticket)),
				}
			)
		end
	elseif job.kind == Kind.Carry then
		local id = string.format(OfferId.Deliver, tostring(job.ticket))
		if s.heldFrom ~= nil then
			offerAt(out, id, OfferName.Deliver, at.table, {
				tool = toolFor(OfferName.Deliver),
				target = targetKey(Target.Table, s.tableKey),
				ticket = job.ticket,
			})
		else
			offerAt(out, id, OfferName.Deliver, at.table, { ticket = job.ticket })
		end
	elseif job.kind == Kind.Lift then
		offerAt(out, OfferName.Run, OfferName.Run, at.lift, {
			tool = toolFor(OfferName.Run),
			target = targetKey(Target.LiftRack),
			ticket = job.ticket,
		})
	elseif job.kind == Kind.Plate and s.verbs[Verb.Mix] == true then
		offerAt(out, OfferName.Mix, OfferName.Mix, at.bar)
	end
end

-- a held GRILL FOR GUESTS: TURN and TAKE at the table as the binder says, DONE once the player has acted
local function grillHeldOffers(out: { Offer }, held: GrillHeld)
	local at, key = held.at, { key = held.key }
	if held.turn then
		offerAt(out, string.format(OfferId.Turn, held.key), OfferName.Turn, at, key)
	end
	if held.take then
		offerAt(out, string.format(OfferId.Take, held.key), OfferName.Take, at, key)
	end
	if held.acted then
		offerAt(out, string.format(OfferId.GrillDone, held.key), OfferName.GrillDone, at, key)
	end
end

-- GRILL FOR GUESTS at each grill table where one may start (a requested visit waits, or an unrequested one is allowed)
local function grillStartOffers(out: { Offer }, tables: { GrillTable })
	for _, t in tables do
		if t.start then
			offerAt(out, string.format(OfferId.Grill, t.key), OfferName.Grill, t.at, { key = t.key })
		end
	end
end

-- RUN's first press: TRAY on each open Lift job's tray at the pass; with no tickets given, one untargeted RUN at the lift
local function runOffers(out: { Offer }, s: OfferState, at: AtPlaces)
	if s.runTickets == nil then
		local open = s.open or {}
		if open[Kind.Lift] == true then
			offerAt(out, OfferName.Run, OfferName.Run, at.lift)
		end
		return
	end
	for _, ticket in s.runTickets do
		local target = targetKey(Target.PassTray, tostring(ticket))
		offerAt(
			out,
			target,
			OfferName.Run,
			at.rail,
			{ tool = toolFor(OfferName.Run), target = target, ticket = ticket }
		)
	end
end

-- TAKE TRAY: at the pass, off the lift's rack, or its prompt (no target); with no CarryOpen given, one untargeted prompt
local function carryOffers(out: { Offer }, s: OfferState, at: AtPlaces)
	local glow = if s.glow == true then true else nil
	local c = s.carry
	if c == nil then
		local open = s.open or {}
		if open[Kind.Carry] == true then
			offerAt(out, OfferName.Carry, OfferName.Carry, at.pickup, { glow = glow })
		end
		return
	end
	local kinds: { string } = {}
	if c.pass then
		table.insert(kinds, Target.PassTray)
	end
	if c.rack then
		table.insert(kinds, Target.LiftRack)
	end
	for _, kind in kinds do
		local target = targetKey(kind)
		offerAt(
			out,
			target,
			OfferName.Carry,
			at.pickup,
			{ glow = glow, tool = toolFor(OfferName.Carry), target = target }
		)
	end
	if c.prompt then
		offerAt(out, OfferName.Carry, OfferName.Carry, at.pickup, { glow = glow })
	end
end

function JobRules.carryFrom(ticket: Ticket, kitchenZone: string): string?
	if ticket.lift == true then
		return Target.LiftRack
	end
	return if ticket.lane == kitchenZone then Target.PassTray else nil
end

function JobRules.handTickets(kind: string, ticket: Ticket?, kitchenZone: string): ({ number }, boolean)
	if ticket == nil then
		return {}, false
	end
	if kind == Kind.Lift then
		return { ticket.id }, true
	end
	if kind == Kind.Carry and JobRules.carryFrom(ticket, kitchenZone) ~= nil then
		return { ticket.id }, false
	end
	return {}, false
end

function JobRules.offers(s: OfferState, config: CookConfig): { Offer }
	local out: { Offer } = {}
	local at: AtPlaces = s.at or {}
	if s.job ~= nil then
		heldOffers(out, s, s.job, at, config)
		if s.job.kind == Kind.GrillFor and s.grill ~= nil and s.grill.held ~= nil then
			grillHeldOffers(out, s.grill.held)
		end
		return out
	end
	local open = s.open or {}
	if s.verbs[Verb.Cook] == true and open[Kind.Cook] == true then
		offerAt(
			out,
			OfferName.Cook,
			OfferName.Cook,
			at.rail,
			{ tool = toolFor(OfferName.Cook), target = targetKey(Target.Slip) }
		)
	end
	if s.verbs[Verb.Run] == true then
		runOffers(out, s, at)
	end
	if s.verbs[Verb.Carry] == true then
		carryOffers(out, s, at)
	end
	if s.verbs[Verb.Grill] == true and s.grill ~= nil then
		grillStartOffers(out, s.grill.tables)
	end
	if s.verbs[Verb.Mix] == true then
		offerAt(out, OfferName.Mix, OfferName.Mix, at.bar)
	end
	if s.verbs[Verb.Greet] == true then
		offerAt(out, OfferName.Greet, OfferName.Greet, at.desk)
	end
	return out
end

-- the card's verb word by job kind: a Plate job in hand is the bartender's MIX
local CARD_VERB: { [string]: string } = {
	[Kind.Cook] = Verb.Cook,
	[Kind.Carry] = Verb.Carry,
	[Kind.Plate] = Verb.Mix,
	[Kind.GrillFor] = Verb.Grill,
}

function JobRules.card(
	job: Job?,
	ticket: Ticket?,
	cook: Progress?,
	menu: Menu,
	config: CookConfig & BarConfig,
	number: number?,
	extra: Extra?
): Card?
	if job == nil then
		return nil
	end
	local verb = CARD_VERB[job.kind]
	if verb == nil then
		verb = job.kind
	end
	local card: Card = { verb = verb, table = number }
	if ticket ~= nil then
		local drink = if job.kind == Kind.Plate then JobRules.drinkOf(ticket, config) else nil
		card.dish = if drink ~= nil then drink else JobRules.dish(ticket, menu)
		card.key = if type(ticket.key) == "string" then ticket.key else nil
	end
	if job.kind == Kind.Cook and cook ~= nil then
		card.steps = (JobRules.steps(cook.method, config))
		card.step = cook.i
	end
	if extra ~= nil then
		card.look, card.called, card.done = extra.look, extra.called, extra.done
	end
	return card
end

function JobRules.passCard(
	ready: { Ticket },
	menu: Menu,
	seed: number,
	numberOf: (any) -> number?,
	picked: number?,
	called: { number }?
): PassCard
	local byId: { [number]: Ticket } = {}
	for _, t in ready do
		byId[t.id] = t
	end
	local plates, tickets = {}, {}
	for _, id in JobRules.plates(ready, seed) do
		table.insert(plates, { id = id, dish = JobRules.dish(byId[id], menu) })
	end
	for _, t in ready do
		table.insert(tickets, {
			id = t.id,
			dish = JobRules.dish(t, menu),
			table = numberOf(t.key),
			key = if type(t.key) == "string" then t.key else nil,
			player = t.isPlayer == true,
		})
	end
	return { plates = plates, tickets = tickets, picked = picked, called = called or {} }
end

function JobRules.djPays(change: string): boolean
	return change == WorkNames.DeckChange.Next
end

function JobRules.dropLanded(phrases: { number }, pressAt: number, padSeconds: number, tolerance: number): boolean
	local lands = pressAt + padSeconds
	for _, start in phrases do
		if math.abs(start - lands) <= tolerance then
			return true
		end
	end
	return false
end

return JobRules
