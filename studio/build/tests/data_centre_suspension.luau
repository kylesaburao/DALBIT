--!strict
-- luau studio/build/tests/data_centre_suspension.luau
-- Independently check the end portals, shoulder joints and both forks of
-- each gallery hanger against the measured hall reservations.
local S = require("../Build/DataCentreKitSuspension")
local A = require("../Build/DataCentreLayout")
local K = require("../Build/DataCentreKitRooms")
local head = A.heights.room[2] - K.Roof
local glass = A.gallery
for _, flank in { -1, 1 } do
	local chain = S.curtain(flank, glass.portal, glass.north_portal)
	assert(#chain == 2 * (S.Chords + 1) + 2, "both elliptical corners and two jambs")
	for i, p in chain do
		local width = if p[2] < 0 then glass.portal else glass.north_portal
		local x = flank * p[1]
		assert(x >= width / 2, "glass across a doorway")
		if i == 1 or i == #chain then
			assert(x == width / 2 + S.jamb(math.sign(p[2])), "glass misses jamb")
		end
		local du = math.max(0, x / S.Stretch - (S.LiningWidth / 2 - S.LiningRadius))
		local dv = math.max(0, math.abs(p[2]) - (S.LiningLength / 2 - S.LiningRadius))
		assert(math.sqrt(du ^ 2 + dv ^ 2) + S.GlassDepth / 2 <= S.LiningRadius, "corner leaves soffit")
	end
end
assert(#S.Plates == 4 and #A.hangers == 4, "plate and hanger schedule")
local north = A.northLanding
for _, r in A.hangers do
	local x, y = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	assert(r[3] - r[1] >= S.ShaftWidth and r[4] - r[2] >= S.ShaftDepth, "shaft misses shoe")
	if x > 0 and y > A.gallery_origin[2] then
		assert(x - S.BandWidth / 2 > north[2][1] and x + S.BandWidth / 2 < north[4][1], "band outside hanger slot")
		assert(y + S.BandDepth / 2 < north[3][2], "band over apron")
	end
	assert(S.ForkBase > S.Plates[3] - S.PlateHeight / 2 and S.ForkBase < S.Plates[3] + S.PlateHeight / 2, "fork root")
	assert(S.BoltLength > S.BandWidth and S.BoltOffset + S.BoltRadius < S.PlateDepth / 2, "bolt grip")
	assert(S.ShoulderLift >= head and S.ShoulderLift < A.heights.room[2], "shoulder misses roof")
	assert(S.ShoulderDepth / 2 > math.abs(y - A.gallery_origin[2]) - (A.room[4] - A.room[2]) / 2, "unsupported roof")
	assert(math.abs(x) < S.CrossheadSpan and S.ShaftTop > S.CrossheadLift, "hanger misses pickup")
	for _, delta in { -S.ForkInward, S.ForkOutward } do
		local u = math.abs(x) + delta
		assert(u > 0 and u < A.grid.U[3], "tip leaves roof girder")
	end
end
assert(S.ForkTop > A.heights.trusses[1] and S.ForkTop < A.heights.trusses[2], "tip outside truss")
print("PASS gallery glazing, portal returns, suspension bearings and forks")
