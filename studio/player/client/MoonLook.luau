--!strict
-- The MOON panel's drawing kit (README section 30): the frames, rows, edge lines, labels and chips its header and tabs
-- are made of, in the house look (Kit.Display through HudText) at Kit.MoonPanel's spacing. MoonHud makes one Look with
-- new() and hands it to MoonPanel and to each tab's module.
--   MoonLook.new(V, D) -> Look   V reads Kit.MoonPanel by name, D Kit.Display (each a Configuration's attributes)
--   look.<spacing>               panelPad, sectionGap, rowGap, labelH, chipH (Kit.MoonPanel), ringWidth (Kit.Display)
--   look.round, look.cardCorner  a full round (the disc, chips and the toast's pill) and a card's CornerRadius
--   look.corner(inst, radius), look.padAll(inst, px), look.padTwo(inst, px, across?), look.list(inst, gap, across?)
--                                a UICorner, a UIPadding all round or at two sides, a UIListLayout
--   look.place(inst, parent)     inst as parent's next row (its LayoutOrder from a counter per parent)
--   look.box(parent, gap), look.row(parent, h), look.rule(parent)
--                                a frame across parent as tall as its rows; a row h tall; the SectionGap with an edge line
--   look.label(f, side, role, words, room?, keep?), look.line(parent, words, role, value), look.note(parent, role, words,
--                                keep?)   a label across a row; a heading or fact with its value; a row of words alone
--   look.chip(parent?, words, w, keep?), look.chipState(chip, ring, state), look.rightChip(f, words, w, state, x?)
--                                the house's flush key; its state ("Lit", "Rest" or "Disabled"); one at a row's right end
--   look.sections(b)             a tab's sections: the first, then an edge line before each next one
-- The seam: the spec's shared components the panel draws (brief 36; b3's HudChips, HudLines, HudIcons), one function
-- each, so the panel's modules never draw them themselves. Today each stands in with the house chips and labels:
--   look.action(b, f, a, w, onTap)
--                                a MoonRules.Action as a row action w wide at row f's right end (the row actions'
--                                one column): a button in its look (Lit, Rest, Unavailable: no tap), or Status as plain
--                                Secondary words centred in the column; onTap on a tap of an available button, held
--                                for tab box b (look.connect)
--   look.tag(parent, words)      a tag (GIFT FROM MINJI) as parent's next row, its words in their own case (a
--                                player's DisplayName among them)
--   look.highlight(parent)       the highlight row as parent's next row: a frame its rows go in, RowGap apart
--   look.warn(f, name)           the warn mark at row f's right end, `name` its name (SAVING OFF)
--   look.connect(b, connection)  a row's connection, held for tab box b until look.clear(b)
--   look.clear(b)                tab box b emptied: its rows destroyed, its connections disconnected, its counter reset
--   MoonLook.Draw (a type)       what a tab's module draws with: the Look, the panel's state (MoonHudState), Kit.MoonPanel
--                                and Kit.Display by name, send (MoonRequests) and render (the shown tab drawn anew)
-- Text roles and chip states are HudText's role and ring-role names.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonLook. Mirror of studio/player/client/MoonLook.luau in the project
-- folder.
local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonRules = require("./MoonRules")

local MoonLook = {}

export type Look = {
	panelPad: number,
	sectionGap: number,
	rowGap: number,
	labelH: number,
	chipH: number,
	ringWidth: number,
	round: UDim,
	cardCorner: UDim,
	corner: (inst: GuiObject, radius: UDim) -> (),
	padAll: (inst: GuiObject, px: number) -> (),
	padTwo: (inst: GuiObject, px: number, across: boolean?) -> (),
	list: (inst: GuiObject, gap: number, across: boolean?) -> UIListLayout,
	place: (inst: GuiObject, parent: Instance) -> (),
	box: (parent: Instance, gap: number) -> Frame,
	row: (parent: Instance, h: number) -> Frame,
	rule: (parent: Instance) -> Frame,
	label: (
		f: GuiObject,
		side: Enum.TextXAlignment,
		role: string,
		words: string,
		room: number?,
		keep: string?
	) -> TextLabel,
	line: (parent: Instance, words: string, role: string, value: string) -> (Frame, TextLabel),
	note: (parent: Instance, role: string, words: string, keep: string?) -> TextLabel,
	chip: (parent: Instance?, words: string, w: number, keep: string?) -> (TextButton, UIStroke),
	chipState: (c: TextButton, ring: UIStroke, state: string) -> (),
	rightChip: (f: Frame, words: string, w: number, state: string, x: number?) -> TextButton,
	sections: (b: Frame) -> () -> Frame,
	action: (b: Instance, f: Frame, a: MoonRules.Action, w: number, onTap: (() -> ())?) -> GuiObject,
	tag: (parent: Instance, words: string) -> GuiObject,
	highlight: (parent: Instance) -> Frame,
	warn: (f: Frame, name: string) -> GuiObject,
	connect: (b: Instance, connection: RBXScriptConnection) -> (),
	clear: (b: Frame) -> (),
}

export type Draw = {
	look: Look,
	state: MoonHudState.State,
	V: any,
	D: any,
	send: (...any) -> (),
	render: () -> (),
}

local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

-- the frames and rows (Kit.MoonPanel's spacing)
local function frames(look: Look, D: any)
	function look.corner(inst: GuiObject, radius: UDim)
		local c = Instance.new("UICorner")
		c.CornerRadius = radius
		c.Parent = inst
	end
	function look.padAll(inst: GuiObject, px: number)
		local pad = Instance.new("UIPadding")
		local p = UDim.new(0, px)
		pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
		pad.Parent = inst
	end
	-- `px` inside inst's top and bottom (across: its left and right)
	function look.padTwo(inst: GuiObject, px: number, across: boolean?)
		local pad = Instance.new("UIPadding")
		local p = UDim.new(0, px)
		if across == true then
			pad.PaddingLeft, pad.PaddingRight = p, p
		else
			pad.PaddingTop, pad.PaddingBottom = p, p
		end
		pad.Parent = inst
	end
	function look.list(inst: GuiObject, gap: number, across: boolean?): UIListLayout
		local l = Instance.new("UIListLayout")
		l.FillDirection = if across == true then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Padding = UDim.new(0, gap)
		l.Parent = inst
		return l
	end
	-- the counter that orders a parent's rows (LayoutOrder), held with the Look
	local orders: { [Instance]: number } = {}
	setmetatable(orders, { __mode = "k" })
	function look.place(inst: GuiObject, parent: Instance)
		local n = (orders[parent] or 0) + 1
		orders[parent] = n
		inst.LayoutOrder = n
		inst.Parent = parent
	end
	function look.box(parent: Instance, gap: number): Frame
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 0)
		f.AutomaticSize = Enum.AutomaticSize.Y
		look.list(f, gap)
		look.place(f, parent)
		return f
	end
	function look.row(parent: Instance, h: number): Frame
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.new(1, 0, 0, h)
		look.place(f, parent)
		return f
	end
	-- the SectionGap between two sections of `parent`, with an edge line across its middle (the STAFF panel's rule)
	function look.rule(parent: Instance): Frame
		local g = look.row(parent, look.sectionGap)
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0, 0.5)
		r.Position = UDim2.fromScale(0, 0.5)
		r.Size = UDim2.new(1, 0, 0, look.ringWidth)
		r.BackgroundColor3 = D.GlassEdge
		r.BackgroundTransparency = D.GlassEdgeTransparency
		r.BorderSizePixel = 0
		r.Parent = g
		return g
	end
	-- a tab box's connections, until it is cleared
	local held: { [Instance]: { RBXScriptConnection } } = {}
	function look.connect(b: Instance, connection: RBXScriptConnection)
		local list = held[b]
		if list == nil then
			list = {}
			held[b] = list
		end
		table.insert(list, connection)
	end
	function look.clear(b: Frame)
		local list = held[b]
		if list ~= nil then
			for _, c in list do
				c:Disconnect()
			end
			held[b] = nil
		end
		for _, c in b:GetChildren() do
			if not c:IsA("UIListLayout") then
				c:Destroy()
			end
		end
		orders[b] = 0
	end
	-- a tab's sections: the first one, then an edge line before each next one; each its rows RowGap apart
	function look.sections(b: Frame): () -> Frame
		local first = true
		return function(): Frame
			if not first then
				look.rule(b)
			end
			first = false
			return look.box(b, look.rowGap)
		end
	end
end

-- the words and chips (HudText's roles)
local function words(look: Look, D: any)
	-- A label across row `f` (less `room` px at its right), aligned to `side`, at LabelTextSize in `role`, with `words`
	-- (in their own case with a HudText.Keep reason `keep`).
	function look.label(
		f: GuiObject,
		side: Enum.TextXAlignment,
		role: string,
		text: string,
		room: number?,
		keep: string?
	): TextLabel
		local t = HudText.new("TextLabel", f, { text = text, size = "Label", role = role, keep = keep })
		t.Size = UDim2.new(1, -(room or 0), 1, 0)
		t.TextXAlignment = side
		return t
	end
	-- a heading or a fact: its words at the left in `role`, its value (Primary) at the right
	function look.line(parent: Instance, text: string, role: string, value: string): (Frame, TextLabel)
		local f = look.row(parent, look.labelH)
		look.label(f, LEFT, role, text)
		return f, look.label(f, RIGHT, "Primary", value)
	end
	-- a whole row of words alone
	function look.note(parent: Instance, role: string, text: string, keep: string?): TextLabel
		return look.label(look.row(parent, look.labelH), LEFT, role, text, nil, keep)
	end
	-- A chip `w` wide with `text` at ChipTextSize (in their own case with a HudText.Keep reason `keep`): the house's
	-- flush key (Button glass, fully round, a ring).
	function look.chip(parent: Instance?, text: string, w: number, keep: string?): (TextButton, UIStroke)
		local c = HudText.new("TextButton", nil, { text = text, role = "Secondary", keep = keep }) :: TextButton
		c.Size = UDim2.fromOffset(w, look.chipH)
		c.BackgroundColor3 = D.Button
		c.BackgroundTransparency = D.ButtonTransparency
		c.BorderSizePixel = 0
		look.corner(c, look.round)
		local ring = HudText.ring(c, "Rest")
		if parent ~= nil then
			c.Parent = parent
		end
		return c, ring
	end
	-- a chip's state: "Lit" (Primary, lit ring), "Rest" (Secondary, resting ring) or "Disabled" (both Disabled)
	function look.chipState(c: TextButton, ring: UIStroke, state: string)
		HudText.role(c, if state == "Lit" then "Primary" elseif state == "Rest" then "Secondary" else "Disabled")
		HudText.ringRole(ring, state)
	end
	-- a chip at the right end of row `f`, `x` px in from it
	function look.rightChip(f: Frame, text: string, w: number, state: string, x: number?): TextButton
		local c, ring = look.chip(nil, text, w)
		c.AnchorPoint = Vector2.new(1, 0.5)
		c.Position = UDim2.new(1, -(x or 0), 0.5, 0)
		look.chipState(c, ring, state)
		c.Parent = f
		return c
	end
end

-- the seam's stand-ins (see the header)
local ROLE, RING, LOOK = HudText.Role, HudText.RingRole, MoonRules.Look
local CENTRE = Enum.TextXAlignment.Center

-- a frame w wide at row f's right end, as tall as f
local function rightEnd(inst: GuiObject, f: Frame, w: number)
	inst.AnchorPoint = Vector2.new(1, 0.5)
	inst.Position = UDim2.fromScale(1, 0.5)
	inst.Size = UDim2.new(0, w, 1, 0)
	inst.Parent = f
end

local function parts(look: Look, D: any)
	function look.action(b: Instance, f: Frame, a: MoonRules.Action, w: number, onTap: (() -> ())?): GuiObject
		if a.look == LOOK.Status then
			local t = HudText.new("TextLabel", nil, { text = a.text, size = HudText.Size.Label, role = ROLE.Secondary })
			t.TextXAlignment = CENTRE
			rightEnd(t, f, w)
			return t
		end
		local available = a.look ~= LOOK.Unavailable
		local c = look.rightChip(
			f,
			a.text,
			w,
			if a.look == LOOK.Lit then RING.Lit elseif available then RING.Rest else RING.Disabled
		)
		if available and onTap ~= nil then
			local tap: () -> () = onTap
			look.connect(b, c.Activated:Connect(tap))
		end
		return c
	end
	function look.tag(parent: Instance, text: string): GuiObject
		return look.note(parent, ROLE.Secondary, text, HudText.Keep.Typed)
	end
	function look.highlight(parent: Instance): Frame
		local f = look.box(parent, look.rowGap)
		f.BackgroundColor3 = D.Button
		f.BackgroundTransparency = D.ButtonTransparency
		look.corner(f, look.cardCorner)
		look.padAll(f, look.rowGap)
		return f
	end
	function look.warn(f: Frame, name: string): GuiObject
		local t = HudText.new("TextLabel", nil, { text = name, size = HudText.Size.Label, role = ROLE.Secondary })
		t.AutomaticSize = Enum.AutomaticSize.X
		t.AnchorPoint = Vector2.new(1, 0.5)
		t.Position = UDim2.fromScale(1, 0.5)
		t.Size = UDim2.fromScale(0, 1)
		t.Parent = f
		return t
	end
end

function MoonLook.new(V: any, D: any): Look
	local look = {
		panelPad = V.PanelPadding,
		sectionGap = V.SectionGap,
		rowGap = V.RowGap,
		labelH = V.LabelHeight,
		chipH = V.ChipHeight,
		ringWidth = D.RingWidth,
		round = UDim.new(0.5, 0),
		cardCorner = UDim.new(0, V.CornerRadius),
	} :: Look
	frames(look, D)
	words(look, D)
	parts(look, D)
	return look
end

return table.freeze(MoonLook)
