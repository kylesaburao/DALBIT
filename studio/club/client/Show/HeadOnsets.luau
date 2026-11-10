--!strict
-- The show core's head flash onsets (brief 41 item 15): every pulse start the heads actually flash over one compiled
-- track, for a venue's flash guard, which limits them per emitter. It reads the show ShowCore.new compiled
-- (its Compiled and transition Windows) through the frame's own functions (CueFrame, Transitions.sample):
--   - a spec cue (CuePlan.spec) lists onsets only when its envelope pulses (Envelopes.pulsing); a HAMMER cue without a
--     spec lists HAMMER's paired pulse. BASELINE, ORBIT without a spec and every non-pulsing envelope list none;
--   - the subdivision e is the frame's at each pulse's own beat (CueFrame.every under comfort), so a tempo change
--     mid-cue is followed; with e nil (reduced motion, or a cap or beat length that isn't finite and positive) nothing
--     is listed. e is the asked subdivision a times a power of two (Comfort.subdivision doubles), so a pulse starts at
--     b0 + n a with n a multiple of e / a, and m = n a / e is the frame's pulse count from the cue's start b0;
--   - who pulses at m: soft_pulse and impact every lit fixture; alternating the lit fixtures whose slot has
--     m = group - 1 (mod groupCount); paired_pulse the lit fixtures of side A (Groupings.side) on even m and of side
--     B on odd m (Patterns.PAIR_CYCLE); HAMMER its plan's group A on even m and group B on odd m; event_pulse every
--     lit fixture at each fired event of the level the frame picks for that event's e (Envelopes.fired);
--   - a pulse is listed only where the frame shows it: some fixture of a pulsing group has a larger pulse share a
--     probe after the start (PROBE_SHARE of the pulse width, or of the beats left in the cue) than a hair before it
--     (BEFORE_SHARE of the width). A fixture's pulse share at a beat is the frame's intensity under comfort less its
--     intensity with pulses held at floor (the same comfort with reduced motion, at comfort's own motion scale): the
--     light and ceiling of CueFrame.light and CueFrame.cap, or inside a transition window Transitions.sample's,
--     through Compositor.composeScalar under hardMax. So a family's ceiling (CompiledCue.cap, MACHINE's moves), a
--     dark word's ceiling, a freeze's held look and a fade that has taken the cue away drop the pulse;
--   - one onset covers every group shown pulsing at one instant: its tag joins those groups in a fixed order (A before
--     B; alternating by groupCount, then group), and a single-group kind's tag is ID.All. Its emitters are those
--     groups' heads, each by its manifest Fixture.id in manifest order, so the guard limits each head on its own and
--     an alternation (alternating, paired, HAMMER's A and B) never takes another group's turn (brief 55 items 6 and 7);
--   - only beats the clock can reach are listed: [firstBeat, last knot's beat) of the beat map, inside the cue's
--     [startBeat, endBeat). time is BeatMap.timeAt of the pulse's beat, in song seconds.
-- Ids: cue id, tag and index joined by ID.Separator. The index is n on the grid kinds and level ID.Level position
-- (the event's place in its level's fired list) on event_pulse, so the same compiled show and comfort always give the
-- same ids. The list is sorted by time, then id.
--
-- API:
--   HeadOnsets.fromCompiled(c: Compiled, windows: Windows, comfort: ComfortPolicy) -> Outcome<{ Onset }>
--       c is the show ShowCore.new compiled (ShowCompile.compile) and windows its Transitions.compile; the list frozen.
--       It is always ok: everything that can fail failed at compile. ShowCore's show.onsets calls it.
--   HeadOnsets.Priority: { [Envelope]: number }   each pulsing envelope's onset priority (HAMMER takes PairedPulse's)
--   HeadOnsets.Id                                   the id's parts (ID below), so a reader can split an id
-- Compile time only: it allocates freely and reads the compiled show without changing it. Pure: no Roblox API, no Kit,
-- no venue names, no module-level mutable state; requires ShowTypes, ShowNames, BeatMap, Comfort, Compositor, Energy,
-- Envelopes, Groupings, Patterns, ShowCompile (its types), CueFrame and Transitions.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.HeadOnsets. Mirror of studio/club/client/Show/HeadOnsets.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local BeatMap = require("./BeatMap")
local Comfort = require("./Comfort")
local Compositor = require("./Compositor")
local Energy = require("./Energy")
local Envelopes = require("./Envelopes")
local Groupings = require("./Groupings")
local Patterns = require("./Patterns")
local ShowCompile = require("./ShowCompile")
local CueFrame = require("./CueFrame")
local Transitions = require("./Transitions")

type ScoreCue = ShowTypes.ScoreCue
type ComfortPolicy = ShowTypes.ComfortPolicy
type Envelope = ShowTypes.Envelope
type Onset = ShowTypes.Onset
type Layer = ShowTypes.Layer
type Outcome<T> = ShowTypes.Outcome<T>
type BeatMap = BeatMap.BeatMap
type Compiled = ShowCompile.Compiled
type CuePlan = ShowCompile.CuePlan
type Windows = Transitions.Windows

-- a set of fixtures (manifest indices) pulsing together on the grid: at pulse count m when m % cycle == residue
type Channel = { tag: string, residue: number, cycle: number, members: { number } }

-- what a pulse's check reads: the compiled show and its windows, the comfort and its pulse-held twin, the motion
-- scale, and a one-layer list for a ceiling
type Probe = {
	c: Compiled,
	windows: Windows,
	comfort: ComfortPolicy,
	held: ComfortPolicy,
	motion: number,
	layers: { Layer },
}

-- one cue's pulse: its grid step in beats, its width in beats, and its priority
type Pulse = { base: number, width: number, rank: number }

local ENVELOPE = ShowNames.Envelope
local SCENE = ShowNames.SceneId
local SIDE = Patterns.PairGroup
local LAYER_ID = ShowNames.LayerId
local LAYER_OP = ShowNames.LayerOp

-- the id's parts: the joiner of the id's fields, of the tags covering one instant, the single-group kinds' tag, an
-- alternating tag's group and groupCount fields, and an event index's level and position fields
local ID = table.freeze({
	Separator = ":",
	Joiner = "+",
	All = "all",
	Group = "g",
	Of = "/",
	Level = ".",
})

-- the guard's ranking: impact's hits highest, then the paired and alternating pairs, the event pulses, and the soft
-- pulse lowest
local PRIORITY: { [Envelope]: number } = {
	[ENVELOPE.Impact] = 4,
	[ENVELOPE.PairedPulse] = 3,
	[ENVELOPE.Alternating] = 3,
	[ENVELOPE.EventPulse] = 2,
	[ENVELOPE.SoftPulse] = 1,
}

-- intensities are fractions of the calibrated maximum; the comfort ceiling is the whole range
local INTENSITY_MAX = 1
local DARK = 0
-- the probe after a pulse's start: half its width (a soft pulse's peak), or half the beats left in its cue
local PROBE_SHARE = 0.5
-- the hair before a pulse's start, as a share of its width
local BEFORE_SHARE = 1e-3
-- the least rise in pulse share that shows a pulse (float error in two intensities)
local SHOW_TOLERANCE = 1e-9
-- the cap layer's order among layers: the only layer applied, so any number orders it
local CAP_PRIORITY = 0
local NO_LAYERS: { Layer } = table.freeze({})

local HeadOnsets = {}
HeadOnsets.Priority = table.freeze(PRIORITY)
HeadOnsets.Id = ID

local function finiteNonNegative(x: number): boolean
	return x >= 0 and x < math.huge
end

-- the frame's intensity of light under the ceiling cap (nil: none); a light or ceiling the frame refuses is dark
local function intensity(probe: Probe, light: number, cap: number?): number
	if not finiteNonNegative(light) or (cap ~= nil and not finiteNonNegative(cap)) then
		return DARK
	end
	local hardMax = probe.c.config.hardMax
	if cap == nil then
		return Compositor.composeScalar(light, NO_LAYERS, hardMax, INTENSITY_MAX)
	end
	probe.layers[1].value = cap
	return Compositor.composeScalar(light, probe.layers, hardMax, INTENSITY_MAX)
end

-- fixture i's frame intensity at beat under comfort: the cue's window's sample, else CueFrame's light and ceiling
local function frameAt(probe: Probe, i: number, beat: number, comfort: ComfortPolicy): number
	local c = probe.c
	local time = BeatMap.timeAt(c.map, beat)
	if time == nil then
		return DARK
	end
	local k = BeatMap.bisectRight(c.starts, beat)
	local cue = if k > 0 and beat < c.cues[k].cue.endBeat then c.cues[k] else nil
	local window = if cue ~= nil then Transitions.at(probe.windows, k, beat) else nil
	local plan = c.fixtures[i]
	if window ~= nil then
		local energy = Energy.smoothed(c.energy, time, c.config.baselineScan.energySmooth)
		local _, _, _, _, light, _, cap =
			Transitions.sample(c, window, i, plan, time, beat, energy, comfort, probe.motion)
		return intensity(probe, light, cap)
	end
	local light = CueFrame.light(c, i, plan, cue, time, beat, CueFrame.every(c, cue, beat, comfort))
	return intensity(probe, light, CueFrame.cap(i, cue, time, beat, probe.motion))
end

-- fixture i's pulse share at beat: its intensity less its intensity with pulses held at floor
local function pulseShare(probe: Probe, i: number, beat: number): number
	return frameAt(probe, i, beat, probe.comfort) - frameAt(probe, i, beat, probe.held)
end

-- whether the frame shows a pulse starting at beat on any of members
local function shows(probe: Probe, members: { number }, beat: number, width: number, cueEnd: number): boolean
	local after = beat + math.min(width, cueEnd - beat) * PROBE_SHARE
	local before = beat - width * BEFORE_SHARE
	for _, i in members do
		if pulseShare(probe, i, after) - pulseShare(probe, i, before) > SHOW_TOLERANCE then
			return true
		end
	end
	return false
end

-- fixture i joins the channel tag, made on its first member
local function join(
	out: { Channel },
	byTag: { [string]: Channel },
	tag: string,
	residue: number,
	cycle: number,
	i: number
)
	local channel = byTag[tag]
	if channel == nil then
		channel = { tag = tag, residue = residue, cycle = cycle, members = {} }
		byTag[tag] = channel
		table.insert(out, channel)
	end
	table.insert(channel.members, i)
end

local function bySchedule(a: Channel, b: Channel): boolean
	if a.cycle ~= b.cycle then
		return a.cycle < b.cycle
	end
	return a.residue < b.residue
end

-- the cue's pulsing groups in the tag order: a pulsing spec's lit fixtures by its envelope, HAMMER's by plan group
local function channelsOf(c: Compiled, plan: CuePlan): { Channel }
	local out: { Channel }, byTag: { [string]: Channel } = {}, {}
	local spec = plan.spec
	local kind: Envelope? = if spec ~= nil then spec.envelope.spec.envelope else nil
	local hammer = spec == nil and plan.cue.sceneId == SCENE.Hammer
	for i, fixture in c.fixtures do
		if spec ~= nil and kind ~= nil and Envelopes.pulsing(kind) and spec.lit[i] then
			local slot = spec.slots[i]
			if kind == ENVELOPE.Alternating then
				join(out, byTag, ID.Group .. slot.group .. ID.Of .. slot.groupCount, slot.group - 1, slot.groupCount, i)
			elseif kind == ENVELOPE.PairedPulse then
				local side = Groupings.side(slot)
				join(out, byTag, side, if side == SIDE.A then 0 else 1, Patterns.PAIR_CYCLE, i)
			else
				join(out, byTag, ID.All, 0, 1, i)
			end
		elseif hammer then
			local side = fixture.group
			join(out, byTag, side, if side == SIDE.A then 0 else 1, Patterns.PAIR_CYCLE, i)
		end
	end
	table.sort(out, bySchedule)
	return out
end

-- the fixture ids of the channels' members, in manifest order, frozen: the heads that flash on one onset
local function emittersOf(c: Compiled, channels: { Channel }): { string }
	local members: { number } = {}
	for _, channel in channels do
		for _, i in channel.members do
			table.insert(members, i)
		end
	end
	table.sort(members)
	local ids: { string } = table.create(#members)
	for k, i in members do
		ids[k] = c.fixtures[i].fixture.id
	end
	return table.freeze(ids)
end

local function onset(
	out: { Onset },
	probe: Probe,
	cue: ScoreCue,
	shown: { Channel },
	index: string,
	beat: number,
	rank: number
)
	local time = BeatMap.timeAt(probe.c.map, beat)
	if time ~= nil then
		local tags: { string } = table.create(#shown)
		for k, channel in shown do
			tags[k] = channel.tag
		end
		local id = cue.id .. ID.Separator .. table.concat(tags, ID.Joiner) .. ID.Separator .. index
		local emitters = emittersOf(probe.c, shown)
		table.insert(out, table.freeze({ id = id, time = time, priority = rank, emitters = emitters }))
	end
end

-- the beats the clock reaches inside the cue: [lo, hi)
local function reach(map: BeatMap, cue: ScoreCue): (number, number)
	return math.max(cue.startBeat, map.firstBeat), math.min(cue.endBeat, map.firstBeat + #map.times - 1)
end

-- the channels pulsing at count m that the frame shows at beat, in the tag order
local function shownChannels(
	probe: Probe,
	channels: { Channel },
	m: number,
	beat: number,
	pulse: Pulse,
	cueEnd: number
): { Channel }
	local shown: { Channel } = {}
	for _, channel in channels do
		if m % channel.cycle == channel.residue and shows(probe, channel.members, beat, pulse.width, cueEnd) then
			table.insert(shown, channel)
		end
	end
	return shown
end

-- the pulse starts on the grid b0 + n base, each where the frame's subdivision there starts a pulse it shows
local function gridOnsets(out: { Onset }, probe: Probe, plan: CuePlan, pulse: Pulse, channels: { Channel })
	local map, cue, base = probe.c.map, plan.cue, pulse.base
	local b0 = cue.startBeat
	local lo, hi = reach(map, cue)
	local n = math.max(0, math.floor((lo - b0) / base))
	while b0 + n * base < hi do
		local beat = b0 + n * base
		local e = if beat >= lo then CueFrame.every(probe.c, plan, beat, probe.comfort) else nil
		local step = if e ~= nil then math.floor(e / base + 0.5) else 0
		if step > 0 and n % step == 0 then
			local shown = shownChannels(probe, channels, n // step, beat, pulse, cue.endBeat)
			if #shown > 0 then
				onset(out, probe, cue, shown, tostring(n), beat, pulse.rank)
			end
		end
		n += 1
	end
end

-- event_pulse's onsets: each fired event of the level its own beat's subdivision picks, where the frame shows it
local function eventOnsets(out: { Onset }, probe: Probe, plan: CuePlan, pulse: Pulse, channels: { Channel })
	local spec = plan.spec
	local lit = channels[1]
	if spec == nil or lit == nil then
		return
	end
	local map, cue = probe.c.map, plan.cue
	local lo, hi = reach(map, cue)
	for level, beats in spec.envelope.fired do
		for j, beat in beats do
			local e = if beat >= lo and beat < hi then CueFrame.every(probe.c, plan, beat, probe.comfort) else nil
			local picked = e ~= nil and Envelopes.fired(spec.envelope, e) == beats
			if picked and shows(probe, lit.members, beat, pulse.width, cue.endBeat) then
				onset(out, probe, cue, { lit }, level .. ID.Level .. j, beat, pulse.rank)
			end
		end
	end
end

-- one cue's onsets
local function cueOnsets(out: { Onset }, probe: Probe, plan: CuePlan)
	local channels = channelsOf(probe.c, plan)
	if #channels == 0 then
		return
	end
	local spec = plan.spec
	if spec == nil then
		local hammer = probe.c.config.hammer
		local pulse: Pulse = { base = hammer.every, width = hammer.width, rank = PRIORITY[ENVELOPE.PairedPulse] }
		gridOnsets(out, probe, plan, pulse, channels)
		return
	end
	local s = spec.envelope.spec
	local pulse: Pulse = { base = s.pulseEvery, width = s.pulseWidth, rank = PRIORITY[s.envelope] }
	if s.envelope == ENVELOPE.EventPulse then
		eventOnsets(out, probe, plan, pulse, channels)
	else
		gridOnsets(out, probe, plan, pulse, channels)
	end
end

local function byTimeThenId(a: Onset, b: Onset): boolean
	if a.time ~= b.time then
		return a.time < b.time
	end
	return a.id < b.id
end

function HeadOnsets.fromCompiled(c: Compiled, windows: Windows, comfort: ComfortPolicy): Outcome<{ Onset }>
	local probe: Probe = {
		c = c,
		windows = windows,
		comfort = comfort,
		held = { flashMaxRate = comfort.flashMaxRate, reduceMotion = true },
		motion = Comfort.motionScale(comfort, c.config.calmShare),
		layers = { { id = LAYER_ID.SceneCap, priority = CAP_PRIORITY, op = LAYER_OP.Cap, value = INTENSITY_MAX } },
	}
	local out: { Onset } = {}
	for _, plan in c.cues do
		cueOnsets(out, probe, plan)
	end
	table.sort(out, byTimeThenId)
	return { ok = true, value = table.freeze(out) }
end

return table.freeze(HeadOnsets)
