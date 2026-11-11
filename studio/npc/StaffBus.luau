--!strict
-- Clocking in (phase 6c's job hooks; docs/detail-notes/6b/interfaces.md, "Jobs"; 6c2's WORK shifts): a player who clocks
-- in for a staff role stands in for one NPC, which leaves its post until the player clocks out. One ModuleScript of
-- shared functions; the house (DalbitNpcs.Life, LifeClock and LifeHost) fills the function slots at start (nil until
-- then). A taker is the player.
--
--   StaffBus.clockIn(taker, who)    -- retires a free staff NPC (a queue worker's jobs given back; a posted worker's loop
--                                   -- paused; walked to the kitchen's service door on its floor and parked out of sight,
--                                   -- skipped by dispatch) and returns its roster name; the one the taker holds already,
--                                   -- if any; nil when none is free. who is a role (a string: a server of that role, the
--                                   -- first form) or a set of roster names ({ [name] = true }: any staff NPC, the posted
--                                   -- ones and the host too, the WORK chips' form)
--   StaffBus.clockOut(taker)        -- brings the taker's NPC back to its post. A player leaving the game clocks out
--   StaffBus.greet(taker)           -- the taker stands in for the host: the next arrival still waiting is greeted (a
--                                   -- party gets its Greeted) and the line goes up over the taker's head on every
--                                   -- client (HostLine); returns the party's size, 0 for a player, nil for none or for a
--                                   -- taker who is not the host's stand-in. The bow is the caller's
--   StaffBus.unload(ticketId)       -- a player took a lower-floor tray at the service lift's pickup: off the car's rack
--   StaffBus.postOf(name)           -- a roster entry's post stand and pickup (world points; a posted worker's pickup is
--                                   -- its post), nil, nil for a name with no record
--   StaffBus.liftLoad()             -- where a Lift job loads the service lift on 151 (a world point), nil before the
--                                   -- house runs
-- The bookkeeping is pure (the offline tests drive it): a book of which taker holds which NPC record.
--   StaffBus.new()                         -- an empty book
--   StaffBus.take(book, taker, records, who) -- the first record that who names (its entry's role, or its name in the
--                                          -- set) and is not held, now held by taker; the one taker already holds, if
--                                          -- any; nil when none is free
--   StaffBus.give(book, taker)             -- the record taker held, no longer held; nil when none
--   StaffBus.holder(book, record)          -- the taker holding the record, or nil
-- Types: Book, Who.
-- Mirror of studio/npc/StaffBus.luau in the project folder.
local StaffBus = {}

export type Who = string | { [string]: boolean }
export type Book = { byTaker: { [any]: any }, byRecord: { [any]: any } }

StaffBus.clockIn = nil :: ((taker: any, who: Who) -> string?)?
StaffBus.clockOut = nil :: ((taker: any) -> ())?
StaffBus.greet = nil :: ((taker: any) -> number?)?
StaffBus.unload = nil :: ((ticketId: number) -> ())?
StaffBus.postOf = nil :: ((name: string) -> (Vector3?, Vector3?))?
StaffBus.liftLoad = nil :: (() -> Vector3?)?

function StaffBus.new(): Book
	return { byTaker = {}, byRecord = {} }
end

local function wants(record: any, who: Who): boolean
	if type(who) == "string" then
		return record.entry ~= nil and record.entry.role == who
	end
	return who[record.name] == true
end

function StaffBus.take(book: Book, taker: any, records: { any }, who: Who): any?
	local held = book.byTaker[taker]
	if held ~= nil then
		return held
	end
	for _, r in records do
		if wants(r, who) and book.byRecord[r] == nil then
			book.byTaker[taker] = r
			book.byRecord[r] = taker
			return r
		end
	end
	return nil
end

function StaffBus.give(book: Book, taker: any): any?
	local r = book.byTaker[taker]
	if r ~= nil then
		book.byTaker[taker] = nil
		book.byRecord[r] = nil
	end
	return r
end

function StaffBus.holder(book: Book, record: any): any?
	return book.byRecord[record]
end

return StaffBus
