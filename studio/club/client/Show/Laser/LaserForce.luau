--!strict
-- LaserForce: the staff's laser force as the laser engine plays it (brief 51 items 39, 53 and 82), read from a venue
-- Configuration's attributes. The STAFF panel's LASERS row has ClubLights stamp ClubLightsNames.Attr's LaserLevel (one of
-- ClubLightsNames.Laser.LEVELS, LaserNames.Level's values) and LaserAt (the server time of the press); the LIGHTS row's
-- LASER SWEEP is the LIGHTS cue Kind Sweep with its At (server time). Each is a force:
--   - a LASERS press forces a shape at its level (shape nil: the engine picks the section's shape at that level);
--   - a LASER SWEEP forces the venue level with LaserNames.Shape.Sweep.
-- The newer press (the later server time) wins; on a tie the LASERS press does. A press value that isn't one (a level
-- that isn't a level, a time that isn't a finite number, a cue that isn't Sweep) is no press, so the other one stands.
-- A force snaps in on the first downbeat at or after the press's beat (a press exactly on a downbeat starts on it) and
-- holds for `bars` bars: to the downbeat that many after its start, or, past the track's last downbeat, that many bars
-- of beatsPerBar beats. It is over (nil) once nowBeat reaches its end; a newer press that is over leaves no force, since
-- it replaced the older one.
--
-- API:
--   LaserForce.read(input) -> (Force?, Why?)
--     the force in play now or still to start, else nil and why: None (no press), Expired, Invalid (a beat clock or bars
--     answer, or nowBeat, that isn't usable) or NoDownbeat (no downbeat at or after the press: the track ends first).
--     Input:
--       level, pressedAt   the Configuration's LaserLevel and LaserAt, as read (any value)
--       kind, at           the Configuration's LIGHTS cue Kind and At, as read (any value)
--       nowBeat            the song's beat now
--       beatAt(t)          the song's beat at server time t, nil where the clock has none
--       downbeats          the track's downbeats (beat numbers, strictly increasing)
--       beatsPerBar        beats in a bar past the last downbeat
--       bars(level, shape, atBeat)   the force's length in whole bars: the section's shape length at that level for the
--                          section holding atBeat (shape nil), or the sweep's length (shape Sweep); nil or not a
--                          positive integer reads as Invalid
--   LaserForce.running(force, nowBeat) -> Level?
--     the level a force plays at nowBeat: its level from its atBeat until its untilBeat, nil before, after or with none
--   LaserForce.forceable(shape) -> boolean
--     whether a force may name the shape: it is a shape the engine draws in full (LaserDraw.isReady), so a stub shape
--     that draws nothing is never forced
--   LaserForce.Why        the reasons, by name
-- The result is a new table per call. Pure: no Roblox API, no Kit. Test: studio/club/tests/show/laser_force.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserForce. Mirror of
-- studio/club/client/Show/Laser/LaserForce.luau.
local BeatMap = require("../BeatMap")
local ClubLightsNames = require("../../ClubLightsNames")
local LaserDraw = require("./LaserDraw")
local LaserNames = require("./LaserNames")

type Level = LaserNames.Level
type Shape = LaserNames.Shape

export type Force = { level: Level, shape: Shape?, atBeat: number, untilBeat: number }
export type Input = {
	level: unknown,
	pressedAt: unknown,
	kind: unknown,
	at: unknown,
	nowBeat: number,
	beatAt: (serverTime: number) -> number?,
	downbeats: { number },
	beatsPerBar: number,
	bars: (level: Level, shape: Shape?, atBeat: number) -> number?,
}
export type Why = "none" | "expired" | "invalid" | "no_downbeat"

local WHY: { None: Why, Expired: Why, Invalid: Why, NoDownbeat: Why } =
	{ None = "none", Expired = "expired", Invalid = "invalid", NoDownbeat = "no_downbeat" }

-- LaserNames' level names and the shapes the engine draws in full, as sets of plain strings: LaserNames.Level's values
-- and the keys of LaserNames.LevelOf that LaserDraw.isReady holds (a stub shape draws nothing, so a force never names one)
local IS_LEVEL: { [string]: boolean } = {}
for _, name in LaserNames.Level do
	if type(name) == "string" then
		IS_LEVEL[name] = true
	end
end
table.freeze(IS_LEVEL)
local IS_SHAPE: { [string]: boolean } = {}
for name in LaserNames.LevelOf do
	if type(name) == "string" and LaserDraw.isReady(name) then
		IS_SHAPE[name] = true
	end
end
table.freeze(IS_SHAPE)

-- the Level a value names (an attribute's, any type), nil for anything else: the set check narrows the string
local function levelOf(x: unknown): Level?
	if type(x) == "string" and IS_LEVEL[x] == true then
		return x :: Level -- checked against LaserNames.Level's values just above
	end
	return nil
end
-- the Shape a name names that the engine draws in full, nil for anything else
local function shapeOf(x: string): Shape?
	if IS_SHAPE[x] == true then
		return x :: Shape -- checked against LaserNames.LevelOf's shapes just above
	end
	return nil
end

-- LASER SWEEP's force: the venue level with the sweep shape
local VENUE: Level = assert(levelOf(LaserNames.Level.Venue), "LaserForce: LaserNames.Level has no venue")
local SWEEP: Shape = assert(shapeOf(LaserNames.Shape.Sweep), "LaserForce: LaserNames.LevelOf has no sweep")

local LaserForce = {}

LaserForce.Why = table.freeze(WHY)

function LaserForce.forceable(shape: string): boolean
	return shapeOf(shape) ~= nil
end

local function finite(x: unknown): number?
	if type(x) == "number" and BeatMap.isFinite(x) then
		return x
	end
	return nil
end

-- the press in force: its level, shape and server time, the newer of the LASERS press and LASER SWEEP; nil when neither
local function pressOf(input: Input): (Level?, Shape?, number?)
	local level: Level? = levelOf(input.level)
	local pressedAt = finite(input.pressedAt)
	local laserAt = if level ~= nil then pressedAt else nil
	local sweepAt = if input.kind == ClubLightsNames.Kind.Sweep then finite(input.at) else nil
	if laserAt ~= nil and (sweepAt == nil or laserAt >= sweepAt) then
		return level, nil, laserAt
	elseif sweepAt ~= nil then
		return VENUE, SWEEP, sweepAt
	end
	return nil, nil, nil
end

-- the index of the first downbeat at or after beat, nil when none is
local function snapIndex(downbeats: { number }, beat: number): number?
	local i = BeatMap.bisectRight(downbeats, beat)
	if i >= 1 and downbeats[i] == beat then
		return i
	end
	return if i + 1 <= #downbeats then i + 1 else nil
end

local function wholeBars(n: number?): number?
	if n ~= nil and BeatMap.isFinite(n) and n >= 1 and n == math.floor(n) then
		return n
	end
	return nil
end

function LaserForce.read(input: Input): (Force?, Why?)
	local level: Level?, shape: Shape?, serverAt: number? = pressOf(input)
	if level == nil or serverAt == nil then
		return nil, WHY.None
	end
	local pressBeat = finite(input.beatAt(serverAt))
	local nowBeat = finite(input.nowBeat)
	if pressBeat == nil or nowBeat == nil then
		return nil, WHY.Invalid
	end
	local downbeats = input.downbeats
	local i = snapIndex(downbeats, pressBeat)
	if i == nil then
		return nil, WHY.NoDownbeat
	end
	local atBeat = downbeats[i]
	local bars = wholeBars(input.bars(level, shape, atBeat))
	if bars == nil then
		return nil, WHY.Invalid
	end
	local after: number? = downbeats[i + bars]
	local untilBeat = if after ~= nil then after else atBeat + bars * input.beatsPerBar
	if nowBeat >= untilBeat then
		return nil, WHY.Expired
	end
	return { level = level, shape = shape, atBeat = atBeat, untilBeat = untilBeat }, nil
end

function LaserForce.running(force: Force?, nowBeat: number): Level?
	if force == nil or nowBeat < force.atBeat or nowBeat >= force.untilBeat then
		return nil
	end
	return force.level
end

return table.freeze(LaserForce)
