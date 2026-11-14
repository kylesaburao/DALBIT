--!strict
-- What the house's NPC staff say in their chat bubbles (brief 22 item 45, brief 31 6b3-E): the line table, the pick and
-- the rate limit. Pure Luau, no Roblox API and no requires, so the offline tests drive it
-- (studio/npc/tests/stafflines.luau); StaffSpeech shows the line over the speaker's head through the house's HostLine.
--
-- Speech is English in sentence case with no closing full stop (exempt from the upper-case screen-text rule), one
-- line per action, picked at random from the action's variants. A delivery names what it brings, from the ticket:
-- a player's basket by the menu's names (lower case mid-line), else the kitchen's classes by CLASS_WORDS.
--
--   StaffLines.ACTION.<a>       -- the actions that have lines: Order, Bill, Visit, Plate, Carry, CarryHot, CarryPlain,
--                               -- WipeSpill, SwapGrate, ReplaceWater, EmptyScrap, ClearPot, ClearOpenTable,
--                               -- CollectEmpties, Goodbye;
--                               -- a posted worker's greeting to a guest at its post (CoatCheck, Security, VipHost,
--                               -- HallDj, BarGreet: Kit.Npc.Speech.Greeters names the roles); ECLIPSE's DJs (DjHype,
--                               -- DjSetEnd, said by DalbitClub); the stadium's hype DJs (StadiumDjHype, said by
--                               -- DalbitClub: Kit.ShowVenues.hanmadang.Djs.HypeAction names it, and its venue word is
--                               -- that venue's Kit.ShowCrowd label, which studio/npc/tests/kit.luau checks)
--   StaffLines.LINES[action]    -- the action's variants; ITEMS in a line stands for the item phrase
--   StaffLines.jobActions(KIND) -- a Service job kind -> the action named after it, from Service.KIND passed in (Order,
--                               -- Bill, Visit, Plate, Carry and the table jobs; Cook and Lift have none and say nothing)
--   StaffLines.classEntries(items)  -- a ticket's { [kitchen class] = n } as entries (CLASS_WORDS), in class order
--   StaffLines.menuEntries(basket, classes, find, kitchenClass) -- the basket's { [item key] = n } items whose kitchen
--                               -- class (kitchenClass[item.class]) is in classes, as entries by menu name; find(key)
--                               -- returns the menu item { name, class, refill? } or nil
--   StaffLines.phrase(entries, maxItems) -> string?  -- "samgyeopsal, japchae and two soju"; nil with no entries or
--                               -- more than maxItems of them
--   StaffLines.hot(entries) -> boolean  -- whether any entry is served hot
--   StaffLines.line(action, rng, phrase?) -> string?  -- a variant at random (rng:NextInteger), the phrase in, the first
--                               -- letter in capitals; nil for an action with no lines or a phrase line with no phrase
--   StaffLines.carry(entries, maxItems, rng) -> string  -- the delivery's line: CarryHot or Carry with the phrase, or
--                               -- CarryPlain when there is none
--   StaffLines.newBook(), allow(book, who, floor, now, cfg) -> boolean  -- the rate limit: who may speak when its last
--                               -- line is cfg.Gap seconds old (or it has none) and fewer than cfg.Max lines were said
--                               -- on its floor (a Kit.Lifts floor: the main floor, the lower floor) in the last
--                               -- cfg.Window seconds; a true answer books the line. Speakers are weak keys
--   StaffLines.greetNear(state, near, now, life, say) -- one posted greeter's pass over the guests within its reach
--                               -- (near): one greeting per line. A guest not yet greeted is greeted by the line said now
--                               -- (say() -> whether it was said, the rate limit), and so is every other guest in reach;
--                               -- while a greeting's bubble (life seconds from when it was said) is up, a guest arriving
--                               -- counts as greeted by it and no new line is said. A guest the rate limit held back is
--                               -- tried again on the next pass. state = { seen = guest -> true, upto = when the bubble
--                               -- ends }; the caller clears seen for a guest out of reach
-- Kit values (passed in as cfg): Kit.Npc.Speech (Gap, Window, Max, MaxItems).
-- Mirror of studio/npc/StaffLines.luau in the project folder.

local StaffLines = {}

export type Rng = { NextInteger: (self: any, min: number, max: number) -> number }
export type Entry = { one: string, many: string, n: number, hot: boolean }
export type Word = { one: string, many: string, hot: boolean? }
export type MenuItem = { name: string, class: string, refill: boolean? }
export type Book = { last: { [any]: number }, recent: { [any]: { number } } }
export type Config = { Gap: number, Window: number, Max: number }

local function keyed(list: { string }): { [string]: string }
	local out: { [string]: string } = {}
	for _, name in list do
		out[name] = name
	end
	return table.freeze(out)
end

local ACTION = keyed({
	"Order",
	"Bill",
	"Visit",
	"Plate",
	"Carry",
	"CarryHot",
	"CarryPlain",
	"WipeSpill",
	"SwapGrate",
	"ReplaceWater",
	"EmptyScrap",
	"ClearPot",
	"ClearOpenTable",
	"CollectEmpties",
	"Goodbye",
	"CoatCheck",
	"Security",
	"VipHost",
	"HallDj",
	"BarGreet",
	"DjHype",
	"StadiumDjHype",
	"DjSetEnd",
})
StaffLines.ACTION = ACTION

-- the item phrase's place in a line
local ITEMS = "{items}"
StaffLines.ITEMS = ITEMS

StaffLines.LINES = table.freeze({
	[ACTION.Order] = table.freeze({
		"Ready to order",
		"What can I get for you",
		"Let me take your order",
	}),
	[ACTION.Bill] = table.freeze({
		"Here's your bill, thank you",
		"Your bill, thank you for coming",
		"Here's the bill, thanks for dining with us",
	}),
	[ACTION.Visit] = table.freeze({
		"How is everything",
		"Anything else for the table",
	}),
	[ACTION.Plate] = table.freeze({
		"Order up",
		"Tray's ready",
	}),
	[ACTION.Carry] = table.freeze({
		"Your " .. ITEMS,
		ITEMS .. " for you",
		ITEMS .. ", enjoy",
	}),
	[ACTION.CarryHot] = table.freeze({
		ITEMS .. ", careful, it's hot",
		"Your " .. ITEMS .. ", careful, it's hot",
	}),
	[ACTION.CarryPlain] = table.freeze({
		"Here you go",
		"Your order, enjoy",
	}),
	[ACTION.WipeSpill] = table.freeze({
		"Let me wipe that up",
		"I'll clean that for you",
	}),
	[ACTION.SwapGrate] = table.freeze({
		"I'll change your grill",
		"A fresh grill for you",
	}),
	[ACTION.ReplaceWater] = table.freeze({
		"More water for you",
		"Here's fresh water",
	}),
	[ACTION.EmptyScrap] = table.freeze({
		"Let me take these",
		"I'll clear those for you",
	}),
	[ACTION.ClearPot] = table.freeze({
		"I'll take the pot",
		"Let me clear the pot",
	}),
	[ACTION.ClearOpenTable] = table.freeze({
		"I'll clear the table",
		"Let me tidy up here",
	}),
	[ACTION.CollectEmpties] = table.freeze({
		"I'll take these empties",
		"Let me clear those glasses",
	}),
	[ACTION.Goodbye] = table.freeze({
		"Thank you, come again",
		"Thanks for coming, take care",
		"Goodbye, see you soon",
	}),
	[ACTION.CoatCheck] = table.freeze({
		"Coat check's right here",
		"I can hold that for you",
		"Enjoy your night",
	}),
	[ACTION.Security] = table.freeze({
		"Welcome to ECLIPSE",
		"Have a good night",
		"Enjoy the music",
	}),
	[ACTION.VipHost] = table.freeze({
		"Right this way",
		"Your booth is ready",
		"Welcome to VIP",
	}),
	[ACTION.HallDj] = table.freeze({
		"Any requests",
		"This one's for you",
		"Thanks for listening",
	}),
	[ACTION.BarGreet] = table.freeze({
		"What can I make you",
		"Welcome to the bar",
	}),
	[ACTION.DjHype] = table.freeze({
		"Make some noise",
		"Hands up, ECLIPSE",
		"Here we go",
	}),
	[ACTION.StadiumDjHype] = table.freeze({
		"Make some noise",
		"Hands up, HANMADANG",
		"Here we go",
	}),
	[ACTION.DjSetEnd] = table.freeze({
		"Thank you, ECLIPSE",
		"Stay with us",
		"One more round",
	}),
}) :: { [string]: { string } }

-- the kitchen's classes (Kit.Food.Kitchen.Classes) as words, for a party's ticket that has no basket; hot is served
-- hot (CarryHot)
local CLASS_WORDS: { [string]: Word } = {
	Drink = { one = "drink", many = "drinks" },
	Banchan = { one = "banchan", many = "banchan" },
	Plate = { one = "plate", many = "plates" },
	Stew = { one = "stew", many = "stews", hot = true },
	MeatSet = { one = "grill platter", many = "grill platters" },
}
for _, word in CLASS_WORDS do
	table.freeze(word)
end
StaffLines.CLASS_WORDS = table.freeze(CLASS_WORDS)

-- the menu's banchan refill (MenuData's refill item), as a word
StaffLines.REFILL_WORD = table.freeze({ one = "fresh banchan", many = "fresh banchan" }) :: Word

-- counts as words: two to nine; larger counts are written as digits
local NUMBERS = table.freeze({ "one", "two", "three", "four", "five", "six", "seven", "eight", "nine" })

-- a job kind's action is the one named after it (Cook and Lift have none, and say nothing)
function StaffLines.jobActions(kinds: { [string]: string }): { [string]: string }
	local out: { [string]: string } = {}
	for name, action in ACTION do
		local kind = kinds[name]
		if kind ~= nil then
			out[kind] = action
		end
	end
	return table.freeze(out)
end

local function entry(word: Word, n: number): Entry
	return { one = word.one, many = word.many, n = n, hot = word.hot == true }
end

local function sortedKeys(t: { [string]: any }): { string }
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	table.sort(keys)
	return keys
end

function StaffLines.classEntries(items: { [string]: number }): { Entry }
	local out = {}
	for _, class in sortedKeys(items) do
		local word = StaffLines.CLASS_WORDS[class]
		local n = items[class]
		if word ~= nil and n > 0 then
			table.insert(out, entry(word, n))
		end
	end
	return out
end

function StaffLines.menuEntries(
	basket: { [string]: number },
	classes: { [string]: any },
	find: (key: string) -> MenuItem?,
	kitchenClass: { [string]: string }
): { Entry }
	local out = {}
	for _, key in sortedKeys(basket) do
		local item = find(key)
		local class = if item ~= nil then kitchenClass[item.class] else nil
		local n = basket[key]
		if item ~= nil and class ~= nil and classes[class] ~= nil and n > 0 then
			local classWord = StaffLines.CLASS_WORDS[class]
			local name = string.lower(item.name)
			local word = if item.refill == true then StaffLines.REFILL_WORD else { one = name, many = name }
			local hot = classWord ~= nil and classWord.hot == true
			table.insert(out, { one = word.one, many = word.many, n = n, hot = hot })
		end
	end
	return out
end

local function counted(e: Entry): string
	if e.n == 1 then
		return e.one
	end
	local number: string = if NUMBERS[e.n] ~= nil then NUMBERS[e.n] else tostring(e.n)
	return number .. " " .. e.many
end

function StaffLines.phrase(entries: { Entry }, maxItems: number): string?
	local count = #entries
	if count == 0 or count > maxItems then
		return nil
	end
	local words: { string } = {}
	for _, e in entries do
		table.insert(words, counted(e))
	end
	if count == 1 then
		return words[1]
	end
	return table.concat(words, ", ", 1, count - 1) .. " and " .. words[count]
end

function StaffLines.hot(entries: { Entry }): boolean
	for _, e in entries do
		if e.hot then
			return true
		end
	end
	return false
end

local function capitalize(text: string): string
	return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

function StaffLines.line(action: string, rng: Rng, phrase: string?): string?
	local variants = StaffLines.LINES[action]
	if variants == nil or #variants == 0 then
		return nil
	end
	local text = variants[rng:NextInteger(1, #variants)]
	local at = string.find(text, ITEMS, 1, true)
	if at ~= nil then
		if phrase == nil then
			return nil
		end
		text = string.sub(text, 1, at - 1) .. phrase .. string.sub(text, at + #ITEMS)
	end
	return capitalize(text)
end

function StaffLines.carry(entries: { Entry }, maxItems: number, rng: Rng): string
	local phrase = StaffLines.phrase(entries, maxItems)
	if phrase == nil then
		return StaffLines.line(ACTION.CarryPlain, rng) :: string
	end
	local action = if StaffLines.hot(entries) then ACTION.CarryHot else ACTION.Carry
	return StaffLines.line(action, rng, phrase) :: string
end

export type GreetState = { seen: { [any]: boolean }, upto: number }

function StaffLines.greetNear(state: GreetState, near: { any }, now: number, life: number, say: () -> boolean)
	local fresh = {}
	for _, key in near do
		if not state.seen[key] then
			table.insert(fresh, key)
		end
	end
	if #fresh == 0 then
		return
	end
	if now >= state.upto then
		if not say() then
			return
		end
		state.upto = now + life
	end
	for _, key in near do
		state.seen[key] = true
	end
end

-- the cap's key for a speaker on no known floor
local NO_FLOOR = table.freeze({})

function StaffLines.newBook(): Book
	return { last = setmetatable({}, { __mode = "k" }) :: any, recent = {} }
end

function StaffLines.allow(book: Book, who: any, floor: any, now: number, cfg: Config): boolean
	local last = book.last[who]
	if last ~= nil and now - last < cfg.Gap then
		return false
	end
	local key = if floor ~= nil then floor else NO_FLOOR
	local recent = book.recent[key]
	if recent == nil then
		recent = {}
		book.recent[key] = recent
	end
	for i = #recent, 1, -1 do
		if now - recent[i] >= cfg.Window then
			table.remove(recent, i)
		end
	end
	if #recent >= cfg.Max then
		return false
	end
	table.insert(recent, now)
	book.last[who] = now
	return true
end

return table.freeze(StaffLines)
