--!strict
-- The names a venue rig's fixture models carry (brief 42 answers 143 and 144), the ones no other Luau table owns: the
-- attributes on each fixture model (studio/context/seoul_production_fixtures.py writes them, mirroring this table:
-- ATTR_ID, ATTR_FAMILY, ATTR_GROUP, ATTR_SECTOR) and a laser lens's beam targets' name prefix (its ATT_TARGET: a
-- laser's k-th beam ends at the attachment TargetPrefix .. k). The rest of a fixture's names are BuildNames' (Rig.Pan,
-- Rig.Tilt, Rig.Lens, Rig.Origin, Rig.End, Motion.Pivot), which the moving heads of both venues share. Pure Luau, no
-- Roblox API.
--   StadiumRigNames.Attr.Id      -- the fixture's stable id (the manifest's fixture id for a head)
--   StadiumRigNames.Attr.Family  -- its family (the plan's Names.Family value); a model carrying it is a fixture
--   StadiumRigNames.Attr.Group   -- its group (ring, pylon, drum)
--   StadiumRigNames.Attr.Sector  -- its sector number
--   StadiumRigNames.TargetPrefix -- a laser beam's target attachment's name before its number
-- Test: studio/club/tests/stadium_render.luau (checks the Python mirror against this table).
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumRigNames. Mirror of studio/club/client/StadiumRigNames.luau.

export type StadiumRigNames = {
	Attr: { Id: string, Family: string, Group: string, Sector: string },
	TargetPrefix: string,
}

local NAMES: StadiumRigNames = {
	Attr = table.freeze({
		Id = "FixtureId",
		Family = "FixtureFamily",
		Group = "FixtureGroup",
		Sector = "FixtureSector",
	}),
	TargetPrefix = "Target",
}

return table.freeze(NAMES)
