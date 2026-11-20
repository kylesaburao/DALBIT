--!strict
-- Offline tests for the PlayKit play recipes' judgements (ServerStorage.DalbitPlayKit.PlayKitRecipeRules; brief 83 item 5).
-- They catch: a result line in the wrong shape; a liquid whose height axis lies down passing as upright; a liquid's
-- share read from the wrong axis; a stage stepping up, or an unknown stage, passing as stepping down; a hidden-stage
-- part left visible going unnoticed; a shortening along the wrong axis passing; a bite that resizes a held piece going
-- unnoticed; a foam that stays behind a falling liquid passing; a colour that did not move passing; an order the server
-- refused or never answered reading as taken; a cart, or a table with diners, chosen for a sitting; and a put back that
-- tries a spot that is full or of a kind the held item does not go on, or hides which kinds it tried. Test data only.
-- Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../PlayKitRecipeRules")
local Names = require("../PlayKitRecipeNames")

type Part = Rules.PartSnap
type Snap = Rules.ModelSnap

-- a failed expectation names its test through the runner below
local function expect(condition: boolean, message: string?)
	if not condition then
		error(message or "expectation failed", 2)
	end
end

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function part(name: string, rel: { number }, half: { number }, over: { [string]: any }?): Part
	local p: Part = {
		name = name,
		class = "MeshPart",
		size = { half[1] * 2, half[2] * 2, half[3] * 2 },
		half = half,
		rel = rel,
		axis = { 1, 0, 0 },
		tr = 0,
		stages = nil,
		full = nil,
		vessel = false,
		role = nil,
		colour = nil,
	}
	if over ~= nil then
		for k, v in over do
			(p :: any)[k] = v
		end
	end
	return p
end

local function snap(stage: string?, parts: { Part }): Snap
	return { found = true, item = "x", stage = stage, parts = parts }
end

-- a liquid standing from 0 to `top` with foam sitting on it
local function glass(top: number): Snap
	return snap("s", {
		part("Liquid", { 0, top / 2, 0 }, { 0.1, top / 2, 0.1 }),
		part("Foam", { 0, top + 0.02, 0 }, { 0.1, 0.02, 0.1 }),
	})
end

test("a result line is the verdict, the name and the evidence", function()
	expect(Rules.line(Names.Verdict.Pass, "food.rotations", "up 1.00") == "PASS food.rotations: up 1.00")
	expect(Rules.line(Names.Verdict.NotRun, "food.finish", "no owner") == "NOT RUN food.finish: no owner")
end)

test("upright accepts an axis along world Y, either way, and refuses one lying down", function()
	expect((Rules.upright(part("L", { 0, 0, 0 }, { 1, 1, 1 }, { axis = { 1, 0, 0 } }), 1)))
	expect((Rules.upright(part("L", { 0, 0, 0 }, { 1, 1, 1 }, { axis = { -0.995, 0, 0 } }), 1)))
	expect(not (Rules.upright(part("L", { 0, 0, 0 }, { 1, 1, 1 }, { axis = { 0, 1, 0 } }), 1)))
end)

test("the share a liquid stands at is its X size over FullH", function()
	local half = part("Liquid", { 0, 0, 0 }, { 0.15, 0.2, 0.2 }, { full = 0.6 })
	expect(Rules.near(Rules.heightShare(half) :: number, 0.5, 1e-9))
	expect(Rules.heightShare(part("Liquid", { 0, 0, 0 }, { 1, 1, 1 })) == nil)
end)

test("a stage steps down when it is later in the item's order", function()
	local order = { "fill3", "fill2", "fill1", "fill0" }
	expect(Rules.steppedDown(order, "fill3", "fill2"))
	expect(not Rules.steppedDown(order, "fill2", "fill2"))
	expect(not Rules.steppedDown(order, "fill1", "fill3"))
	expect(not Rules.steppedDown(order, "fill3", "unknown"))
	expect(not Rules.steppedDown(order, nil, "fill2"))
end)

test("a part that carries stages, is hidden at the stage and still shows is listed", function()
	local showsAt = function(stages: string, stage: string): boolean
		return string.find(" " .. stages .. " ", " " .. stage .. " ", 1, true) ~= nil
	end
	local good = snap("fill2", {
		part("A", { 0, 0, 0 }, { 1, 1, 1 }, { stages = "fill2 fill1", tr = 0 }),
		part("B", { 0, 0, 0 }, { 1, 1, 1 }, { stages = "fill3", tr = 1 }),
		part("Plain", { 0, 0, 0 }, { 1, 1, 1 }),
	})
	expect(#Rules.hiddenVisible(good, showsAt) == 0)
	local bad = snap("fill2", { part("B", { 0, 0, 0 }, { 1, 1, 1 }, { stages = "fill3", tr = 0.4 }) })
	local listed = Rules.hiddenVisible(bad, showsAt)
	expect(#listed == 1 and string.find(listed[1], "B", 1, true) ~= nil)
	expect(#Rules.hiddenVisible({ found = true, parts = bad.parts }, showsAt) == 0, "no stage, nothing to judge")
end)

test("a slab shortened along X loses extent on X only", function()
	local long = snap("raw", { part("Meat", { 0, 0, 0 }, { 0.5, 0.1, 0.2 }) })
	local short = snap("raw", { part("Meat", { 0, 0, 0 }, { 0.25, 0.1, 0.2 }) })
	local ok = Rules.shortenedAlong(long, short, 1)
	expect(ok)
	expect(not (Rules.shortenedAlong(long, short, 3)), "the wrong axis")
	local thin = snap("raw", { part("Meat", { 0, 0, 0 }, { 0.25, 0.05, 0.2 }) })
	expect(not (Rules.shortenedAlong(long, thin, 1)), "it thinned as well")
	expect(not (Rules.shortenedAlong(long, long, 1)), "unchanged")
	expect(not (Rules.shortenedAlong(long, snap("raw", {}), 1)), "nothing shown")
end)

test("a bite that changes no size leaves no listed part", function()
	local a =
		snap("b2", { part("Morsel", { 0, 0, 0 }, { 0.1, 0.1, 0.1 }), part("Bite", { 0, 0, 0 }, { 0.05, 0.05, 0.05 }) })
	local b =
		snap("b1", { part("Morsel", { 0, 0, 0 }, { 0.1, 0.1, 0.1 }), part("Bite", { 0, 0, 0 }, { 0.05, 0.05, 0.05 }) })
	expect(#Rules.sizesUnchanged(a, b) == 0)
	local c =
		snap("b1", { part("Morsel", { 0, 0, 0 }, { 0.1, 0.1, 0.1 }), part("Bite", { 0, 0, 0 }, { 0.04, 0.05, 0.05 }) })
	local changed = Rules.sizesUnchanged(a, c)
	expect(#changed == 1 and string.find(changed[1], "Bite", 1, true) ~= nil)
	expect(#Rules.sizesUnchanged(a, snap("b1", {})) == 1, "a different part count")
end)

test("a foam that rides a falling liquid passes; one left behind does not", function()
	local ok = Rules.riding(glass(0.3), glass(0.2), "Liquid", "Foam")
	expect(ok)
	local behind = glass(0.2)
	behind.parts[2] = part("Foam", { 0, 0.32, 0 }, { 0.1, 0.02, 0.1 })
	expect(not (Rules.riding(glass(0.3), behind, "Liquid", "Foam")))
	expect(not (Rules.riding(glass(0.3), glass(0.3), "Liquid", "Foam")), "the top did not fall")
	local lifted = glass(0.2)
	lifted.parts[1].rel[2] += 0.05
	expect(not (Rules.riding(glass(0.3), lifted, "Liquid", "Foam")), "the bottom moved")
end)

test("a colour change is any channel moving", function()
	local a = snap("raw", { part("Sear", { 0, 0, 0 }, { 1, 1, 1 }, { colour = { 0.5, 0.2, 0.2 } }) })
	local b = snap("raw", { part("Sear", { 0, 0, 0 }, { 1, 1, 1 }, { colour = { 0.5, 0.2, 0.3 } }) })
	expect((Rules.colourChanged(a, b, "Sear")))
	expect(not (Rules.colourChanged(a, a, "Sear")))
	expect(not (Rules.colourChanged(a, b, "Missing")))
end)

test("mesh parts are counted by class", function()
	local s =
		snap("full", { part("A", { 0, 0, 0 }, { 1, 1, 1 }), part("B", { 0, 0, 0 }, { 1, 1, 1 }, { class = "Part" }) })
	expect(Rules.meshParts(s) == 1)
end)

test("parts are found by role, shown or not", function()
	local s = snap("raw", {
		part("A", { 0, 0, 0 }, { 1, 1, 1 }, { role = "sear", tr = 1 }),
		part("B", { 0, 0, 0 }, { 1, 1, 1 }, { role = "tone" }),
		part("C", { 0, 0, 0 }, { 1, 1, 1 }, { role = "sear" }),
	})
	expect(#Rules.byRole(s, "sear") == 2 and #Rules.byRole(s, "tone") == 1 and #Rules.byRole(s, "fat") == 0)
end)

test("a client's reply is read by type, with empty values for what is missing", function()
	local wire: { any } = {
		{
			name = "Liquid",
			class = "MeshPart",
			size = { 1, 2, 3 },
			half = { 0.5, 1, 1.5 },
			rel = { 0, 1, 0 },
			axis = { 1, 0, 0 },
			tr = 0,
			full = 2,
			vessel = false,
			colour = { 0.1, 0.2, 0.3 },
		},
		{ name = "Bare" },
		"not a part",
	}
	local snapped = Rules.snapOf({
		found = true,
		item = "beer_glass",
		stage = "fill3",
		settled = true,
		plain = 2,
		parts = wire,
	})
	expect(snapped.found and snapped.item == "beer_glass" and snapped.stage == "fill3" and snapped.plain == 2)
	expect(#snapped.parts == 2, "a non-table part is dropped")
	expect(snapped.parts[1].size[3] == 3 and snapped.parts[1].full == 2 and snapped.parts[1].colour ~= nil)
	expect(snapped.parts[2].size[1] == 0 and snapped.parts[2].colour == nil and snapped.parts[2].stages == nil)
	local empty = Rules.snapOf({})
	expect(not empty.found and #empty.parts == 0 and empty.item == nil)
end)

test("a gui reply counts the enabled surfaces that show words", function()
	local gui = Rules.guiOf({
		found = true,
		surfaces = { { enabled = true, texts = 3 }, { enabled = true, texts = 0 }, { enabled = false, texts = 5 } },
	})
	expect(gui.found and gui.drawn == 1)
	expect(Rules.guiOf({}).drawn == 0 and not Rules.guiOf({}).found)
end)

test("an order reply is read by type: sent, answered and taken each on its own", function()
	local taken = Rules.orderOf({ sent = true, answered = true, taken = true })
	expect(taken.sent and taken.answered and taken.taken and taken.why == nil)
	local refused = Rules.orderOf({ sent = true, answered = true, taken = false })
	expect(refused.answered and not refused.taken)
	local silent = Rules.orderOf({ sent = true, answered = false, taken = "yes", why = "late" })
	expect(silent.sent and not silent.answered and not silent.taken and silent.why == "late")
	local empty = Rules.orderOf({})
	expect(not empty.sent and not empty.answered and not empty.taken)
end)

test("a table fits only with a grill, no one else seated and a seat to take", function()
	expect(Rules.tableFits({ key = "A", grill = true, others = 0, free = 4 }))
	expect(
		not Rules.tableFits({ key = "Cart_Lounge", grill = false, others = 0, free = 4 }),
		"a cart has no grill Part"
	)
	expect(not Rules.tableFits({ key = "A", grill = true, others = 1, free = 3 }), "another diner is seated")
	expect(not Rules.tableFits({ key = "A", grill = true, others = 0, free = 0 }), "no seat to take")
end)

test("the table chosen is the first fitting key in key order, whatever the order seen", function()
	local seen: { Rules.TableFacts } = {
		{ key = "Cart_Lounge", grill = false, others = 0, free = 2 },
		{ key = "GrillTable_223.5_57", grill = true, others = 2, free = 2 },
		{ key = "TerraceGrill_162_124", grill = true, others = 0, free = 4 },
		{ key = "Communal_2", grill = true, others = 0, free = 6 },
		{ key = "GrillTable_118_44", grill = true, others = 0, free = 4 },
	}
	expect(Rules.tableChoice(seen) == "Communal_2")
	local reversed: { Rules.TableFacts } = {}
	for i = #seen, 1, -1 do
		table.insert(reversed, seen[i])
	end
	expect(Rules.tableChoice(reversed) == "Communal_2", "the same table from the other order")
	expect(Rules.tableChoice({ seen[1], seen[2] }) == nil, "a cart and a table with diners: none fits")
	expect(Rules.tableChoice({}) == nil)
end)

test("the nearest of some distances is the first smallest, none for an empty list", function()
	expect(Rules.nearestIndex({ 9, 2.5, 7 }) == 2)
	expect(Rules.nearestIndex({ 4, 4, 5 }) == 1, "the first on a tie")
	expect(Rules.nearestIndex({}) == nil)
end)

test("an entry lies at the middle to the grill, or nearer the seat when the middle is out of reach", function()
	local limit = 6
	expect(Rules.layShare(5, limit) == Names.Lay.Middle, "a grill 5 studs off: the middle")
	expect(Rules.layShare(12, limit) == Names.Lay.Middle, "the middle is exactly at the limit")
	local share = Rules.layShare(30, limit)
	expect(share < Names.Lay.Middle and Rules.near(30 * share, limit, 1e-9), "a far grill: the limit from the seat")
	expect(Rules.layShare(0, limit) == 0, "no distance to cover")
end)

test("a refused pick's note gives the distance, the reach and the seating", function()
	local far = Rules.reachNote(14.25, 12, true)
	expect(string.find(far, "14.2 studs", 1, true) ~= nil or string.find(far, "14.3 studs", 1, true) ~= nil, far)
	expect(string.find(far, "12.0", 1, true) ~= nil and string.find(far, "is seated", 1, true) ~= nil, far)
	local lost = Rules.reachNote(nil, 12, false)
	expect(
		string.find(lost, "unknown distance", 1, true) ~= nil and string.find(lost, "not seated", 1, true) ~= nil,
		lost
	)
end)

local function spot(id: string, kind: string, away: number, room: number): Rules.SpotFact
	return { id = id, kind = kind, away = away, room = room }
end

test("a put back tries the spots that take the item and have room, nearest first, a tie to the lower id", function()
	local facts = {
		spot("Drink_1", "Drink", 1, 0),
		spot("Stand_2", "Stand", 3, 8),
		spot("Plate_1", "Plate", 0.5, 1),
		spot("Stand_1", "Stand", 3, 8),
		spot("Ledge", "Ledge", 2, 4),
	}
	local order = Rules.spotOrder(facts, { Drink = true, Stand = true, Ledge = true })
	local ids = {}
	for _, fact in order do
		table.insert(ids, fact.id)
	end
	expect(table.concat(ids, ",") == "Ledge,Stand_1,Stand_2", table.concat(ids, ","))
	expect(#Rules.spotOrder(facts, {}) == 0, "no kind takes it: none")
end)

test(
	"a put back's evidence says each kind that takes the item and how many of its spots were full, absent or refused",
	function()
		local facts = {
			spot("Drink_1", "Drink", 1, 0),
			spot("Drink_2", "Drink", 2, 0),
			spot("Ledge_1", "Ledge", 2, 4),
			spot("Ledge_2", "Ledge", 3, 4),
			spot("Plate_1", "Plate", 0.5, 1),
		}
		local text = Rules.spotTally(
			facts,
			{ Drink = true, Stand = true, Ledge = true },
			{ Ledge_1 = "Reach", Ledge_2 = "Gone" }
		)
		expect(text == "Drink 2 full, Ledge 2 refused: Reach, Stand none", text)
		expect(Rules.spotTally(facts, {}, {}) == "no spot kind takes the held item")
		expect(Rules.spotTally(facts, { Ledge = true }, {}) == "Ledge 2 untried")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
