--!strict
-- A placed zone's level and its output chain (brief 61 item 182; Kit.Sound.PlacedLevel). Pure Luau: positions, Kit's
-- rows and the instance calls come in, so PlacedChain (the server's glue) and the offline test
-- (studio/sound/tests/placedlevel.luau) run one rule.
-- The level: every emitter of a zone plays the same signal in step, so a listener hears their roll-offs summed. A
-- placed zone's `reach` (that sum at its floor's centre) is set against the hall zone it names (`over`, heard at overAt
-- from its emitter at overFrom) so the centre sits overDb above it; the gain does that once, on the zone's chain, never
-- per emitter. The ceiling: the emitters sum after any limiter, so the limiter sits where its level is the one heard at
-- the centre. The chain is player -> Drive (an AudioFader at gain x reach) -> Limit (an AudioLimiter at MaxLevel
-- ceilingDb) -> Trim (an AudioFader at 1 / reach) -> every emitter the player fed, so the centre hears the limiter's
-- output exactly (Trim x reach = 1): the gain's level, with every peak at or below ceilingDb. Drive is a fader, so what
-- reads a player's outputs through its effects (DalbitSound's MusicFade.outputs: the crossfade's tail, the player DJ's
-- decks, the HYPE cheer) wires into Drive and goes through the same gain and limiter.
--   PlacedLevel.roll(distance, near, far) -> number   the linear roll-off of Kit's LINEAR zones: 1 within near, 0 from
--                                                      far on, even between
--   PlacedLevel.reach(points, at, near, far) -> number  the summed roll-off at `at` of emitters at `points` (each
--                                                      { x, y, z }, any one frame, at in it)
--   PlacedLevel.levels(row, volume, overVolume, overRoll) -> Levels  row: the zone's Kit.Sound.PlacedLevel row; volume:
--                                                      its tracks' player volume; overVolume: the hall zone's tracks'
--                                                      volume times its built fader; overRoll: the hall zone's roll-off
--   PlacedLevel.heard(levels, volume, reach) -> number  the level at a point the emitters reach `reach` at, through the
--                                                      chain, for a player at `volume`: volume x drive x trim x reach
--   PlacedLevel.insert(api, player, levels) -> Inserted?  builds the chain between the player and the targets of the
--                                                      wires leaving it (each such wire replaced by one from Trim);
--                                                      nil when no wire leaves the player (nothing changed)
-- Types: Row, Roll, Levels, Api<T, W>, Inserted<T>.
-- ModuleScript at ServerScriptService.DalbitSound.PlacedLevel. Mirror of studio/sound/PlacedLevel.luau in the project
-- folder.
local PlacedLevel = {}

-- the chain's instance names, and the Roblox class the glue finds the player's wires by
PlacedLevel.Names = table.freeze({
	Drive = "LevelDrive",
	Limit = "LevelLimit",
	Trim = "LevelTrim",
	Class = table.freeze({ Wire = "Wire" }),
})

local DB_PER_DECADE = 20 -- an amplitude's decibels: 20 log10

export type Row = {
	reach: number,
	over: string,
	overFrom: { number },
	overAt: { number },
	overDb: number,
	ceilingDb: number,
}

export type Roll = { near: number, far: number }

export type Levels = {
	target: number, -- the level heard at the centre: the hall's, overDb up
	gain: number, -- target / (volume x reach)
	drive: number,
	trim: number,
	ceilingDb: number,
}

-- the instance calls insert works through: Instances on the server, plain tables in the test
export type Api<T, W> = {
	wiresFrom: (source: T) -> { W },
	target: (wire: W) -> T,
	fader: (name: string, volume: number) -> T,
	limiter: (name: string, maxLevel: number) -> T,
	wire: (from: T, to: T) -> W,
	unwire: (wire: W) -> (),
}

export type Inserted<T> = { drive: T, limit: T, trim: T, targets: { T } }

function PlacedLevel.roll(distance: number, near: number, far: number): number
	if distance <= near then
		return 1
	end
	return math.max(0, (far - distance) / (far - near))
end

function PlacedLevel.reach(points: { { number } }, at: { number }, near: number, far: number): number
	local sum = 0
	for _, p in points do
		local d = 0
		for i, v in at do
			d += (p[i] - v) ^ 2
		end
		sum += PlacedLevel.roll(math.sqrt(d), near, far)
	end
	return sum
end

function PlacedLevel.levels(row: Row, volume: number, overVolume: number, overRoll: Roll): Levels
	local over = overVolume * PlacedLevel.reach({ row.overFrom }, row.overAt, overRoll.near, overRoll.far)
	local target = over * 10 ^ (row.overDb / DB_PER_DECADE)
	local gain = target / (volume * row.reach)
	return table.freeze({
		target = target,
		gain = gain,
		drive = gain * row.reach,
		trim = 1 / row.reach,
		ceilingDb = row.ceilingDb,
	})
end

function PlacedLevel.heard(levels: Levels, volume: number, reach: number): number
	return volume * levels.drive * levels.trim * reach
end

function PlacedLevel.insert<T, W>(api: Api<T, W>, player: T, levels: Levels): Inserted<T>?
	local old = api.wiresFrom(player)
	if #old == 0 then
		return nil
	end
	local targets = {}
	for _, w in old do
		table.insert(targets, api.target(w))
	end
	local N = PlacedLevel.Names
	local drive = api.fader(N.Drive, levels.drive)
	local limit = api.limiter(N.Limit, levels.ceilingDb)
	local trim = api.fader(N.Trim, levels.trim)
	api.wire(player, drive)
	api.wire(drive, limit)
	api.wire(limit, trim)
	for _, t in targets do
		api.wire(trim, t)
	end
	for _, w in old do
		api.unwire(w)
	end
	return { drive = drive, limit = limit, trim = trim, targets = targets }
end

return table.freeze(PlacedLevel)
