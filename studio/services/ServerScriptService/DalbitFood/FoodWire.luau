--!strict
-- The food server's hooks into the 6b3 modules (part of the food loop, Food.server; docs/detail-notes/6b/interfaces.md
-- "6b3" C6 and C7): pure Luau, no Roblox API. Food.server hands in the game's functions and wires what these return.
--
--   FoodWire.sayOnce(warn) -> Say          say(reason, message): warns the first time a reason comes, then stays quiet
--       for that reason (the loop's errors use their message as the reason)
--   FoodWire.drinkHooks(d: DrinkDeps) -> Hooks   EatDrinks.Hooks for Eat.drinkHooks:
--     postJob(kind, key, spot?) -> id?   FoodBus.postJob read at each call (Life sets it after the food server
--         starts), its id as a string; while unset, nil and a warning once
--     noteSpill(char)          the spill on the player's meal (FoodMeals.noteSpill) for a player's character; an NPC's
--         model (no player) is skipped
--     stewWater(key) -> boolean   d.stewWater
--   FoodWire.stewWater(d: StewDeps) -> (key) -> boolean   a splash into the table's stew pot: the first Stew entry
--       at key (d.potsAt), its Stew state read (a pot with none is full as of now, as EatFood reads it), Stew.water,
--       and the state written back with the Level its fill shows (levelFor over levels); false with no pot or a
--       scorched one
-- Types: Say, DrinkDeps, Hooks, StewDeps.
local FoodWire = {}

-- a character, a Player or a TableItems entry: Instances, typed as any so the offline luau-analyze reports only real
-- problems
type Inst = any

export type Say = (reason: string, message: string) -> ()

-- the reasons FoodWire itself warns with
local REASON = table.freeze({
	postJob = "FoodWire.postJob",
	noteSpill = "FoodWire.noteSpill",
})

function FoodWire.sayOnce(warn: (message: string) -> ()): Say
	local said: { [string]: boolean } = {}
	return function(reason: string, message: string)
		if said[reason] == nil then
			said[reason] = true
			warn(message)
		end
	end
end

export type DrinkDeps = {
	bus: { postJob: ((kind: string, key: string, spotId: string?, opts: any) -> any)? }, -- FoodBus
	playerOf: (char: Inst) -> Inst?, -- Players:GetPlayerFromCharacter
	noteSpill: ((player: Inst) -> number?)?, -- FoodMeals' noteSpill
	stewWater: (key: string) -> boolean,
	say: Say,
}
export type Hooks = {
	postJob: (kind: string, key: string, spot: string?) -> string?,
	noteSpill: (char: Inst) -> (),
	stewWater: (key: string) -> boolean,
}

function FoodWire.drinkHooks(d: DrinkDeps): Hooks
	local function postJob(kind: string, key: string, spot: string?): string?
		local post = d.bus.postJob
		if post == nil then
			d.say(REASON.postJob, "FoodWire: FoodBus.postJob is not set (is Life running?): drink jobs are not posted")
			return nil
		end
		local id = post(kind, key, spot, nil)
		return if id ~= nil then tostring(id) else nil
	end
	local function noteSpill(char: Inst)
		local player = d.playerOf(char)
		if player == nil then
			return -- an NPC's spill: no meal record
		end
		local note = d.noteSpill
		if note == nil then
			d.say(REASON.noteSpill, "FoodWire: FoodMeals has no noteSpill: spills are not on the meals' records")
			return
		end
		note(player)
	end
	return { postJob = postJob, noteSpill = noteSpill, stewWater = d.stewWater }
end

export type StewDeps = {
	potsAt: (key: string) -> { Inst }, -- the Stew entries on the table
	read: (entry: Inst) -> { [string]: any }, -- TableItems.read
	write: (entry: Inst, attrs: { [string]: any }) -> (), -- TableItems.set
	Stew: any, -- ReplicatedStorage.DalbitFood.Stew
	cfg: any, -- Kit.Food.Stew
	levels: { string }, -- Kit.Food.Models.Levels
	levelFor: (levels: { string }, eaten: number) -> string, -- FoodActRules.levelFor
	levelAttr: string, -- Kit.Food.Detail.Attr.Level
	now: () -> number, -- the clock EatFood's pots run on
}

function FoodWire.stewWater(d: StewDeps): (key: string) -> boolean
	return function(key: string): boolean
		local pot = d.potsAt(key)[1]
		if pot == nil then
			return false
		end
		local now, Stew, cfg = d.now(), d.Stew, d.cfg
		local p = Stew.decode(d.read(pot))
		if p == nil then
			p = Stew.new(now, cfg)
		end
		if not Stew.water(p, now, cfg) then
			return false
		end
		local attrs = Stew.encode(p)
		attrs[d.levelAttr] = d.levelFor(d.levels, 1 - Stew.fill(p, now, cfg))
		d.write(pot, attrs)
		return true
	end
end

return table.freeze(FoodWire)
