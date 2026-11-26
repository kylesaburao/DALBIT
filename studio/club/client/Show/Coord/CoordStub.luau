--!strict
-- CoordStub: the one error every stub of brief 85's skeleton raises until its package is built, so the skeleton's
-- typed signatures load and check while their bodies wait. A built package stops calling it; the last one removes this
-- file.
--   CoordStub.notBuilt(...) -> never   raises CoordStub.Message with the count of its arguments, which are the stub's
--                                      own, passed so each signature's parameters count as used
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_skeleton.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.CoordStub. Mirror of studio/club/client/Show/Coord/CoordStub.luau.
local CoordStub = {}

CoordStub.Message = "Show/Coord: not built yet (brief 85's skeleton stub)"

function CoordStub.notBuilt(...: unknown): never
	error(string.format("%s (called with %d arguments)", CoordStub.Message, select("#", ...)), 2)
end

return table.freeze(CoordStub)
