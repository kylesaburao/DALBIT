--!strict
-- The MOON panel's ALBUM tab (README section 30; brief 36 panel 08; brief 61 S6, the Album and PhoneAlbum boards): the
-- star roster's cards AlbumColumns across (MoonRules.album, MoonRules.grid), a section's heading over its cards (the
-- solo stars under STARS, a group under its name, each with its SetFormat count; MoonAlbumFace.headings); each card as
-- MoonAlbumFace draws it: a collected card is its living photocard (ReplicatedStorage.DalbitCeleb.LivingCard: the
-- star's card design with the 3D person on its front, the user's answers 7 and 15) inside the card's ring and
-- padding, still until the cursor crosses it (where the budget allows), a missing one its faint ring round the Missing
-- glyph. A tap on a collected card selects it. A wide panel (draw.mode Wide) puts the pane (MoonAlbumPane) in the lane
-- at the grid's right: the selected card, else the first collected, large, with its name, group and role (Kit.Celeb.Stars
-- `role`, item 110), COLLECTED and its day, FLIP (turns the pane's card to its back and again to its front) and HOLD
-- (lit while the character holds the card: its HeldKind and HeldItem attributes, Kit.Profile.Held, MoonRules.heldCard; a
-- tap on it puts the card away). A phone shows the grid alone, and a tap opens the large card with the same details and
-- BACK. NOTHING YET with no cards. The tab is pane-sized (the "Pane" sizing MoonHud registers it with): the panel's
-- width and the content's height.
--   MoonAlbumTab.new(look, player) -> Album   once per panel (MoonHud), for player's living cards
--   album.render(b, draw)   tab box b drawn from draw.state (b already cleared by look.clear)
--   album.hide()            the tab is off screen (the panel closed or another tab shown): every living card still and
--                           out of the box, so no view runs hidden, and a phone's large card closed
--   album.destroy()         the living cards and their holders gone, the box's beforeClear disconnected (the HUD's GUI
--                           going)
-- The living cards: one LivingCard for the album's life, one holder Frame per collected star in the grid and one for
-- the pane's card, kept across draws (MoonAlbumFace.kept); each draw puts a holder in its new card and sets its side
-- and live. The live budget is MoonAlbumFace.live over MoonPreviewRules.cap(draw.mode): the pane's card, and in Wide a
-- hovered grid card. Before MoonHud clears the box (look.beforeClear) the holders are taken out of it, so they outlive
-- the rows; a star no longer collected has its card and holder destroyed (MoonAlbumFace.dropped). A collected star
-- LivingCard doesn't know (no Kit.Celeb.Stars entry) keeps the drawn words, its name over its group or COLLECTED and its
-- day on its back, warned once per star. A draw with no draw.mode is laid out as Compact (the narrow panel).
-- HOLD sends the profile server's Hold action (Kit.Profile.Actions; the card's id, or nil to put it away) through draw.send.
-- The buttons and the icons are MoonAlbumParts' (the shared components' seam).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumTab. Mirror of studio/player/client/MoonAlbumTab.luau in
-- the project folder.
local Players = game:GetService("Players")

local CelebNames = require("../DalbitCeleb/CelebNames")
local Kit = require("../DalbitShared/Kit")
local LivingCard = require("../DalbitCeleb/LivingCard")

local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonAlbumFace = require("./MoonAlbumFace")
local MoonAlbumPane = require("./MoonAlbumPane")
local MoonAlbumParts = require("./MoonAlbumParts")
local MoonHeadings = require("./MoonHeadings")
local MoonHudState = require("./MoonHudState")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonPreviewRules = require("./MoonPreviewRules")
local MoonRules = require("./MoonRules")
local MoonType = require("./MoonType")

type Draw = MoonLook.Draw
type Look = MoonLook.Look
type Parts = MoonAlbumParts.Parts
type Alive = MoonAlbumFace.Living
type Held = { holder: Frame, handle: LivingCard.Handle, hover: boolean }
export type Album = {
	render: (b: Frame, draw: Draw) -> (),
	hide: () -> (),
	destroy: () -> (),
}
-- the album's living cards across draws: one holder and handle per collected star, and the pane's
type Cards = {
	place: (card: GuiObject, starId: string, alive: Alive, hover: boolean) -> (),
	pane: (slot: GuiObject, starId: string, alive: Alive) -> (),
	clearPane: () -> (),
	keep: (sections: { MoonRules.AlbumSection }) -> (),
	known: (c: MoonRules.Card) -> boolean,
	watch: (b: Frame) -> (),
	hide: () -> (),
	destroy: () -> (),
}
-- what the album remembers between draws: the selected card, and the box it is drawn in
type Memory = { selected: string? }

local MoonAlbumTab = {}

local CENTRE = Enum.TextXAlignment.Center
local ACTIONS = Kit.Profile.Actions -- the profile server's Request actions
local ICON, ICON_SIZE = MoonAlbumParts.Icon, MoonAlbumParts.IconSize
local ROLE, SIZE = HudText.Role, HudText.Size
local SIDE = CelebNames.Face -- LivingCard's sides
local TIER = MoonType.Tier
local STATE = HudNames.State
local MIDDLE = 0.5

-- the card the character holds (MoonRules.heldCard), nil when none
local function heldCard(V: any): string?
	local character = Players.LocalPlayer.Character
	if character == nil then
		return nil
	end
	return MoonRules.heldCard(
		character:GetAttribute(V.HeldKindAttribute),
		character:GetAttribute(V.HeldItemAttribute),
		V
	)
end

-- a card's line of words: centred across it, wrapping; the missing glyph at MissingGlyphSize (the Control size scaled),
-- the rest LabelTextSize
local function cardLine(look: Look, into: Frame, l: MoonAlbumFace.Line)
	local size = if l.large then SIZE.Control else SIZE.Label
	local t = HudText.new("TextLabel", nil, { text = l.words, size = size, role = l.role, lines = true }) :: TextLabel
	if l.large then
		HudText.scale(t, Kit.MoonPanel.MissingGlyphScale)
	end
	t.Size = UDim2.fromScale(1, 0)
	t.TextWrapped = true
	t.TextXAlignment = CENTRE
	look.place(t, into)
end

-- a section's grid: cards cardW by cardH, RowGap apart, `columns` across from the heading's left edge, filling left to
-- right (board-check R2-4: a short set is not centred, nor any set inset)
local function grid(look: Look, sec: Frame, cardW: number, cardH: number, columns: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(cardW, cardH)
	g.CellPadding = UDim2.fromOffset(look.rowGap, look.rowGap)
	g.FillDirectionMaxCells = columns
	g.HorizontalAlignment = Enum.HorizontalAlignment.Left
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = f
	look.place(f, sec)
	return f
end

-- a card's words (the crescent over them on its back), centred in a frame across the card inside its padding
local function cardWords(look: Look, parts: Parts, card: GuiObject, face: MoonAlbumFace.Face)
	local words = Instance.new("Frame")
	words.BackgroundTransparency = 1
	words.Size = UDim2.fromScale(1, 1)
	local list = look.list(words, look.rowGap)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	words.Parent = card
	if face.crescent then
		look.place(parts.icon(words, ICON.Moon, ICON_SIZE.Medium), words)
	end
	for _, l in face.lines do
		cardLine(look, words, l)
	end
end

-- a holder for a star's living card, filling the card inside its padding. Neither the holder nor anything LivingCard
-- paints in it (Frames, TextLabels, a ViewportFrame) is a button or Active, so a tap falls through to the card's
-- Activated, while the cursor's MouseEnter, MouseMoved and MouseLeave reach the holder for the hover turn
local function newHolder(): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Active = false
	holder.Size = UDim2.fromScale(1, 1)
	return holder
end

local function sideOf(alive: Alive): CelebNames.Side
	return if alive.back then SIDE.Back else SIDE.Front
end

-- the pane's living card: its star, holder and handle
type PaneHeld = { starId: string, holder: Frame, handle: LivingCard.Handle }

-- the album's living cards for player: one LivingCard, a holder per collected star kept across draws
local function newCards(look: Look, player: Player): Cards
	local living = LivingCard.new({ Kit = Kit, player = player })
	local held: { [string]: Held } = {}
	local paneHeld: PaneHeld? = nil
	local warned: { [string]: true } = {}
	local unwatch: (() -> ())? = nil
	local cards = {} :: Cards
	-- every holder out of the box and still (before a clear, or with the tab off screen)
	local function takeOut()
		for _, h in held do
			h.handle.setLive(false)
			h.holder.Parent = nil
		end
		if paneHeld ~= nil then
			paneHeld.handle.setLive(false)
			paneHeld.holder.Parent = nil
		end
	end
	local function dropPane()
		if paneHeld ~= nil then
			paneHeld.handle.destroy()
			paneHeld.holder:Destroy()
			paneHeld = nil
		end
	end
	function cards.place(card: GuiObject, starId: string, alive: Alive, hover: boolean)
		local old: Held? = held[starId]
		if old ~= nil and old.hover ~= hover then
			old.handle.destroy()
			old.holder:Destroy()
			old = nil
		end
		local h: Held
		if old == nil then
			local holder = newHolder()
			holder.Parent = card -- in the card first, so the paint reads its size
			h = {
				holder = holder,
				handle = living.mount(holder, starId, { side = sideOf(alive), hover = hover }),
				hover = hover,
			}
			held[starId] = h
		else
			h = old
			h.holder.Parent = card
			h.handle.setSide(sideOf(alive))
		end
		h.handle.setLive(alive.live)
	end
	function cards.pane(slot: GuiObject, starId: string, alive: Alive)
		local p = paneHeld
		if p ~= nil and p.starId ~= starId then
			dropPane()
			p = nil
		end
		if p == nil then
			local holder = newHolder()
			holder.Parent = slot
			p = { starId = starId, holder = holder, handle = living.mount(holder, starId, { side = sideOf(alive) }) }
			paneHeld = p
		else
			p.holder.Parent = slot
			p.handle.setSide(sideOf(alive))
		end
		(p :: PaneHeld).handle.setLive(alive.live)
	end
	cards.clearPane = dropPane
	function cards.keep(sections: { MoonRules.AlbumSection })
		local kept = MoonAlbumFace.kept(sections, Kit.Celeb.Stars)
		for _, id in MoonAlbumFace.dropped(held, kept) do
			held[id].handle.destroy()
			held[id].holder:Destroy()
			held[id] = nil
		end
		if paneHeld ~= nil and kept[paneHeld.starId] == nil then
			dropPane()
		end
	end
	function cards.known(c: MoonRules.Card): boolean
		local known = Kit.Celeb.Stars[c.id] ~= nil
		if c.collected and not known and warned[c.id] == nil then
			warned[c.id] = true
			warn("MoonAlbumTab: no Kit.Celeb.Stars entry for " .. c.id .. "; its album card shows its words")
		end
		return known
	end
	-- the box's clears take the holders out first (one watch, on the box the album is drawn in)
	function cards.watch(b: Frame)
		if unwatch == nil then
			unwatch = look.beforeClear(b, takeOut)
		end
	end
	cards.hide = takeOut
	function cards.destroy()
		if unwatch ~= nil then
			unwatch()
			unwatch = nil
		end
		living.destroy()
		for _, h in held do
			h.holder:Destroy()
		end
		table.clear(held)
		if paneHeld ~= nil then
			paneHeld.holder:Destroy()
			paneHeld = nil
		end
	end
	return cards
end

-- a section's heading, a ListLineHeight row (a section title's): its words (Title) with its set (Tag) at the right, in
-- the row's words frame (MoonHeadings: hidden while the row is partly past a scroll edge)
local function headingRow(look: Look, sec: Frame, h: MoonAlbumFace.Heading)
	local f = MoonHeadings.words(look.row(sec, Kit.Display.ListLineHeight))
	local words = look.text(f, TIER.Title, h.words)
	words.AnchorPoint, words.Position = Vector2.new(0, MIDDLE), UDim2.fromScale(0, MIDDLE)
	local set = look.text(f, TIER.Tag, h.set)
	set.AnchorPoint, set.Position = Vector2.new(1, MIDDLE), UDim2.fromScale(1, MIDDLE)
end

-- a clear frame across its parent, as tall as its children, listing them down (or across, `across`) `gap` apart; the
-- children centred across it when `centred`
local function stack(look: Look, parent: Instance, gap: number, across: boolean, centred: boolean): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	local list = look.list(f, gap, across)
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	if centred then
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	end
	look.place(f, parent)
	return f
end

-- what a draw's grid cards need: whether they mount hover-capable, whether the panel is wide, the shown card
type Grid = { hover: boolean, wide: boolean, shown: string? }
type Context = { draw: Draw, parts: Parts, cards: Cards, memory: Memory, grid: Grid }

-- one card in the grid as MoonAlbumFace draws it, a tap on a collected one selecting it
local function cardButton(
	b: Frame,
	into: Frame,
	c: MoonRules.Card,
	parts: Parts,
	draw: Draw,
	cards: Cards,
	g: Grid,
	memory: Memory
)
	local look, D, V = draw.look, draw.D, draw.V
	local face = MoonAlbumFace.face(c, false, V)
	local alive = MoonAlbumFace.gridLiving(c, cards.known(c))
	local card = HudText.new("TextButton", nil, { text = "" }) :: TextButton
	card.BackgroundColor3 = D.Button
	card.BackgroundTransparency = if face.glass then D.ButtonTransparency else 1 -- a missing card: its ring alone
	card.BorderSizePixel = 0
	look.corner(card, look.cardCorner)
	local ringState: HudNames.State = if g.shown == c.id then STATE.Lit else face.state
	local ring = parts.ring(card, ringState)
	look.padAll(card, look.rowGap)
	if alive == nil then
		cardWords(look, parts, card, face)
	end
	if alive == nil and face.star then
		local star = parts.icon(card, ICON.Star, ICON_SIZE.Small)
		star.AnchorPoint = Vector2.new(1, 0)
		star.Position = UDim2.fromScale(1, 0) -- the top right corner, RowGap in (the card's padding)
	end
	look.place(card, into)
	if alive ~= nil then
		cards.place(card, c.id, alive, g.hover) -- once the card is in the grid, so the paint reads its size
	end
	if g.wide and c.collected and ringState ~= STATE.Lit then
		local rest = ring.Transparency
		look.connect(
			b,
			card.MouseEnter:Connect(function()
				ring.Transparency = V.CardHoverRingTransparency
			end)
		)
		look.connect(
			b,
			card.MouseLeave:Connect(function()
				ring.Transparency = rest
			end)
		)
	end
	look.connect(
		b,
		card.Activated:Connect(function()
			if c.collected then
				memory.selected = c.id
				draw.render()
			end
		end)
	)
end

-- the grid: each section's heading over its cards, in `lane` (a frame `laneW` px wide)
local function drawGrid(b: Frame, lane: Frame, laneW: number, album: { MoonRules.AlbumSection }, ctx: Context)
	local draw, parts, g = ctx.draw, ctx.parts, ctx.grid
	local look, V = draw.look, draw.V
	local cardW, cardH = MoonRules.grid(laneW, V) -- from the left edge, any slack at the right
	for i, heading in MoonAlbumFace.headings(album, V) do
		if i > 1 then
			look.row(lane, look.rowGap) -- the gap between two sections
		end
		headingRow(look, lane, heading)
		local into = grid(look, lane, cardW, cardH, V.AlbumColumns)
		for _, c in album[i].cards do
			cardButton(b, into, c, parts, draw, ctx.cards, g, ctx.memory)
		end
	end
end

-- the shown card in its frame (the living card, or its words), details under or beside it
local function drawPane(into: Frame, card: MoonRules.Card, ctx: Context, compact: boolean)
	local draw, parts, cards, memory = ctx.draw, ctx.parts, ctx.cards, ctx.memory
	local look, state, V = draw.look, draw.state, draw.V
	local flipped = state.flipped[card.id] == true
	local frame = MoonAlbumPane.card(draw, parts, into)
	local alive = MoonAlbumFace.paneLiving(card, flipped, cards.known(card))
	if alive ~= nil then
		cards.pane(frame, card.id, alive)
	else
		cards.clearPane()
		cardWords(look, parts, frame, MoonAlbumFace.face(card, flipped, V))
	end
	local pane = MoonAlbumFace.pane(card, MoonAlbumFace.role(card.id, Kit.Celeb.Stars), V)
	local details = MoonAlbumPane.details(draw, parts, into, pane, {
		flip = function()
			MoonHudState.flipCard(state, card.id)
			draw.render()
		end,
		hold = function()
			draw.send(ACTIONS.Hold, if card.held then nil else card.id)
		end,
		back = if compact
			then function()
				memory.selected = nil
				draw.render()
			end
			else nil,
	})
	if compact then
		local w = MoonAlbumPane.cardSize(V)
		details.Size = UDim2.new(1, -(w + V.ColumnGap), 0, 0)
	end
end

-- the tab drawn into box b from draw.state, the living cards from `cards`
-- the tab's layout in box b: a wide panel's grid lane and pane lane, a phone's large card or its grid alone
local function layout(
	b: Frame,
	album: { MoonRules.AlbumSection },
	shown: MoonRules.Card?,
	picked: MoonRules.Card?,
	ctx: Context
)
	local draw, cards = ctx.draw, ctx.cards
	local look, state, V = draw.look, draw.state, draw.V
	if ctx.grid.wide then
		local lanes = MoonAlbumFace.lanes(state.panelW, V)
		local root = stack(look, b, V.ColumnGap, true, false)
		local gridLane = stack(look, root, look.rowGap, false, false)
		gridLane.Size = UDim2.fromOffset(lanes.grid, 0)
		drawGrid(b, gridLane, lanes.grid, album, ctx)
		local paneLane = stack(look, root, V.PaneGap, false, true)
		paneLane.Size = UDim2.fromOffset(lanes.pane, 0)
		if shown ~= nil then
			drawPane(paneLane, shown, ctx, false)
		else
			cards.clearPane()
			look.note(paneLane, ROLE.Secondary, V.NothingOwned)
		end
	elseif picked ~= nil then
		drawPane(stack(look, b, V.ColumnGap, true, false), picked, ctx, true)
	else
		cards.clearPane()
		local root = stack(look, b, look.rowGap, false, false)
		-- the panel's content box (MoonLayout.inset) less the scroller's pad and bar lane
		local inset = MoonLayout.inset(state.mode, V, draw.D)
		drawGrid(b, root, state.panelW - 2 * inset - V.ScrollPad - V.ScrollLane, album, ctx)
	end
end

local function render(b: Frame, draw: Draw, cards: Cards, memory: Memory)
	local look, state, V = draw.look, draw.state, draw.V
	cards.watch(b)
	local view = state.view
	if view == nil then
		look.note(b, ROLE.Disabled, V.Unavailable)
		return
	end
	local album = MoonRules.album(state.stars, view, heldCard(V), V)
	cards.keep(album)
	if #album == 0 then
		look.note(b, ROLE.Secondary, V.NothingOwned)
		return
	end
	local mode: MoonLayout.Mode = if draw.mode ~= nil then draw.mode else MoonLayout.Mode.Compact
	local wide = mode == MoonLayout.Mode.Wide
	local budget = MoonAlbumFace.live(MoonPreviewRules.cap(mode, V), true, true)
	local picked = MoonAlbumFace.picked(album, memory.selected)
	memory.selected = if picked ~= nil then picked.id else nil
	local shown = if wide then MoonAlbumFace.shown(album, memory.selected) else picked
	local ctx: Context = {
		draw = draw,
		parts = MoonAlbumParts.new(look),
		cards = cards,
		memory = memory,
		grid = { hover = budget.hover, wide = wide, shown = if shown ~= nil then shown.id else nil },
	}
	layout(b, album, shown, picked, ctx)
end

function MoonAlbumTab.new(look: Look, player: Player): Album
	local cards = newCards(look, player)
	local memory: Memory = { selected = nil }
	return {
		render = function(b: Frame, draw: Draw)
			render(b, draw, cards, memory)
		end,
		hide = function()
			memory.selected = nil
			cards.hide()
		end,
		destroy = cards.destroy,
	}
end

MoonAlbumTab.held = heldCard
function MoonAlbumTab.portrait(player: Player, into: Frame, card: MoonRules.Card, back: boolean): () -> ()
	local living = LivingCard.new({ Kit = Kit, player = player })
	local handle = living.mount(into, card.id, { side = if back then SIDE.Back else SIDE.Front, hover = false })
	return handle.destroy
end
return table.freeze(MoonAlbumTab)
