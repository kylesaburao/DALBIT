--!strict
-- The food server's hooks into the 6b3 modules (part of the food loop, Food.server; docs/detail-notes/6b/interfaces.md
-- "6b3" C6 and C7): pure Luau, no Roblox API. Food.server hands in the game's functions and wires what these return.
--
--   FoodWire.sayOnce(warn) -> Say          say(reason, message): warns the first time a reason comes, then stays quiet
--       for that reason (the loop's errors use their message as the reason)
--   FoodWire.poster(bus, say) -> Post   post(kind, key, spot?) -> id?: FoodBus.postJob read at each call (Life sets it
--       after the food server starts), its id passed on unchanged (a JobId); while unset, nil and a warning once
--   FoodWire.drinkHooks(d: DrinkDeps) -> Hooks   EatDrinks.Hooks for Eat.drinkHooks:
--     postJob(kind, key, spot?) -> id?   FoodWire.poster's
--     noteSpill(char)          the spill on the player's meal (FoodMeals.noteSpill) for a player's character; an NPC's
--         model (no player) is skipped
--     douse(key) -> boolean       d.douse (the grill's: FoodGrillHand.douse)
--     stewWater(key) -> boolean   d.stewWater
--     [PourRules.HOOK.poured](char, target)   d.poured (FoodHooks.poured), when given
--   FoodWire.stewWater(d: StewDeps) -> (key) -> boolean   a splash into the table's stew pot: the first Stew entry
--       at key (d.potsAt), its Stew state read (a pot with none is full as of now, as EatFood reads it), Stew.water,
--       and the state written back with the Level its fill shows (levelFor over levels); false with no pot or a
--       scorched one
--   FoodWire.grateSwap(d: GrateDeps) -> GrateSwap   the grate's job (C6 SwapGrate, C4's Grill.needsSwap); it keeps the
--       id of the last job it posted per grill until that job's JobDone:
--     due(key)                 FoodGrill.onSwapGrate's fn (once per dirty grate, Grill.step): posts d.kind at key's
--         Grill spot (d.spotId) through d.post and keeps the id it returns (Life's postJob: one open job per grill, a
--         repost replaces one not yet taken); a later due replaces the kept id. Nobody to take it: no job kept and a
--         warning once
--     done(job) -> boolean     FoodBus.JobDone's: a job of d.kind whose key and id are the open job's gets
--         d.swap(key) (Grill.swapGrate on that grill at server time, re-encoded) and closes it; true when the grate was
--         swapped. Another kind is not the grate's (false, quietly); a SwapGrate this did not post, or a grill that is
--         gone, warns once per reason
-- A job's id is one type end to end (C6): JobId, Service's job.id (a number), as FoodBus.postJob returns it and
-- FoodBus.JobDone's { kind, key, spot, id } carries it back (TableJobs.payload); nothing converts it on the way.
-- Types: Say, JobId, Post, DrinkDeps, Hooks, StewDeps, GrateDeps, GrateSwap.
local PourRules = require("./PourRules")

local FoodWire = {}

-- a character, a Player or a TableItems entry: Instances, typed as any so the offline luau-analyze reports only real
-- problems
type Inst = any

export type Say = (reason: string, message: string) -> ()

-- the reasons FoodWire itself warns with
local REASON = table.freeze({
	postJob = "FoodWire.postJob",
	noteSpill = "FoodWire.noteSpill",
	grateTaker = "FoodWire.grateSwap.taker",
	grateUnknown = "FoodWire.grateSwap.unknown",
	grateGone = "FoodWire.grateSwap.gone",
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

export type JobId = number -- Service's job.id: FoodBus.postJob's return and FoodBus.JobDone's id (C6)
export type Post = (kind: string, key: string, spot: string?) -> JobId?
-- FoodBus: its postJob as FoodBus types it
export type Bus = { postJob: ((kind: string, key: string, spotId: string?, opts: { priority: number? }?) -> JobId?)? }

function FoodWire.poster(bus: Bus, say: Say): Post
	return function(kind: string, key: string, spot: string?): JobId?
		local post = bus.postJob
		if post == nil then
			say(REASON.postJob, "FoodWire: FoodBus.postJob is not set (is Life running?): table jobs are not posted")
			return nil
		end
		return post(kind, key, spot, nil)
	end
end

export type DrinkDeps = {
	bus: Bus,
	playerOf: (char: Inst) -> Inst?, -- Players:GetPlayerFromCharacter
	noteSpill: ((player: Inst) -> number?)?, -- FoodMeals' noteSpill
	douse: (key: string) -> boolean,
	stewWater: (key: string) -> boolean,
	poured: ((char: Inst, target: Inst) -> ())?, -- FoodHooks.poured
	say: Say,
}
export type Hooks = {
	postJob: Post,
	noteSpill: (char: Inst) -> (),
	douse: (key: string) -> boolean,
	stewWater: (key: string) -> boolean,
	poured: ((char: Inst, target: Inst) -> ())?,
}

function FoodWire.drinkHooks(d: DrinkDeps): Hooks
	local postJob = FoodWire.poster(d.bus, d.say)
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
	return {
		postJob = postJob,
		noteSpill = noteSpill,
		douse = d.douse,
		stewWater = d.stewWater,
		[PourRules.HOOK.poured] = d.poured,
	}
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

export type GrateDeps = {
	post: Post, -- FoodWire.poster over FoodBus
	kind: string, -- Service.KIND.SwapGrate
	spotId: string, -- the table's Grill spot id (Spots.KIND.Grill: a table's one spot is named by its kind)
	swap: (key: string) -> boolean, -- FoodGrill.swapGrate
	say: Say,
}
export type GrateSwap = {
	due: (key: string) -> (),
	done: (job: any) -> boolean,
}

function FoodWire.grateSwap(d: GrateDeps): GrateSwap
	local open: { [string]: JobId } = {} -- grill key -> the id of its last posted SwapGrate
	local function due(key: string)
		local id = d.post(d.kind, key, d.spotId)
		if id == nil then
			open[key] = nil
			d.say(REASON.grateTaker, "FoodWire: a SwapGrate at " .. key .. " was not posted: its grate stays dirty")
			return
		end
		open[key] = id
	end
	local function done(job: any): boolean
		if type(job) ~= "table" or job.kind ~= d.kind then
			return false
		end
		local key = job.key
		if type(key) ~= "string" or job.id == nil or open[key] ~= job.id then
			d.say(REASON.grateUnknown, "FoodWire: a SwapGrate finished that was not posted here: no grate swapped")
			return false
		end
		open[key] = nil
		if not d.swap(key) then
			d.say(REASON.grateGone, "FoodWire: a SwapGrate finished at " .. key .. ", which has no grill")
			return false
		end
		return true
	end
	return { due = due, done = done }
end

return table.freeze(FoodWire)
