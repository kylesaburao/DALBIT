--!strict
-- luau studio/build/tests/residence_gallery.luau
-- Check the actual partition spans and finished facade. Full window
-- extents, including oak jambs, come from ResidenceShell at build time.
local Gallery = require("../Build/ResidenceGalleryPlan")
local Rooms = require("../Build/ResidenceRooms")
local lines = require("../Build/ResidenceShellPlan").make()
local seen: { [string]: boolean } = {}
local half = Rooms.wall / 2
for _, bay in Gallery.bays do
	assert(not seen[bay.name], bay.name)
	seen[bay.name] = true
	assert(bay.width < bay.span and bay.centre > bay.height / 2, bay.name)
	assert(bay.centre + bay.height / 2 < Rooms.galleryCeiling, bay.name)
	local vertical = math.abs(bay.yaw) == 90
	local centre = if vertical then bay.v else bay.u
	local lo, hi = centre - bay.span / 2, centre + bay.span / 2
	local wall = if vertical then bay.u else bay.v
	if bay.face == nil then
		local axis = if vertical then lines.v else lines.h
		local line = assert(axis[wall - math.sign(wall) * half], bay.name)
		local supported = false
		for _, span in line.spans do
			if span.lo <= lo and span.hi >= hi then
				supported = true
			end
		end
		assert(supported, bay.name)
		for _, door in line.doors do
			assert(door.hi <= lo or door.lo >= hi, bay.name)
		end
	else
		local a, b = Rooms.innerGlass[bay.face], Rooms.innerGlass[bay.face + 1]
		local index = if vertical then 1 else 2
		assert(wall == a[index] - math.sign(a[index]) * Rooms.wall, bay.name)
		local first, last = a[3 - index], b[3 - index]
		assert(math.min(first, last) < lo and hi < math.max(first, last), bay.name)
		local x = centre * math.sign(last - first)
		assert(not pcall(Gallery.checkView, bay.face, x - half, x + half), bay.name)
		local cross = lines[if vertical then "h" else "v"]
		for at, line in cross do
			if at + half > lo and at - half < hi then
				for _, span in line.spans do
					assert(wall < span.lo or wall > span.hi, bay.name)
				end
			end
		end
	end
end
print(`PASS {#Gallery.bays} gallery elevations supported, clear of doors and facade returns`)
