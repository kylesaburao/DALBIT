--!strict
-- The tablet places whose seats are a zone's Seats (phase 6b2; brief 23 answer 11; split from Build/init): after a zone
-- is built, every tablet place with a source in that zone names its seats again. Owned by the Build's owner
-- (studio/build).
--   PlaceSeats.place(root, zone)   after zone `zone` ("<System>.<Zone>") is built into the Building `root`: each tablet
--                                  place of Kit.Bars.Places and Kit.Cart with a source in that zone lists its seats
--                                  (Kit.tabletSeat); a place with no tablet is built again on its seats. Build.zone
--                                  calls it, as Build.placeSeats.
-- Types: Source, SeatPlace.
-- ModuleScript at ServerStorage.DalbitBuild.Build.PlaceSeats. Mirror of studio/build/Build/PlaceSeats.luau in the
-- project folder.
local Kit = require("../Kit")

-- A tablet place's source: a zone ("<System>.<Zone>") and, when only some of its Seats are the place's, a pattern the
-- Seat's outermost Model under the zone matches.
export type Source = { zone: string, holder: string? }
-- A tablet place (seatPlaces): its key, menu place, MENU title, whether it has a tablet, and its sources.
export type SeatPlace = { key: string, place: string, name: string, tablet: boolean, sources: { Source } }

local function seatPlaces(): { SeatPlace }
	local out: { SeatPlace } = {}
	for _, bar in Kit.Bars.Places do
		for _, g in bar.groups do
			local sources: { Source } = {}
			for _, z in g.zones do
				table.insert(sources, { zone = Kit.Bars.System .. "." .. z })
			end
			table.insert(
				out,
				{ key = g.key, place = bar.place, name = g.name, tablet = g.tablet ~= false, sources = sources }
			)
		end
	end
	local C = Kit.Cart
	local home: Source = C.Home
	table.insert(out, { key = C.Key, place = C.Place, name = C.Name, tablet = true, sources = { home } })
	for _, g in C.Serves do
		local serve: Source = g
		table.insert(out, { key = g.key, place = C.Place, name = g.name, tablet = false, sources = { serve } })
	end
	return out
end

-- The folder of zone `zone` ("<System>.<Zone>") under the Building `root`, or nil before it is built.
local function zoneFolder(root: Instance, zone: string): Instance?
	local system, name = string.match(zone, "^(%w+)%.(%w+)$")
	assert(system ~= nil and name ~= nil, "PlaceSeats: a source zone not <System>.<Zone>: " .. zone)
	local sf = root:FindFirstChild(system)
	return if sf ~= nil then sf:FindFirstChild(name) else nil
end

-- The Seats of source `s` (seatPlaces) built so far under the Building `root`.
local function sourceSeats(root: Instance, s: Source): { Seat }
	local zf = zoneFolder(root, s.zone)
	local out: { Seat } = {}
	local descendants: { Instance } = if zf ~= nil then zf:GetDescendants() else {}
	for _, d in descendants do
		if d:IsA("Seat") then
			local holder: Instance, node = d, d.Parent
			while node ~= nil and node ~= zf do
				if node:IsA("Model") then
					holder = node
				end
				node = node.Parent
			end
			if s.holder == nil or string.match(holder.Name, s.holder) then
				table.insert(out, d)
			end
		end
	end
	return out
end

-- The tablet place of seatPlaces' sp (by its key) under its sources' zone folders built so far, or nil.
local function placeOf(root: Instance, sp: SeatPlace): Instance?
	local TP = Kit.Food.Table
	for _, s in sp.sources do
		local zf = zoneFolder(root, s.zone)
		local descendants: { Instance } = if zf ~= nil then zf:GetDescendants() else {}
		for _, d in descendants do
			if
				d:IsA("Attachment")
				and d:HasTag(TP.TabletPlaceTag)
				and d:GetAttribute(TP.TabletPlaceKeyAttribute) == sp.key
			then
				return d
			end
		end
	end
	return nil
end

-- A tablet place with no tablet for `seats` (seatPlaces' sp): its Attachment on the first Seat, at the seats' centre on
-- the floor under them (the highest Kit.Lifts floor at or below their mean height), turned as its sitters face on the
-- mean (where they face each other and that mean is nothing, as the first Seat faces). Nothing reads where it stands:
-- it marks the group.
local function seatlessPlace(sp: SeatPlace, seats: { Seat }): Instance
	local sum, look = Vector3.zero, Vector3.zero
	for _, seat in seats do
		sum += seat.Position
		look += Vector3.new(seat.CFrame.LookVector.X, 0, seat.CFrame.LookVector.Z)
	end
	local mid = sum / #seats
	local z = -math.huge
	for _, f in Kit.Lifts.Floors do
		if Kit.Y0 + f.z <= mid.Y and f.z > z then
			z = f.z
		end
	end
	if z == -math.huge then
		z = mid.Y - Kit.Y0
	end
	local at = Vector3.new(mid.X, Kit.Y0 + z, mid.Z)
	if look.Magnitude < 1e-6 then
		local first = seats[1].CFrame.LookVector
		look = Vector3.new(first.X, 0, first.Z)
	end
	return (Kit.tabletPlace(seats[1], CFrame.lookAt(at, at + look.Unit), sp.place, sp.key, sp.name, false))
end

-- After zone `zone` ("<System>.<Zone>") is built into the Building `root`: every tablet place of seatPlaces with a
-- source in that zone names its seats again, every Seat of its sources built so far, in its seat Folder
-- (Kit.tabletSeat, each called by the Seat's parent); so the seats are right whichever of its zones is built or rebuilt
-- last. A place with a tablet whose own zone is not built yet waits for it; one with none is built again on its seats.
local function placeSeats(root: Instance, zone: string)
	for _, sp in seatPlaces() do
		local mine = false
		for _, s in sp.sources do
			mine = mine or s.zone == zone
		end
		if not mine then
			continue
		end
		local seats: { Seat } = {}
		for _, s in sp.sources do
			for _, d in (sourceSeats(root, s)) do
				table.insert(seats, d)
			end
		end
		local place = placeOf(root, sp)
		if not sp.tablet then
			if place then
				place:Destroy()
			end
			place = if #seats > 0 then seatlessPlace(sp, seats) else nil
		end
		local list = if place ~= nil then place:FindFirstChild(Kit.Grills.SeatList) else nil
		if list then
			list:ClearAllChildren()
			for _, d in seats do
				Kit.tabletSeat(list, d, assert(d.Parent, "PlaceSeats: a Seat outside the Building").Name)
			end
		end
	end
end

return table.freeze({
	place = placeSeats,
})
