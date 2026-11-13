--!strict
-- The MOON panel's item cards and STORE's icon tiles (brief 61 items 108 and 124; the boards Shop, Owned, Store and
-- Inputs): one button per item, its parts placed by MoonParts (pure), its words on MoonType's tiers through HudText,
-- every look value Kit.Display's (HudLook) or Kit.MoonPanel's (opts.V). Sizes are px at ReferenceHeight: put a card
-- under its panel's UIScale.
--   MoonCard.State             MoonParts.CardState: Rest, Hover, Selected, Focus, Dim
--   MoonCard.new(parent?, opts) -> Card   a card CardHeight tall (opts.height; a phone's Card PhoneCardHeight) and its
--     parent's width (root.Size is the caller's to change, a grid's cell): the picture slot (`card.picture`, a Frame
--     CardPicture tall (opts.picture; a phone's Card PhoneCardPicture) that the preview or icon fills,
--     CardGap in from the top and sides of the ring's inner edge (RingWidth + CardGap from the box's: the boards'
--     border 2 and padding 8), the track's faint face), the NEW pill (HudChips.pill Small, Kit.MoonPanel.New)
--     at the picture's top left when opts.isNew, the name (ITEM tier, one line) under it, then the price (VALUE at Rest)
--     at the left and the mark (TAG) at the right. The house Card's glass face (Led at TrackFillTransparency, HudCard's
--     resting face: the boards' .06 fill on Shop, PhoneShop and Tablet), a RingWidth ring inside its box (the boards'
--     border-box: a grid's CardGap shows whole between two rings), CornerRadius corners, the Led focus ring
--     (HudChips.focus).
--   MoonCard.tile(parent?, opts) -> Card   STORE's tile, TileHeight tall (opts.height: a compact item tile's
--     CompactCardHeight): the icon square (TileIcon) at the left, centred down it
--     (`card.picture`; an ImageLabel of opts.image when given, else HudIcons' opts.glyph, else empty: the upload is
--     pending), then the name with its NEW pill (HudChips.tag, NewPillIndexPaddingX) over the price and the mark; the
--     name truncates before the pill (MoonParts.tileNameRoom).
--   opts: name, price?, mark?, isNew?, keep? (a HudText.Keep reason for the name), height?, picture?, V (Kit.MoonPanel
--     by name),
--     onActivated?, onHover?(on) (the mouse over it, or the gamepad's focus on it: the live preview's cue).
--   card.state(state)          its state: Rest the resting ring on the glass face; Hover the ring at
--     CardHoverRingTransparency; Selected the lit ring over the Led face at HighlightTransparency; Focus as Rest (the
--     focus ring shows it); Dim as Rest with its name and price Disabled. A mouse over a Rest or Focus card shows Hover
--     until it leaves.
--   card.destroy()             its connections ended, its root destroyed.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonCard. Mirror of studio/player/client/MoonCard.luau in the project
-- folder.
local Kit = require("../DalbitShared/Kit")

local Amount = require("./Amount")
local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonParts = require("./MoonParts")
local MoonType = require("./MoonType")

local N = HudLook.Name
local STATE = MoonParts.CardState
local TIER, STRENGTH = MoonType.Tier, MoonType.Strength
local CLEAR = 1
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

-- Kit.MoonPanel, as far as a card reads it
export type Panel = MoonParts.Panel & {
	New: string,
	CardHoverRingTransparency: number,
}

export type Options = {
	name: string,
	price: string?,
	mark: string?,
	isNew: boolean?,
	keep: string?,
	V: Panel,
	onActivated: (() -> ())?,
	onHover: ((on: boolean) -> ())?,
	image: string?,
	glyph: string?,
	height: number?,
	picture: number?,
}

export type Card = {
	root: TextButton,
	picture: Frame,
	name: TextLabel,
	price: TextLabel,
	mark: TextLabel,
	pill: Frame?,
	ring: UIStroke,
	current: MoonParts.CardState,
	state: (state: MoonParts.CardState) -> (),
	destroy: () -> (),
}

local MoonCard = {}

MoonCard.State = STATE

-- Kit.Display's spacing as MoonParts reads it
local function display(): MoonParts.Display
	return Kit.Display
end

-- words on a tier, one line, in `parent`
local function words(parent: GuiObject, tier: MoonType.Tier, text: string, side: Enum.TextXAlignment, keep: string?)
	local t = MoonType.look(tier)
	local made: HudText.Options = { size = t.size, role = t.role, keep = keep }
	local label: TextLabel = HudText.new("TextLabel", nil, made)
	label.TextWrapped = false
	label.TextXAlignment = side
	Amount.into(label, text, t) -- a price or a mark may be a MOON amount
	label.Parent = parent
	return label
end

-- the button every card and tile is: the glass face, CornerRadius corners, its ring inside its box, the Led focus ring
local function button(height: number): (TextButton, UIStroke)
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	root.BackgroundColor3 = HudLook.color(N.Led)
	root.BackgroundTransparency = HudLook.number(N.TrackFillTransparency)
	root.BorderSizePixel = 0
	root.AutoButtonColor = false
	root.Size = UDim2.new(1, 0, 0, height)
	HudLook.corner(root, HudLook.number(N.CornerRadius))
	HudChips.focus(root)
	local ring = HudText.ring(root, HudText.RingRole.Rest)
	ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	return root, ring
end

-- a picture or icon slot: the track's faint face, its corners a Unit tighter than the card's
local function slot(parent: GuiObject): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = HudLook.color(N.Led)
	f.BackgroundTransparency = HudLook.number(N.TrackFillTransparency)
	f.BorderSizePixel = 0
	HudLook.corner(f, HudLook.number(N.CornerRadius) - HudLook.number(N.Unit))
	f.Parent = parent
	return f
end

-- a card's paint in a state: its ring, its face, and its name's and price's strength
local function paint(card: Card, state: MoonParts.CardState, V: Panel)
	local ring = HudLook.number(N.RingTransparency)
	if state == STATE.Hover then
		ring = V.CardHoverRingTransparency
	elseif state == STATE.Selected then
		ring = HudLook.number(N.RingLitTransparency)
	end
	card.ring.Transparency = ring
	card.root.BackgroundTransparency = if state == STATE.Selected
		then HudLook.number(N.HighlightTransparency)
		else HudLook.number(N.TrackFillTransparency)
	local dim = state == STATE.Dim
	HudText.role(card.name, MoonType.look(TIER.Item, if dim then STRENGTH.Dim else nil).role)
	HudText.role(card.price, MoonType.look(TIER.Value, if dim then STRENGTH.Dim else STRENGTH.Rest).role)
end

-- the card's state and its hover and focus watch; the connections end with card.destroy
local function wire(card: Card, opts: Options)
	local base: MoonParts.CardState = STATE.Rest
	local over = false
	local function show()
		local hovering = over and (base == STATE.Rest or base == STATE.Focus)
		card.current = if hovering then STATE.Hover else base
		paint(card, card.current, opts.V)
	end
	function card.state(state: MoonParts.CardState)
		base = state
		show()
	end
	-- the live cue: the mouse over the card or the gamepad's focus on it (the focus paints nothing: its ring shows it)
	local focused, live = false, false
	local function cue()
		local now = over or focused
		if now ~= live then
			live = now
			if opts.onHover ~= nil then
				opts.onHover(now)
			end
		end
	end
	local function hover(on: boolean)
		over = on
		show()
		cue()
	end
	local function focus(on: boolean)
		focused = on
		cue()
	end
	local held: { RBXScriptConnection } = {
		card.root.MouseEnter:Connect(function()
			hover(true)
		end),
		card.root.MouseLeave:Connect(function()
			hover(false)
		end),
		card.root.SelectionGained:Connect(function()
			focus(true)
		end),
		card.root.SelectionLost:Connect(function()
			focus(false)
		end),
	}
	if opts.onActivated ~= nil then
		table.insert(held, card.root.Activated:Connect(opts.onActivated))
	end
	function card.destroy()
		for _, c in held do
			c:Disconnect()
		end
		table.clear(held)
		card.root:Destroy()
	end
	show()
end

-- the price at the left of a band and the mark at its right
local function priceRow(parent: GuiObject, opts: Options): (TextLabel, TextLabel)
	local price = words(parent, TIER.Value, if opts.price ~= nil then opts.price else "", LEFT)
	local mark = words(parent, TIER.Tag, if opts.mark ~= nil then opts.mark else "", RIGHT)
	price.Size, mark.Size = UDim2.fromScale(1, 1), UDim2.fromScale(1, 1)
	return price, mark
end

-- a frame across `parent` at `top`, `height` tall, inset `padX` each side
local function band(parent: GuiObject, top: number, height: number, padX: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(padX, top)
	f.Size = UDim2.new(1, -2 * padX, 0, height)
	f.Parent = parent
	return f
end

function MoonCard.new(parent: Instance?, opts: Options): Card
	local V = opts.V
	local rows = MoonParts.cardRows(display(), V, opts.picture)
	local root, ring = button(if opts.height ~= nil then opts.height else V.CardHeight)
	local picture = slot(root)
	picture.Position = UDim2.fromOffset(rows.inset, rows.inset)
	picture.Size = UDim2.new(1, -2 * rows.inset, 0, rows.picture)
	local pill: Frame? = nil
	if opts.isNew == true then
		local p = HudChips.pill(picture, { text = V.New, size = HudNames.PillSize.Small })
		local gap = HudLook.number(N.RowGap)
		p.root.Position = UDim2.fromOffset(gap, gap)
		pill = p.root
	end
	local name = words(band(root, rows.nameTop, rows.nameHeight, rows.padX), TIER.Item, opts.name, LEFT, opts.keep)
	name.Size = UDim2.fromScale(1, 1)
	local price, mark = priceRow(band(root, rows.priceTop, rows.priceHeight, rows.padX), opts)
	local card = {
		root = root,
		picture = picture,
		name = name,
		price = price,
		mark = mark,
		pill = pill,
		ring = ring,
		current = STATE.Rest,
	} :: Card
	wire(card, opts)
	root.Parent = parent
	return card
end

-- a tile's icon: the uploaded image, else the house glyph, else the empty slot
local function icon(picture: Frame, opts: Options)
	if opts.image ~= nil then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = CLEAR
		img.Size = UDim2.fromScale(1, 1)
		img.Image = opts.image
		img.Parent = picture
	elseif opts.glyph ~= nil then
		local g = HudIcons.new(picture, opts.glyph, { size = HudNames.IconSize.M, role = HudText.Role.Secondary })
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.5, 0.5)
	end
end

-- a tile's name row: the name filling the row, and its NEW pill (the index's tag) RowGap after it at the row's right;
-- the name truncates at the end of its room, so it never runs under the pill (MoonParts.tileNameRoom)
local function nameRow(column: Frame, opts: Options, height: number): (TextLabel, Frame?)
	local row = band(column, 0, height, 0)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, HudLook.number(N.RowGap))
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	local name = words(row, TIER.Item, opts.name, LEFT, opts.keep)
	name.Size = UDim2.fromScale(0, 1)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = name
	if opts.isNew ~= true then
		return name, nil
	end
	local tag = HudChips.tag(row, opts.V.New, { padX = opts.V.NewPillIndexPaddingX })
	tag.root.LayoutOrder = 1
	return name, tag.root
end

function MoonCard.tile(parent: Instance?, opts: Options): Card
	local V, D = opts.V, display()
	local t, rows = MoonParts.tileRows(D, V), MoonParts.cardRows(D, V)
	local root, ring = button(if opts.height ~= nil then opts.height else V.TileHeight)
	local picture = slot(root)
	picture.AnchorPoint = Vector2.new(0, 0.5)
	picture.Position = UDim2.new(0, t.inset, 0.5, 0)
	picture.Size = UDim2.fromOffset(t.icon, t.icon)
	icon(picture, opts)
	local left = t.inset + t.icon + t.gap
	local column = Instance.new("Frame")
	column.BackgroundTransparency = CLEAR
	column.BorderSizePixel = 0
	column.AnchorPoint = Vector2.new(0, 0.5)
	column.Position = UDim2.new(0, left, 0.5, 0)
	column.Size = UDim2.new(1, -(left + t.right), 0, rows.nameHeight + D.Unit + rows.priceHeight)
	column.Parent = root
	local name, pill = nameRow(column, opts, rows.nameHeight)
	local price, mark = priceRow(band(column, rows.nameHeight + D.Unit, rows.priceHeight, 0), opts)
	local card = {
		root = root,
		picture = picture,
		name = name,
		price = price,
		mark = mark,
		pill = pill,
		ring = ring,
		current = STATE.Rest,
	} :: Card
	wire(card, opts)
	root.Parent = parent
	return card
end

return table.freeze(MoonCard)
