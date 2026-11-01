--!strict
-- The MOON panel's ALBUM tab (README section 30; brief 36 panel 08): the star roster's cards in a grid AlbumColumns
-- across, centred (MoonRules.album, MoonRules.grid), a group's members as a set under its name and SetFormat (the set
-- Secondary, MoonStatsRows.heading); each card as MoonAlbumFace draws it: a collected card face up with the star mark
-- and its name over its group, flipped by a tap to its back (the full ring, the crescent over COLLECTED and its day), a
-- missing one its faint ring round the Missing glyph; under the grid HOLD alone and full width, for the tapped card
-- (lit while the character holds it: its HeldKind and HeldItem attributes, Kit.Profile.Held, MoonRules.heldCard), a
-- tap on it putting the card away, dimmed with no collected card tapped; NOTHING YET with no cards.
--   MoonAlbumTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- HOLD sends the profile server's Hold action (the card's id, or nil to put it away) through draw.send. The footer
-- and the icons are MoonAlbumParts' (the shared components' seam).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumTab. Mirror of studio/player/client/MoonAlbumTab.luau in
-- the project folder.
local Players = game:GetService("Players")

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

local MoonAlbumTab = {}

local CENTRE = Enum.TextXAlignment.Center
local HOLD_ACTION = "Hold" -- the profile server's Request action (Kit.Profile.Client.Request's contract)
local ICON, ICON_SIZE = MoonAlbumParts.Icon, MoonAlbumParts.IconSize
local ROLE, SIZE = HudText.Role, HudText.Size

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
		local crescent = parts.icon(words, ICON.Moon, ICON_SIZE.Medium)
		if crescent ~= nil then
			look.place(crescent, words)
		end
	end
	for _, l in face.lines do
		cardLine(look, words, l)
	end
end

-- one card in the grid as MoonAlbumFace draws it, a tap flipping a collected one
local function cardButton(b: Frame, into: Frame, c: MoonRules.Card, parts: Parts, draw: Draw)
	local look, state, D = draw.look, draw.state, draw.D
	local face = MoonAlbumFace.face(c, state.flipped[c.id] == true, draw.V)
	local card = HudText.new("TextButton", nil, { text = "" }) :: TextButton
	card.BackgroundColor3 = D.Button
	card.BackgroundTransparency = if face.glass then D.ButtonTransparency else 1 -- a missing card: its ring alone
	card.BorderSizePixel = 0
	look.corner(card, look.cardCorner)
	HudText.ring(card, face.ring)
	look.padAll(card, look.rowGap)
	cardWords(look, parts, card, face)
	if face.star then
		local star = parts.icon(card, ICON.Star, ICON_SIZE.Small)
		if star ~= nil then
			star.AnchorPoint = Vector2.new(1, 0)
			star.Position = UDim2.fromScale(1, 0) -- the top right corner, RowGap in (the card's padding)
		end
	end
	look.place(card, into)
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

-- HOLD under the grid, full width: lit while the tapped card is in hand, a tap puts it away; dimmed with none tapped
local function holdRow(b: Frame, parts: Parts, picked: MoonRules.Card?, draw: Draw)
	local look = draw.look
	local w = draw.state.panelW - 2 * look.panelPad
	local hold = parts.footer(b, draw.V.Hold, w, MoonAlbumFace.hold(picked))
	look.connect(
		b,
		hold.Activated:Connect(function()
			if picked ~= nil then
				draw.send(HOLD_ACTION, if picked.held then nil else picked.id)
			end
		end)
	)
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
	local parts = MoonAlbumParts.standIn(look)
	local cardW, cardH = MoonRules.grid(state.panelW - 2 * look.panelPad, V) -- centred, any slack split either side
	local nextSection = look.sections(b)
	for _, s in album do
		local sec = nextSection()
		if s.group ~= nil and s.set ~= nil then
			MoonStatsRows.heading(look, sec, s.group, s.set)
		end
		local into = grid(look, sec, cardW, cardH, V.AlbumColumns)
		for _, c in s.cards do
			cardButton(b, into, c, parts, draw)
		end
	end
	holdRow(b, parts, MoonAlbumFace.picked(album, state.pickedCard), draw)
end

return table.freeze(MoonAlbumTab)
