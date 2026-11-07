--!strict
-- The STAFF panel's pending rule (README section 15), the one owner, as pure Luau: a press that changes a state stands
-- pending from the press until the state it waits on changes, whoever changed it, or until its time is up, and a new
-- press on the same slot (one control row, one section) replaces it. No Roblox API; PanelPending is its runtime, and the
-- offline test (studio/sky/tests/pendingrules.luau) drives it. A press asking for the state already in force stays at
-- the caller, which doesn't press.
--   PendingRules.new() -> Book
--   PendingRules.press(book, slot, read, draw) -> Entry   stops and replaces the slot's entry, captures read() as what
--                                                  it waits on and calls draw(), which returns the look's stop
--   PendingRules.sweep(book)                       ends every entry whose read() no longer equals what it captured
--   PendingRules.finish(book, slot, entry)         ends `entry` if it is still the slot's (a replaced press's timer
--                                                  does nothing)
--   PendingRules.clear(book)                       ends every entry
--   PendingRules.token(...) -> string              the values, nil included, joined into the string a read returns
-- Types: Slot (any key, unique per section), Book, Entry.
-- ModuleScript at ReplicatedStorage.DalbitSky.PendingRules. Mirror of studio/sky/client/PendingRules.luau in the project
-- folder.
local PendingRules = {}

export type Slot = unknown
export type Entry = { token: string, read: () -> string, stop: () -> () }
export type Book = { entries: { [Slot]: Entry } }

local TOKEN_SEPARATOR = "\31" -- between a token's values: a control character no state's value holds

function PendingRules.new(): Book
	return { entries = {} }
end

-- the slot's entry gone and its look stopped
local function finishEntry(book: Book, slot: Slot, entry: Entry)
	book.entries[slot] = nil
	entry.stop()
end

function PendingRules.press(book: Book, slot: Slot, read: () -> string, draw: () -> () -> ()): Entry
	local old = book.entries[slot]
	if old ~= nil then
		finishEntry(book, slot, old)
	end
	local token = read()
	local entry: Entry = { token = token, read = read, stop = draw() }
	book.entries[slot] = entry
	return entry
end

function PendingRules.sweep(book: Book)
	for slot, entry in book.entries do
		if entry.read() ~= entry.token then
			finishEntry(book, slot, entry)
		end
	end
end

function PendingRules.finish(book: Book, slot: Slot, entry: Entry)
	if book.entries[slot] == entry then
		finishEntry(book, slot, entry)
	end
end

function PendingRules.clear(book: Book)
	for slot, entry in book.entries do
		finishEntry(book, slot, entry)
	end
end

function PendingRules.token(...: any): string
	local count = select("#", ...)
	local parts = table.create(count)
	for i = 1, count do
		parts[i] = tostring((select(i, ...)))
	end
	return table.concat(parts, TOKEN_SEPARATOR)
end

return table.freeze(PendingRules)
