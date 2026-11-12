--!strict
-- The stadium's sliding-door leaves found by their tag, grouped by entrance (brief 65 answer 1; the leaf contract is
-- SeoulNames.StadiumDoors, mirrored in StadiumDoorNames). Pure Luau: a leaf and its pivots are opaque, read through the
-- caller's attribute reader, pivot test and position reader, so the offline test (studio/club/tests/stadiumdoors.luau)
-- drives it with mocks built to the contract. The door server (StadiumDoorState) and each client (StadiumDoorClient) keep
-- one registry each, fed by the tag's instance-added and instance-removed signals. Owns no module state.
--
--   StadiumDoorLeaves.read(get, asPivot) -> (Leaf?, string?)
--       -- one leaf's attributes (get(name) reads the attribute of that name): Entrance a non-empty string, Side one of
--       -- StadiumDoorNames.Side, Track one of StadiumDoorNames.Track, OpenPivot and ClosedPivot pivots (asPivot(v): v as a pivot, nil when it is none); nil
--       -- and the Reason (with the attribute's name) when one is missing or mistyped
--   StadiumDoorLeaves.new(position) -> Registry
--       -- an empty registry; position(pivot) -> Point is a pivot's world position
--   registry.add(leaf, data) -> string      -- the leaf's record (a leaf added again is moved to its new entrance); its
--                                           -- entrance's name
--   registry.remove(leaf) -> string?        -- the leaf gone; the name of the entrance it was in (nil: not held). An
--                                           -- entrance left with no leaves is gone too
--   registry.entrance(name) -> Entrance?    -- an entrance: its name, leaves (leaf -> Leaf), count and centre (the mean
--                                           -- of its leaves' closed pivots' positions)
--   registry.entrances() -> { [string]: Entrance } -- every entrance held now, by name (read only)
--   StadiumDoorLeaves.Reason.<r>            -- read's reasons: NoEntrance, BadSide, BadTrack, BadPivot
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumDoorLeaves. Mirror of studio/club/client/StadiumDoorLeaves.luau in
-- the project folder.
local Names = require("./StadiumDoorNames")

local ATTR = Names.Attr

local StadiumDoorLeaves = {}

export type Point = { x: number, y: number, z: number }
-- one leaf's record: its entrance, side, track and its open and closed pivots
export type Leaf<P> = { entrance: string, side: number, track: number, open: P, closed: P }
export type Entrance<L, P> = { name: string, leaves: { [L]: Leaf<P> }, count: number, centre: Point }
export type Registry<L, P> = {
	add: (leaf: L, data: Leaf<P>) -> string,
	remove: (leaf: L) -> string?,
	entrance: (name: string) -> Entrance<L, P>?,
	entrances: () -> { [string]: Entrance<L, P> },
}

local REASON = table.freeze({
	NoEntrance = "a leaf has no Entrance name: it does not move",
	BadSide = "a leaf's Side is not one of StadiumDoorNames.Side: it does not move",
	BadTrack = "a leaf's Track is not one of StadiumDoorNames.Track: it does not move",
	BadPivot = "a leaf's pivot attribute is not a CFrame: it does not move",
})
StadiumDoorLeaves.Reason = REASON

-- whether v is one of the values of names
local function oneOf(v: unknown, names: { [string]: number }): boolean
	for _, n in names do
		if v == n then
			return true
		end
	end
	return false
end

function StadiumDoorLeaves.read<P>(get: (name: string) -> unknown, asPivot: (v: unknown) -> P?): (Leaf<P>?, string?)
	local entrance = get(ATTR.Entrance)
	if type(entrance) ~= "string" or entrance == "" then
		return nil, REASON.NoEntrance
	end
	local side = get(ATTR.Side)
	if type(side) ~= "number" or not oneOf(side, Names.Side) then
		return nil, REASON.BadSide
	end
	local track = get(ATTR.Track)
	if type(track) ~= "number" or not oneOf(track, Names.Track) then
		return nil, REASON.BadTrack
	end
	local open = asPivot(get(ATTR.OpenPivot))
	if open == nil then
		return nil, REASON.BadPivot .. " (" .. ATTR.OpenPivot .. ")"
	end
	local closed = asPivot(get(ATTR.ClosedPivot))
	if closed == nil then
		return nil, REASON.BadPivot .. " (" .. ATTR.ClosedPivot .. ")"
	end
	return { entrance = entrance, side = side, track = track, open = open, closed = closed }, nil
end

function StadiumDoorLeaves.new<L, P>(position: (pivot: P) -> Point): Registry<L, P>
	local byName: { [string]: Entrance<L, P> } = {}
	local entranceOf: { [L]: string } = {}

	-- the entrance's centre again, from its leaves' closed pivots
	local function recentre(e: Entrance<L, P>)
		local x, y, z, n = 0, 0, 0, 0
		for _, data in e.leaves do
			local p = position(data.closed)
			x, y, z, n = x + p.x, y + p.y, z + p.z, n + 1
		end
		e.count = n
		if n > 0 then
			e.centre = { x = x / n, y = y / n, z = z / n }
		end
	end

	local function remove(leaf: L): string?
		local name = entranceOf[leaf]
		if name == nil then
			return nil
		end
		entranceOf[leaf] = nil
		local e = byName[name]
		e.leaves[leaf] = nil
		recentre(e)
		if e.count == 0 then
			byName[name] = nil
		end
		return name
	end

	local function add(leaf: L, data: Leaf<P>): string
		remove(leaf)
		local name = data.entrance
		local e = byName[name]
		if e == nil then
			e = { name = name, leaves = {}, count = 0, centre = position(data.closed) }
			byName[name] = e
		end
		e.leaves[leaf] = data
		entranceOf[leaf] = name
		recentre(e)
		return name
	end

	return table.freeze({
		add = add,
		remove = remove,
		entrance = function(name: string): Entrance<L, P>?
			return byName[name]
		end,
		entrances = function(): { [string]: Entrance<L, P> }
			return byName
		end,
	})
end

return table.freeze(StadiumDoorLeaves)
