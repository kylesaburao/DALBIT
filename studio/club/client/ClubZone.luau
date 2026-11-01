--!strict
-- ECLIPSE's zone tests, pure (no game access) so they run offline: the one box test the club's client scripts share.
--   ClubZone.inside(p, lo, hi)                  -- whether p is in the box lo..hi (its faces count as in)
--   ClubZone.inClub(p, clubMin, clubMax, vestibuleMin, vestibuleMax) -- whether p is in the club less its vestibule
--                                               -- (ClubLife's ClubMin..ClubMax and VestibuleMin..VestibuleMax): the
--                                               -- camera shake's and the bounce's zone
-- Points need only .X .Y .Z. Tested by studio/club/tests/clubclient.luau (and StickTone's inside by stick.luau).
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubZone. Mirror of studio/club/client/ClubZone.luau in the project
-- folder.
local ClubZone = {}

-- a point: Vector3 in the place, any table with X, Y and Z offline
export type Point = { X: number, Y: number, Z: number } | Vector3

function ClubZone.inside(p: Point, lo: Point, hi: Point): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

function ClubZone.inClub(p: Point, clubMin: Point, clubMax: Point, vestibuleMin: Point, vestibuleMax: Point): boolean
	return ClubZone.inside(p, clubMin, clubMax) and not ClubZone.inside(p, vestibuleMin, vestibuleMax)
end

return table.freeze(ClubZone)
