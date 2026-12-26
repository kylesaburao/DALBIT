--!strict
-- Run from the root with the runtime source and fake Roblox services.
-- python3 studio/gates/luau_bundle.py studio/npc/tests/hostdesk_runtime.luau studio/npc/HostDesk.luau
local source = ...
local Claims = require("../Claims")
local SeatAssignment = require("../SeatAssignment")
local HostRules = require("../HostRules")
local function noop() end
local function empty()
	return {}
end
local function yes()
	return true
end
local function self(_: any, s: string)
	return s
end
local players = {}
local function player(): any
	return { Kind = "Instance", IsA = yes, Parent = players, GetAttribute = noop, SetAttribute = noop }
end
local chair: any = { Position = { X = 0, Y = 0, Z = 0 }, IsDescendantOf = yes }
local other = { Position = chair.Position, IsDescendantOf = yes }
local part = { Position = chair.Position, Size = { Y = 1 } }
local key = "grill"
local scans = 0
local m = {
	Tables = {
		seatsOf = function()
			return { chair, other }
		end,
		partOf = function()
			return part
		end,
		modelOf = yes,
		grillKeyOf = function()
			return key
		end,
		all = function()
			scans += 1
			return { key }
		end,
	},
	Setting = {
		lead = noop,
		held = function()
			return false
		end,
		placeOf = noop,
		unassign = noop,
	},
}
local V = { Table = "T", Book = "B", Release = "R", Invite = "I", Join = "J", Decline = "D" }
local modules: { [string]: any } = {
	Kit = {
		Building = { y0 = 0 },
		Detail = { GRATE_DROP = 0 },
		Party = {
			MarkerLift = 1,
			ArriveTimeout = 10,
			Verbs = V,
			RequestGap = 1,
			RoomFloor = { -1, 1 },
			Rooms = { { id = "room", rect = { -1, -1, 1, 1 } } },
		},
	},
	Claims = Claims,
	BuildingFrame = {
		toPlate = function()
			return 0, 0
		end,
	},
	["./HostRules"] = HostRules,
	["./HostRooms"] = { relook = noop, unlook = noop },
	["./HostDesks"] = { at = noop, point = noop },
}
local service = {
	WaitForChild = function()
		return { WaitForChild = self, BuildingFrame = "BuildingFrame" }
	end,
	DalbitShared = {},
}
local env: { [string]: any } = {
	script = { Parent = { WaitForChild = self } },
	game = {
		GetService = function(_: any, s: string): any
			return if s == "Players" then players else service
		end,
	},
	Vector3 = { new = empty },
	Instance = {
		new = function()
			return { Fire = noop }
		end,
	},
	typeof = function(p: any)
		return p.Kind
	end,
	require = function(p: string)
		return modules[p] or { new = empty }
	end,
	warn = noop,
}
-- Expose local state in this disposable module only, for deterministic desk passes.
local src = source:gsub(
	"return HostDesk%s*$",
	"return HostDesk, pending, invites, stepRooms, membership, stepHolds, function(value) mods=value end"
)
local chunk, err = loadstring(src)
assert(chunk ~= nil, tostring(err))
setfenv(chunk, env)
setmetatable(env, { __index = getfenv() })
local run: any = chunk
local desk, pending, invites, stepRooms, membership, stepHolds, inject = run()
inject(m)
local a, b, c, d = player(), player(), player(), player()
-- Two joined tables share a walking party. The second table is outside the booking.
local bench = {}
local walking: any = { state = "ToSeats", epoch = 1, group = { seats = { chair, other, bench } } }
local want = { seat = bench, epoch = 1 }
local guest: any = { party = walking, want = want, npc = { humanoid = {} } }
walking.members = { guest }
for _, seat in walking.group.seats do
	assert(Claims.claim(seat, walking))
end
assert(SeatAssignment.current(guest, want, desk.bookingOf))
assert(desk.book(a, "room"))
assert(Claims.owner(chair) == walking and not SeatAssignment.current(guest, want, desk.bookingOf), "pending booking")
assert(desk.release(a))
assert(not SeatAssignment.taken(walking, desk.bookingOf), "released before polling")
assert(SeatAssignment.current(guest, want, desk.bookingOf))
assert(desk.book(a, "room"))
assert(SeatAssignment.taken(walking, desk.bookingOf), "booked while walking")
walking.state = "Stay"
assert(SeatAssignment.current(guest, want, desk.bookingOf), "seated party keeps its seats")
walking.state = "ToSeats"
guest.want = { seat = bench, epoch = 2 }
assert(not SeatAssignment.current(guest, want, nil), "callback from the old assignment")
Claims.release(bench, walking)
local playerHold = {}
assert(Claims.claim(bench, playerHold))
SeatAssignment.release(walking, desk.bookingOf)
assert(Claims.owner(bench) == playerHold, "never steal another claim")
assert(
	Claims.owner(chair) == desk.bookingOf(chair) and Claims.owner(other) == desk.bookingOf(other),
	"returned to booking"
)
assert(#Claims.held(walking) == 0, "abandoned claim")
assert(desk.release(a))
Claims.release(bench, playerHold)
assert(desk.book(a, "room"), "book room")
scans = 0
stepRooms()
assert(scans == 1 and membership.room[1] == key, "one membership scan")
key = "replacement"
stepRooms()
assert(scans == 2 and membership.room[1] == key, "refresh after replacement")
pending[1] = { id = 1, players = { a, b }, size = 2 }
assert(desk.assign(1, key), "assign party")
assert(desk.release(a), "release room")
local owner = Claims.owner(chair)
assert(owner ~= nil and owner.kind == HostRules.Kind.Party, "survivor holds chair")
assert(#desk.freeTables(1, { c }) == 0, "no competing party")
chair.Occupant = true
b.Character = {
	FindFirstChildOfClass = function()
		return { SeatPart = chair }
	end,
}
local function accept(who: any)
	invites[1] = { to = who, from = b, key = key }
	return desk.accept(who, 1)
end
assert(accept(c), "first invite")
assert(not accept(d), "no duplicate Join")
c.Parent = nil
stepHolds(os.clock())
assert(accept(d), "released invite seat")
pending[1] = { id = 2, players = { c }, size = 1 }
local ok, reason = desk.assign(2, key)
assert(not ok and reason == HostRules.Reason.NoRequest, "empty picker")
print("2 passed, 0 failed")
