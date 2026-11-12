--!strict
-- The Seoul 2100 stadium's music zone (brief 42; docs/detail-notes/seoul/production.md "Sound"): one AudioPlayer
-- feeding an emitter at each of the production's sound points (the 8 pylon arrays and the 10 central PA hangs), in
-- one Model, built the way DistrictSound builds its placed sound, through Kit.Audio's helpers.
--   SeoulProductionSound.resolve(plan, kit) -> (Spec?, string?): reads plan.Production's SoundPoints and Names.Venue
--     and plan.Root.z; the venue's zone (Kit.ShowVenues[venue].Zone); its Kit.Sound.Placed row, with its player's
--     sound key (sounds[1]) and its emitters' roll-off (mode, near, far); and each point's carrier position. Each
--     field is checked at run time as it is read; on a missing one it returns nil and the reason (no points, a point
--     without a name or position, no venue id, an unknown venue or zone, no sound, no roll-off).
--   SeoulProductionSound.build(parent, plan, kit) -> Model?: plan and kit are SeoulBuild's (SeoulParts.SeoulPlan and
--     SeoulParts.SeoulKit), as SeoulProduction receives them. Builds the Model SeoulNames.Production.Sound.Model
--     (Atomic, so the player streams in with the emitters it feeds), parented into parent when whole. Per point a
--     hidden carrier named by the point's Name, at world (x, Root.z + z, -y) as SeoulParts maps plan heights, holding
--     an AudioEmitter of the same name rolling off by the row's mode, near and far, locked (Kit.structural: every
--     production part is locked, lights included, seoul_production_locks). One chain of the zone's sound
--     (Kit.Audio.chain over the zone's Placed row: the player named by its key, at its Assets entry) wired from its
--     output to every emitter. The player carries
--     Kit.Sound.PlacedZoneAttribute = the zone, set before the tag Kit.Sound.PlacedTag, so DalbitSound's PlacedZones
--     knows its zone when it finds it. On a missing input it warns, naming the reason, builds nothing and returns nil.
-- A point's Yaw is not read: the emitters are omnidirectional, as the house's. Kit and plan tables are read through
-- SeoulRowsRead.lookup. The requires are SeoulNames, SeoulParts and SeoulRowsRead.
-- Types: Carrier, PlacedRow (the Kit.Sound.Placed fields checked), Spec.
-- Test: python3 studio/gates/luau_bundle.py studio/context/tests/seoul_production_sound.luau kit
--     studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulProductionSound.luau
-- ModuleScript at ServerStorage.DalbitContext.SeoulProductionSound. Mirror of studio/context/SeoulProductionSound.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")
local SeoulRowsRead = require("./SeoulRowsRead")

type SeoulPlan = SeoulParts.SeoulPlan
type SeoulKit = SeoulParts.SeoulKit

local lookup = SeoulRowsRead.lookup

local MODULE = "SeoulProductionSound"

-- a carrier: its name, plan x and y, and the plan height Kit.Audio.carrier takes (Root.z + the point's z)
export type Carrier = {
	name: string,
	p: { number },
	z: number,
}

-- the fields of a Kit.Sound.Placed row this module checks: its sounds and its emitters' roll-off. The row goes to
-- Kit.Audio.chain and Kit.Audio.carrier as it is, as DistrictSound passes its zones; mode is Kit's value, passed through
export type PlacedRow = {
	sounds: unknown,
	mode: unknown,
	near: unknown,
	far: unknown,
}

export type Spec = {
	zone: string,
	key: string,
	row: PlacedRow,
	carriers: { Carrier },
}

-- the shapes read at run time: a sound point, the production's names and a Kit.ShowVenues entry
type PointView = { Name: unknown, Position: unknown }
type NamesView = { Venue: unknown }
type VenueView = { Zone: unknown }

local SeoulProductionSound = {}

-- list[1] when list is a table, else nil
local function first(list: unknown): unknown
	if type(list) == "table" then
		return (list :: { unknown })[1]
	end
	return nil
end

local function isName(v: unknown): boolean
	return type(v) == "string" and v ~= ""
end

-- a point's carrier, or nil when it has no name or no { x, y, z } position
local function carrierOf(point: unknown, rootZ: number): Carrier?
	if type(point) ~= "table" then
		return nil
	end
	local view = point :: PointView
	local pos = view.Position
	if not isName(view.Name) or type(pos) ~= "table" then
		return nil
	end
	local xyz = pos :: { unknown }
	local x, y, z = xyz[1], xyz[2], xyz[3]
	if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
		return nil
	end
	return { name = view.Name :: string, p = { x, y }, z = rootZ + z }
end

-- every sound point's carrier, or nil and the reason
local function carriersOf(points: unknown, rootZ: number): ({ Carrier }?, string?)
	if type(points) ~= "table" or #(points :: { unknown }) == 0 then
		return nil, "the plan has no Production.SoundPoints"
	end
	local carriers: { Carrier } = {}
	for i, point in ipairs(points :: { unknown }) do
		local c = carrierOf(point, rootZ)
		if c == nil then
			return nil, `Production.SoundPoints[{i}] has no name or no x, y, z position`
		end
		table.insert(carriers, c)
	end
	return carriers, nil
end

-- the venue's zone, or nil and the reason
local function zoneOf(names: unknown, kit: SeoulKit): (string?, string?)
	local venueId = if type(names) == "table" then (names :: NamesView).Venue else nil
	if not isName(venueId) then
		return nil, "the plan has no Production.Names.Venue"
	end
	local venue = lookup(kit.Kit.ShowVenues, venueId :: string)
	if type(venue) ~= "table" then
		return nil, `venue {venueId} is not in Kit.ShowVenues`
	end
	local zone = (venue :: VenueView).Zone
	if not isName(zone) then
		return nil, `Kit.ShowVenues.{venueId} has no Zone`
	end
	return zone :: string, nil
end

-- the zone's Kit.Sound.Placed row and its sound key, or nil and the reason
local function placedOf(zone: string, kit: SeoulKit): (PlacedRow?, string?, string?)
	local found = lookup(kit.Kit.Sound.Placed, zone)
	if type(found) ~= "table" then
		return nil, nil, `zone {zone} is not in Kit.Sound.Placed`
	end
	local row = found :: PlacedRow
	local key = first(row.sounds)
	if not isName(key) then
		return nil, nil, `Kit.Sound.Placed.{zone} has no sound`
	end
	if row.mode == nil or type(row.near) ~= "number" or type(row.far) ~= "number" then
		return nil, nil, `Kit.Sound.Placed.{zone} has no roll-off (near, far, mode)`
	end
	return row, key :: string, nil
end

function SeoulProductionSound.resolve(plan: SeoulPlan, kit: SeoulKit): (Spec?, string?)
	local production: unknown = plan.Production
	local points = if type(production) == "table" then plan.Production.SoundPoints else nil
	local carriers, noPoints = carriersOf(points, plan.Root.z)
	if carriers == nil then
		return nil, noPoints
	end
	local zone, noZone = zoneOf(plan.Production.Names, kit)
	if zone == nil then
		return nil, noZone
	end
	local row, key, noRow = placedOf(zone, kit)
	if row == nil or key == nil then
		return nil, noRow
	end
	return { zone = zone, key = key, row = row, carriers = carriers }, nil
end

function SeoulProductionSound.build(parent: Instance, plan: SeoulPlan, kit: SeoulKit): Model?
	local spec, reason = SeoulProductionSound.resolve(plan, kit)
	if spec == nil then
		warn(`{MODULE}: {reason}, so the stadium has no music`)
		return nil
	end
	local Kit = kit.Kit
	local m = SeoulParts.model(nil, SeoulNames.Production.Sound.Model, false)
	local player, out = Kit.Audio.chain(m, spec.key, spec.row)
	for _, c in spec.carriers do
		local _, emitter = Kit.Audio.carrier(m, c.name, c.p, c.z, spec.row)
		emitter.Name = c.name
		Kit.Audio.wire(m, out, emitter)
	end
	Kit.structural(m)
	-- the zone first, so PlacedZones knows it the moment the tag finds the player
	player:SetAttribute(Kit.Sound.PlacedZoneAttribute, spec.zone)
	CollectionService:AddTag(player, Kit.Sound.PlacedTag)
	m.Parent = parent
	return m
end

return table.freeze(SeoulProductionSound)
