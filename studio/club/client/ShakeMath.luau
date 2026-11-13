--!strict
-- ECLIPSE's camera shake, its numbers (README "camera shake"; ClubShake is the runtime glue): pure, values passed in
-- (Kit.ClubLife.Client's Shake* as ClubLife publishes them), so the offline test drives it.
--   ShakeMath.decay(jolt, dt, seconds)  -- a drop's jolt after dt seconds: falling by e every `seconds`
--                                       -- (ShakeDropDecay)
--   ShakeMath.strength(x, y, seated, centre, radii, club, pit, rim) -- the shake's strength at the plate point (x, y)
--                                       -- (plan terms: the player's position taken into the venue's plate,
--                                       -- VenueHere.toPlate): club (ShakeClub) seated or across the club, rising to
--                                       -- pit (ShakePit) inside the dance pit's oval (centre, a plate point; semi-axes
--                                       -- radii.X along plan x and radii.Y along plan y) and easing back over rim
--                                       -- (ShakeRim, a share of the radii) outside it
--   ShakeMath.pulse(beat, swell, jolt, swellMin, drop) -- the pulse: the Beat envelope scaled from swellMin at no swell
--                                       -- to 1 at full swell, plus drop (ShakeDrop) times the jolt
--   ShakeMath.gridBeat(since, decay)    -- the beat envelope on the show's beat grid, the shape of ClubRig's Beat: 1 on
--                                       -- a grid beat, falling by e every decay seconds (BeatDecay) over the `since`
--                                       -- seconds after it; 0 for a negative or non-finite since
-- The centre needs only .X and .Y (plan x and y), radii .X and .Y. Tested by studio/club/tests/clubclient.luau and (gridBeat)
-- studio/club/tests/shakebeat.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.ShakeMath. Mirror of studio/club/client/ShakeMath.luau in the project
-- folder.
local ShakeMath = {}

export type Flat = { X: number, Y: number } | Vector3
export type Radii = { X: number, Y: number } | Vector2

function ShakeMath.decay(jolt: number, dt: number, seconds: number): number
	return jolt * math.exp(-dt / seconds)
end

function ShakeMath.strength(
	x: number,
	y: number,
	seated: boolean,
	centre: Flat,
	radii: Radii,
	club: number,
	pit: number,
	rim: number
): number
	if seated then
		return club
	end
	-- the distance in the oval's own units: 1 on its edge
	local d = math.sqrt(((x - centre.X) / radii.X) ^ 2 + ((y - centre.Y) / radii.Y) ^ 2)
	local t = math.clamp((d - 1) / rim, 0, 1)
	local w = 1 - t * t * (3 - 2 * t) -- smoothstep from the oval's edge out to rim past it
	return club + (pit - club) * w
end

function ShakeMath.pulse(beat: number, swell: number, jolt: number, swellMin: number, drop: number): number
	return beat * (swellMin + (1 - swellMin) * swell) + drop * jolt
end

function ShakeMath.gridBeat(since: number, decay: number): number
	-- since ~= since: NaN; math.huge passes and falls to 0
	if since ~= since or since < 0 then
		return 0
	end
	return math.exp(-since / decay)
end

return table.freeze(ShakeMath)
