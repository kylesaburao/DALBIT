-- Clocking in (phase 6c's job hooks, builder5's; docs/detail-notes/6b/interfaces.md, "Jobs"; 6c2's plan,
-- docs/detail-notes/6c/6c2-plan.md): a player who clocks in for a WORK chip stands in for one staff NPC of the chip's
-- roster entries, which leaves the floor until the player clocks out. One ModuleScript of shared functions; the house
-- (DalbitNpcs.Life) fills these at start (nil until then):
--
--   StaffBus.clockIn(taker, names)  -- retires a free staff NPC whose roster name is in the set names ({ [name] = true }:
--                                   -- a queue worker's jobs given back; a posted worker's loop paused; walked to the
--                                   -- kitchen's service door on its floor and parked out of sight, skipped by dispatch)
--                                   -- and returns its name; the one the taker holds already, if any; nil when none is
--                                   -- free (the WORK chip is FULL then and never offered)
--   StaffBus.clockOut(taker)        -- brings the taker's NPC back to its post. A player leaving the game clocks out
--   StaffBus.greet(taker)           -- the taker stands in for the host: the next arrival still waiting is greeted
--                                   -- (a party gets its Greeted); returns the party's size, 0 for a player, nil for
--                                   -- none or for a taker who is not the host's stand-in
--   StaffBus.unload(ticketId)       -- a player took a lower-floor tray at the service lift's pickup: off the car's rack
--   StaffBus.postOf(name)           -- a roster entry's post stand and pickup (world points; the pickup nil for a posted
--                                   -- worker), nil, nil for a name with no record
--   StaffBus.liftLoad()             -- where a Lift job loads the service lift on 151 (a world point)
-- The bookkeeping is pure (the offline tests drive it): a book of which taker holds which NPC record.
--   StaffBus.new()                         -- an empty book
--   StaffBus.take(book, taker, records, names) -- the first record whose name (record.name) is in names and is not
--                                          -- held, now held by taker; the one taker already holds, if any; nil when
--                                          -- none is free
--   StaffBus.give(book, taker)             -- the record taker held, no longer held; nil when none
--   StaffBus.holder(book, record)          -- the taker holding the record, or nil
-- Mirror of studio/npc/StaffBus.luau in the project folder.
local StaffBus = {}

StaffBus.clockIn = nil :: ((taker: any, names: { [string]: boolean }) -> string?)?
StaffBus.clockOut = nil :: ((taker: any) -> ())?
StaffBus.greet = nil :: ((taker: any) -> number?)?
StaffBus.unload = nil :: ((ticketId: number) -> ())?
StaffBus.postOf = nil :: ((name: string) -> (Vector3?, Vector3?))?
StaffBus.liftLoad = nil :: (() -> Vector3)?

export type Book = { byTaker: { [any]: any }, byRecord: { [any]: any } }

function StaffBus.new(): Book
	return { byTaker = {}, byRecord = {} }
end

function StaffBus.take(book: Book, taker: any, records: { any }, names: { [string]: boolean }): any?
	local held = book.byTaker[taker]
	if held then
		return held
	end
	for _, r in records do
		if names[r.name] and book.byRecord[r] == nil then
			book.byTaker[taker] = r
			book.byRecord[r] = taker
			return r
		end
	end
	return nil
end

function StaffBus.give(book: Book, taker: any): any?
	local r = book.byTaker[taker]
	if r then
		book.byTaker[taker] = nil
		book.byRecord[r] = nil
	end
	return r
end

function StaffBus.holder(book: Book, record: any): any?
	return book.byRecord[record]
end

return StaffBus
