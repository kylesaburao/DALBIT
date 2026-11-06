--!strict
-- The Seoul 2100 stadium's (한마당 CONVERGENCE) room builder (brief 42 answers 143 and 144: the stadium's show on
-- ECLIPSE's settings, but for its own laser rows and tuning, brief 46 item 39; docs/detail-notes/show-control/venues.md
-- section 1, `Room`): the venue values the
-- show's RoomShow takes (VenueTrack.RoomVenue), built from the venue's generated client data SeoulShowPlan, never from
-- loaded Instances (invariant I02), as SeoulManifest does for the heads. Pure Luau, no Roblox API and no state: the
-- runner passes the module the venue entry's Plan field names in as `plan`, and Kit.
--   SeoulRoom.build(plan, kit, warn?) -> VenueTrack.RoomVenue
--     RoomSettings.room over Kit and the venue's Show (Kit.ShowVenues[SeoulRoom.Venue].Show: ECLIPSE's settings with the
--     stadium's own laser rows and tuning: the rows, semantic, flash, beats a bar and every family's params); a Kit with
--     no such venue warns and takes Kit.ClubLife.Show. The stadium's own records:
--     projectors  one per Production.Fixtures row whose Family is Names.Family.Laser, in the rows' order: id its
--                 BindingKey (the built fixture model's Name), rayCount Production.LaserBeams (the built fan's Target
--                 count), coordinate its Azimuth as a share of a turn (SeoulManifest's ring phase), side -1 for the
--                 first half turn and +1 for the second, so the bowl's two halves mirror across its 0 to 180 axis
--     domains     the Production.ArchDomains rows (the LED strip runs), each topology narrowed through
--                 Show/RoomNames.DomainTopology, a row naming none left out, warned; then, last, the bars' domain
--                 (SeoulRoom.BarDomain): a ring of one sample per Production.Fixtures row whose Family is
--                 Names.Family.LedBar, in azimuth order (ties by BindingKey), origin 0, direction 1, radius 1. It ranks
--                 last overall and apart from the paths by topology, so the runs keep their ranks; a plan with no bars
--                 has no such domain
--     emitters    none: the stadium has no jets, confetti or sparks
--     zones       none: the stadium has no haze renderer, so RoomShow's hasAtmosphere stays false
--   SeoulRoom.fixtures(plan, kit, led) -> RoomBus.Fixtures
--     EclipseRoom.fixtures' shape, for VenueRigSession's own RoomLed: led.LedWalls one RoomLed.Fixture per domain above
--     (domainId and key the id, cols its sampleCount, rows 1), led.Glass and led.Leak empty, no vip; bars the bars' domain
--     id as key and each bar's BindingKey (its built model's Name) to its sample, nil with no bars. kit and led are
--     unread: the runs key on their domain ids, not the bus's LED names
--   SeoulRoom.BarDomain: the bars' domain id
--   SeoulRoom.Venue: the stadium's Kit.ShowVenues key
-- Values: SeoulShowPlan's Production (Names, Fixtures, LaserBeams, ArchDomains); Kit through RoomSettings.
-- Test: studio/club/tests/show/seoul_room.luau. ModuleScript at ReplicatedStorage.DalbitClub.SeoulRoom. Mirror of
-- studio/club/client/SeoulRoom.luau.
local RaveBuses = require("./RaveBuses")
local RoomBus = require("./RoomBus")
local RoomLed = require("./RoomLed")
local RoomNames = require("./Show/RoomNames")
local RoomSettings = require("./RoomSettings")
local RoomTypes = require("./Show/RoomTypes")
local VenueTrack = require("./VenueTrack")

type Projector = RoomTypes.Projector
type ArchDomain = RoomTypes.ArchDomain
type Warn = RoomSettings.Warn

-- the generated data's type (ReplicatedStorage.DalbitShared.SeoulShowPlan's exported SeoulShowPlan), named through
-- typeof so the type is read and the module is never loaded here
export type PlanInput = typeof(require("../DalbitShared/SeoulShowPlan"))
export type FixtureRow = typeof(require("../DalbitShared/SeoulShowPlan").Production.Fixtures[1])
export type DomainRow = typeof(require("../DalbitShared/SeoulShowPlan").Production.ArchDomains[1])
export type KitInput = RoomSettings.KitInput & { ShowVenues: { [string]: { Show: RoomSettings.ShowInput } } }

local MODULE = "SeoulRoom"
local TURN = 2 * math.pi -- radians in a turn: an Azimuth's share of a turn is its ring phase
local HALF_TURN = 1 / 2 -- the ring phase that splits the bowl into its two mirrored halves
local SIDE_FIRST, SIDE_SECOND = -1, 1 -- RoomTypes.Projector's two banks
-- the bars' ring: starts at its first bar, runs with the azimuth, outermost
local BAR_ORIGIN, BAR_DIRECTION, BAR_RADIUS = 0, 1, 1

local SeoulRoom = {}

SeoulRoom.BarDomain = "house.rigging.led_bar.ring"
SeoulRoom.Venue = "hanmadang"

local TOPOLOGIES: { [string]: RoomTypes.DomainTopology } = {}
for _, v: RoomTypes.DomainTopology in table.clone(RoomNames.DomainTopology) :: { [string]: RoomTypes.DomainTopology } do
	TOPOLOGIES[v] = v
end

-- an Azimuth (degrees) as its share of a turn, in [0, 1)
local function phaseOf(azimuth: number): number
	return (math.rad(azimuth) % TURN) / TURN
end

local function projectorsOf(plan: PlanInput): { Projector }
	local laser, rays = plan.Production.Names.Family.Laser, plan.Production.LaserBeams
	local out: { Projector } = {}
	for _, row: FixtureRow in plan.Production.Fixtures do
		if row.Family == laser then
			local phase = phaseOf(row.Azimuth)
			table.insert(out, {
				id = row.BindingKey,
				rayCount = rays,
				coordinate = phase,
				side = if phase < HALF_TURN then SIDE_FIRST else SIDE_SECOND,
			})
		end
	end
	return out
end

-- the bars' binding keys in azimuth order, ties by key
local function barKeys(plan: PlanInput): { string }
	local bar = plan.Production.Names.Family.LedBar
	local rows: { FixtureRow } = {}
	for _, row: FixtureRow in plan.Production.Fixtures do
		if row.Family == bar then
			table.insert(rows, row)
		end
	end
	table.sort(rows, function(a: FixtureRow, b: FixtureRow): boolean
		if a.Azimuth ~= b.Azimuth then
			return a.Azimuth < b.Azimuth
		end
		return a.BindingKey < b.BindingKey
	end)
	local keys: { string } = {}
	for i, row in rows do
		keys[i] = row.BindingKey
	end
	return keys
end

local function domainsOf(plan: PlanInput, warn: Warn): { ArchDomain }
	local out: { ArchDomain } = {}
	for _, row: DomainRow in plan.Production.ArchDomains do
		local topology: RoomTypes.DomainTopology? = TOPOLOGIES[row.topology]
		if topology ~= nil then
			table.insert(out, {
				id = row.id,
				topology = topology,
				sampleCount = row.sampleCount,
				origin = row.origin,
				direction = row.direction,
				radius = row.radius,
			})
		else
			warn(MODULE .. ": an ArchDomains row names no Show/RoomNames topology; left out: " .. row.id)
		end
	end
	local bars = #barKeys(plan)
	if bars > 0 then
		table.insert(out, {
			id = SeoulRoom.BarDomain,
			topology = RoomNames.DomainTopology.Ring,
			sampleCount = bars,
			origin = BAR_ORIGIN,
			direction = BAR_DIRECTION,
			radius = BAR_RADIUS,
		})
	end
	return out
end

local function noWarn(_message: string) end

function SeoulRoom.fixtures(plan: PlanInput, _kit: KitInput, _led: RaveBuses.LedGroups): RoomBus.Fixtures
	local walls: { RoomLed.Fixture } = {}
	for _, d in domainsOf(plan, noWarn) do
		table.insert(walls, { domainId = d.id, key = d.id, cols = d.sampleCount, rows = 1 })
	end
	local keys = barKeys(plan)
	local samples: { [string]: number } = {}
	for i, key in keys do
		samples[key] = i
	end
	return {
		led = { LedWalls = walls, Glass = {}, Leak = {} },
		bars = if #keys > 0 then { key = SeoulRoom.BarDomain, samples = samples } else nil,
	}
end

function SeoulRoom.build(plan: PlanInput, kit: KitInput, warn: Warn?): VenueTrack.RoomVenue
	local say: Warn = if warn ~= nil then warn else noWarn
	local venue = kit.ShowVenues[SeoulRoom.Venue]
	if venue == nil then
		say(
			MODULE
				.. ": Kit.ShowVenues has no stadium entry; the room plays Kit.ClubLife.Show's rows: "
				.. SeoulRoom.Venue
		)
	end
	return RoomSettings.room(kit, say, {
		show = if venue ~= nil then venue.Show else nil,
		projectors = projectorsOf(plan),
		domains = domainsOf(plan, say),
		emitters = {},
		zones = {},
	})
end

return table.freeze(SeoulRoom)
