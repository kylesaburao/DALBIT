--!strict
-- The MOON panel's ALBUM tab (README section 30): the star roster's cards in a grid AlbumColumns across, centred
-- (MoonRules.album, MoonRules.grid), a group's members as a set under its name and SetFormat; a collected card flips on
-- a tap (its name and group, or COLLECTED and its day), a missing one an empty silhouette; under the grid the tapped
-- card's name and HOLD, lit while the character holds that card (its HeldKind and HeldItem attributes,
-- Kit.Profile.Held: MoonRules.heldCard), a tap on it putting the card away; NOTHING YET with no cards.
--   MoonAlbumTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- HOLD sends the profile server's "Hold" action (the card's id, or nil to put it away) through draw.send.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumTab. Mirror of studio/player/client/MoonAlbumTab.luau in
-- the project folder.
local Players = game:GetService("Players")

local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")

type Draw = MoonLook.Draw
type Look = MoonLook.Look

local MoonAlbumTab = {}

local LEFT, CENTRE = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center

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

-- a card's words: a line or more, centred, at LabelTextSize
local function cardWords(look: Look, card: TextButton, role: string, words: string)
	local t = HudText.new("TextLabel", nil, { text = words, size = "Label", role = role, lines = true }) :: TextLabel
	t.Size = UDim2.fromScale(1, 0)
	t.TextWrapped = true
	t.TextXAlignment = CENTRE
	look.place(t, card)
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

-- one card in the grid: its face (or the silhouette), a tap flipping a collected one
local function cardButton(b: Frame, into: Frame, c: MoonRules.Card, draw: Draw)
	local look, state, V, D = draw.look, draw.state, draw.V, draw.D
	local card = HudText.new("TextButton", nil, { text = "" }) :: TextButton
	card.BackgroundColor3 = D.Button
	card.BackgroundTransparency = D.ButtonTransparency
	card.BorderSizePixel = 0
	look.corner(card, look.cardCorner)
	HudText.ring(card, if not c.collected then "Disabled" elseif c.id == state.pickedCard then "Lit" else "Rest")
	look.padAll(card, look.rowGap)
	local face = look.list(card, look.rowGap)
	face.VerticalAlignment = Enum.VerticalAlignment.Center
	face.HorizontalAlignment = Enum.HorizontalAlignment.Center
	look.place(card, into)
	if not c.collected then
		cardWords(look, card, "Disabled", V.Missing)
	else
		local back = state.flipped[c.id] == true
		cardWords(look, card, "Primary", if back then V.Collected else c.name)
		local under = if back then c.date else c.group
		if under ~= nil then
			cardWords(look, card, "Secondary", under)
		end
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

-- the tapped card's HOLD: lit while it is in hand; a tap puts it away
local function holdRow(b: Frame, sec: Frame, picked: MoonRules.Card, actionW: number, draw: Draw)
	local look = draw.look
	local f = look.row(sec, look.chipH)
	look.label(f, LEFT, "Primary", picked.name, actionW + look.rowGap)
	local hold = look.rightChip(f, draw.V.Hold, actionW, if picked.held then "Lit" else "Rest")
	look.connect(
		b,
		hold.Activated:Connect(function()
			draw.send("Hold", if picked.held then nil else picked.id)
		end)
	)
end

function MoonAlbumTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local view = state.view
	if view == nil then
		look.note(b, "Disabled", V.Unavailable)
		return
	end
	local album = MoonRules.album(state.stars, view, heldCard(V), V)
	if #album == 0 then
		look.note(b, "Secondary", V.NothingOwned)
		return
	end
	local cardW, cardH = MoonRules.grid(state.panelW - 2 * look.panelPad, V) -- centred, any slack split either side
	local nextSection = look.sections(b)
	local picked: MoonRules.Card? = nil
	for _, s in album do
		local sec = nextSection()
		if s.group ~= nil and s.set ~= nil then
			look.line(sec, s.group, "Primary", s.set)
		end
		local into = grid(look, sec, cardW, cardH, V.AlbumColumns)
		for _, c in s.cards do
			if c.id == state.pickedCard and c.collected then
				picked = c
			end
			cardButton(b, into, c, draw)
		end
	end
	local actionW = state.actionW
	if picked ~= nil and actionW ~= nil then
		holdRow(b, nextSection(), picked, actionW, draw)
	end
end

return table.freeze(MoonAlbumTab)
