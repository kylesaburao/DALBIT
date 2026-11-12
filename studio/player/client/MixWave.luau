--!strict
-- MixWave: draws the player DJ panel's waveforms, overviews, level meters and phase meter into Frames the panel view
-- places from MixPanelLayout (brief 61 items 116 and 117, docs/detail-notes/61/dj-workflow.md "The waveform"). Roblox glue over
-- MixWaveRules (and MixWaveMarks for the lane's cue, loop and hot cue marks); it reads the decoded state and the track
-- analyses of the venue the panel is bound to (MixBound) and sends nothing.
--   MixWave.mount(slots, deps): Mount
--     slots.decks[deckId]   { waveform: Frame?, overview: Frame?, cells: { Frame } } (cells bottom up: the meter's 15 cells)
--     slots.phaseMeter      Frame?: the phase meter; slots.phaseReadout TextLabel?: the offset's words (MixWaveRules.phaseText)
--     deps.getState()       the bound venue's decoded state (MixState), nil while it can't be read
--     deps.tracks           the bound venue's analyses by track key (Kit.Sound.Assets key; MixBound.tracks)
--     deps.led              Kit.Display.Led: the HIGH band, the lit cells, the ticks and the playhead
--     deps.ledDim           Kit.Display.LedDim?: an unlit cell's transparency over led (nil: unlit cells are clear)
--     deps.now()            the server time (workspace:GetServerTimeNow)
--     Mount.levels()        each deck's level (the judge's) at the last state read, by deck id
--     Mount.destroy()       stops drawing and removes what mount made (the slot Frames stay, the cells are cleared)
-- Cost: mount makes every Frame once (the bars, the marks, the overview, the phase cells), none per frame. A RenderStepped
-- connection, bound to the mount, moves each strip by its Position from the cached deck state and draws a bar only when its
-- bin enters the window (about four a second) and shows or hides a beat tick only when its beat enters or leaves
-- (MixWaveRules.markChanges); no Visible is written unless it changes. It also lights each phase meter row's cell
-- (MixWaveRules.phaseCell: the 16th of its bar each playing deck is in, deck A's row over deck B's), writing only when a
-- row's cell moves. The deck state, the meters, the overview's dimming and the phase readout are read at
-- MixConfig.Wave.StateHz. The readout reads the same state and MixBeat as the judge (MixWaveRules.phaseOffset): the
-- deck not on air (the quieter) against the one on air, positive when it is late.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixWave. Mirror of studio/player/client/MixWave.luau in the project folder.
local RunService = game:GetService("RunService")

local DeckMath = require("../DalbitMix/DeckMath")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixBeat = require("../DalbitMix/MixBeat")
local MixConfig = require("../DalbitMix/MixConfig")
local MixJudge = require("../DalbitMix/MixJudge")
local MixNames = require("../DalbitMix/MixNames")
local MixPanelConfig = require("../DalbitMix/MixPanelConfig")
local MixState = require("../DalbitMix/MixState")
local MixWaveMarks = require("./MixWaveMarks")
local MixWaveRules = require("../DalbitMix/MixWaveRules")
local ShowTypes = require("../DalbitClub/Show/ShowTypes")

local Deck, Encoding = MixNames.Deck, MixNames.Encoding
local Wave, Look = MixConfig.Wave, MixWaveRules.Look
local MODULE = "MixWave"
local OPAQUE, CLEAR = 0, 1
local HALF = 0.5 -- a centred anchor or position
local FULL = 1 -- a mark the lane's whole height
-- the draw order in a lane: a bar's bands, LOW at the back, then the beat ticks, phrase marks and playhead over them
local BAND_LAYER = table.freeze({ Low = 1, Mid = 2, High = 3, Marks = 4 })
local BAR_POOL = Wave.WindowBars + 2
local PHRASE_UNIT = MixConfig.Judge.Phrase.Units[1]
local PHASE_CELLS = MixPanelConfig.Count.PhaseCells
-- a phase cell's strength: deck A's lit cell full, deck B's at the Secondary words' strength, unlit at the Disabled one
local PHASE_INK = table.freeze({
	A = OPAQUE,
	B = HudLook.number(HudLook.Name.TextSecondaryTransparency),
	Off = HudLook.number(HudLook.Name.TextDisabledTransparency),
})

export type DeckSlots = { waveform: Frame?, overview: Frame?, cells: { Frame } }
export type Slots = { decks: { [string]: DeckSlots }, phaseMeter: Frame?, phaseReadout: TextLabel? }
export type Deps = {
	getState: () -> MixState.MixState?,
	tracks: { [string]: ShowTypes.TrackAnalysis },
	led: Color3,
	ledDim: number?,
	now: () -> number,
}
export type Mount = { destroy: () -> (), levels: () -> { [string]: number } }

type Segments = { low: { Frame }, mid: { Frame }, high: { Frame } }
type View = {
	id: string,
	slots: DeckSlots,
	strip: Frame?,
	marks: MixWaveMarks.Marks?, -- the cue, loop and hot cue marks on the strip
	segments: Segments,
	ticks: { Frame },
	phrases: { Frame },
	overviewLayers: Segments, -- the overview's bars, LOW under MID under HIGH (MixWaveRules.overview)
	overviewMarks: MixWaveMarks.Over?, -- the cue line and hot cue dots over the overview
	key: string,
	track: MixBeat.Track?,
	duration: number,
	profile: MixWaveRules.Profile,
	phraseStarts: { number },
	deck: MixState.DeckState?,
	lo: number?,
	hi: number?,
	offset: number?,
	tickFirst: number,
	tickLast: number,
	phraseFirst: number,
	phraseLast: number,
	played: number,
	lit: number,
}
type Context = {
	slots: Slots,
	deps: Deps,
	views: { View },
	colors: MixWaveRules.Colors,
	phaseRows: { { Frame } }?, -- the phase meter's rows of cells, deck A's then deck B's
	phaseLit: { number }, -- each row's lit cell, 0 for none
	warned: { [string]: boolean },
	created: { Instance },
	levels: { [string]: number }, -- each deck's level at the last state read (the judge's, so the panel's air tags agree with the server)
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
	return { count = 0, peak = 0, rms = {}, low = {}, mid = {}, high = {} }
end

-- A pool of thin lines from the lane's top, `share` of its height, hidden until used.
local function lineBars(
	parent: Instance,
	count: number,
	pixels: number,
	colour: Color3,
	alpha: number,
	share: number
): { Frame }
	local pool = {}
	for i = 1, count do
		local line = newFrame(parent, colour, alpha)
		line.AnchorPoint = Vector2.new(HALF, 0)
		line.Size = UDim2.new(0, pixels, share, 0)
		line.ZIndex = BAND_LAYER.Marks
		line.Visible = false
		pool[i] = line
	end
	return pool
end

-- One band's pooled bar segments, hidden until a bin is drawn into them; each centred on the lane, its layer above the
-- band before it.
local function segmentPool(strip: Frame, colour: Color3, layer: number): { Frame }
	local pool = {}
	for i = 1, BAR_POOL do
		local segment = newFrame(strip, colour, OPAQUE)
		segment.AnchorPoint = Vector2.new(0, HALF)
		segment.ZIndex = layer
		segment.Visible = false
		pool[i] = segment
	end
	return pool
end

local function buildStrip(ctx: Context, view: View, lane: Frame)
	lane.ClipsDescendants = true
	local strip = newFrame(lane, ctx.deps.led, CLEAR)
	table.insert(ctx.created, strip)
	view.strip = strip
	local colors = ctx.colors
	view.segments = {
		low = segmentPool(strip, rgbColor(colors.Low), BAND_LAYER.Low),
		mid = segmentPool(strip, rgbColor(colors.Mid), BAND_LAYER.Mid),
		high = segmentPool(strip, rgbColor(colors.High), BAND_LAYER.High),
	}
	-- the beat ticks short from the top at the Secondary words' strength, the phrase marks lit the lane's height (Main board)
	local tickAlpha = HudLook.number(HudLook.Name.TextSecondaryTransparency)
	view.ticks = lineBars(strip, Look.MaxMarks, Look.TickPixels, ctx.deps.led, tickAlpha, Look.TickShare)
	view.phrases = lineBars(strip, Look.MaxPhraseMarks, Look.PhrasePixels, ctx.deps.led, OPAQUE, FULL)
	view.marks = MixWaveMarks.new(strip, ctx.created, BAND_LAYER.Marks)
	local head = newFrame(lane, ctx.deps.led, OPAQUE)
	head.AnchorPoint = Vector2.new(HALF, 0)
	head.Position = UDim2.fromScale(Wave.PlayheadShare, 0)
	head.Size = UDim2.new(0, Look.PhrasePixels, 1, 0)
	head.ZIndex = BAND_LAYER.Marks
	table.insert(ctx.created, head)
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
		strip = nil,
		marks = nil,
		segments = { low = {}, mid = {}, high = {} },
		ticks = {},
		phrases = {},
		overviewLayers = { low = {}, mid = {}, high = {} },
		overviewMarks = nil,
		key = Encoding.NoTrack,
		track = nil,
		duration = 0,
		profile = emptyProfile(),
		phraseStarts = {},
		deck = nil,
		lo = nil,
		hi = nil,
		offset = nil,
		tickFirst = 1,
		tickLast = 0,
		phraseFirst = 1,
		phraseLast = 0,
		played = 0,
		lit = -1, -- no cell state drawn yet
	}
	if slots.waveform ~= nil then
		buildStrip(ctx, view, slots.waveform)
	end
	if slots.overview ~= nil then
		buildOverview(ctx, view, slots.overview)
	end
	return view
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
local function drawBin(view: View, bin: number)
	local slot = bin % BAR_POOL + 1
	local low, mid, high = view.segments.low[slot], view.segments.mid[slot], view.segments.high[slot]
	local lowH, midH, highH = MixWaveRules.binLayers(view.profile, bin)
	if lowH <= 0 or view.duration <= 0 then
		setVisible(low, false)
		setVisible(mid, false)
		setVisible(high, false)
		return
	end
	local seconds = MixWaveRules.barSeconds()
	local x, width = bin * seconds / view.duration, seconds * Look.BarFill / view.duration
	low.Position, low.Size = UDim2.fromScale(x, HALF), UDim2.fromScale(width, lowH)
	mid.Position, mid.Size = UDim2.fromScale(x, HALF), UDim2.fromScale(width, midH)
	high.Position, high.Size = UDim2.fromScale(x, HALF), UDim2.fromScale(width, highH)
	setVisible(low, true)
	setVisible(mid, midH > 0)
	setVisible(high, highH > 0)
end

-- The last mark the pool can draw from first (a window holding more than the pool draws the first #pool).
local function poolLast(ctx: Context, pool: { Frame }, first: number, last: number): number
	local count = last - first + 1
	if count > #pool then
		warnOnce(ctx, "marks", `{count} marks in one window, drawing {#pool}`)
		return first + #pool - 1
	end
	return last
end

-- Moves a pool from the old mark range to the new one: hides the marks that left, draws the ones that entered.
local function drawMarks(
	pool: { Frame },
	times: { number },
	oldFirst: number,
	oldLast: number,
	first: number,
	last: number,
	duration: number
)
	local hide, draw = MixWaveRules.markChanges(oldFirst, oldLast, first, last, #pool)
	for _, slot in hide do
		setVisible(pool[slot], false)
	end
	for _, index in draw do
		local mark = pool[MixWaveRules.poolSlot(index, #pool)]
		mark.Position = UDim2.fromScale(times[index] / duration, 0)
		setVisible(mark, true)
	end
end

-- Beat ticks and phrase marks follow the window; a mark is drawn when it enters and hidden when it leaves.
local function updateMarks(ctx: Context, view: View, track: MixBeat.Track, windowStart: number)
	local to = windowStart + Wave.WindowSeconds
	local first, last = MixWaveRules.markRange(track.beats, windowStart, to)
	last = poolLast(ctx, view.ticks, first, last)
	if first ~= view.tickFirst or last ~= view.tickLast then
		drawMarks(view.ticks, track.beats, view.tickFirst, view.tickLast, first, last, view.duration)
		view.tickFirst, view.tickLast = first, last
	end
	first, last = MixWaveRules.markRange(view.phraseStarts, windowStart, to)
	last = poolLast(ctx, view.phrases, first, last)
	if first ~= view.phraseFirst or last ~= view.phraseLast then
		drawMarks(view.phrases, view.phraseStarts, view.phraseFirst, view.phraseLast, first, last, view.duration)
		view.phraseFirst, view.phraseLast = first, last
	end
end

local function updateStrip(ctx: Context, view: View, now: number)
	local strip, track, deck = view.strip, view.track, view.deck
	if strip == nil or track == nil or deck == nil then
		return
	end
	local windowStart = MixWaveRules.windowStart(DeckMath.position(deck, now, view.duration))
	local offset = MixWaveRules.stripOffset(windowStart)
	if offset ~= view.offset then
		view.offset = offset
		strip.Position = UDim2.fromScale(offset, 0)
		local lo, hi = MixWaveRules.binRange(windowStart)
		local from, to = MixWaveRules.enterRange(view.lo, view.hi, lo, hi)
		for bin = from, to do
			drawBin(view, bin)
		end
		view.lo, view.hi = lo, hi
		updateMarks(ctx, view, track, windowStart)
	end
end

local function clearView(view: View)
	view.track, view.duration, view.profile, view.phraseStarts = nil, 0, emptyProfile(), {}
	view.lo, view.hi, view.offset, view.played = nil, nil, nil, 0
	view.tickFirst, view.tickLast, view.phraseFirst, view.phraseLast = 1, 0, 1, 0
	for _, group in { view.segments.low, view.segments.mid, view.segments.high, view.ticks, view.phrases } do
		hideAll(group)
	end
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
	clearView(view)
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
	if view.strip ~= nil then
		view.strip.Size = UDim2.fromScale(analysis.duration / Wave.WindowSeconds, 1)
	end
	view.profile = MixWaveRules.profile(track, analysis.duration)
	view.phraseStarts = MixBeat.phraseStarts(track, PHRASE_UNIT)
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

-- The phase meter: a row of PhaseCells cells for each deck, A over B, PhaseGapPixels apart, all at the unlit strength.
local function buildPhase(ctx: Context, meter: Frame)
	local count, gap = PHASE_CELLS, Look.PhaseGapPixels
	local rows: { { Frame } } = {}
	for row = 1, #Deck.Ids do
		local cells: { Frame } = {}
		for i = 1, count do
			local cell = newFrame(meter, ctx.deps.led, PHASE_INK.Off)
			cell.Position = UDim2.new((i - 1) / count, (i - 1) * gap / count, (row - 1) / 2, (row - 1) * gap / 2)
			cell.Size = UDim2.new(1 / count, -(count - 1) * gap / count, 1 / 2, -gap / 2)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, Look.PhaseCellRadius)
			corner.Parent = cell
			table.insert(ctx.created, cell)
			cells[i] = cell
		end
		rows[row] = cells
	end
	ctx.phaseRows = rows
end

-- Each row lights the cell of its bar its deck's playhead is in (MixWaveRules.phaseCell), none while the deck is not
-- playing; a cell is written only when its row's lit cell moves, so nothing is allocated per frame.
local function updatePhaseCells(ctx: Context, now: number)
	local rows = ctx.phaseRows
	if rows == nil then
		return
	end
	for row, view in ctx.views do
		local track, deck = view.track, view.deck
		local cell = 0
		if track ~= nil and deck ~= nil and deck.playing and not deck.preview then
			cell = MixWaveRules.phaseCell(track, DeckMath.position(deck, now, view.duration), PHASE_CELLS)
		end
		local before = ctx.phaseLit[row]
		if cell ~= before then
			local cells = rows[row]
			if before > 0 then
				cells[before].BackgroundTransparency = PHASE_INK.Off
			end
			if cell > 0 then
				cells[cell].BackgroundTransparency = if row == 1 then PHASE_INK.A else PHASE_INK.B
			end
			ctx.phaseLit[row] = cell
		end
	end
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

local function showPhase(ctx: Context, offset: MixWaveRules.PhaseOffset?, incomingId: string)
	local readout = ctx.slots.phaseReadout
	if readout ~= nil then
		HudText.text(readout, if offset ~= nil then MixWaveRules.phaseText(incomingId, offset.ms) else "")
	end
end

-- Both decks playing: the quieter is the incoming deck, the louder the reference (a tie reads deck B against A).
local function updatePhase(ctx: Context, levels: { [string]: number }, now: number)
	local a, b = ctx.views[1], ctx.views[2]
	local sideA, sideB = sideOf(a, now), sideOf(b, now)
	if sideA == nil or sideB == nil then
		showPhase(ctx, nil, Deck.B)
		return
	end
	if levels[Deck.A] < levels[Deck.B] then
		showPhase(ctx, MixWaveRules.phaseOffset(sideA, sideB), Deck.A)
	else
		showPhase(ctx, MixWaveRules.phaseOffset(sideB, sideA), Deck.B)
	end
end

-- The 10 Hz read: each deck's state, its track, meter, overview dimming, then the phase meter.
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
		if view.marks ~= nil then
			MixWaveMarks.update(view.marks, deck, length)
		end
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
	end
	ctx.levels = levels
	updatePhase(ctx, levels, now)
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
		phaseRows = nil,
		phaseLit = { 0, 0 },
		warned = {},
		created = {},
		levels = {},
	}
	for _, id in Deck.Ids do
		local deckSlots: DeckSlots = { waveform = nil, overview = nil, cells = {} }
		local given = slots.decks[id]
		if given ~= nil then
			deckSlots = given
		else
			warnOnce(ctx, "slots " .. id, `no slots for deck {id}, it is not drawn`)
		end
		table.insert(ctx.views, newView(ctx, id, deckSlots))
	end
	if slots.phaseMeter ~= nil then
		buildPhase(ctx, slots.phaseMeter)
	end
	readState(ctx)
	local sinceState = 0
	local stateSeconds = 1 / Wave.StateHz
	local connection = RunService.RenderStepped:Connect(function(dt: number)
		sinceState += dt
		if sinceState >= stateSeconds then
			sinceState = 0
			readState(ctx)
		end
		local now = deps.now()
		for _, view in ctx.views do
			updateStrip(ctx, view, now)
		end
		updatePhaseCells(ctx, now)
	end)
	local function destroy()
		connection:Disconnect()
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
		destroy = destroy,
		levels = function(): { [string]: number }
			return ctx.levels
		end,
	}
end

return table.freeze(MixWave)
