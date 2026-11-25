--!strict
-- CoordPatternSites: the real venues' fixture sites, built orders and laser layouts for the pattern data tests (brief 85
-- item 13), so a test reads a plan's groups against FixtureOrders' output and its beams against the layout's figures:
-- CoordSites builds each venue's sites (ECLIPSE's 12 lasers, 12 heads, 4 pars, 6 strobes and 8 LED elements from the Plan;
-- the stadium's SeoulShowPlan rows) and FixtureOrders.build their orders under Kit.ShowCoord.Orders' rules. Not a suite:
-- the pattern tests require it.
--   CoordPatternSites.venues(Kit, Plan) -> { eclipse: Venue, stadium: Venue }
--     Venue: id (Kit.ShowVenues' Id), sites (CoordSites.VenueSites), orders and layout (the venue's laser engine rig's,
--     which LaserCoordFigures.count reads); built once per Kit table
--   CoordPatternSites.build(Kit, Plan) -> { eclipse: Orders, stadium: Orders }    the venues' orders
--   CoordPatternSites.reducedFlaws(stages, reduceFadeBeats) -> { string }
--     what breaks the REDUCE MOTION rule in a reduced form's stages: a white colour, a lit strobe or LED bar plan, a
--     fire (fireBeats), or a level rise faster than a full fade over ReduceFadeBeats (a snap, or a fade, ramp or step
--     table step that rises quicker)
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordSites = require("../../client/Show/Coord/CoordSites")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local EclipseManifest = require("../../client/EclipseManifest")
local FixtureOrders = require("../../client/Show/Coord/FixtureOrders")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local SeoulManifest = require("../../client/SeoulManifest")
local ShowTypes = require("../../client/Show/ShowTypes")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")

type Orders = CoordTypes.Orders

export type Venue = { id: string, sites: CoordSites.VenueSites, orders: Orders, layout: LaserField.Layout }

local LAYER = CoordNames.Layer

local CoordPatternSites = {}

local function warn() end

local function rigOf(input: LaserEngine.RigInput?, venue: string): LaserEngine.Rig
	assert(input ~= nil, venue .. "'s laser input")
	local out = LaserEngine.rig(input)
	assert(out.ok, venue .. "'s laser rig")
	return out.value
end

local function venueOf(
	Kit: any,
	id: string,
	rig: LaserEngine.Rig,
	sites: ShowTypes.Outcome<CoordSites.VenueSites>
): Venue
	assert(sites.ok, id .. ": CoordSites failed")
	local built = FixtureOrders.build(id, sites.value.sites, sites.value.planAnchors, Kit.ShowCoord.Orders[id])
	assert(built.ok, id .. ": FixtureOrders.build failed")
	return { id = id, sites = sites.value, orders = built.value, layout = rig.layout }
end

local memo: { kit: any, venues: { eclipse: Venue, stadium: Venue } }? = nil

function CoordPatternSites.venues(Kit: any, Plan: any): { eclipse: Venue, stadium: Venue }
	if memo ~= nil and memo.kit == Kit then
		return memo.venues
	end
	local eclipseId: string = Kit.ShowVenues.eclipse.Id
	local eclipseRig = rigOf(LaserVenueInput.eclipse(Plan, Kit, eclipseId, warn), eclipseId)
	local eclipse = venueOf(
		Kit,
		eclipseId,
		eclipseRig,
		CoordSites.eclipse(Plan, eclipseRig.layout.emitters, EclipseManifest.build(Plan, Kit))
	)
	local stadiumId: string = Kit.ShowVenues.hanmadang.Id
	local stadiumRig = rigOf(LaserVenueInput.stadium(SeoulShowPlan, Kit, stadiumId, warn), stadiumId)
	local front = LaserVenueInput.stageFront(SeoulShowPlan, warn)
	assert(front ~= nil, "the stadium's stage front")
	local stadium = venueOf(
		Kit,
		stadiumId,
		stadiumRig,
		CoordSites.stadium(SeoulShowPlan, stadiumRig.layout.emitters, SeoulManifest.build(SeoulShowPlan, Kit), front)
	)
	local venues = { eclipse = eclipse, stadium = stadium }
	memo = { kit = Kit, venues = venues }
	return venues
end

function CoordPatternSites.build(Kit: any, Plan: any): { eclipse: Orders, stadium: Orders }
	local venues = CoordPatternSites.venues(Kit, Plan)
	return { eclipse = venues.eclipse.orders, stadium = venues.stadium.orders }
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

return table.freeze(CoordPatternSites)
