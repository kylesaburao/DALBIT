--!strict
-- ProfileMeshRules: the pure part of building a cosmetic from its meshes (CatalogueMeshes) in place of its parts version:
-- where each mesh stands and how big it is in the item's frame and unit, and which fx and finish it carries. No Roblox
-- API: values are passed in, so tests/mesh_rules.luau drives it offline.
--
--   ProfileMeshRules.place(meshes, pieces, unit) -> ({ Placed }?, string?)
--       meshes: CatalogueMeshes' list for the item; pieces: the parts version's pieces (ProfileParts.pieces, in the same
--       unit); unit: the item's unit in studs. One Placed per mesh, in order:
--         size, centre  the mesh's box and middle times unit (studs, the item's frame); no centre for a liquid mesh
--         finish        a glow mesh's glow finish, else the mesh's own finish (a liquid's), else nil (maps dress it)
--         fx, fxTo      a glow mesh's fx and drift target: the first piece of the parts version with the glow's
--                       finish that has an fx (ProfileFxClient tints the mesh as it tints that piece)
--         liquidAt      a liquid mesh's index in `pieces`: the first liquid piece, whose size and cframe the mesh takes
--         turn          the mesh part's rotation in its own frame (9 numbers by row): FoodMeshes.Turn, Roblox's import
--                       turn (an uploaded file's geometry shows 180 degrees about the mesh's own y, x and z reversed), so
--                       the part stands at CFrame.new(centre) * turn, a liquid at its liquid piece's cframe * turn, and
--                       the two cancel: the mesh shows as exported. The turn is about the box's centre, so the box's
--                       size and the room it takes are the unturned box's
--       nil and the reason when a liquid mesh finds no liquid piece (the item stays parts).
--   ProfileMeshRules.scaled(v, unit) -> Vec
-- Types: Vec, Piece, Placed.
-- Values: FoodMeshes.Turn (the table meshes' generated module exports the turn its generator writes; the cosmetics
-- share the exporter and the import, so this reads that one value).
-- Owner: the profile (mb1). Used by ProfileParts. Offline test: tests/mesh_rules.luau.
local CatalogueMeshes = require("./CatalogueMeshes")
local FoodMeshes = require("../DalbitFood/FoodMeshes")

local ProfileMeshRules = {}

type Mesh = CatalogueMeshes.Mesh
export type Vec = CatalogueMeshes.Vec
export type Piece = { finish: string?, fx: string?, fxTo: string?, liquid: boolean? }
export type Placed = {
	size: Vec,
	centre: Vec?,
	finish: string?,
	fx: string?,
	fxTo: string?,
	liquidAt: number?,
	turn: { number },
}

function ProfileMeshRules.scaled(v: Vec, unit: number): Vec
	return { x = v.x * unit, y = v.y * unit, z = v.z * unit }
end

local function liquidIndex(pieces: { Piece }): number?
	for i, p in pieces do
		if p.liquid == true then
			return i
		end
	end
	return nil
end

local function fxPiece(pieces: { Piece }, glow: string): Piece?
	for _, p in pieces do
		if p.finish == glow and p.fx ~= nil then
			return p
		end
	end
	return nil
end

local function placeOne(m: Mesh, pieces: { Piece }, unit: number): (Placed?, string?)
	local placed: Placed = { size = ProfileMeshRules.scaled(m.size, unit), turn = FoodMeshes.Turn }
	if m.liquid == true then
		local at = liquidIndex(pieces)
		if at == nil then
			return nil, m.name .. " is a liquid mesh but the parts version has no liquid piece"
		end
		placed.liquidAt = at
		placed.finish = m.finish
		return placed, nil
	end
	if m.centre ~= nil then
		placed.centre = ProfileMeshRules.scaled(m.centre, unit)
	end
	if m.glow ~= nil then
		placed.finish = m.glow
		local piece = fxPiece(pieces, m.glow)
		if piece ~= nil then
			placed.fx, placed.fxTo = piece.fx, piece.fxTo
		end
	else
		placed.finish = m.finish
	end
	return placed, nil
end

function ProfileMeshRules.place(meshes: { Mesh }, pieces: { Piece }, unit: number): ({ Placed }?, string?)
	local out: { Placed } = {}
	for _, m in meshes do
		local placed, reason = placeOne(m, pieces, unit)
		if placed == nil then
			return nil, reason
		end
		table.insert(out, placed)
	end
	return out, nil
end

return table.freeze(ProfileMeshRules)
