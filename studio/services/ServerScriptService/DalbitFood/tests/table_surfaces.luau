-- Offline registration through Tables.syncPlaces and TableSurfaces, including rebuilds, shared seats
-- and all booths of a single Assigned group. An anchor is a local top; no artificial TABLE per booth.
--     luau studio/services/ServerScriptService/DalbitFood/tests/table_surfaces.luau
local Tables = require("../Tables")
local T = {
	Class = { Open = "Open", Assigned = "Assigned" },
	ClassAttribute = "Class",
	TabletPlaceTag = "Order",
	TabletPlaceName = "Device",
	TabletPlaceAttribute = "Place",
	TabletPlaceKeyAttribute = "Table",
	TabletPlaceSeats = "Seats",
	TabletPlaceTabletAttribute = "Tablet",
	SurfaceAttribute = "Surface",
	SurfaceFrameAttribute = "Frame",
	SurfaceSizeAttribute = "Size",
}
local live, warned = {}, {}
local env = getfenv(Tables.syncPlaces)
env.warn = function(message)
	table.insert(warned, message)
end
env.typeof = function(v)
	return if type(v) == "table" then v.kind else typeof(v)
end
env.game = {
	GetService = function()
		return {
			GetTagged = function(_, tag)
				assert(tag == T.TabletPlaceTag, "expected place tag")
				return live
			end,
		}
	end,
}
Tables.configure(T, {}, {}, { Places = "Club", MaxKeyLength = 24 })
local function obj(kind): any
	return {
		Parent = {},
		IsA = function(_, class)
			return kind == class
		end,
	}
end
local function build(id, seat): any
	local a = obj("Attachment")
	a.Name = T.TabletPlaceName
	local ref = obj("ObjectValue")
	local seatRef = obj("ObjectValue")
	seatRef.Value = seat
	ref.Value = {
		GetChildren = function()
			return { seatRef }
		end,
		GetDescendants = function()
			return {}
		end,
	}
	a.FindFirstChild = function(_, key)
		assert(key == T.TabletPlaceSeats, "expected seat list")
		return ref
	end
	a.IsDescendantOf = function()
		return a.Parent ~= nil
	end
	a.GetFullName = function()
		return id
	end
	local pivot = { Position = { X = 35, Y = 7, Z = 11 }, XVector = { X = 0, Z = 1 } }
	a.WorldCFrame = setmetatable({}, {
		__mul = function(_, frame)
			assert(frame.kind == "CFrame", "expected local frame")
			return pivot
		end,
	})
	local attrs = {
		Class = T.Class.Assigned,
		Place = "Club",
		Table = "Group",
		Tablet = false,
		Surface = id,
		Size = { kind = "Vector3", X = 8, Z = 2 },
		Frame = { kind = "CFrame" },
	}
	a.GetAttribute = function(_, name)
		return attrs[name]
	end
	a.GetAttributes = function()
		return attrs
	end
	return a
end
local seats = {}
for i = 1, 7 do
	local seat = obj("Seat")
	table.insert(seats, seat)
	table.insert(live, 1, build(if i == 1 then "Group" else "Booth_" .. i, seat))
end
Tables.syncPlaces()
assert(#Tables.seatsOf("Group") == #seats and #Tables.places() == 1, "all booths share TABLE")
assert(#Tables.surfaces() == #seats and #warned == 0, "one registered surface per booth")
assert(Tables.destinationFor("Group") == nil, "standing refused at Assigned")
local last = assert(Tables.destinationFor("Group", seats[7]))
assert(last.anchor == live[1] and last.surface == "Booth_7", "seventh seat belongs to sibling")
assert(Tables.destinationFor("Booth_7", seats[7]) == nil, "cannot order by physical ID")
local box = assert(Tables.boxOf(last.surface))
assert(box.cx == 35 and box.cz == 11 and box.az == 1 and box.hx == 4 and box.hz == 1, "orientation and bounds")
local foreign = obj("Seat")
local duplicate = build("Booth_7", foreign)
table.insert(live, 1, duplicate)
table.insert(live, build("Other", seats[1]))
Tables.syncPlaces()
assert(Tables.current(last) and Tables.ofSeat(foreign) == nil, "duplicate loses")
assert(
	#Tables.seatsOf("Group") == #seats and #Tables.surfaceSeats("Other") == 0 and #warned == 2,
	"foreign seat rejected"
)
last.anchor.Parent = nil
assert(not Tables.current(last), "removed anchor stale before sync")
Tables.syncPlaces()
assert(Tables.ofSeat(seats[7]) == nil and Tables.ofSeat(foreign) == "Group", "new seat list after sync")
local fresh = assert(Tables.destinationFor("Group", foreign))
assert(fresh.anchor == duplicate and not Tables.current(last), "replacement only")
Tables.reset()
assert(
	not Tables.current(fresh) and #Tables.surfaces() == 0 and Tables.ofSeat(foreign) == nil,
	"reset retires registry"
)
print("PASS table surfaces registration, Assigned group, frame, duplicate and stale anchor")
