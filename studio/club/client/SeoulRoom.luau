--!strict
-- The Seoul 2100 stadium's (한마당 CONVERGENCE) room builder (brief 42 answers 143 and 144: the stadium's show on
-- ECLIPSE's settings, lasers included; docs/detail-notes/show-control/venues.md section 1, `Room`): the venue values the
-- show's RoomShow takes (VenueTrack.RoomVenue), built from the venue's generated client data SeoulShowPlan, never from
-- loaded Instances (invariant I02), as SeoulManifest does for the heads. Pure Luau, no Roblox API and no state: the
-- runner passes the module the venue entry's Plan field names in as `plan`, and Kit.
--   SeoulRoom.build(plan, kit, warn?) -> VenueTrack.RoomVenue
--     RoomSettings.room over Kit (ECLIPSE's settings: the rows, semantic, flash, beats a bar and every family's params)
--     and the stadium's own records:
--     projectors  one per Production.Fixtures row whose Family is Names.Family.Laser, in the rows' order: id its
--                 BindingKey (the built fixture model's Name), rayCount Production.LaserBeams (the built fan's Target
--                 count), coordinate its Azimuth as a share of a turn (SeoulManifest's ring phase), side -1 for the
--                 first half turn and +1 for the second, so the bowl's two halves mirror across its 0 to 180 axis
--     domains     the Production.ArchDomains rows (the LED strip runs), each topology narrowed through
--                 Show/RoomNames.DomainTopology; a row naming none is left out, warned
--     emitters    StadiumBlastsPlan.emitters: the jets round the bowl and the one confetti id; no sparks
--     zones       none: the stadium has no haze renderer, so RoomShow's hasAtmosphere stays false
-- Values: SeoulShowPlan's Production (Names, Fixtures, LaserBeams, ArchDomains); Kit through RoomSettings.
-- Test: studio/club/tests/show/seoul_room.luau. ModuleScript at ReplicatedStorage.DalbitClub.SeoulRoom. Mirror of
-- studio/club/client/SeoulRoom.luau.
local RoomNames = require("./Show/RoomNames")
local RoomSettings = require("./RoomSettings")
local RoomTypes = require("./Show/RoomTypes")
local StadiumBlastsPlan = require("./StadiumBlastsPlan")
local VenueTrack = require("./VenueTrack")

type Projector = RoomTypes.Projector
type ArchDomain = RoomTypes.ArchDomain
type Warn = RoomSettings.Warn

-- the generated data's type (ReplicatedStorage.DalbitShared.SeoulShowPlan's exported SeoulShowPlan), named through
-- typeof so the type is read and the module is never loaded here
export type PlanInput = typeof(require("../DalbitShared/SeoulShowPlan"))
export type FixtureRow = typeof(require("../DalbitShared/SeoulShowPlan").Production.Fixtures[1])
export type DomainRow = typeof(require("../DalbitShared/SeoulShowPlan").Production.ArchDomains[1])
export type KitInput = RoomSettings.KitInput

local MODULE = "SeoulRoom"
local TURN = 2 * math.pi -- radians in a turn: an Azimuth's share of a turn is its ring phase
local HALF_TURN = 1 / 2 -- the ring phase that splits the bowl into its two mirrored halves
local SIDE_FIRST, SIDE_SECOND = -1, 1 -- RoomTypes.Projector's two banks

local SeoulRoom = {}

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
	return out
end

local function noWarn(_message: string) end

function SeoulRoom.build(plan: PlanInput, kit: KitInput, warn: Warn?): VenueTrack.RoomVenue
	local say: Warn = if warn ~= nil then warn else noWarn
	return RoomSettings.room(kit, say, {
		projectors = projectorsOf(plan),
		domains = domainsOf(plan, say),
		emitters = StadiumBlastsPlan.emitters(plan),
		zones = {},
	})
end

return table.freeze(SeoulRoom)
