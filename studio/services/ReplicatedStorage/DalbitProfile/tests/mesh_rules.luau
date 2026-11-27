-- Offline test for the pure placement of an item's meshes, studio/services/ReplicatedStorage/DalbitProfile/
-- ProfileMeshRules.luau, on small fixtures (not today's ids). Each test names the failure it catches: a mesh's size or
-- centre not scaled by the item's unit (the same item at two units must differ exactly by their ratio, or a worn item
-- keeps its parts' size only on one rig); a liquid mesh given a centre (the house fill then moves it); a liquid mesh
-- with no liquid piece placed anyway (an item that cannot be filled would show); a glow mesh that loses its finish or
-- fx (it would stop drifting, or the tint would use the wrong colour); a glow taking the fx of a piece with another
-- finish; a plain mesh with a finish of its own losing it; a mesh (plain, glow or liquid) not carrying Roblox's import
-- turn, FoodMeshes.Turn (it would show turned 180 degrees about its own y), or carrying a turn that is not that half turn.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ProfileMeshRules = require("../ProfileMeshRules")
local FoodMeshes = require("../../DalbitFood/FoodMeshes")

local passed, failed = 0, {}
local function check(cond: boolean, msg: string)
	if cond then
		passed += 1
	else
		table.insert(failed, msg)
	end
end
local function test(name: string, fn: () -> ())
	local before = #failed
	fn()
	print(string.format("%s %s", #failed == before and "ok  " or "FAIL", name))
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

local MAPS = {}
local function plain(name: string): any
	return { name = name, maps = MAPS, want = {}, size = { x = 1, y = 2, z = 3 }, centre = { x = 0.5, y = -1, z = 0 } }
end

test("size and centre scale with the unit, at two units", function()
	local meshes = { plain("A") }
	local one = ProfileMeshRules.place(meshes, {}, 1) :: any
	local four = ProfileMeshRules.place(meshes, {}, 4) :: any
	check(near(one[1].size.y, 2) and near(one[1].centre.x, 0.5), "unit 1 leaves the item's numbers")
	check(near(four[1].size.x, 4) and near(four[1].size.z, 12), "size scales by the unit")
	check(near(four[1].centre.x, 2) and near(four[1].centre.y, -4), "centre scales by the unit")
end)

test("a liquid mesh has no centre and points at the first liquid piece", function()
	local liquid: any =
		{ name = "Fill", maps = MAPS, want = {}, size = { x = 1, y = 1, z = 1 }, liquid = true, finish = "Liquid" }
	local pieces = { { finish = "Gold" }, { finish = "Liquid", liquid = true }, { finish = "Liquid", liquid = true } }
	local placed = ProfileMeshRules.place({ liquid }, pieces, 2) :: any
	check(placed[1].centre == nil, "no centre")
	check(placed[1].liquidAt == 2, "the first liquid piece")
	check(placed[1].finish == "Liquid", "the liquid's finish")
end)

test("a liquid mesh with no liquid piece fails the whole item with a reason", function()
	local liquid: any = { name = "Fill", maps = MAPS, want = {}, size = { x = 1, y = 1, z = 1 }, liquid = true }
	local placed, reason = ProfileMeshRules.place({ plain("A"), liquid }, { { finish = "Gold" } }, 1)
	check(placed == nil, "not placed")
	check(reason ~= nil and string.find(reason, "Fill", 1, true) ~= nil, "the reason names the mesh")
end)

test("a glow mesh takes its glow finish and the fx of the piece with that finish", function()
	local glow: any = plain("G")
	glow.glow = "SilkTeal"
	local pieces = {
		{ finish = "SilkRoyal", fx = "Drift", fxTo = "SilkTeal" },
		{ finish = "SilkTeal", fx = "Drift", fxTo = "SilkRoyal" },
	}
	local placed = ProfileMeshRules.place({ glow }, pieces, 1) :: any
	check(placed[1].finish == "SilkTeal", "glow finish")
	check(placed[1].fx == "Drift" and placed[1].fxTo == "SilkRoyal", "the matching piece's fx, not the other's")
end)

test("a glow mesh whose finish has no fx piece carries none", function()
	local glow: any = plain("G")
	glow.glow = "VisorEdge"
	local placed = ProfileMeshRules.place({ glow }, { { finish = "VisorEdge" } }, 1) :: any
	check(placed[1].fx == nil and placed[1].fxTo == nil, "no fx")
	check(placed[1].finish == "VisorEdge", "still dressed in the glow finish")
end)

test("a plain mesh keeps its own finish, or none", function()
	local own: any = plain("F")
	own.finish = "Gold"
	local placed = ProfileMeshRules.place({ own, plain("N") }, {}, 1) :: any
	check(placed[1].finish == "Gold", "own finish kept")
	check(placed[2].finish == nil, "no finish: the maps dress it")
end)

-- a rotation of 9 numbers by row applied to a vector
local function turned(r: { number }, v: { number }): { number }
	return {
		r[1] * v[1] + r[2] * v[2] + r[3] * v[3],
		r[4] * v[1] + r[5] * v[2] + r[6] * v[3],
		r[7] * v[1] + r[8] * v[2] + r[9] * v[3],
	}
end

local function same(a: { number }, b: { number }): boolean
	return near(a[1], b[1]) and near(a[2], b[2]) and near(a[3], b[3])
end

test("every placed mesh, plain, glow or liquid, carries the import turn: x and z reversed, y kept", function()
	local glow: any = plain("G")
	glow.glow = "SilkTeal"
	local liquid: any = { name = "Fill", maps = MAPS, want = {}, size = { x = 1, y = 1, z = 1 }, liquid = true }
	local pieces = { { finish = "SilkTeal", fx = "Drift" }, { finish = "Liquid", liquid = true } }
	local placed = ProfileMeshRules.place({ plain("A"), glow, liquid }, pieces, 2) :: any
	check(#placed == 3, "all three placed")
	for i, at in placed do
		check(at.turn == FoodMeshes.Turn, `mesh {i}: the turn is FoodMeshes.Turn`)
		check(same(turned(at.turn, { 1, 0, 0 }), { -1, 0, 0 }), `mesh {i}: x reversed`)
		check(same(turned(at.turn, { 0, 1, 0 }), { 0, 1, 0 }), `mesh {i}: y kept`)
		check(same(turned(at.turn, { 0, 0, 1 }), { 0, 0, -1 }), `mesh {i}: z reversed`)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED:\n" .. table.concat(failed, "\n"))
end
