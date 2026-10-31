-- Clocking in (phase 6c's job hooks, builder5's; docs/detail-notes/6b/interfaces.md, "Jobs"): a player who clocks in
-- for a staff role stands in for one NPC of that role, which leaves the floor until the player clocks out. One
-- ModuleScript of shared functions; the house (DalbitNpcs.Life) fills clockIn and clockOut at start (nil until then).
--
--   StaffBus.clockIn(taker, role)   -- retires a free NPC of that role (its jobs given back, walked to the kitchen's
--                                   -- service door on its floor and parked out of sight, skipped by dispatch) and
--                                   -- returns its id (the roster name); nil when none is free (the player still clocks in)
--   StaffBus.clockOut(taker)        -- brings the taker's NPC back to its post. A player leaving the game clocks out
-- The bookkeeping is pure (the offline tests drive it): a book of which taker holds which NPC record.
--   StaffBus.new()                         -- an empty book
--   StaffBus.take(book, taker, records, role) -- the first record of that role (record.entry.role) not held, now held
--                                          -- by taker; the one taker already holds, if any; nil when none is free
--   StaffBus.give(book, taker)             -- the record taker held, no longer held; nil when none
--   StaffBus.holder(book, record)          -- the taker holding the record, or nil
-- Mirror of studio/npc/StaffBus.luau in the project folder.
local StaffBus = {}

StaffBus.clockIn = nil :: ((taker: any, role: string) -> string?)?
StaffBus.clockOut = nil :: ((taker: any) -> ())?

export type Book = { byTaker: { [any]: any }, byRecord: { [any]: any } }

function StaffBus.new(): Book
	return { byTaker = {}, byRecord = {} }
end

function StaffBus.take(book: Book, taker: any, records: { any }, role: string): any?
	local held = book.byTaker[taker]
	if held then
		return held
	end
	for _, r in records do
		if r.entry and r.entry.role == role and book.byRecord[r] == nil then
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
