--!strict
-- The glowsticks' colour choice, pure (no game access) so it runs offline: StickColor (the client script) feeds it the
-- positions, the clock and the colours. A stick is in the wash's colour inside ECLIPSE (the box ClubMin..ClubMax,
-- vestibule included, as the crowd's zone) and in its own outside; the mix runs 0 (its own) to 1 (the wash) and moves
-- over the fade's seconds as the stick crosses the boundary, so the colour never pops.
-- ModuleScript at ReplicatedStorage.DalbitClub.StickTone. Mirror of studio/club/client/StickTone.luau in the project
-- folder. Tested by studio/club/tests/stick.luau.
local ClubZone = require("./ClubZone")

local StickTone = {}

-- whether the point is in the box (its faces count as in): ClubZone.inside
function StickTone.inside(p: ClubZone.Point, lo: ClubZone.Point, hi: ClubZone.Point): boolean
	return ClubZone.inside(p, lo, hi)
end

-- the mix after dt seconds: toward 1 inside and 0 outside at 1 / fade a second, held in 0..1; with calm (reduce motion)
-- it is the target at once
function StickTone.step(mix: number, inside: boolean, dt: number, fade: number, calm: boolean?): number
	local target = if inside then 1 else 0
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
