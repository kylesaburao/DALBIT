--!strict
-- Offline tests of ECLIPSE's plan angles and the club life's plan-world mappings on the building frame
-- (studio/build/BuildingFrame.luau): RigCache's loop angles (RigCache.build's plateDir), ClubRigFixtures.around (the
-- heads' angle round their middle), ClubLifeGeo.mappings (djSpot, worldDir, planOf, routeFeet), ClubLifeGeo.new's
-- frame-bound fields (the club and vestibule plate boxes, the pit's plate centre, world centre and dancing spots) and
-- ClubRigHaze's pit footprint (the construction rect its field's make hands ClubRave.hazeField, from the PitBox the Build
-- stamps with Build/OnFrame.luau's box and sets on the frame). At the identity frame each gives today's numbers
-- (Kit.world's axes) exactly; on a turned, raised frame each gives the plan's own angles and points back, planOf undoes
-- djSpot and routeFeet, the plate boxes stay the plan's and the pit footprint stays its box's construction rect. Run
-- from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/club_frame.luau studio/club/client/ClubRigFixtures.luau studio/build/BuildingFrame.luau kit studio/npc/tests/kit.luau studio/club/ClubLifeGeo.luau studio/club/client/ClubRigHaze.luau studio/build/Build/OnFrame.luau
-- The runner passes ClubRigFixtures' and BuildingFrame's sources, Kit's source, studio/npc/tests/kit.luau (the Roblox
-- stubs' host), ClubLifeGeo's, ClubRigHaze's and OnFrame's sources in as `...`; ClubLifeGeo loads with a test Vector2
-- and its requires. BuildingFrame loads here with a test vector for Vector3 (its toWorld builders need one) and
-- ClubRigFixtures behind its requires (its DalbitShared ones have no offline path); ClubRigHaze, OnFrame and a second
-- BuildingFrame load under studio/context/tests/seoul_mock.luau's stand-ins, whose CFrame turns. It prints one line per
-- test and ends with the totals; it exits with an error when a test fails.
local fixturesSrc, frameSrc, kitSrc, stubsHostSrc, geoSrc, hazeSrc, onFrameSrc = ...
local Kit, Plan = require("./KitShim")(kitSrc, stubsHostSrc)
local ClubSpots = require("../../npc/ClubSpots")
local HouseRules = require("../../npc/HouseRules")
local BuildNames = require("../../build/BuildNames")
local ClubLifeGeo = require("../ClubLifeGeo")
local ClubRigNames = require("../client/ClubRigNames")
local CoordVenueLamps = require("../client/CoordVenueLamps")
local HaloShow = require("../client/HaloShow")
local RaveRigNames = require("../client/RaveRigNames")
local RigCache = require("../client/RigCache")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end
-- the turned frame's round-off allowance: its world coordinates reach about 1.5e3 studs, where a double's spacing is
-- about 2.3e-13, so the frame's few products and sums stay near 1e-12; 1e-9 is a thousandfold over that and still far
-- under any distance the club is built to
local NEAR = 1e-9
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > NEAR then
		error(string.format("%s: expected %.12g, got %.12g", what, b, a), 2)
	end
end

local TURN = 2 * math.pi
-- an angle difference brought into [-pi, pi], so angles either side of the cut compare
local function angleGap(a: number, b: number): number
	return (a - b + math.pi) % TURN - math.pi
end

-- a test vector: X, Y, Z with the arithmetic RigCache's centre uses
type Vec = { X: number, Y: number, Z: number }
local VecMeta = {}
local function vec(x: number, y: number, z: number): Vec
	return setmetatable({ X = x, Y = y, Z = z }, VecMeta) :: any
end
VecMeta.__add = function(a: Vec, b: Vec): Vec
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
VecMeta.__div = function(a: Vec, n: number): Vec
	return vec(a.X / n, a.Y / n, a.Z / n)
end

-- a module's source run with env's globals over the built-ins the two modules use
local BUILT_INS = table.freeze({ math = math, table = table, string = string, tonumber = tonumber, assert = assert })
local function loadText(src: string, name: string, env: { [string]: any }): any
	local chunk = assert(loadstring(src, name))
	setfenv(chunk, setmetatable(env, { __index = BUILT_INS }) :: any)
	return chunk()
end
-- BuildingFrame with the test vector as Vector3
local BuildingFrame = loadText(frameSrc, "BuildingFrame", { Vector3 = { new = vec } })
local REQUIRES: { [string]: any } = {
	["./ClubRigNames"] = ClubRigNames,
	["./ClubRigConfig"] = {},
	["./CoordVenueLamps"] = CoordVenueLamps,
	["./LaserAims"] = {},
	["./LaserSystem"] = {},
	["../DalbitShared/BuildNames"] = BuildNames,
	["../DalbitShared/BuildingFrame"] = BuildingFrame,
	["../DalbitShared/Kit"] = Kit,
}
local ClubRigFixtures = loadText(fixturesSrc, "ClubRigFixtures", {
	require = function(path: string): any
		return assert(REQUIRES[path], "club_frame: unexpected require " .. path)
	end,
})

-- every field 0: nothing moves
local IDENTITY = table.freeze({ plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 })
-- a turned, raised frame
local TURNED = table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
local HEIGHT = 7 -- the test points' plan z

-- a plan point's world point on frame f, as a test vector
local function onFrame(f: any, x: number, y: number, z: number): Vec
	return vec(BuildingFrame.plateToWorld(f, x, y, z))
end

-- the plan points round (CX, CY): a 3-4-5 ring of integer offsets, its mean exactly the centre, with points due
-- east, west, north and south of it (the angle's cut); and a ring with no point near angle 0, for the turned frame
local CX, CY = 52, 40
local function axisRing(r: number): { { number } }
	local out = {}
	for _, o in { { 5, 0 }, { 4, 3 }, { 0, 5 }, { -3, 4 }, { -5, 0 }, { -4, -3 }, { 0, -5 }, { 3, -4 } } do
		table.insert(out, { CX + r * o[1], CY + r * o[2] })
	end
	return out
end
local function offRing(r: number): { { number } }
	local out = {}
	for j = 0, 6 do
		local a = TURN * (j + 0.5) / 7
		table.insert(out, { CX + r * math.cos(a), CY + r * math.sin(a) })
	end
	return out
end

-- RigCache over a rig whose halo rings hold Glow parts at the given world points (no corona, no other part)
local RIG = RaveRigNames.Rig
local BASE_PART = "BasePart" -- the class glowsOf keeps (IsA), a Roblox class with no name table of the club's
local function cacheOf(rings: { { Vec } }, f: any): RigCache.Cache
	local pit: any = setmetatable({ Y = 0 }, {
		__add = function(a: any): any
			return a
		end,
		__sub = function(a: any): any
			return a
		end,
		__div = function(a: any): any
			return a
		end,
	})
	local R = RaveRigNames.RigAttr
	local rigScript: any = {
		GetAttribute = function(_: any, name: string): any
			return if name == R.PitBox then { Position = pit } elseif name == R.PitSize then pit else 1
		end,
	}
	local ringModels: { [string]: any } = {}
	for i, points in rings do
		local parts = {}
		for _, p in points do
			table.insert(parts, {
				Name = RIG.Glow,
				Position = p,
				Color = 0,
				IsA = function(_: any, class: string): boolean
					return class == BASE_PART
				end,
			})
		end
		ringModels[RIG.RingPrefix .. i] = {
			GetChildren = function(): { any }
				return parts
			end,
		}
	end
	local halo: any = {
		FindFirstChild = function(_: any, name: string): any
			return ringModels[name]
		end,
	}
	local rigModel: any = {
		FindFirstChild = function(_: any, name: string): any
			return if name == RIG.Halo then halo else nil
		end,
	}
	local function plateDir(wx: number, wz: number): (number, number)
		local x, y = BuildingFrame.worldVectorToPlate(f, wx, 0, wz)
		return x, y
	end
	return RigCache.build(rigModel, rigScript, {} :: any, function() end, Kit.ClubLife.Show.Flash, plateDir)
end
local HALO_RINGS = #HaloShow.RINGS - 1

test("RigCache, identity frame: each segment's u is today's angle round the rings' mean, bit for bit", function()
	local rings: { { Vec } } = {}
	for i = 1, HALO_RINGS do
		rings[i] = {}
		for _, q in axisRing(i) do
			table.insert(rings[i], Kit.world(q[1], q[2], HEIGHT))
		end
	end
	-- today's centre: the sum of the rings' positions in order, over their count
	local sx, sz, n = 0, 0, 0
	for i = 1, HALO_RINGS do
		for _, p in rings[i] do
			sx, sz, n = sx + p.X, sz + p.Z, n + 1
		end
	end
	local midX, midZ = sx / n, sz / n
	local worldRings: { { Vec } } = {}
	for i, points in rings do
		worldRings[i] = {}
		for _, p in points do
			table.insert(worldRings[i], vec(p.X, p.Y, p.Z))
		end
	end
	local c = cacheOf(worldRings, IDENTITY)
	eq(#c.loop, n, "segments")
	for _, e in c.loop do
		local pos = e.part.Position
		eq(e.u, (math.atan2(-(pos.Z - midZ), pos.X - midX) / TURN) % 1, "u of " .. pos.X .. ", " .. pos.Z)
	end
end)

test("RigCache, turned frame: each segment's u is its plan angle, in the plan's order", function()
	local plans: { { { number } } } = {}
	local rings: { { Vec } } = {}
	for i = 1, HALO_RINGS do
		plans[i] = offRing(10 + i)
		rings[i] = {}
		for _, q in plans[i] do
			table.insert(rings[i], onFrame(TURNED, q[1], q[2], HEIGHT))
		end
	end
	local c = cacheOf(rings, TURNED)
	local k = 0
	for i = 1, HALO_RINGS do
		-- the ring's plan angles round the centre, rising
		local us: { number } = {}
		for _, q in plans[i] do
			table.insert(us, (math.atan2(q[2] - CY, q[1] - CX) / TURN) % 1)
		end
		table.sort(us)
		for j, u in us do
			local e = c.loop[k + j]
			eq(e.ring, HaloShow.RINGS[i], "segment " .. (k + j) .. "'s ring")
			eq(e.i, j, "segment " .. (k + j) .. "'s place")
			near(e.u, u, "ring " .. i .. " segment " .. j .. "'s u")
		end
		k += #us
	end
	eq(#c.loop, k, "segments")
end)

test("ClubRigFixtures.around, identity frame: today's angle bit for bit, the cut's points included", function()
	local mid = vec(CX, HEIGHT, -CY)
	for _, q in axisRing(3) do
		local o = vec(q[1], HEIGHT, -q[2])
		eq(
			ClubRigFixtures.around(IDENTITY, o, mid),
			math.atan2(mid.Z - o.Z, o.X - mid.X),
			"around " .. q[1] .. ", " .. q[2]
		)
	end
	eq(ClubRigFixtures.around(IDENTITY, mid, mid), math.atan2(0, 0), "the middle itself")
end)

test("ClubRigFixtures.around, turned frame: the plan angle round the middle", function()
	local mid = onFrame(TURNED, CX, CY, HEIGHT)
	for _, q in offRing(6) do
		local o = onFrame(TURNED, q[1], q[2], HEIGHT)
		local want = math.atan2(q[2] - CY, q[1] - CX)
		near(angleGap(ClubRigFixtures.around(TURNED, o, mid), want), 0, "around " .. q[1] .. ", " .. q[2])
	end
end)

-- ClubLifeGeo's mappings on frame f, the floor and plinth heights the tests' own
local Z_LOWER, Z_DJ = 0.5, 2.25
local function mappingsOn(f: any)
	return ClubLifeGeo.mappings(setmetatable({ Building = f }, { __index = Kit }) :: any, BuildingFrame, Z_LOWER, Z_DJ)
end
local SAMPLES = { { 0, 0 }, { 3.5, -2.25 }, { -17, 41.5 }, { 123.25, 0 }, { 0, -88 } }

test("ClubLifeGeo.mappings, identity frame: Kit.world's points, directions and plan bit for bit", function()
	local djSpot, worldDir, planOf, routeFeet = mappingsOn(IDENTITY)
	local origin = Kit.world(0, 0, 0)
	local function minus(a: any, b: any): Vec
		return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
	end
	local east, north = minus(Kit.world(1, 0, 0), origin), minus(Kit.world(0, 1, 0), origin)
	local function same(a: any, b: any, what: string)
		eq(a.X, b.X, what .. " X")
		eq(a.Y, b.Y, what .. " Y")
		eq(a.Z, b.Z, what .. " Z")
	end
	for _, p in SAMPLES do
		local at = p[1] .. ", " .. p[2]
		same(djSpot(p), Kit.world(p[1], p[2], Z_DJ), "djSpot " .. at)
		same(worldDir(p), minus(Kit.world(p[1], p[2], 0), origin), "worldDir " .. at)
		same(routeFeet({ x = p[1], y = p[2], walk = true }), Kit.world(p[1], p[2], Z_LOWER), "walked feet " .. at)
		same(routeFeet({ x = p[1], y = p[2], walk = false }), Kit.world(p[1], p[2], Z_DJ), "booth feet " .. at)
		local w = vec(p[1] - 6, HEIGHT, p[2] + 9)
		local d = minus(w, origin)
		local x, y = planOf(w :: any)
		eq(x, d.X * east.X + d.Y * east.Y + d.Z * east.Z, "planOf x " .. at)
		eq(y, d.X * north.X + d.Y * north.Y + d.Z * north.Z, "planOf y " .. at)
	end
end)

test(
	"ClubLifeGeo.mappings, turned frame: the frame's heights and turn, and planOf undoes djSpot and routeFeet",
	function()
		local djSpot, worldDir, planOf, routeFeet = mappingsOn(TURNED)
		local r = math.rad(TURNED.yaw)
		for _, p in SAMPLES do
			local at = p[1] .. ", " .. p[2]
			local spot = djSpot(p)
			near(spot.Y, TURNED.y0 + Z_DJ, "djSpot height " .. at)
			local x, y = planOf(spot)
			near(x, p[1], "planOf(djSpot) x " .. at)
			near(y, p[2], "planOf(djSpot) y " .. at)
			local walked = routeFeet({ x = p[1], y = p[2], walk = true })
			near(walked.Y, TURNED.y0 + Z_LOWER, "walked feet height " .. at)
			x, y = planOf(walked)
			near(x, p[1], "planOf(walked feet) x " .. at)
			near(y, p[2], "planOf(walked feet) y " .. at)
			near(routeFeet({ x = p[1], y = p[2], walk = false }).Y, TURNED.y0 + Z_DJ, "booth feet height " .. at)
			-- a plan direction turned by the yaw about world +Y: plan +x to (cos, 0, -sin), plan +y to (-sin, 0, -cos)
			local d = worldDir(p)
			near(d.X, p[1] * math.cos(r) - p[2] * math.sin(r), "worldDir X " .. at)
			near(d.Y, 0, "worldDir Y " .. at)
			near(d.Z, -(p[1] * math.sin(r) + p[2] * math.cos(r)), "worldDir Z " .. at)
		end
		-- the site point stands under the plate point it names
		local x, y = planOf(vec(TURNED.siteX, TURNED.y0, -TURNED.siteY) :: any)
		near(x, TURNED.plateX, "the site point's plan x")
		near(y, TURNED.plateY, "the site point's plan y")
	end
)

-- ClubLifeGeo.new on frame f: its source with a test Vector2 and its own requires, Kit's frame f
local GEO_REQUIRES: { [string]: any } = {
	["./ClubLifeNames"] = require("../ClubLifeNames"),
	["./ClubLifeRules"] = require("../ClubLifeRules"),
	["./B2B"] = require("../B2B"),
	["./ClubLifeVenue"] = require("../ClubLifeVenue"),
}
local GeoOnStubs = loadText(geoSrc, "ClubLifeGeo", {
	require = function(path: string): any
		return assert(GEO_REQUIRES[path], "club_frame: unexpected ClubLifeGeo require " .. path)
	end,
	Vector2 = {
		new = function(x: number, y: number): any
			return { X = x, Y = y }
		end,
	},
})
local function key(i: number): string
	return "spot " .. i
end
local function geoOn(f: any): any
	return GeoOnStubs.new({
		Kit = setmetatable({ Building = f }, { __index = Kit }) :: any,
		Plan = Plan,
		BuildingFrame = BuildingFrame,
		ClubSpots = ClubSpots,
		HouseRules = HouseRules,
		keys = { pit = key, vip = key },
	})
end

-- the plate boxes and the pit's plate centre, which no frame moves
local function plateFields(geo: any, what: string)
	local lo, hi = Kit.clubPlate()
	for _, axis in { "X", "Y", "Z" } do
		eq(geo.clubMin[axis], lo[axis], what .. " clubMin " .. axis)
		eq(geo.clubMax[axis], hi[axis], what .. " clubMax " .. axis)
	end
	local v, vw = Plan.VESTIBULE, Plan.VESTIBULE_WALL
	eq(geo.vestMin.X, v[1], what .. " vestMin X")
	eq(geo.vestMin.Y, v[2] - vw, what .. " vestMin Y")
	eq(geo.vestMin.Z, Plan.Z_LOWER, what .. " vestMin Z")
	eq(geo.vestMax.X, v[3] + vw, what .. " vestMax X")
	eq(geo.vestMax.Y, v[4] + vw, what .. " vestMax Y")
	eq(geo.vestMax.Z, Plan.Z_LOWER_CEIL, what .. " vestMax Z")
	local pit = ClubSpots.pit(Plan)
	eq(geo.pitPlate.X, pit.x, what .. " pit x")
	eq(geo.pitPlate.Y, pit.y, what .. " pit y")
	eq(geo.pitPlate.Z, pit.z, what .. " pit z")
	local dn = Plan.DANCE
	eq(geo.pitRadii.X, (dn[3] - dn[1]) / 2, what .. " pit radius x")
	eq(geo.pitRadii.Y, (dn[4] - dn[2]) / 2, what .. " pit radius y")
end

test(
	"ClubLifeGeo.new, identity frame: the plate boxes, and the pit's centre and spots at Kit.world's points",
	function()
		local geo = geoOn(IDENTITY)
		plateFields(geo, "identity")
		local pit = ClubSpots.pit(Plan)
		local function kitWorld(x: number, y: number, z: number): Vec
			return vec(x, Kit.Y0 + z, -y)
		end
		local c = kitWorld(pit.x, pit.y, pit.z)
		eq(geo.pitCenter.X, c.X, "pit centre X")
		eq(geo.pitCenter.Y, c.Y, "pit centre Y")
		eq(geo.pitCenter.Z, c.Z, "pit centre Z")
		local want = ClubSpots.spots(Plan, kitWorld, Kit.ClubLife)
		eq(#geo.pitArea.spots, #want, "pit spots")
		for i, w in want do
			local p = geo.pitArea.spots[i]
			eq(p.X, w.X, "pit spot " .. i .. " X")
			eq(p.Y, w.Y, "pit spot " .. i .. " Y")
			eq(p.Z, w.Z, "pit spot " .. i .. " Z")
		end
		local vip = ClubSpots.vipSpots(Plan, kitWorld)
		for i, w in vip do
			eq(geo.vipArea.spots[i].X, w.X, "VIP spot " .. i .. " X")
			eq(geo.vipArea.spots[i].Z, w.Z, "VIP spot " .. i .. " Z")
		end
	end
)

test(
	"ClubLifeGeo.new, turned frame: the plate boxes as the plan's, the pit's centre and spots through the frame",
	function()
		local geo = geoOn(TURNED)
		plateFields(geo, "turned")
		local pit = ClubSpots.pit(Plan)
		local x, y, z = BuildingFrame.toPlate(TURNED, geo.pitCenter)
		near(x, pit.x, "pit centre plan x")
		near(y, pit.y, "pit centre plan y")
		near(z, pit.z, "pit centre plan z")
		local grid = ClubSpots.spots(Plan, function(px: number, py: number, pz: number): Vec
			return vec(px, py, pz)
		end, Kit.ClubLife)
		for i, g in grid do
			x, y, z = BuildingFrame.toPlate(TURNED, geo.pitArea.spots[i])
			near(x, g.X, "pit spot " .. i .. " plan x")
			near(y, g.Y, "pit spot " .. i .. " plan y")
			near(z, g.Z, "pit spot " .. i .. " plan z")
		end
	end
)

-- ClubRigHaze's pit footprint: ClubRigHaze exports only step, so the footprint is read where its field's make hands it
-- on, through a ClubRave whose hazeField keeps its pit argument and gives no columns. ClubRigHaze, OnFrame and a second
-- BuildingFrame run under seoul_mock's stand-ins, whose CFrame turns (the test vector above has no CFrame); Kit's frame
-- is set per case, so the identity case takes ClubRigHaze's own identity path.
local Mock = require("../../context/tests/seoul_mock")
local ClubNames = require("../client/ClubNames")
local MockVector3: any = Mock.load("return Vector3", "Vector3", {})
local MockFrame: any = Mock.load(frameSrc, "BuildingFrame", {})
local OnFrame: any = Mock.load(onFrameSrc, "OnFrame", {
	["../BuildNames"] = BuildNames,
	["../Kit"] = Kit,
	["../BuildingFrame"] = MockFrame,
})
local HAZE, GEO, CLASS = ClubRigNames.Haze, ClubNames.Geometry, ClubRigNames.Class

-- the pit's box in construction space (Kit.world's X = plan x, Z = -plan y): Plan.DANCE's rect, off the frame's anchor
-- and longer north to south than east to west, from the lower floor to its ceiling; and its construction rect
local DANCE = Plan.DANCE
local PIT_LO = MockVector3.new(DANCE[1], Kit.Y0 + Plan.Z_LOWER, -DANCE[4])
local PIT_HI = MockVector3.new(DANCE[3], Kit.Y0 + Plan.Z_LOWER_CEIL, -DANCE[2])
local PIT_RECT = { DANCE[1], -DANCE[4], DANCE[3], -DANCE[2] }

-- the pit rects ClubRigHaze's make hands ClubRave.hazeField in one step on frame f, with PitBox box and PitSize size
local function pitRects(f: any, box: any, size: any): { { number } }
	local rects: { { number } } = {}
	local frameKit: any = setmetatable({ Building = f }, { __index = Kit })
	local ClubRigHaze: any = Mock.load(hazeSrc, "ClubRigHaze", {
		ClubNames = ClubNames,
		ClubRave = {
			hazeField = function(_x0: number, _z0: number, _x1: number, _z1: number, pit: { number }): { any }
				table.insert(rects, pit)
				return {}
			end,
		},
		ClubRigHook = {
			warnOnce = function(_: any, message: string)
				error("ClubRigHaze warned: " .. message)
			end,
		},
		ClubRigNames = ClubRigNames,
		ClubRigState = {},
		["../DalbitShared/BuildingFrame"] = MockFrame,
		["../DalbitShared/Kit"] = frameKit,
	})
	-- ClubLife's haze values at Kit's, with no patches (a patch is an Instance, and the footprint is all this reads)
	local attrs: { [string]: any } = {}
	local hazeNames: { [string]: string } = HAZE
	for hazeKey, name in hazeNames do
		attrs[name] = Kit.ClubLife.Rave.Haze[hazeKey]
	end
	attrs[HAZE.Patches] = 0
	attrs[GEO.ClubMin], attrs[GEO.ClubMax] = Kit.clubPlate()
	local emitter = {
		IsA = function(_: any, class: string): boolean
			return class == CLASS.ParticleEmitter
		end,
	}
	local state: any = {
		cfg = { pitBox = box, pitSize = size, hazeBright = 1, hazeBurst = 0 },
		life = {
			GetAttribute = function(_: any, name: string): any
				return attrs[name]
			end,
		},
		fx = {
			hazes = {},
			mists = {},
			hazeBand = {
				FindFirstChildOfClass = function(_: any, class: string): any
					return if class == CLASS.ParticleEmitter then emitter else nil
				end,
			},
		},
		field = {},
		hazeFrame = {},
		open = 0,
		breath = 1,
		off = false,
		t = 0,
	}
	ClubRigHaze.step(state)
	return rects
end

-- the one pit rect of a step is the pit box's construction rect
local function footprintIs(rects: { { number } }, what: string)
	eq(#rects, 1, what .. ": hazeField's calls")
	for i, v in PIT_RECT do
		near(rects[1][i], v, what .. " footprint " .. i)
	end
end

test("ClubRigHaze's pit footprint, identity frame: the pit box's construction rect", function()
	local box, size = OnFrame.box(PIT_LO, PIT_HI)
	footprintIs(pitRects(IDENTITY, box, size), "identity")
end)

test("ClubRigHaze's pit footprint, turned frame: the stamped box (F * its box) gives the same rect back", function()
	local F = MockFrame.cframe(TURNED, Kit.Y0)
	-- F carries each floor corner of the box to where BuildingFrame's numbers put its plate point, and the corners'
	-- world extent is not the construction rect, so the footprint below has the frame to undo
	local wx0, wz0, wx1, wz1 = math.huge, math.huge, -math.huge, -math.huge
	for _, cx in { PIT_LO.X, PIT_HI.X } do
		for _, cz in { PIT_LO.Z, PIT_HI.Z } do
			local w = F * MockVector3.new(cx, PIT_LO.Y, cz)
			local x, y, z = MockFrame.plateToWorld(TURNED, cx, -cz, PIT_LO.Y - Kit.Y0)
			local at = cx .. ", " .. cz
			near(w.X, x, "F's corner X " .. at)
			near(w.Y, y, "F's corner Y " .. at)
			near(w.Z, z, "F's corner Z " .. at)
			wx0, wz0, wx1, wz1 = math.min(wx0, w.X), math.min(wz0, w.Z), math.max(wx1, w.X), math.max(wz1, w.Z)
		end
	end
	local moved = math.max(
		math.abs(wx0 - PIT_RECT[1]),
		math.abs(wz0 - PIT_RECT[2]),
		math.abs(wx1 - PIT_RECT[3]),
		math.abs(wz1 - PIT_RECT[4])
	)
	if moved <= NEAR then
		error("the turned box's world extent is its construction rect: the frame moves nothing")
	end
	local box, size = OnFrame.box(PIT_LO, PIT_HI)
	footprintIs(pitRects(TURNED, F * box, size), "turned")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAIL " .. table.concat(failed, ", "))
end
