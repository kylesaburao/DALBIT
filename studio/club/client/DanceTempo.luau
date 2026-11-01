-- The dances' tempo (brief 18 items 16 and 33): every dance plays at the playing ECLIPSE track's tempo, its beat 0 on
-- the track's beat grid. On a normal night's club track a move plays at the track's tempo (speed); while hyped (a hard
-- track, or the event) its loop runs in a whole number of the track's beats, Kit.ClubLife.HardCycle's, phase-locked so
-- every repeat lands on the beat. Shared by the server's crowd (ClubDance) and DJs (ClubLife) and each client's own
-- dancing (DancePlay) and bounce (DanceBounce). A name DanceBeats lacks (the lounge's Drink and Toast) is no dance:
-- rate 1, no position, no lock, no bounce.
--   DanceTempo.base(name)          -- the animation's authored tempo in BPM (60 * beats / period, from DanceBeats), or
--                                  -- nil for no dance
--   DanceTempo.speed(name, bpm)    -- a normal night's speed: bpm / base, halved or doubled until it lies in
--                                  -- Kit.ClubLife.TempoFold {min, max}; 1 when bpm or base is nil
--   DanceTempo.cycle(name, bpm, hyped) -- the track beats one loop lasts: while hyped, HardCycle[name], doubled while
--                                  -- its rate would pass Kit.ClubLife.MaxRate; else the loop's beats at speed's power
--                                  -- of two; nil for no dance or no bpm
--   DanceTempo.rate(name, bpm, hyped, scale?) -- the playback speed: speed(name, bpm) on a normal night; while hyped,
--                                  -- period / (cycle * 60 / bpm); with a scale (a player's step, DanceTempo.scale),
--                                  -- speed(name, bpm) * scale, hyped or not; 1 for no dance or no bpm
--   DanceTempo.scales(name, bpm)   -- the steps a player's slider offers in ECLIPSE, ascending: each of
--                                  -- Kit.ClubLife.SliderSteps, a multiple of speed(name, bpm) (the move's own beats at
--                                  -- the track's tempo), kept when its rate is within MaxRate and its loop's start
--                                  -- lands back on the track's beat grid within the slowest step's loop, after whole
--                                  -- beats (whole bars from BarBeats up); DoubleStep only for a double-time move
--                                  -- (HardCycle under its own beats), whose HardCycle it is; { 1 } for no dance or no
--                                  -- bpm
--   DanceTempo.scale(name, bpm, slider?, hyped) -- the step of scales nearest the slider's value (the larger on a
--                                  -- tie); with no value (the slider untouched, or a pair's dance) the default notch:
--                                  -- while hyped a double-time move's HardCycle (DoubleStep, where offered), else 1
--   DanceTempo.position(name, bpm, seconds, downbeat, hyped, scale?) -- the TimePosition (authored seconds of the loop)
--                                  -- at `seconds` into the track: beat 0 (phase) on the grid counted from downbeat,
--                                  -- at rate(...), so each loop starts on a beat (a bar's downbeat for a cycle of
--                                  -- BarBeats or more); nil for no dance or no bpm
--   DanceTempo.correct(current, target, rate, length) -- the phase lock's speed: rate * (1 + LockGain * error /
--                                  -- length), the error target - current wrapped to half a loop of `length` authored
--                                  -- seconds, the nudge within LockClamp; rate alone inside half LockTolerance
--   DanceTempo.steer(track, name, bpm, seconds, downbeat, hyped, scale?) -- sets a playing loop's speed: while hyped
--                                  -- and the track's time is known, correct() toward position(); else rate(); set only
--                                  -- when it changes. A one-shot (Looped false) is never corrected: it plays at rate
--   DanceTempo.dip(name, bpm, seconds, downbeat) -- the bounce: studs a dancer's root dips at `seconds`, BounceDepth on
--                                  -- each beat of the grid, eased in over BounceAttack of the beat before and out
--                                  -- over the beat after at BounceDecay; 0 for an airborne move, a BounceSkip one (the
--                                  -- DJs' deck loops), no dance or no bpm
--   DanceTempo.track(player)       -- the playing track's key (the AudioPlayer's Track) and its seconds (Transport.at:
--                                  -- from TrackStart on the server clock, or PausedAt); nil with no track, the key
--                                  -- alone with no start; player is the AudioPlayer or an Attributed stand-in
--   DanceTempo.downbeat(cueMap)    -- the map's first cue time (ClubCues.parse; cues land on downbeats), 0 (the
--                                  -- track's start) for an empty map
--   DanceTempo.hyped(eventOn, key) -- whether the club is at its hype: the event on, or track key in the club's hard
--                                  -- set (the rate's rule, the lock's, the bounce's and the drop lift's)
--   DanceTempo.use(deps)           -- offline only (the tests): Deps below, from Kit.ClubLife and DanceBeats
-- In the place its values come from the modules beside it (DanceBeats, ClubCues), ReplicatedStorage.DalbitSound's
-- Transport and ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Client, published by ClubLife, read on first
-- use): TempoFoldMin, TempoFoldMax, HardTracks, HardCycle (name=beats, comma-joined), MaxRate, BarBeats, SliderSteps
-- (comma-joined), DoubleStep, LockGain, LockClamp, LockTolerance, BounceDepth, BounceAttack, BounceDecay and BounceSkip
-- (comma-joined).
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceTempo. Mirror of studio/club/client/DanceTempo.luau in the project
-- folder.
local ClubCues = require("./ClubCues")

local DanceTempo = {}

local SECONDS_A_MINUTE = 60 -- a BPM's minute
local TIE = 1e-9 -- two values this close are equal (float rounding): a tie between steps, a whole number of beats

export type Beat = { period: number, beats: number, phase: number, airborne: boolean }
export type Deps = {
	beats: { [string]: Beat },
	cues: { parse: (string?) -> ({ ClubCues.Cue }, { string }) },
	transport: { at: (number, number?, number) -> number },
	fold: { number },
	hard: { string },
	cycles: { [string]: number },
	maxRate: number,
	bar: number,
	steps: { number },
	double: number,
	gain: number,
	clamp: number,
	tolerance: number,
	bounce: { depth: number, attack: number, decay: number, skip: { string } },
	now: () -> number,
}

local deps: Deps? = nil

function DanceTempo.use(d: Deps)
	deps = d
end

local function cyclesOf(joined: string): { [string]: number }
	local out = {}
	for _, pair in string.split(joined, ",") do
		local parts = string.split(pair, "=")
		out[parts[1]] = tonumber(parts[2]) :: number
	end
	return out
end

local function numbersOf(joined: string): { number }
	local out = {}
	for _, n in string.split(joined, ",") do
		table.insert(out, tonumber(n) :: number)
	end
	return out
end

local function get(): Deps
	if not deps then
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local life = ReplicatedStorage:WaitForChild("ClubLife")
		local function a(name: string): any
			return life:GetAttribute(name)
		end
		deps = {
			beats = require(script.Parent:WaitForChild("DanceBeats")),
			cues = require(script.Parent:WaitForChild("ClubCues")),
			transport = require(ReplicatedStorage:WaitForChild("DalbitSound"):WaitForChild("Transport")),
			fold = { a("TempoFoldMin"), a("TempoFoldMax") },
			hard = string.split(a("HardTracks") or "", ","),
			cycles = cyclesOf(a("HardCycle") or ""),
			maxRate = a("MaxRate"),
			bar = a("BarBeats"),
			steps = numbersOf(a("SliderSteps") or ""),
			double = a("DoubleStep"),
			gain = a("LockGain"),
			clamp = a("LockClamp"),
			tolerance = a("LockTolerance"),
			bounce = {
				depth = a("BounceDepth"),
				attack = a("BounceAttack"),
				decay = a("BounceDecay"),
				skip = string.split(a("BounceSkip") or "", ","),
			},
			now = function()
				return workspace:GetServerTimeNow()
			end,
		}
	end
	return deps :: Deps
end

function DanceTempo.base(name: string): number?
	local b = get().beats[name]
	return if b then SECONDS_A_MINUTE * b.beats / b.period else nil
end

function DanceTempo.speed(name: string, bpm: number?): number
	local base = DanceTempo.base(name)
	if not (bpm and base) then
		return 1
	end
	local fold = get().fold
	local s = bpm / base
	while s > fold[2] do
		s /= 2
	end
	while s < fold[1] do
		s *= 2
	end
	return s
end

-- the playback speed that runs a loop of b in `cycle` track beats at bpm
local function cycleRate(b: Beat, bpm: number, cycle: number): number
	return b.period / (cycle * SECONDS_A_MINUTE / bpm)
end

function DanceTempo.cycle(name: string, bpm: number?, hyped: boolean): number?
	local d = get()
	local b = d.beats[name]
	if not (b and bpm) then
		return nil
	end
	if not hyped then
		return b.period * bpm / (SECONDS_A_MINUTE * DanceTempo.speed(name, bpm))
	end
	local cycle = d.cycles[name] or b.beats
	while cycleRate(b, bpm, cycle) > d.maxRate do
		cycle *= 2
	end
	return cycle
end

function DanceTempo.rate(name: string, bpm: number?, hyped: boolean, scale: number?): number
	local b = get().beats[name]
	if not (b and bpm) then
		return 1
	end
	if scale then
		return DanceTempo.speed(name, bpm) * scale
	end
	if not hyped then
		return DanceTempo.speed(name, bpm)
	end
	return cycleRate(b, bpm, DanceTempo.cycle(name, bpm, true) :: number)
end

-- whether a loop of `loop` track beats starts back on the grid within `within` beats, after whole beats (whole bars
-- from a bar up)
local function onBeat(loop: number, within: number, bar: number): boolean
	local n = 1
	while n * loop <= within + TIE do
		local span = n * loop
		if math.abs(span - math.round(span)) < TIE then
			local whole = math.round(span)
			return whole < bar or whole % bar == 0
		end
		n += 1
	end
	return false
end

-- a double-time move: its HardCycle is under its own beats
local function isDouble(d: Deps, name: string, b: Beat): boolean
	return (d.cycles[name] or b.beats) < b.beats
end

function DanceTempo.scales(name: string, bpm: number?): { number }
	local d = get()
	local cycle = DanceTempo.cycle(name, bpm, false) -- the loop's track beats at step 1
	if not (cycle and bpm) then
		return { 1 }
	end
	local b = d.beats[name]
	local slowest = math.huge
	for _, s in d.steps do
		slowest = math.min(slowest, s)
	end
	local out = {}
	for _, s in d.steps do
		local offered = s ~= d.double or isDouble(d, name, b)
		if offered and DanceTempo.rate(name, bpm, false, s) <= d.maxRate and onBeat(cycle / s, cycle / slowest, d.bar) then
			table.insert(out, s)
		end
	end
	table.sort(out)
	return out
end

function DanceTempo.scale(name: string, bpm: number?, slider: number?, hyped: boolean): number
	local steps = DanceTempo.scales(name, bpm)
	if slider == nil then
		local d = get()
		local b = d.beats[name]
		local double = hyped and b ~= nil and isDouble(d, name, b) and table.find(steps, d.double) ~= nil
		return if double then d.double else 1
	end
	local best, gap = steps[1], math.huge
	for _, s in steps do
		local g = math.abs(slider - s)
		if g < gap - TIE or (g <= gap + TIE and s > best) then
			best, gap = s, g
		end
	end
	return best
end

function DanceTempo.position(
	name: string,
	bpm: number?,
	seconds: number,
	downbeat: number,
	hyped: boolean,
	scale: number?
): number?
	local b = get().beats[name]
	if not (b and bpm) then
		return nil
	end
	return ((seconds - downbeat) * DanceTempo.rate(name, bpm, hyped, scale) + b.phase) % b.period
end

function DanceTempo.correct(current: number, target: number, rate: number, length: number): number
	local d = get()
	local err = (target - current + length / 2) % length - length / 2
	if math.abs(err) / rate <= d.tolerance / 2 then
		return rate
	end
	return rate * (1 + math.clamp(d.gain * err / length, -d.clamp, d.clamp))
end

function DanceTempo.steer(
	track: any,
	name: string,
	bpm: number?,
	seconds: number?,
	downbeat: number,
	hyped: boolean,
	scale: number?
)
	local rate = DanceTempo.rate(name, bpm, hyped, scale)
	local b = get().beats[name]
	if hyped and b and seconds and track.Looped ~= false then
		local target = DanceTempo.position(name, bpm, seconds, downbeat, true, scale)
		if target then
			rate = DanceTempo.correct(track.TimePosition, target, rate, b.period)
		end
	end
	if track.Speed ~= rate then
		track:AdjustSpeed(rate)
	end
end

function DanceTempo.dip(name: string, bpm: number?, seconds: number, downbeat: number): number
	local d = get()
	local b = d.beats[name]
	if not (b and bpm) or b.airborne or table.find(d.bounce.skip, name) then
		return 0
	end
	local x = ((seconds - downbeat) * bpm / SECONDS_A_MINUTE) % 1 -- the share of a beat since the last one
	local bounce = d.bounce
	local rise = 1 - bounce.attack -- where the ease in toward the next beat starts
	if x >= rise then
		local u = (x - rise) / bounce.attack
		return bounce.depth * u * u * (3 - 2 * u)
	end
	local floor = math.exp(-bounce.decay * rise)
	return bounce.depth * (math.exp(-bounce.decay * x) - floor) / (1 - floor)
end

-- What track reads from the AudioPlayer: its attributes (an offline test's stand-in has only GetAttribute).
export type Attributed = { GetAttribute: (Attributed, string) -> unknown? }

local function attribute(source: Instance | Attributed, name: string): unknown?
	if typeof(source) == "Instance" then
		return source:GetAttribute(name)
	end
	return source:GetAttribute(name)
end

function DanceTempo.track(player: Instance | Attributed): (string?, number?)
	local key = attribute(player, "Track")
	if type(key) ~= "string" then
		return nil, nil
	end
	local start, paused = attribute(player, "TrackStart"), attribute(player, "PausedAt")
	if type(paused) ~= "number" then
		paused = nil
	end
	if type(start) ~= "number" and not paused then
		return key, nil
	end
	local d = get()
	return key, d.transport.at(if type(start) == "number" then start else 0, paused, d.now())
end

function DanceTempo.downbeat(cueMap: string?): number
	local cues = get().cues.parse(cueMap)
	return if cues[1] then cues[1].t else 0
end

function DanceTempo.hyped(eventOn: boolean, key: string?): boolean
	return eventOn or (key ~= nil and table.find(get().hard, key) ~= nil)
end

return DanceTempo
