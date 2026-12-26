--!strict
-- The tables' bonds at runtime (brief 74 items 9 and 10; decision 22: each player's own CHECK pays the bond as it
-- stands). It keeps one BondRules state per live table (one a meal is at: seated, or held after the diner stood up),
-- feeds the rules their events and applies what they answer; the rules are BondRules'. Pure Luau on injected deps, no
-- Roblox API: FoodBondWorld wires the real ones, the offline test its own.
--
--   FoodBond.new(deps) -> FoodBond
--   poured(char, target)    a positive pour to a known diner (FoodHooks.poured: target a glass entry or a diner): Poured by the pourer, into
--       their own glass when the target is theirs, with others seated when more than one diner sits there
--   drank(char)             a sip (Eat.onAct): Drank by that diner at the table they sit at
--   toasted(key)            a toast done at the table (ToastDone's key; nil for a standing toast is ignored): Toasted, and
--       the table's toast count one higher
--   step(st, now)         the pass over the live tables' keys: each gets a Tick and its glasses' Fill signals connected
--       (a signal per glass entry, kept through pickup until removal or transfer to another table); a table
--       without any continuing diner or hold forgets its state and drops its connections
--   bondOf(key) -> number, toastsAt(key) -> number   the table's bond now and its toasts this sitting (0 for no state)
--   moonFor(key) -> number  the MOON a CHECK pays now (BondRules.moonFor)
--   pay(player, origin, key) -> number   the CHECK's payment: moonFor(key) through deps.grant as the id Grant.Bond..origin.id,
--       once per player's meal; 0 (nothing granted, nothing remembered) for no meal id, a bond at or below 0 or a refused grant
--   reset()                 forgets every table and drops every connection (a new Building)
--   FoodBond.fillEvent(before, after) -> "Emptied" | "Refilled" | nil   what a glass's Fill change was: Emptied only on a
--       change to 0 or below from above it, Refilled only on a change to above 0 from 0 or below; any other change is none,
--       so a glass laid empty is never emptied
-- Types: Deps, FoodBond. Values: deps.cfg is Kit.Food.Eat.Etiquette's RefillSeconds with Kit.Profile.Bond's Polite and
-- Breach, deps.cap Kit.Profile.Bond.Cap, deps.word Kit.Profile.ToastWords.Bond; the grant id prefix is EatDepthNames.GRANT.Bond.
-- ModuleScript at ServerScriptService.DalbitFood.FoodBond. Mirror of
-- studio/services/ServerScriptService/DalbitFood/FoodBond.luau.
local FoodState = require("./FoodState")
local BondRules = require("./BondRules")
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")

-- characters, glass entries and players: Instances, typed as any so the offline luau-analyze, which has no Roblox type
-- definitions, reports only real problems
type Inst = any

-- the Roblox side, by function
export type Deps = {
	cfg: BondRules.Cfg,
	cap: number,
	word: string, -- the grant's toast word
	now: () -> number,
	keyOfChar: (char: Inst) -> string?, -- the table key of the seat the character sits on, nil standing
	whoOf: (char: Inst) -> string, -- the diner's key in the rules (unique per diner)
	ownerOf: (target: Inst) -> Inst?, -- the diner whose glass the target is: a diner itself, a glass entry's seated diner
	seated: (key: string) -> number, -- the diners seated at the table, NPCs included
	glasses: (key: string) -> { Inst }, -- the glass entries the table has now
	fillOf: (glass: Inst) -> number,
	belongs: (key: string, glass: Inst) -> boolean, -- still here or carried off-table
	watch: (key: string, glass: Inst, onFill: (fill: number) -> (), onGone: () -> ()) -> () -> (), -- connects; returns the disconnect
	react: (key: string, reaction: string) -> (), -- plays an NPC diners' reaction at the table
	grant: (player: Inst, id: string, points: number, word: string) -> boolean,
	say: (why: string) -> (),
}
export type FoodBond = {
	poured: (char: Inst, target: Inst) -> (),
	drank: (char: Inst) -> (),
	toasted: (key: string?) -> (),
	step: (st: FoodState.State, now: number) -> (),
	bondOf: (key: string) -> number,
	toastsAt: (key: string) -> number,
	moonFor: (key: string) -> number,
	pay: (player: Inst, origin: FoodState.Origin?, key: string) -> number,
	reset: () -> (),
}

-- a glass's watch: the id its emptying goes by in the rules, its last Fill, the disconnect
type Watch = { key: string, id: string, fill: number, stop: () -> () }
type Table = { rules: BondRules.State, watched: { [Inst]: Watch }, toasts: number }

local FoodBondModule = {}

function FoodBondModule.fillEvent(before: number, after: number): "Emptied" | "Refilled" | nil
	if before > 0 and after <= 0 then
		return "Emptied"
	elseif before <= 0 and after > 0 then
		return "Refilled"
	end
	return nil
end

function FoodBondModule.new(deps: Deps): FoodBond
	local tables: { [string]: Table } = {}
	local active: { [Inst]: Watch } = {}
	local glassCount = 0
	local previous: FoodState.Members = {}

	local function retire(glass: Inst, watch: Watch)
		if active[glass] ~= watch then
			return -- delayed callback from an earlier placement
		end
		local rec = tables[watch.key]
		active[glass] = nil
		rec.watched[glass] = nil
		BondRules.forget(rec.rules, watch.id)
		watch.stop()
	end

	local function drop(key: string)
		local rec = tables[key]
		if rec ~= nil then
			for glass, watch in rec.watched do
				retire(glass, watch)
			end
			tables[key] = nil
		end
	end

	-- one event into the table's rules, and what they answer applied
	local function feed(key: string, rec: Table, event: BondRules.Event, now: number)
		local out = BondRules.step(rec.rules, event, now, deps.cfg)
		if out.react ~= nil then
			deps.react(key, out.react)
		end
	end

	local function recordOf(key: string): Table
		local rec = tables[key]
		if rec == nil then
			rec = { rules = BondRules.new(), watched = {}, toasts = 0 }
			tables[key] = rec
		end
		return rec :: Table
	end

	local function onFill(key: string, watch: Watch, fill: number)
		local rec = tables[key]
		local event = FoodBondModule.fillEvent(watch.fill, fill)
		watch.fill = fill
		if rec == nil or event == nil then
			return
		end
		if event == "Emptied" then
			feed(key, rec, { kind = "Emptied", glass = watch.id }, deps.now())
		else
			feed(key, rec, { kind = "Refilled", glass = watch.id }, deps.now())
		end
	end

	local function validateWatch(glass: Inst, watch: Watch): boolean
		if active[glass] ~= watch then
			return false
		end
		if not deps.belongs(watch.key, glass) then
			retire(glass, watch)
			return false
		end
		return true
	end

	local function sync(key: string, rec: Table)
		-- A move can precede its ancestry signal and the destination's next pass.
		for glass, watch in rec.watched do
			validateWatch(glass, watch)
		end
		for _, glass in deps.glasses(key) do
			if rec.watched[glass] == nil then
				local prior = active[glass]
				if prior ~= nil then
					retire(glass, prior)
				end
				glassCount += 1
				local watch: Watch =
					{ key = key, id = tostring(glassCount), fill = deps.fillOf(glass), stop = function() end }
				active[glass] = watch
				rec.watched[glass] = watch
				watch.stop = deps.watch(key, glass, function(fill: number)
					if validateWatch(glass, watch) then
						onFill(key, watch, fill)
					end
				end, function()
					retire(glass, watch)
				end)
			end
		end
	end

	local function poured(char: Inst, target: Inst)
		local key = deps.keyOfChar(char)
		if key == nil then
			return -- a pour away from every table is no one's etiquette
		end
		local owner = deps.ownerOf(target)
		if owner == nil then
			return -- no diner to attribute the pour to
		end
		local intoOwner = owner == char
		feed(
			key,
			recordOf(key),
			{ kind = "Poured", by = deps.whoOf(char), intoOwner = intoOwner, othersSeated = deps.seated(key) > 1 },
			deps.now()
		)
	end

	local function drank(char: Inst)
		local key = deps.keyOfChar(char)
		if key ~= nil then
			feed(key, recordOf(key), { kind = "Drank", who = deps.whoOf(char) }, deps.now())
		end
	end

	local function toasted(key: string?)
		if key ~= nil then
			local rec = recordOf(key)
			rec.toasts += 1
			feed(key, rec, { kind = "Toasted" }, deps.now())
		end
	end

	local function continues(old: { [FoodState.Origin]: boolean }, current: { [FoodState.Origin]: boolean }): boolean
		for origin in old do
			if current[origin] == true then
				return true
			end
		end
		return false
	end

	local function step(st: FoodState.State, now: number)
		local keys, live = FoodState.heldKeys(st)
		for _, key in keys do
			local old = previous[key]
			if old ~= nil and not continues(old, live[key]) then
				drop(key)
			end
			local rec = recordOf(key)
			sync(key, rec)
			feed(key, rec, { kind = "Tick" }, now)
		end
		for key in tables do
			if live[key] == nil then
				drop(key)
			end
		end
		previous = live
	end

	local function bondOf(key: string): number
		local rec = tables[key]
		return if rec ~= nil then rec.rules.bond else 0
	end

	local function moonFor(key: string): number
		return BondRules.moonFor(bondOf(key), deps.cap)
	end

	local function pay(player: Inst, origin: FoodState.Origin?, key: string): number
		local moon = moonFor(key)
		if origin == nil or moon <= 0 or origin.paid then
			return 0
		end
		if not deps.grant(player, EatDepthNames.GRANT.Bond .. origin.id, moon, deps.word) then
			deps.say("the table bond of " .. key .. " was not granted to a player (no loaded profile or no ProfileApi)")
			return 0
		end
		origin.paid = true
		return moon
	end

	return {
		poured = poured,
		drank = drank,
		toasted = toasted,
		step = step,
		bondOf = bondOf,
		toastsAt = function(key: string): number
			local rec = tables[key]
			return if rec ~= nil then rec.toasts else 0
		end,
		moonFor = moonFor,
		pay = pay,
		reset = function()
			table.clear(previous)
			for key in tables do
				drop(key)
			end
		end,
	}
end

return table.freeze(FoodBondModule)
