--!strict
-- REQUEST GRILL's server state (part of the food loop, Food.server; brief 61 item 57,
-- docs/detail-notes/61/phase3-design.md). Pure Luau, no Roblox API: Food.server hands in the game's functions and wires
-- what this returns, as FoodWire.grateSwap is wired. One open request per table; it is the GrillFor job on the house's
-- queue, posted at the table's Grill spot at player priority (FoodBus.postJob) and answered by a server (an NPC's visit,
-- FoodBus.visit; later a player on shift).
--
--   FoodGrillFor.new(d: Deps) -> GrillFor
--     request(player, key)   a press on the chip (MenuServer.hooks.onGrill): while a request is open it cancels (the job is
--         dropped); else with something to grill (d.load: pieces on the grill, MeatPlates on the table) it posts the job;
--         else nothing is posted. The chip's state goes to every player seated there either way. A job nobody covers
--         (the poster returned nil) warns once and the chip stays at Request
--     watch(player, key)     the panel opened at key (MenuServer.hooks.onOpen): the chip's state goes to player, and the
--         table's chip is kept current by step while anyone is seated there
--     done(job)              FoodBus.JobDone's: the open request's own job (its id) closes it and updates the chip; another
--         kind or an unknown id is not this request's (false, quietly)
--     cleared(key)           the sitting ended (FoodGrill.onClear): the request is dropped
--     step(t)                once a Table.Tick: a request with nothing on the grill for IdleSeconds is dropped (unpaid); a
--         watched table whose chip changed tells its diners; a table nobody sits at is forgotten
--     isOpen(key) -> boolean
--     requester(key) -> Player?   who pressed the chip for the open request (nil when none is open)
-- Types: Deps, GrillFor, Rules, Names.
local FoodGrillFor = {}

-- the Players, typed as any so the offline luau-analyze reports only real problems
type Inst = any

export type Say = (reason: string, message: string) -> ()
-- TablesideRules, the part this reads
export type Rules = {
	press: (asked: boolean, onGrill: number, meatPlates: number) -> string,
	chip: (asked: boolean, onGrill: number, meatPlates: number) -> string,
	idleExpired: (since: number, now: number, cfg: any) -> boolean,
}
-- TablesideNames, the part this reads
export type Names = { Press: { Post: string, Cancel: string, Refuse: string } }
export type Deps = {
	rules: Rules,
	names: Names,
	cfg: any, -- TablesideConfig's Config (IdleSeconds is read by the rules)
	kind: string, -- Service.KIND.GrillFor
	spotId: string, -- the table's Grill spot id (Spots.KIND.Grill)
	priority: number, -- Kit.Npc.Priority.Player
	post: (kind: string, key: string, spotId: string?, opts: { priority: number? }?) -> number?, -- FoodBus.postJob, read at each call
	drop: (kind: string, key: string, spotId: string?) -> (), -- FoodBus.dropJob, read at each call
	load: (key: string) -> (number, number), -- FoodGrill.load
	now: () -> number,
	seated: (key: string) -> { Inst }, -- the Players seated at the table
	send: (player: Inst, key: string, chip: string) -> (), -- MenuServer.showGrill
	say: Say,
}
export type GrillFor = {
	request: (player: Inst, key: string) -> (),
	watch: (player: Inst, key: string) -> (),
	done: (job: any) -> boolean,
	cleared: (key: string) -> (),
	step: (t: number) -> (),
	isOpen: (key: string) -> boolean,
	requester: (key: string) -> Inst?,
}

local REASON = table.freeze({ taker = "FoodGrillFor.taker" })

type Open = { id: number, since: number, by: Inst }

function FoodGrillFor.new(d: Deps): GrillFor
	local open: { [string]: Open } = {} -- table key -> its open request
	local watched: { [string]: string } = {} -- table key -> the chip last sent for it

	local function chipOf(key: string): string
		local onGrill, plates = d.load(key)
		return d.rules.chip(open[key] ~= nil, onGrill, plates)
	end
	-- the chip's state to every player seated at key
	local function push(key: string)
		local chip = chipOf(key)
		watched[key] = chip
		for _, player in d.seated(key) do
			d.send(player, key, chip)
		end
	end
	local function close(key: string)
		if open[key] ~= nil then
			open[key] = nil
			d.drop(d.kind, key, d.spotId)
		end
	end

	local grillFor = {} :: GrillFor

	function grillFor.request(player: Inst, key: string)
		local onGrill, plates = d.load(key)
		local press = d.rules.press(open[key] ~= nil, onGrill, plates)
		if press == d.names.Press.Cancel then
			close(key)
		elseif press == d.names.Press.Post then
			local id = d.post(d.kind, key, d.spotId, { priority = d.priority })
			if id ~= nil then
				open[key] = { id = id, since = d.now(), by = player }
			else
				d.say(REASON.taker, "FoodGrillFor: nobody covers " .. key .. ": its REQUEST GRILL is not posted")
			end
		end
		push(key)
	end

	function grillFor.watch(player: Inst, key: string)
		d.send(player, key, chipOf(key))
		watched[key] = chipOf(key)
	end

	function grillFor.done(job: any): boolean
		if type(job) ~= "table" or job.kind ~= d.kind then
			return false
		end
		local key = job.key
		local mine = if type(key) == "string" then open[key] else nil
		if mine == nil or mine.id ~= job.id then
			return false -- a request that was cancelled or replaced meanwhile
		end
		open[key] = nil
		push(key)
		return true
	end

	function grillFor.cleared(key: string)
		close(key)
		watched[key] = nil
	end

	function grillFor.step(t: number)
		for key, rec in table.clone(open) do
			local onGrill = d.load(key)
			if onGrill > 0 then
				rec.since = t
			elseif d.rules.idleExpired(rec.since, t, d.cfg) then
				close(key)
				push(key)
			end
		end
		for key, last in table.clone(watched) do
			if #d.seated(key) == 0 then
				watched[key] = nil
			elseif chipOf(key) ~= last then
				push(key)
			end
		end
	end

	function grillFor.isOpen(key: string): boolean
		return open[key] ~= nil
	end

	function grillFor.requester(key: string): Inst?
		local rec = open[key]
		return if rec ~= nil then rec.by else nil
	end

	return grillFor
end

return table.freeze(FoodGrillFor)
