--!strict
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
-- The beat domain (brief 41 item 20, the show's shared beat behind Kit.ClubLife.ShowBeat.Dancers): the same rules with
-- the grid given as beats since its zero (ClubBeat.beats: the first downbeat), not song seconds and a downbeat, so a
-- tempo that drifts or changes at a knot moves the loops with it. The rate stays on the nominal bpm (ClubBeat's
-- Track.bpm). On a constant tempo, beats = (seconds - downbeat) * bpm / 60, each equals its seconds sibling.
--   DanceTempo.gridSeconds(bpm, beats) -- the seconds beats last at a constant bpm: position(..., gridSeconds(bpm,
--                                  -- beats), 0, ...) is positionAt(..., beats, ...)
--   DanceTempo.positionAt(name, bpm, beats, hyped, scale?) -- position() at `beats` on the grid; nil for no dance or
--                                  -- no bpm
--   DanceTempo.steerAt(track, name, bpm, beats?, hyped, scale?) -- steer() toward positionAt (rate() alone when beats
--                                  -- or bpm is nil)
--   DanceTempo.dipAt(name, beats)  -- dip() at `beats` on the grid; 0 for an airborne, BounceSkip or no dance
-- The beat lock, shared by the server's crowd (DanceCrowd.lock) and each client's NPC runner (brief 61 item 242):
--   DanceTempo.heard(seconds, song, speed) -> (bpm, seconds?, Grid) -- the music as heard at speed (song seconds
--                                  -- per real second, a player DJ's deck): the tempo times the speed, the seconds over
--                                  -- it and the song's beat (song: its shared Grid, or its cue map's as one) read at
--                                  -- real seconds times it, so a rate is the speed times the track's own and a place
--                                  -- stays on the song's beat
--   DanceTempo.steerHeard(track, name, bpm, seconds, grid, downbeat, hyped, lag?) -- one dancer's lock: its move steered
--                                  -- (steerAt on the grid when there is one, else steer from downbeat) at seconds less
--                                  -- its lag (a moment's ripple behind the beat). bpm, seconds and grid are the music as
--                                  -- heard (heard's), lag real seconds (a record's lag, in song seconds, over the speed)
--   DanceTempo.Grid                -- a track's shared beat: { bpm (Track.bpm), at (seconds) -> beats? (ClubBeat.beats) }
--   DanceTempo.grids(source, isOn, warnOnce) -- (key?) -> Grid?: a ClubBeat Source's tracks as Grids, one kept per
--                                  -- Track; nil for no key or while isOn() is false; nil for a key with no Track,
--                                  -- warned once (warnOnce, a ClubWarn) and not asked again. ClubDance builds the
--                                  -- crowd's over ClubLifeDeps' source
--   DanceTempo.grid(key?, venue?)  -- the place's Grid for the clients' dances (DanceBounce, DancePlay) in the venue (a
--                                  -- Kit.ShowVenues id; nil: ECLIPSE): Deps.grid, nil when Deps has none (offline)
--   DanceTempo.track(player)      -- the playing track's key (the AudioPlayer's Track) and its seconds (Transport.at:
--                                  -- from TrackStart on the server clock, or PausedAt); nil with no track, the key
--                                  -- alone with no start. The attributes' names are SoundNames.Attr's (Deps.music);
--                                  -- player is the AudioPlayer, or offline an Attributed stand-in
--   DanceTempo.downbeat(cueMap)    -- the map's first cue time (ClubCues.parse; cues land on downbeats), 0 (the
--                                  -- track's start) for an empty map
--   DanceTempo.hyped(eventOn, key, hard?) -- whether the club is at its hype: the event on, or track key in the club's
--                                  -- hard set (the rate's rule, the lock's, the bounce's and the drop lift's); hard, a
--                                  -- venue's own hard set in place of ECLIPSE's published one (ClubDance.start's)
--   DanceTempo.use(deps)           -- offline only (the tests): Deps below, from Kit.ClubLife and DanceBeats (grid
--                                  -- optional: a test's own Grid lookup)
-- In the place its values come from the modules beside it (DanceBeats, ClubCues), ReplicatedStorage.DalbitSound's
-- Transport and SoundNames, and ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Client, published by ClubLife,
-- read on first use): TempoFoldMin, TempoFoldMax, HardTracks, HardCycle (name=beats, comma-joined), MaxRate, BarBeats,
-- SliderSteps (comma-joined), DoubleStep, LockGain, LockClamp, LockTolerance, BounceDepth, BounceAttack, BounceDecay
-- and BounceSkip (comma-joined). Every name it reads is ClubClientNames'. A venue other than ECLIPSE adds its
-- Configuration (VenueHere.config, read when first asked about that venue) for its ShowBeatDancers. Each
-- venue's grid is its one client source (ClubBeatPlace.source(venue), shared with the shake and DjGear), on while its
-- Configuration's ShowBeatDancers is true. The first grid lookup for a venue starts a spawned setup that obtains the
-- source, so no lookup yields (DanceBounce's is in a per-frame step); until it is ready, grid gives nil (the cue map's
-- grid for those frames), and a failed setup warns once and leaves that venue on the cue map's grid for good.
-- Its clock (track's now) is ListenerClock.now, the music each listener hears; on the server while the clients play the
-- NPCs (ReplicatedStorage.DalbitNpcs.NpcAnimSwitch on), the raw server time, which the server's records are stamped on.
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceTempo. Mirror of studio/club/client/DanceTempo.luau in the project
-- folder.
local N = require("./ClubClientNames")
local ClubCues = require("./ClubCues")
local ClubBeat = require("./ClubBeat")
local ClubWarn = require("./ClubWarn")

local DanceTempo = {}

local MODULE = "DanceTempo"
local SECONDS_A_MINUTE = 60 -- a BPM's minute
local TIE = 1e-9 -- two values this close are equal (float rounding): a tie between steps, a whole number of beats

export type Beat = { period: number, beats: number, phase: number, airborne: boolean }
export type Deps = {
	beats: { [string]: Beat },
	cues: { parse: (string?) -> ({ ClubCues.Cue }, { string }) },
	transport: { at: (number, number?, number) -> number },
	music: { Track: string, TrackStart: string, PausedAt: string },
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
	-- the playing track's shared beat in a venue (nil: ECLIPSE; grid's); nil offline unless a test gives one: no shared
	-- beat
	grid: ((key: string?, venue: string?) -> Grid?)?,
}

-- a track's shared beat: its nominal bpm (ClubBeat's Track.bpm) and the beats since the grid's zero at song seconds
-- (ClubBeat.beats; nil when not finite)
export type Grid = { bpm: number, at: (seconds: number) -> number? }

-- the module's one piece of state: its values, set by use() offline or read from the place on first use (get)
local deps: Deps? = nil

function DanceTempo.use(d: Deps)
	deps = d
end

local function cyclesOf(joined: string): { [string]: number }
	local out = {}
	for _, pair in string.split(joined, N.ListSep) do
		local parts = string.split(pair, N.PairSep)
		out[parts[1]] = tonumber(parts[2]) :: number
	end
	return out
end

local function numbersOf(joined: string): { number }
	local out = {}
	for _, n in string.split(joined, N.ListSep) do
		table.insert(out, tonumber(n) :: number)
	end
	return out
end

-- a published list's entries ("" when unpublished: one empty entry, as string.split gives)
local function listOf(joined: string?): { string }
	return string.split(if joined ~= nil then joined else "", N.ListSep)
end

function DanceTempo.grids(
	source: ClubBeat.Source,
	isOn: () -> boolean,
	warnOnce: ClubWarn.Warner
): (key: string?) -> Grid?
	local made: { [ClubBeat.Track]: Grid } = {}
	local failed: { [string]: boolean } = {} -- the keys with no Track, warned once (a per-frame caller allocates nothing)
	return function(key: string?): Grid?
		if key == nil or not isOn() or failed[key] ~= nil then
			return nil
		end
		local track, why = source:track(key)
		if track == nil then
			failed[key] = true
			warnOnce("no shared beat for the track, so its dances keep the cue map's grid: " .. tostring(why), key)
			return nil
		end
		local known = made[track]
		if known == nil then
			local t: ClubBeat.Track = track
			known = table.freeze({
				bpm = t.bpm,
				at = function(seconds: number): number?
					return ClubBeat.beats(t, seconds)
				end,
			})
			made[track] = known
		end
		return known
	end
end

-- a venue's shared beat for the clients' dances, from its client source (ClubBeatPlace's; it may wait for the published
-- Configuration, so it runs in its own thread), on by configOf(venue)'s ShowBeatDancers; nil when the source can't be
-- built (warned)
local function placeGrid(
	venue: string,
	configOf: (venue: string) -> Instance?,
	warnOnce: ClubWarn.Warner
): ((key: string?) -> Grid?)?
	local ClubBeatPlace = require("./ClubBeatPlace")
	local ok, source = pcall(ClubBeatPlace.source, venue)
	if not ok then
		warnOnce("no shared beat source, so the dances keep the cue map's grid", venue .. ": " .. tostring(source))
		return nil
	end
	return DanceTempo.grids(source, function()
		local config = configOf(venue)
		return config ~= nil and config:GetAttribute(N.Config.ShowBeatDancers) == true
	end, warnOnce)
end

-- the track's clock (the header): listen, but the raw server time on the server while the clients play the NPCs
local function clockOf(listen: () -> number): () -> number
	if not game:GetService("RunService"):IsServer() then
		return listen
	end
	game:GetService("ReplicatedStorage"):WaitForChild(N.Inst.DalbitNpcs)
	local NpcAnimSwitch = require("../DalbitNpcs/NpcAnimSwitch")
	return function(): number
		return if NpcAnimSwitch.enabled() then workspace:GetServerTimeNow() else listen()
	end
end

-- the values from the place: the modules beside it and DalbitSound's, and ReplicatedStorage.ClubLife's attributes
local function fromPlace(): Deps
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
	-- DalbitSound's modules are required once the folder has arrived (a string require does not wait for replication)
	ReplicatedStorage:WaitForChild(N.Inst.DalbitSound)
	ReplicatedStorage:WaitForChild(N.Inst.DalbitMix)
	local ListenerClock = require("../DalbitMix/ListenerClock")
	local C = N.Config
	-- an attribute of ReplicatedStorage.ClubLife: any, as attributes are (numbers and strings by name)
	local function a(name: string): any
		return life:GetAttribute(name)
	end
	-- the generated beats table (studio/anim/build_anims.py), typed as this module reads it
	local beats: { [string]: Beat } = require("./DanceBeats")
	local DEFAULT = require("./VenueNames").Default
	local warnOnce = ClubWarn.new(MODULE, warn)
	local made: { [string]: (key: string?) -> Grid? } = {}
	local started: { [string]: boolean } = {} -- the venues whose grid setup has been spawned
	-- a venue's Configuration, nil while it hasn't arrived
	local function configOf(venue: string): Instance?
		return if venue == DEFAULT then life else require("./VenueHere").config(venue)
	end
	return {
		beats = beats,
		cues = ClubCues,
		transport = require("../DalbitSound/Transport"),
		music = require("../DalbitSound/SoundNames").Attr,
		fold = { a(C.TempoFoldMin), a(C.TempoFoldMax) },
		hard = listOf(a(C.HardTracks)),
		cycles = cyclesOf(if a(C.HardCycle) ~= nil then a(C.HardCycle) else ""),
		maxRate = a(C.MaxRate),
		bar = a(C.BarBeats),
		steps = numbersOf(if a(C.SliderSteps) ~= nil then a(C.SliderSteps) else ""),
		double = a(C.DoubleStep),
		gain = a(C.LockGain),
		clamp = a(C.LockClamp),
		tolerance = a(C.LockTolerance),
		bounce = {
			depth = a(C.BounceDepth),
			attack = a(C.BounceAttack),
			decay = a(C.BounceDecay),
			skip = listOf(a(C.BounceSkip)),
		},
		now = clockOf(ListenerClock.now),
		-- a venue's shared beat, its setup spawned on the first use (the clients' dances: DanceBounce, DancePlay)
		grid = function(key: string?, venue: string?): Grid?
			local id: string = if venue ~= nil then venue else DEFAULT
			local known = made[id]
			if known ~= nil then
				return known(key)
			end
			if started[id] == nil then
				started[id] = true
				task.spawn(function()
					local grid = placeGrid(id, configOf, warnOnce)
					if grid ~= nil then
						made[id] = grid
					end
				end)
			end
			return nil
		end,
	}
end

local function get(): Deps
	local d: Deps = if deps ~= nil then deps else fromPlace()
	deps = d
	return d
end

function DanceTempo.base(name: string): number?
	local b = get().beats[name]
	return if b ~= nil then SECONDS_A_MINUTE * b.beats / b.period else nil
end

function DanceTempo.speed(name: string, bpm: number?): number
	local base = DanceTempo.base(name)
	if bpm == nil or base == nil then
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

-- a move's hyped cycle: its HardCycle, else its own beats
local function cycleOf(d: Deps, name: string, b: Beat): number
	local cycle = d.cycles[name]
	return if cycle ~= nil then cycle else b.beats
end

-- the playback speed that runs a loop of b in `cycle` track beats at bpm
local function cycleRate(b: Beat, bpm: number, cycle: number): number
	return b.period / (cycle * SECONDS_A_MINUTE / bpm)
end

function DanceTempo.cycle(name: string, bpm: number?, hyped: boolean): number?
	local d = get()
	local b = d.beats[name]
	if b == nil or bpm == nil then
		return nil
	end
	if not hyped then
		return b.period * bpm / (SECONDS_A_MINUTE * DanceTempo.speed(name, bpm))
	end
	local cycle = cycleOf(d, name, b)
	while cycleRate(b, bpm, cycle) > d.maxRate do
		cycle *= 2
	end
	return cycle
end

function DanceTempo.rate(name: string, bpm: number?, hyped: boolean, scale: number?): number
	local b = get().beats[name]
	if b == nil or bpm == nil then
		return 1
	end
	if scale ~= nil then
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
	return cycleOf(d, name, b) < b.beats
end

function DanceTempo.scales(name: string, bpm: number?): { number }
	local d = get()
	local cycle = DanceTempo.cycle(name, bpm, false) -- the loop's track beats at step 1
	local b = d.beats[name]
	if cycle == nil or bpm == nil or b == nil then
		return { 1 }
	end
	local slowest = math.huge
	for _, s in d.steps do
		slowest = math.min(slowest, s)
	end
	local out = {}
	for _, s in d.steps do
		local offered = s ~= d.double or isDouble(d, name, b)
		if
			offered
			and DanceTempo.rate(name, bpm, false, s) <= d.maxRate
			and onBeat(cycle / s, cycle / slowest, d.bar)
		then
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
	if b == nil or bpm == nil then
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
	track: AnimationTrack, -- a stand-in table offline (the tests): only Looped, TimePosition, Speed, AdjustSpeed
	name: string,
	bpm: number?,
	seconds: number?,
	downbeat: number,
	hyped: boolean,
	scale: number?
)
	local rate = DanceTempo.rate(name, bpm, hyped, scale)
	local b = get().beats[name]
	if hyped and b ~= nil and seconds ~= nil and track.Looped ~= false then
		local target = DanceTempo.position(name, bpm, seconds, downbeat, true, scale)
		if target ~= nil then
			rate = DanceTempo.correct(track.TimePosition, target, rate, b.period)
		end
	end
	if track.Speed ~= rate then
		track:AdjustSpeed(rate)
	end
end

-- the bounce's dip at x, the share of a beat since the last one
local function dipOf(d: Deps, x: number): number
	local bounce = d.bounce
	local rise = 1 - bounce.attack -- where the ease in toward the next beat starts
	if x >= rise then
		local u = (x - rise) / bounce.attack
		return bounce.depth * u * u * (3 - 2 * u)
	end
	local floor = math.exp(-bounce.decay * rise)
	return bounce.depth * (math.exp(-bounce.decay * x) - floor) / (1 - floor)
end

-- whether name bounces: a dance, not airborne, not a BounceSkip move
local function bounces(d: Deps, name: string): boolean
	local b = d.beats[name]
	return b ~= nil and not b.airborne and table.find(d.bounce.skip, name) == nil
end

function DanceTempo.dip(name: string, bpm: number?, seconds: number, downbeat: number): number
	local d = get()
	if bpm == nil or not bounces(d, name) then
		return 0
	end
	return dipOf(d, ((seconds - downbeat) * bpm / SECONDS_A_MINUTE) % 1)
end

-- ---------------------------------------------------------------- the beat domain (the show's shared beat)
function DanceTempo.gridSeconds(bpm: number, beats: number): number
	return beats * SECONDS_A_MINUTE / bpm
end

function DanceTempo.positionAt(name: string, bpm: number?, beats: number, hyped: boolean, scale: number?): number?
	if bpm == nil then
		return nil
	end
	return DanceTempo.position(name, bpm, DanceTempo.gridSeconds(bpm, beats), 0, hyped, scale)
end

function DanceTempo.steerAt(
	track: AnimationTrack, -- a stand-in table offline (the tests), as steer's
	name: string,
	bpm: number?,
	beats: number?,
	hyped: boolean,
	scale: number?
)
	local seconds = if bpm ~= nil and beats ~= nil then DanceTempo.gridSeconds(bpm, beats) else nil
	DanceTempo.steer(track, name, bpm, seconds, 0, hyped, scale)
end

function DanceTempo.heard(seconds: number?, song: Grid, speed: number): (number, number?, Grid)
	local heard: Grid = {
		bpm = song.bpm * speed,
		at = function(real: number): number?
			return song.at(real * speed)
		end,
	}
	return heard.bpm, if seconds ~= nil then seconds / speed else nil, heard
end

function DanceTempo.steerHeard(
	track: AnimationTrack, -- a stand-in table offline (the tests), as steer's
	name: string,
	bpm: number?,
	seconds: number?,
	grid: Grid?,
	downbeat: number,
	hyped: boolean,
	lag: number?
)
	local lagged = if seconds ~= nil then seconds - (if lag ~= nil then lag else 0) else nil
	if grid ~= nil then
		DanceTempo.steerAt(track, name, bpm, if lagged ~= nil then grid.at(lagged) else nil, hyped)
	else
		DanceTempo.steer(track, name, bpm, lagged, downbeat, hyped)
	end
end

function DanceTempo.dipAt(name: string, beats: number): number
	local d = get()
	if not bounces(d, name) then
		return 0
	end
	return dipOf(d, beats % 1)
end

function DanceTempo.grid(key: string?, venue: string?): Grid?
	local g = get().grid
	return if g ~= nil then g(key, venue) else nil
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
	local d = get()
	local key = attribute(player, d.music.Track)
	if type(key) ~= "string" then
		return nil, nil
	end
	local start, pausedAt = attribute(player, d.music.TrackStart), attribute(player, d.music.PausedAt)
	local paused: number? = if type(pausedAt) == "number" then pausedAt else nil
	if type(start) ~= "number" and paused == nil then
		return key, nil
	end
	return key, d.transport.at(if type(start) == "number" then start else 0, paused, d.now())
end

function DanceTempo.downbeat(cueMap: string?): number
	local cues = get().cues.parse(cueMap)
	return if cues[1] ~= nil then cues[1].t else 0
end

function DanceTempo.hyped(eventOn: boolean, key: string?, hard: { string }?): boolean
	return eventOn or (key ~= nil and table.find(if hard ~= nil then hard else get().hard, key) ~= nil)
end

return DanceTempo
