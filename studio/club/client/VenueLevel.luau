--!strict
-- A rig with no ClubRig script's music level and what its lights take from it (brief 46 item 41). ClubRig's level is the
-- music's RMS over its running peak, smoothed (ClubRigLevels.step, bound to its analyzer); a venue session has the show
-- frame's energy, in coarse buckets well under 1, so this gives that energy the same meaning. Pure Luau, no Roblox API:
-- every value is passed in.
--   VenueLevel.new() -> Level
--   VenueLevel.step(l, track, energy, dt, smooth) -> number
--     this frame's level, 0..1: energy over its running peak for the track, eased over smooth seconds. A new track starts
--     the peak and the level at 0. A peak of 0 (no energy heard yet) gives 0, so a silent start stays dark
--   VenueLevel.clear(l): no track, the peak and the level 0
--   VenueLevel.newHit() -> Hit
--   VenueLevel.hit(l, row, strobing, beat, dt, smooth, gap) -> number?
--     the LED strips' hit this frame: 1 on a hit, easing to 0 over smooth seconds. A hit is the show's own: on a frame with
--     a room row (row true) each new accepted flash (strobing, VenueColours' strip hit: strobing's rise, so the flash guard
--     has already counted it); on a frame with none (BASELINE) each new beat of the heads' grid (beat, VenueHeadLevels.beat,
--     the flash cap's). One nearer the last than gap seconds (1 / the comfort policy's flash rate) is left out, so no mix of
--     the two passes the cap. nil on a frame with no row and no grid (reduce motion, no tempo): no hit source, so the strips
--     keep the sectional level
--   VenueLevel.clearHit(l): no hit, none remembered
--   VenueLevel.lifted(level, hit, knee) -> number
--     the level the strips' look reads on a hit: level held to knee (ClubRigLed's LedBase) between hits, up by hit times
--     level past it, so the strips rise toward LedPeak on each hit, by as much as the section is loud
--   VenueLevel.breath(level, floor, low) -> number
--     a par's level, ClubRigPars' breath: floor while low (reduce motion, BASELINE), else from floor to full with level
--   VenueLevel.hazeRate(burst, base, life, energy, calm) -> number
--     a haze cabinet's puffs a second, RaveRigHaze's machine run steadily: burst puffs (a machine's puff on a drop) over a
--     puff's life at full, so about burst hang in the air, times the energy; calm holds it at base of that, as ECLIPSE's
--     own haze holds its share of its rate under reduce motion
-- State: each Level's and Hit's own; the module holds none. Test: studio/club/tests/show/venue_level.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueLevel. Mirror of studio/club/client/VenueLevel.luau.

export type Level = { track: string?, peak: number, level: number }
export type Hit = { strobing: boolean, beat: number?, since: number, hit: number }

local VenueLevel = {}

function VenueLevel.new(): Level
	return { track = nil, peak = 0, level = 0 }
end

function VenueLevel.step(l: Level, track: string?, energy: number, dt: number, smooth: number): number
	if track ~= l.track then
		l.track, l.peak, l.level = track, 0, 0
	end
	l.peak = math.max(l.peak, energy)
	local over = if l.peak > 0 then energy / l.peak else 0
	l.level += (over - l.level) * (1 - math.exp(-dt / smooth))
	return l.level
end

function VenueLevel.clear(l: Level)
	l.track, l.peak, l.level = nil, 0, 0
end

function VenueLevel.newHit(): Hit
	return { strobing = false, beat = nil, since = math.huge, hit = 0 }
end

function VenueLevel.clearHit(l: Hit)
	l.strobing, l.beat, l.since, l.hit = false, nil, math.huge, 0
end

function VenueLevel.hit(
	l: Hit,
	row: boolean,
	strobing: boolean,
	beat: number?,
	dt: number,
	smooth: number,
	gap: number
): number?
	local onset = if row then strobing and not l.strobing else beat ~= nil and beat ~= l.beat
	l.strobing, l.beat = strobing, beat
	l.since += dt
	l.hit *= math.exp(-dt / smooth)
	if onset and l.since >= gap then
		l.since, l.hit = 0, 1
	end
	if not row and beat == nil then
		return nil
	end
	return l.hit
end

function VenueLevel.lifted(level: number, hit: number, knee: number): number
	return math.min(level, knee) + (1 - knee) * level * hit
end

function VenueLevel.breath(level: number, floor: number, low: boolean): number
	return if low then floor else floor + (1 - floor) * level
end

function VenueLevel.hazeRate(burst: number, base: number, life: number, energy: number, calm: boolean): number
	return burst / life * (if calm then base else energy)
end

return table.freeze(VenueLevel)
