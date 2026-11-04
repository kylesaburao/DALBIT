--!strict
-- Offline tests for the VIP dance inlay's tile numbers (studio/club/client/InlayTiles.luau) on the real Plan: each tile
-- of the Build's grid numbered from its world position as Club.vipDanceFloor makes it (tile k's centre in column
-- (k - 1) // rows and row (k - 1) % rows, the centres studio/club/tests/show/eclipse_room.luau checks against
-- Club.vipDanceFloor itself), in any order and with tiles missing, and points off the grid none. Run from the repo root:
--     luau studio/club/tests/inlaytiles.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local InlayTiles = require("../client/InlayTiles")
local Plan = require("../../build/Plan")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local RECT, CELL, TILES = Plan.CLUB_VIP_DANCE, Plan.VIP_DANCE_TILE, Plan.VIP_DANCE_TILES
local COUNT = TILES[1] * TILES[2]

type Tile = { k: number, x: number, z: number }

-- the Build's tile k: its centre in world X and Z (plan x is world X, plan y world -Z)
local function built(k: number): Tile
	local column, row = (k - 1) // TILES[2], (k - 1) % TILES[2]
	return { k = k, x = RECT[1] + (column + 0.5) * CELL, z = -(RECT[2] + (row + 0.5) * CELL) }
end

-- each tile's number from its position, in the given order
local function numbersOf(tiles: { Tile }): { number? }
	local out: { number? } = {}
	for n, t in tiles do
		out[n] = InlayTiles.index(Plan, t.x, t.z)
	end
	return out
end

test("each tile of the Build's grid, in the Build's order, takes its own number", function()
	assert(COUNT > 1, "Plan's inlay has more than one tile")
	for k = 1, COUNT do
		local t = built(k)
		eq(InlayTiles.index(Plan, t.x, t.z), k, "tile " .. k)
	end
end)

test("the corners: the low corner first, a column's rows before the next column, the high corner last", function()
	local function at(column: number, row: number): number?
		return InlayTiles.index(Plan, RECT[1] + (column + 0.5) * CELL, -(RECT[2] + (row + 0.5) * CELL))
	end
	eq(at(0, 0), 1, "column 0 row 0")
	eq(at(0, 1), 2, "column 0 row 1")
	eq(at(1, 0), TILES[2] + 1, "column 1 row 0")
	eq(at(TILES[1] - 1, TILES[2] - 1), COUNT, "the last column's last row")
end)

test("in a shuffled order and with one missing, every tile keeps the Build's number", function()
	-- the children in reverse, then the middle one dropped (streamed out)
	local tiles: { Tile } = {}
	for k = COUNT, 1, -1 do
		table.insert(tiles, built(k))
	end
	local gone = (COUNT + 1) // 2
	table.remove(tiles, COUNT - gone + 1)
	local numbers = numbersOf(tiles)
	eq(#numbers, COUNT - 1, "tiles numbered")
	for n, t in tiles do
		eq(numbers[n], t.k, "child " .. n)
		assert(t.k ~= gone, "the dropped tile is still listed")
	end
end)

test("a point anywhere in a tile's cell is that tile; a point off the grid is none", function()
	local near = CELL / 4
	for k = 1, COUNT do
		local t = built(k)
		eq(InlayTiles.index(Plan, t.x - near, t.z + near), k, "tile " .. k .. " off its centre")
	end
	local low, high = built(1), built(COUNT)
	eq(InlayTiles.index(Plan, low.x - CELL, low.z), nil, "west of the grid")
	eq(InlayTiles.index(Plan, high.x + CELL, high.z), nil, "east of the grid")
	eq(InlayTiles.index(Plan, low.x, low.z + CELL), nil, "south of the grid (world +Z)")
	eq(InlayTiles.index(Plan, high.x, high.z - CELL), nil, "north of the grid (world -Z)")
	-- plan y read as world +Z (the sign the other way) lands off the grid
	eq(InlayTiles.index(Plan, low.x, -low.z), nil, "plan y as world +Z")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("inlaytiles: failed: " .. table.concat(failed, "; "))
end
