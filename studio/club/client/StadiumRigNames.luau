--!strict
-- The names a venue rig's fixture models carry (brief 42 answers 143 and 144), the ones no other Luau table owns: the
-- attributes on each fixture model (studio/context/seoul_production_fixtures.py writes them, mirroring this table:
-- ATTR_ID, ATTR_FAMILY, ATTR_GROUP, ATTR_SECTOR) and a laser lens's beam targets' name prefix (its ATT_TARGET: a
-- laser's k-th beam ends at the attachment TargetPrefix .. k), and the client folder under workspace that holds the
-- stadium heads' drawn cones and floor pools (StadiumCones, brief 44). The rest of a fixture's names are BuildNames' (Rig.Pan,
-- Rig.Tilt, Rig.Lens, Rig.Origin, Rig.End, Motion.Pivot), which the moving heads of both venues share. Pure Luau, no
-- Roblox API.
--   StadiumRigNames.Attr.Id      -- the fixture's stable id (the manifest's fixture id for a head)
--   StadiumRigNames.Attr.Family  -- its family (the plan's Names.Family value); a model carrying it is a fixture
--   StadiumRigNames.Attr.Group   -- its group (ring, pylon, drum)
--   StadiumRigNames.Attr.Sector  -- its sector number
--   StadiumRigNames.TargetPrefix -- a laser beam's target attachment's name before its number
--   StadiumRigNames.ConesFolder  -- the client folder of the heads' cones and pools (made and destroyed by StadiumCones)
--   StadiumRigNames.Pool  -- a cone's floor pool part (its quad of the image), under its carrier part in that folder
--   StadiumRigNames.CompoundPrefix, .CompoundDigits -- a pylon compound's model, beside the rig: the prefix with its
--                                     pylon number in the digits' string.format (seoul_production_compounds.py's
--                                     COMPOUND_NAME)
--   StadiumRigNames.FrameModel       -- the rig's steel, a model beside the rig (seoul_production_rig.py's PLACEMENT)
--   StadiumRigNames.RingLinesChunk, .ChunkSep -- the Frame's chunk models holding the rings' underside lines: the first
--                                     named RingLinesChunk, an overflow's with ChunkSep and its number after it
--                                     (seoul_production_rig.py's CHUNK_RING_LINES and CHUNK_SEP)
--   StadiumRigNames.Display          -- a head's lit plate on its fixed base, a part of the head's model
--                                     (seoul_production_fixtures.py's DISPLAY)
--   StadiumRigNames.SensorsModel     -- the model beside the rig holding each sensor's and monitor's own model, each with a
--                                     BuildNames.Rig.Lens part (seoul_production_fixtures.py's SENSORS_MODEL)
--   StadiumRigNames.StadiumSection   -- the section model beside the rig's own that holds the platform's Reveal models,
--                                     under the same root (SeoulNames.Models.Stadium)
--   StadiumRigNames.DjFrontLight     -- each platform Counter's DJ front light in that section: its Kit.Light key, which
--                                     Kit.light names it by
--   StadiumRigNames.PartAttr         -- the steel parts' attributes the rings' ride reads: SourceObjectId and ComponentType
--                                     mirroring SeoulNames.Attr (server-only); PaRamSpan and PaRamRing a PA ram part's
--                                     (seoul_production_rig.py's RAM_ATTR_SPAN and RAM_ATTR_RING)
--   StadiumRigNames.Component        -- a Frame part's ComponentType values the ride picks: the 15 ring hangers (PrimaryHanger,
--                                     RingHanger), the cross members and the PA carriers (the member ids' roles in
--                                     seoul_production_rigtable.py's rows), and the PA rams' parts
--                                     (seoul_production_rig.py's RAM_*)
-- Test: studio/club/tests/stadium_render_heads.luau (checks the Python mirror against this table);
-- studio/club/tests/stadium_render_rings.luau (checks PartAttr and Component against the built rows).
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumRigNames. Mirror of studio/club/client/StadiumRigNames.luau.

export type StadiumRigNames = {
	Attr: { Id: string, Family: string, Group: string, Sector: string },
	TargetPrefix: string,
	ConesFolder: string,
	Pool: string,
	CompoundPrefix: string,
	CompoundDigits: string,
	FrameModel: string,
	RingLinesChunk: string,
	ChunkSep: string,
	Display: string,
	SensorsModel: string,
	StadiumSection: string,
	DjFrontLight: string,
	PartAttr: { SourceObjectId: string, ComponentType: string, PaRamSpan: string, PaRamRing: string },
	Component: {
		PrimaryHanger: string,
		RingHanger: string,
		Cross: string,
		PaCarrier: string,
		PaRamFixedBracket: string,
		PaRamSleeve: string,
		PaRamRod: string,
		PaRamRingBracket: string,
	},
}

local NAMES: StadiumRigNames = {
	Attr = table.freeze({
		Id = "FixtureId",
		Family = "FixtureFamily",
		Group = "FixtureGroup",
		Sector = "FixtureSector",
	}),
	TargetPrefix = "Target",
	ConesFolder = "StadiumCones",
	Pool = "Pool",
	CompoundPrefix = "Compound",
	CompoundDigits = "%02d",
	FrameModel = "Frame",
	RingLinesChunk = "RingLines",
	ChunkSep = "_",
	Display = "Display",
	SensorsModel = "Sensors",
	StadiumSection = "Stadium",
	DjFrontLight = "DjFront",
	PartAttr = table.freeze({
		SourceObjectId = "SourceObjectId",
		ComponentType = "ComponentType",
		PaRamSpan = "PaRamSpan",
		PaRamRing = "PaRamRing",
	}),
	Component = table.freeze({
		PrimaryHanger = "primary_hanger",
		RingHanger = "ring_hanger",
		Cross = "cross_member",
		PaCarrier = "central_pa_carrier",
		PaRamFixedBracket = "pa_ram_fixed_bracket",
		PaRamSleeve = "pa_ram_sleeve",
		PaRamRod = "pa_ram_rod",
		PaRamRingBracket = "pa_ram_ring_bracket",
	}),
}

return table.freeze(NAMES)
