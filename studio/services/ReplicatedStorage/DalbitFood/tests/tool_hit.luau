--!strict
-- Offline tests for the hand client's tool reads (ReplicatedStorage/DalbitFood/ToolHit.luau): a Tool's attributes as
-- the tool out, the spot under the cursor, a table's own spots on foot, a held-out glass to pour into or mix with, and
-- the hit ToolIntent judges, a bottle tool's pour into a glass on your table included (brief 37 T9; answers 13, 18, 63,
-- 73, 93, 147, 151).
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/tool_hit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Hand = require("../Hand")
local Spots = require("../Spots")
local ToolHit = require("../ToolHit")
local ToolIntent = require("../ToolIntent")

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local err = ""
	local ok = xpcall(fn, function(e: any)
		err = tostring(e)
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. err)
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local I, K = Hand.ITEM, Spots.KIND
local SOMAEK_FROM = { Soju = true }
local BEER = "Beer"
local RADIUS = 0.5

local function spot(id: string, kind: Spots.Kind, x: number, z: number): Spots.Spot
	return { id = id, kind = kind, centre = { x = x, z = z }, size = { x = 1, z = 1 }, capacity = 2 }
end
local PLATE = spot("plate", K.Plate, 0, 0)
local SCRAP = spot("scrap", K.Scrap, 3, 0)

local function view(): ToolHit.View
	return {
		ownTable = false,
		spots = {},
		standing = {},
		radius = RADIUS,
		beerItem = BEER,
	}
end

test("a Tool's attributes make the tool out; a gear or a strip's is none", function()
	local t = ToolHit.tool({ kind = I.Piece, empty = nil, fill = nil, item = "Samgyeopsal" }, SOMAEK_FROM)
	assert(t ~= nil, "a piece is a tool")
	eq(t.kind, I.Piece)
	eq(t.empty, false)
	eq(t.fullShot, false)
	eq(ToolHit.tool({ kind = I.Strip, empty = nil, fill = nil, item = nil }, SOMAEK_FROM), nil, "a strip")
	eq(ToolHit.tool({ kind = nil, empty = nil, fill = nil, item = nil }, SOMAEK_FROM), nil, "gear")
	eq(ToolHit.tool({ kind = 3, empty = nil, fill = nil, item = nil }, SOMAEK_FROM), nil, "a bad kind")
end)

test("a full soju shot is a full shot; a sipped, empty or beer glass is not (answer 63)", function()
	local function shot(fill: number, empty: boolean, id: string): boolean
		local t = ToolHit.tool({ kind = I.Glass, empty = empty, fill = fill, item = id }, SOMAEK_FROM)
		return t ~= nil and t.fullShot
	end
	eq(shot(ToolHit.FULL, false, "Soju"), true, "full")
	eq(shot(ToolHit.FULL / 2, false, "Soju"), false, "sipped")
	eq(shot(ToolHit.FULL, true, "Soju"), false, "empty")
	eq(shot(ToolHit.FULL, false, BEER), false, "beer")
end)

test("the spot at a point: any kind, the nearest landing within the radius", function()
	local spots = { PLATE, SCRAP }
	eq(ToolHit.spotAt(spots, { x = 0.2, z = 0 }, RADIUS), PLATE, "on the plate")
	eq(ToolHit.spotAt(spots, { x = 2.9, z = 0 }, RADIUS), SCRAP, "on the scrap dish")
	eq(ToolHit.spotAt(spots, { x = 1.5, z = 0 }, RADIUS), nil, "between")
end)

test("on foot only the table under the cursor's spots count, and an act sends its own spot id", function()
	local a, b = spot(Hand.ref("A", "p1"), K.Plate, 0, 0), spot(Hand.ref("B", "p1"), K.Plate, 9, 0)
	local spotKey = { [a.id] = "A", [b.id] = "B" }
	local mine = ToolHit.forTable({ a, b }, spotKey, "B")
	eq(#mine, 1)
	eq(mine[1], b)
	eq(ToolHit.wireSpot(b, { [b.id] = "p1" }), "p1", "on foot")
	eq(ToolHit.wireSpot(PLATE, nil), PLATE.id, "seated")
	eq(ToolHit.wireSpot(nil, nil), nil, "none")
end)

test("on foot the bare top between spots is on the table: inside its extent (answers 18, 104)", function()
	eq(ToolHit.inExtent(0, 0, 4, 2), true, "the centre")
	eq(ToolHit.inExtent(1.9, -0.9, 4, 2), true, "near a corner")
	eq(ToolHit.inExtent(2.1, 0, 4, 2), false, "past the long side")
	eq(ToolHit.inExtent(0, 1.1, 4, 2), false, "past the short side")
end)

test("a bottle pours into the glass that matches it (answers 93, 151)", function()
	eq(ToolHit.pours(I.Water, I.Cup), true)
	eq(ToolHit.pours(I.Water, I.Glass), false)
	eq(ToolHit.pours(I.Bottle, I.Glass), true)
	eq(ToolHit.pours(I.Bottle, I.Cup), false)
	eq(ToolHit.pours(nil, I.Glass), false)
end)

test("the glass under the cursor is one a bottle tool pours into, on your table (answer 151)", function()
	local v = view()
	v.ownTable, v.key, v.at = true, "booth", { x = 0, z = 0 }
	v.pick = { key = "T1", id = "g1", kind = I.Glass :: string?, x = 0, z = 0, top = 0, radius = 0.1, ownPlate = false }
	v.bottleKind = I.Bottle
	local h = ToolHit.hit(v)
	eq(h.itemPours, true)
	local held: ToolIntent.Held =
		{ tool = { kind = I.Bottle :: string, empty = false, fullShot = false }, bottle = false, busy = false }
	local i = ToolIntent.press(held, h, ToolIntent.INPUT.Click)
	eq(i.intent, ToolIntent.INTENT.Pour)
	eq(i.id, "g1")
	eq(i.key, "T1", "pour addresses the picked TABLE folder")
	eq(h.key, "booth", "spot landings still address the local top")
	v.bottleKind = I.Glass
	eq(ToolHit.hit(v).itemPours, false, "a glass tool pours into nothing")
	v.bottleKind = nil
	eq(ToolHit.hit(v).itemPours, false, "nothing in hand")
end)

test("a diner holding out a beer glass is a pour target and a somaek glass (answers 13, 63)", function()
	local v = view()
	v.dinerName, v.dinerKind, v.dinerItem, v.bottleKind = "Mina", I.Glass, BEER, I.Bottle
	local h = ToolHit.hit(v)
	eq(h.dinerName, "Mina")
	eq(h.pours, true)
	eq(h.beer, true)
	local held: ToolIntent.Held = { bottle = true, busy = false }
	eq(ToolIntent.press(held, h, ToolIntent.INPUT.Click).intent, ToolIntent.INTENT.Pour, "the water bottle pours")
	local tool: ToolIntent.Held =
		{ tool = { kind = I.Bottle :: string, empty = false, fullShot = false }, bottle = false, busy = false }
	eq(ToolIntent.press(tool, h, ToolIntent.INPUT.Click).intent, ToolIntent.INTENT.Pour, "a bottle tool pours")
	v.dinerKind = I.Piece
	eq(ToolHit.hit(v).dinerName, nil, "food held out is no glass")
end)

test(
	"over your table the hit carries its spots and the spot under the point; put back lands there (answers 18, 73)",
	function()
		local v = view()
		v.ownTable, v.key, v.spots, v.at = true, "T1", { PLATE, SCRAP }, { x = 0.1, z = 0 }
		local h = ToolHit.hit(v)
		eq(h.ownTable, true)
		eq(h.spot, PLATE)
		local held: ToolIntent.Held =
			{ tool = { kind = I.Piece :: string, empty = false, fullShot = false }, bottle = false, busy = false }
		local i = ToolIntent.press(held, h, ToolIntent.INPUT.Click)
		eq(i.intent, ToolIntent.INTENT.PutBack)
		eq(i.spot, PLATE)
		v.at = { x = 3, z = 0 }
		eq(
			ToolIntent.press(held, ToolHit.hit(v), ToolIntent.INPUT.Click).intent,
			ToolIntent.INTENT.Scrap,
			"the scrap dish"
		)
		v.ownTable = false
		eq(
			ToolIntent.press(held, ToolHit.hit(v), ToolIntent.INPUT.Click).intent,
			ToolIntent.INTENT.Use,
			"off the table"
		)
	end
)

test("numeric entry ids stay separate from a refilled drink's menu key for both mix targets", function()
	local shot = { Name = "Soju", Id = "41" }
	local glass = { Name = BEER, Id = "42" }
	local v = view()
	local function click(fill: number)
		local tool = ToolHit.tool({ kind = I.Glass, fill = fill, empty = false, item = shot.Name }, SOMAEK_FROM)
		return ToolIntent.press({ tool = tool, busy = false, bottle = false }, ToolHit.hit(v), ToolIntent.INPUT.Click)
	end
	v.ownTable, v.key = true, "booth"
	v.pick =
		{ key = "T1", id = glass.Id, kind = I.Glass :: string?, x = 0, z = 0, top = 0, radius = 0.1, ownPlate = false }
	v.pickItem = glass.Name
	local tableMix = click(ToolHit.FULL)
	eq(tableMix.intent, ToolIntent.INTENT.Mix)
	eq(tableMix.id, glass.Id)
	eq(tableMix.key, "T1", "mix addresses the picked TABLE folder")
	v.ownTable, v.pick, v.pickItem = false, nil, nil
	v.dinerName, v.dinerKind, v.dinerItem = "Mina", I.Glass, glass.Name
	local heldMix = click(ToolHit.FULL)
	eq(heldMix.intent, ToolIntent.INTENT.Mix)
	eq(heldMix.id, v.dinerName)
	eq(click(ToolHit.FULL / 2).intent == ToolIntent.INTENT.Mix, false, "sipped")
	shot.Name = BEER
	eq(click(ToolHit.FULL).intent == ToolIntent.INTENT.Mix, false, "refilled with beer")
	shot.Name = "Soju"
	glass.Name = "Somaek"
	v.dinerItem = glass.Name
	eq(click(ToolHit.FULL).intent == ToolIntent.INTENT.Mix, false, "stale beer")
end)

test("a beer glass on your table under a full shot mixes (answer 63)", function()
	local v = view()
	v.ownTable, v.key, v.spots = true, "T1", { PLATE }
	v.pick = { key = "T1", id = "g1", kind = I.Glass :: string?, x = 0, z = 0, top = 0, radius = 0.1, ownPlate = false }
	v.pickItem = BEER
	local h = ToolHit.hit(v)
	eq(h.item, "g1")
	eq(h.beer, true)
	local held: ToolIntent.Held =
		{ tool = { kind = I.Glass :: string, empty = false, fullShot = true }, bottle = false, busy = false }
	eq(ToolIntent.press(held, h, ToolIntent.INPUT.Click).intent, ToolIntent.INTENT.Mix)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_hit: " .. table.concat(failed, ", "))
end
