--!strict
-- The Seoul 2100 stadium's music zone (brief 42; docs/detail-notes/seoul/production.md "Sound"): one AudioPlayer
-- feeding an emitter at each of the production's sound points (the 8 pylon arrays and the 10 central PA hangs), in
-- one Model, built the way DistrictSound builds its placed sound, through Kit.Audio's helpers.
--   SeoulProductionSound.resolve(plan, kit) -> (Spec?, string?): pure. The zone (the venue's Kit.ShowVenues Zone),
--     its player's sound key (Kit.Sound.Placed[zone].sounds[1]), its emitters' roll-off and each point's carrier
--     position; or nil and the reason when an input is missing (no points, an unknown venue or zone, no roll-off).
--   SeoulProductionSound.build(parent, plan, kit) -> Model?: the Model SeoulNames.Production.Sound.Model (Atomic, so
--     the player streams in with the emitters it feeds), parented into parent when whole. Per point a hidden carrier
--     named by the point's Name, at world (x, Root.z + z, -y) as SeoulParts maps plan heights, holding an
--     AudioEmitter of the same name. One chain of the zone's sound (Kit.Audio.chain: the player named by its key, at
--     its Assets entry) wired from its output to every emitter. The player carries Kit.Sound.PlacedZoneAttribute = the
--     zone, set before the tag Kit.Sound.PlacedTag, so DalbitSound's PlacedZones knows its zone when it finds it. On
--     a missing input it warns, naming the reason, builds nothing and returns nil.
-- A point's Yaw is not read: the emitters are omnidirectional, as the house's.
-- Types: PlanInput (the plan fields it reads), KitInput (the Kit fields it reads), SoundPoint, Roll, Spec.
-- ModuleScript at ServerStorage.DalbitContext.SeoulProductionSound. Mirror of studio/context/SeoulProductionSound.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")

local MODULE = "SeoulProductionSound"

export type SoundPoint = {
	Name: string,
	Position: { number }, -- plan studs { x, y, z }, z above the street
}

export type PlanInput = {
	Root: { z: number },
	Production: {
		SoundPoints: { SoundPoint }?,
		Names: { Venue: string }?,
	},
}

-- an emitter's roll-off, as Kit.Audio.emitter reads it
export type Roll = {
	mode: Enum.DistanceAttenuationMode,
	near: number,
	far: number,
}

-- a Kit.Sound.Placed row; near, far and mode are a placeholder until b3's Kit.Sound.Placed carries the roll-off
export type PlacedRow = {
	sounds: { string },
	near: number?,
	far: number?,
	mode: Enum.DistanceAttenuationMode?,
}

export type KitInput = {
	-- placeholder until b3's Kit.ShowVenues.hanmadang lands (b3-42-reg)
	ShowVenues: { [string]: { Zone: string } }?,
	Sound: {
		Placed: { [string]: PlacedRow },
		PlacedTag: string,
		PlacedZoneAttribute: string,
	},
	Audio: {
		carrier: (m: Instance, name: string, p: { number }, z: number, roll: Roll) -> (BasePart, AudioEmitter),
		chain: (parent: Instance, key: string, zone: PlacedRow) -> (AudioPlayer, Instance),
		wire: (parent: Instance, from: Instance, to: Instance) -> Wire,
	},
}

-- a carrier: its name, plan x and y, and the plan height Kit.Audio.carrier takes (Root.z + the point's z)
export type Carrier = {
	name: string,
	p: { number },
	z: number,
}

export type Spec = {
	zone: string,
	key: string,
	row: PlacedRow,
	roll: Roll,
	carriers: { Carrier },
}

local SeoulProductionSound = {}

-- the zone's key and roll-off from Kit.Sound.Placed, or nil and the reason
local function placed(kit: KitInput, zone: string): (PlacedRow?, Roll?, string?)
	local row = kit.Sound.Placed[zone]
	if row == nil then
		return nil, nil, `zone {zone} is not in Kit.Sound.Placed`
	end
	if row.sounds[1] == nil then
		return nil, nil, `Kit.Sound.Placed.{zone} has no sound`
	end
	local mode, near, far = row.mode, row.near, row.far
	if mode == nil or near == nil or far == nil then
		return nil, nil, `Kit.Sound.Placed.{zone} has no roll-off (near, far, mode)`
	end
	return row, { mode = mode, near = near, far = far }, nil
end

function SeoulProductionSound.resolve(plan: PlanInput, kit: KitInput): (Spec?, string?)
	local production = plan.Production
	local points = production.SoundPoints
	if points == nil or #points == 0 then
		return nil, "the plan has no Production.SoundPoints"
	end
	local names = production.Names
	if names == nil then
		return nil, "the plan has no Production.Names"
	end
	local venues = kit.ShowVenues
	local venue = if venues ~= nil then venues[names.Venue] else nil
	if venue == nil then
		return nil, `venue {names.Venue} is not in Kit.ShowVenues`
	end
	local row, roll, reason = placed(kit, venue.Zone)
	if row == nil or roll == nil then
		return nil, reason
	end
	local carriers = {}
	for _, point in points do
		local pos = point.Position
		table.insert(carriers, { name = point.Name, p = { pos[1], pos[2] }, z = plan.Root.z + pos[3] })
	end
	return { zone = venue.Zone, key = row.sounds[1], row = row, roll = roll, carriers = carriers }, nil
end

function SeoulProductionSound.build(parent: Instance, plan: PlanInput, kit: KitInput): Model?
	local spec, reason = SeoulProductionSound.resolve(plan, kit)
	if spec == nil then
		warn(`{MODULE}: {reason}, so the stadium has no music`)
		return nil
	end
	local m = SeoulParts.model(nil, SeoulNames.Production.Sound.Model, false)
	local player, out = kit.Audio.chain(m, spec.key, spec.row)
	for _, c in spec.carriers do
		local _, emitter = kit.Audio.carrier(m, c.name, c.p, c.z, spec.roll)
		emitter.Name = c.name
		kit.Audio.wire(m, out, emitter)
	end
	-- the zone first, so PlacedZones knows it the moment the tag finds the player
	player:SetAttribute(kit.Sound.PlacedZoneAttribute, spec.zone)
	CollectionService:AddTag(player, kit.Sound.PlacedTag)
	m.Parent = parent
	return m
end

return table.freeze(SeoulProductionSound)
