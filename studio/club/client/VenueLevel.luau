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
--   VenueLevel.newHit(keys, accept) -> Hit
--     keys: each LED strip's limiter key by its wall key (FlashGuard.emitterKey of the architecture family and the wall's
--     key, made once per strip); accept: the venue session's flash limiter (FlashGuard.emitter on the session's state at the
--     venue's Show.Flash.MaxRate), asked with a strip's key and the session's clock (brief 55 items 6, 7 and 23)
--   VenueLevel.hit(l, row, strobing, beat, dt, smooth) -> number?
--     the strips' hit source this frame, before any limit: 1 on an onset, easing to 0 over smooth seconds. An onset is the
--     show's own: on a frame with a room row (row true) each new accepted flash (strobing, VenueColours' strip hit:
--     strobing's rise, so the room's flash guard has already counted it); on a frame with none (BASELINE) each new beat of
--     the heads' grid (beat, VenueHeadLevels.beat, the flash cap's). nil on a frame with no row and no grid (reduce motion,
--     no tempo): no hit source, so the strips keep the sectional level. The ring runs' patterns take this (their own
--     per-run limit, StadiumLedPatterns' allowFlash, on the same keys and clock)
--   VenueLevel.strips(l, t, held, shown) -> { [string]: number }?
--     each strip's hit this frame, by wall key, after VenueLevel.hit: on this frame's onset a strip whose limiter accepts it
--     at the session's clock t takes 1, and every strip eases over the smooth VenueLevel.hit took; a strip refused keeps
--     easing from its last hit. held (nil: none) names the walls another writer limits this frame (the ring runs' patterns,
--     by key): they aren't asked. shown false (a staff cue's lit stands in place of the levels) asks none. nil exactly when
--     VenueLevel.hit gave nil. The map is the handle's, reused every frame. Allocation: none
--   VenueLevel.flash(l, t) -> boolean
--     a flash of every strip at once (a staff cue's on-edge): each strip's limiter asked at t; true when one accepts
--   VenueLevel.most(hits) -> number: the largest strip hit (0 with none), for the walls' shared level
--   VenueLevel.clearHit(l): no hit, none remembered (the limiter's record stays the session's)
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
export type Hit = {
	strobing: boolean,
	beat: number?,
	-- the unlimited source, whether this frame had an onset, its ease factor and whether it has a source
	source: number,
	onset: boolean,
	ease: number,
	live: boolean,
	keys: { [string]: string },
	accept: (key: string, t: number) -> boolean,
	hits: { [string]: number },
}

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

function VenueLevel.newHit(keys: { [string]: string }, accept: (key: string, t: number) -> boolean): Hit
	local hits: { [string]: number } = {}
	for wall in keys do
		hits[wall] = 0
	end
	return {
		strobing = false,
		beat = nil,
		source = 0,
		onset = false,
		ease = 1,
		live = false,
		keys = keys,
		accept = accept,
		hits = hits,
	}
end

function VenueLevel.clearHit(l: Hit)
	l.strobing, l.beat, l.source, l.onset, l.ease, l.live = false, nil, 0, false, 1, false
	for wall in l.hits do
		l.hits[wall] = 0
	end
end

function VenueLevel.hit(l: Hit, row: boolean, strobing: boolean, beat: number?, dt: number, smooth: number): number?
	l.onset = if row then strobing and not l.strobing else beat ~= nil and beat ~= l.beat
	l.strobing, l.beat = strobing, beat
	l.ease = math.exp(-dt / smooth)
	l.source *= l.ease
	if l.onset then
		l.source = 1
	end
	l.live = row or beat ~= nil
	return if l.live then l.source else nil
end

function VenueLevel.strips(l: Hit, t: number, held: { [string]: any }?, shown: boolean): { [string]: number }?
	local hits, ease = l.hits, l.ease
	local asks = l.onset and shown
	for wall, key in l.keys do
		local v = hits[wall] * ease
		if asks and (held == nil or held[wall] == nil) and l.accept(key, t) then
			v = 1
		end
		hits[wall] = v
	end
	return if l.live then hits else nil
end

function VenueLevel.flash(l: Hit, t: number): boolean
	local any = false
	for _, key in l.keys do
		any = l.accept(key, t) or any
	end
	return any
end

function VenueLevel.most(hits: { [string]: number }): number
	local most = 0
	for _, v in hits do
		most = math.max(most, v)
	end
	return most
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
