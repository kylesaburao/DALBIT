--!strict
-- A server writes the complete set of residence walks as one attribute
-- on this module. Each client reads the same intermediate points once,
-- including after a late join. Endpoints and clocks belong to ResidenceStaff.
-- See tests/residence_robot_paths.luau.
local Staff = require("./ResidenceStaff")
local Vacuum = require("./ResidenceVacuum")
type Kit = typeof(require("./Kit"))
local ATTR = table.freeze({
	Walks = "ResidenceWalks",
	Routed = "NativeRouted",
	Direct = "NativeDirect",
	Fallback = "NativeFallback",
})
local Paths = { Attr = ATTR }
local MARGIN = math.min(Staff.Margin, Staff.Lane - Vacuum.RightExtent - Staff.HalfWidth)

function Paths.origin(kit: Kit): CFrame
	local site = kit.GroundHall
	return CFrame.new(site.siteX, kit.Residence.GroundY, -site.siteY) * kit.yaw(site.yaw)
end

-- Keep progress along the native polyline. Scale its lateral shape as
-- one piece to fit the swept lane and limit sideways travel per stride.
-- A reversal or a detour beyond the robot's own width leaves that route.
local function qualify(a: Staff.Pose, b: Staff.Pose, points: { Staff.Point }, margin: number): { Staff.Point }?
	local du, dv = b.u - a.u, b.v - a.v
	local length = math.sqrt(du * du + dv * dv)
	du, dv = du / length, dv / length
	local previous, kept, lateral, extent = 0, 0, 0, 0
	local stations = {}
	for _, p in points do
		local x, y = p.u - a.u, p.v - a.v
		local along = x * du + y * dv
		local side = x * dv - y * du
		if not (along >= previous and along <= length and math.abs(side) <= Staff.HalfWidth) then
			return nil
		end
		previous = along
		-- Reserve a full pair of planted steps at either end.
		if math.min(along, length - along) >= 2 * Staff.Stride and along - kept >= Staff.Stride then
			extent = math.max(extent, math.abs(side), math.abs(side - lateral) * Staff.Stride / (along - kept))
			table.insert(stations, { along = along, side = side })
			kept, lateral = along, side
		end
	end
	local scale = if extent > margin then margin / extent else 1
	local result: { Staff.Point } = {}
	for i, p in stations do
		local side = p.side * scale
		result[i] = { u = a.u + du * p.along + dv * side, v = a.v + dv * p.along - du * side }
	end
	return result
end

-- Addresses ignore facing. The same short decimal spelling identifies
-- corners constructed from the plan on both sides of replication.
local function address(p: Staff.Pose): string
	return string.format("%g,%g", p.u, p.v)
end

-- Query each span once in either direction, including failed spans.
-- NoPath, an unsuitable detour and a direct path all keep the authored leg.
function Paths.publish(tolerance: number, find: Staff.Provider): (number, number)
	local rows: { string } = {}
	local seen: { [string]: boolean } = {}
	local missed, total = 0, 0
	Staff.prepare(function(a, b)
		local first, last = address(a), address(b)
		local key = first .. " " .. last
		if seen[key] ~= nil or seen[last .. " " .. first] ~= nil then
			return nil
		end
		seen[key] = true
		total += 1
		local route = find(a, b)
		local points = if route ~= nil then qualify(a, b, route, MARGIN - tolerance) else nil
		if points == nil then
			missed += 1
		elseif #points > 0 then
			local row = { key }
			for _, p in points do
				table.insert(row, tostring(p.u))
				table.insert(row, tostring(p.v))
			end
			table.insert(rows, table.concat(row, " "))
		end
		return nil
	end)
	script:SetAttribute(ATTR.Routed, #rows)
	script:SetAttribute(ATTR.Direct, total - missed - #rows)
	script:SetAttribute(ATTR.Fallback, missed)
	script:SetAttribute(ATTR.Walks, table.concat(rows, ";"))
	return missed, total
end

-- nil until publication. An empty publication is a completed search and
-- supplies a provider that keeps every authored walk.
function Paths.provider(): Staff.Provider?
	local text = script:GetAttribute(ATTR.Walks)
	if type(text) ~= "string" then
		return nil
	end
	local routes: { [string]: { Staff.Point } } = {}
	for row in string.gmatch(text, "[^;]+") do
		local fields = string.split(row, " ")
		local forward, reverse = {}, {}
		for i = 3, #fields, 2 do
			local p = { u = assert(tonumber(fields[i])), v = assert(tonumber(fields[i + 1])) }
			table.insert(forward, p)
			reverse[(#fields - i + 1) / 2] = p
		end
		routes[fields[1] .. " " .. fields[2]] = forward
		routes[fields[2] .. " " .. fields[1]] = reverse
	end
	return function(a, b)
		return routes[address(a) .. " " .. address(b)]
	end
end

return table.freeze(Paths)
