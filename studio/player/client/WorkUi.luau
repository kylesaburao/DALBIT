--!strict
-- The shift HUDs' shell (docs/ops/rules.md "Screen UI"): the ScreenGui, the panel and the grid of chips that WorkHud,
-- BarHud and HostHud are drawn in, at the house look (Kit.Display through HudText and MoonLook's rows, rules, labels and
-- chips, HudLook's scroll bar) and every size WorkConfig.Client's (Kit.Display's spacing system, copied). A panel is the MOON panel's build:
-- a Panel plate, CornerRadius, PanelPadding inside, a header, an edge line, then a body that scrolls only when the
-- screen cuts it short, at the HUD scale (SettingsRules.scale), at the screen's centre or at its left edge's middle
-- inside ScreenMargin.
--   WorkUi.new(T, scope) -> Ui     T WorkConfig.Client by name; every connection and Instance it makes is the scope's
--   ui.look                        the MoonLook: box, row, rule, label, note, chip, chipState, rightChip, place, clear,
--                                  list, padTwo, corner
--   ui.gui(name) -> ScreenGui      in the PlayerGui, under the topbar, kept over respawns, at Client.DisplayOrder;
--                                  HudViewport.confine's (the screen and the scale are HudViewport's)
--   ui.panel(gui, name, side) -> Panel   side a WorkClientNames.Side: { frame, header, body, setWidth(w), fit() }; the
--                                  frame starts hidden
--   ui.chipState(chip, ring, state)  a HudNames state (Lit, Rest, Unavailable) as the chip's look; ui.role(state) the text
--                                  role its words take
--   ui.pairChip(parent, w, left, right, role) -> (chip, ring)   a chip w wide with a word at each end (either may
--                                  hold a MOON amount, drawn by Amount)
--   ui.grid(parent, cellW, cols) -> Frame   a grid of chips cellW wide, cols across, RowGap apart, as tall as its rows
--   ui.widest(words) -> number     the chip width for the widest of the words at the chip text size (yields: HudText.width)
--   ui.scale() -> number           the HUD scale now; ui.rescaled fires on each change
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkUi. Mirror of studio/player/client/WorkUi.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaceNames = require("../DalbitShared/PlaceNames")
local Scope = require("../DalbitShared/Scope")
local Amount = require("./Amount")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local HudViewport = require("./HudViewport")
local PlayerNames = require("./PlayerNames")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")
local SettingsRules = require("./SettingsRules")
local WorkClientNames = require("./WorkClientNames")
local WorkView = require("./WorkView")

local WorkUi = {}

export type Panel = {
	frame: Frame,
	header: Frame,
	body: ScrollingFrame,
	setWidth: (w: number) -> (),
	fit: () -> (),
}
export type Ui = {
	look: MoonLook.Look,
	gui: (name: string) -> ScreenGui,
	panel: (gui: ScreenGui, name: string, side: string) -> Panel,
	pairChip: (parent: Instance, w: number, left: string, right: string, role: string) -> (TextButton, UIStroke),
	grid: (parent: Instance, cellW: number, cols: number) -> Frame,
	chipState: (chip: TextButton, ring: UIStroke, state: string) -> (),
	role: (state: string) -> string,
	widest: (words: { string }) -> number,
	scale: () -> number,
	rescaled: RBXScriptSignal,
}

local BODY = "Body"
local SIDE, STATE = WorkClientNames.Side, HudNames.State

-- a Configuration's attributes read by name, as a table (D.Button is the Button attribute)
local function attributes(inst: Instance): any
	local reader: { [string]: any } = {}
	return setmetatable(reader, {
		__index = function(_, name: string): any
			return inst:GetAttribute(name)
		end,
	})
end

function WorkUi.new(T: WorkView.Values, scope: Scope.Scope): Ui
	local D = attributes(ReplicatedStorage:WaitForChild(PlaceNames.Display))
	local look = MoonLook.new(T, D)
	local hudScale = 1
	local rescaled = scope:add(Instance.new("BindableEvent")) :: BindableEvent
	local panels: { Panel } = {}
	local ui = { look = look, rescaled = rescaled.Event } :: Ui

	function ui.scale(): number
		return hudScale
	end

	-- a HudNames state as the ring role and the text role it draws in (Unavailable: the Disabled roles)
	function ui.role(state: string): string
		if state == STATE.Lit then
			return HudText.Role.Primary
		elseif state == STATE.Rest then
			return HudText.Role.Secondary
		end
		return HudText.Role.Disabled
	end
	function ui.chipState(chip: TextButton, ring: UIStroke, state: string)
		look.chipState(chip, ring, if state == STATE.Unavailable then HudText.RingRole.Disabled else state)
	end

	-- a chip w wide with its two words, one at each end, both in `role`
	function ui.pairChip(parent: Instance, w: number, left: string, right: string, role: string): (TextButton, UIStroke)
		local b, ring = look.chip(nil, "", w)
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft, inset.PaddingRight = UDim.new(0, T.ChipPaddingX), UDim.new(0, T.ChipPaddingX)
		inset.Parent = b
		local a = HudText.new("TextLabel", b, { role = role })
		a.Size = UDim2.fromScale(1, 1)
		a.TextXAlignment = Enum.TextXAlignment.Left
		Amount.into(a, left, { size = HudNames.TextSizeName.Chip, role = role :: HudNames.TextRole }) -- NEED's shortfall
		local z = HudText.new("TextLabel", b, { role = role })
		z.Size = UDim2.fromScale(1, 1)
		z.TextXAlignment = Enum.TextXAlignment.Right
		Amount.into(z, right, { size = HudNames.TextSizeName.Chip, role = role :: HudNames.TextRole }) -- a price
		b.Parent = parent
		return b, ring
	end

	function ui.grid(parent: Instance, cellW: number, cols: number): Frame
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 0)
		f.AutomaticSize = Enum.AutomaticSize.Y
		local g = Instance.new("UIGridLayout")
		g.CellSize = UDim2.fromOffset(cellW, T.ChipHeight)
		g.CellPadding = UDim2.fromOffset(T.RowGap, T.RowGap)
		g.FillDirectionMaxCells = cols
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.Parent = f
		look.place(f, parent)
		return f
	end

	function ui.widest(words: { string }): number
		local w = 0
		for _, s in words do
			w = math.max(w, MoonRules.chipWidth(HudText.width(s, HudText.Size.Chip), T))
		end
		return w
	end

	function ui.gui(name: string): ScreenGui
		local gui = Instance.new("ScreenGui")
		gui.Name = name
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = false -- the screen under the topbar, as the other HUDs'
		gui.DisplayOrder = T.DisplayOrder
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Parent = Players.LocalPlayer:WaitForChild(PlayerNames.Roblox.PlayerGui)
		scope:add(gui)
		HudViewport.confine(gui)
		return gui
	end

	-- a panel: a header (its rows RowGap apart), an edge line, then a body that scrolls when the screen cuts it short
	function ui.panel(gui: ScreenGui, name: string, side: string): Panel
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.AnchorPoint = if side == SIDE.Left then Vector2.new(0, 0.5) else Vector2.new(0.5, 0.5)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.Visible = false
		HudText.plate(frame, HudText.PlateRole.Panel)
		look.corner(frame, look.cardCorner)
		look.padAll(frame, look.panelPad)
		look.list(frame, 0)
		local uiScale = Instance.new("UIScale")
		uiScale.Parent = frame
		frame.Parent = gui
		local header = look.box(frame, look.rowGap)
		look.rule(frame)
		local body = Instance.new("ScrollingFrame")
		body.Name = BODY
		body.BackgroundTransparency = 1
		body.BorderSizePixel = 0
		body.Size = UDim2.fromScale(1, 0)
		body.CanvasSize = UDim2.new()
		body.AutomaticCanvasSize = Enum.AutomaticSize.Y
		body.ScrollingDirection = Enum.ScrollingDirection.Y
		body.ScrollBarThickness = 0 -- RingWidth only while the screen cuts the panel short (fit)
		body.ScrollBarImageColor3 = HudLook.color(HudLook.Name.Ring)
		body.ScrollBarImageTransparency = HudLook.number(HudLook.Name.RingTransparency)
		look.place(body, frame)
		local bodyLayout = look.list(body, look.rowGap)
		local panel = { frame = frame, header = header, body = body } :: Panel

		function panel.setWidth(w: number)
			frame.Size = UDim2.fromOffset(w, 0)
		end
		-- the body as tall as its content, at most what the screen less its margins leaves under the header
		function panel.fit()
			local screen = HudViewport.area(gui)
			local s = hudScale
			uiScale.Scale = s
			local margin = T.ScreenMargin * s
			frame.Position = if side == SIDE.Left then UDim2.new(0, margin, 0.5, 0) else UDim2.fromScale(0.5, 0.5)
			local above = header.AbsoluteSize.Y + (look.sectionGap + 2 * look.panelPad) * s
			local content = bodyLayout.AbsoluteContentSize.Y -- screen px, under the UIScale
			local room = math.max(0, screen.Y - 2 * margin - above)
			local h = math.min(content, room)
			body.Size = UDim2.new(1, 0, 0, h / s)
			body.ScrollBarThickness = if h < content then look.ringWidth else 0
		end
		scope:add(header:GetPropertyChangedSignal("AbsoluteSize"):Connect(panel.fit))
		scope:add(bodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(panel.fit))
		scope:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(panel.fit))
		table.insert(panels, panel)
		return panel
	end

	local function rescale()
		hudScale = SettingsRules.scale(HudViewport.height(T.ReferenceHeight), T)
		for _, p in panels do
			p.fit()
		end
		rescaled:Fire(hudScale)
	end
	local cameraSize: RBXScriptConnection? = nil
	local function watchCamera()
		local camera = workspace.CurrentCamera
		if cameraSize ~= nil then
			cameraSize:Disconnect()
			cameraSize = nil
		end
		if camera ~= nil then
			cameraSize = camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
		end
		rescale()
	end
	scope:add(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera))
	for _, c in HudViewport.watch(rescale) do
		scope:add(c)
	end
	scope:add(function()
		if cameraSize ~= nil then
			cameraSize:Disconnect()
		end
	end)
	task.defer(watchCamera)

	return ui
end

return WorkUi
