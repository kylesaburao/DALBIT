--!strict
-- luau studio/services/ServerScriptService/DalbitBars/tests/reservations.luau
-- Drive admission, split and terminal delivery with the same footprint search as Bars.
local Reservations = require("../BarReservations")
local Space = require("../BarSpace")

local top = { x = 8, y = 5, z = 2, ax = 0, ay = 1, hx = 1, hy = 0.5 }
local origin = { x = 8, y = 4 }
local first = assert(Space.find(top, origin, 0.5, 0, 0.25, {}), "first drink")
local second = assert(Space.find(top, origin, 0.5, 0, 0.25, { first }), "second drink")
assert(first.x == 8 and first.y == 4.5 and second.y == 5.5, "rotated top and tablet end")
assert(Space.inside(top, first) and Space.inside(top, second), "footprints inside")
assert(Space.find(top, origin, 0.5, 0, 0.25, { first, second }) == nil, "tablet + dish fill this top")
assert(Space.find(top, origin, 1, 0, 0.25, {}) == nil, "oversized plate")
local tray: Reservations.Spot = { x = first.x, y = first.y, z = first.z, r = 0, yaw = 0, hx = 1, hy = 0.75 }
assert(not Space.clear(second, { tray }), "bottle service blocks by its full rectangle")
local anchor = {}
local other = {}
local owner = {}
local standing = { anchor = anchor }
local seat = {}
local seated = { anchor = other, seat = seat }
local function ticket(id: number, d: any, items: { [string]: number }): Reservations.Ticket
	return { id = id, owner = owner, destination = d, items = items, payload = nil }
end
local removed, warnings, written = 0, 0, 0
local fail = false
local delivered: { string } = {}
local book
local active = { barToken = 0, ticket = 0 }
local function commit(order: Reservations.Order, added: { Instance }): boolean
	assert(order.owner == owner, "original owner")
	if order.destination.anchor == other then
		assert(order.destination.seat == seat, "actual seat")
	end
	assert(not book.commit(active) and not book.cancel(active.barToken), "committing cannot be reused")
	for _, piece in order.pieces do
		written += 1
		local entry: any = { recipe = piece.recipe }
		table.insert(added, entry)
		if fail then
			error("forced failure after partial placement")
		end
		table.insert(delivered, piece.recipe)
	end
	return true
end
book = Reservations.new({
	current = function(d: any)
		return d.anchor == anchor or d.anchor == other
	end,
	pieces = function(t: Reservations.Ticket)
		local pieces: { Reservations.Piece } = {}
		for class, n in t.items do
			for _ = 1, n do
				table.insert(pieces, { class = class, recipe = class, attrs = {}, r = 0.5 })
			end
		end
		return pieces
	end,
	plan = function(order: Reservations.Order, taken: { Reservations.Spot })
		for _, piece in order.pieces do
			local spot = Space.find(top, origin, piece.r, 0, 0.25, taken)
			if spot == nil then
				return false
			end
			piece.spot = spot
			table.insert(taken, spot)
		end
		return true
	end,
	lay = commit,
	remove = function(_entry: Instance)
		removed += 1
	end,
	warn = function(_message: string)
		warnings += 1
	end,
})
local mixed = ticket(1, standing, { Drink = 1, Plate = 1 })
local single = ticket(2, standing, { Drink = 1 })
local moved = ticket(3, seated, { Drink = 1 })
local token = assert(book.reserve(mixed), "mixed order")
assert(book.reserve(single) == nil, "pending occupies final spot")
local split = assert(book.reserve(moved), "other surface available")
mixed.barToken = token
mixed.items = { Plate = 1 }
book.trim(mixed)
local freed = assert(book.reserve(single), "split frees one spot")
assert(book.reserve(single) == nil, "kept plate still reserved")
assert(book.cancel(freed) and not book.cancel(freed), "release once")
active = { barToken = split, ticket = moved.id }
assert(book.commit(active), "seat delivery")
active = { barToken = token, ticket = mixed.id }
assert(book.commit(active), "standing delivery")
local ok, lost = book.commit(active)
assert(not ok and not lost and table.concat(delivered, ",") == "Drink,Plate", "exact piece set delivered once")
active = { barToken = assert(book.reserve(single), "pending at old anchor"), ticket = single.id }
anchor = {}
ok, lost = book.commit(active)
assert(not ok and lost and written == 2, "replaced anchor cannot receive stale delivery")
standing.anchor = anchor
active = { barToken = assert(book.reserve(single), "new generation"), ticket = single.id }
book.reset()
local nextToken = assert(book.reserve(single), "reset released capacity")
assert(active.barToken ~= nextToken and not book.commit(active), "old token never recycled")
book.cancel(nextToken)
fail = true
local pair = ticket(4, standing, { Drink = 2 })
active = { barToken = assert(book.reserve(pair), "two glasses"), ticket = pair.id }
ok, lost = book.commit(active)
assert(not ok and lost and warnings == 1 and removed == 1 and written == 3, "partial lay rolled back")
assert(book.reserve(pair) ~= nil, "failed lay reclaimed")
print("PASS bar space, split, cancel, seated and standing delivery, stale anchors, reset and rollback")
