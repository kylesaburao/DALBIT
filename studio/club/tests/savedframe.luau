--!strict
-- Offline tests for ECLIPSE's saved show data on the Building's frame (studio/club/client/SavedFrame.luau, brief 66
-- answer 8): the manifest stays in construction terms and SavedFrame.pointOf carries the heads' aim points onto the
-- rig's place (VenueFrame over BuildingFrame), as RaveRigCones wires it. On a turned, raised frame (venueframe.luau's)
-- every fixture lands on its Plan ring on the turned plate, the heads' filled aims and levels are the identity frame's
-- with the frame's rigid motion applied (the Build's BuildingFrame.cframe, written out as numbers), and zone membership
-- follows the turn (a turned point carried back into saved terms is in its zone; read as it stands, it is not); a
-- construction datum comes off before the frame's height goes on. At the identity frame pointOf gives the maker
-- itself, so the aims are the saved ones bit for bit, and on Kit.Building's frame, whatever it is, each saved point
-- carried onto it and back is itself. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/savedframe.luau kit studio/npc/tests/kit.luau studio/club/client/VenueShow.luau studio/club/client/VenueTrack.luau studio/club/client/Show/ShowCore.luau studio/club/client/Show/ShowCompile.luau studio/club/client/EclipseShow.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau; the other sources load the real compile path through
-- prepared_parity_probe (as rave_show does). It prints one line per test and ends with the totals; it exits with an
-- error when a test fails. The frames and sample times are the test's own.
local BuildingFrame = require("../../build/BuildingFrame")
local VenueFrame = require("../client/VenueFrame")
local SavedFrame = require("../client/SavedFrame")
local RaveShow = require("../client/RaveShow")
local EclipseManifest = require("../client/EclipseManifest")
local Names = require("../client/EclipseShowNames")
local ShowTypes = require("../client/Show/ShowTypes")
local TrackData = require("../client/Show/TrackData")
local VenueStep = require("../client/VenueStep")
local VenueLists = require("../client/VenueLists")
local VenueNames = require("../client/VenueNames")
local Probe = require("./show/prepared_parity_probe")
local kitSrc, stubsHostSrc, venueSrc, trackSrc, coreSrc, compileSrc, eclipseSrc = ...
local Kit, Plan = require("./KitShim")(kitSrc, stubsHostSrc)
local compilePath = Probe.new(
	{ venue = venueSrc, track = trackSrc, core = coreSrc, compile = compileSrc, eclipse = eclipseSrc },
	{} :: Probe.SceneMemo
)
local Sessions = compilePath.module

type Vec3 = ShowTypes.Vec3
type Bus = RaveShow.Target<Vec3>

local passed, failed = 0, {}
-- the show's warnings, kept rather than printed (the fill test expects none)
local warnings: { string } = {}
local function emit(message: string)
	table.insert(warnings, message)
end

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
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

local TOL = 1e-9 -- studs: float error on a frame some 1,500 studs from the origin
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(string.format("%s: expected %.12f, got %.12f", what, b, a), 2)
	end
end
local function nearV(a: Vec3, b: Vec3, what: string)
	near(a.x, b.x, what .. " x")
	near(a.y, b.y, what .. " y")
	near(a.z, b.z, what .. " z")
end

-- the identity frame (every field 0: no turn, no offset), the test's own: BuildingFrame names no identity value
local IDENTITY: VenueFrame.Frame = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 }
-- the test's own turned, raised frame, kept apart from Kit so the turn is tested whatever Kit.Building holds
local TURNED: VenueFrame.Frame =
	{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
local turnedPlace = VenueFrame.place(BuildingFrame, TURNED)
local identityPlace = VenueFrame.place(BuildingFrame, IDENTITY)
-- song times sampled on the track: its start, inside and near its end
local SAMPLES = { 0, 0.5, 7.25, 16.05, 33.3, 61, 119.9 }
-- shares of a zone's half extents for its test points: well inside, and near its edge
local INSIDE_SHARES = { 0, 0.5, 0.95 }
-- a construction datum other than Kit.Y0, for the datum test
local OTHER_DATUM = 37.5

local function vec(x: number, y: number, z: number): Vec3
	return { x = x, y = y, z = z }
end

-- the maker each frame gives, as RaveRigCones builds it (identity from BuildingFrame.isIdentity of the place's frame)
local function makerOf(place: VenueFrame.Place): (number, number, number) -> Vec3
	return SavedFrame.pointOf(place, Kit.Y0, BuildingFrame.isIdentity(place.frame), vec)
end
local turnedPoint = makerOf(turnedPlace)

-- The Build's F (BuildingFrame.cframe(TURNED, Kit.Y0), which OnFrame sets the rig by), written out as numbers apart
-- from the plan-terms conversions: the construction point of the plate anchor to the origin, a turn by the yaw about
-- world +Y as CFrame.Angles(0, yaw, 0) turns (x, z) to (c x + s z, -s x + c z), then onto the site point at y0.
local function rigOnFrame(p: Vec3): Vec3
	local r = math.rad(TURNED.yaw)
	local c, s = math.cos(r), math.sin(r)
	local dx, dy, dz = p.x - TURNED.plateX, p.y - Kit.Y0, p.z + TURNED.plateY
	return vec(TURNED.siteX + c * dx + s * dz, TURNED.y0 + dy, -TURNED.siteY - s * dx + c * dz)
end

-- a live world point on the place carried back into saved (construction) terms: its plan point, then Kit.world's
local function toSaved(place: VenueFrame.Place, p: Vec3): Vec3
	local x, y, z = VenueFrame.toPlan(place, p.x, p.y, p.z)
	return vec(x, Kit.Y0 + z, -y)
end

-- whether p lies in zone's box (a floor box's height counted as its floor alone)
local function inZone(zone: ShowTypes.Zone, p: Vec3): boolean
	local c, h = zone.center, zone.halfExtents
	return math.abs(p.x - c.x) <= h.x + TOL and math.abs(p.y - c.y) <= h.y + TOL and math.abs(p.z - c.z) <= h.z + TOL
end

local manifest = EclipseManifest.build(Plan, Kit)
local heights = EclipseManifest.heights(Kit)
local zoneById: { [string]: ShowTypes.Zone } = {}
for _, z in manifest.zones do
	zoneById[z.id] = z
end
-- each ring zone's Plan oval {cx, cy, rx, ry}
local OVAL_OF = { [Names.Zone.Outer] = Plan.HALO_OUTER, [Names.Zone.Inner] = Plan.HALO_INNER }

test("pointOf at the identity frame is the maker itself, so the heads' aims are the saved ones bit for bit", function()
	-- catches: a float path at the identity (an add of 0 that turns -0 to 0, a round trip that moves a last bit)
	eq(rawequal(makerOf(identityPlace), vec), true, "the identity frame's maker")
end)

test("pointOf carries each saved point onto Kit.Building's frame (the plain maker only at the identity)", function()
	-- catches: Kit.Building's place built or read otherwise than the frames above
	local place = VenueFrame.place(BuildingFrame, Kit.Building)
	local point = makerOf(place)
	eq(rawequal(point, vec), BuildingFrame.isIdentity(Kit.Building), "Kit.Building's maker is the plain one")
	for _, f in manifest.fixtures do
		nearV(toSaved(place, point(f.position.x, f.position.y, f.position.z)), f.position, f.id .. " carried back")
	end
end)

test("the carrying rule at the identity frame gives each saved point back", function()
	-- catches: a swapped or sign-flipped axis or a wrong datum that the short cut above would hide
	local carry = SavedFrame.pointOf(identityPlace, Kit.Y0, false, vec)
	for _, f in manifest.fixtures do
		local p = f.position
		local w = carry(p.x, p.y, p.z)
		eq(w.x == p.x and w.y == p.y and w.z == p.z, true, f.id .. " given back")
	end
end)

test("every fixture lands on its Plan ring on the turned plate, at its tilt axis's height", function()
	-- catches: a mirrored plate (plan y's sign dropped), the height datum missed, the frame's yaw turned the wrong way
	for _, f in manifest.fixtures do
		local p = f.position
		local w = turnedPoint(p.x, p.y, p.z)
		nearV(w, rigOnFrame(p), f.id .. " on the rig's frame")
		local x, y, z = VenueFrame.toPlan(turnedPlace, w.x, w.y, w.z)
		local o = OVAL_OF[f.zoneId]
		assert(o ~= nil, f.id .. ": no Plan oval for zone " .. f.zoneId)
		local u, v = (x - o[1]) / o[3], (y - o[2]) / o[4]
		near(u * u + v * v, 1, f.id .. " on its Plan oval")
		near(z, heights.tiltAxis - Kit.Y0, f.id .. " at the tilt axis's plan height")
	end
	-- the rings' centres: the Plan oval's centre on the turned plate
	for id, o in OVAL_OF do
		local c = zoneById[id].center
		local w = turnedPoint(c.x, c.y, c.z)
		local x, y, z = BuildingFrame.plateToWorld(TURNED, o[1], o[2], c.y - Kit.Y0)
		nearV(w, vec(x, y, z), id .. "'s centre")
	end
end)

test("the construction datum comes off before the frame's height goes on", function()
	-- catches: a saved height read as a plan z without taking the datum off (hidden while Kit.Y0 is 0)
	local carry = SavedFrame.pointOf(turnedPlace, OTHER_DATUM, false, vec)
	for _, f in manifest.fixtures do
		local p = f.position
		local h = p.y - Kit.Y0
		local w, w0 = carry(p.x, OTHER_DATUM + h, p.z), turnedPoint(p.x, p.y, p.z)
		nearV(w, w0, f.id .. " on the other datum")
		near(w.y, TURNED.y0 + h, f.id .. "'s height over the frame's y0")
	end
end)

test("zone membership follows the turn: a turned point carried back is in its zone, the raw one is not", function()
	-- catches: a live point tested against the saved zones without carrying it back into saved terms
	local tried = 0
	for _, zone in manifest.zones do
		local c, h = zone.center, zone.halfExtents
		for _, a in INSIDE_SHARES do
			for _, b in INSIDE_SHARES do
				local p = vec(c.x + a * h.x, c.y - h.y, c.z - b * h.z)
				assert(inZone(zone, p), zone.id .. ": the test point is outside its own zone")
				local w = turnedPoint(p.x, p.y, p.z)
				eq(inZone(zone, toSaved(turnedPlace, w)), true, zone.id .. ": turned point carried back")
				eq(inZone(zone, w), false, zone.id .. ": turned point read as it stands")
				eq(inZone(zone, toSaved(turnedPlace, p)), false, zone.id .. ": its unturned counterpart carried back")
				tried += 1
			end
		end
	end
	eq(tried > 0, true, "zones tried")
end)

-- the heads over a venue session (as RaveRig wires them), the aim points made by point
local function newBus(): Bus
	return { heads = {}, aim = {}, headWhite = {} }
end
local headOf: { number } = {}
for i, f in manifest.fixtures do
	local n = tonumber(string.sub(f.bindingKey, #Names.HeadPrefix + 1))
	assert(n ~= nil, f.bindingKey .. ": no head number")
	headOf[i] = n
end
local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }
type Heads = { show: RaveShow.RaveShow<Vec3>, stepper: VenueStep.Stepper, bus: Bus }
local function headsOf(point: (number, number, number) -> Vec3): Heads
	local bus = newBus()
	for i, n in headOf do
		bus.heads[n] = i / #headOf
		bus.headWhite[n] = n % 2 == 0
	end
	local function levels(n: number): (number?, boolean)
		return bus.heads[n], bus.headWhite[n] == true
	end
	local source = RaveShow.baselineSource(manifest, levels, emit)
	assert(source ~= nil, "RaveShow.baselineSource failed")
	local session = Sessions.new({
		venueId = Names.Venue,
		show = Kit.ClubLife.Show,
		kit = Kit,
		manifest = manifest,
		hardTracks = Kit.Sound.Party.Eclipse,
		tracks = TrackData,
		baselineSource = source,
		warn = emit,
	})
	local made = RaveShow.new({
		manifest = manifest,
		kit = Kit,
		tracks = TrackData,
		levels = levels,
		point = point,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		warn = emit,
		scenes = session,
	})
	assert(made.ok, "RaveShow.new failed")
	return { show = made.value, stepper = VenueStep.new(session, TrackData, comfort), bus = bus }
end
local function fillAt(h: Heads, key: string, t: number): ShowTypes.Reason?
	VenueStep.begin(h.stepper, key, t, nil, false, h.show.forcedScene())
	return h.show.fill(h.bus, VenueStep.frame(h.stepper), t, comfort)
end

test("the heads' filled aims land on the turned rig, their levels and colours as today's", function()
	-- catches: an aim left in saved terms (the beams pointing at the old site), a head's light changed by the frame
	local venue = Kit.ShowVenues[VenueNames.Default]
	local keys =
		VenueLists.keys({ [VenueNames.Default] = venue }, Kit.Sound.Playlists, Kit.Sound.Party, VenueNames.Default)
	local key = keys[1]
	assert(key ~= nil, "ECLIPSE lists no track")
	local today, turned = headsOf(vec), headsOf(turnedPoint)
	local aimed = 0
	for _, t in SAMPLES do
		local r0, r1 = fillAt(today, key, t), fillAt(turned, key, t)
		eq(r1, r0, string.format("the reason at %g s", t))
		for i, n in headOf do
			local a0, a1 = today.bus.aim[n], turned.bus.aim[n]
			eq(a1 == nil, a0 == nil, string.format("head %d aimed at %g s", n, t))
			if a0 ~= nil and a1 ~= nil then
				local what = string.format("head %d at %g s", n, t)
				nearV(a1, rigOnFrame(a0), what .. ": the turned rig's aim")
				nearV(toSaved(turnedPlace, a1), a0, what .. ": carried back, today's aim")
				local o0, o1 = manifest.fixtures[i].position, rigOnFrame(manifest.fixtures[i].position)
				near(
					math.sqrt((a1.x - o1.x) ^ 2 + (a1.y - o1.y) ^ 2 + (a1.z - o1.z) ^ 2),
					math.sqrt((a0.x - o0.x) ^ 2 + (a0.y - o0.y) ^ 2 + (a0.z - o0.z) ^ 2),
					what .. ": its throw from its head"
				)
				aimed += 1
			end
			eq(turned.bus.heads[n], today.bus.heads[n], string.format("head %d's level at %g s", n, t))
			eq(turned.bus.headWhite[n], today.bus.headWhite[n], string.format("head %d's white at %g s", n, t))
		end
		eq(turned.bus.speed, today.bus.speed, string.format("the speed at %g s", t))
	end
	eq(aimed > 0, true, "aims compared")
	eq(table.concat(warnings, "; "), "", "the show's warnings")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("savedframe: " .. table.concat(failed, ", "))
end
