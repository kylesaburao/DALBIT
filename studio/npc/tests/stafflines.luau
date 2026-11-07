-- Offline tests for the staff's chat-bubble lines (brief 22 item 45: studio/npc/StaffLines.luau). Run from the repo
-- root:
--     luau studio/npc/tests/stafflines.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rate-limit values
-- below are the tests' own (not Kit's), so the expectations don't move when Kit is tuned.
local StaffLines = require("../StaffLines")
local Service = require("../Service")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- an rng that always picks the given index (clamped to the range)
local function fixed(k: number)
	return {
		NextInteger = function(_, lo: number, hi: number): number
			return math.clamp(k, lo, hi)
		end,
	}
end

local A = StaffLines.ACTION
local CFG = { Gap = 5, Window = 10, Max = 2 }
local KITCHEN_CLASS = { MeatThick = "MeatSet", Drink = "Drink", Stew = "Stew", Banchan = "Banchan" }
local MENU = {
	Samgyeopsal = { name = "SAMGYEOPSAL", class = "MeatThick" },
	Soju = { name = "SOJU", class = "Drink" },
	KimchiJjigae = { name = "KIMCHI JJIGAE", class = "Stew" },
	RefillBanchan = { name = "REFILL BANCHAN", class = "Banchan", refill = true },
}
local function find(key: string)
	return MENU[key]
end

-- ---------------------------------------------------------------- the line table
test("every action has variants: sentence case, no closing full stop, no middle dot", function()
	for _, action in A do
		local variants = StaffLines.LINES[action]
		truthy(variants ~= nil and #variants > 0, action .. " has no lines")
		for _, text in variants do
			truthy(string.sub(text, -1) ~= ".", action .. ": '" .. text .. "' ends in a full stop")
			truthy(string.find(text, "·", 1, true) == nil, action .. ": '" .. text .. "' has a middle dot")
			local first = string.sub(text, 1, 1)
			truthy(first == string.upper(first), action .. ": '" .. text .. "' starts in lower case")
			truthy(string.upper(text) ~= text, action .. ": '" .. text .. "' is all capitals")
		end
	end
end)

test("every line table key is an action", function()
	for action in StaffLines.LINES do
		eq(A[action], action, "LINES." .. tostring(action))
	end
end)

test("jobActions: Service's speaking kinds map to their actions; Cook and Lift say nothing", function()
	local map = StaffLines.jobActions(Service.KIND)
	for _, kind in { "Order", "Bill", "Visit", "Plate", "Carry" } do
		eq(map[Service.KIND[kind]], A[kind], kind)
	end
	for kind in Service.TABLE_KINDS do
		eq(map[kind], A[kind], "table job " .. kind)
	end
	eq(map[Service.KIND.Cook], nil, "Cook")
	eq(map[Service.KIND.Lift], nil, "Lift")
end)

-- ---------------------------------------------------------------- the item phrase
test("phrase: one, two and three items, counts in words", function()
	local e = StaffLines.classEntries
	eq(StaffLines.phrase(e({ Drink = 1 }), 3), "drink")
	eq(StaffLines.phrase(e({ Drink = 2, Banchan = 1 }), 3), "banchan and two drinks")
	eq(StaffLines.phrase(e({ Drink = 12, Banchan = 1, Stew = 3 }), 3), "banchan, 12 drinks and three stews")
	eq(StaffLines.phrase({}, 3), nil, "no entries")
	eq(StaffLines.phrase(e({ Drink = 1, Banchan = 1, Stew = 1 }), 2), nil, "past maxItems")
end)

test("classEntries: unknown classes and zero counts are left out", function()
	local entries = StaffLines.classEntries({ Drink = 0, Mystery = 2, Plate = 1 })
	eq(#entries, 1)
	eq(entries[1].one, "plate")
end)

test("menuEntries: the ticket's classes only, by menu name in lower case; the refill as fresh banchan", function()
	local basket = { Samgyeopsal = 1, Soju = 2, KimchiJjigae = 1, RefillBanchan = 1, Missing = 1 }
	local entries = StaffLines.menuEntries(basket, { MeatSet = true, Drink = true }, find, KITCHEN_CLASS)
	eq(StaffLines.phrase(entries, 3), "samgyeopsal and two soju")
	eq(StaffLines.hot(entries), false)
	local hot = StaffLines.menuEntries(basket, { Stew = true, Banchan = true }, find, KITCHEN_CLASS)
	eq(StaffLines.phrase(hot, 3), "kimchi jjigae and fresh banchan")
	eq(StaffLines.hot(hot), true)
end)

-- ---------------------------------------------------------------- the lines
test("line: the phrase in, the first letter in capitals", function()
	eq(StaffLines.line(A.Carry, fixed(1), "samgyeopsal"), "Your samgyeopsal")
	eq(StaffLines.line(A.Carry, fixed(3), "samgyeopsal"), "Samgyeopsal, enjoy")
	eq(StaffLines.line(A.Carry, fixed(1), nil), nil, "a phrase line with no phrase")
	eq(StaffLines.line("Nothing", fixed(1)), nil, "an action with no lines")
	eq(StaffLines.line(A.SwapGrate, fixed(1)), "I'll change your grill")
end)

test("carry: hot, plain and with items", function()
	local hot = StaffLines.classEntries({ Stew = 1 })
	eq(StaffLines.carry(hot, 3, fixed(1)), "Stew, careful, it's hot")
	eq(StaffLines.carry(StaffLines.classEntries({ Drink = 2 }), 3, fixed(2)), "Two drinks for you")
	eq(StaffLines.carry({}, 3, fixed(1)), "Here you go")
end)

-- ---------------------------------------------------------------- the rate limit
test("allow: a gap per speaker", function()
	local book = StaffLines.newBook()
	eq(StaffLines.allow(book, "a", "151", 0, CFG), true)
	eq(StaffLines.allow(book, "a", "151", 4, CFG), false, "within the gap")
	eq(StaffLines.allow(book, "a", "150", 4, CFG), false, "within the gap on another floor")
	eq(StaffLines.allow(book, "a", "151", 5, CFG), true, "the gap over")
end)

test("allow: a cap per floor in a window", function()
	local book = StaffLines.newBook()
	eq(StaffLines.allow(book, "a", "151", 0, CFG), true)
	eq(StaffLines.allow(book, "b", "151", 1, CFG), true)
	eq(StaffLines.allow(book, "c", "151", 2, CFG), false, "the cap reached")
	eq(StaffLines.allow(book, "c", "150", 2, CFG), true, "another floor has its own cap")
	eq(StaffLines.allow(book, "e", nil, 2, CFG), true, "no floor has its own cap")
	eq(StaffLines.allow(book, "d", "151", 10, CFG), true, "the first line out of the window")
	eq(StaffLines.allow(book, "f", "151", 10.5, CFG), false, "b's and d's lines still in the window")
	eq(StaffLines.allow(book, "f", "151", 11, CFG), true, "b's line out of the window")
end)

test("a Hanmadang hype DJ's lines never name ECLIPSE; ECLIPSE keeps its own and shares the rest", function()
	local stadium = StaffLines.LINES[StaffLines.ACTION.StadiumDjHype]
	local eclipse = StaffLines.LINES[StaffLines.ACTION.DjHype]
	eq(#stadium, #eclipse, "the same number of lines")
	local named = 0
	for _, line in stadium do
		eq(string.find(line, "ECLIPSE", 1, true), nil, line)
		if string.find(line, "HANMADANG", 1, true) ~= nil then
			named += 1
		else
			truthy(table.find(eclipse, line) ~= nil, line .. " is not one of ECLIPSE's lines")
		end
	end
	eq(named, 1, "Hanmadang's lines naming Hanmadang")
	truthy(table.find(eclipse, "Hands up, ECLIPSE") ~= nil, "ECLIPSE keeps its line")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
