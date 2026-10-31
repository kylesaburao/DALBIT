-- The WORK HUDs' look (phase 6c2; docs/ops/rules.md "Screen UI"): the house's black glass, cool-white LED type, flush
-- chips with thin rings and the active option lit, every size from the spacing system in Kit.Work.Client (Kit.Display's,
-- copied) and every text through HudText, for WorkHud, BarHud and HostHud alike. A panel here is the MOON panel's
-- build (a Panel plate, CornerRadius, PanelPadding inside; a header, an edge line, a body that scrolls only when the
-- screen cuts it short) at the HUD scale (SettingsRules.scale), placed at the screen's centre or at its left edge's
-- middle inside ScreenMargin.
--   WorkUi.new(T) -> ui                   -- T: Kit.Work.Client by name (WorkState.T)
--   ui.gui(name) -> ScreenGui             -- in PlayerGui, under the topbar, kept over respawns
--   ui.panel(gui, name, side) -> panel    -- side "Centre" or "Left": { frame, header, body, setWidth(w), fit() }
--   ui.scale() -> number                  -- the HUD scale now; ui.rescaled fires on each change
--   ui.box(parent, gap), ui.row(parent, h), ui.rule(parent), ui.label(row, side, role, words, room?),
--   ui.note(parent, role, words), ui.chip(parent?, words, w) -> (chip, ring), ui.chipState(chip, ring, look),
--   ui.rightChip(row, words, w, look) -> chip, ui.grid(parent, cellW, cols) -> frame, ui.clear(frame),
--   ui.place(inst, parent), ui.corner(inst, radius), ui.list(inst, gap, across?), ui.pad(inst, px), ui.look(name) (Kit.Display),
--   ui.ROUND, ui.LEFT, ui.RIGHT, ui.CENTRE
--   ui.widest(list, size) -> number       -- the chip width for the widest of the words (yields: HudText.width)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkUi. Mirror of studio/player/client/WorkUi.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = script.Parent
local display = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local function look(name: string): any
	return display:GetAttribute(name)
end
local HudText = require(folder:WaitForChild("HudText"))
local MoonRules = require(folder:WaitForChild("MoonRules"))
local SettingsRules = require(folder:WaitForChild("SettingsRules"))

local WorkUi = {}

function WorkUi.new(T)
	local ui = {}
	ui.ROUND = UDim.new(0.5, 0) -- chips, pills and buttons are fully round
	ui.LEFT, ui.RIGHT, ui.CENTRE = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

	local hudScale = 1
	local rescaled = Instance.new("BindableEvent")
	ui.rescaled = rescaled.Event
	function ui.scale(): number
		return hudScale
	end

	function ui.corner(inst: GuiObject, radius: UDim)
		local c = Instance.new("UICorner")
		c.CornerRadius = radius
		c.Parent = inst
	end
	local function padAll(inst: GuiObject, px: number)
		local pad = Instance.new("UIPadding")
		local p = UDim.new(0, px)
		pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
		pad.Parent = inst
	end
	local function list(inst: GuiObject, gap: number, across: boolean?): UIListLayout
		local l = Instance.new("UIListLayout")
		l.FillDirection = if across then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Padding = UDim.new(0, gap)
		l.Parent = inst
		return l
	end
	ui.list = list
	ui.pad = padAll
	ui.look = look

	-- the counter that orders a parent's rows (LayoutOrder)
	local orders: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	function ui.place(inst: GuiObject, parent: Instance)
		orders[parent] = (orders[parent] or 0) + 1
		inst.LayoutOrder = orders[parent]
		inst.Parent = parent
	end
	function ui.clear(f: Instance)
		for _, c in f:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		orders[f] = 0
	end

	function ui.box(parent: Instance, gap: number): Frame
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 0)
		f.AutomaticSize = Enum.AutomaticSize.Y
		list(f, gap)
		ui.place(f, parent)
		return f
	end
	function ui.row(parent: Instance, h: number): Frame
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.new(1, 0, 0, h)
		ui.place(f, parent)
		return f
	end
	-- the SectionGap between two sections, an edge line across its middle (the MOON and STAFF panels' rule)
	function ui.rule(parent: Instance)
		local g = ui.row(parent, T.SectionGap)
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0, 0.5)
		r.Position = UDim2.fromScale(0, 0.5)
		r.Size = UDim2.new(1, 0, 0, T.RingWidth)
		r.BackgroundColor3 = look("GlassEdge")
		r.BackgroundTransparency = look("GlassEdgeTransparency")
		r.BorderSizePixel = 0
		r.Parent = g
	end
	function ui.label(f: GuiObject, side: Enum.TextXAlignment, role: string, words: string, room: number?): TextLabel
		local t = HudText.new("TextLabel", f, { text = words, size = "Label", role = role })
		t.Size = UDim2.new(1, -(room or 0), 1, 0)
		t.TextXAlignment = side
		return t
	end
	function ui.note(parent: Instance, role: string, words: string): TextLabel
		return ui.label(ui.row(parent, T.LabelHeight), ui.LEFT, role, words)
	end

	-- a chip w wide with words at ChipTextSize: the house's flush key (Button glass, fully round, a ring)
	function ui.chip(parent: Instance?, words: string, w: number): (TextButton, UIStroke)
		local c = HudText.new("TextButton", nil, { text = words, role = "Secondary" }) :: TextButton
		c.Size = UDim2.fromOffset(w, T.ChipHeight)
		c.BackgroundColor3 = look("Button")
		c.BackgroundTransparency = look("ButtonTransparency")
		c.BorderSizePixel = 0
		ui.corner(c, ui.ROUND)
		local ring = HudText.ring(c, "Rest")
		if parent then
			c.Parent = parent
		end
		return c, ring
	end
	-- a chip's look: "Lit" (Primary, lit ring), "Rest" (Secondary, resting ring) or "Disabled" (both Disabled)
	function ui.chipState(c: GuiObject, ring: UIStroke, look: string)
		HudText.role(c, if look == "Lit" then "Primary" elseif look == "Rest" then "Secondary" else "Disabled")
		HudText.ringRole(ring, look)
	end
	function ui.rightChip(f: Frame, words: string, w: number, look: string): (TextButton, UIStroke)
		local c, ring = ui.chip(nil, words, w)
		c.AnchorPoint = Vector2.new(1, 0.5)
		c.Position = UDim2.new(1, 0, 0.5, 0)
		ui.chipState(c, ring, look)
		c.Parent = f
		return c, ring
	end
	-- a grid of chips cellW wide, cols across, RowGap apart, as tall as its rows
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
		ui.place(f, parent)
		return f
	end

	function ui.widest(words: { string }, size: string): number
		local w = 0
		for _, s in words do
			w = math.max(w, MoonRules.chipWidth(HudText.width(s, size), T))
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
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		return gui
	end

	local panels = {}
	-- A panel: a header (its rows RowGap apart), an edge line, then a body that scrolls when the screen cuts it short
	function ui.panel(gui: ScreenGui, name: string, side: string)
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.AnchorPoint = if side == "Left" then Vector2.new(0, 0.5) else Vector2.new(0.5, 0.5)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.Visible = false
		HudText.plate(frame, "Panel")
		ui.corner(frame, UDim.new(0, T.CornerRadius))
		padAll(frame, T.PanelPadding)
		list(frame, 0)
		local scale = Instance.new("UIScale")
		scale.Parent = frame
		frame.Parent = gui
		local header = ui.box(frame, T.RowGap)
		ui.rule(frame)
		local body = Instance.new("ScrollingFrame")
		body.Name = "Body"
		body.BackgroundTransparency = 1
		body.BorderSizePixel = 0
		body.Size = UDim2.fromScale(1, 0)
		body.CanvasSize = UDim2.new()
		body.AutomaticCanvasSize = Enum.AutomaticSize.Y
		body.ScrollingDirection = Enum.ScrollingDirection.Y
		body.ScrollBarThickness = 0 -- RingWidth only while the screen cuts the panel short (fit)
		body.ScrollBarImageColor3 = look("RingRest")
		body.ScrollBarImageTransparency = look("RingRestTransparency")
		ui.place(body, frame)
		local bodyLayout = list(body, T.RowGap)
		local p = { frame = frame, header = header, body = body }
		function p.setWidth(w: number)
			frame.Size = UDim2.fromOffset(w, 0)
		end
		-- the body as tall as its content, at most what the screen less its margins leaves under the header
		function p.fit()
			local screen = gui.AbsoluteSize
			local s = hudScale
			scale.Scale = s
			local margin = T.ScreenMargin * s
			frame.Position = if side == "Left"
				then UDim2.new(0, margin, 0.5, 0)
				else UDim2.fromScale(0.5, 0.5)
			local above = header.AbsoluteSize.Y + (T.SectionGap + 2 * T.PanelPadding) * s
			local content = bodyLayout.AbsoluteContentSize.Y -- screen px, under the UIScale
			local room = math.max(0, screen.Y - 2 * margin - above)
			local h = math.min(content, room)
			body.Size = UDim2.new(1, 0, 0, h / s)
			body.ScrollBarThickness = if h < content then T.RingWidth else 0
		end
		header:GetPropertyChangedSignal("AbsoluteSize"):Connect(p.fit)
		bodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(p.fit)
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(p.fit)
		table.insert(panels, p)
		return p
	end

	local function rescale()
		local camera = workspace.CurrentCamera
		hudScale = SettingsRules.scale(if camera then camera.ViewportSize.Y else T.ReferenceHeight, T)
		for _, p in panels do
			p.fit()
		end
		rescaled:Fire(hudScale)
	end
	local function watchCamera()
		local camera = workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
		end
		rescale()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	task.defer(watchCamera)

	return ui
end

return WorkUi
