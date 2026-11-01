--!strict
-- The MOON panel's shell (README section 30): the ScreenGui, the MOON disc, the panel beside it with its header (the
-- total or PROFILE UNAVAILABLE, SAVING OFF, the tab chips), the edge line and the scrolling body with one box per tab;
-- and their layout on the screen. MoonHud makes it once with new() and draws the tabs into its boxes.
--   MoonPanel.new(V, D, look, tabs) -> Panel     V Kit.MoonPanel and D Kit.Display read by name; tabs Kit.MoonPanel.Tabs
--   panel.drawHeader(state, always)              the header from the state (MoonHudState): the total, SAVING OFF, the
--                                                tab shown (MoonRules.tab, written to state.shown) and each tab chip
--                                                lit, resting or Disabled, each tab's box visible while shown
--   panel.layout(player, s) -> boolean           the disc at its edge slot (EdgeSlot.place among the discs present)
--                                                and the panel beside it at HUD scale s (SettingsRules.panel), the
--                                                body's scroll bar only while the screen cuts it short; false when
--                                                the disc has no slot (hidden)
--   panel.setWidths(tabW, panelW)                every tab chip tabW wide, the panel panelW wide
--   panel.left(state) -> number?                 the open panel's left edge in screen px; nil while closed
-- The disc's word is in the Secondary role at LabelTextSize times the HUD scale (Primary while the panel is open:
-- MoonHud sets it); the panel is one glass plate (the Panel plate role, CornerRadius), PanelPadding at its top and
-- bottom and inside the header's, the edge line's and the body's sides, so the body's scroll bar rides in that lane.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPanel. Mirror of studio/player/client/MoonPanel.luau in the project
-- folder.
local EdgeSlot = require("./EdgeSlot")
local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")
local SettingsRules = require("./SettingsRules")

type State = MoonHudState.State
type Look = MoonLook.Look

local MoonPanel = {}

export type TabChip = { chip: TextButton, ring: UIStroke }
export type Panel = {
	gui: ScreenGui,
	disc: TextButton,
	discWord: TextLabel,
	discRing: UIStroke,
	frame: Frame,
	header: Frame,
	body: ScrollingFrame,
	bodyLayout: UIListLayout,
	tabChips: { [string]: TabChip },
	tabBoxes: { [string]: Frame },
	drawHeader: (state: State, always: string) -> (),
	layout: (player: Player, s: number) -> boolean,
	setWidths: (tabW: number, panelW: number) -> (),
	left: (state: State) -> number?,
}

local LEFT = Enum.TextXAlignment.Left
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

local function makeDisc(V: any, D: any, look: Look, gui: ScreenGui): (TextButton, TextLabel, UIStroke)
	local disc = HudText.new("TextButton") :: TextButton
	disc.Name = GUI.Disc
	disc.AnchorPoint = Vector2.new(1, 0.5)
	disc.BackgroundColor3 = D.Glass
	disc.BackgroundTransparency = D.GlassTransparency
	disc.BorderSizePixel = 0
	look.corner(disc, look.round)
	local word =
		HudText.new("TextLabel", disc, { text = V.ButtonText, role = "Secondary", size = "Label" }) :: TextLabel
	word.Size = UDim2.fromScale(1, 1)
	local ring = HudText.ring(disc, "Rest")
	disc.Parent = gui
	return disc, word, ring
end

local function makeFrame(V: any, look: Look, gui: ScreenGui): (Frame, UIScale)
	local frame = Instance.new("Frame")
	frame.Name = GUI.Panel
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.Size = UDim2.fromOffset(V.PanelWidth, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Visible = false
	HudText.plate(frame, "Panel")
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

function MoonPanel.new(V: any, D: any, look: Look, tabs: { string }): Panel
	local gui = makeGui(V)
	local disc, discWord, discRing = makeDisc(V, D, look, gui)
	local frame, scale = makeFrame(V, look, gui)

	-- the header: the total (or PROFILE UNAVAILABLE), SAVING OFF and the tab chips
	local header = look.box(frame, look.rowGap)
	local totalRow = look.row(header, look.chipH)
	local totalWord = HudText.new("TextLabel", totalRow, { text = "", size = "Title", role = "Primary" }) :: TextLabel
	totalWord.Size = UDim2.fromScale(1, 1)
	totalWord.TextXAlignment = LEFT
	totalRow.Visible = false
	-- PROFILE UNAVAILABLE stands in the total's row, as tall, so the header keeps its height when State arrives
	local unavailableRow = look.row(header, look.chipH)
	look.label(unavailableRow, LEFT, "Disabled", V.Unavailable)
	local savingOffRow = look.row(header, look.labelH)
	look.label(savingOffRow, LEFT, "Secondary", V.SavingOff)
	savingOffRow.Visible = false
	local tabRow = look.row(header, look.chipH)
	look.list(tabRow, look.rowGap, true)
	local tabChips: { [string]: TabChip } = {}
	for _, name in tabs do
		local c, ring = look.chip(nil, V["Tab_" .. name], 0)
		look.place(c, tabRow)
		tabChips[name] = { chip = c, ring = ring }
	end
	look.padTwo(header, look.panelPad, true)
	look.padTwo(look.rule(frame), look.panelPad, true)
	local body, bodyLayout, tabBoxes = makeBody(D, look, frame, tabs)

	local p = {
		gui = gui,
		disc = disc,
		discWord = discWord,
		discRing = discRing,
		frame = frame,
		header = header,
		body = body,
		bodyLayout = bodyLayout,
		tabChips = tabChips,
		tabBoxes = tabBoxes,
	} :: Panel

	function p.drawHeader(state: State, always: string)
		local view = state.view
		totalRow.Visible = view ~= nil
		unavailableRow.Visible = view == nil
		savingOffRow.Visible = view ~= nil and not view.saving
		if view ~= nil then
			HudText.text(totalWord, MoonRules.total(view.balance, V))
		end
		local shown = MoonRules.tab(state.chosen, tabs, view ~= nil, always)
		state.shown = shown
		for _, t in MoonRules.tabs(tabs, view ~= nil, always) do
			local c = tabChips[t.name]
			look.chipState(c.chip, c.ring, if t.name == shown then "Lit" elseif t.enabled then "Rest" else "Disabled")
			tabBoxes[t.name].Visible = t.name == shown
		end
	end

	function p.setWidths(tabW: number, panelW: number)
		for _, c in tabChips do
			c.chip.Size = UDim2.fromOffset(tabW, look.chipH)
		end
		frame.Size = UDim2.fromOffset(panelW, 0)
	end

	function p.layout(player: Player, s: number): boolean
		local screen = gui.AbsoluteSize
		local slot = EdgeSlot.place(D.EdgeButtons, V.EdgeSelf, EdgeSlot.shown(player, D.EdgePresence), screen.Y, s, V)
		disc.Visible = slot ~= nil
		if slot == nil then
			return false
		end
		disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
		disc.Size = UDim2.fromOffset(slot.size, slot.size)
		HudText.scale(discWord, s)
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
