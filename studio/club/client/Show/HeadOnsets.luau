--!strict
-- The show core's head flash onsets (brief 41 item 15): every intended pulse start of the heads over one compiled
-- track, for a venue's aggregate flash guard, which ranks them by priority. It follows ShowCore.evaluate's light path
-- exactly, at compile time, from the config ShowCore.new took and the score it returned:
--   - a cue plays a spec scene when config.specs gives its scene (not BASELINE) a spec whose pattern has a registered
--     family (Scenes.family), as ShowCompile does; such a cue lists onsets only when its envelope pulses
--     (Envelopes.pulsing). A cue of HAMMER without a spec lists HAMMER's paired pulse. BASELINE, ORBIT without a spec
--     and every non-pulsing envelope list none;
--   - the subdivision e is the frame's, taken at each pulse's own beat: Envelopes.every (spec) or Hammer.every
--     (HAMMER) at that beat's beat-map segment length under comfort. With e nil (reduced motion, or a cap or beat
--     length that isn't finite and positive) nothing pulses and nothing is listed. e is the asked subdivision times a
--     power of two (Comfort.subdivision doubles), so a pulse starts at b0 + n x asked with n a multiple of that power
--     and m = n / power the frame's pulse count from the cue's start b0;
--   - who pulses at m: soft_pulse and impact every lit fixture; alternating the lit fixtures whose slot has
--     m = group - 1 (mod groupCount); paired_pulse the lit fixtures of side A (Groupings.side) on even m and of side
--     B on odd m; HAMMER its group A (pairs' left fixtures, solos and every fixture outside Hammer.groups) on even m
--     and group B on odd m, every fixture lit; event_pulse every lit fixture at each fired event
--     (Envelopes.compile over config.eventBeats) of the level the frame picks for that event's e. The lit subset is
--     Groupings.lit at the spec's active share keyed by the cue's variationKey, over Groupings.form's grouping; a
--     group with no lit fixture lists nothing;
--   - one onset covers every group pulsing at one instant: its tag joins the pulsing groups in a fixed order (A
--     before B; alternating by groupCount, then group), and a single-tag kind's tag is ALL;
--   - only beats the clock can reach are listed: [firstBeat, last knot's beat) of the beat map, inside the cue's
--     [startBeat, endBeat). time is BeatMap.timeAt of the pulse's beat, in song seconds.
-- Ids: cue id, tag and index joined by ID.Separator. The index is n on the grid kinds and level ID.Level position
-- (the fired event's place in its level's list) on event_pulse, so the same config and comfort always give the same
-- ids. The list is sorted by time, then id.
--
-- API:
--   HeadOnsets.list(config: ShowConfig, score: ShowScore, comfort: ComfortPolicy) -> Outcome<{ Onset }>
--       config is the one ShowCore.new compiled, score its show.score; the list frozen. It rebuilds the beat map from
--       config.analysis and, for a HAMMER cue without a spec, Hammer.groups: either failure passes its reason through
--       (neither fails for a config ShowCore.new accepted).
--   HeadOnsets.Priority: { [Envelope]: number }   each pulsing envelope's onset priority (HAMMER takes PairedPulse's)
--   HeadOnsets.Id                                   the id's parts (ID below), so a reader can split an id
-- Compile time only: it allocates freely. Pure: no Roblox API, no Kit, no venue names, no module-level mutable state;
-- requires ShowTypes, ShowNames, SceneTypes, BeatMap, Envelopes, Hammer, Groupings, Patterns and Scenes. ModuleScript
-- at ReplicatedStorage.DalbitClub.Show.HeadOnsets. Mirror of studio/club/client/Show/HeadOnsets.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local BeatMap = require("./BeatMap")
local Envelopes = require("./Envelopes")
local Hammer = require("./Hammer")
local Groupings = require("./Groupings")
local Patterns = require("./Patterns")
local Scenes = require("./Scenes")

type ShowConfig = ShowTypes.ShowConfig
type ShowScore = ShowTypes.ShowScore
type ScoreCue = ShowTypes.ScoreCue
type SceneSpec = ShowTypes.SceneSpec
type SceneId = ShowTypes.SceneId
type ComfortPolicy = ShowTypes.ComfortPolicy
type Envelope = ShowTypes.Envelope
type Onset = ShowTypes.Onset
type Zone = ShowTypes.Zone
type Outcome<T> = ShowTypes.Outcome<T>
type Grouped = SceneTypes.Grouped
type BeatMap = BeatMap.BeatMap

-- a set of fixtures pulsing together on the grid: at pulse count m when m % cycle == residue
type Channel = { tag: string, residue: number, cycle: number }

-- the frame's subdivision at a beat's segment length, nil holding at floor
type EveryAt = (beatSeconds: number) -> number?

local ENVELOPE = ShowNames.Envelope
local SCENE = ShowNames.SceneId
local SIDE = Patterns.PairGroup

-- the id's parts: the joiner of the id's fields, of the tags covering one instant, the single-tag kinds' tag, an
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

-- a pair's two sides alternate: A on even pulse counts, B on odd
local PAIR_CYCLE = 2
-- the subdivision steps by doubling, as Comfort's
local SUBDIVISION_STEP = 2

local HeadOnsets = {}
HeadOnsets.Priority = table.freeze(PRIORITY)
HeadOnsets.Id = ID

-- the seconds of the beat map segment holding beat, as the frame reads it
local function beatSeconds(map: BeatMap, beat: number): number
	local times = map.times
	local k = math.clamp(math.floor(beat - map.firstBeat), 0, #times - 2)
	return times[k + 2] - times[k + 1]
end

local function zonesOf(config: ShowConfig): { [string]: Zone }
	local zones: { [string]: Zone } = {}
	for _, zone in config.manifest.zones do
		zones[zone.id] = zone
	end
	return zones
end

-- the cue's spec when it plays as a spec scene, as ShowCompile prepares it
local function specOf(config: ShowConfig, scene: SceneId): SceneSpec?
	local specs = config.specs
	if specs == nil or scene == SCENE.Baseline then
		return nil
	end
	local spec = specs[scene]
	if spec == nil or Scenes.family(spec.pattern) == nil then
		return nil
	end
	return spec
end

local function channel(tag: string, residue: number, cycle: number): Channel
	return { tag = tag, residue = residue, cycle = cycle }
end

-- the lit fixtures' channels under a pulsing spec envelope, in the tag order
local function specChannels(config: ShowConfig, spec: SceneSpec, grouped: Grouped, cue: ScoreCue): { Channel }
	local fixtures = config.manifest.fixtures
	local lit = Groupings.lit(fixtures, grouped, spec.activeShare, cue.variationKey)
	local kind = spec.envelope
	local out: { Channel } = {}
	local seen: { [string]: boolean } = {}
	for i in fixtures do
		if lit[i] then
			local slot = grouped.slots[i]
			local made: Channel
			if kind == ENVELOPE.Alternating then
				local tag = ID.Group .. slot.group .. ID.Of .. slot.groupCount
				made = channel(tag, slot.group - 1, slot.groupCount)
			elseif kind == ENVELOPE.PairedPulse then
				local side = Groupings.side(slot)
				made = channel(side, if side == SIDE.A then 0 else 1, PAIR_CYCLE)
			else
				made = channel(ID.All, 0, 1)
			end
			if not seen[made.tag] then
				seen[made.tag] = true
				table.insert(out, made)
			end
		end
	end
	table.sort(out, function(a: Channel, b: Channel): boolean
		if a.cycle ~= b.cycle then
			return a.cycle < b.cycle
		end
		return a.residue < b.residue
	end)
	return out
end

-- HAMMER's channels: A always (every fixture outside a pair is A), B when a pair formed
local function hammerChannels(config: ShowConfig, groups: Hammer.HammerGroups): { Channel }
	local out: { Channel } = {}
	if #config.manifest.fixtures > 0 then
		table.insert(out, channel(SIDE.A, 0, PAIR_CYCLE))
	end
	for _, side in groups.group do
		if side == SIDE.B then
			table.insert(out, channel(SIDE.B, 1, PAIR_CYCLE))
			break
		end
	end
	return out
end

local function onset(
	out: { Onset },
	map: BeatMap,
	cue: ScoreCue,
	tag: string,
	index: string,
	beat: number,
	rank: number
)
	local time = BeatMap.timeAt(map, beat)
	if time ~= nil then
		local id = cue.id .. ID.Separator .. tag .. ID.Separator .. index
		table.insert(out, table.freeze({ id = id, time = time, priority = rank }))
	end
end

-- the beats the clock reaches inside the cue: [lo, hi)
local function reach(map: BeatMap, cue: ScoreCue): (number, number)
	return math.max(cue.startBeat, map.firstBeat), math.min(cue.endBeat, map.firstBeat + #map.times - 1)
end

-- the pulse starts on the grid b0 + n base, each where the frame's subdivision there starts a pulse
local function gridOnsets(
	out: { Onset },
	map: BeatMap,
	cue: ScoreCue,
	base: number,
	everyAt: EveryAt,
	channels: { Channel },
	rank: number
)
	if #channels == 0 then
		return
	end
	local b0 = cue.startBeat
	local lo, hi = reach(map, cue)
	local n = math.max(0, math.floor((lo - b0) / base))
	while b0 + n * base < hi do
		local beat = b0 + n * base
		local e = if beat >= lo then everyAt(beatSeconds(map, beat)) else nil
		local step = if e ~= nil then math.floor(e / base + 0.5) else 0
		if step > 0 and n % step == 0 then
			local m = n // step
			local tags: { string } = {}
			for _, c in channels do
				if m % c.cycle == c.residue then
					table.insert(tags, c.tag)
				end
			end
			if #tags > 0 then
				onset(out, map, cue, table.concat(tags, ID.Joiner), tostring(n), beat, rank)
			end
		end
		n += 1
	end
end

-- the fired-event level the frame picks at subdivision e (Envelopes' event_pulse)
local function levelAt(fired: { { number } }, pulseEvery: number, e: number): number
	local level, spacing = 1, pulseEvery
	while level < #fired and spacing < e do
		level += 1
		spacing *= SUBDIVISION_STEP
	end
	return level
end

-- event_pulse's onsets: each fired event of the level its own beat's subdivision picks
local function eventOnsets(
	out: { Onset },
	map: BeatMap,
	config: ShowConfig,
	spec: SceneSpec,
	cue: ScoreCue,
	everyAt: EveryAt
)
	local fired = Envelopes.compile(spec, cue, config.eventBeats).fired
	local lo, hi = reach(map, cue)
	for level, beats in fired do
		for j, beat in beats do
			local e = if beat >= lo and beat < hi then everyAt(beatSeconds(map, beat)) else nil
			if e ~= nil and levelAt(fired, spec.pulseEvery, e) == level then
				onset(out, map, cue, ID.All, level .. ID.Level .. j, beat, PRIORITY[ENVELOPE.EventPulse])
			end
		end
	end
end

local function byTimeThenId(a: Onset, b: Onset): boolean
	if a.time ~= b.time then
		return a.time < b.time
	end
	return a.id < b.id
end

-- one spec cue's onsets; grouped is its scene's grouping, formed once
local function specOnsets(
	out: { Onset },
	map: BeatMap,
	config: ShowConfig,
	spec: SceneSpec,
	grouped: Grouped,
	cue: ScoreCue,
	comfort: ComfortPolicy
)
	local everyAt: EveryAt = function(seconds: number): number?
		return Envelopes.every(spec, seconds, comfort)
	end
	if spec.envelope == ENVELOPE.EventPulse then
		eventOnsets(out, map, config, spec, cue, everyAt)
		return
	end
	local channels = specChannels(config, spec, grouped, cue)
	gridOnsets(out, map, cue, spec.pulseEvery, everyAt, channels, PRIORITY[spec.envelope])
end

-- whether a cue plays HAMMER from its own parameters (no spec)
local function playsPlainHammer(config: ShowConfig, score: ShowScore): boolean
	for _, cue in score.cues do
		if cue.sceneId == SCENE.Hammer and specOf(config, cue.sceneId) == nil then
			return true
		end
	end
	return false
end

function HeadOnsets.list(config: ShowConfig, score: ShowScore, comfort: ComfortPolicy): Outcome<{ Onset }>
	local made = BeatMap.fromAnalysis(config.analysis)
	if not made.ok then
		return { ok = false, reason = made.reason }
	end
	local map = made.value
	local zones = zonesOf(config)
	local fixtures = config.manifest.fixtures
	local hammer: { Channel } = {}
	if playsPlainHammer(config, score) then
		local groups = Hammer.groups(fixtures, config.hammer)
		if not groups.ok then
			return { ok = false, reason = groups.reason }
		end
		hammer = hammerChannels(config, groups.value)
	end
	local hammerEvery: EveryAt = function(seconds: number): number?
		return Hammer.every(config.hammer, seconds, comfort)
	end
	local groupedOf: { [string]: Grouped } = {}
	local out: { Onset } = {}
	for _, cue in score.cues do
		local spec = specOf(config, cue.sceneId)
		if spec ~= nil and Envelopes.pulsing(spec.envelope) then
			local grouped = groupedOf[cue.sceneId]
			if grouped == nil then
				grouped = Groupings.form(fixtures, spec.grouping, zones[spec.zoneId], spec.groups, spec.mirror)
				groupedOf[cue.sceneId] = grouped
			end
			specOnsets(out, map, config, spec, grouped, cue, comfort)
		elseif spec == nil and cue.sceneId == SCENE.Hammer then
			gridOnsets(out, map, cue, config.hammer.every, hammerEvery, hammer, PRIORITY[ENVELOPE.PairedPulse])
		end
	end
	table.sort(out, byTimeThenId)
	return { ok = true, value = table.freeze(out) }
end

return table.freeze(HeadOnsets)
