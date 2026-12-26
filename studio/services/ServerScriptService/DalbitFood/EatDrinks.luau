--!strict
-- Drinking, pouring, the swig, the water bottle and the toast hookup (part of Eat; phase 6b1, decisions 9, 22, e; brief
-- 31 B0 and B1, brief 22 item 43; contracts C2, C3, C5, C6 in docs/detail-notes/6b/interfaces.md): pure Luau on
-- EatHold's act context, no Roblox API. The rules of a pour are PourRules'.
--
--   EatDrinks.acts(ctx, world, toast) -> DrinkActs, each act -> ok, why?; world is the DrinkWorld (Eat.core's world);
--       toast is a ToastRunner (Toast.luau):
--     sip(char)                 a sip of the held glass (its sips by PourRules.sipsKey: cfg.WaterSips while it holds
--                               water); an alcoholic sip fires world.drink with the glass's drink id
--                               (C5: world.ref(world.refOf(glass), its pour count)) and its servings measured by
--                               PourRules.measure (straight soju counts by volume), a water sip within
--                               cfg.ChaserWindow of an alcoholic one fires world.chaser
--     pour(char, glass, bottle?)  an instant pour (the NPC routine): from the held bottle, or (an NPC with a free hand)
--                               from a bottle on its table; the glass fills to full
--     pourBegin(char, target)   the held bottle starts pouring into target: a glass entry, or a diner whose held glass
--                               it is (the hand's dispatch passes the diner for Hand.TARGET.Held). The fill runs on the
--                               server (world.delay every cfg.Pour.Tick) until pourEnd, the bottle running dry, or
--                               cfg.Pour.SpillAfter past full, which spills: a spill entry (world.laySpill) where the
--                               glass stands (a carried glass's at its holder's feet), the WipeSpill job posted
--                               (world.postJob) at the table laySpill names (none named: no job, the world clears it),
--                               and world.noteSpill(char). Only a positive transfer calls
--                               world.poured(char, target): the glass entry, or the diner holding it
--     pourEnd(char)             the running pour stops where it is
--     mix(char, target)         the held full shot dropped into a glass of beer (a glass entry, or a diner whose held
--                               glass it is) within cfg.Reach: the glass turns somaek (PourRules.dropsIn, mix), the shot
--                               glass is left empty (brief 37 answer 63)
--     swig(char)                a swig from the held bottle: cfg.Pour.SwigShots of its pours, one whole drink (no id)
--     douse(char, key?)         a splash from the held water bottle on the grill's flare-up (world.douse(key))
--     stewWater(char, key?)     a splash into the table's stew (world.stewWater(key))
--     toast(char)               the group toast (Toast runner; brief 37 answers 32, 88, 96): the toaster raises the
--                               tool out, a drink or an empty hand; at its table every seated diner with a drink or a
--                               tool out joins (Interact.toastMembers), NPC diners with a free hand picking their glass
--                               up, and the standing players within cfg.ToastRange with one; standing, every diner
--                               within cfg.ToastRange with one
--     spillAt(at) -> boolean    a dropped drink's spill (brief 37 answers 50, 91, 133): a spill entry where it lands
--                               (world.spillAt), its WipeSpill posted at the table spillAt names (none: no job, the
--                               world clears it); never on the meal's spill record
--     jobDone(info)             FoodBus.JobDone's { kind, key, spot, id }: a WipeSpill done clears its spill entries, a
--                               ReplaceWater done fills its water bottle again; true when the job was the drinks'
--     setHooks(hooks)           sets the optional world functions named in PourRules.HOOK (Eat.drinkHooks)
-- Pouring soju into a glass of beer, or beer into soju, makes it somaek (PourRules.mix, world.setItem); a glass that
-- took any other drink on top of its own is mixed (PourRules.isStraight) until it empties. The steel water bottle (its recipe
-- cfg.Pour.WaterBottle) fills cups with water (cfg.Pour.WaterItem); when its Fill reaches 0 the ReplaceWater job is
-- posted once. A drink stays held off the table: sip, swig and toast need no seat.
-- The optional world functions (PourRules.HOOK and the glue's) are nil-checked: an act that needs a missing one warns
-- (world.warn, at most every cfg.Pour.WarnGap per reason) and does not stand, or goes on without that effect.
-- Types: DrinkWorld, ToastRunner, DrinkActs, DrinkInfo, JobInfo, Hooks.
-- Values: cfg (Kit.Food.Eat) Sips (Interact.sipsFor), PourShots, Reach, ToastRange, ChaserWindow, and Pour
-- (Kit.Food.Pour).
local EatHold = require("./EatHold")
local EatNames = require("./EatNames")
local PourRules = require("./PourRules")

local ACT, HELD, WHY = EatNames.ACT, EatNames.HELD, EatNames.WHY
local PACT, JOB, PWHY, HOOK = PourRules.ACT, PourRules.JOB, PourRules.WHY, PourRules.HOOK

type Diner = EatHold.Diner
type Entry = EatHold.Entry
type Ctx = EatHold.Ctx
type Pour = PourRules.Pour
type PourState = PourRules.PourState
-- Kit.Food.Pour: PourRules.Cfg and the acts' own values
type DrinkPour = PourRules.Cfg & {
	Tick: number,
	SwigShots: number,
	DouseShots: number,
	StewShots: number,
	WaterBottle: string,
	WaterItem: string,
	WarnGap: number,
}
-- Kit.Food.Eat as the drinks read it: EatHold.Cfg with the chaser's window and Kit.Food.Pour
type DrinkCfg = EatHold.Cfg & { ChaserWindow: number, Pour: DrinkPour, WaterSips: string?, ToastRange: number }

-- C5's drink event, before the glue weighs it: the held kind, the drink's item, its servings (one serving weighs the
-- item's Kit.Food.Tipsy.Shots: a sip's share of a full glass, by PourRules.measure, which counts a glass of straight
-- soju by its volume in shots; or a swig's shots), server time, and the id the sips of one fill share
export type DrinkInfo = { kind: string, item: string, servings: number, at: number, drink: string? }
-- FoodBus.JobDone's payload (C6); id is the number postJob returned for the job (Service's job.id, FoodWire.JobId)
export type JobInfo = { kind: string, key: string?, spot: string?, id: number }
-- the functions another owner wires later (PourRules.HOOK)
export type Hooks = {
	postJob: ((kind: string, key: string, spot: string?) -> number?)?,
	noteSpill: ((char: Diner) -> ())?, -- the meal's spill record (FoodMeals' noteSpill, through the character's player)
	-- a pour's end (an instant pour's too): the glass entry, or the diner holding it (FoodHooks.poured)
	poured: ((char: Diner, target: any) -> ())?,
	douse: ((key: string) -> boolean)?, -- Grill.douse on that table's grill: true if a flare went out
	stewWater: ((key: string) -> boolean)?, -- Stew.water on that table's pot: true if it took the splash
	-- a spill entry where the glass stands (a carried glass's at the holder's feet), and the table key it lies at (nil:
	-- at no table, cleared by the world)
	laySpill: ((glass: Entry, char: Diner) -> (Entry?, string?))?,
	clearSpill: ((spill: Entry) -> ())?,
	drink: ((char: Diner, info: DrinkInfo) -> boolean)?, -- fires C5's Drink when alcoholic; true if it did
	chaser: ((char: Diner) -> ())?, -- fires C5's Chaser
}

-- the world functions drinking, pouring and the toast read, beside EatHold's
export type DrinkWorld = {
	now: () -> number,
	isPlayer: (char: Diner) -> boolean,
	seatKey: (char: Diner) -> string?,
	tableOf: (entry: Entry) -> string?,
	fill: (entry: Entry) -> number,
	setFill: (entry: Entry, f: number) -> (),
	item: (entry: Entry) -> string?,
	recipeOf: (entry: Entry) -> string?,
	setSipAt: (char: Diner, t: number, source: Entry) -> (),
	seats: (key: string) -> { any },
	occupant: (seat: any) -> Diner?,
	glassFor: (key: string, char: Diner) -> Entry?,
	bottleFor: (key: string, char: Diner) -> Entry?,
	near: (char: Diner, radius: number) -> { Diner },
	holderOf: (entry: Entry) -> Diner?, -- the character holding a glass (EatHold's)
	-- the drinks' glue (EatDrinkWorld), each optional
	delay: ((seconds: number, fn: () -> ()) -> ())?,
	warn: ((message: string) -> ())?,
	setPouring: ((char: Diner, ref: string?) -> ())?, -- Hand.ATTR.Pouring
	setItem: ((entry: Entry, item: string) -> ())?,
	refOf: ((entry: Entry) -> string?)?, -- Hand.ref(its table key, its id)
	ref: ((a: string, b: string) -> string)?, -- Hand.ref
	keyOf: ((entry: Entry) -> string?)?, -- the table folder it lies in, held or not
	spotOf: ((entry: Entry) -> string?)?, -- the C1 spot it stands on
	-- a spill entry at a world point, and the table key it lies at (nil: at no table, cleared by the world)
	spillAt: ((at: any) -> (Entry?, string?))?,
} & Hooks
-- Toast.luau's runner (Toast.new, Toast.bind)
export type ToastRunner = {
	start: (origin: Diner, members: { Diner }, opts: { key: string? }) -> any,
	busy: (model: Diner) -> boolean,
}
export type DrinkActs = {
	sip: (char: Diner) -> (boolean, string?),
	pour: (char: Diner, glass: Entry, bottle: Entry?) -> (boolean, string?),
	pourBegin: (char: Diner, target: Entry) -> (boolean, string?),
	pourEnd: (char: Diner) -> (boolean, string?),
	mix: (char: Diner, target: Entry) -> (boolean, string?),
	swig: (char: Diner) -> (boolean, string?),
	douse: (char: Diner, key: string?) -> (boolean, string?),
	stewWater: (char: Diner, key: string?) -> (boolean, string?),
	toast: (char: Diner) -> (boolean, string?),
	spillAt: (at: any) -> boolean,
	jobDone: (info: JobInfo) -> boolean,
	setHooks: (hooks: Hooks) -> (),
}

-- a diner the toast considers (Interact.toastMembers)
type ToastDiner = { model: Diner, held: string?, npc: boolean, glass: Entry?, tool: boolean?, caller: boolean? }
-- a pour that is running: its glass and bottle, what each holds, its rules record, the table, and a generation that
-- retires stale ticks
type Running = {
	glass: Entry,
	bottle: Entry,
	lastFill: number,
	lastAt: number,
	item: string?,
	bottleRecipe: string?,
	pour: Pour,
	key: string?,
	poured: boolean,
	gen: number,
}
-- a job the drinks posted: its kind and the entries it acts on (a repost at the same spot returns the same id)
type Job = { kind: string, entries: { Entry } }

local EatDrinks = {}

-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })

function EatDrinks.acts(ctx: Ctx, world: DrinkWorld, toast: ToastRunner): DrinkActs
	local cfg = ctx.cfg :: DrinkCfg
	local Interact, held = ctx.Interact, ctx.held
	local P = cfg.Pour
	assert(P ~= nil, "EatDrinks: cfg.Pour (Kit.Food.Pour) is missing")
	local chaserWindow = cfg.ChaserWindow

	-- weak-keyed, so a gone diner or entry drops out
	local running: { [Diner]: Running } = {}
	local pours: { [Entry]: number } = {} -- each glass's fills so far
	local mixed: { [Entry]: boolean } = {} -- glasses not straight (isStraight)
	local lastShot: { [Diner]: number } = {}
	local waterJob: { [Entry]: number } = {}
	setmetatable(running, WEAK)
	setmetatable(pours, WEAK)
	setmetatable(mixed, WEAK)
	setmetatable(lastShot, WEAK)
	setmetatable(waterJob, WEAK)
	local jobs: { [number]: Job } = {}
	local lastWarn: { [string]: number } = {}
	local gens = 0

	local function say(reason: string, message: string)
		local now = world.now()
		local last = lastWarn[reason]
		if last ~= nil and now - last < P.WarnGap then
			return
		end
		lastWarn[reason] = now
		local w = world.warn
		if w ~= nil then
			w("EatDrinks: " .. message)
		end
	end

	-- what a bottle pours: water from the steel bottle, else its item
	local function itemOfBottle(bottle: Entry, recipe: string?): string?
		if recipe == P.WaterBottle then
			return P.WaterItem
		end
		return world.item(bottle)
	end

	local function keyOf(entry: Entry): string?
		local k = world.keyOf
		if k ~= nil then
			local key = k(entry)
			if key ~= nil then
				return key
			end
		end
		return world.tableOf(entry)
	end

	local function post(kind: string, key: string?, entry: Entry): number?
		local postJob = world.postJob
		if postJob == nil then
			say(HOOK.postJob, "no postJob hook: the " .. kind .. " job is not posted")
			return nil
		end
		if key == nil then
			say(kind, "no table for a " .. kind .. " job")
			return nil
		end
		local spotOf = world.spotOf
		local id = postJob(kind, key, if spotOf ~= nil then spotOf(entry) else nil)
		if id == nil then
			say(kind, "nobody covers " .. key .. " for a " .. kind .. " job")
			return nil
		end
		local job = jobs[id]
		if job == nil or job.kind ~= kind then
			job = { kind = kind, entries = {} }
			jobs[id] = job
		end
		if table.find(job.entries, entry) == nil then
			table.insert(job.entries, entry)
		end
		return id
	end

	-- the steel bottle ran dry: one ReplaceWater job until it is done
	local function checkWater(bottle: Entry, recipe: string?)
		if recipe ~= P.WaterBottle or world.fill(bottle) > 0 or waterJob[bottle] ~= nil then
			return
		end
		local id = post(JOB.ReplaceWater, keyOf(bottle), bottle)
		if id ~= nil then
			waterJob[bottle] = id
		end
	end

	-- C5: an alcoholic sip or swig goes to the tracker; a water sip soon after one is a chaser
	local function drank(char: Diner, kind: string, item: string?, servings: number, drinkId: string?)
		local now = world.now()
		if item == P.WaterItem then
			if PourRules.isChaser(lastShot[char], now, chaserWindow) then
				lastShot[char] = nil
				local chaser = world.chaser
				if chaser ~= nil then
					chaser(char)
				else
					say(HOOK.chaser, "no chaser hook: the chaser relief is not played")
				end
			end
			return
		end
		if item == nil or servings <= 0 then
			return
		end
		local fire = world.drink
		if fire == nil then
			say(HOOK.drink, "no drink hook: sips do not reach the tipsy tracker")
			return
		end
		if fire(char, { kind = kind, item = item, servings = servings, at = now, drink = drinkId }) then
			lastShot[char] = now
		end
	end

	local function drinkIdOf(glass: Entry): string?
		local refOf, ref = world.refOf, world.ref
		local at = if refOf ~= nil then refOf(glass) else nil
		if at == nil or ref == nil then
			say(HOOK.drink, "no ref for a glass: its sips count as whole drinks")
			return nil
		end
		return ref(at, tostring(pours[glass] or 0))
	end

	local function sip(char: Diner): (boolean, string?)
		local ok, why = ctx.allowed(char, ACT.sip, nil)
		if not ok then
			return false, why
		end
		local rec = held[char]
		local glass = rec.model
		local before = world.fill(glass)
		local sipsKey = PourRules.sipsKey(rec.recipe, world.item(glass), P.WaterItem, cfg.WaterSips)
		local after = Interact.sip(before, Interact.sipsFor(sipsKey, cfg))
		world.setFill(glass, after)
		ctx.gesture(char, ACT.sip)
		world.setSipAt(char, world.now(), rec.source)
		local item = world.item(glass)
		ctx.emit(char, ACT.sip, item)
		local servings = PourRules.measure(item, rec.recipe, PourRules.servings(before, after), mixed[glass] ~= true, P)
		drank(char, HELD.Glass, item, servings, drinkIdOf(glass))
		return true, nil
	end

	-- the glass's drink after something went in (somaek, or an empty glass taking the bottle's drink), and whether it is
	-- still straight
	local function mixInto(glass: Entry, glassItem: string?, glassFill: number, bottleItem: string?)
		local straight = PourRules.isStraight(mixed[glass] ~= true, glassItem, glassFill, bottleItem)
		if straight then
			mixed[glass] = nil
		else
			mixed[glass] = true
		end
		local item = PourRules.mix(glassItem, glassFill, bottleItem, P)
		if item == nil or item == glassItem then
			return
		end
		local setItem = world.setItem
		if setItem == nil then
			say(PWHY.unwired, "no setItem: the glass keeps showing " .. tostring(glassItem))
			return
		end
		setItem(glass, item)
	end

	-- the pour's end to the poured hook: the diner holding the glass, else the glass entry
	local function notePoured(char: Diner, glass: Entry)
		local hook = world.poured
		if hook ~= nil then
			local holder = world.holderOf(glass)
			hook(char, if holder ~= nil then holder else glass)
		end
	end

	local function pour(char: Diner, glass: Entry, bottle: Entry?): (boolean, string?)
		local rec = held[char]
		local from: Entry? = if rec ~= nil and rec.kind == HELD.Bottle then rec.model else nil
		if from ~= nil then
			local ok, why = ctx.allowed(char, ACT.pour, glass)
			if not ok then
				return false, why
			end
		else
			-- an NPC with a free hand pours from a bottle on its table without picking it up
			if world.isPlayer(char) then
				return false, WHY.noBottle
			end
			local key = world.seatKey(char) or world.tableOf(glass)
			if bottle ~= nil then
				from = bottle
			elseif key ~= nil then
				from = world.bottleFor(key, char)
			end
			local fact = ctx.facts(char, glass)
			fact.held, fact.fill = HELD.Bottle, if from ~= nil then world.fill(from) else 0
			local ok, why = Interact.check(ACT.pour, fact, cfg)
			if not ok then
				return false, why
			end
			if not ctx.limiter.allow(char, ACT.pour, world.now()) then
				return false, WHY.rate
			end
		end
		local f = Interact.pour(world.fill(from), cfg.PourShots)
		if f == nil then
			return false, WHY.emptyBottle
		end
		local recipe = world.recipeOf(from)
		local before = world.fill(glass)
		mixInto(glass, world.item(glass), before, itemOfBottle(from, recipe))
		world.setFill(from, f)
		world.setFill(glass, 1)
		pours[glass] = (pours[glass] or 0) + 1
		ctx.gesture(char, ACT.pour)
		ctx.emit(char, ACT.pour, world.item(glass))
		checkWater(from, recipe)
		if before < 1 then
			notePoured(char, glass)
		end
		return true, nil
	end

	-- ---------------------------------------------------------------- the held pour

	-- the pour's fills as of now, shown on the glass and the bottle; the glass's drink changes once something went in
	local function apply(r: Running, now: number): PourState
		local fill = world.fill(r.glass)
		-- A sip or another pour changes capacity. Restart the curve at the last
		-- applied tick, preserving elapsed transfer and the bottle's remaining volume.
		if fill ~= r.lastFill then
			r.pour.start = r.lastAt
			r.pour.glassFill = fill
			r.pour.bottleFill = world.fill(r.bottle)
		end
		local s = PourRules.at(r.pour, now, P)
		if s.glassFill > fill then
			mixInto(r.glass, world.item(r.glass), fill, r.item)
			r.poured = true
		end
		world.setFill(r.glass, s.glassFill)
		world.setFill(r.bottle, s.bottleFill)
		r.lastFill, r.lastAt = s.glassFill, now
		return s
	end

	local function spill(char: Diner, r: Running)
		local lay = world.laySpill
		local entry, key = nil, nil
		if lay ~= nil then
			-- a carried glass spills at its holder's feet: the holder, else the pourer
			local holder = world.holderOf(r.glass)
			entry, key = lay(r.glass, if holder ~= nil then holder else char)
		end
		if lay == nil then
			say(HOOK.laySpill, "no laySpill hook: a spill shows nothing")
		elseif entry == nil then
			say(HOOK.laySpill, "a spill at " .. tostring(r.key) .. " was not laid")
		end
		if entry ~= nil and key ~= nil then
			post(JOB.WipeSpill, key, entry)
		end
		local note = world.noteSpill
		if note ~= nil then
			note(char)
		else
			say(HOOK.noteSpill, "no noteSpill hook: the spill is not on the meal's record")
		end
	end

	local function finishPour(char: Diner, r: Running, now: number, applied: PourState?): PourState
		running[char] = nil
		local s = applied or apply(r, now)
		local setPouring = world.setPouring
		if setPouring ~= nil then
			setPouring(char, nil)
		end
		if r.poured then
			pours[r.glass] = (pours[r.glass] or 0) + 1
			ctx.emit(char, ACT.pour, world.item(r.glass))
		end
		if s.spilled then
			spill(char, r)
		end
		checkWater(r.bottle, r.bottleRecipe)
		if r.poured then
			notePoured(char, r.glass)
		end
		return s
	end

	local function tick(char: Diner, gen: number)
		local r = running[char]
		if r == nil or r.gen ~= gen then
			return
		end
		local now = world.now()
		local rec = held[char]
		local state = apply(r, now)
		local stop = PourRules.endsAt(r.pour, P)
		if rec == nil or rec.model ~= r.bottle or state.ended or now >= stop then
			finishPour(char, r, now, state)
			return
		end
		local delay = world.delay :: (number, () -> ()) -> ()
		delay(math.min(P.Tick, stop - now), function()
			tick(char, gen)
		end)
	end

	-- a glass entry, or the glass a diner holds
	local function glassOf(target: Entry): Entry?
		local theirs = held[target]
		if theirs ~= nil then
			return if theirs.kind == HELD.Glass then theirs.model else nil
		end
		return target
	end

	local function pourBegin(char: Diner, target: Entry): (boolean, string?)
		local rec = held[char]
		local glass = glassOf(target)
		if glass == nil then
			return false, PWHY.noGlass
		end
		if rec ~= nil and rec.model == glass then
			return false, PWHY.ownGlass
		end
		local ok, why = Interact.check(ACT.pour, ctx.facts(char, glass), cfg)
		if not ok then
			return false, why
		end
		if world.delay == nil then
			say(PWHY.unwired, "no delay in the world: a held pour cannot run")
			return false, PWHY.unwired
		end
		local now = world.now()
		if not ctx.limiter.allow(char, PACT.pourBegin, now) then
			return false, WHY.rate
		end
		local was = running[char]
		if was ~= nil then
			finishPour(char, was, now)
		end
		local bottle = rec.model
		local glassRecipe, bottleRecipe = world.recipeOf(glass), world.recipeOf(bottle)
		gens += 1
		local r: Running = {
			glass = glass,
			bottle = bottle,
			lastFill = world.fill(glass),
			lastAt = now,
			item = itemOfBottle(bottle, bottleRecipe),
			bottleRecipe = bottleRecipe,
			pour = PourRules.start(now, world.fill(glass), world.fill(bottle), glassRecipe, bottleRecipe, P),
			key = keyOf(glass),
			poured = false,
			gen = gens,
		}
		running[char] = r
		local setPouring, refOf = world.setPouring, world.refOf
		if setPouring ~= nil and refOf ~= nil then
			setPouring(char, refOf(glass))
		end
		ctx.gesture(char, ACT.pour)
		tick(char, r.gen)
		return true, nil
	end

	local function pourEnd(char: Diner): (boolean, string?)
		local r = running[char]
		if r == nil then
			return false, PWHY.notPouring
		end
		local now = world.now()
		if not ctx.limiter.allow(char, PACT.pourEnd, now) then
			return false, WHY.rate
		end
		finishPour(char, r, now)
		return true, nil
	end

	-- the held full shot into a glass of beer: somaek, the shot glass left empty
	local function mix(char: Diner, target: Entry): (boolean, string?)
		local rec = held[char]
		local glass = if target ~= nil then glassOf(target) else nil
		if rec == nil or rec.kind ~= HELD.Glass then
			return false, PWHY.noGlass
		elseif glass == nil then
			return false, PWHY.noGlass
		elseif glass == rec.model then
			return false, PWHY.ownGlass
		end
		local shot = rec.model
		local glassItem, glassFill = world.item(glass), world.fill(glass)
		if not PourRules.dropsIn(world.item(shot), world.fill(shot), glassItem, glassFill, P) then
			return false, PWHY.noMix
		end
		local far = ctx.facts(char, glass).distance
		if far == nil or far > cfg.Reach then
			return false, WHY.far
		end
		if not ctx.limiter.allow(char, PACT.pourBegin, world.now()) then
			return false, WHY.rate
		end
		mixInto(glass, glassItem, glassFill, world.item(shot))
		world.setFill(shot, 0)
		pours[glass] = (pours[glass] or 0) + 1
		ctx.emit(char, ACT.pour, world.item(glass))
		return true, nil
	end

	-- ---------------------------------------------------------------- the bottle itself

	-- the held bottle's record, or why there is none (Interact's drop check: alive and holding something)
	local function heldBottle(char: Diner): (any, string?)
		local ok, why = Interact.check(ACT.drop, ctx.facts(char, nil), cfg)
		if not ok then
			return nil, why
		end
		local rec = held[char]
		if rec.kind ~= HELD.Bottle then
			return nil, WHY.noBottle
		end
		if running[char] ~= nil then
			return nil, WHY.busy
		end
		return rec, nil
	end

	local function swig(char: Diner): (boolean, string?)
		local rec, why = heldBottle(char)
		if rec == nil then
			return false, why
		end
		local bottle = rec.model
		local recipe = world.recipeOf(bottle)
		local f = PourRules.draw(world.fill(bottle), P.SwigShots, recipe, P)
		if f == nil then
			return false, WHY.emptyBottle
		end
		local now = world.now()
		if not ctx.limiter.allow(char, PACT.swig, now) then
			return false, WHY.rate
		end
		world.setFill(bottle, f)
		ctx.gesture(char, ACT.sip)
		world.setSipAt(char, now, rec.source)
		local item = itemOfBottle(bottle, recipe)
		ctx.emit(char, ACT.sip, item)
		drank(char, HELD.Bottle, item, P.SwigShots, nil)
		checkWater(bottle, recipe)
		return true, nil
	end

	-- a splash from the held water bottle at the diner's table: on the grill's flare-up or into the stew
	local function splash(
		char: Diner,
		key: string?,
		act: string,
		hook: ((key: string) -> boolean)?,
		hookName: string,
		shots: number,
		failWhy: string
	): (boolean, string?)
		local rec, why = heldBottle(char)
		if rec == nil then
			return false, why
		end
		local bottle = rec.model
		local recipe = world.recipeOf(bottle)
		if recipe ~= P.WaterBottle then
			return false, PWHY.notWater
		end
		local seat = world.seatKey(char)
		local at = if key ~= nil then key else seat
		if at == nil or at ~= seat then
			return false, PWHY.otherTable
		end
		if hook == nil then
			say(hookName, "no " .. hookName .. " hook: the water does nothing there")
			return false, PWHY.unwired
		end
		local f = PourRules.draw(world.fill(bottle), shots, recipe, P)
		if f == nil then
			return false, WHY.emptyBottle
		end
		if not ctx.limiter.allow(char, act, world.now()) then
			return false, WHY.rate
		end
		if not hook(at) then
			return false, failWhy
		end
		world.setFill(bottle, f)
		ctx.gesture(char, ACT.pour)
		ctx.emit(char, ACT.pour, P.WaterItem)
		checkWater(bottle, recipe)
		return true, nil
	end

	local function douse(char: Diner, key: string?): (boolean, string?)
		return splash(char, key, PACT.douse, world.douse, HOOK.douse, P.DouseShots, PWHY.noFlare)
	end

	local function stewWater(char: Diner, key: string?): (boolean, string?)
		return splash(char, key, PACT.stewWater, world.stewWater, HOOK.stewWater, P.StewShots, PWHY.noStew)
	end

	local function spillAt(at: any): boolean
		local lay = world.spillAt
		if lay == nil then
			say(HOOK.laySpill, "no spillAt in the world: a dropped drink's spill shows nothing")
			return false
		end
		local entry, key = lay(at)
		if entry == nil then
			say(HOOK.laySpill, "a dropped drink's spill was not laid")
			return false
		end
		if key ~= nil then
			post(JOB.WipeSpill, key, entry)
		end
		return true
	end

	-- ---------------------------------------------------------------- jobs and hooks

	local function jobDone(info: JobInfo): boolean
		local job = jobs[info.id]
		if job == nil or job.kind ~= info.kind then
			return false
		end
		jobs[info.id] = nil
		for _, entry in job.entries do
			if job.kind == JOB.WipeSpill then
				local clear = world.clearSpill
				if clear ~= nil then
					clear(entry)
				else
					say(HOOK.clearSpill, "no clearSpill hook: a wiped spill stays")
				end
			elseif job.kind == JOB.ReplaceWater then
				waterJob[entry] = nil
				world.setFill(entry, 1)
			end
		end
		return true
	end

	local hookNames: { [string]: string } = HOOK
	local function setHooks(hooks: Hooks)
		for name in hooks do
			if type(name) ~= "string" or hookNames[name] == nil then
				say(tostring(name), "setHooks: no hook " .. tostring(name))
			end
		end
		-- each of PourRules.HOOK's, when given
		world.postJob = if hooks.postJob ~= nil then hooks.postJob else world.postJob
		world.noteSpill = if hooks.noteSpill ~= nil then hooks.noteSpill else world.noteSpill
		world.poured = if hooks.poured ~= nil then hooks.poured else world.poured
		world.douse = if hooks.douse ~= nil then hooks.douse else world.douse
		world.stewWater = if hooks.stewWater ~= nil then hooks.stewWater else world.stewWater
		world.laySpill = if hooks.laySpill ~= nil then hooks.laySpill else world.laySpill
		world.clearSpill = if hooks.clearSpill ~= nil then hooks.clearSpill else world.clearSpill
		world.drink = if hooks.drink ~= nil then hooks.drink else world.drink
		world.chaser = if hooks.chaser ~= nil then hooks.chaser else world.chaser
	end

	-- ---------------------------------------------------------------- the toast

	local function startToast(char: Diner): (boolean, string?)
		if toast.busy(char) then
			return false, WHY.busy
		end
		local ok, why = ctx.allowed(char, ACT.toast, nil)
		if not ok then
			return false, why
		end
		local key = world.seatKey(char)
		local diners: { ToastDiner } = {}
		local seen: { [Diner]: boolean } = {}
		local function add(c: Diner, mayPick: boolean)
			if seen[c] == true then
				return
			end
			seen[c] = true
			local rec = held[c]
			local d: ToastDiner = {
				model = c,
				held = if rec ~= nil then rec.kind else nil,
				npc = not world.isPlayer(c),
				tool = rec ~= nil and rec.tool == true,
				caller = c == char,
			}
			if mayPick and d.npc and d.held == nil and key ~= nil then
				d.glass = world.glassFor(key, c)
			end
			table.insert(diners, d)
		end
		add(char, false)
		if key ~= nil then
			for _, seat in world.seats(key) do
				local c = world.occupant(seat)
				if c ~= nil then
					add(c, true)
				end
			end
		end
		-- seated or not, the diners within ToastRange (answer 96): seated, the standing players near the table join too
		for _, c in world.near(char, cfg.ToastRange) do
			if key == nil or (world.isPlayer(c) and world.seatKey(c) == nil) then
				add(c, false)
			end
		end
		local members, toPick = Interact.toastMembers(diners)
		for _, d in toPick do
			if not EatHold.pick(ctx, d.model, d.glass, true) then
				table.remove(members, table.find(members, d.model) :: number)
			end
		end
		for i = #members, 1, -1 do
			if members[i] ~= char and toast.busy(members[i]) then
				table.remove(members, i)
			end
		end
		toast.start(char, members, { key = key })
		local rec = held[char]
		ctx.emit(char, ACT.toast, if rec ~= nil then rec.item else nil)
		return true, nil
	end

	return {
		sip = sip,
		pour = pour,
		pourBegin = pourBegin,
		pourEnd = pourEnd,
		mix = mix,
		swig = swig,
		douse = douse,
		stewWater = stewWater,
		toast = startToast,
		spillAt = spillAt,
		jobDone = jobDone,
		setHooks = setHooks,
	}
end

return EatDrinks
