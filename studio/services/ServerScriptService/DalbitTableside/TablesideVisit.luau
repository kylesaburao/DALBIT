--!strict
-- TablesideVisit: a staff player's GRILL FOR GUESTS visit (brief 61 item 57, docs/detail-notes/61/phase3-design.md), the state
-- and decisions behind DalbitWork's TablesideHooks. Pure Luau, no Roblox API: Tableside.server hands in the rules, the grill's
-- seam (FoodBus.grillSeam) and the profile call, so the offline test drives it. U is the player type, P the grill's piece.
-- ModuleScript at ServerScriptService.DalbitTableside.TablesideVisit.
--
--   TablesideVisit.new<P, U>(d: Deps<P, U>) -> Visit<U>   the handlers TablesideHooks.bind takes, plus pressDone
--     offerable(user, key)   a diner sits at key and a piece is on the grill
--     start(user, key)       the table's GrillFor job is open (posted at player priority when none is), and the visit begins:
--                            nothing taken, no marks, the idle clock at now; it remembers whether a diner had asked
--     turn(user, key) / take(user, key)   the act on the piece the rules pick, when the user is within staff reach; a take
--                            lands on a diner's plate (none: the piece stays, false) and records the piece's mark on the
--                            grill's clock; each act resets the idle clock
--     can(key)               turn: a piece the rules would turn; take: a piece the rules would take and a plate to take it to
--     finished(user, key)    (done, paid): done when the visit took its pieces, DONE was pressed (pressDone) or it idled for
--                            the idle seconds with nothing on the grill; a visit already gone from this module is done and
--                            unpaid. Answered once: the first done answer is kept. A done visit counts a perfect dish when its
--                            marks make one
--     stopped(user, key)     the visit is over: forgotten
--     pressDone(user, key)   the DONE press: the next finished answer is done
--     A paid unrequested visit starts the table's quiet gap; a sitting's end (the seam's onCleared) resets it and drops that
--     table's visits. The seam is read at each call (it may fill after this does); without one every answer is a refusal,
--     said once.
-- Types: Seam, Deps, Visit.
export type Seam<P> = {
	now: () -> number,
	load: (key: string) -> (number, number),
	pieces: (key: string) -> { P },
	hasDiner: (key: string) -> boolean,
	plated: (key: string) -> boolean,
	requested: (key: string) -> boolean,
	ensureJob: (key: string) -> boolean,
	turn: (key: string, id: number, actor: number) -> P?,
	take: (key: string, id: number) -> P?,
	onCleared: (fn: (key: string) -> ()) -> () -> (),
}
export type Deps<P, U> = {
	seam: () -> Seam<P>?,
	reach: (user: U, key: string) -> boolean,
	actorOf: (user: U) -> number,
	idOf: (piece: P) -> number,
	turnPick: (pieces: { P }, now: number) -> number?,
	takePick: (pieces: { P }, now: number) -> number?,
	markOf: (piece: P, now: number) -> string,
	visitDone: (taken: number) -> boolean,
	idleExpired: (since: number, now: number) -> boolean,
	pays: (requested: boolean, taken: number, lastPaid: number?, now: number) -> boolean,
	perfectVisit: (marks: { string }, taken: number) -> boolean,
	perfect: (user: U) -> (), -- counts one perfect dish for the user
	say: (reason: string, message: string) -> (),
}
export type Visit<U> = {
	offerable: (user: U, key: string) -> boolean,
	start: (user: U, key: string) -> boolean,
	turn: (user: U, key: string) -> boolean,
	take: (user: U, key: string) -> boolean,
	can: (key: string) -> { turn: boolean, take: boolean },
	finished: (user: U, key: string) -> (boolean, boolean),
	stopped: (user: U, key: string) -> (),
	pressDone: (user: U, key: string) -> (),
}

type Held = {
	key: string,
	requested: boolean,
	taken: number,
	marks: { string },
	since: number,
	pressed: boolean,
	paid: boolean?, -- set with the first done answer
}

local MODULE = "TablesideVisit"

local TablesideVisit = {}

function TablesideVisit.new<P, U>(d: Deps<P, U>): Visit<U>
	local held: { [U]: Held } = {}
	local lastPaid: { [string]: number } = {} -- table key -> when its last unrequested visit paid
	local subscribed: (() -> ())? = nil

	local function sayOnce(reason: string, message: string)
		d.say(MODULE .. "." .. reason, MODULE .. ": " .. message)
	end
	-- the grill's seam; the first one found also tells this module when a sitting ends
	local function seamOf(): Seam<P>?
		local seam = d.seam()
		if seam == nil then
			sayOnce("seam", "the grill's seam is not filled: no GRILL FOR GUESTS visit can run")
			return nil
		end
		if subscribed == nil then
			subscribed = seam.onCleared(function(key: string)
				lastPaid[key] = nil
				for user, visit in table.clone(held) do
					if visit.key == key then
						held[user] = nil
					end
				end
			end)
		end
		return seam
	end
	local function visitAt(user: U, key: string): Held?
		local visit = held[user]
		if visit ~= nil and visit.key == key then
			return visit
		end
		return nil
	end
	local function pieceById(pieces: { P }, id: number): P?
		for _, piece in pieces do
			if d.idOf(piece) == id then
				return piece
			end
		end
		return nil
	end
	-- the visit in hand when the user may act now: in reach of the table, with the seam
	local function actor(user: U, key: string): (Held?, Seam<P>?)
		local seam = seamOf()
		local visit = visitAt(user, key)
		if seam == nil or visit == nil then
			return nil, nil
		end
		if not d.reach(user, key) then
			sayOnce("reach:" .. key, "an act at " .. key .. " from out of staff reach is refused")
			return nil, nil
		end
		return visit, seam
	end

	local visit = {} :: Visit<U>

	function visit.offerable(_user: U, key: string): boolean
		local seam = seamOf()
		if seam == nil or not seam.hasDiner(key) then
			return false
		end
		local onGrill = seam.load(key)
		return onGrill > 0
	end

	function visit.start(user: U, key: string): boolean
		local seam = seamOf()
		if seam == nil then
			return false
		end
		local requested = seam.requested(key)
		if not seam.ensureJob(key) then
			sayOnce("post:" .. key, "nobody covers " .. key .. ": its GRILL FOR GUESTS is not posted")
			return false
		end
		held[user] = {
			key = key,
			requested = requested,
			taken = 0,
			marks = {},
			since = seam.now(),
			pressed = false,
			paid = nil,
		}
		return true
	end

	function visit.turn(user: U, key: string): boolean
		local current, seam = actor(user, key)
		if current == nil or seam == nil then
			return false
		end
		local now = seam.now()
		local id = d.turnPick(seam.pieces(key), now)
		if id == nil or seam.turn(key, id, d.actorOf(user)) == nil then
			return false
		end
		current.since = now
		return true
	end

	function visit.take(user: U, key: string): boolean
		local current, seam = actor(user, key)
		if current == nil or seam == nil then
			return false
		end
		local now = seam.now()
		local pieces = seam.pieces(key)
		local id = d.takePick(pieces, now)
		local piece = if id ~= nil then pieceById(pieces, id) else nil
		if id == nil or piece == nil or not seam.plated(key) then
			return false
		end
		local mark = d.markOf(piece, now)
		if seam.take(key, id) == nil then
			return false
		end
		current.taken += 1
		table.insert(current.marks, mark)
		current.since = now
		return true
	end

	function visit.can(key: string): { turn: boolean, take: boolean }
		local seam = seamOf()
		if seam == nil then
			return { turn = false, take = false }
		end
		local now, pieces = seam.now(), seam.pieces(key)
		return {
			turn = d.turnPick(pieces, now) ~= nil,
			take = d.takePick(pieces, now) ~= nil and seam.plated(key),
		}
	end

	function visit.finished(user: U, key: string): (boolean, boolean)
		local seam = seamOf()
		local current = visitAt(user, key)
		if seam == nil or current == nil then
			return true, false
		end
		if current.paid ~= nil then
			return true, current.paid
		end
		local now = seam.now()
		local onGrill = seam.load(key)
		if onGrill > 0 then
			current.since = now -- something is cooking: not idle
		end
		if not (current.pressed or d.visitDone(current.taken) or d.idleExpired(current.since, now)) then
			return false, false
		end
		local paid = d.pays(current.requested, current.taken, lastPaid[key], now)
		if paid and not current.requested then
			lastPaid[key] = now
		end
		if d.perfectVisit(current.marks, current.taken) then
			d.perfect(user)
		end
		current.paid = paid
		return true, paid
	end

	function visit.stopped(user: U, key: string)
		if visitAt(user, key) ~= nil then
			held[user] = nil
		end
	end

	function visit.pressDone(user: U, key: string)
		local current = visitAt(user, key)
		if current ~= nil then
			current.pressed = true
		end
	end

	return visit
end

return table.freeze(TablesideVisit)
