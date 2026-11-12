-- Offline tests for the Request remote's argument checks (WorkArgs) (brief 61 item 34). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitWork/tests/args.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WorkArgs = require("../WorkArgs")
local WorkNames = require("../WorkNames")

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

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local R, D = WorkNames.Request, WorkNames.DeckVerb
local args = WorkArgs.new({
	request = WorkNames.Request,
	panel = WorkNames.Panel,
	offer = WorkNames.Offer,
	deckVerb = WorkNames.DeckVerb,
	pads = { "Filter", "Echo" },
	maxTaps = 3,
	maxText = 8,
	separator = ":",
})

test("a verb that is no Request name, or not text, is refused", function()
	eq(args.check("Nope", nil, nil), nil)
	eq(args.check(5, nil, nil), nil)
	eq(args.check(nil, nil, nil), nil)
	eq(args.check({ R.ClockIn }, "Cook", nil), nil)
end)

test("ClockIn wants a short non-empty chip id; ClockOut and Ready want nothing", function()
	eq(args.check(R.ClockIn, "Cook", nil), R.ClockIn)
	eq(args.check(R.ClockIn, "", nil), nil, "empty")
	eq(args.check(R.ClockIn, "WayTooLongAnId", nil), nil, "past maxText")
	eq(args.check(R.ClockIn, 3, nil), nil, "a number")
	eq(args.check(R.ClockOut, nil, nil), R.ClockOut)
	eq(args.check(R.Ready, "x", 2), R.Ready)
end)

test("Close wants nil or a panel name", function()
	eq(args.check(R.Close, nil, nil), R.Close)
	eq(args.check(R.Close, WorkNames.Panel.Mix, nil), R.Close)
	eq(args.check(R.Close, "Elsewhere", nil), nil)
	eq(args.check(R.Close, 1, nil), nil)
end)

test("Do wants an offer verb and an id, counted per offer verb", function()
	eq(args.check(R.Do, WorkNames.Offer.Cook, "Cook:1"), "Do:Cook")
	eq(args.check(R.Do, WorkNames.Offer.Step, "S"), "Do:Step")
	eq(args.check(R.Do, "Fly", "x"), nil, "no such offer")
	eq(args.check(R.Do, WorkNames.Offer.Cook, nil), nil, "no id")
	eq(args.check(R.Do, WorkNames.Offer.Cook, 4), nil, "a numeric id")
end)

test("Do takes the GRILL FOR GUESTS offers, a table's key as the id", function()
	-- catches a Grill, Turn, Take or GrillDone press being dropped as no offer, or counted under another verb
	for _, name in { WorkNames.Offer.Grill, WorkNames.Offer.Turn, WorkNames.Offer.Take, WorkNames.Offer.GrillDone } do
		eq(args.check(R.Do, name, "Table12"), "Do:" .. name)
	end
end)

test("Hold wants the Step offer verb and an id, one act", function()
	-- catches a Hold for a non-Step offer, or without a text id, reaching the handler
	eq(args.check(R.Hold, WorkNames.Offer.Step, "S1"), R.Hold)
	eq(args.check(R.Hold, WorkNames.Offer.Cook, "Cook:1"), nil, "not a Step offer")
	eq(args.check(R.Hold, "Fly", "x"), nil, "no such offer")
	eq(args.check(R.Hold, WorkNames.Offer.Step, nil), nil, "no id")
	eq(args.check(R.Hold, WorkNames.Offer.Step, 4), nil, "a numeric id")
end)

test("Match, Call and Assign want whole numbers (no NaN, no fraction, no infinity)", function()
	eq(args.check(R.Match, 3, 4), R.Match)
	eq(args.check(R.Match, 3, 4.5), nil)
	eq(args.check(R.Match, 3, 0 / 0), nil)
	eq(args.check(R.Match, math.huge, 1), nil)
	eq(args.check(R.Match, "3", 4), nil)
	eq(args.check(R.Call, 9, nil), R.Call)
	eq(args.check(R.Call, nil, nil), R.Call, "a ring with no tray to call")
	eq(args.check(R.Call, 9.5, nil), nil)
	eq(args.check(R.Call, "9", nil), nil)
	eq(args.check(R.Assign, 2, "grill1"), R.Assign)
	eq(args.check(R.Assign, 2, nil), nil)
	eq(args.check(R.Assign, 2.5, "grill1"), nil)
end)

test("Mix wants an array of at most maxTaps texts and a method text", function()
	eq(args.check(R.Mix, { "Soju", "Soda" }, "Pour"), R.Mix)
	eq(args.check(R.Mix, {}, "Pour"), R.Mix, "no taps: free mixing starts empty")
	eq(args.check(R.Mix, { "a", "b", "c", "d" }, "Pour"), nil, "too many")
	eq(args.check(R.Mix, { "a", 2 }, "Pour"), nil, "a non-text tap")
	eq(args.check(R.Mix, { a = "Soju" }, "Pour"), nil, "not an array")
	eq(args.check(R.Mix, { [2] = "Soju" }, "Pour"), nil, "a sparse list")
	eq(args.check(R.Mix, "Soju", "Pour"), nil, "not a table")
	eq(args.check(R.Mix, { "Soju" }, nil), nil, "no method")
end)

test("Deck Fade wants a finite number, counted as Fade", function()
	eq(args.check(R.Deck, D.Fade, 8), "Deck:Fade")
	eq(args.check(R.Deck, D.Fade, 8.5), "Deck:Fade")
	eq(args.check(R.Deck, D.Fade, nil), nil, "no number")
	eq(args.check(R.Deck, D.Fade, "8"), nil, "text")
	eq(args.check(R.Deck, D.Fade, 0 / 0), nil, "NaN")
	eq(args.check(R.Deck, D.Fade, math.huge), nil, "infinity")
	eq(args.check(R.Deck, D.Fade, -math.huge), nil, "minus infinity")
	eq(args.check(R.Deck, D.Fade, {}), nil, "a table")
end)

test("Deck wants a deck verb; a pad its name, counted per pad; Next a key; Skip and Hype nothing", function()
	eq(args.check(R.Deck, D.Skip, nil), "Deck:Skip")
	eq(args.check(R.Deck, D.Skip, "x"), nil)
	eq(args.check(R.Deck, D.Hype, nil), "Deck:Hype")
	eq(args.check(R.Deck, D.Next, "Track"), "Deck:Next")
	eq(args.check(R.Deck, D.Next, nil), nil)
	eq(args.check(R.Deck, D.Pad, "Echo"), "Deck:Pad:Echo")
	eq(args.check(R.Deck, D.Pad, "Filter"), "Deck:Pad:Filter")
	eq(args.check(R.Deck, D.Pad, "Riser"), nil, "not a pad of this config")
	eq(args.check(R.Deck, "Nope", 3), nil, "no such deck verb")
end)

test("acts lists every act check can return, once each", function()
	local seen = {}
	for _, act in args.acts() do
		eq(seen[act], nil, "duplicate " .. act)
		seen[act] = true
	end
	for _, act in
		{
			"ClockIn",
			"ClockOut",
			"Close",
			"Ready",
			"Hold",
			"Match",
			"Call",
			"Mix",
			"Assign",
			"Do:Cook",
			"Do:Deliver",
			"Deck:Next",
			"Deck:Skip",
			"Deck:Hype",
			"Deck:Fade",
			"Deck:Pad",
			"Deck:Pad:Echo",
		}
	do
		eq(seen[act], true, "missing " .. act)
	end
	eq(seen["Do"], nil, "Do alone is no act")
	eq(seen["Deck"], nil, "Deck alone is no act")
	for _, name in { "Do", "Deck" } do
		eq(seen[name], nil)
	end
	eq(seen["Deck:Pad:Riser"], nil, "a pad not in the config")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("args tests failed: " .. table.concat(failed, "; "))
end
