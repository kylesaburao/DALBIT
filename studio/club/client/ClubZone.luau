--!strict
-- ECLIPSE's zone tests, pure (no game access) so they run offline: the one box test the club's client scripts share. A
-- venue's boxes are in its plate's terms (X plan x, Y plan y, Z plan z: ClubLife's and VenueConfig's published
-- geometry), so the caller takes a world point into the plate through the venue's frame first (VenueHere.toPlate).
--   ClubZone.inside(p, lo, hi)                  -- whether p is in the box lo..hi (its faces count as in)
--   ClubZone.insideAt(x, y, z, lo, hi)          -- the same for a point given as its three numbers
--   ClubZone.inClub(p, clubMin, clubMax, vestibuleMin, vestibuleMax) -- whether p is in the club less its vestibule
--                                               -- (ClubLife's ClubMin..ClubMax and VestibuleMin..VestibuleMax): the
--                                               -- camera shake's and the bounce's zone
--   ClubZone.inClubAt(x, y, z, clubMin, clubMax, vestibuleMin, vestibuleMax) -- the same for a point's three numbers
-- Points need only .X .Y .Z. Tested by studio/club/tests/clubclient.luau (and StickTone's inside by stick.luau).
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubZone. Mirror of studio/club/client/ClubZone.luau in the project
-- folder.
local ClubZone = {}

-- a point: Vector3 in the place, any table with X, Y and Z offline
export type Point = { X: number, Y: number, Z: number } | Vector3

function ClubZone.insideAt(x: number, y: number, z: number, lo: Point, hi: Point): boolean
	return x >= lo.X and x <= hi.X and y >= lo.Y and y <= hi.Y and z >= lo.Z and z <= hi.Z
end

function ClubZone.inside(p: Point, lo: Point, hi: Point): boolean
	return ClubZone.insideAt(p.X, p.Y, p.Z, lo, hi)
end

function ClubZone.inClubAt(
	x: number,
	y: number,
	z: number,
	clubMin: Point,
	clubMax: Point,
	vestibuleMin: Point,
	vestibuleMax: Point
): boolean
	return ClubZone.insideAt(x, y, z, clubMin, clubMax) and not ClubZone.insideAt(x, y, z, vestibuleMin, vestibuleMax)
end

function ClubZone.inClub(p: Point, clubMin: Point, clubMax: Point, vestibuleMin: Point, vestibuleMax: Point): boolean
	return ClubZone.inClubAt(p.X, p.Y, p.Z, clubMin, clubMax, vestibuleMin, vestibuleMax)
end

return table.freeze(ClubZone)
