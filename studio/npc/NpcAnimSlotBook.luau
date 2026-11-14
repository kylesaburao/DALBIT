--!strict
-- The server's book of what each of a body's animation slots is playing (brief 61 item 242): the record a slot last
-- started, kept so server logic reads track state from it (whether a one-shot still plays, when it ends) whichever side
-- plays the tracks. Pure (no Roblox API; `now` and a track's length are passed in), so the offline tests drive it.
--   NpcAnimSlotBook.new() -> Book                 -- an empty book (one per body)
--   NpcAnimSlotBook.start(book, slot, rec)        -- slot now plays rec (an NpcAnimRecord record), replacing what it held
--   NpcAnimSlotBook.stop(book, slot)              -- slot plays nothing
--   NpcAnimSlotBook.record(book, slot) -> Record? -- the record slot plays, nil when stopped
--   NpcAnimSlotBook.endsAt(book, slot, length) -> number? -- the time (on the record's clock) a one-shot ends: its
--                                                 -- begins (NpcAnimPlace) plus length / rate; nil for a looped one, a
--                                                 -- rate of 0, an unknown length (0 or less: not loaded yet) or a
--                                                 -- stopped slot
--   NpcAnimSlotBook.isPlaying(book, slot, now, length) -> boolean -- slot holds a record and, for a one-shot whose end
--                                                 -- is known, now is before it (a looped one plays until stopped)
--   NpcAnimSlotBook.nextSeq(book, slot) -> number -- the seq a new one-shot on slot carries: one past the last one's
--                                                 -- (0 first), so the same id replays as a new record
-- ModuleScript at ServerScriptService.DalbitNpcs.NpcAnimSlotBook. Tested by studio/npc/tests/npcanimslots.luau.
local NpcAnimRecord = require("./NpcAnimRecord")
local NpcAnimPlace = require("./NpcAnimPlace")

type Record = NpcAnimRecord.Record

export type Book = {
	records: { [string]: Record },
	seqs: { [string]: number },
}

local NpcAnimSlotBook = {}

function NpcAnimSlotBook.new(): Book
	return { records = {}, seqs = {} }
end

function NpcAnimSlotBook.start(book: Book, slot: string, rec: Record)
	book.records[slot] = rec
	local seq = rec.seq
	if seq ~= nil then
		book.seqs[slot] = seq
	end
end

function NpcAnimSlotBook.stop(book: Book, slot: string)
	book.records[slot] = nil
end

function NpcAnimSlotBook.record(book: Book, slot: string): Record?
	return book.records[slot]
end

function NpcAnimSlotBook.endsAt(book: Book, slot: string, length: number): number?
	local rec = book.records[slot]
	if rec == nil or rec.looped or rec.rate <= 0 or length <= 0 then
		return nil
	end
	return NpcAnimPlace.begins(rec) + length / rec.rate
end

function NpcAnimSlotBook.isPlaying(book: Book, slot: string, now: number, length: number): boolean
	if book.records[slot] == nil then
		return false
	end
	local ends = NpcAnimSlotBook.endsAt(book, slot, length)
	return ends == nil or now < ends
end

function NpcAnimSlotBook.nextSeq(book: Book, slot: string): number
	local last = book.seqs[slot]
	return if last ~= nil then last + 1 else 0
end

return table.freeze(NpcAnimSlotBook)
