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
--                 first half turn and +1 for the second, so the bowl's two halves mirror across its 0 to 180 axis; tower
--                 its Pylon on the first Show.TowerShapes.perTower Wall or Speaker rows (Names.LaserAim) of that Pylon,
--                 the lasers that draw tower shapes, else nil (no TowerShapes: all of them, warned; a Pylon short of
--                 perTower warns); towerPlace its order among those rows; group its turn among the lasers and pair its mirror pair's key (LaserGroups.assign over the rows)
--     domains     the Production.ArchDomains rows (the rig's LED strip runs), then the Towers.ArchDomains rows (the
--                 tower lines), each topology narrowed through
--                 Show/RoomNames.DomainTopology, a row naming none left out, warned; then, last, the bars' domain
--                 (SeoulRoom.BarDomain) and the platform reveals' (SeoulRoom.RevealDomain): each a ring of one sample per
--                 Production.Fixtures row of its Family (Names.Family.LedBar, Names.Family.Reveal), in azimuth order
--                 (ties by BindingKey), origin 0, direction 1, radius 1. They rank last overall, the bars first, and
--                 apart from the paths by topology, so the runs and the bars keep their ranks (the tower paths rank after
--                 the rig's, by radius with ties by declaration); a plan with no such rows
--                 has no such domain
--     emitters    StadiumBlastsPlan.emitters: the jets round the bowl and the one confetti id; no sparks
--     zones       none: the stadium's haze is StadiumHaze's, off the room bus, so RoomShow's hasAtmosphere stays false
--   SeoulRoom.fixtures(plan, kit, led) -> RoomBus.Fixtures
--     EclipseRoom.fixtures' shape, for RigSession's RoomBus: led.LedWalls one RoomLed.Fixture per domain above
--     (domainId and key the id, cols its sampleCount, rows 1), led.Glass and led.Leak empty, no vip; bars the bars' domain
--     id as key and each bar's BindingKey (its built model's Name) to its sample, nil with no bars. kit and led are
--     unread: the runs key on their domain ids, not the bus's LED names
--   SeoulRoom.keys(plan) -> Keys
--     the built models' names RigStadium binds beyond the runs: reveals the reveals' domain id as key and each
--     reveal's BindingKey (its Reveal model's Name, in the Stadium section) to its sample, nil with no reveals; washes and
--     cabinets the BindingKeys of the rows of Names.Family.Wash and Names.Family.Haze (their fixture models' Names, in the
--     rig), in the rows' order
--   SeoulRoom.BarDomain, SeoulRoom.RevealDomain: the two rings' domain ids
--   SeoulRoom.Venue: the stadium's Kit.ShowVenues key
-- Values: SeoulShowPlan's Production (Names, Fixtures, LaserBeams, ArchDomains) and Towers.ArchDomains; Kit through RoomSettings.
-- Test: studio/club/tests/show/seoul_room.luau. ModuleScript at ReplicatedStorage.DalbitClub.SeoulRoom. Mirror of
-- studio/club/client/SeoulRoom.luau.
local LaserGroups = require("./LaserGroups")
local RaveBuses = require("./RaveBuses")
local RoomBus = require("./RoomBus")
local RoomLed = require("./RoomLed")
local RoomNames = require("./Show/RoomNames")
local RoomSettings = require("./RoomSettings")
local RoomTypes = require("./Show/RoomTypes")
local StadiumBlastsPlan = require("./StadiumBlastsPlan")
local TowerShapes = require("./TowerShapes")
local VenueTrack = require("./VenueTrack")

type Projector = RoomTypes.Projector
type ArchDomain = RoomTypes.ArchDomain
type Warn = RoomSettings.Warn

-- the generated data's type (ReplicatedStorage.DalbitShared.SeoulShowPlan's exported SeoulShowPlan), named through
-- typeof so the type is read and the module is never loaded here
export type PlanInput = typeof(require("../DalbitShared/SeoulShowPlan"))
export type FixtureRow = typeof(require("../DalbitShared/SeoulShowPlan").Production.Fixtures[1])
export type DomainRow = typeof(require("../DalbitShared/SeoulShowPlan").Production.ArchDomains[1])
type DomainRows = typeof(require("../DalbitShared/SeoulShowPlan").Production.ArchDomains)
export type VenueShow = RoomSettings.ShowInput & { TowerShapes: TowerShapes.Values? }
export type KitInput = RoomSettings.KitInput & { ShowVenues: { [string]: { Show: VenueShow } } }
export type Keys = { reveals: RoomBus.Bars?, washes: { string }, cabinets: { string } }

local MODULE = "SeoulRoom"
local TURN = 2 * math.pi -- radians in a turn: an Azimuth's share of a turn is its ring phase
local HALF_TURN = 1 / 2 -- the ring phase that splits the bowl into its two mirrored halves
local SIDE_FIRST, SIDE_SECOND = -1, 1 -- RoomTypes.Projector's two banks
-- a family's ring (the bars', the reveals'): starts at its first fixture, runs with the azimuth, outermost
local RING_ORIGIN, RING_DIRECTION, RING_RADIUS = 0, 1, 1

local SeoulRoom = {}

SeoulRoom.BarDomain = "house.rigging.led_bar.ring"
SeoulRoom.RevealDomain = "house.stage.platform_reveal.ring"
SeoulRoom.Venue = "hanmadang"

local TOPOLOGIES: { [string]: RoomTypes.DomainTopology } = {}
for _, v: RoomTypes.DomainTopology in table.clone(RoomNames.DomainTopology) :: { [string]: RoomTypes.DomainTopology } do
	TOPOLOGIES[v] = v
end

-- an Azimuth (degrees) as its share of a turn, in [0, 1)
local function phaseOf(azimuth: number): number
	return (math.rad(azimuth) % TURN) / TURN
end

-- how many of each pylon's lasers draw tower shapes, nil for all of them, warned
local function shapesPerTower(show: VenueShow?, say: Warn): number?
	local shapes = if show ~= nil then show.TowerShapes else nil
	if shapes == nil then
		say(MODULE .. ": the venue's Show has no TowerShapes; every Wall and Speaker laser draws tower shapes")
		return nil
	end
	return shapes.perTower
end

-- warns for each pylon with fewer shape lasers than asked, which leaves its side of the shape thin
local function warnShortTowers(found: { [number]: number }, perTower: number?, say: Warn)
	for pylon, count in found do
		if perTower ~= nil and count < perTower then
			say(MODULE .. ": pylon " .. pylon .. " has " .. count .. " tower shape lasers, short of " .. perTower)
		end
	end
end

-- every laser's turn among the rig's lasers
local function groupsOf(plan: PlanInput): LaserGroups.Assignment
	local rows: { LaserGroups.Row } = {}
	for _, row: FixtureRow in plan.Production.Fixtures do
		table.insert(rows, {
			BindingKey = row.BindingKey,
			Pylon = row.Pylon,
			Aim = row.Aim,
			Position = { z = row.Position.z },
		})
	end
	return LaserGroups.assign(rows)
end

local function projectorsOf(plan: PlanInput, perTower: number?, say: Warn): { Projector }
	local names = plan.Production.Names
	local laser, rays = names.Family.Laser, plan.Production.LaserBeams
	local out: { Projector } = {}
	local found: { [number]: number } = {}
	local groups = groupsOf(plan)
	for _, row: FixtureRow in plan.Production.Fixtures do
		if row.Family == laser then
			local tower: number?, towerPlace: number? = nil, nil
			if row.Aim == names.LaserAim.Wall or row.Aim == names.LaserAim.Speaker then
				local place = (found[row.Pylon] or 0) + 1
				found[row.Pylon] = place
				tower = if perTower == nil or place <= perTower then row.Pylon else nil
				towerPlace = if tower ~= nil then place else nil
			end
			local phase = phaseOf(row.Azimuth)
			local entry = groups[row.BindingKey]
			table.insert(out, {
				id = row.BindingKey,
				rayCount = rays,
				coordinate = phase,
				side = if phase < HALF_TURN then SIDE_FIRST else SIDE_SECOND,
				tower = tower,
				towerPlace = towerPlace,
				group = if entry ~= nil then entry.group else nil,
				pair = if entry ~= nil then entry.pair else nil,
			})
		end
	end
	warnShortTowers(found, perTower, say)
	return out
end

-- a family's binding keys in azimuth order, ties by key
local function ringKeys(plan: PlanInput, family: string): { string }
	local rows: { FixtureRow } = {}
	for _, row: FixtureRow in plan.Production.Fixtures do
		if row.Family == family then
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

-- a family's ring of samples at the domains' end, none with no samples
local function addRing(out: { ArchDomain }, id: string, samples: number)
	if samples > 0 then
		table.insert(out, {
			id = id,
			topology = RoomNames.DomainTopology.Ring,
			sampleCount = samples,
			origin = RING_ORIGIN,
			direction = RING_DIRECTION,
			radius = RING_RADIUS,
		})
	end
end

local function domainsOf(plan: PlanInput, warn: Warn): { ArchDomain }
	local out: { ArchDomain } = {}
	local rows: { DomainRows } = { plan.Production.ArchDomains, plan.Towers.ArchDomains }
	for _, group in rows do
		for _, row: DomainRow in group do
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
	end
	local family = plan.Production.Names.Family
	addRing(out, SeoulRoom.BarDomain, #ringKeys(plan, family.LedBar))
	addRing(out, SeoulRoom.RevealDomain, #ringKeys(plan, family.Reveal))
	return out
end

local function noWarn(_message: string) end

-- each key's azimuth-order sample
local function samplesOf(keys: { string }): { [string]: number }
	local samples: { [string]: number } = {}
	for i, key in keys do
		samples[key] = i
	end
	return samples
end

-- the binding keys of a family's rows, in the rows' order
local function rowKeys(plan: PlanInput, family: string): { string }
	local keys: { string } = {}
	for _, row: FixtureRow in plan.Production.Fixtures do
		if row.Family == family then
			table.insert(keys, row.BindingKey)
		end
	end
	return keys
end

function SeoulRoom.fixtures(plan: PlanInput, _kit: KitInput, _led: RaveBuses.LedGroups): RoomBus.Fixtures
	local walls: { RoomLed.Fixture } = {}
	for _, d in domainsOf(plan, noWarn) do
		table.insert(walls, { domainId = d.id, key = d.id, cols = d.sampleCount, rows = 1 })
	end
	local keys = ringKeys(plan, plan.Production.Names.Family.LedBar)
	return {
		led = { LedWalls = walls, Glass = {}, Leak = {} },
		bars = if #keys > 0 then { key = SeoulRoom.BarDomain, samples = samplesOf(keys) } else nil,
	}
end

function SeoulRoom.keys(plan: PlanInput): Keys
	local family = plan.Production.Names.Family
	local reveals = ringKeys(plan, family.Reveal)
	return {
		reveals = if #reveals > 0 then { key = SeoulRoom.RevealDomain, samples = samplesOf(reveals) } else nil,
		washes = rowKeys(plan, family.Wash),
		cabinets = rowKeys(plan, family.Haze),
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
		projectors = projectorsOf(plan, shapesPerTower(if venue ~= nil then venue.Show else nil, say), say),
		domains = domainsOf(plan, say),
		emitters = StadiumBlastsPlan.emitters(plan),
		zones = {},
	})
end

return table.freeze(SeoulRoom)
