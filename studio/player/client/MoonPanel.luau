--!strict
-- The MOON panel's shell (README section 30): the ScreenGui, the MOON disc, the panel beside it with its header (MOON
-- and the big figure at TitleTextSize on one baseline, the Label-size words lifted by MoonRules.baselineLift on
-- Kit.Display.HudFontDescent, or PROFILE UNAVAILABLE in the figure's place: MoonRules.header;
-- the warn icon at the row's right end while saving is off: look.warn; the tab track, HudTracks.tabs), the edge line
-- and the scrolling body with one box per tab; and their layout on the screen. MoonHud makes it once with new() and
-- draws the tabs into its boxes.
--   MoonPanel.new(V, D, look, order, tabs, onTab) -> Panel
--                                                V Kit.MoonPanel and D Kit.Display read by name; order Kit.MoonPanel.Tabs
--                                                (a box for each); tabs the registered ones (MoonTabs.names) the track
--                                                starts with; onTab(name) on a tap on a selectable tab not shown
--   panel.setTabs(tabs)                          the track anew for these tabs (a registration changed them); nothing when
--                                                they are the ones shown
--   panel.drawHeader(state, always)              the header from the state (MoonHudState): the figure, the warn icon,
--                                                the tab track (MoonRules.track; the tab shown written to state.shown):
--                                                the profile tabs unavailable until a State arrives, the shown one
--                                                selected, each tab's box visible while shown
--   panel.layout(player, s) -> boolean           the disc at its edge slot (EdgeSlot.place among the discs present)
--                                                and the panel beside it at HUD scale s (SettingsRules.panel), the
--                                                body's scroll bar only while the screen cuts it short; false when
--                                                the disc has no slot (hidden)
--   panel.left(state) -> number?                 the open panel's left edge in screen px; nil while closed
-- The disc is an EdgeDisc (the moon icon, MOON its hover label; MoonRing lights it and sets its motion), sized in
-- screen px from EdgeSlot.place (its GUI has no UIScale); the panel is one glass plate (the Panel plate role, CornerRadius), PanelPadding at its top and
-- bottom and inside the header's, the edge line's and the body's sides, so the body's scroll bar rides in that lane.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPanel. Mirror of studio/player/client/MoonPanel.luau in the project
-- folder.
local EdgeDisc = require("./EdgeDisc")
local EdgeSlot = require("./EdgeSlot")
local HudIcons = require("./HudIcons")
local HudText = require("./HudText")
local HudTracks = require("./HudTracks")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")
local SettingsRules = require("./SettingsRules")

type State = MoonHudState.State
type Look = MoonLook.Look

local MoonPanel = {}

export type Panel = {
	gui: ScreenGui,
	disc: EdgeDisc.Disc,
	frame: Frame,
	header: Frame,
	body: ScrollingFrame,
	bodyLayout: UIListLayout,
	tabs: HudTracks.Tabs,
	tabBoxes: { [string]: Frame },
	setTabs: (tabs: { string }) -> (),
	drawHeader: (state: State, always: string) -> (),
	layout: (player: Player, s: number) -> boolean,
	left: (state: State) -> number?,
}

local LEFT = Enum.TextXAlignment.Left
local ROLE, SIZE = HudText.Role, HudText.Size
local GUI = MoonNames.Gui

local function makeGui(V: any): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = GUI.DalbitMoon
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge discs' GUIs
	gui.DisplayOrder = V.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return gui
end

local function makeDisc(V: any, gui: ScreenGui): EdgeDisc.Disc
	local disc = EdgeDisc.new(nil, { name = V.EdgeSelf, icon = HudIcons.Name.moon, label = V.ButtonText })
	disc.root.AnchorPoint = Vector2.new(1, 0.5)
	disc.root.Parent = gui
	return disc
end

local function makeFrame(V: any, look: Look, gui: ScreenGui): (Frame, UIScale)
	local frame = Instance.new("Frame")
	frame.Name = GUI.Panel
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.Size = UDim2.fromOffset(V.PanelWidth, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Visible = false
	frame.Active = true -- the plate sinks input: a press or hover on it never reaches the hand or a tool behind it
	HudText.plate(frame, HudText.PlateRole.Panel)
	look.corner(frame, look.cardCorner)
	look.padTwo(frame, look.panelPad) -- its sides' PanelPadding is the header's, the edge line's and the body's own
	look.list(frame, 0)
	frame.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	return frame, scale
end

local function makeBody(
	D: any,
	look: Look,
	frame: Frame,
	tabs: { string }
): (ScrollingFrame, UIListLayout, { [string]: Frame })
	local body = Instance.new("ScrollingFrame")
	body.Name = GUI.Body
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Size = UDim2.fromScale(1, 0)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 0 -- RingWidth only while the screen cuts the panel short (layout)
	body.ScrollBarImageColor3 = D.RingRest
	body.ScrollBarImageTransparency = D.RingRestTransparency
	look.place(body, frame)
	look.padTwo(body, look.panelPad, true)
	local bodyLayout = look.list(body, 0)
	local boxes: { [string]: Frame } = {}
	for _, name in tabs do
		local b = look.box(body, 0)
		b.Name = name
		b.Visible = false
		boxes[name] = b
	end
	return body, bodyLayout, boxes
end

-- the tab track: the tabs' words in Kit's order; a tap on a selectable tab not shown names its tab to onTab
local function makeTabs(
	V: any,
	look: Look,
	header: Frame,
	tabs: { string },
	onTab: (name: string) -> ()
): HudTracks.Tabs
	local labels: { string } = {}
	for i, name in tabs do
		labels[i] = V["Tab_" .. name]
	end
	local track = HudTracks.tabs(nil, {
		labels = labels,
		onSelect = function(index: number)
			onTab(tabs[index])
		end,
	})
	look.place(track.root, header)
	return track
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
	local gui = makeGui(V)
	local disc = makeDisc(V, gui)
	local frame, scale = makeFrame(V, look, gui)

	-- the header: MOON and the big figure (or PROFILE UNAVAILABLE) on one baseline, the warn mark, the tab track
	local header = look.box(frame, look.rowGap)
	local totalRow = look.row(header, V.TitleTextSize)
	local words = Instance.new("Frame")
	words.BackgroundTransparency = 1
	words.Size = UDim2.fromScale(1, 1)
	look.list(words, look.sectionGap, true).VerticalAlignment = Enum.VerticalAlignment.Bottom
	words.Parent = totalRow
	-- the Label-size words' lift onto the figure's baseline (each bottom-aligned stands its size's descent over the foot)
	local labelLift = MoonRules.baselineLift(D.HudFontDescent, V.TitleTextSize, V.LabelTextSize)
	local function word(size: string, role: string, lift: number): TextLabel
		local t = HudText.new("TextLabel", nil, { text = "", size = size, role = role }) :: TextLabel
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Size = UDim2.fromScale(0, 1)
		t.TextXAlignment = LEFT
		t.TextYAlignment = Enum.TextYAlignment.Bottom
		if lift > 0 then
			local pad = Instance.new("UIPadding")
			pad.PaddingBottom = UDim.new(0, lift)
			pad.Parent = t
		end
		look.place(t, words)
		return t
	end
	local labelWord = word(SIZE.Label, ROLE.Primary, labelLift)
	local figureWord = word(SIZE.Title, ROLE.Primary, 0)
	-- PROFILE UNAVAILABLE stands in the figure's place, so the header keeps its height when State arrives
	local unavailableWord = word(SIZE.Label, ROLE.Disabled, labelLift)
	local warnMark = look.warn(totalRow)
	warnMark.Visible = false
	local track = makeTabs(V, look, header, tabs, onTab)
	look.padTwo(header, look.panelPad, true)
	look.padTwo(look.rule(frame), look.panelPad, true)
	local body, bodyLayout, tabBoxes = makeBody(D, look, frame, order)

	local p = {
		gui = gui,
		disc = disc,
		frame = frame,
		header = header,
		body = body,
		bodyLayout = bodyLayout,
		tabs = track,
		tabBoxes = tabBoxes,
	} :: Panel

	function p.setTabs(names: { string })
		if table.concat(names, ",") == table.concat(tabs, ",") then
			return
		end
		tabs = names
		track.root:Destroy()
		track = makeTabs(V, look, header, tabs, onTab)
		p.tabs = track
	end

	function p.drawHeader(state: State, always: string)
		local h = MoonRules.header(state.view, V)
		HudText.text(labelWord, h.label)
		figureWord.Visible = h.figure ~= nil
		unavailableWord.Visible = h.unavailable ~= nil
		if h.figure ~= nil then
			HudText.text(figureWord, h.figure)
		end
		if h.unavailable ~= nil then
			HudText.text(unavailableWord, h.unavailable)
		end
		warnMark.Visible = h.warn
		local t = MoonRules.track(state.chosen, tabs, state.view ~= nil, always, V)
		state.shown = if t.selected ~= nil then t.names[t.selected] else nil
		for i, name in t.names do
			local label = t.labels[i]
			-- availability first (on a change), so the selection below is allowed
			if (track.unavailable[label] == true) == t.enabled[i] then
				HudTracks.available(track, label, t.enabled[i])
			end
			tabBoxes[name].Visible = i == t.selected
		end
		if t.selected ~= nil and track.selected ~= t.selected then
			HudTracks.select(track, t.selected)
		end
	end

	function p.layout(player: Player, s: number): boolean
		local screen = gui.AbsoluteSize
		local slot = EdgeSlot.place(D.EdgeButtons, V.EdgeSelf, EdgeSlot.shown(player, D.EdgePresence), screen.Y, s, V)
		disc.root.Visible = slot ~= nil
		if slot == nil then
			return false
		end
		disc.root.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
		disc.root.Size = UDim2.fromOffset(slot.size, slot.size) -- screen px: EdgeDisc scales its drawing to it
		-- the body as tall as its content, at most what the screen less its margins leaves under the header; the
		-- scroll bar only when that cuts it short
		local right, centre = screen.X - slot.inset, screen.Y / 2 - slot.rise
		local above = header.AbsoluteSize.Y + (look.sectionGap + 2 * look.panelPad) * s
		local content = above + bodyLayout.AbsoluteContentSize.Y
		local pRight, top, h, cut = SettingsRules.panel(right, centre, slot.size, content, screen.Y, s, V)
		frame.Position = UDim2.fromOffset(pRight, top)
		scale.Scale = s
		body.Size = UDim2.new(1, 0, 0, math.max(0, (h - above) / s))
		body.ScrollBarThickness = if cut then look.ringWidth else 0
		return true
	end

	-- the panel's left edge: its right edge (AnchorPoint 1) less its width at the HUD scale, as layout set them
	function p.left(state: State): number?
		return if state.open then frame.Position.X.Offset - state.panelW * state.hudScale else nil
	end

	return p
end

return table.freeze(MoonPanel)
