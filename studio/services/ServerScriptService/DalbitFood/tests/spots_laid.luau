-- Offline test for the spots SettingSpots writes for the scrap dish, the stew pot's Bowl and an Open surface's dish and
-- Stand areas (brief 70 item 6, F1-17; docs/detail-notes/6b/interfaces.md "6b3" C1): plain stand-ins for the entries, the
-- spot store and Tables; no Instance is made. The values are the test's own, worked out by hand. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/spots_laid.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SettingSpots = require("../SettingSpots")

-- the module's warnings, recorded (the module's own global warn is replaced)
local said: { string } = {}
getfenv(SettingSpots.open).warn = function(message: string)
	table.insert(said, message)
end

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
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local CLASS = { Assigned = "Assigned", Open = "Open" }
local KIND = { Scrap = "Scrap", Bowl = "Bowl", Stand = "Stand", Grill = "Grill" }
local ATTR = {
	Capacity = "Capacity",
	Kind = "SpotKind",
	Pivot = "Pivot",
	Size = "Size",
	Class = "Class",
	Seat = "Seat",
	Spot = "Spot",
}
local RECIPE_ATTR, PIVOT_ATTR = "Recipe", "Pivot"
local DISH, POT = "ScrapDish", "StewPot"
local DISH_R, POT_R = 0.5, 1.5
local TABLET_W, GAP, REACH = 0.6, 0.1, 3
local GEOM = {
	vec = function(x: number, y: number, z: number): any
		return { X = x, Y = y, Z = z }
	end,
	frame = function(at: any, right: any, up: any): any
		return { at = at, right = right, up = up }
	end,
}

-- an entry or folder stand-in: a name, attributes, a parent, children and the Destroying hook
local function node(name: string, parent: any?): any
	local n: any = { Name = name, attrs = {}, Parent = parent, kids = {}, onDestroy = nil }
	function n.GetAttribute(self: any, key: string): any
		return self.attrs[key]
	end
	function n.FindFirstChild(self: any, childName: string): any
		return self.kids[childName]
	end
	n.Destroying = {
		Once = function(_self: any, fn: () -> ())
			n.onDestroy = fn
		end,
	}
	if parent ~= nil then
		parent.kids[name] = n
	end
	return n
end

-- the world: the spot store (key/id -> attrs), the extents, Tables' answers and TableItems' entry functions
-- ledges: the bare ledges' set-downs, { [key]: { box, top } } (none by default)
local function world(box: any, anchor: any, seats: { any }, ledges: { [string]: any }?)
	local ledgeOf: { [string]: any } = ledges or {}
	local spots: { [string]: any } = {}
	local extents: { [string]: any } = {}
	local added: { any } = {}
	local nextId = 0
	local root = node("Settings")
	local m: any = {
		Spots = { CLASS = CLASS, KIND = KIND, ATTR = ATTR },
		Geom = GEOM,
		Kit = {
			Food = {
				Spot = { Capacity = { Scrap = 12, Bowl = 1, Stand = 8 }, StandReach = REACH },
				Detail = { Attr = { Recipe = RECIPE_ATTR, Pivot = PIVOT_ATTR } },
				Models = { Tablet = { W = TABLET_W } },
				Setting = { Gap = GAP },
			},
		},
		FoodModels = {
			NAME = { ScrapDish = DISH },
			footprint = function(kind: string): number
				return if kind == DISH then DISH_R else POT_R
			end,
		},
		Tables = {
			classOf = function(_key: string): string
				return CLASS.Open
			end,
			boxOf = function(key: string): any
				local ledge = ledgeOf[key]
				return if ledge ~= nil then ledge.box else box
			end,
			setDownKeys = function(): { string }
				local keys = {}
				for key in ledgeOf do
					table.insert(keys, key)
				end
				table.sort(keys)
				return keys
			end,
			setDownOf = function(key: string): any
				local ledge = ledgeOf[key]
				return if ledge ~= nil then { pivot = { Position = { Y = ledge.top } } } else nil
			end,
			anchorOf = function(_key: string): any
				return anchor
			end,
			surface = function()
				return nil
			end,
			surfaceSeats = function(_key: string): { any }
				return seats
			end,
		},
		TableItems = {
			spotsExtent = function(key: string, pivot: any, size: any, class: string?)
				extents[key] = { pivot = pivot, size = size, class = class }
			end,
			spot = function(key: string, spotId: string, attrs: { [string]: any })
				spots[key .. "/" .. spotId] = attrs
			end,
			unspot = function(key: string, spotId: string?)
				if spotId == nil then
					extents[key] = nil
					for id in spots do
						if string.sub(id, 1, #key + 1) == key .. "/" then
							spots[id] = nil
						end
					end
				else
					spots[key .. "/" .. spotId] = nil
				end
			end,
			set = function(entry: any, attrs: { [string]: any })
				for k, v in attrs do
					entry.attrs[k] = v
				end
			end,
			add = function(folder: any, recipe: string, pivot: any, _attrs: { [string]: any }?): any
				nextId += 1
				local entry = node(tostring(nextId), folder)
				entry.attrs[RECIPE_ATTR], entry.attrs[PIVOT_ATTR] = recipe, pivot
				table.insert(added, entry)
				return entry
			end,
			remove = function(entry: any)
				entry.Parent.kids[entry.Name] = nil
				entry.Parent = nil
			end,
			entries = function(folder: any?): { any }
				local out = {}
				for _, e in if folder ~= nil then folder.kids else {} do
					if e.attrs[RECIPE_ATTR] ~= nil then
						table.insert(out, e)
					end
				end
				return out
			end,
			table = function(parent: any, key: string, _centre: any?): any
				return parent.kids[key] or node(key, parent)
			end,
		},
	}
	return m, spots, extents, root, added
end

-- a 10 by 4 Open surface at (100, 50), its X along world X, 3 high, with its Attachment (the tablet's foot) on the Part
local BOX = { cx = 100, cz = 50, ax = 1, az = 0, hx = 5, hz = 2 }
local function partAnchor(x: number, z: number): any
	local part = {
		Position = { Y = 1.5 },
		Size = { Y = 3 },
		IsA = function(_self: any, class: string): boolean
			return class == "BasePart"
		end,
	}
	return { Parent = part, WorldPosition = { X = x, Y = 3.2, Z = z } }
end
local function seatAt(x: number, z: number): any
	return { Position = { X = x, Z = z } }
end

-- ---------------------------------------------------------------- the grill table's dish
test("centre: the scrap dish gets a Scrap spot at its Pivot, its footprint's square, Kit's capacity", function()
	local m, spots = world(BOX, partAnchor(0, 0), {})
	local dish = node("7")
	dish.attrs[PIVOT_ATTR] = { at = "dish" }
	SettingSpots.centre(m, "G1", { ScrapDish = dish })
	local s = spots["G1/Scrap"]
	eq(s[ATTR.Kind], KIND.Scrap, "kind")
	eq(s[ATTR.Pivot].at, "dish", "pivot is the dish's")
	eq(s[ATTR.Size].X, 2 * DISH_R, "width")
	eq(s[ATTR.Size].Z, 2 * DISH_R, "depth")
	eq(s[ATTR.Capacity], 12, "capacity")
	eq(s[ATTR.Seat], nil, "no seat: it is the table's")
end)

test("dish: the entry is laid where the free spot finds room, posed by the caller; none with no room", function()
	local m, _, _, root, added = world(BOX, partAnchor(0, 0), {})
	local folder = node("G1", root)
	local asked: { string } = {}
	local entry = SettingSpots.dish(m, folder, function(r: number, name: string): (any, number?)
		table.insert(asked, name .. ":" .. r)
		return { X = 1, Y = 2, Z = 3 }, 90
	end, function(v: any, yaw: number, r: number): any
		return { v = v, yaw = yaw, r = r }
	end)
	eq(asked[1], DISH .. ":" .. DISH_R, "the free spot is asked for the dish's footprint")
	eq(entry.attrs[RECIPE_ATTR], DISH, "recipe")
	eq(entry.attrs[PIVOT_ATTR].yaw, 90, "posed by the caller")
	eq(#added, 1, "one entry")
	local none = SettingSpots.dish(m, folder, function(): (any, number?)
		return nil, nil
	end, function(): any
		return nil
	end)
	eq(none, nil, "no room, no entry")
	eq(#added, 1, "nothing more added")
end)

-- ---------------------------------------------------------------- the stew pot's Bowl
test(
	"bowl: the pot's Bowl spot at its Pivot, the pot standing on it; the spot goes when the pot is destroyed",
	function()
		local m, spots = world(BOX, partAnchor(0, 0), {})
		local folder = node("G1")
		local pot = node("12", folder)
		pot.attrs[RECIPE_ATTR], pot.attrs[PIVOT_ATTR] = POT, { at = "pot" }
		SettingSpots.bowl(m, "G1", pot)
		local s = spots["G1/Bowl_12"]
		eq(s[ATTR.Kind], KIND.Bowl, "kind")
		eq(s[ATTR.Pivot].at, "pot", "pivot is the pot's")
		eq(s[ATTR.Size].X, 2 * POT_R, "the pot's footprint square")
		eq(s[ATTR.Capacity], 1, "capacity")
		eq(pot.attrs[ATTR.Spot], "Bowl_12", "the pot stands on its spot")
		pot.onDestroy()
		eq(spots["G1/Bowl_12"], nil, "gone with the pot")
	end
)

test("bowlMove: the spot leaves the old table and is written at the new one from the new Pivot", function()
	local m, spots = world(BOX, partAnchor(0, 0), {})
	local from, to = node("G1"), node("G2")
	local pot = node("12", from)
	pot.attrs[RECIPE_ATTR], pot.attrs[PIVOT_ATTR] = POT, { at = "old" }
	SettingSpots.bowl(m, "G1", pot)
	pot.attrs[PIVOT_ATTR] = { at = "new" }
	pot.Parent = to
	SettingSpots.bowlMove(m, "G1", "G2", pot)
	eq(spots["G1/Bowl_12"], nil, "gone from the old table")
	eq(spots["G2/Bowl_12"][ATTR.Pivot].at, "new", "written at the new")
	pot.onDestroy()
	eq(spots["G2/Bowl_12"], nil, "the pot's end clears it where it then is")
end)

-- ---------------------------------------------------------------- an Open surface's dish and Stand spots
test("open: with a root, the dish and one Stand spot per seat in reach, naming their seats", function()
	local near, far = seatAt(98, 53), seatAt(100, 70)
	local m, spots, extents, root = world(BOX, partAnchor(100, 52), { near, far })
	table.clear(said)
	local ok = SettingSpots.open(m, "Bar_1", root)
	eq(ok, true, "written")
	eq(extents.Bar_1.class, CLASS.Open, "the extent")
	-- the anchor 2 from the centre (clear 0.3 + 0.5 + 0.1 = 0.9): the dish stays at the centre
	local dish = spots["Bar_1/Scrap"]
	eq(dish[ATTR.Pivot].at.X, 100, "dish x")
	eq(dish[ATTR.Pivot].at.Y, 3, "dish y: the Part's top")
	eq(dish[ATTR.Pivot].at.Z, 50, "dish z")
	eq(#m.TableItems.entries(root:FindFirstChild("Bar_1")), 1, "its entry is under Settings/<key>")
	local stand = spots["Bar_1/Stand_1"]
	eq(stand[ATTR.Kind], KIND.Stand, "kind")
	eq(stand[ATTR.Seat], near, "names its seat")
	eq(stand[ATTR.Size].X, 6, "width: the seat's x +- reach")
	eq(stand[ATTR.Size].Z, 2, "depth: from the seat's reach to the far edge")
	eq(stand[ATTR.Pivot].at.X, 98, "centre x")
	eq(stand[ATTR.Pivot].at.Z, 51, "centre z")
	eq(stand[ATTR.Capacity], 8, "capacity")
	eq(spots["Bar_1/Stand_2"], nil, "a seat 18 past the surface has none")
	eq(#said, 1, "said once")
	eq(string.find(said[1], "1 seats have no surface", 1, true) ~= nil, true, "the far seat is said")
end)

test(
	"open: a seat far from the key's surface takes the nearest ledge within reach: its Stand spot, on the ledge's top",
	function()
		local booth, lost = seatAt(140, 52), seatAt(100, 90)
		-- two ledges, each 6 by 1: Ledge_A at (140, 55) with its long side along world Z, 4 high, right beside the seat;
		-- Ledge_B at (143.5, 52.5) along world X, 3.5 high, whose near end is 0.5 from the seat
		local ledges = {
			Ledge_A = { box = { cx = 140, cz = 55, ax = 0, az = 1, hx = 3, hz = 0.5 }, top = 4 },
			Ledge_B = { box = { cx = 143.5, cz = 52.5, ax = 1, az = 0, hx = 3, hz = 0.5 }, top = 3.5 },
		}
		local m, spots, _, root = world(BOX, partAnchor(100, 52), { booth, lost }, ledges)
		table.clear(said)
		SettingSpots.open(m, "Bar_1", root)
		local stand = spots["Bar_1/Stand_1"]
		eq(stand ~= nil, true, "the booth seat has a Stand spot under the key")
		eq(stand[ATTR.Seat], booth, "naming its seat")
		eq(stand[ATTR.Pivot].at.Y, 4, "on Ledge_A's top: the seat is beside it (gap 0), 0.5 from Ledge_B")
		eq(stand[ATTR.Pivot].at.X, 140, "centre x")
		eq(stand[ATTR.Pivot].right.Z, 1, "turned as the ledge")
		eq(spots["Bar_1/Stand_2"], nil, "a seat past every surface's and ledge's reach has none")
		eq(#said, 1, "said once")
		eq(string.find(said[1], "1 seats have no surface", 1, true) ~= nil, true, "the lost seat is said")
	end
)

test("open: a seat with a surface of its own within reach never takes a ledge", function()
	local ledges = { Ledge_A = { box = { cx = 98, cz = 53, ax = 1, az = 0, hx = 3, hz = 0.5 }, top = 9 } }
	local m, spots, _, root = world(BOX, partAnchor(100, 52), { seatAt(98, 53) }, ledges)
	SettingSpots.open(m, "Bar_1", root)
	eq(spots["Bar_1/Stand_1"][ATTR.Pivot].at.Y, 3, "the key's own surface's top, not the ledge's")
end)

test("open: the dish slides clear of the tablet's foot at the surface's centre", function()
	local m, spots, _, root = world(BOX, partAnchor(100.4, 50), {})
	SettingSpots.open(m, "Bar_1", root)
	-- clear = 0.3 + 0.5 + 0.1 = 0.9 from the anchor at 100.4: the dish at 99.5
	local at = spots["Bar_1/Scrap"][ATTR.Pivot].at
	eq(math.abs(at.X - 99.5) < 1e-9, true, "slid to 99.5")
end)

test("open: written again, the old dish and spots are replaced, not added to", function()
	local m, spots, _, root = world(BOX, partAnchor(100, 52), { seatAt(98, 53) })
	SettingSpots.open(m, "Bar_1", root)
	SettingSpots.open(m, "Bar_1", root)
	eq(#m.TableItems.entries(root:FindFirstChild("Bar_1")), 1, "one dish")
	local n = 0
	for _ in spots do
		n += 1
	end
	eq(n, 2, "the Scrap spot and one Stand spot")
end)

test("open: a key anchored on a seat gets neither a dish nor Stand spots; no root writes the extent alone", function()
	local seatPart = {
		Position = { Y = 1 },
		Size = { Y = 1 },
		IsA = function(_self: any, class: string): boolean
			return class == "BasePart" or class == "Seat"
		end,
	}
	local anchor = { Parent = seatPart, WorldPosition = { X = 100, Y = 1.5, Z = 50 } }
	local m, spots, extents, root = world(BOX, anchor, { seatAt(98, 53) })
	table.clear(said)
	SettingSpots.open(m, "Lounge_1", root)
	eq(#said, 1, "said once")
	eq(string.find(said[1], "anchored on a seat", 1, true) ~= nil, true, "the seat anchor is said")
	eq(extents.Lounge_1 ~= nil, true, "the extent is still written")
	eq(next(spots), nil, "no spots")
	local m2, spots2 = world(BOX, partAnchor(100, 52), { seatAt(98, 53) })
	SettingSpots.open(m2, "Bar_1")
	eq(next(spots2), nil, "no root: the extent alone")
end)

test("openGone: the spots and the dish go", function()
	local m, spots, extents, root = world(BOX, partAnchor(100, 52), { seatAt(98, 53) })
	SettingSpots.open(m, "Bar_1", root)
	SettingSpots.openGone(m, "Bar_1", root)
	eq(next(spots), nil, "no spots")
	eq(extents.Bar_1, nil, "no extent")
	eq(#m.TableItems.entries(root:FindFirstChild("Bar_1")), 0, "no dish")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
