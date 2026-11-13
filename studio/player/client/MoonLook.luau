--!strict
-- The MOON panel's drawing kit (README section 30): the frames, rows, edge lines, labels and chips its header and tabs
-- are made of, in the house look (Kit.Display through HudText) at Kit.MoonPanel's spacing. MoonHud makes one Look with
-- new() and hands it to MoonPanel and to each tab's module.
--   MoonLook.new(V, D) -> Look   V reads Kit.MoonPanel by name, D Kit.Display (each a Configuration's attributes)
--   look.<spacing>               panelPad, sectionGap, rowGap, labelH, chipH (Kit.MoonPanel), ringWidth and actionW (a
--                                row action's width, RowActionWidth) (Kit.Display)
--   look.spendW(price)           a Robux spend's row action px at `price` (MoonRules.spendWidth: never under actionW)
--   look.nameKeep                how the panel shows a player's name: a HudText.Keep reason (Typed, the name as typed) or
--                                nil (the house capitals, as now); GIFT TO's names and OWNED's GIFT FROM tags read it
--   look.round, look.cardCorner  a full round (the disc, chips and the toast's pill) and a card's CornerRadius
--   look.corner(inst, radius), look.padAll(inst, px), look.padTwo(inst, px, across?), look.list(inst, gap, across?)
--                                a UICorner, a UIPadding all round or at two sides, a UIListLayout
--   look.place(inst, parent)     inst as parent's next row (its LayoutOrder from a counter per parent)
--   look.box(parent, gap), look.row(parent, h), look.rule(parent)
--                                a frame across parent as tall as its rows; a row h tall; the SectionGap with a rule
--                                (HudLines.rule) across its middle
--   look.label(f, side, role, words, room?, keep?), look.line(parent, words, role, value), look.note(parent, role, words,
--                                keep?)   a label across a row; a heading or fact with its value; a row of words alone
--   look.chip(parent?, words, w, keep?), look.chipState(chip, ring, state), look.rightChip(f, words, w, state, x?)
--                                the house's flush key; its state ("Lit", "Rest" or "Disabled"); one at a row's right end
--   look.sections(b)             a tab's sections: the first, then an edge line before each next one
-- The spec's shared components the panel draws (brief 36; b3's HudChips, HudLines, HudIcons), one function each:
--   look.action(f, a, onTap, width?)  a MoonRules.Action as a row action (HudChips RowAction, `width` px, default
--                                actionW: STORE's column and a SHOP Robux spend pass look.spendW's) at row f's
--                                right end, the row actions' one column: Lit, Rest or Unavailable (no tap), or Status as
--                                plain Secondary words centred in the column; onTap on a tap (the chip's own
--                                connection, ended with it). A Buy or a Send (MoonRules.Act) takes the SpendRing
--                                button role (HudNames.ButtonRole), or RobuxRing when the Action is a Robux spend;
--                                every other action the default
--   look.tag(parent, words, keep?)  a tag (HudChips.tag: GIFT FROM and the sender's name) as parent's next row, in its
--                                own case with a HudText.Keep reason `keep`
--   look.nameText(f, name, maxW, keep?)  a player's name as plain words (Primary at ChipTextSize, HudText.Size.Chip, in
--                                its own case with a HudText.Keep reason `keep`; callers pass look.nameKeep, as to
--                                look.tag) at row f's left end, centred down it, maxW px wide, on one line
--                                and cut short at its end; no chip or ring (the row's action is its only button)
--   look.highlight(parent)       the highlight row (HudLines.highlight, its side margin outside the text edge) as
--                                parent's next row: the frame its rows go in, RowGap apart
--   look.warn(f)                 the warn icon (HudIcons warn, IconSize M) at row f's right end
--   look.connect(b, connection)  a row's connection, held for tab box b until look.clear(b)
--   look.clear(b)                tab box b emptied: its beforeClear functions run, then its rows destroyed, its
--                                connections disconnected, its counter reset
--   look.beforeClear(box, fn) -> disconnect   fn run at each look.clear(box) before its rows are destroyed (a tab
--                                that keeps instances across draws takes them out there), until disconnect() is called
--   look.text(parent?, tier, words, opts?) -> TextLabel   words on a MoonType tier (MoonType.look: its HudText size and
--                                role), as wide and tall as they are (AutomaticSize XY), on one line, each MOON amount
--                                in them drawn by Amount.into (the coin and its figure); opts: strength
--                                (MoonType.Strength), align (an Enum.TextXAlignment, default Left; a Tag is always Right),
--                                keep (a HudText.Keep reason), compact (true: the Figure at Kit.MoonPanel's
--                                CompactFigureSize, HudText.scale)
--   look.track(parent?, labels, opts?) -> HudTracks.Track   a pick-one selection track (HudTracks.track) of TargetHeight
--                                options: across (the tab track, TabPaddingX inside each option's sides) by default;
--                                opts.vertical the slot index (its options
--                                the parent's width, a NEW pill, Kit.MoonPanel.New with NewPillIndexPaddingX, on each label
--                                in opts.pills); opts.padX: px inside each option's sides in place of TabPaddingX (the
--                                pane's pick-one tracks); opts.padding, opts.gap, opts.line (the compact tab track's),
--                                opts.widths (the tab track's words from its model), opts.bare (the phone slot strip's,
--                                its frame HudTracks.frame), opts.selected, opts.onSelect(index, label) as
--                                HudTracks.track's
--   MoonLook.Draw (a type)       what a tab's module draws with: the Look, the panel's state (MoonHudState), Kit.MoonPanel
--                                and Kit.Display by name, send (MoonRequests) and render (the shown tab drawn anew); and,
--                                once the wide panel's frame sets them (each optional until then): mode
--                                (MoonLayout.Mode), p (the panel's scale), type (MoonType), focus ({ first }: the
--                                GuiObject the tab wants focused after a tab switch), pane (the panel's item pane,
--                                MoonPaneRules.Pane: SHOP, OWNED and STORE show their item in it), preview (the panel's
--                                MoonPreview, MoonPreviewRules.Preview) and back (the shown tab's step back for B: true
--                                when it stepped back, so B closes the panel only when it returns false or is nil; MoonHud
--                                drops it before each draw, and the tab sets it)
-- Text roles and chip states are HudText's role and ring-role names.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonLook. Mirror of studio/player/client/MoonLook.luau in the project
-- folder.
local Amount = require("./Amount")
local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudLines = require("./HudLines")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local HudTracks = require("./HudTracks")
local MoonHudState = require("./MoonHudState")
local MoonLayout = require("./MoonLayout")
local MoonPaneRules = require("./MoonPaneRules")
local MoonPreviewRules = require("./MoonPreviewRules")
local MoonRules = require("./MoonRules")
local MoonType = require("./MoonType")

local MoonLook = {}

export type TextOptions = {
	strength: MoonType.Strength?,
	align: Enum.TextXAlignment?,
	keep: string?,
	compact: boolean?,
}

export type TrackOptions = {
	selected: number?,
	vertical: boolean?,
	padX: number?,
	pills: { [string]: boolean }?,
	padding: number?,
	gap: number?,
	line: number?,
	widths: { number }?,
	bare: boolean?,
	onSelect: ((index: number, label: string) -> ())?,
}

export type Look = {
	panelPad: number,
	sectionGap: number,
	rowGap: number,
	labelH: number,
	chipH: number,
	ringWidth: number,
	actionW: number,
	spendW: (price: number) -> number,
	nameKeep: string?,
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
	action: (f: Frame, a: MoonRules.Action, onTap: (() -> ())?, width: number?) -> GuiObject,
	tag: (parent: Instance, words: string, keep: string?) -> GuiObject,
	nameText: (f: Frame, name: string, maxW: number, keep: string?) -> TextLabel,
	highlight: (parent: Instance) -> Frame,
	warn: (f: Frame) -> GuiObject,
	connect: (b: Instance, connection: RBXScriptConnection) -> (),
	clear: (b: Frame) -> (),
	beforeClear: (box: GuiObject, fn: () -> ()) -> () -> (),
	text: (parent: Instance?, tier: MoonType.Tier, words: string, opts: TextOptions?) -> TextLabel,
	track: (parent: Instance?, labels: { string }, opts: TrackOptions?) -> HudTracks.Track,
}

export type Draw = {
	look: Look,
	state: MoonHudState.State,
	V: any,
	D: any,
	send: (...any) -> (),
	render: () -> (),
	mode: MoonLayout.Mode?,
	p: number?,
	type: typeof(MoonType)?,
	focus: { first: GuiObject? }?,
	pane: MoonPaneRules.Pane?,
	preview: MoonPreviewRules.Preview?,
	back: (() -> boolean)?,
}

local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

-- the frames and rows (Kit.MoonPanel's spacing)
local function frames(look: Look)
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
		local r = HudLines.rule(nil)
		r.AnchorPoint = Vector2.new(0, 0.5)
		r.Position = UDim2.fromScale(0, 0.5)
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
	-- a box's functions run before it is cleared, each under its own key until disconnected
	local before: { [Instance]: { [{}]: () -> () } } = {}
	function look.beforeClear(box: GuiObject, fn: () -> ()): () -> ()
		local fns = before[box]
		if fns == nil then
			fns = {}
			before[box] = fns
		end
		local key = {}
		fns[key] = fn
		return function()
			local now = before[box]
			if now ~= nil then
				now[key] = nil
				if next(now) == nil then
					before[box] = nil
				end
			end
		end
	end
	function look.clear(b: Frame)
		local fns = before[b]
		if fns ~= nil then
			for _, fn in table.clone(fns) do
				fn()
			end
		end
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
		local t = HudText.new("TextLabel", f, { size = "Label", role = role, keep = keep })
		t.Size = UDim2.new(1, -(room or 0), 1, 0)
		t.TextXAlignment = side
		Amount.into(t, text, { size = HudNames.TextSizeName.Label, role = role :: HudNames.TextRole }) -- a MOON amount in it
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
		local ring = HudChips.ring(c)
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

-- the shared components (see the header)
local ROLE, LOOK, STATE, ACT = HudText.Role, MoonRules.Look, HudNames.State, MoonRules.Act
local CENTRE = Enum.TextXAlignment.Center
local RIGHT_MIDDLE = Vector2.new(1, 0.5)
local LEFT_MIDDLE = Vector2.new(0, 0.5)

-- an Action's look as a chip's state
local CHIP_STATE: { [string]: HudNames.State } = {
	[LOOK.Lit] = STATE.Lit,
	[LOOK.Rest] = STATE.Rest,
	[LOOK.Unavailable] = STATE.Unavailable,
}

-- the Actions that spend: a Buy or a Send, its button SpendRing (MOON) or RobuxRing (a Robux spend, Action.robux); every other
-- action the default (HudChips.chip's)
local SPENDS: { [string]: boolean } = table.freeze({ [ACT.Buy] = true, [ACT.Send] = true })

local function roleOf(a: MoonRules.Action): HudNames.ButtonRole?
	if SPENDS[a.act] ~= true then
		return nil
	end
	return if a.robux == true then HudNames.ButtonRole.RobuxRing else HudNames.ButtonRole.SpendRing
end

-- inst at row f's right end, centred down it
local function rightEnd(inst: GuiObject, f: Frame)
	inst.AnchorPoint = RIGHT_MIDDLE
	inst.Position = UDim2.fromScale(1, 0.5)
	inst.Parent = f
end

local function parts(look: Look)
	function look.action(f: Frame, a: MoonRules.Action, onTap: (() -> ())?, width: number?): GuiObject
		local w = if width ~= nil then width else look.actionW
		local state: HudNames.State? = CHIP_STATE[a.look]
		if state == nil then -- Status: words in the column, no button
			local t = HudText.new("TextLabel", nil, { text = a.text, size = HudText.Size.Label, role = ROLE.Secondary })
			t.TextXAlignment = CENTRE
			t.Size = UDim2.new(0, w, 1, 0)
			rightEnd(t, f)
			return t
		end
		local chip = HudChips.chip(nil, {
			kind = HudNames.ChipKind.RowAction,
			text = a.text,
			state = state,
			role = roleOf(a),
			width = w,
			onActivated = onTap,
		})
		rightEnd(chip.root, f)
		return chip.root
	end
	function look.tag(parent: Instance, text: string, keep: string?): GuiObject
		local tag = HudChips.tag(nil, text, { keep = keep })
		look.place(tag.root, parent)
		return tag.root
	end
	function look.nameText(f: Frame, name: string, maxW: number, keep: string?): TextLabel
		local t =
			HudText.new("TextLabel", nil, { text = name, size = HudText.Size.Chip, role = ROLE.Primary, keep = keep })
		t.Size = UDim2.new(0, maxW, 1, 0)
		t.TextXAlignment = LEFT
		t.TextWrapped = false
		t.TextTruncate = Enum.TextTruncate.AtEnd
		t.AnchorPoint = LEFT_MIDDLE
		t.Position = UDim2.fromScale(0, 0.5)
		t.Parent = f
		return t
	end
	function look.highlight(parent: Instance): Frame
		-- a holder in parent's list, so the row's side margin (its Position) holds
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromScale(1, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		local row = HudLines.highlight(holder)
		look.list(row, look.rowGap)
		look.place(holder, parent)
		return row
	end
	function look.warn(f: Frame): GuiObject
		local icon = HudIcons.new(f, HudIcons.Name.warn, { size = HudNames.IconSize.M })
		rightEnd(icon, f)
		return icon
	end
end

-- the MOON tiers and the selection track (see the header)
local function tiers(look: Look, V: any, D: any)
	function look.text(parent: Instance?, tier: MoonType.Tier, text: string, opts: TextOptions?): TextLabel
		local o: TextOptions = if opts ~= nil then opts else {}
		local t = MoonType.look(tier, o.strength)
		local made: HudText.Options = { size = t.size, role = t.role, keep = o.keep }
		local label: TextLabel = HudText.new("TextLabel", nil, made)
		label.Size = UDim2.new()
		label.AutomaticSize = Enum.AutomaticSize.XY
		label.TextWrapped = false
		label.TextXAlignment = if tier == MoonType.Tier.Tag then RIGHT elseif o.align ~= nil then o.align else LEFT
		Amount.into(label, text, t)
		if o.compact == true and tier == MoonType.Tier.Figure then
			HudText.scale(label, MoonType.figureScale(D, V))
		end
		label.Parent = parent
		return label
	end
	function look.track(parent: Instance?, labels: { string }, opts: TrackOptions?): HudTracks.Track
		local o: TrackOptions = if opts ~= nil then opts else {}
		return HudTracks.track(parent, {
			labels = labels,
			height = D.TargetHeight,
			padX = if o.vertical == true then nil elseif o.padX ~= nil then o.padX else V.TabPaddingX,
			selected = o.selected,
			vertical = o.vertical,
			pill = V.New,
			pillPadX = V.NewPillIndexPaddingX,
			pills = o.pills,
			padding = o.padding,
			gap = o.gap,
			line = o.line,
			widths = o.widths,
			bare = o.bare,
			onSelect = o.onSelect,
		})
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
		actionW = D.RowActionWidth,
		nameKeep = nil,
		round = UDim.new(0.5, 0),
		cardCorner = UDim.new(0, V.CornerRadius),
	} :: Look
	function look.spendW(price: number): number
		return MoonRules.spendWidth(price, V, D.RowActionWidth, D.TextAdvanceEstimate)
	end
	frames(look)
	words(look, D)
	parts(look)
	tiers(look, V, D)
	return look
end

return table.freeze(MoonLook)
