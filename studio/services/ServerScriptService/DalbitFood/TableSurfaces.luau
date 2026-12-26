--!strict
-- Tables owns this index. A group keeps its primary anchor and all seats for MENU and TABLE.
-- Only the local seats address a sibling surface. The primary alone can carry the group tablet.
-- On duplicate anchors prefer the registered instance to avoid changing live orders on tag reorder.
-- Registry inputs include plain seat and anchor stand-ins in Tables.setPlaces offline.
type Inst = any
export type Place = {
	key: string,
	place: string,
	anchor: Inst,
	seats: { Inst },
	name: string?,
	tablet: boolean?,
	class: string?,
	surface: string?,
	pivot: CFrame?,
	size: Vector3?,
}
export type Destination = {
	key: string,
	surface: string,
	anchor: Attachment,
	place: string,
	class: string,
	pivot: CFrame,
	size: Vector3,
	seat: Seat?,
	tablet: boolean,
}
export type Index = {
	groups: { [string]: Place },
	tops: { [string]: Place },
	atSeat: { [Seat]: string },
}
local TableSurfaces = {}

function TableSurfaces.new(): Index
	return { groups = {}, tops = {}, atSeat = {} }
end

function TableSurfaces.collect(
	old: Index,
	list: { Place },
	occupied: { [string]: unknown },
	seatKey: { [Seat]: string }
): (Index, { [string]: string })
	local index = TableSurfaces.new()
	local refused: { [string]: string } = {}
	local selected: { [string]: Place } = {}
	for _, r in list do
		local id = r.surface or r.key
		local kept, before = selected[id], old.tops[id]
		if occupied[id] ~= nil or occupied[r.key] ~= nil then
			refused[id] = "taken"
			continue
		end
		if kept ~= nil then
			refused[id] = "taken"
			if before == nil or before.anchor ~= r.anchor then
				continue
			end
		end
		selected[id] = r
	end
	local ids: { string } = {}
	for id, r in selected do
		if id == r.key then
			local group = table.clone(r)
			group.seats = {}
			group.tablet = r.tablet ~= false
			index.groups[id] = group
		end
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local r = selected[id]
		local group = index.groups[r.key]
		if group == nil or group.place ~= r.place or group.class ~= r.class or (id ~= r.key and r.tablet ~= false) then
			refused[id] = "taken"
			continue
		end
		local top = table.clone(r)
		top.seats = {}
		index.tops[id] = top
		for _, seat in r.seats do
			if seatKey[seat] ~= nil then
				refused[id] = "taken"
				continue
			end
			seatKey[seat] = r.key
			index.atSeat[seat] = id
			table.insert(top.seats, seat)
			table.insert(group.seats, seat)
		end
	end
	return index, refused
end

function TableSurfaces.surface(index: Index, id: string, seat: Seat?): Destination?
	local r = index.tops[id]
	if r == nil or r.pivot == nil or r.size == nil or r.class == nil or r.anchor.Parent == nil then
		return nil
	end
	if seat ~= nil and (index.atSeat[seat] ~= id or seat.Parent == nil) then
		return nil
	end
	return {
		key = r.key,
		surface = id,
		anchor = r.anchor,
		place = r.place,
		class = r.class,
		pivot = r.pivot,
		size = r.size,
		seat = seat,
		tablet = r.tablet ~= false,
	}
end

function TableSurfaces.current(index: Index, d: Destination): boolean
	local r = index.tops[d.surface]
	return r ~= nil
		and r.anchor == d.anchor
		and r.anchor.Parent ~= nil
		and r.key == d.key
		and r.place == d.place
		and r.class == d.class
		and r.pivot == d.pivot
		and r.size == d.size
		and (r.tablet ~= false) == d.tablet
		and (d.seat == nil or (index.atSeat[d.seat] == d.surface and d.seat.Parent ~= nil))
end

return table.freeze(TableSurfaces)
