--!strict
-- The MOON panel's ALBUM tab (README section 30; brief 36 panel 08): the star roster's cards in a grid AlbumColumns
-- across, centred (MoonRules.album, MoonRules.grid), a group's members as a set under its name and SetFormat (the set
-- Secondary, MoonStatsRows.heading); each card as MoonAlbumFace draws it: a collected card is its living photocard
-- (ReplicatedStorage.DalbitCeleb.LivingCard: the star's card design with the 3D person on its front, turning as the
-- cursor crosses it; the user's answers 7 and 15) inside the card's ring and padding, face up at rest, flipped by a tap
-- to its painted back under the full ring, the person moving only on the hovered or tapped card
-- (MoonAlbumFace.living); a missing one its faint ring round the Missing glyph; under the grid HOLD alone and full
-- width, for the tapped card (lit while the character holds it: its HeldKind and HeldItem attributes, Kit.Profile.Held,
-- MoonRules.heldCard), a tap on it putting the card away, dimmed with no collected card tapped; NOTHING YET with no
-- cards.
--   MoonAlbumTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- The living cards: one LivingCard per render, a holder Frame per collected card mounted in the card button. The
-- holders go with the tab box's rows when MoonHud clears it (look.clear destroys them), and each handle ends with its
-- holder (LivingCard's parent.Destroying), so nothing outlives the drawn tab. A collected star LivingCard doesn't know
-- (no Kit.Celeb.Stars entry) keeps the drawn words: its name over its group, or COLLECTED and its day on its back,
-- warned.
-- HOLD sends the profile server's Hold action (the card's id, or nil to put it away) through draw.send. The footer
-- and the icons are MoonAlbumParts' (the shared components' seam).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumTab. Mirror of studio/player/client/MoonAlbumTab.luau in
-- the project folder.
local Players = game:GetService("Players")

local CelebNames = require("../DalbitCeleb/CelebNames")
local Kit = require("../DalbitShared/Kit")
local LivingCard = require("../DalbitCeleb/LivingCard")

local HudText = require("./HudText")
local MoonAlbumFace = require("./MoonAlbumFace")
local MoonAlbumParts = require("./MoonAlbumParts")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")
local MoonStatsRows = require("./MoonStatsRows")

type Draw = MoonLook.Draw
type Look = MoonLook.Look
type Parts = MoonAlbumParts.Parts
type Living = LivingCard.Living
type Alive = MoonAlbumFace.Living

local MoonAlbumTab = {}

local CENTRE = Enum.TextXAlignment.Center
local HOLD_ACTION = "Hold" -- the profile server's Request action (Kit.Profile.Client.Request's contract)
local ICON, ICON_SIZE = MoonAlbumParts.Icon, MoonAlbumParts.IconSize
local ROLE, SIZE = HudText.Role, HudText.Size
local SIDE = CelebNames.Face -- LivingCard's sides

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

-- a card's line of words: centred across it, wrapping; the missing glyph at ControlTextSize, the rest LabelTextSize
local function cardLine(look: Look, into: Frame, l: MoonAlbumFace.Line)
	local size = if l.large then SIZE.Control else SIZE.Label
	local t = HudText.new("TextLabel", nil, { text = l.words, size = size, role = l.role, lines = true }) :: TextLabel
	t.Size = UDim2.fromScale(1, 0)
	t.TextWrapped = true
	t.TextXAlignment = CENTRE
	look.place(t, into)
end

-- a section's grid: cards cardW by cardH, RowGap apart, AlbumColumns across, centred
local function grid(look: Look, sec: Frame, cardW: number, cardH: number, columns: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(cardW, cardH)
	g.CellPadding = UDim2.fromOffset(look.rowGap, look.rowGap)
	g.FillDirectionMaxCells = columns
	g.HorizontalAlignment = Enum.HorizontalAlignment.Center
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = f
	look.place(f, sec)
	return f
end

-- a card's words (the crescent over them on its back), centred in a frame across the card inside its padding
local function cardWords(look: Look, parts: Parts, card: TextButton, face: MoonAlbumFace.Face)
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

-- a collected card's living photocard in a holder filling the card inside its padding. Neither the holder nor
-- anything LivingCard paints in it (Frames, TextLabels, a ViewportFrame) is a button or Active, so a tap falls through
-- to the card's Activated, while the cursor's MouseEnter, MouseMoved and MouseLeave reach the holder for the hover turn
local function livingFace(card: TextButton, living: Living, starId: string, alive: Alive)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Active = false
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = card
	local handle = living.mount(holder, starId, { side = if alive.back then SIDE.Back else SIDE.Front, hover = true })
	handle.setLive(alive.live)
end

-- a collected card's living photocard as MoonAlbumFace.living gives it; nil (warned) for a star LivingCard doesn't know
local function aliveOf(c: MoonRules.Card, flipped: boolean, state: MoonHudState.State): Alive?
	local known = Kit.Celeb.Stars[c.id] ~= nil
	if c.collected and not known then
		warn("MoonAlbumTab: no Kit.Celeb.Stars entry for " .. c.id .. "; its album card shows its words")
	end
	return MoonAlbumFace.living(c, flipped, state.pickedCard, known)
end

-- one card in the grid as MoonAlbumFace draws it, a tap flipping a collected one
local function cardButton(b: Frame, into: Frame, c: MoonRules.Card, parts: Parts, draw: Draw, living: Living)
	local look, state, D = draw.look, draw.state, draw.D
	local flipped = state.flipped[c.id] == true
	local face = MoonAlbumFace.face(c, flipped, draw.V)
	local alive = aliveOf(c, flipped, state)
	local card = HudText.new("TextButton", nil, { text = "" }) :: TextButton
	card.BackgroundColor3 = D.Button
	card.BackgroundTransparency = if face.glass then D.ButtonTransparency else 1 -- a missing card: its ring alone
	card.BorderSizePixel = 0
	look.corner(card, look.cardCorner)
	parts.ring(card, face.state)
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
		livingFace(card, living, c.id, alive) -- once the card is in the grid, so the paint reads its size
	end
	look.connect(
		b,
		card.Activated:Connect(function()
			if c.collected then
				MoonHudState.flipCard(state, c.id)
				draw.render()
			end
		end)
	)
end

-- HOLD under the grid, full width: lit while the tapped card is in hand, a tap puts it away; Unavailable with none
-- tapped (the footer takes no taps then)
local function holdRow(b: Frame, parts: Parts, picked: MoonRules.Card?, draw: Draw)
	parts.footer(b, draw.V.Hold, MoonAlbumFace.hold(picked), function()
		if picked ~= nil then
			draw.send(HOLD_ACTION, if picked.held then nil else picked.id)
		end
	end)
end

function MoonAlbumTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local view = state.view
	if view == nil then
		look.note(b, ROLE.Disabled, V.Unavailable)
		return
	end
	local album = MoonRules.album(state.stars, view, heldCard(V), V)
	if #album == 0 then
		look.note(b, ROLE.Secondary, V.NothingOwned)
		return
	end
	local parts = MoonAlbumParts.new(look)
	local living = LivingCard.new({ Kit = Kit, player = Players.LocalPlayer }) -- its cards end with their holders
	local cardW, cardH = MoonRules.grid(state.panelW - 2 * look.panelPad, V) -- centred, any slack split either side
	local nextSection = look.sections(b)
	for _, s in album do
		local sec = nextSection()
		if s.group ~= nil and s.set ~= nil then
			MoonStatsRows.heading(look, sec, s.group, s.set)
		end
		local into = grid(look, sec, cardW, cardH, V.AlbumColumns)
		for _, c in s.cards do
			cardButton(b, into, c, parts, draw, living)
		end
	end
	holdRow(b, parts, MoonAlbumFace.picked(album, state.pickedCard), draw)
end

return table.freeze(MoonAlbumTab)
