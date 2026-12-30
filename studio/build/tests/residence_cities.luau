--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_cities.luau kit studio/npc/tests/kit.luau
-- Check the four paper drawings without constructing parts. Test the planes
-- in single precision at the actual mounted coordinates in the GUST frame.
local source, globals = ...
local K = require("../../npc/tests/kitload").load(source, globals, require("../Plan"))
local Frame = require("../BuildingFrame")
local Figures = require("../Build/ResidenceArtFiguresPlan")
local Cities = require("../Build/ResidenceArtCitiesPlan")
local D, M, mount = K.Detail, K.DataCentre.MetresPerStud, Figures.mount
local L = require("../Build/ResidenceLayout").make(K.Plan, M, K.Residence)
local leaf, glass = D.SEAM_W * M / 2, D.GLASS_T * M
local edge = mount.halfWidth - glass
local minimum = 0.001 -- BasePart's minimum size in studs
local total, smallest, spacing = 0, math.huge, math.huge
local function float(x: number): number
	local value = string.unpack("f", string.pack("f", x))
	return value
end
type Mark = Cities.Mark
-- Project the installed centers back on the panel normal after rounding
-- both horizontal world coordinates, including along the edge of the art.
local function projection(i: number): (number, number) -> number
	local su, sv = if i <= 2 then -1 else 1, if i % 2 == 1 then -1 else 1
	local u, v = su * (mount.innerU + mount.outerU) / 2, sv * (mount.innerV + mount.outerV) / 2
	local ox, _, oz = Frame.plateVectorToWorld(K.GroundHall, u / M, v / M, 0)
	ox += K.Building.siteX
	oz -= K.Building.siteY
	local yaw = math.atan2(su, -sv) + Frame.yawRadians(K.GroundHall)
	local c, s = math.cos(yaw), math.sin(yaw)
	local datum = mount.halfDepth - 3 * leaf - D.FINISH_T * M
	return function(x, z)
		local a = float(ox + (c * x + s * (datum + z)) / M)
		local b = float(oz + (-s * x + c * (datum + z)) / M)
		return s * (a - ox) + c * (b - oz)
	end
end

-- Conservative bounds of the wedge and disc, and the two local axes of
-- every slanted bar. Same-depth bounding boxes sweep left to right.
local function radius(p: Mark, a: number): number
	if p.round then
		return p.w / 2
	end
	return (math.abs(math.cos(p.angle - a)) * p.w + math.abs(math.sin(p.angle - a)) * p.h) / 2
end
local function clear(a: Mark, b: Mark): boolean
	local function test(angle: number): boolean
		local projected = math.abs((a.x - b.x) * math.cos(angle) + (a.y - b.y) * math.sin(angle))
		return projected + minimum * M >= radius(a, angle) + radius(b, angle)
	end
	return test(0)
		or test(math.pi / 2)
		or test(a.angle)
		or test(b.angle)
		or test(a.angle + math.pi / 2)
		or test(b.angle + math.pi / 2)
end
local function checkLayer(marks: { Mark }, city: string)
	table.sort(marks, function(a, b)
		return a.x - radius(a, 0) < b.x - radius(b, 0)
	end)
	for i, a in marks do
		for j = i + 1, #marks do
			local b = marks[j]
			if b.x - radius(b, 0) >= a.x + radius(a, 0) then
				break
			end
			assert(clear(a, b), `{city} layer {a.layer}: {a.name} ({a.x},{a.y}) and {b.name} ({b.x},{b.y})`)
		end
	end
end

-- A plate's centre is stored in world space. Compare the closest centres
-- across each full pair of adjacent layers, including at opposite edges.
local function checkDepth(world: (number, number) -> number, layers: { [number]: { Mark } }, city: string)
	local previous = math.huge
	for layer = 1, #layers do
		local row = assert(layers[layer], city .. " missing plane")
		local z = Cities.depth(leaf, layer)
		local near, far = math.huge, -math.huge
		for _, mark in row do
			local centre = world(mark.x, z)
			near, far = math.min(near, centre), math.max(far, centre)
		end
		assert(far < previous and near > world(0, leaf / 2) and far < world(0, leaf), city .. " plane order")
		spacing = math.min(spacing, previous - far)
		previous = near
	end
end

for i, title in Figures.titles do
	local city = assert(Cities.names[i], title)
	local world = projection(i)
	local layers: { [number]: { Mark } } = {}
	local marks = Cities.draw(i, edge, L.Core.baseTop, leaf)
	local left, right = false, false
	for _, mark in marks do
		local z, thickness = Cities.depth(leaf, mark.layer)
		local label = city .. "." .. mark.name
		local size = math.min(mark.w, mark.h, thickness) / M
		assert(K.Palette[mark.ink] ~= nil and size >= minimum, label)
		assert(math.abs(mark.x) + radius(mark, 0) < edge, label .. " jamb")
		local height = radius(mark, math.pi / 2)
		assert(mark.y - height > L.Core.baseTop and mark.y + height < L.ArtTop - glass, label .. " aperture")
		assert(
			z + thickness / 2 <= leaf + minimum * M and z - thickness / 2 >= leaf / 2 - minimum * M,
			label .. " stack"
		)
		smallest = math.min(smallest, size)
		left = left or mark.x < 0
		right = right or mark.x > 0
		local row = layers[mark.layer] or {}
		table.insert(row, mark)
		layers[mark.layer] = row
	end
	assert(left and right, city .. " incomplete")
	checkDepth(world, layers, city)
	for _, row in layers do
		checkLayer(row, city)
	end
	total += #marks
	print(`{title} / {city}: {#marks} cuts`)
end
print(
	string.format(
		"PASS %d cities, %d cuts, minimum %.6f stud, tightest world separation %.6f stud",
		#Figures.titles,
		total,
		smallest,
		spacing
	)
)
