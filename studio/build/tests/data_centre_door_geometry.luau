--!strict
-- luau studio/build/tests/data_centre_door_geometry.luau
-- The door clears the actual chorded return, including the north relief.
-- Run dimensions are metres, measured from the centre of the passage.
local D = require("../Build/DataCentreKitDoors")
local K = require("../Build/DataCentreKitRooms")
local S = require("../Build/DataCentreKitSuspension")
local A = require("../Build/DataCentreLayout")
local O = require("../Build/DataCentreKitOperations")

local gallery = A.gallery
local chain = S.curtain(1, gallery.portal, gallery.north_portal)
local halfGlass = S.GlassDepth / 2

-- Clip every curtain segment at the swept outer edge, allowing for the
-- pane thickness along both axes. Bound the maximum inward projection.
local function returnDepth(side: number, outer: number): number
	local bound = 0
	for i = 2, #chain do
		local a, b = chain[i - 1], chain[i]
		if b[1] < a[1] then
			a, b = b, a
		end
		if side * a[2] > 0 and a[1] <= outer + halfGlass then
			local endU = math.min(outer + halfGlass, b[1])
			local t = if b[1] == a[1] then 1 else (endU - a[1]) / (b[1] - a[1])
			local endV = a[2] + t * (b[2] - a[2])
			bound = math.max(bound, S.GlassEnd - math.abs(endV) + halfGlass)
		end
	end
	return bound
end

local inner = D.Lane - D.ShoeDepth / 2
local tread = D.TreadCenter - D.TreadDepth / 2
assert(D.ShoeDepth >= K.Glass + 2 * O.Piping, "safety bands outside frame")
assert(inner > S.PortalDepth / 2, "shoe into jamb")
assert(D.GuidePlay > 0 and D.SillGap > D.GuidePlay, "shoe binds in guide")
assert(D.GuideRise > D.GuidePlay and D.GuideRise < K.Mullion, "cheek misses bottom shoe")
assert(inner - D.GuidePlay - O.Bead > S.PortalDepth / 2, "guide through jamb")
assert(tread > D.TrackBack and tread + D.TreadDepth < D.TrackFront, "tread runs off track")
assert(D.TrackFront < D.CarrierBack and D.CarrierBack < D.Lane + D.ShoeDepth / 2, "unseated truck")
assert(D.TrackRise + 2 * D.RollerRadius < D.DriveLift - D.PitchRadius - D.BeltThickness / 2, "roller into belt")
assert(D.CarrierBack + D.CarrierDepth < D.DriveCenter - D.BeltDepth / 2, "upper clamp fouls return run")

for _, side in { -1, 1 } do
	local clear = if side < 0 then gallery.portal else gallery.north_portal
	local run = D.layout(clear)
	local curve = returnDepth(side, run.extent)
	assert(curve < S.PortalDepth / 2, "casing clips curved glass")
	assert(run.travel > clear / 2 and run.width > clear / 2 + D.Seal, "parked or closed passage")
	local start, stop = run.guide - D.GuideLength / 2, run.guide + D.GuideLength / 2
	assert(start > run.travel and stop < run.width, "guide disengages at travel limit")
	assert(stop < clear / 2 + S.jamb(side), "guide projects past jamb")
	assert(math.abs(run.stop - D.CarrierWidth / 2 + D.TruckInset - run.extent) < 1e-6, "truck misses stop")
	assert(run.axis + D.PitchRadius + D.BeltThickness / 2 < run.extent - O.Bead, "pulley hits end cap")
	for _, offset in { 0, run.travel / 2, run.travel } do
		local lead, tail = offset + D.TruckInset, offset + run.width - D.TruckInset
		assert(lead > D.RollerRadius and tail + D.RollerRadius < run.extent - O.Bead, "truck unsupported")
		assert(lead + D.CarrierWidth < run.axis - D.PitchRadius, "clamp over pulley")
		assert(tail + D.CarrierWidth / 2 <= run.stop + 1e-6, "travel beyond stop")
	end
	print(
		string.format(
			"%g m opening, swept glass margin >= %.4f m, guide engagement margin %.3f m",
			clear,
			math.min(inner, tread) - curve,
			start - run.travel
		)
	)
end
