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
--                                  -- period / (cycle * 60 / bpm); times scale (a player's beat-cycle multiple,
--                                  -- DanceTempo.scale; 1 when nil); 1 for no dance or no bpm
--   DanceTempo.scales(name, bpm)   -- the hyped beat-cycle multiples a player's slider picks from, ascending: half
--                                  -- time, the cycle and double time (STEPS), each kept when its cycle is whole beats
--                                  -- (whole bars from BarBeats up) and its rate within MaxRate; double time only for
--                                  -- a double-time move (HardCycle under its own beats): one that keeps its own beats
--                                  -- never goes frantic for a player either, so it offers half time and its cycle;
--                                  -- { 1 } for no dance
--   DanceTempo.scale(name, bpm, slider) -- the multiple of scales nearest the slider's value (by ratio, the larger on a
--                                  -- tie), so the slider's middle (1) is the HardCycle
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
--                                  -- alone with no start
--   DanceTempo.downbeat(cueMap)    -- the map's first cue time (ClubCues.parse; cues land on downbeats), 0 (the
--                                  -- track's start) for an empty map
--   DanceTempo.hyped(eventOn, key) -- whether the club is at its hype: the event on, or track key in the club's hard
--                                  -- set (the rate's rule, the lock's, the bounce's and the drop lift's)
--   DanceTempo.use(deps)           -- offline only (the tests): Deps below, from Kit.ClubLife and DanceBeats
-- In the place its values come from the modules beside it (DanceBeats, ClubCues), ReplicatedStorage.DalbitSound's
-- Transport and ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Client, published by ClubLife, read on first
-- use): TempoFoldMin, TempoFoldMax, HardTracks, HardCycle (name=beats, comma-joined), MaxRate, BarBeats, LockGain,
-- LockClamp, LockTolerance, BounceDepth, BounceAttack, BounceDecay and BounceSkip (comma-joined).
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceTempo. Mirror of studio/club/client/DanceTempo.luau in the project
-- folder.
local DanceTempo = {}

local SECONDS_A_MINUTE = 60 -- a BPM's minute
local STEPS = { 1 / 2, 1, 2 } -- a player's beat-cycle multiples: half time, the cycle, double time
local TIE = 1e-9 -- two multiples this close in distance from a slider value are a tie (float rounding)

export type Beat = { period: number, beats: number, phase: number, airborne: boolean }
export type Deps = {
	beats: { [string]: Beat },
	cues: { parse: (string?) -> ({ { t: number, kind: string } }, { string }) },
	transport: { at: (number, number?, number) -> number },
	fold: { number },
	hard: { string },
	cycles: { [string]: number },
	maxRate: number,
	bar: number,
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
	if not hyped then
		return DanceTempo.speed(name, bpm) * (scale or 1)
	end
	return cycleRate(b, bpm, DanceTempo.cycle(name, bpm, true) :: number) * (scale or 1)
end

function DanceTempo.scales(name: string, bpm: number?): { number }
	local d = get()
	local cycle = DanceTempo.cycle(name, bpm, true)
	if not cycle then
		return { 1 }
	end
	local b = d.beats[name]
	local double = (d.cycles[name] or b.beats) < b.beats -- a double-time move: the only kind offered faster than its cycle
	local out = {}
	for _, s in STEPS do
		local c = cycle / s
		local whole = c % 1 == 0 and (c < d.bar or c % d.bar == 0)
		if (s <= 1 or double) and whole and DanceTempo.rate(name, bpm, true, s) <= d.maxRate then
			table.insert(out, s)
		end
	end
	return out
end

function DanceTempo.scale(name: string, bpm: number?, slider: number): number
	local best, gap = 1, math.huge
	for _, s in DanceTempo.scales(name, bpm) do
		local g = math.abs(math.log(slider / s))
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

function DanceTempo.track(player: Instance): (string?, number?)
	local key = player:GetAttribute("Track")
	if type(key) ~= "string" then
		return nil, nil
	end
	local start, paused = player:GetAttribute("TrackStart"), player:GetAttribute("PausedAt")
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
