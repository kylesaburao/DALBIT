--!strict
-- The MOON panel's shell (README section 30; brief 61 items 107 to 113 and 134 to 136, the boards Shop, Tabs, Wide1440,
-- Tablet, States and the phone shells): the ScreenGui, the MOON disc, and the panel with its header, edge line and body
-- of one box per tab, laid out wide or compact (MoonLayout). MoonHud makes it once with new() and draws the tabs into
-- its boxes.
--   MoonPanel.new(V, D, look, order, tabs, onTab) -> Panel
--                                    V Kit.MoonPanel and D Kit.Display read by name; order Kit.MoonPanel.Tabs (a box
--                                    for each); tabs the registered ones (MoonTabs.names) the track starts with;
--                                    onTab(name) on a tap on a tab not shown
--   panel.setTabs(tabs)              the track anew for these tabs (a registration changed them); nothing when they are
--                                    the ones shown
--   panel.drawHeader(state, always)  the header from the state (MoonHudState): the balance (MoonLayout.figure;
--                                    the compact figure size while compact) or PROFILE UNAVAILABLE in its place, the
--                                    SAVING OFF tag at the right end while saving is off (MoonRules.header),
--                                    the tab track (MoonRules.track; the tab shown written to state.shown): the profile
--                                    tabs unavailable (Disabled words, no input) until a State arrives, the shown one
--                                    chosen, each tab's box visible while shown
--   panel.layout(player, state, sizing, still) -> boolean   on a phone (EdgeSlot.phone) while the panel is open, the
--                                    rail's cover (EdgeSlot.cover on Kit.Display.EdgeCoverAttribute, item 186.1: the
--                                    other discs hide and the MOON disc stands alone, EdgeSlot.standing), cleared when
--                                    it closes; the disc at its edge slot among the discs standing (EdgeSlot.place; on
--                                    touch over the jump button's box, Kit.Display.EdgeJumpAttribute) and the panel
--                                    for the shown tab's sizing (MoonTabs.sizing): wide, left-anchored ScreenMargin x s in
--                                    and ScreenMargin x s under the top inset, under UIScale p, its size MoonLayout.tabSize
--                                    (Full: the panel's widest by its full height; Pane: the widest by its rows; Content:
--                                    its content's size: the tab's fit for the body's room (MoonTabs, MoonTabFit) where
--                                    it registered one, never the drawn box's, else its rows' size), or compact, UIScale 1 in MoonLayout.compact's rect beside the
--                                    disc column EdgeSlot places (MoonLayout.discColumn). A new size tweens over
--                                    ResizeSeconds (ease out) with the top edge and header still, or is set at once when
--                                    `still` (reduce motion, the panel closed) or the mode or screen changed. It writes
--                                    state's mode, phone, p, hudScale, panelW, bodyH, roomH, lanes and topInset; false
--                                    when the disc has no slot (hidden)
--   panel.contentChanged(state, sizing) -> boolean   whether the shown box's size, as far as its sizing reads it, moved
--                                    since the last layout (a Full tab's never does); for a fit tab, whether its fit for
--                                    the room last laid out gives a new size
--   panel.paintGlass(transparency)   the panel's glass at that transparency (MoonGlass: day or night glass)
--   panel.setPad(on)                 the LB and RB key caps (HudChips.key, Kit.MoonPanel's TabBackCap and TabNextCap)
--                                    RowGap either side of the tab track, shown while the last input is a gamepad
--                                    (BC-MOON-16, the Inputs board)
--   panel.watched                    the instances whose AbsoluteSize or Visible changes call for a new layout: the
--                                    screen areas, the header's words and track, SAVING OFF (its slot comes and goes)
--   panel.held                       the panel's own connections (its scrolling track's fades and selected tab, the
--                                    body's scroll cue and section titles, MoonHeadings), ended with its GUI
-- The panel is one glass plate (the Panel plate role, CornerRadius; its ring outside the wide frame, inside the compact
-- one, which stands flush with the safe insets: the boards' border) with its content inset (MoonLayout.inset: PanelPadding;
-- compact, CompactPadding inside the ring) at its top and bottom and inside the header's, the edge line's and the body's
-- sides; compact, the header's gaps, the tab
-- track's padding, gaps and line and the tabs' padding tighten as the phone and Tablet boards draw them
-- (MoonLayout.trackSpacing; the track is made anew for the mode). The header is HeaderHeight tall (compact
-- CompactHeaderHeight, with one RowGap and no edge line under it): the balance (Figure tier: the coin, then the figure;
-- no MOON word, the boards' header), then HeaderGap, then the tab track (MoonLook.track at TargetHeight) in its region
-- (TrackRegion), both on the header's centre line; SAVING OFF, the small Tag (HudChips.tag with the warn icon), stands
-- at its right end.
-- Compact, the header's regions are MoonLayout.headerFit's across the panel's content width (board-check R3-1): SAVING
-- OFF in its own slot at the right end, with its words (the boards' Tag); the tabs at CompactTabPaddingX however narrow
-- the room (the boards' spacing at 667 x 375); a track wider than the width left (item 188.1) scrolls inside a region
-- that wide, or narrower where its faded ends would cut no tab's words (MoonScrollRules.trackView, one width for every
-- selected tab), which draws the track's fill, line and round caps (TrackCap, HudTracks.frame) while the
-- tabs, bare, scroll in the clip inside its line (TrackWindow, TrackScroll; MoonLayout.scrollTrack's model, the clip's
-- canvas the model's width) with ScrollFade's fades at its ends, so the track never reaches SAVING OFF or the panel's
-- edge, is never cut flat, and each faded end cuts the next tab's words (item 196.1); scrolled to keep the selected tab
-- whole and clear of the fades (MoonScrollRules.trackScroll on that model: its words' widths and spacing, the view
-- inside the line; item 185), again whenever the clip's canvas or window settles. A Content tab's wide room
-- carries the panel's floor width (the wider of HeaderMinWidth and the header, inside the padding), which a data tab
-- fills (MoonTabFit.dataRoom).
-- The edge line has PaneGap clear
-- above and below; the body (in its lane, BodyLane) scrolls only while its box is taller than it, its clip reaching a
-- focus ring's reach past the content box (MoonLayout.bodyEdge); over it, across the content box (BodyCues), the one
-- MOON scroller bar (MoonFade.bar at MoonLayout.barInset, shown while the box runs past the body) and, on a phone, the
-- bottom fade while more lies under it (MoonFade.bottom, ScrollFade: MoonLayout.scrollFade). A section title partly
-- past the body's top or bottom edge shows nothing until it is whole in view (MoonHeadings).
-- Coordinates. The panel's ScreenGui keeps to the core UI's safe insets (ScreenInsets CoreUISafeInsets, as the other edge
-- discs' GUIs); a second, empty ScreenGui (`probe`, ScreenInsets None) spans the whole viewport, so the insets are the
-- two GUIs' areas' difference, read from their frames (never the boards' topbar height). Both GUIs are HudViewport.confine's,
-- so in Studio the areas are Kit.Display.ViewportOverrideAttribute's screen's.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPanel. Mirror of studio/player/client/MoonPanel.luau in the project
-- folder.
local TweenService = game:GetService("TweenService")

local Amount = require("./Amount")
local AmountRules = require("./AmountRules")
local EdgeBox = require("./EdgeBox")
local EdgeDisc = require("./EdgeDisc")
local EdgeSlot = require("./EdgeSlot")
local HudChips = require("./HudChips")
local HudFontMetrics = require("./HudFontMetrics")
local HudIcons = require("./HudIcons")
local HudLines = require("./HudLines")
local HudText = require("./HudText")
local HudTracks = require("./HudTracks")
local HudTypeRules = require("./HudTypeRules")
local HudViewport = require("./HudViewport")
local MoonHudState = require("./MoonHudState")
local MoonFade = require("./MoonFade")
local MoonHeadings = require("./MoonHeadings")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")
local MoonScrollRules = require("./MoonScrollRules")
local MoonTabFit = require("./MoonTabFit")
local MoonTabs = require("./MoonTabs")
local MoonType = require("./MoonType")

type State = MoonHudState.State
type Look = MoonLook.Look
-- the rail as the layout reads it: whether the screen is a phone (EdgeSlot.phone), the cover's holder and the discs
-- standing
type Standing = { phone: boolean, keep: unknown, shown: { [string]: boolean } }

local MoonPanel = {}

export type Panel = {
	gui: ScreenGui,
	probe: ScreenGui,
	disc: EdgeDisc.Disc,
	frame: Frame,
	header: Frame,
	body: ScrollingFrame,
	bodyLayout: UIListLayout,
	tabs: HudTracks.Track,
	tabBoxes: { [string]: Frame },
	watched: { GuiObject },
	held: { RBXScriptConnection },
	setTabs: (tabs: { string }) -> (),
	drawHeader: (state: State, always: string) -> (),
	layout: (player: Player, state: State, sizing: MoonLayout.Sizing, still: boolean) -> boolean,
	contentChanged: (state: State, sizing: MoonLayout.Sizing) -> boolean,
	paintGlass: (transparency: number) -> (),
	setPad: (on: boolean) -> (),
}

-- the header's words: the figure, PROFILE UNAVAILABLE, SAVING OFF and the frames they stand in
type Header = {
	root: Frame,
	left: Frame,
	tabRow: Frame,
	region: Frame,
	cap: Frame,
	window: Frame,
	clip: ScrollingFrame,
	words: Frame,
	caps: { GuiObject },
	figure: TextLabel,
	unavailable: TextLabel,
	saving: Frame,
	savingIcon: GuiObject,
	savingWords: TextLabel,
	across: UIListLayout,
}

local GUI = MoonNames.Gui
local CLASS = MoonNames.Class
local MODE, SIZING = MoonLayout.Mode, MoonLayout.Sizing
local TIER, STRENGTH = MoonType.Tier, MoonType.Strength
local CLEAR = 1
local OVER_BODY = 2 -- the body's cues' ZIndex: over the body beside them
local TAB_PREFIX = "Tab_" -- a tab's word in Kit.MoonPanel: Tab_<name>
local AUTO_X, AUTO_Y, AUTO_XY = Enum.AutomaticSize.X, Enum.AutomaticSize.Y, Enum.AutomaticSize.XY
-- the track clip's readings whose settling scrolls its selected tab into view again
local CLIP_READINGS: { string } = table.freeze({ "AbsoluteCanvasSize", "AbsoluteWindowSize" })

local function screen(name: string, insets: Enum.ScreenInsets, V: any): (ScreenGui, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = insets
	gui.DisplayOrder = V.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- an empty frame over the GUI's whole area: its AbsolutePosition and AbsoluteSize are the area's
	local area = Instance.new("Frame")
	area.Name = GUI.Area
	area.BackgroundTransparency = CLEAR
	area.Size = UDim2.fromScale(1, 1)
	area.Parent = gui
	HudViewport.confine(gui) -- in Studio, Kit.Display.ViewportOverrideAttribute's screen at the top left
	return gui, area
end

local function clear(name: string, size: UDim2, auto: Enum.AutomaticSize): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Size = size
	f.AutomaticSize = auto
	return f
end

local function makeHeader(V: any, look: Look, frame: Frame): Header
	local root = clear(GUI.Header, UDim2.new(1, 0, 0, V.HeaderHeight), Enum.AutomaticSize.None)
	look.padTwo(root, look.panelPad, true)
	look.place(root, frame)
	local left = clear(GUI.HeaderLeft, UDim2.fromScale(0, 1), AUTO_X)
	local across = look.list(left, V.HeaderGap, true)
	across.VerticalAlignment = Enum.VerticalAlignment.Center
	left.Parent = root
	local words = clear(GUI.HeaderWords, UDim2.fromScale(0, 1), AUTO_X)
	words.LayoutOrder = 1
	-- the figure, or PROFILE UNAVAILABLE in its place (one shows at a time)
	look.list(words, 0, true).VerticalAlignment = Enum.VerticalAlignment.Center
	words.Parent = left
	-- the tab track's row: LB, the track, RB (the caps shown on a gamepad)
	local tabRow = clear(GUI.TabRow, UDim2.fromScale(0, 1), AUTO_X)
	tabRow.LayoutOrder = 2
	look.list(tabRow, look.rowGap, true).VerticalAlignment = Enum.VerticalAlignment.Center
	local caps: { GuiObject } = {}
	for i, cap in { V.TabBackCap, V.TabNextCap } do
		local key = HudChips.key(tabRow, cap).root
		key.LayoutOrder = 2 * i - 1
		key.Visible = false
		table.insert(caps, key)
	end
	-- the track's region between the caps: the track itself (unclipped, its focus rings free) while it fits; a
	-- compact track wider than the room MoonLayout.headerFit leaves it scrolls: the region that room wide, its `cap`
	-- the track's fill, line and round caps (HudTracks.frame), and the bare track in `clip` inside the line (`window`),
	-- with the strip's fades at its ends (MoonFade.ends), so no edge of the track is ever cut flat (the PhoneStats and
	-- PhoneGoals worst cases)
	local region = clear(GUI.TrackRegion, UDim2.fromScale(0, 1), AUTO_X)
	region.LayoutOrder = 2
	region.Parent = tabRow
	-- the cap and window are sized by Scale only while the track scrolls (setRegion): never Scale in an automatic size
	local cap = clear(GUI.TrackCap, UDim2.new(), Enum.AutomaticSize.None)
	HudTracks.frame(cap, V.CompactTrackLine)
	cap.Visible = false
	cap.Parent = region
	local window = clear(GUI.TrackWindow, UDim2.new(), Enum.AutomaticSize.None)
	window.Visible = false
	window.Parent = region
	local clip = Instance.new("ScrollingFrame")
	clip.Name = GUI.TrackScroll
	clip.BackgroundTransparency = CLEAR
	clip.BorderSizePixel = 0
	clip.Size = UDim2.fromScale(1, 1)
	clip.CanvasSize = UDim2.new() -- the track's model width while it scrolls (fitHeader), never the engine's own
	clip.ScrollingDirection = Enum.ScrollingDirection.X
	clip.ScrollBarThickness = 0
	clip.Parent = window
	tabRow.Parent = left
	local figure = look.text(nil, TIER.Figure, "")
	figure.LayoutOrder = 1
	figure.Parent = words
	-- PROFILE UNAVAILABLE stands in the figure's place, so the header keeps its height when State arrives
	local unavailable = look.text(nil, TIER.Title, "", { strength = STRENGTH.Dim })
	unavailable.LayoutOrder = 2
	unavailable.Parent = words
	-- SAVING OFF at the right end: the boards' small Tag, the warn icon before its words (PhoneStats, PhoneGoals)
	local saving = clear(GUI.SavingOff, UDim2.fromScale(0, 1), AUTO_X)
	saving.AnchorPoint = Vector2.new(1, 0)
	saving.Position = UDim2.fromScale(1, 0)
	saving.Visible = false
	look.list(saving, 0, true).VerticalAlignment = Enum.VerticalAlignment.Center
	local tag = HudChips.tag(saving, V.SavingOff, { icon = HudIcons.Name.warn })
	local savingIcon: GuiObject = assert(tag.icon, "MoonPanel: SAVING OFF's tag drew no icon")
	local savingWords = tag.label
	saving.Parent = root
	return {
		root = root,
		left = left,
		tabRow = tabRow,
		region = region,
		cap = cap,
		window = window,
		clip = clip,
		words = words,
		caps = caps,
		figure = figure,
		unavailable = unavailable,
		saving = saving,
		savingIcon = savingIcon,
		savingWords = savingWords,
		across = across,
	}
end

-- the tab track's words' widths, px: each tab's word at the track's Label size (Kit.Display.LabelTextSize) in the HUD
-- face's measured advances (HudFontMetrics), the one model the drawn tabs and the compact header's fit both read
local function trackTexts(V: any, D: any, tabs: { string }): { number }
	local texts: { number } = {}
	for i, name in tabs do
		-- the house's whole-px box (HudTypeRules.box): each tab's word box holds its text, and the drawn track is this
		-- model
		texts[i] = HudTypeRules.box(HudText.upper(V[TAB_PREFIX .. name]), D.LabelTextSize, HudFontMetrics.width)
	end
	return texts
end

-- the tab track: the tabs' words in Kit's order, spaced for the mode (MoonLayout.trackSpacing), each tab its words'
-- model width (trackTexts) and padX each side, `bare` (no fill or line of its own) while it scrolls inside its region's
-- cap; a tap on a tab not chosen names its tab to onTab; in `row`, the track's region (or its clip)
local function makeTrack(
	V: any,
	D: any,
	look: Look,
	row: GuiObject,
	tabs: { string },
	spacing: MoonLayout.TrackSpacing,
	bare: boolean,
	onTab: (name: string) -> ()
): HudTracks.Track
	local labels: { string } = {}
	for i, name in tabs do
		labels[i] = V[TAB_PREFIX .. name]
	end
	local track = look.track(nil, labels, {
		widths = trackTexts(V, D, tabs),
		padX = spacing.padX,
		padding = spacing.padding,
		gap = spacing.gap,
		line = spacing.line,
		bare = bare,
		onSelect = function(index: number)
			onTab(tabs[index])
		end,
	})
	track.root.LayoutOrder = 2
	track.root.Parent = row
	return track
end

local function makeFrame(V: any, look: Look, gui: ScreenGui): (Frame, UIScale, UIStroke)
	local frame = Instance.new("Frame")
	frame.Name = GUI.Panel
	frame.Size = UDim2.fromOffset(V.PanelWidthMax, V.PanelHeightFull)
	frame.Visible = false
	frame.Active = true -- the plate sinks input: a press or hover on it never reaches the hand or a tool behind it
	local edge = HudText.plate(frame, HudText.PlateRole.Panel)
	look.corner(frame, look.cardCorner)
	look.padTwo(frame, look.panelPad) -- its sides' PanelPadding is the header's, the edge line's and the body's own
	look.list(frame, 0)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	frame.Parent = gui
	return frame, scale, edge
end

-- the edge line under the header, PaneGap clear above and below
local function makeRule(V: any, look: Look, frame: Frame): (Frame, Frame)
	local row = look.row(frame, 2 * V.PaneGap)
	look.padTwo(row, look.panelPad, true)
	local line = HudLines.rule(nil)
	line.AnchorPoint = Vector2.new(0, 0.5)
	line.Position = UDim2.fromScale(0, 0.5)
	line.Parent = row
	return row, line
end

-- the body's lane (a row of the panel's list): the body (the ScrollingFrame, the panel's width less bodyEdge's short),
-- and over it, across its content box (`cues`, sized by the layout's inset), the scroll cues: the bar (MoonFade.bar at
-- MoonLayout.barInset) and the phone's bottom fade (MoonFade.bottom in `fadeBox`, shown on a phone: MoonLayout.scrollFade)
type BodyParts = { lane: Frame, cues: Frame, fadeBox: Frame, held: { RBXScriptConnection } }

local function makeBody(
	V: any,
	D: any,
	look: Look,
	frame: Frame,
	tabs: { string }
): (ScrollingFrame, UIListLayout, { [string]: Frame }, BodyParts)
	local lane = clear(GUI.BodyLane, UDim2.fromScale(1, 0), Enum.AutomaticSize.None)
	look.place(lane, frame)
	local body = Instance.new("ScrollingFrame")
	body.Name = GUI.Body
	body.BackgroundTransparency = CLEAR
	body.BorderSizePixel = 0
	body.Size = UDim2.fromScale(1, 1)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = AUTO_Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 0 -- its bar is the cues' (MoonFade.bar), never the engine's
	body.Parent = lane
	look.padTwo(body, look.panelPad, true)
	local cues = clear(GUI.BodyCues, UDim2.fromScale(1, 1), Enum.AutomaticSize.None)
	cues.ZIndex = OVER_BODY
	cues.Interactable = false -- the body under it keeps every press and scroll
	cues.Parent = lane
	local fadeBox = clear(GUI.BodyFade, UDim2.fromScale(1, 1), Enum.AutomaticSize.None)
	fadeBox.Visible = false
	fadeBox.Parent = cues
	local held = MoonFade.bottom(fadeBox, body, V.ScrollFade, 0, D)
	for _, c in MoonFade.bar(cues, body, MoonLayout.barInset(D), 0) do
		table.insert(held, c)
	end
	local bodyLayout = look.list(body, 0)
	local boxes: { [string]: Frame } = {}
	for _, name in tabs do
		local b = look.box(body, 0)
		b.Name = name
		b.Visible = false
		boxes[name] = b
	end
	return body, bodyLayout, boxes, { lane = lane, cues = cues, fadeBox = fadeBox, held = held }
end

-- a box shaped for its tab's sizing: Full the body's size, fixed (its lanes fill it, so the body never scrolls past
-- them), Pane the body's width, Content from a floor across (the header's width) and down; compact boxes take the
-- body's width whatever the sizing
local function shapeBox(box: Frame, sizing: MoonLayout.Sizing, compact: boolean, floorW: number, bodyH: number)
	local size, auto
	if sizing == SIZING.Content and not compact then
		size, auto = UDim2.fromOffset(floorW, 0), AUTO_XY
	elseif sizing == SIZING.Full then
		size, auto = UDim2.new(1, 0, 0, bodyH), Enum.AutomaticSize.None
	else
		size, auto = UDim2.fromScale(1, 0), AUTO_Y
	end
	if box.Size ~= size then
		box.Size = size
	end
	if box.AutomaticSize ~= auto then
		box.AutomaticSize = auto
	end
end

-- the safe insets: the panel GUI's area inside the probe's (the whole viewport), device px
local function insetsOf(area: Frame, whole: Frame): MoonLayout.Insets
	local a, b = area.AbsolutePosition, whole.AbsolutePosition
	local aEnd, bEnd = a + area.AbsoluteSize, b + whole.AbsoluteSize
	return { top = a.Y - b.Y, left = a.X - b.X, right = bEnd.X - aEnd.X, bottom = bEnd.Y - aEnd.Y }
end

function MoonPanel.new(
	V: any,
	D: any,
	look: Look,
	order: { string },
	initial: { string },
	onTab: (name: string) -> ()
): Panel
	local tabs = initial
	local gui, area = screen(GUI.DalbitMoon, Enum.ScreenInsets.CoreUISafeInsets, V)
	local probe, whole = screen(GUI.DalbitMoonScreen, Enum.ScreenInsets.None, V)
	local disc = EdgeDisc.new(nil, { name = V.EdgeSelf, icon = HudIcons.Name.moon, label = V.ButtonText })
	disc.root.AnchorPoint = Vector2.new(1, 0.5)
	disc.root.Parent = gui
	local frame, scale, ring = makeFrame(V, look, gui)
	local header = makeHeader(V, look, frame)
	-- the spacing the track was made with: its mode's (MoonLayout.trackSpacing), its tabs' padding as the compact
	-- header's room allows (MoonLayout.headerFit)
	-- the track scrolls, bare, in its region's clip (compact, wider than MoonLayout.headerFit's region)
	local scrolling = false
	local function trackParent(): GuiObject
		return if scrolling then header.clip else header.region
	end
	-- the fades at the scrolling track's ends, inside its cap's line, for the panel's life (the clip's Destroy ends them)
	local fades = MoonFade.ends(header.window, header.clip, V.ScrollFade, 0, D)
	local spacing: MoonLayout.TrackSpacing = MoonLayout.trackSpacing(MODE.Wide, V, D)
	local track = makeTrack(V, D, look, trackParent(), tabs, spacing, scrolling, onTab)
	local drawn: MoonRules.Track? = nil -- the track's tabs as last drawn (drawHeader), put back on a track made anew
	-- the scrolling track's model as last fitted (fitHeader): its words' widths, spacing and the view's width
	local model: { texts: { number }, spacing: MoonLayout.TrackSpacing, view: number }? = nil
	local rule, ruleLine = makeRule(V, look, frame)
	local body, bodyLayout, tabBoxes, bodyParts = makeBody(V, D, look, frame, order)
	-- the body's scroll cues (its bar, a phone's bottom fade) on the body's own readings, so a tab drawn after the
	-- layout gets them too
	table.move(bodyParts.held, 1, #bodyParts.held, #fades + 1, fades)
	-- a section title partly past the body's top or bottom shows nothing (MoonHeadings), for the body's life
	table.insert(fades, body.Destroying:Connect(MoonHeadings.watch(body)))
	local resize = TweenInfo.new(V.ResizeSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local target: Vector2? = nil -- the panel's size as last laid out (its own px)
	local laidFor: { mode: MoonLayout.Mode?, screen: Vector2 } = { mode = nil, screen = Vector2.zero }
	local measured = Vector2.zero -- the shown box's size as last laid out, in the panel's px
	-- a fit tab's room and content size as last laid out (MoonTabs' fit), so a change of its model calls for a layout
	local fitted: { room: MoonTabFit.Room, size: Vector2 }? = nil
	local tween: Tween? = nil
	local spacedFor: MoonLayout.Mode? = nil -- the mode the padding and gaps were last set for
	local pad = look.panelPad -- the panel's content inset now (MoonLayout.inset)
	local bodyShort = 0 -- how far the body's frame stops short of the panel's right (MoonLayout.bodyEdge)

	local p = {
		gui = gui,
		probe = probe,
		disc = disc,
		frame = frame,
		header = header.root,
		body = body,
		bodyLayout = bodyLayout,
		tabs = track,
		tabBoxes = tabBoxes,
		watched = { area, whole, header.left, header.saving },
		held = fades,
	} :: Panel

	-- the track's tabs as `t` says: the shown one chosen, an unavailable one Disabled with no input, each tab's box
	-- visible while shown
	-- a scrolling track scrolled to show its selected tab whole, clear of the fades, its faded ends cutting a tab's words
	-- (MoonScrollRules.trackScroll), from the track's model, never its drawn readings
	local function showSelected()
		local t, m = drawn, model
		local selected = if t ~= nil then t.selected else nil
		if not scrolling or selected == nil or m == nil or m.texts[selected] == nil then
			return
		end
		local sp, clip = m.spacing, header.clip
		local x = MoonScrollRules.trackScroll(
			clip.CanvasPosition.X,
			m.texts,
			D.TargetHeight,
			sp,
			sp.padX,
			selected,
			m.view,
			V.ScrollFade
		)
		if x ~= clip.CanvasPosition.X then
			clip.CanvasPosition = Vector2.new(x, 0)
		end
	end
	for _, prop in CLIP_READINGS do
		table.insert(fades, header.clip:GetPropertyChangedSignal(prop):Connect(showSelected))
	end

	local function paintTrack(t: MoonRules.Track)
		HudTracks.pick(track, t.selected)
		for i, name in t.names do
			-- an unavailable tab takes no input and reads Disabled (the pick above painted the rest)
			track.buttons[i].Interactable = t.enabled[i]
			if not t.enabled[i] then
				HudText.role(track.texts[i], HudText.Role.Disabled)
			end
			tabBoxes[name].Visible = i == t.selected
		end
		showSelected()
	end

	-- the track made anew with `with`, its tabs as last drawn
	local function remake(with: MoonLayout.TrackSpacing)
		spacing = with
		track.root:Destroy()
		track = makeTrack(V, D, look, trackParent(), tabs, spacing, scrolling, onTab)
		p.tabs = track
		local t = drawn
		if t ~= nil and #t.names == #tabs then
			paintTrack(t)
		end
	end

	function p.setTabs(names: { string })
		if table.concat(names, ",") == table.concat(tabs, ",") then
			return
		end
		tabs = names
		drawn = nil -- the caller draws the header for the new tabs
		remake(spacing)
	end

	-- the padding and gaps for the mode (the phone and Tablet boards' tighter frame, CompactChrome: CompactPadding
	-- inside the RingWidth edge at the top, bottom and sides, MoonLayout.inset; the header CompactHeaderHeight, one
	-- RowGap and no edge line under it, CompactHeaderGap before the track, the track
	-- made anew with the mode's spacing), set again only when the mode changes; the caller draws the header after
	local function space(mode: MoonLayout.Mode)
		if spacedFor == mode then
			return
		end
		spacedFor = mode
		local compact = mode == MODE.Compact
		pad = MoonLayout.inset(mode, V, D)
		local px = UDim.new(0, pad)
		local edge = frame:FindFirstChildOfClass(CLASS.UIPadding) :: UIPadding?
		if edge ~= nil then
			edge.PaddingTop, edge.PaddingBottom = px, px
		end
		-- compact, the ring inside the panel's rect (the boards' border): the rect stands flush with the safe insets, so a
		-- ring outside it would fall into the topbar's band and be cut; wide, outside its frame, ScreenMargin clear
		ring.BorderStrokePosition = if compact then Enum.BorderStrokePosition.Inner else Enum.BorderStrokePosition.Outer
		header.root.Size = UDim2.new(1, 0, 0, if compact then V.CompactHeaderHeight else V.HeaderHeight)
		rule.Size = UDim2.new(1, 0, 0, if compact then look.rowGap else 2 * V.PaneGap)
		ruleLine.Visible = not compact
		local rows: { GuiObject } = { header.root, rule, body }
		-- the body's cues across its content box
		bodyParts.cues.Position = UDim2.fromOffset(pad, 0)
		bodyParts.cues.Size = UDim2.new(1, -2 * pad, 1, 0)
		for _, row in rows do
			local inner = row:FindFirstChildOfClass(CLASS.UIPadding) :: UIPadding?
			if inner ~= nil then
				inner.PaddingLeft, inner.PaddingRight = px, px
			end
		end
		-- the body's frame stops short of the panel's right and pads its content the rest (MoonLayout.bodyEdge)
		local short, strip = MoonLayout.bodyEdge(pad, D.ButtonFocusGap + D.RingWidth)
		bodyShort = short
		local inner = body:FindFirstChildOfClass(CLASS.UIPadding) :: UIPadding?
		if inner ~= nil then
			inner.PaddingRight = UDim.new(0, strip)
		end
		header.across.Padding = UDim.new(0, if compact then V.CompactHeaderGap else V.HeaderGap)
		remake(MoonLayout.trackSpacing(mode, V, D))
	end

	-- the balance (or PROFILE UNAVAILABLE) at the mode's figure size, on the tab track's centre line
	local function drawWords(state: State)
		local h = MoonRules.header(state.view, V)
		local compact = state.mode == MODE.Compact
		HudText.scale(header.figure, if compact then MoonType.figureScale(D, V) else 1)
		header.figure.Visible = state.view ~= nil
		header.unavailable.Visible = h.unavailable ~= nil
		if state.view ~= nil then
			-- the balance, a MOON amount: the coin, then the figure (no MOON word: the boards' header)
			local figure = MoonLayout.figure(state.view.balance, V)
			Amount.into(header.figure, AmountRules.amount(figure, figure), MoonType.look(TIER.Figure))
		end
		if h.unavailable ~= nil then
			HudText.text(header.unavailable, h.unavailable)
		end
		header.saving.Visible = h.savingOff ~= nil
	end

	function p.drawHeader(state: State, always: string)
		drawWords(state)
		local t = MoonRules.track(state.chosen, tabs, state.view ~= nil, always, V)
		state.shown = if t.selected ~= nil then t.names[t.selected] else nil
		drawn = t
		paintTrack(t)
	end

	-- the track's region: the track itself (nil), or `width` px with its cap (a `line` px line) and the bare track
	-- scrolling in the clip inside that line; the track made anew when it turns bare or back
	local function setRegion(width: number?, line: number)
		local now = width ~= nil
		local region = header.region
		local auto = if now then Enum.AutomaticSize.None else AUTO_X
		local size = UDim2.new(0, if width ~= nil then width else 0, 1, 0)
		if region.AutomaticSize ~= auto then
			region.AutomaticSize = auto
		end
		if region.Size ~= size then
			region.Size = size
		end
		if now ~= scrolling then
			scrolling = now
			header.cap.Visible, header.window.Visible = now, now
			header.cap.Size = if now then UDim2.fromScale(1, 1) else UDim2.new()
			header.window.Position = UDim2.fromOffset(line, line)
			header.window.Size = if now then UDim2.new(1, -2 * line, 1, -2 * line) else UDim2.new()
			remake(spacing)
		end
		showSelected()
	end

	-- a text's width as last measured: SAVING OFF's words read 0 until the engine lays them out
	local measuredW: { [string]: number } = {}
	local function widthOf(key: string, label: GuiObject): number
		local w = label.AbsoluteSize.X
		if w > 0 and label.Visible then
			measuredW[key] = w
		end
		return if measuredW[key] ~= nil then measuredW[key] else w
	end

	-- the header's regions for the mode: compact, MoonLayout.headerFit across the panel's content width w (the track's
	-- region the room SAVING OFF's slot leaves; a track wider than it scrolls there in its cap, MoonLayout.scrollTrack's
	-- model); wide, the track as wide as itself
	local function fitHeader(compact: boolean, w: number)
		local compactSpacing = MoonLayout.trackSpacing(MODE.Compact, V, D)
		if not compact then
			model = nil
			setRegion(nil, compactSpacing.line)
			return
		end
		local texts = trackTexts(V, D, tabs)
		local words = header.words.AbsoluteSize.X
		for _, cap in header.caps do
			if cap.Visible then
				words += cap.AbsoluteSize.X + look.rowGap
			end
		end
		local saving: MoonLayout.SavingParts? = nil
		if header.saving.Visible then
			-- the tag with its icon alone, then TightGap and its words
			local icon = header.savingIcon.AbsoluteSize.X + 2 * D.TagPaddingX
			saving = { icon = icon, words = widthOf(V.SavingOff, header.savingWords), gap = D.TightGap }
		end
		local fit = MoonLayout.headerFit({
			room = w,
			words = words,
			gap = V.CompactHeaderGap,
			texts = texts,
			height = D.TargetHeight,
			spacing = compactSpacing,
			saving = saving,
		})
		if not fit.scrolls then
			model = nil
			setRegion(nil, compactSpacing.line)
			return
		end
		-- the region the room left, or less where its faded ends would cut no tab's words (MoonScrollRules.trackView: one
		-- width whichever tab is selected); the clip's canvas the model's width, so every tab scrolls into reach
		local bare, room = MoonLayout.scrollTrack(compactSpacing, fit.track)
		local view = MoonScrollRules.trackView(texts, D.TargetHeight, bare, bare.padX, room, V.ScrollFade)
		model = { texts = texts, spacing = bare, view = view }
		local canvas = UDim2.fromOffset(MoonLayout.trackWidth(texts, D.TargetHeight, bare, bare.padX), 0)
		if header.clip.CanvasSize ~= canvas then
			header.clip.CanvasSize = canvas
		end
		setRegion(view + 2 * compactSpacing.line, compactSpacing.line)
	end

	-- the header's own width across, in the panel's px (the balance, the track; SAVING OFF while it shows)
	local function headerWidth(px: number): number
		local w = header.left.AbsoluteSize.X / px
		if header.saving.Visible then
			w += V.HeaderGap + header.saving.AbsoluteSize.X / px
		end
		return w + 2 * pad
	end

	local function boxSize(state: State): Vector2
		local box = if state.shown ~= nil then tabBoxes[state.shown] else nil
		return if box ~= nil then box.AbsoluteSize / state.p else Vector2.zero
	end

	function p.contentChanged(state: State, sizing: MoonLayout.Sizing): boolean
		if sizing == SIZING.Full or (state.mode == MODE.Compact and sizing ~= SIZING.Content) then
			return false
		end
		local fit = if state.shown ~= nil then MoonTabs.fit(state.shown) else nil
		local last = fitted
		if sizing == SIZING.Content and fit ~= nil and last ~= nil then
			local f = fit(last.room)
			return f ~= nil and (math.abs(f.width - last.size.X) >= 1 or math.abs(f.height - last.size.Y) >= 1)
		end
		local now = boxSize(state)
		return math.abs(now.Y - measured.Y) >= 1 or (sizing == SIZING.Content and math.abs(now.X - measured.X) >= 1)
	end

	-- a Content tab's content size from its model (MoonTabs' fit) for the body's room, in the panel's px; nil when the
	-- tab has no fit or no model yet, so its box is measured
	local function fitContent(state: State, sizing: MoonLayout.Sizing, room: MoonTabFit.Room): Vector2?
		fitted = nil
		local fit = if state.shown ~= nil and sizing == SIZING.Content then MoonTabs.fit(state.shown) else nil
		if fit == nil then
			return nil
		end
		local f = fit(room)
		if f == nil then
			return nil
		end
		local size = Vector2.new(f.width, f.height)
		fitted = { room = room, size = size }
		return size
	end

	-- the frame at its size: at once when still, on the first layout, or when the mode or screen changed; else tweened
	local function sizeTo(w: number, h: number, still: boolean, mode: MoonLayout.Mode, screenSize: Vector2)
		local size = Vector2.new(w, h)
		local jump = still or target == nil or laidFor.mode ~= mode or laidFor.screen ~= screenSize
		laidFor.mode, laidFor.screen = mode, screenSize
		if target == size then
			return
		end
		target = size
		if tween ~= nil then
			tween:Cancel()
			tween = nil
		end
		if jump then
			frame.Size = UDim2.fromOffset(w, h)
		else
			local t = TweenService:Create(frame, resize, { Size = UDim2.fromOffset(w, h) })
			tween = t
			t:Play()
		end
	end

	-- the wide panel's place and size (its own px under UIScale p), and the compact one's (UIScale 1)
	local function wideRect(state: State, sizing: MoonLayout.Sizing, view: Vector2, insets: MoonLayout.Insets)
		local px, s = MoonLayout.panelScale(view.X, view.Y, V, V)
		local room = {
			width = MoonLayout.panelWidth(view.X, view.Y, V, V),
			height = MoonLayout.fullHeight(view.Y - insets.bottom, insets.top, px, V, V),
		}
		state.p = px
		local floorW = math.max(V.HeaderMinWidth, headerWidth(px)) - 2 * look.panelPad
		if state.shown ~= nil then
			shapeBox(tabBoxes[state.shown], sizing, false, floorW, room.height - V.PanelChrome)
		end
		measured = boxSize(state)
		local bodyRoom = MoonTabFit.room(MODE.Wide, room.width - 2 * look.panelPad, room.height - V.PanelChrome, floorW)
		local modelled = fitContent(state, sizing, bodyRoom)
		local size: Vector2 = if modelled ~= nil then modelled else measured
		local content = { width = size.X + 2 * look.panelPad, height = size.Y + V.PanelChrome }
		local w, h = MoonLayout.tabSize(sizing, content, headerWidth(px), room, V)
		local x, y = MoonLayout.wideOrigin(insets, s, V)
		return x, y, w, h, room.width
	end

	local function compactRect(state: State, insets: MoonLayout.Insets, s: number, jumpTop: number?, standing: Standing)
		local _, count = EdgeSlot.index(D.EdgeButtons, V.EdgeSelf, standing.shown)
		local screenSize = area.AbsoluteSize
		local phone = standing.phone
		local column = MoonLayout.discColumn(screenSize.X, screenSize.Y, s, count, V, jumpTop, insets.right, phone)
		column = { left = column.left + insets.left, gap = column.gap }
		local rect = MoonLayout.compact(whole.AbsoluteSize.Y, insets, column, V)
		state.p = 1
		measured = Vector2.zero
		return rect.x, rect.y, rect.width, rect.height
	end

	-- the discs standing on the rail: on a phone while the panel is open its cover (Kit.Display.EdgeCoverAttribute, set
	-- here by EdgeSlot.cover) leaves the MOON disc alone (EdgeSlot.standing; item 186.1), else every disc present
	local function standingOf(player: Player, state: State, view: Vector2): Standing
		local phone = EdgeSlot.phone(view.X, view.Y, D.PhoneShortSide)
		EdgeSlot.cover(player, D.EdgeCoverAttribute, V.EdgeSelf, phone and state.open)
		local keep = player:GetAttribute(D.EdgeCoverAttribute)
		local shown = EdgeSlot.standing(D.EdgeButtons, V.EdgeSelf, EdgeSlot.shown(player, D.EdgePresence), keep)
		return { phone = phone, keep = keep, shown = shown }
	end

	-- the disc at its edge slot among the discs standing (on touch over the jump button's top, jumpTop; flush to the
	-- safe inset at the right, safeRight, or ScreenMargin in); false when it has none
	local function placeDisc(s: number, jumpTop: number?, safeRight: number, standing: Standing): boolean
		local screenSize = area.AbsoluteSize
		local slot = EdgeSlot.place(D.EdgeButtons, V.EdgeSelf, standing.shown, screenSize.Y, s, V, jumpTop, safeRight)
		disc.root.Visible = slot ~= nil and EdgeSlot.shows(V.EdgeSelf, standing.keep)
		if slot == nil then
			return false
		end
		disc.root.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
		disc.root.Size = UDim2.fromOffset(slot.size, slot.size) -- screen px: EdgeDisc scales its drawing to it
		return true
	end

	function p.layout(player: Player, state: State, sizing: MoonLayout.Sizing, still: boolean): boolean
		local view = whole.AbsoluteSize
		local insets = insetsOf(area, whole)
		local s = MoonLayout.hudScale(view.Y, V)
		state.hudScale, state.topInset = s, insets.top
		local jump = EdgeBox.read(player, D.EdgeJumpAttribute, area.AbsolutePosition)
		local jumpTop = if jump ~= nil then jump.y else nil
		local standing = standingOf(player, state, view)
		state.phone = standing.phone
		if not placeDisc(s, jumpTop, insets.right, standing) then
			return false
		end
		local mode: MoonLayout.Mode = MoonLayout.mode(view.X, view.Y, V, V)
		state.mode = mode
		space(mode)
		local chrome = if mode == MODE.Compact then V.CompactChrome else V.PanelChrome
		local x, y, w, h
		if mode == MODE.Wide then
			local widest
			fitHeader(false, 0)
			x, y, w, h, widest = wideRect(state, sizing, view, insets)
			state.roomH = 0
			state.lanes = MoonLayout.columns(widest, V)
		else
			x, y, w, h = compactRect(state, insets, s, jumpTop, standing)
			state.roomH = math.max(0, h - chrome)
			fitHeader(true, w - 2 * pad)
			state.lanes = MoonLayout.columns(w, V)
			if state.shown ~= nil then
				shapeBox(tabBoxes[state.shown], sizing, true, 0, h - chrome)
				-- a content tab's compact panel is as tall as its content (BC-MOON-6), never past the room
				measured = boxSize(state)
				local bodyRoom = MoonTabFit.room(MODE.Compact, w - 2 * pad, h - chrome, nil, standing.phone)
				local size = fitContent(state, sizing, bodyRoom)
				h = MoonLayout.compactHeight(sizing, if size ~= nil then size.Y else measured.Y, h, chrome)
			end
		end
		state.panelW, state.bodyH = w, math.max(0, h - chrome)
		frame.Position = UDim2.fromOffset(x - insets.left, y - insets.top)
		scale.Scale = state.p
		sizeTo(w, h, still, mode, view)
		bodyParts.lane.Size = UDim2.new(1, 0, 0, state.bodyH)
		body.Size = UDim2.new(1, -bodyShort, 1, 0)
		-- a phone's scrollers fade at their bottom while more lies under them (MoonLayout.scrollFade)
		bodyParts.fadeBox.Visible = MoonLayout.scrollFade(standing.phone, V) ~= nil
		return true
	end

	function p.paintGlass(transparency: number)
		frame.BackgroundTransparency = transparency
	end

	function p.setPad(on: boolean)
		for _, cap in header.caps do
			cap.Visible = on
		end
	end

	return p
end

return table.freeze(MoonPanel)
