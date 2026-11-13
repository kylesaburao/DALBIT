--!strict
-- The glowsticks' colour choice, pure (no game access) so it runs offline: StickColor (the client script) feeds it the
-- positions, the clock and the colours. A stick is in the wash's colour inside ECLIPSE (the box ClubMin..ClubMax,
-- vestibule included, as the crowd's zone; a plate box, the stick's position taken into the venue's plate first) and in its own outside; the mix runs 0 (its own) to 1 (the wash) and moves
-- over the fade's seconds as the stick crosses the boundary, so the colour never pops. A stick StickColor has not seen
-- before (a thrown stick as it lands in the club floor folder, or a held one at its first scan) starts at birth's mix,
-- the mix a held stick settles at where it is, so it shows the club's colour from its first frame.
--   StickTone.inside(p, lo, hi) -> boolean       -- whether the point is in the box
--   StickTone.insideAt(x, y, z, lo, hi) -> boolean -- the same for a point given as its three numbers
--   StickTone.birth(inside) -> number            -- a new stick's mix: 1 inside, 0 outside
--   StickTone.step(mix, inside, dt, fade, calm) -> number -- the mix after dt seconds
--   StickTone.colour(base, wash, mix) -> Color3  -- the colour at the mix
--   StickTone.source(here, default, life, configOf) -> T
--       -- whose box and wash the sticks read, for the venue the player is in: configOf(here) in a venue other than
--       -- default, life (ECLIPSE's ClubLife) anywhere else and while that venue's Configuration hasn't arrived
-- ModuleScript at ReplicatedStorage.DalbitClub.StickTone. Mirror of studio/club/client/StickTone.luau in the project
-- folder. Tested by studio/club/tests/stick.luau.
local ClubZone = require("./ClubZone")

local StickTone = {}

function StickTone.source<T>(here: string?, default: string, life: T, configOf: (id: string) -> T?): T
	if here == nil or here == default then
		return life
	end
	local config = configOf(here)
	return if config ~= nil then config else life
end

-- whether the point is in the box (its faces count as in): ClubZone.inside
function StickTone.inside(p: ClubZone.Point, lo: ClubZone.Point, hi: ClubZone.Point): boolean
	return ClubZone.inside(p, lo, hi)
end

-- the same for a point given as its three numbers: ClubZone.insideAt
function StickTone.insideAt(x: number, y: number, z: number, lo: ClubZone.Point, hi: ClubZone.Point): boolean
	return ClubZone.insideAt(x, y, z, lo, hi)
end

-- a new stick's mix: the target step settles at (1 inside, 0 outside), so a stick first seen inside is in the wash
-- at once and one first seen outside is its own colour
function StickTone.birth(inside: boolean): number
	return if inside then 1 else 0
end

-- the mix after dt seconds: toward 1 inside and 0 outside at 1 / fade a second, held in 0..1; with calm (reduce motion)
-- it is the target at once
function StickTone.step(mix: number, inside: boolean, dt: number, fade: number, calm: boolean?): number
	local target = StickTone.birth(inside)
	if calm == true then
		return target
	end
	local move = dt / fade
	if inside then
		return math.min(target, mix + move)
	end
	return math.max(target, mix - move)
end

-- the colour at the mix: base at 0, the wash at 1, between them a straight blend of R, G and B; base when there is no
-- wash yet (ClubRig has not published one)
function StickTone.colour(base: Color3, wash: Color3?, mix: number): Color3
	if wash == nil then
		return base
	end
	return Color3.new(
		base.R + (wash.R - base.R) * mix,
		base.G + (wash.G - base.G) * mix,
		base.B + (wash.B - base.B) * mix
	)
end

return StickTone
