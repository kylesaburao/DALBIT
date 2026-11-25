--!strict
-- CoordSites: each venue's real fixture sites and anchors, the inputs FixtureOrders.build and HeadLooks.build take (brief 85
-- items 2 and 5), built from the venue's own runtime lists so every id and index is the one the fixture is addressed by at
-- runtime. Pure: the caller passes the plan, the laser layout's emitters and the head manifest in. It reads no Kit.
-- Frames: a Site's position and planAnchors are in the plan frame (x east, y north; z unused), FixtureOrders' frame.
-- worldAnchors are in the heads' manifest frame (ShowTypes.Vec3, Fixture.position's: x = plan x, y = the floor's height,
-- z = -plan y), HeadLooks' frame. Pass planAnchors to FixtureOrders.build and worldAnchors to HeadLooks.build.
-- Ids and indices: a FixtureRef's index is its 1-based place in its layer's own runtime list, its id the key that list
-- addresses it by. Per layer:
--   Lasers   the laser layout's emitters (LaserEngine.rig's value.layout.emitters, the live ones in azimuth order, the order
--            the engine's frame indexes): id the emitter's id (ECLIPSE: RigRows.eclipseId, "Booth1", "Walls3", "Stacks2";
--            the stadium: the row's BindingKey, "Laser001"), position its lens in plan
--   Heads    the head manifest's fixtures (EclipseManifest.build, SeoulManifest.build, in order): id the fixture's id
--            (ECLIPSE "outer_0", "flood_22.5"; the stadium the row's Id), position the tilt axis in plan (x, -z)
--   ECLIPSE's own, in the Plan's list order: Wash the pars, "Par" .. plan angle (Plan.WASH_PARS, on the outer halo oval);
--            Strobes "Strobe" .. plan angle (Plan.HALO_OUTER_STROBES on the outer oval, then Plan.HALO_INNER_STROBES on the
--            inner); Led the eight elements (CoordSites.LedId, in that order: the DJ light at the stage point, the wall at
--            the middle of Plan.CLUB_LED_WALL, the halo's four arcs on the outer oval at plan angles 0, 90, 180 and 270,
--            the inner ring and the corona at their ovals' centres)
--   the stadium's, in the plan rows' order (Production.Fixtures), id the row's BindingKey (the built model's Name), azimuth
--            the row's Azimuth and pylon its Pylon (0 for a ring row): Wash the Wash rows; Led the LedStrip rows; LedBars the
--            LedBar rows; Strobes one per LedBar row (the bars' own lens lights, StadiumStrobes: the stadium has no other
--            strobe), the bar's id and place. A laser or head carries the azimuth and pylon of its row too
-- Anchors: ECLIPSE's dj is the dance floor's edge in front of the DJ on the room axis (Plan.DANCE inset by Plan.DANCE_STEP
-- on the DJ's side, at the room's axis row: LaserCoordEclipse.meetPoint, the lasers' meeting point), at floor height (Plan.CLUB_LASER_FLOOR's z); centre is Plan.CLUB_LASER_FLOOR;
-- the mirror line is the room axis, its normal the axis turned a quarter turn clockwise (north in the plan). The stadium's
-- centre is Production.Anchors.FloorCentre and its front the main DJ set's facing (LaserVenueInput.stageFront, passed in as
-- radians): dj is the point AXIS_STEP studs ahead of the centre on the front (it only gives the room axis) and the mirror
-- line's normal is the front direction, so Halves is the front half then the back.
-- API:
--   CoordSites.eclipse(plan, emitters, manifest) -> Outcome<VenueSites>
--   CoordSites.stadium(plan, emitters, manifest, front) -> Outcome<VenueSites>
--     the venue's sites in layer order Lasers, Heads, then the rest as above; InvalidInput for a repeated id in a layer, a
--     stadium laser or head the plan's rows don't hold, or (ECLIPSE) a DJ edge on the centre, which has no room axis
--   CoordSites.LedId: the ECLIPSE LED elements' ids
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_sites.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.CoordSites. Mirror of studio/club/client/Show/Coord/CoordSites.luau.
local CoordNames = require("./CoordNames")
local CoordTypes = require("./CoordTypes")
local LaserCoordEclipse = require("../Laser/LaserCoordEclipse")
local LaserVenueInput = require("../Laser/LaserVenueInput")
local RigTypes = require("../../RigTypes")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type Site = CoordTypes.Site
type Anchors = CoordTypes.Anchors
type Vec3 = CoordTypes.Vec3
type Emitter = RigTypes.Emitter
type Manifest = ShowTypes.Manifest

-- the Plan fields ECLIPSE's sites and anchors read (render_plan.py's tuples)
export type EclipsePlan = {
	HALO_OUTER: { number },
	HALO_INNER: { number },
	CORONA: { number },
	WASH_PARS: { number },
	HALO_OUTER_STROBES: { number },
	HALO_INNER_STROBES: { number },
	CLUB_LASER_STAGE: { number },
	CLUB_LASER_FLOOR: { number },
	CLUB_LED_WALL: { number },
	DANCE: { number },
	DANCE_STEP: number,
}
export type StadiumPlan = LaserVenueInput.StadiumPlan
export type VenueSites = { sites: { Site }, planAnchors: Anchors, worldAnchors: Anchors }

local LAYER = CoordNames.Layer
-- the stadium's front point's distance from its centre: the room axis needs a direction only, so one stud
local AXIS_STEP = 1
-- the indices of an oval's { cx, cy, rx, ry } and of a plan rectangle's { x0, y0, x1, y1 }
local CX, CY, RX, RY = 1, 2, 3, 4
local X0, Y0, X1, Y1 = 1, 2, 3, 4
local X, Y, Z = 1, 2, 3
-- the plan angles of the halo's four LED arcs on the outer oval, degrees
local HALO_ARCS = table.freeze({ E = 0, N = 90, W = 180, S = 270 })
local PAR_PREFIX = "Par"
local STROBE_PREFIX = "Strobe"
local ANGLE_FORMAT = "%g"

local LED_ID = table.freeze({
	Dj = "dj",
	Wall = "wall",
	HaloE = "haloE",
	HaloN = "haloN",
	HaloW = "haloW",
	HaloS = "haloS",
	Inner = "inner",
	Corona = "corona",
})

local CoordSites = {}
CoordSites.LedId = LED_ID

local function invalid(): Outcome<VenueSites>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

local function plan2(x: number, y: number): Vec3
	return { x = x, y = y, z = 0 }
end

-- a point of a plan oval { cx, cy, rx, ry } at a plan angle in degrees
local function onOval(oval: { number }, degrees: number): Vec3
	local radians = math.rad(degrees)
	return plan2(oval[CX] + oval[RX] * math.cos(radians), oval[CY] + oval[RY] * math.sin(radians))
end

-- appends a site as the next of its layer; false when the layer already holds the id
local function add(
	sites: { Site },
	counts: { [string]: number },
	seen: { [string]: boolean },
	layer: string,
	id: string,
	position: Vec3,
	azimuth: number?,
	pylon: number?
): boolean
	local key = layer .. "\0" .. id
	if seen[key] then
		return false
	end
	seen[key] = true
	local index = (counts[layer] or 0) + 1
	counts[layer] = index
	table.insert(
		sites,
		{ ref = { layer = layer, index = index, id = id }, position = position, azimuth = azimuth, pylon = pylon }
	)
	return true
end

-- the laser layout's emitters and the manifest's heads, in their runtime order; rowOf (nil: ECLIPSE) gives a stadium
-- fixture's plan row by the key its runtime list holds it by
type RowOf = (key: string) -> { Azimuth: number, Pylon: number }?

local function addRuntime(
	sites: { Site },
	counts: { [string]: number },
	seen: { [string]: boolean },
	emitters: { Emitter },
	manifest: Manifest,
	laserRow: RowOf?,
	headRow: RowOf?
): boolean
	local ok = true
	for _, emitter in emitters do
		local row = if laserRow ~= nil then laserRow(emitter.id) else nil
		if laserRow ~= nil and row == nil then
			return false
		end
		local azimuth, pylon = if row ~= nil then row.Azimuth else nil, if row ~= nil then row.Pylon else nil
		ok = add(
			sites,
			counts,
			seen,
			LAYER.Lasers,
			emitter.id,
			plan2(emitter.position.x, emitter.position.y),
			azimuth,
			pylon
		) and ok
	end
	for _, head in manifest.fixtures do
		local row = if headRow ~= nil then headRow(head.id) else nil
		if headRow ~= nil and row == nil then
			return false
		end
		local azimuth, pylon = if row ~= nil then row.Azimuth else nil, if row ~= nil then row.Pylon else nil
		-- the manifest frame is x = plan x, z = -plan y
		ok = add(sites, counts, seen, LAYER.Heads, head.id, plan2(head.position.x, -head.position.z), azimuth, pylon)
			and ok
	end
	return ok
end

function CoordSites.eclipse(plan: EclipsePlan, emitters: { Emitter }, manifest: Manifest): Outcome<VenueSites>
	local sites: { Site } = {}
	local counts: { [string]: number } = {}
	local seen: { [string]: boolean } = {}
	local ok = addRuntime(sites, counts, seen, emitters, manifest, nil, nil)
	local function put(layer: string, id: string, at: Vec3)
		ok = add(sites, counts, seen, layer, id, at, nil, nil) and ok
	end
	for _, degrees in plan.WASH_PARS do
		put(LAYER.Wash, PAR_PREFIX .. string.format(ANGLE_FORMAT, degrees), onOval(plan.HALO_OUTER, degrees))
	end
	for _, degrees in plan.HALO_OUTER_STROBES do
		put(LAYER.Strobes, STROBE_PREFIX .. string.format(ANGLE_FORMAT, degrees), onOval(plan.HALO_OUTER, degrees))
	end
	for _, degrees in plan.HALO_INNER_STROBES do
		put(LAYER.Strobes, STROBE_PREFIX .. string.format(ANGLE_FORMAT, degrees), onOval(plan.HALO_INNER, degrees))
	end
	local stage, wall = plan.CLUB_LASER_STAGE, plan.CLUB_LED_WALL
	put(LAYER.Led, LED_ID.Dj, plan2(stage[X], stage[Y]))
	put(LAYER.Led, LED_ID.Wall, plan2((wall[X0] + wall[X1]) / 2, (wall[Y0] + wall[Y1]) / 2))
	put(LAYER.Led, LED_ID.HaloE, onOval(plan.HALO_OUTER, HALO_ARCS.E))
	put(LAYER.Led, LED_ID.HaloN, onOval(plan.HALO_OUTER, HALO_ARCS.N))
	put(LAYER.Led, LED_ID.HaloW, onOval(plan.HALO_OUTER, HALO_ARCS.W))
	put(LAYER.Led, LED_ID.HaloS, onOval(plan.HALO_OUTER, HALO_ARCS.S))
	put(LAYER.Led, LED_ID.Inner, plan2(plan.HALO_INNER[CX], plan.HALO_INNER[CY]))
	put(LAYER.Led, LED_ID.Corona, plan2(plan.CORONA[CX], plan.CORONA[CY]))
	if not ok then
		return invalid()
	end

	local floor = plan.CLUB_LASER_FLOOR
	-- the dance floor's DJ-side edge on the room axis row, the lasers' meeting point (LaserCoordEclipse.meetPoint, its one
	-- derivation); the room axis runs from it to the centre
	local djX, djY = LaserCoordEclipse.meetPoint(plan.DANCE, plan.DANCE_STEP)
	local axisX, axisY = floor[X] - djX, floor[Y] - djY
	local length = math.sqrt(axisX * axisX + axisY * axisY)
	if length == 0 then
		return invalid()
	end
	-- the axis turned a quarter turn clockwise
	local normalX, normalY = axisY / length, -axisX / length
	local height = floor[Z]
	return {
		ok = true,
		value = {
			sites = sites,
			planAnchors = {
				dj = plan2(djX, djY),
				centre = plan2(floor[X], floor[Y]),
				mirrorNormal = plan2(normalX, normalY),
			},
			worldAnchors = {
				dj = { x = djX, y = height, z = -djY },
				centre = { x = floor[X], y = height, z = -floor[Y] },
				mirrorNormal = { x = normalX, y = 0, z = -normalY },
			},
		},
	}
end

function CoordSites.stadium(
	plan: StadiumPlan,
	emitters: { Emitter },
	manifest: Manifest,
	front: number
): Outcome<VenueSites>
	local P = plan.Production
	local family = P.Names.Family
	local byKey: { [string]: { Azimuth: number, Pylon: number } } = {}
	local byId: { [string]: { Azimuth: number, Pylon: number } } = {}
	for _, row in P.Fixtures do
		byKey[row.BindingKey] = row
		byId[row.Id] = row
	end
	local sites: { Site } = {}
	local counts: { [string]: number } = {}
	local seen: { [string]: boolean } = {}
	local function ofKey(key: string)
		return byKey[key]
	end
	local function ofId(id: string)
		return byId[id]
	end
	local ok = addRuntime(sites, counts, seen, emitters, manifest, ofKey, ofId)
	for _, row in P.Fixtures do
		local at = plan2(row.Position.x, row.Position.y)
		local layer: string? = nil
		if row.Family == family.Wash then
			layer = LAYER.Wash
		elseif row.Family == family.LedStrip then
			layer = LAYER.Led
		elseif row.Family == family.LedBar then
			layer = LAYER.LedBars
			-- the bar's own lens light is the stadium's strobe
			ok = add(sites, counts, seen, LAYER.Strobes, row.BindingKey, at, row.Azimuth, row.Pylon) and ok
		end
		if layer ~= nil then
			ok = add(sites, counts, seen, layer, row.BindingKey, at, row.Azimuth, row.Pylon) and ok
		end
	end
	if not ok then
		return invalid()
	end

	local centre = P.Anchors.FloorCentre
	local cos, sin = math.cos(front), math.sin(front)
	-- the manifest's floor height: Root.z plus the centre's plan z (SeoulManifest's Y)
	local height = plan.Root.z + centre.z
	return {
		ok = true,
		value = {
			sites = sites,
			planAnchors = {
				dj = plan2(centre.x + AXIS_STEP * cos, centre.y + AXIS_STEP * sin),
				centre = plan2(centre.x, centre.y),
				mirrorNormal = plan2(cos, sin),
			},
			worldAnchors = {
				dj = { x = centre.x + AXIS_STEP * cos, y = height, z = -(centre.y + AXIS_STEP * sin) },
				centre = { x = centre.x, y = height, z = -centre.y },
				mirrorNormal = { x = cos, y = 0, z = -sin },
			},
		},
	}
end

return table.freeze(CoordSites)
