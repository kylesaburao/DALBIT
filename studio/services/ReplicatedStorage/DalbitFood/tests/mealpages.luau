--!strict
-- luau studio/services/ReplicatedStorage/DalbitFood/tests/mealpages.luau
local Meal = require("../MealPages")
local decisions: { boolean } = {}
local function answer(choice: boolean)
	table.insert(decisions, choice)
end
local card = { ask = "MOVE?", yes = "MOVE", keep = "KEEP", join = true }
local seat, timeout = Meal.seat(card, "FOUR", answer)
timeout()
seat.actions[2].run()
local newer, later = Meal.seat(card, "SIX", answer)
newer.actions[2].run()
later()
assert(#decisions == 2 and not decisions[1] and decisions[2], "timeout or choice once per seat")
local waiting = Meal.thanks("DONE", "FREE", "DETAILS", timeout, nil)
assert(#waiting.actions == 0, "no invented totals before summary arrives")
local thanks = Meal.thanks("DONE", "FREE", "DETAILS", timeout, later)
assert(thanks.rows[1].detail == "FREE" and thanks.actions[1].run == later, "receipt link")
local receipt = Meal.receipt(
	"END",
	{ dishes = 2, perfect = 1, wraps = {}, toasts = 1, bond = 1, spills = 0, moon = 91 },
	{ Dishes = "D", Perfect = "P", Wraps = "W", Toasts = "T", Bond = "B", Spills = "S", Moon = "M" },
	timeout
)
for _, row in receipt.rows do
	assert(row.name ~= "M" and row.detail ~= "91", "private earnings")
end
local page = Meal.book({ a = true }, {
	{ id = "a", name = "ONE", meats = {}, sauce = "", extras = {} },
	{ id = "b", name = "TWO", meats = {}, sauce = "", extras = {} },
}, { Title = "BOOK", Locked = "?", Count = "%d/%d" })
assert(
	page.tag == "1/2" and page.rows[1].name == "ONE" and page.rows[2].locked and page.rows[2].name == "?",
	"book silhouette"
)
print("PASS mealpages")
