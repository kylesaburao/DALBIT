--!strict
-- MixWave: draws the player DJ panel's wave strip, overviews and level meters into the Frames the panel view places from
-- MixPanelLayout (brief 61 items 116, 117, 217 and 222; docs/detail-notes/61/dj-workflow.md "The waveform"; the WaveStrip
-- board). Roblox glue that wires the strip's parts: MixWaveLane (each deck's scrolling waveform, lines and marks), MixWaveLabels
-- (the words in a lane), MixWavePhase (the phase meter, the readout, the tags and the phrase counts) and the overview and meter
-- cells below; the rules are MixStripPhase, MixStripState, MixStripMarks and MixWaveRules. It reads the decoded state and the
-- track analyses of the venue the panel is bound to (MixBound) and sends nothing.
--   MixWave.mount(slots, deps): Mount
--     slots.decks[deckId]   { lane: Frame?, overview: Frame?, tag: TextLabel?, count: TextLabel?, cells: { Frame } } (cells
--                           bottom up: the meter's 15 cells)
--     slots.phaseMeter      Frame?: the phase meter; slots.phaseReadout TextLabel?: its words
--     slots.strip()         (full, scale): the layout's mode (the full panel) and scale, read as the panel is laid out
--     deps.getState()       the bound venue's decoded state (MixState), nil while it can't be read
--     deps.tracks           the bound venue's analyses by track key (Kit.Sound.Assets key; MixBound.tracks)
--     deps.led              Kit.Display.Led: the HIGH band, the lit cells, the lines and the playhead
--     deps.ledDim           Kit.Display.LedDim?: an unlit cell's transparency over led (nil: unlit cells are clear)
--     deps.now()            the server time (workspace:GetServerTimeNow)
--     Mount.show(visible)   resume from current state or stop rendering while retaining the slots; starts suspended
--     Mount.levels()        each deck's level (the judge's) at the last state read, by deck id
--     Mount.destroy()       stops drawing and removes what mount made (the slot Frames stay, the cells are cleared)
-- Cost: mount makes every Frame once (the bars, the lines, the marks, the labels, the overview, the cells), none per frame. A
-- RenderStepped connection, bound to the mount, moves each lane on the played-time axis (MixStripAxis) and its words by
-- MixStripMarks' boxes. The deck state, the meters, the overview's dimming, the lane states, the counts and the phase are read at
-- MixConfig.Wave.StateHz; the phase meter reads the judge's grid gap (MixStripPhase) between the two decks playing.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixWave. Mirror of studio/player/client/MixWave.luau in the project folder.
local RunService = game:GetService("RunService")

local DeckMath = require("../DalbitMix/DeckMath")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixAirRule = require("../DalbitMix/MixAirRule")
local MixBeat = require("../DalbitMix/MixBeat")
local MixConfig = require("../DalbitMix/MixConfig")
local MixJudge = require("../DalbitMix/MixJudge")
local MixNames = require("../DalbitMix/MixNames")
local MixState = require("../DalbitMix/MixState")
local MixStripAxis = require("../DalbitMix/MixStripAxis")
local MixStripConfig = require("../DalbitMix/MixStripConfig")
local MixStripMarks = require("../DalbitMix/MixStripMarks")
local MixStripPhase = require("../DalbitMix/MixStripPhase")
local MixStripState = require("../DalbitMix/MixStripState")
local MixWaveLabels = require("./MixWaveLabels")
local MixWaveLane = require("./MixWaveLane")
local MixWaveMarks = require("./MixWaveMarks")
local MixWavePhase = require("./MixWavePhase")
local MixWaveRules = require("../DalbitMix/MixWaveRules")
local ShowTypes = require("../DalbitClub/Show/ShowTypes")

local Deck, Encoding = MixNames.Deck, MixNames.Encoding
local Wave, Look = MixConfig.Wave, MixWaveRules.Look
local Name = HudLook.Name
local MODULE = "MixWave"
local SIZE_SUFFIX = "TextSize" -- Kit.Display's <size>TextSize, the way HudText names a text size
local OPAQUE, CLEAR = 0, 1
local HALF = 0.5 -- a centred anchor or position
local LAYER_BARS = 1 -- the overview's layers: LOW, MID, HIGH, then the marks
local BAND_LAYER =
	table.freeze({ Low = LAYER_BARS, Mid = LAYER_BARS + 1, High = LAYER_BARS + 2, Marks = LAYER_BARS + 3 })

export type DeckSlots = {
	lane: Frame?,
	overview: Frame?,
	tag: TextLabel?,
	count: TextLabel?,
	cells: { Frame },
}
export type Slots = {
	decks: { [string]: DeckSlots },
	phaseMeter: Frame?,
	phaseReadout: TextLabel?,
	strip: () -> (boolean, number),
}
export type Deps = {
	getState: () -> MixState.MixState?,
	tracks: { [string]: ShowTypes.TrackAnalysis },
	led: Color3,
	ledDim: number?,
	now: () -> number,
}
export type Mount = { show: (boolean) -> (), destroy: () -> (), levels: () -> { [string]: number } }

type Segments = { low: { Frame }, mid: { Frame }, high: { Frame } }
type View = {
	id: string,
	slots: DeckSlots,
	lane: MixWaveLane.Lane?,
	labels: MixWaveLabels.Labels?,
	input: MixStripMarks.Input,
	laneState: MixStripState.Lane,
	overviewLayers: Segments, -- the overview's bars, LOW under MID under HIGH (MixWaveRules.overview)
	overviewMarks: MixWaveMarks.Over?, -- the cue line and hot cue dots over the overview
	key: string,
	track: MixBeat.Track?,
	duration: number,
	profile: MixWaveRules.Profile,
	deck: MixState.DeckState?,
	played: number,
	lit: number,
}
type Context = {
	slots: Slots,
	deps: Deps,
	views: { View },
	colors: MixWaveRules.Colors,
	phase: MixWavePhase.Phase?,
	warned: { [string]: boolean },
	created: { Instance },
	levels: { [string]: number }, -- each deck's level at the last state read (the judge's, so the panel's air tags agree with the server)
	advance: number, -- the px per character of the strip's words at scale 1
}

local MixWave = {}

local function warnOnce(ctx: Context, key: string, reason: string)
	if ctx.warned[key] then
		return
	end
	ctx.warned[key] = true
	warn(`{MODULE}: {reason}`)
end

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

-- The overview: OverviewBars bars of three band layers each, centred on the lane, LOW under MID under HIGH (the boards'
-- 3-band overview), with the cue and hot cue marks over them (MixWaveMarks).
local function buildOverview(ctx: Context, view: View, lane: Frame)
	local count = Wave.OverviewBars
	local colors = ctx.colors
	local function layer(colour: Color3, z: number): { Frame }
		local bars = {}
		for i = 1, count do
			local bar = newFrame(lane, colour, OPAQUE)
			bar.AnchorPoint = Vector2.new(0, HALF)
			bar.Position = UDim2.fromScale((i - 1) / count, HALF)
			bar.ZIndex = z
			bar.Visible = false
			bars[i] = bar
			table.insert(ctx.created, bar)
		end
		return bars
	end
	view.overviewLayers = {
		low = layer(rgbColor(colors.Low), BAND_LAYER.Low),
		mid = layer(rgbColor(colors.Mid), BAND_LAYER.Mid),
		high = layer(rgbColor(colors.High), BAND_LAYER.High),
	}
	view.overviewMarks = MixWaveMarks.newOverview(lane, ctx.created, BAND_LAYER.Marks)
end

local function newView(ctx: Context, id: string, slots: DeckSlots): View
	local view: View = {
		id = id,
		slots = slots,
		lane = nil,
		labels = nil,
		input = {
			profile = MixStripConfig.Profile.Phone,
			laneW = 0,
			ring = HudLook.number(Name.RingWidth),
			outerBottom = id == Deck.B,
			pos = 0,
			speed = 1,
			duration = 0,
			hotCues = {},
			loop = nil,
			lane = MixStripState.lane({ loaded = false, audible = false, onAir = false, looping = false }),
			textSize = HudLook.number(HudText.Size.Label .. SIZE_SUFFIX),
			advance = ctx.advance,
		},
		laneState = MixStripState.lane({ loaded = false, audible = false, onAir = false, looping = false }),
		overviewLayers = { low = {}, mid = {}, high = {} },
		overviewMarks = nil,
		key = Encoding.NoTrack,
		track = nil,
		duration = 0,
		profile = emptyProfile(),
		deck = nil,
		played = 0,
		lit = -1, -- no cell state drawn yet
	}
	local lane = slots.lane
	if lane ~= nil then
		local make: MixWaveLane.Make = {
			created = ctx.created,
			led = ctx.deps.led,
			colors = ctx.colors,
			warn = function(key: string, reason: string)
				warnOnce(ctx, key, reason)
			end,
		}
		local drawn = MixWaveLane.new(lane, make, view.input.outerBottom)
		view.lane = drawn
		view.labels = MixWaveLabels.new(drawn.clip, make, view.input.outerBottom)
	end
	if slots.overview ~= nil then
		buildOverview(ctx, view, slots.overview)
	end
	return view
end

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

local function clearOverview(view: View)
	view.played = 0
	local over = view.overviewLayers
	for _, group in { over.low, over.mid, over.high } do
		hideAll(group)
	end
end

local function drawOverview(view: View)
	local overview = MixWaveRules.overview(view.profile, Wave.OverviewBars)
	local width = (1 / Wave.OverviewBars) * Look.BarFill
	local over = view.overviewLayers
	for i, low in over.low do
		local mid, high = over.mid[i], over.high[i]
		low.Size = UDim2.fromScale(width, overview.height[i])
		mid.Size = UDim2.fromScale(width, overview.mid[i])
		high.Size = UDim2.fromScale(width, overview.high[i])
		for _, bar in { low, mid, high } do
			bar.BackgroundTransparency = OPAQUE
		end
		setVisible(low, overview.height[i] > 0)
		setVisible(mid, overview.mid[i] > 0)
		setVisible(high, overview.high[i] > 0)
	end
end

local function loadTrack(ctx: Context, view: View, key: string)
	view.key = key
	view.track, view.duration, view.profile = nil, 0, emptyProfile()
	clearOverview(view)
	local lane = view.lane
	if lane ~= nil then
		MixWaveLane.load(lane, nil, 0)
	end
	if key == Encoding.NoTrack then
		return
	end
	local analysis = ctx.deps.tracks[key]
	if analysis == nil then
		warnOnce(ctx, "track " .. key, `no analysis for track {key}, its waveform is blank`)
		return
	end
	local curves = analysis.curves
	local track = MixBeat.track(analysis, curves.rms, curves.bass, curves.mid, curves.high)
	local problem = MixBeat.check(track)
	if problem ~= nil then
		warnOnce(ctx, "track " .. key, `track {key} unreadable ({problem}), its waveform is blank`)
		return
	end
	view.track, view.duration = track, analysis.duration
	view.profile = MixWaveRules.profile(track, analysis.duration)
	if lane ~= nil then
		MixWaveLane.load(lane, track, analysis.duration)
	end
	drawOverview(view)
end

local function updateCells(ctx: Context, view: View, level: number)
	local cells = view.slots.cells
	local lit = MixWaveRules.litCells(level, #cells)
	if lit == view.lit then
		return
	end
	view.lit = lit
	local unlit = if ctx.deps.ledDim ~= nil then ctx.deps.ledDim else CLEAR
	for i, cell in cells do
		cell.BackgroundTransparency = if i <= lit then OPAQUE else unlit
	end
end

-- The overview's played part is dimmed (the boards draw no playhead over it: the dimming is where the deck is).
local function updateOverview(view: View, pos: number)
	local over = view.overviewLayers
	if #over.low == 0 or view.track == nil then
		return
	end
	local played = MixWaveRules.playedBars(pos, view.duration, Wave.OverviewBars)
	if played == view.played then
		return
	end
	local from, to = math.min(played, view.played) + 1, math.max(played, view.played)
	for i = from, to do
		local alpha = if i <= played then Look.PlayedTransparency else OPAQUE
		over.low[i].BackgroundTransparency = alpha
		over.mid[i].BackgroundTransparency = alpha
		over.high[i].BackgroundTransparency = alpha
	end
	view.played = played
end

-- The deck's side of the phase pair: its track, position and effective tempo (the judge's input).
local function sideOf(view: View, now: number): MixWaveRules.Side?
	local track, deck = view.track, view.deck
	if track == nil or deck == nil or not deck.playing or deck.preview then
		return nil
	end
	return {
		track = track,
		pos = DeckMath.position(deck, now, view.duration),
		bpm = DeckMath.effectiveBpm(MixBeat.bpmOf(track), deck.tempo, deck.nudge),
	}
end

-- One deck's lane at the state read: its state (ring, paused fade, strip), its marks and its count.
local function updateLane(ctx: Context, view: View, state: MixState.MixState, now: number)
	local deck, lane = view.deck, view.lane
	if deck == nil or lane == nil then
		return
	end
	local audible = DeckMath.audible(deck, now)
	local channel = state.channels[view.id]
	view.laneState = MixStripState.lane({
		loaded = deck.track ~= Encoding.NoTrack, -- a held track reads as loaded even when its analysis is missing: EMPTY means no track
		audible = audible,
		onAir = MixAirRule.onAir(view.id, deck, channel, state.crossfader),
		looping = deck.loop ~= nil,
	})
	MixWaveLane.show(lane, view.laneState)
	-- a track with no analysis has no length to place marks on: the lane rests without bars or marks
	local marked = if view.track ~= nil then deck else nil
	MixWaveLane.marks(lane, marked, view.duration)
	local input = view.input
	input.lane, input.duration = view.laneState, view.duration
	input.hotCues, input.loop = if marked ~= nil then marked.hotCues else {}, if marked ~= nil then marked.loop else nil
	local phase = ctx.phase
	if phase ~= nil then
		local pos = DeckMath.position(deck, now, view.duration)
		MixWavePhase.count(phase, view.id, MixStripState.count(view.track, pos, audible))
	end
end

-- The 10 Hz read: each deck's state, its track, meter, overview dimming, lane and count, then the phase meter.
local function readState(ctx: Context)
	local state = ctx.deps.getState()
	if state == nil then
		warnOnce(ctx, "state", "the HallMix state can't be read, the waveforms hold their last picture")
		return
	end
	local now = ctx.deps.now()
	local levels: { [string]: number } = {}
	for _, view in ctx.views do
		local deck, channel = state.decks[view.id], state.channels[view.id]
		if deck == nil or channel == nil then
			warnOnce(ctx, "deck " .. view.id, `deck {view.id} missing from the HallMix state`)
			view.deck = nil
			levels[view.id] = 0
			continue
		end
		view.deck = deck
		if deck.track ~= view.key then
			loadTrack(ctx, view, deck.track)
		end
		local length = if view.track ~= nil then view.duration else 0
		if view.overviewMarks ~= nil then
			MixWaveMarks.updateOverview(view.overviewMarks, deck, length)
		end
		local track = view.track
		local pos = DeckMath.position(deck, now, view.duration)
		local level = 0
		if track ~= nil then
			level = MixJudge.deckLevel(view.id, deck, MixBeat.curvesAt(track, pos), channel, state.crossfader)
			updateOverview(view, pos)
		end
		levels[view.id] = level
		updateCells(ctx, view, level)
		updateLane(ctx, view, state, now)
	end
	ctx.levels = levels
	local phase = ctx.phase
	if phase ~= nil then
		local a, b = ctx.views[1], ctx.views[2]
		MixWavePhase.show(phase, MixStripPhase.read(sideOf(a, now), sideOf(b, now)))
	end
end

-- Each frame a lane scrolls to its deck's position and its words are placed for the lane's width at the panel's scale.
local function drawFrame(ctx: Context, now: number)
	local full, scale = ctx.slots.strip()
	local profile = MixStripConfig.Profile.For(full)
	for _, view in ctx.views do
		local lane, labels, deck = view.lane, view.labels, view.deck
		if lane == nil or labels == nil or deck == nil then
			continue
		end
		MixWaveLane.style(lane, profile, scale)
		if ctx.phase ~= nil then
			MixWavePhase.style(ctx.phase, scale)
		end
		local pos = DeckMath.position(deck, now, view.duration)
		local speed = MixStripAxis.speed(DeckMath.speed(deck))
		MixWaveLane.scroll(lane, pos, speed)
		local input = view.input
		input.profile, input.pos, input.speed, input.laneW = profile, pos, speed, lane.frame.AbsoluteSize.X / scale
		if input.laneW > 0 then
			MixWaveLabels.update(labels, input, scale)
		end
	end
end

function MixWave.mount(slots: Slots, deps: Deps): Mount
	local colors: MixWaveRules.Colors = {
		Low = Wave.Colors.Low,
		Mid = Wave.Colors.Mid,
		High = { r = deps.led.R * 255, g = deps.led.G * 255, b = deps.led.B * 255 },
	}
	local ctx: Context = {
		slots = slots,
		deps = deps,
		views = {},
		colors = colors,
		phase = nil,
		warned = {},
		created = {},
		levels = {},
		advance = MixWaveLabels.advance(HudLook.number(HudText.Size.Label .. SIZE_SUFFIX)),
	}
	for _, id in Deck.Ids do
		local deckSlots: DeckSlots = { lane = nil, overview = nil, tag = nil, count = nil, cells = {} }
		local given = slots.decks[id]
		if given ~= nil then
			deckSlots = given
		else
			warnOnce(ctx, "slots " .. id, `no slots for deck {id}, it is not drawn`)
		end
		table.insert(ctx.views, newView(ctx, id, deckSlots))
	end
	if slots.phaseMeter ~= nil then
		local tags: { [string]: TextLabel } = {}
		local counts: { [string]: TextLabel } = {}
		for id, given in slots.decks do
			if given.tag ~= nil then
				tags[id] = given.tag
			end
			if given.count ~= nil then
				counts[id] = given.count
			end
		end
		ctx.phase =
			MixWavePhase.new(slots.phaseMeter, { readout = slots.phaseReadout, tags = tags, counts = counts }, ctx)
	end
	local show = MixWaveRules.playback(function()
		readState(ctx)
	end, function()
		drawFrame(ctx, deps.now())
	end, function(frame)
		local connection = RunService.RenderStepped:Connect(frame)
		return function()
			connection:Disconnect()
		end
	end)
	local function destroy()
		show(false)
		for _, instance in ctx.created do
			instance:Destroy()
		end
		table.clear(ctx.created)
		for _, view in ctx.views do
			for _, cell in view.slots.cells do
				cell.BackgroundTransparency = CLEAR
			end
		end
	end
	return {
		show = show,
		destroy = destroy,
		levels = function(): { [string]: number }
			return ctx.levels
		end,
	}
end

return table.freeze(MixWave)
