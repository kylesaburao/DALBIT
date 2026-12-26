--!strict
-- PlaceSeats.place(root, zone) registers the built furniture in a System.Zone for Build.zone or a retained
-- Building. Each group keeps one TABLE key. The counter with the device is primary, otherwise the first
-- named top is. Each top carries only its local seats. The piano has a routing marker and no lay area.
local Kit = require("../Kit")
local ZonesLowerBars = require("./ZonesLowerBars")

local TP = Kit.Food.Table
local TOPS = table.freeze({ Top = true, TableTop = true })
local PIANO = "PianoCorner"
local STOOLS = "Stools$"
local SOFA = "^Sofa_"
local COFFEE = "^CoffeeTable_"
local SIDE = "^LoungerTable_"

type Group = { key: string, place: string, name: string, tablet: boolean, class: string, holder: string? }
type Surface = { part: BasePart, seats: { Seat }, foot: CFrame?, id: string }
type Pool = { seats: { Seat }, tops: { Surface } }

local function groupOf(zone: string): Group?
	for _, bar in Kit.Bars.Places do
		for _, g in bar.groups do
			for _, name in g.zones do
				if zone == Kit.Bars.System .. "." .. name then
					return {
						key = g.key,
						place = bar.place,
						name = g.name,
						tablet = g.tablet ~= false,
						class = if g.clearAssigned == true then TP.Class.Assigned else TP.Class.Open,
					}
				end
			end
		end
	end
	local cart = Kit.Cart
	if zone == cart.Home.zone then
		return {
			key = cart.Key,
			place = cart.Place,
			name = cart.Name,
			tablet = true,
			class = TP.Class.Open,
			holder = cart.Home.holder,
		}
	end
	for _, g in cart.Serves do
		if zone == g.zone then
			return {
				key = g.key,
				place = cart.Place,
				name = g.name,
				tablet = false,
				class = TP.Class.Open,
				holder = g.holder,
			}
		end
	end
	return nil
end

-- SeatGroups' nearest-table rule, restricted to the seats and tops of a single furniture set.
-- Round in the table frame at construction precision so equidistant loungers keep the same side
-- on a Building that has already moved onto its site.
local function distribute(pool: Pool, surfaces: { Surface }, key: string)
	if #pool.seats == 0 then
		return
	end
	assert(#pool.tops > 0, "PlaceSeats: no top for " .. pool.seats[1]:GetFullName())
	local points, centres = {}, {}
	local candidates = pool.tops
	local first = candidates[1].part
	local frame = first.CFrame * Kit.tabletTop(first, key)
	local function point(part: BasePart): { number }
		local p = frame:PointToObjectSpace(part.Position)
		local scale = Kit.Detail.JOINT_TOL
		return { math.round(p.X / scale), math.round(p.Z / scale) }
	end
	for i, seat in pool.seats do
		points[i] = point(seat)
	end
	-- Only banquettes have several tops in one model. Order them by position in the top's axes.
	table.sort(candidates, function(a, b)
		if a.id ~= b.id then
			return a.id < b.id
		end
		local p, q = point(a.part), point(b.part)
		return if p[1] == q[1] then p[2] < q[2] else p[1] < q[1]
	end)
	local previous = ""
	for i, candidate in candidates do
		centres[i] = point(candidate.part)
		local id = candidate.id
		if previous == id or (i < #candidates and candidates[i + 1].id == id) then
			candidate.id ..= "_" .. i
		end
		previous = id
	end
	for i, indices in ZonesLowerBars.seatGroups().nearest(points, centres) do
		local candidate = candidates[i]
		for _, idx in indices do
			table.insert(candidate.seats, pool.seats[idx])
		end
		table.insert(surfaces, candidate)
	end
end

local function collect(zone: Instance, group: Group): ({ Surface }, { Attachment })
	local surfaces: { Surface }, old: { Attachment }, stools: { Seat } = {}, {}, {}
	local shared: Pool = { seats = {}, tops = {} }
	local device: Attachment? = nil
	for _, holder in zone:GetChildren() do
		if not holder:IsA("Model") then
			continue
		end
		local name = holder.Name
		local detached = string.match(name, SIDE) ~= nil
			or string.match(name, COFFEE) ~= nil
			or string.match(name, SOFA) ~= nil
			or (group.holder ~= nil and not group.tablet and string.match(name, group.holder) ~= nil)
		local mine = group.holder == nil or string.match(name, group.holder) ~= nil
		if not mine and not detached then
			continue
		end
		local pool: Pool = if detached then shared else { seats = {}, tops = {} }
		for _, d in holder:GetDescendants() do
			if d:IsA("Seat") and mine then
				if name == PIANO then
					table.insert(surfaces, { part = d :: BasePart, seats = { d }, id = name })
				elseif group.key == Kit.Cart.Key or string.match(name, STOOLS) then
					table.insert(stools, d)
				else
					table.insert(pool.seats, d)
				end
			elseif d:IsA("BasePart") and TOPS[d.Name] then
				table.insert(pool.tops, { part = d :: BasePart, seats = {}, id = (string.gsub(name, "%.", "_")) })
			elseif
				d:IsA("Attachment")
				and d:HasTag(TP.TabletPlaceTag)
				and d:GetAttribute(TP.TabletPlaceKeyAttribute) == group.key
			then
				table.insert(old, d)
				if d:GetAttribute(TP.TabletPlaceTabletAttribute) ~= false then
					assert(device == nil, "PlaceSeats: duplicate device " .. group.key)
					device = d
				end
			end
		end
		if not detached then
			distribute(pool, surfaces, group.key)
		end
	end
	distribute(shared, surfaces, group.key)
	assert((device ~= nil) == group.tablet, "PlaceSeats: tablet mismatch " .. group.key)
	if device ~= nil then
		local part = device.Parent
		assert(part ~= nil and part:IsA("BasePart"), "PlaceSeats: missing tablet parent")
		table.insert(surfaces, { part = part, foot = device.CFrame, seats = stools, id = "" })
	end
	return surfaces, old
end

local function placeSeats(root: Instance, zone: string)
	local group = groupOf(zone)
	if group == nil then
		return
	end
	local system, name = string.match(zone, "^(%w+)%.(%w+)$")
	assert(system ~= nil and name ~= nil, "PlaceSeats: invalid zone " .. zone)
	local folder = assert(assert(root:FindFirstChild(system), system):FindFirstChild(name), zone)
	local surfaces, old = collect(folder, group)
	table.sort(surfaces, function(a: Surface, b: Surface)
		return a.id < b.id
	end)
	for i, surface in surfaces do
		assert(i == 1 or surfaces[i - 1].id ~= surface.id, "PlaceSeats: duplicate " .. surface.id)
		assert(#surface.seats > 0, "PlaceSeats: unserved " .. surface.id)
	end
	for _, a in old do
		a:Destroy()
	end
	for i, surface in surfaces do
		local _, list = Kit.tabletPlace({
			part = surface.part,
			foot = surface.foot,
			place = group.place,
			key = group.key,
			name = group.name,
			class = group.class,
			surface = if i == 1 then group.key else group.key .. "_" .. surface.id,
		})
		for _, seat in surface.seats do
			Kit.tabletSeat(list, seat, assert(seat.Parent, "PlaceSeats: detached seat").Name)
		end
	end
end

return table.freeze({ place = placeSeats })
