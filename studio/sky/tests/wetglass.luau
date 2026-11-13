--!strict
-- Offline tests for the wet glass (brief 66 answer 21.15: the pure module studio/sky/client/WetGlass.luau).
-- Run from the repo root:
--     luau studio/sky/tests/wetglass.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The grid is the
-- tests' own, not WeatherConfig.Mask's: a negative, fractional origin, more tiles along X than Z, so a swapped axis or
-- a wrong tile index shows. Scenes are heightAt functions written here: open street, an overhang, the wall of a taller
-- building and a roof pane.
local SkyMaskGrid = require("../client/SkyMaskGrid")
local WetGlass = require("../client/WetGlass")

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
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

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, tol: number, what: string)
	if math.abs(actual - expected) > tol then
		error(
			string.format(
				"%s: expected %s within %s, got %s",
				what,
				tostring(expected),
				tostring(tol),
				tostring(actual)
			),
			2
		)
	end
end

local function raises(fn: () -> (), what: string)
	if pcall(fn) then
		error(what .. ": expected an error", 2)
	end
end

-- the tests' grid: 3 by 2 tiles of 4 cells of 5 studs, so a tile is 20 studs
local OX, OZ, CELL, TILE, TILES_X, TILES_Z, BASE = -30.5, -10.25, 5, 4, 3, 2, -8
local SIDE = CELL * TILE
local H = SkyMaskGrid.header(OX, OZ, CELL, TILE, TILES_X, TILES_Z, BASE, 0.25, "wet")

-- the encoding's precision, as the header states it (POS_STEP, Y_STEP, SIZE_STEP and a heading step), with slack
local POS_TOL, Y_TOL, SIZE_TOL, DIR_TOL = 1 / 128 + 1e-9, 1 / 16 + 1e-9, 1 / 32 + 1e-9, 1e-4

-- an upright pane at (x, y, z), yawed by yaw radians about Y (CFrame.Angles(0, yaw, 0)'s rotation), w wide, t tall
-- and d thick, as CFrame:GetComponents gives it
local function pane(x: number, y: number, z: number, yaw: number): { number }
	local c, s = math.cos(yaw), math.sin(yaw)
	return { x, y, z, c, 0, s, 0, 1, 0, -s, 0, c }
end

local OPEN = function(_x: number, _z: number): number?
	return 0 -- the street, below every pane here
end

local function face(cx: number, cy: number, cz: number, heading: number, w: number, t: number): WetGlass.Face
	local nx, nz = math.cos(heading), math.sin(heading)
	return {
		center = { x = cx, y = cy, z = cz },
		right = { x = nz, y = 0, z = -nx },
		normal = { x = nx, y = 0, z = nz },
		width = w,
		height = t,
	}
end

local function sameFace(a: WetGlass.Face, b: WetGlass.Face, what: string)
	near(a.center.x, b.center.x, POS_TOL, what .. " centre x")
	near(a.center.y, b.center.y, Y_TOL, what .. " centre y")
	near(a.center.z, b.center.z, POS_TOL, what .. " centre z")
	near(a.normal.x, b.normal.x, DIR_TOL, what .. " normal x")
	near(a.normal.z, b.normal.z, DIR_TOL, what .. " normal z")
	near(a.right.x, b.right.x, DIR_TOL, what .. " right x")
	near(a.right.z, b.right.z, DIR_TOL, what .. " right z")
	near(a.width, b.width, SIZE_TOL, what .. " width")
	near(a.height, b.height, SIZE_TOL, what .. " height")
end

test("facesOf: a pane over open street is wet on both faces, its faces on the glass", function()
	local faces = WetGlass.facesOf(pane(2, 5, 3, 0), { x = 10, y = 8, z = 0.5 }, OPEN)
	eq(#faces, 2, "faces")
	local plus, minus = faces[1], faces[2]
	eq(plus.normal.z, 1, "the first face looks along +Z")
	eq(minus.normal.z, -1, "the second along -Z")
	eq(plus.center.z, 3.25, "the +Z face on the glass")
	eq(minus.center.z, 2.75, "the -Z face on the glass")
	eq(plus.width, 10, "width along the horizontal edge")
	eq(plus.height, 8, "height along the upright edge")
	-- a viewer at +Z facing -Z has +X on their right
	eq(plus.right.x, 1, "right of the +Z face")
	eq(minus.right.x, -1, "right of the -Z face")
end)

test("facesOf: a face under an overhang is dry, the other face open", function()
	-- a slab at Y 20 over z > 3.5 (the +Z side, past the 1-stud read point)
	local overhang = function(_x: number, z: number): number?
		return if z > 3.5 then 20 else 0
	end
	local faces = WetGlass.facesOf(pane(2, 5, 3, 0), { x = 10, y = 8, z = 0.5 }, overhang)
	eq(#faces, 1, "one face wet")
	eq(faces[1].normal.z, -1, "the open -Z face")
end)

test("facesOf: a face whose outside is a taller building's wall is dry", function()
	-- a taller building whose wall starts 1 stud out on the -X side: the read point lands on its roof at 60
	local tower = function(x: number, _z: number): number?
		return if x < 0 then 60 else 0
	end
	-- a pane turned a quarter turn, so its broad faces look along X; its -X face is 0.25 from x = 1
	local faces = WetGlass.facesOf(pane(1, 5, 0, math.pi / 2), { x = 10, y = 8, z = 0.5 }, tower)
	eq(#faces, 1, "one face wet")
	near(faces[1].normal.x, 1, DIR_TOL, "the open +X face")
end)

test("facesOf: the read is at the face's top centre, at or below counts open", function()
	-- the top centre is at Y 9; a surface exactly at 9 there is open, a hair above it covers
	local at = function(y: number): (number, number) -> number?
		return function(_x: number, _z: number): number?
			return y
		end
	end
	eq(#WetGlass.facesOf(pane(2, 5, 3, 0), { x = 10, y = 8, z = 0.5 }, at(9)), 2, "at the top: open")
	eq(#WetGlass.facesOf(pane(2, 5, 3, 0), { x = 10, y = 8, z = 0.5 }, at(9.01)), 0, "above the top: covered")
end)

test("facesOf: a roof pane is skipped, a pane leaning 45 degrees counts, past 45 not", function()
	eq(#WetGlass.facesOf(pane(2, 5, 3, 0), { x = 10, y = 0.5, z = 10 }, OPEN), 0, "a flat roof pane")
	-- thinnest axis Z tilted about X by a: the axis's Y is sin(a)
	local function tilted(a: number): { number }
		local c, s = math.cos(a), math.sin(a)
		return { 0, 5, 0, 1, 0, 0, 0, c, -s, 0, s, c }
	end
	eq(#WetGlass.facesOf(tilted(math.rad(44)), { x = 10, y = 8, z = 0.5 }, OPEN), 2, "44 degrees: vertical enough")
	eq(#WetGlass.facesOf(tilted(math.rad(46)), { x = 10, y = 8, z = 0.5 }, OPEN), 0, "46 degrees: a roof")
end)

test("facesOf: a yawed pane's normal and right are horizontal units", function()
	local yaw = math.rad(31)
	local faces = WetGlass.facesOf(pane(0, 5, 0, yaw), { x = 6, y = 4, z = 0.2 }, OPEN)
	eq(#faces, 2, "faces")
	local n, r = faces[1].normal, faces[1].right
	near(n.x * n.x + n.z * n.z, 1, 1e-9, "normal is a unit")
	near(n.x * r.x + n.z * r.z, 0, 1e-9, "right is across the normal")
	near(n.x, math.sin(yaw), 1e-9, "normal x is the Z axis's")
	near(n.z, math.cos(yaw), 1e-9, "normal z is the Z axis's")
end)

-- faces across the grid: two in tile (0, 0), one in (1, 0) on its low border, one in (2, 1), one outside
local FACES = {
	face(-25.3, 4.6, -5.1, 0.3, 7.25, 3.5),
	face(-12.7, -7.9, 9.6, 4.0, 1.5, 12),
	face(OX + SIDE, 30.125, OZ, math.pi, 40.3, 2.2),
	face(OX + 2.5 * SIDE, 100.4, OZ + 1.9 * SIDE, 5.5, 0.4, 0.6),
	face(OX - 1, 0, 0, 0, 1, 1),
}

test("encode and decode: buckets by tile, round trip within the steps, outside dropped", function()
	local glass, dropped = WetGlass.encode(H, FACES)
	eq(dropped, 1, "one face outside the grid")
	local indices = {}
	for index in glass do
		table.insert(indices, index)
	end
	table.sort(indices)
	eq(table.concat(indices, ","), "1,2,6", "buckets at tiles (0,0), (1,0) and (2,1)")
	eq(WetGlass.count(glass[1]), 2, "two faces in tile (0, 0)")
	eq(WetGlass.count(glass[2]), 1, "one in (1, 0)")
	local first = WetGlass.decodeTile(H, 1, glass[1])
	eq(#first, 2, "decoded")
	-- sorted bytewise: the lower X step first
	sameFace(first[1], FACES[1], "face 1")
	sameFace(first[2], FACES[2], "face 2")
	sameFace(WetGlass.decodeTile(H, 2, glass[2])[1], FACES[3], "face 3 on the border")
	sameFace(WetGlass.decodeTile(H, 6, glass[6])[1], FACES[4], "face 4")
end)

test("encode is canonical: order doesn't matter", function()
	local a = WetGlass.encode(H, { FACES[1], FACES[2] })
	local b = WetGlass.encode(H, { FACES[2], FACES[1] })
	eq(a[1], b[1], "same string")
end)

test("encode raises on a face that doesn't fit", function()
	raises(function()
		WetGlass.encode(H, { face(-25, BASE - 1, -5, 0, 1, 1) })
	end, "below Base")
	raises(function()
		WetGlass.encode(H, { face(-25, 0, -5, 0, 5000, 1) })
	end, "wider than the steps reach")
end)

test("decodeTile raises on a length that isn't whole faces", function()
	raises(function()
		WetGlass.decodeTile(H, 1, SkyMaskGrid.base64Encode(buffer.create(5)))
	end, "5 bytes")
end)

test("near: radius and cap across tile borders, nearest first", function()
	-- a row of faces 3 studs apart along X at z = 0, across the border between tiles 0 and 1 (x = -10.5)
	local row = {}
	for i = 0, 6 do
		table.insert(row, face(-19.5 + 3 * i, 2, 0, 0, 1, 1))
	end
	local glass = WetGlass.encode(H, row)
	local g = WetGlass.new(H, glass)
	-- standing at x = -10.5 on the border: faces at -10.5 (0), -13.5 and -7.5 (3), -16.5 and -4.5 (6), ...
	local all = WetGlass.near(g, -10.5, 2, 0, 6.5, 10)
	eq(#all, 5, "five within 6.5")
	near(all[1].center.x, -10.5, POS_TOL, "the nearest first")
	near(math.abs(all[5].center.x + 10.5), 6, POS_TOL, "the farthest last")
	local capped = WetGlass.near(g, -10.5, 2, 0, 6.5, 3)
	eq(#capped, 3, "cap 3")
	near(math.abs(capped[3].center.x + 10.5), 3, POS_TOL, "the cap keeps the nearest")
	eq(#WetGlass.near(g, -10.5, 50, 0, 6.5, 10), 0, "height counts: nothing within 6.5 of y 50")
	eq(#WetGlass.near(g, 100, 2, 100, 5, 10), 0, "outside the grid: nothing")
end)

test("near: only the tiles that overlap the radius are decoded", function()
	local glass = WetGlass.encode(H, FACES)
	local g = WetGlass.new(H, glass)
	WetGlass.near(g, -25, 4, -5, 1, 10)
	eq(g.decoded[1] ~= nil, true, "tile (0, 0) decoded")
	eq(g.decoded[2], nil, "tile (1, 0) not decoded")
	eq(g.decoded[6], nil, "tile (2, 1) not decoded")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("wetglass: " .. table.concat(failed, ", "))
end
