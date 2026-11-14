--!strict
-- MixWaveLane: one deck's lane of the hall DJ panel's centre wave strip (brief 61 item 217; WaveStrip.dc.html): the lane's ring
-- (the deck's air state), the scrolling 3-band waveform with its beat, bar and phrase lines, the loop, cue and hot cue marks
-- (MixWaveMarks), the paused fade (over Line.FadeSeconds, at once under reduce motion) and the playhead with its bridge over the seam. Roblox glue over MixStripAxis, MixStripState and MixWaveRules; it reads
-- no state itself, MixWave hands it the deck's. Everything inside the lane is made once in a clip Frame inset by the ring, in
-- layers bottom to top: the wave (a CanvasGroup the lane's size: the bars and the beat, bar and phrase lines, faded as one when
-- the deck is paused, each line on a dark halo), the marks, the playhead, then MixWaveLabels' words (Layer). Deck B's lane also
-- holds the playhead's bridge: the line across the seam and both rings, so the two lanes' playheads read as one.
--   MixWaveLane.new(frame, make, outerBottom) -> Lane   frame: the lane piece (MixPanelView's DeckN.Lane); make: { created,
--                                    led, colors, warn }; outerBottom: deck B, whose beat lines rise from the seam and whose
--                                    marks take the lane's bottom
--   MixWaveLane.style(lane, profile, scale)   the lines' and marks' lengths and the bridge's height for a profile and the
--                                    panel's scale (a change redraws the lines)
--   MixWaveLane.load(lane, track, duration)   a track's waveform and lines, or none (nil): the lane is then empty; the bar pool
--                                    grows (never shrinks) to the widest window at the track's own hop
--   MixWaveLane.show(lane, state)             the ring, the paused fade and whether the strip and the playhead (with deck B's bridge) show, for a MixStripState.Lane
--   MixWaveLane.scroll(lane, pos, speed)      the strip to the deck's position at the axis speed (MixStripAxis); bars and lines
--                                    are drawn as they enter the window, none is written while the window holds
--   MixWaveLane.marks(lane, deck, duration)   the loop, cue and hot cue marks
--   lane.clip                                 the Frame MixWaveLabels draws its words into, at ZIndex Layer.Labels
-- Cost: every Frame is made once; no Visible is written unless it changes (MixWaveRules.markChanges).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixWaveLane. Mirror of studio/player/client/MixWaveLane.luau.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixBeat = require("../DalbitMix/MixBeat")
local MixConfig = require("../DalbitMix/MixConfig")
local MixStripAxis = require("../DalbitMix/MixStripAxis")
local MixStripConfig = require("../DalbitMix/MixStripConfig")
local MixStripState = require("../DalbitMix/MixStripState")
local Kit = require("../DalbitShared/Kit")
local MixWaveMarks = require("./MixWaveMarks")
local MixWaveRules = require("../DalbitMix/MixWaveRules")

local Name, Look, Line = HudLook.Name, MixWaveRules.Look, MixStripConfig.Line
local Wave = MixConfig.Wave
local OPAQUE, HALF, FULL = 0, 0.5, 1
-- the draw order in a lane, bottom to top
local Layer = table.freeze({ Low = 1, Mid = 2, High = 3, Marks = 5, Head = 6, Labels = 7 })

export type Make = {
	created: { Instance },
	led: Color3,
	colors: MixWaveRules.Colors,
	warn: (key: string, reason: string) -> (),
}
type Segments = { low: { Frame }, mid: { Frame }, high: { Frame } }
export type Lane = {
	frame: Frame,
	clip: Frame,
	wave: CanvasGroup, -- the lane's size: fades the bars and lines as one
	fade: Tween?, -- the fade in flight
	bars: Frame, -- the waveform and the beat, bar and phrase lines, as wide as the track is long on the axis
	scrolling: Frame, -- the marks, the same width
	head: Frame, -- the playhead's line, hidden while the lane is empty
	bridge: Frame?, -- deck B's: the playhead's line across the seam and both rings, hidden with the playhead
	ring: UIStroke,
	outerBottom: boolean,
	make: Make,
	marksOf: MixWaveMarks.Marks,
	segments: Segments,
	ticks: { Frame },
	phrases: { Frame },
	track: MixBeat.Track?,
	duration: number,
	profile: MixWaveRules.Profile,
	phraseStarts: { number },
	scale: number,
	sizes: MixStripConfig.Profile, -- the strip's profile (MixStripConfig.Profile) the lengths follow
	shown: string?, -- what show last drew, so a held state writes nothing
	size: number?,
	lo: number?,
	hi: number?,
	tickFirst: number,
	tickLast: number,
	phraseFirst: number,
	phraseLast: number,
	pool: number,
}

local MixWaveLane = { Layer = Layer }

local function newFrame(parent: Instance, colour: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = colour
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function rgbColor(rgb: MixConfig.Rgb): Color3
	return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local function emptyProfile(): MixWaveRules.Profile
	return { hop = 0, count = 0, peak = 0, rms = {}, low = {}, mid = {}, high = {} }
end

-- Grows a pool of bar segments to `count` frames (never shrinks); the new ones are hidden.
local function growPool(pool: { Frame }, parent: Frame, colour: Color3, layer: number, count: number): { Frame }
	for i = #pool + 1, count do
		local segment = newFrame(parent, colour, OPAQUE)
		segment.AnchorPoint = Vector2.new(0, HALF)
		segment.ZIndex = layer
		segment.Visible = false
		pool[i] = segment
	end
	return pool
end

-- A line on its dark halo: the halo Frame (`width` plus Line.Halo each side, the caller sets its height) holding the lit line's
-- Frame, full height and `width` wide, so the halo shows at the sides only.
local function haloed(parent: Instance, colour: Color3, width: number): Frame
	local halo = newFrame(parent, HudLook.color(Name.InvertInk), OPAQUE)
	halo.AnchorPoint = Vector2.new(HALF, 0)
	halo.Size = UDim2.new(0, width + 2 * Line.Halo, FULL, 0)
	local core = newFrame(halo, colour, OPAQUE)
	core.AnchorPoint = Vector2.new(HALF, 0)
	core.Position = UDim2.fromScale(HALF, 0)
	core.Size = UDim2.new(0, width, FULL, 0)
	return halo
end

-- A pool of thin haloed lines, hidden until used: anchored at the seam edge (deck A's lower edge, deck B's upper) for the beat
-- and bar lines, from the top for the phrase lines.
local function linePool(parent: Frame, count: number, width: number, colour: Color3, anchorY: number): { Frame }
	local pool = {}
	for i = 1, count do
		local line = haloed(parent, colour, width)
		line.AnchorPoint = Vector2.new(HALF, anchorY)
		line.ZIndex = Layer.Marks
		line.Visible = false
		pool[i] = line
	end
	return pool
end

local function playhead(clip: Frame, led: Color3, created: { Instance }): Frame
	local head = newFrame(clip, led, OPAQUE)
	head.AnchorPoint = Vector2.new(HALF, 0)
	head.Position = UDim2.fromScale(Wave.PlayheadShare, 0)
	head.Size = UDim2.new(0, Line.Playhead, FULL, 0)
	head.ZIndex = Layer.Head
	local outline = Instance.new("UIStroke")
	outline.Color = HudLook.color(Name.InvertInk)
	outline.Thickness = Line.Outline
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Parent = head
	table.insert(created, head)
	return head
end

-- Deck B's bridge: the playhead's line over the ring and seam above the lane and its own top ring, at the playhead's x, haloed
-- like the lines (MixWaveLane.style sizes it). The lane's frame is not clipped, so it reaches into deck A's ring.
local function seamBridge(frame: Frame, make: Make): Frame
	local bridge = haloed(frame, make.led, Line.Playhead)
	bridge.ZIndex = Layer.Head
	table.insert(make.created, bridge)
	return bridge
end

function MixWaveLane.new(frame: Frame, make: Make, outerBottom: boolean): Lane
	local ringWidth = HudLook.number(Name.RingWidth)
	frame.ClipsDescendants = false -- the clip below clips the lane; deck B's bridge reaches out over the seam
	local ring = HudText.ring(frame, HudText.RingRole.Disabled)
	ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	table.insert(make.created, ring)
	local clip = newFrame(frame, make.led, 1)
	clip.Position = UDim2.fromOffset(ringWidth, ringWidth)
	clip.Size = UDim2.new(1, -2 * ringWidth, 1, -2 * ringWidth)
	clip.ClipsDescendants = true
	table.insert(make.created, clip)
	local wave = Instance.new("CanvasGroup")
	wave.BackgroundTransparency = 1
	wave.BorderSizePixel = 0
	wave.Size = UDim2.fromScale(1, 1)
	wave.ZIndex = Layer.Low
	wave.Parent = clip
	local bars = newFrame(wave, make.led, 1)
	bars.Size = UDim2.fromScale(1, 1)
	local scrolling = newFrame(clip, make.led, 1)
	scrolling.Size = UDim2.fromScale(1, 1)
	scrolling.ZIndex = Layer.Marks
	table.insert(make.created, wave)
	table.insert(make.created, bars)
	table.insert(make.created, scrolling)
	local seamAnchor = if outerBottom then 0 else FULL
	local head = playhead(clip, make.led, make.created)
	local lane: Lane = {
		frame = frame,
		clip = clip,
		wave = wave,
		fade = nil,
		bars = bars,
		scrolling = scrolling,
		head = head,
		bridge = nil,
		ring = ring,
		outerBottom = outerBottom,
		make = make,
		marksOf = MixWaveMarks.new(scrolling, make.created, Layer.Marks, outerBottom),
		segments = {
			low = {},
			mid = {},
			high = {},
		},
		ticks = linePool(bars, Look.MaxMarks, Line.Width, make.led, seamAnchor),
		phrases = linePool(bars, Look.MaxPhraseMarks, Line.Phrase, make.led, 0),
		track = nil,
		duration = 0,
		profile = emptyProfile(),
		phraseStarts = {},
		scale = 0, -- no look drawn yet: the first style writes every length
		sizes = MixStripConfig.Profile.Phone,
		shown = nil,
		size = nil,
		lo = nil,
		hi = nil,
		tickFirst = 1,
		tickLast = 0,
		phraseFirst = 1,
		phraseLast = 0,
		pool = 0, -- the bins each segment pool holds: grown by load to the track's hop (MixStripAxis.poolBins)
	}
	if outerBottom then
		lane.bridge = seamBridge(frame, make)
	end
	return lane
end

-- Writes Visible only when it changes, so a held picture fires no property change.
local function setVisible(frame: Frame, visible: boolean)
	if frame.Visible ~= visible then
		frame.Visible = visible
	end
end

local function hideAll(frames: { Frame })
	for _, frame in frames do
		setVisible(frame, false)
	end
end

-- One bin's bar: the three band layers, each centred on the lane, LOW under MID under HIGH (MixWaveRules.binLayers).
local function drawBin(lane: Lane, bin: number)
	local slot = bin % lane.pool + 1
	local segments = lane.segments
	local low, mid, high = segments.low[slot], segments.mid[slot], segments.high[slot]
	local lowH, midH, highH = MixWaveRules.binLayers(lane.profile, bin)
	if lowH <= 0 or lane.duration <= 0 then
		setVisible(low, false)
		setVisible(mid, false)
		setVisible(high, false)
		return
	end
	local seconds = lane.profile.hop
	local x, width = bin * seconds / lane.duration, seconds * Look.BarFill / lane.duration
	low.Position, low.Size = UDim2.fromScale(x, HALF), UDim2.fromScale(width, lowH)
	mid.Position, mid.Size = UDim2.fromScale(x, HALF), UDim2.fromScale(width, midH)
	high.Position, high.Size = UDim2.fromScale(x, HALF), UDim2.fromScale(width, highH)
	setVisible(low, true)
	setVisible(mid, midH > 0)
	setVisible(high, highH > 0)
end

local function lineLength(lane: Lane, kind: string): number
	local sizes = lane.sizes
	return (if kind == MixStripAxis.Kind.Bar then sizes.BarLine else sizes.BeatLine) * lane.scale
end

-- Moves a beat line pool from the old mark range to the new one: hides the lines that left and draws the ones that entered at
-- their kind's length; a phrase beat is the phrase line's, so it draws none.
local function drawTicks(
	lane: Lane,
	track: MixBeat.Track,
	oldFirst: number,
	oldLast: number,
	first: number,
	last: number
)
	local pool, times = lane.ticks, track.beats
	local hide, draw = MixWaveRules.markChanges(oldFirst, oldLast, first, last, #pool)
	for _, slot in hide do
		setVisible(pool[slot], false)
	end
	for _, index in draw do
		local line = pool[MixWaveRules.poolSlot(index, #pool)]
		local kind = MixStripAxis.lineKind(track, times[index])
		line.Position = UDim2.fromScale(times[index] / lane.duration, if lane.outerBottom then 0 else FULL)
		line.Size = UDim2.fromOffset(Line.Width + 2 * Line.Halo, lineLength(lane, kind))
		setVisible(line, kind ~= MixStripAxis.Kind.Phrase)
	end
end

local function drawPhrases(lane: Lane, oldFirst: number, oldLast: number, first: number, last: number)
	local pool, times = lane.phrases, lane.phraseStarts
	local hide, draw = MixWaveRules.markChanges(oldFirst, oldLast, first, last, #pool)
	for _, slot in hide do
		setVisible(pool[slot], false)
	end
	for _, index in draw do
		local line = pool[MixWaveRules.poolSlot(index, #pool)]
		line.Position = UDim2.fromScale(times[index] / lane.duration, 0)
		setVisible(line, true)
	end
end

-- The last mark the pool can draw from first (a window holding more than the pool draws the first #pool).
local function poolLast(lane: Lane, pool: { Frame }, first: number, last: number): number
	local count = last - first + 1
	if count > #pool then
		lane.make.warn("marks", `{count} marks in one window, drawing {#pool}`)
		return first + #pool - 1
	end
	return last
end

local function updateLines(lane: Lane, track: MixBeat.Track, from: number, to: number)
	local first, last = MixWaveRules.markRange(track.beats, from, to)
	last = poolLast(lane, lane.ticks, first, last)
	if first ~= lane.tickFirst or last ~= lane.tickLast then
		drawTicks(lane, track, lane.tickFirst, lane.tickLast, first, last)
		lane.tickFirst, lane.tickLast = first, last
	end
	first, last = MixWaveRules.markRange(lane.phraseStarts, from, to)
	last = poolLast(lane, lane.phrases, first, last)
	if first ~= lane.phraseFirst or last ~= lane.phraseLast then
		drawPhrases(lane, lane.phraseFirst, lane.phraseLast, first, last)
		lane.phraseFirst, lane.phraseLast = first, last
	end
end

function MixWaveLane.scroll(lane: Lane, pos: number, speed: number)
	local track = lane.track
	if track == nil then
		return
	end
	local hop = lane.profile.hop
	local from, to = MixStripAxis.window(pos, speed)
	local size = MixStripAxis.stripSize(lane.duration, speed)
	if size ~= lane.size then
		lane.size = size
		local wide = UDim2.fromScale(size, 1)
		lane.bars.Size, lane.scrolling.Size = wide, wide
	end
	local place = UDim2.fromScale(MixStripAxis.stripOffset(pos, speed), 0)
	lane.bars.Position, lane.scrolling.Position = place, place
	local lo, hi = 0, -1 -- a track with no rms curve has no bars
	if hop > 0 then
		lo, hi = MixStripAxis.binRange(from, to, hop)
	end
	if lo ~= lane.lo or hi ~= lane.hi then
		local drawFrom, drawTo = MixWaveRules.enterRange(lane.lo, lane.hi, lo, hi)
		for bin = drawFrom, drawTo do
			drawBin(lane, bin)
		end
		lane.lo, lane.hi = lo, hi
	end
	updateLines(lane, track, from, to)
end

function MixWaveLane.style(lane: Lane, profile: MixStripConfig.Profile, scale: number)
	if lane.sizes == profile and lane.scale == scale then
		return
	end
	lane.sizes, lane.scale = profile, scale
	MixWaveMarks.size(lane.marksOf, profile, scale)
	local bridge = lane.bridge
	if bridge ~= nil then
		-- from deck A's clip foot to this lane's clip top: A's ring, the seam and this ring
		local ring = HudLook.number(Name.RingWidth)
		local height = MixStripConfig.Seam * scale + 2 * ring
		bridge.Size = UDim2.fromOffset(Line.Playhead + 2 * Line.Halo, height)
		bridge.Position = UDim2.new(Wave.PlayheadShare, ring * (1 - 2 * Wave.PlayheadShare), 0, -(height - ring))
	end
	hideAll(lane.ticks)
	lane.tickFirst, lane.tickLast = 1, 0
	lane.size = nil
end

local function clear(lane: Lane)
	lane.track, lane.duration, lane.profile, lane.phraseStarts = nil, 0, emptyProfile(), {}
	lane.lo, lane.hi, lane.size = nil, nil, nil
	lane.tickFirst, lane.tickLast, lane.phraseFirst, lane.phraseLast = 1, 0, 1, 0
	for _, group in { lane.segments.low, lane.segments.mid, lane.segments.high, lane.ticks, lane.phrases } do
		hideAll(group)
	end
end

-- Holds enough bar segments for the widest window at the track's hop; the pool only grows, so a finer track allocates once.
local function growBars(lane: Lane, hop: number)
	if hop <= 0 then
		return
	end
	local need = MixStripAxis.poolBins(hop)
	if need <= lane.pool then
		return
	end
	local segments = lane.segments
	growPool(segments.low, lane.bars, rgbColor(lane.make.colors.Low), Layer.Low, need)
	growPool(segments.mid, lane.bars, rgbColor(lane.make.colors.Mid), Layer.Mid, need)
	growPool(segments.high, lane.bars, rgbColor(lane.make.colors.High), Layer.High, need)
	lane.pool = need
end

function MixWaveLane.load(lane: Lane, track: MixBeat.Track?, duration: number)
	clear(lane)
	if track == nil then
		return
	end
	lane.track, lane.duration = track, duration
	lane.profile = MixWaveRules.profile(track, duration)
	growBars(lane, lane.profile.hop)
	lane.phraseStarts = MixBeat.phraseStarts(track, Line.PhraseBeats)
end

-- whether the player has reduce motion on (the attribute Kit.House.ReduceMotion names, as HudButton reads it)
local function still(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute(Kit.House.ReduceMotion) == true
end

-- The wave's fade to `transparency` over Line.FadeSeconds, at once under reduce motion.
local function fadeTo(lane: Lane, transparency: number)
	if lane.fade ~= nil then
		lane.fade:Cancel()
		lane.fade = nil
	end
	if still() then
		lane.wave.GroupTransparency = transparency
		return
	end
	local fade = TweenService:Create(
		lane.wave,
		TweenInfo.new(MixStripConfig.Line.FadeSeconds),
		{ GroupTransparency = transparency }
	)
	lane.fade = fade
	fade:Play()
end

function MixWaveLane.show(lane: Lane, state: MixStripState.Lane)
	local key = `{state.ring}{state.paused}{state.empty}`
	if key == lane.shown then
		return
	end
	lane.shown = key
	HudText.ringRole(lane.ring, MixStripState.RingRole[state.ring])
	fadeTo(lane, if state.paused then 1 - MixStripConfig.Line.PausedFade else OPAQUE)
	setVisible(lane.bars, not state.empty)
	setVisible(lane.scrolling, not state.empty)
	local headShown = MixStripState.headShown(state)
	setVisible(lane.head, headShown)
	if lane.bridge ~= nil then
		setVisible(lane.bridge, headShown)
	end
end

function MixWaveLane.marks(lane: Lane, deck: MixWaveRules.MarkDeck?, duration: number)
	MixWaveMarks.update(lane.marksOf, deck, duration)
end

return table.freeze(MixWaveLane)
