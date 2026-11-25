--!strict
-- CoordPatternSites: the real venues' fixture sites and built orders for the pattern data tests (brief 85 item 13), so
-- a test reads a plan's groups against FixtureOrders' output: ECLIPSE's 12 lasers (LaserVenueInput), 12 heads
-- (EclipseManifest), 4 pars, 6 strobes and 8 LED elements from the Plan, and the stadium's SeoulShowPlan rows (lasers,
-- heads, washes, LED strips as the LED layer and the LED bars as the LedBars layer, the spec's stadium strobes). Rules are Kit.ShowCoord.Orders'. Not a suite: the pattern tests require it.
--   CoordPatternSites.build(Kit, Plan) -> { eclipse: Orders, stadium: Orders }
--   CoordPatternSites.reducedFlaws(stages, reduceFadeBeats) -> { string }
--     what breaks the REDUCE MOTION rule in a reduced form's stages: a white colour, a lit strobe or LED bar plan, a
--     fire (fireBeats), or a level rise faster than a full fade over ReduceFadeBeats (a snap, or a fade, ramp or step
--     table step that rises quicker)
--   CoordPatternSites.values(Kit) -> Values
--     the pattern builds' values from Kit: the venue ids, Kit.ShowCoord.Grid.StepBeats and ReduceFadeBeats,
--     Kit.ClubLife.BarBeats and PhraseBeats, and Kit.ShowCoord.Landing's Brightness and BrightnessMax
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local EclipseManifest = require("../../client/EclipseManifest")
local FixtureOrders = require("../../client/Show/Coord/FixtureOrders")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")

type Site = CoordTypes.Site
type Orders = CoordTypes.Orders
type Anchors = CoordTypes.Anchors

local LAYER = CoordNames.Layer

local CoordPatternSites = {}

local function warn() end

local function point(x: number, y: number): CoordTypes.Vec3
	return { x = x, y = y, z = 0 }
end

-- a point of a plan oval { cx, cy, rx, ry } at a plan angle in degrees
local function onOval(oval: { number }, degrees: number): CoordTypes.Vec3
	local radians = math.rad(degrees)
	return point(oval[1] + oval[3] * math.cos(radians), oval[2] + oval[4] * math.sin(radians))
end

local function built(venue: string, sites: { Site }, anchors: Anchors, rules: CoordTypes.OrderRules): Orders
	local out = FixtureOrders.build(venue, sites, anchors, rules)
	assert(out.ok, venue .. ": FixtureOrders.build failed")
	return out.value
end

local function eclipse(Kit: any, Plan: any): Orders
	local id: string = Kit.ShowVenues.eclipse.Id
	local input = LaserVenueInput.eclipse(Plan, Kit, id, warn)
	assert(input ~= nil, "ECLIPSE's laser input")
	local sites: { Site } = {}
	local function add(layer: string, siteId: string, position: CoordTypes.Vec3)
		table.insert(sites, { ref = { layer = layer, index = #sites + 1, id = siteId }, position = position })
	end
	for _, emitter in input.emitters do
		add(LAYER.Lasers, emitter.id, point(emitter.position.x, emitter.position.y))
	end
	-- the manifest is in world frame: plan north is world -z
	for _, head in EclipseManifest.build(Plan, Kit).fixtures do
		add(LAYER.Heads, head.id, point(head.position.x, -head.position.z))
	end
	for _, degrees in Plan.WASH_PARS do
		add(LAYER.Wash, string.format("Par%g", degrees), onOval(Plan.HALO_OUTER, degrees))
	end
	for _, degrees in Plan.HALO_OUTER_STROBES do
		add(LAYER.Strobes, string.format("Strobe%g", degrees), onOval(Plan.HALO_OUTER, degrees))
	end
	for _, degrees in Plan.HALO_INNER_STROBES do
		add(LAYER.Strobes, string.format("Strobe%g", degrees), onOval(Plan.HALO_INNER, degrees))
	end
	-- the LED's eight elements, each at its centre
	add(LAYER.Led, "dj", point(Plan.CLUB_LASER_STAGE[1], Plan.CLUB_LASER_STAGE[2]))
	add(
		LAYER.Led,
		"wall",
		point((Plan.CLUB_LED_WALL[1] + Plan.CLUB_LED_WALL[3]) / 2, (Plan.CLUB_LED_WALL[2] + Plan.CLUB_LED_WALL[4]) / 2)
	)
	add(LAYER.Led, "haloE", onOval(Plan.HALO_OUTER, 0))
	add(LAYER.Led, "haloN", onOval(Plan.HALO_OUTER, 90))
	add(LAYER.Led, "haloW", onOval(Plan.HALO_OUTER, 180))
	add(LAYER.Led, "haloS", onOval(Plan.HALO_OUTER, 270))
	add(LAYER.Led, "inner", point(Plan.HALO_INNER[1], Plan.HALO_INNER[2]))
	add(LAYER.Led, "corona", point(Plan.CORONA[1], Plan.CORONA[2]))
	local anchors: Anchors = {
		dj = point(Plan.CLUB_LASER_STAGE[1], Plan.CLUB_LASER_STAGE[2]),
		centre = point(Plan.CLUB_LASER_FLOOR[1], Plan.CLUB_LASER_FLOOR[2]),
		mirrorNormal = point(0, 1),
	}
	return built(id, sites, anchors, Kit.ShowCoord.Orders[id])
end

local function stadium(Kit: any): Orders
	local id: string = Kit.ShowVenues.hanmadang.Id
	local P = SeoulShowPlan.Production
	local layerOf: { [string]: string } = {
		[P.Names.Family.Laser] = LAYER.Lasers,
		Head = LAYER.Heads,
		LedBar = LAYER.LedBars,
		LedStrip = LAYER.Led,
		Wash = LAYER.Wash,
	}
	local sites: { Site } = {}
	for _, row in P.Fixtures do
		local layer = layerOf[row.Family]
		if layer ~= nil then
			table.insert(sites, {
				ref = { layer = layer, index = #sites + 1, id = row.Id },
				position = point(row.Position.x, row.Position.y),
				azimuth = row.Azimuth,
				pylon = row.Pylon,
			})
		end
	end
	local stageFront = LaserVenueInput.stageFront(SeoulShowPlan, warn)
	assert(stageFront ~= nil, "the stadium's stage front")
	local centre = point(P.Anchors.FloorCentre.x, P.Anchors.FloorCentre.y)
	local anchors: Anchors = {
		dj = point(centre.x + math.cos(stageFront), centre.y + math.sin(stageFront)),
		centre = centre,
		mirrorNormal = point(math.cos(stageFront), math.sin(stageFront)),
	}
	return built(id, sites, anchors, Kit.ShowCoord.Orders[id])
end

function CoordPatternSites.build(Kit: any, Plan: any): { eclipse: Orders, stadium: Orders }
	return { eclipse = eclipse(Kit, Plan), stadium = stadium(Kit) }
end

function CoordPatternSites.reducedFlaws(stages: { CoordTypes.Stage }, reduceFadeBeats: number): { string }
	local flaws: { string } = {}
	-- a level may rise at most a full fade (0 to 1) over reduceFadeBeats: a rise of `rise` takes at least this many beats
	local function minBeats(rise: number): number
		return rise * reduceFadeBeats
	end
	for _, stage in stages do
		for _, plan in stage.plans do
			local where = plan.layer .. "/" .. plan.role
			local levels = plan.levels
			local grid = plan.grid
			if
				plan.colours.base == "white"
				or (plan.colours.hot ~= nil and table.find(plan.colours.hot, "white") ~= nil)
			then
				table.insert(flaws, where .. ": white")
			end
			if
				plan.role ~= CoordNames.Role.Dark
				and plan.role ~= CoordNames.Role.Hold
				and (plan.layer == LAYER.Strobes or plan.layer == LAYER.LedBars)
			then
				table.insert(flaws, where .. ": a lit strobe")
			end
			if grid ~= nil and grid.fireBeats ~= nil then
				table.insert(flaws, where .. ": a fire")
			end
			local hot = levels.hot
			if hot ~= nil and hot > levels.base then
				local rise = hot - levels.base
				local steps = levels.steps
				if levels.fadeBeats ~= nil then
					if levels.fadeBeats < minBeats(rise) then
						table.insert(flaws, where .. ": a fade faster than a full fade over ReduceFadeBeats")
					end
				elseif levels.rampOver ~= nil then
					if levels.rampOver.beats < minBeats(rise) then
						table.insert(flaws, where .. ": a ramp faster than a full fade over ReduceFadeBeats")
					end
				elseif steps ~= nil and grid ~= nil then
					for i = 1, #steps do
						local jump = math.abs(steps[i] - steps[i % #steps + 1]) * rise
						if grid.stepBeats < minBeats(jump) then
							table.insert(flaws, where .. ": a step faster than a full fade over ReduceFadeBeats")
							break
						end
					end
				elseif levels.risePerBar == nil then
					table.insert(flaws, where .. ": a snap")
				end
			end
		end
	end
	return flaws
end

-- the field set of both patterns' Values
export type Values = {
	eclipse: string,
	hanmadang: string,
	stepBeats: number,
	barBeats: number,
	phraseBeats: number,
	reduceFadeBeats: number,
	landing: { Brightness: number, BrightnessMax: number },
}

function CoordPatternSites.values(Kit: any): Values
	return {
		eclipse = Kit.ShowVenues.eclipse.Id,
		hanmadang = Kit.ShowVenues.hanmadang.Id,
		stepBeats = Kit.ShowCoord.Grid.StepBeats,
		barBeats = Kit.ClubLife.BarBeats,
		phraseBeats = Kit.ClubLife.PhraseBeats,
		reduceFadeBeats = Kit.ShowCoord.Grid.ReduceFadeBeats,
		landing = { Brightness = Kit.ShowCoord.Landing.Brightness, BrightnessMax = Kit.ShowCoord.Landing.BrightnessMax },
	}
end

return table.freeze(CoordPatternSites)
