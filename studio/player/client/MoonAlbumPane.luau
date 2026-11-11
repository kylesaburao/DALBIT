--!strict
-- The MOON panel's ALBUM pane (brief 61 S6; the Album board's right lane and the phone's large card): the shown card's
-- frame and its details under it, drawn from MoonAlbumFace.pane's words and the tiers (MoonType). On a wide panel the
-- lane is the card centred over the details; a phone puts the large card beside them with BACK last.
--   MoonAlbumPane.cardSize(V) -> (w, h)   the card's size: CardHeight tall, CardAspect shorter across
--   MoonAlbumPane.card(draw, parts, parent) -> Frame   the card's frame in `parent` at cardSize: its glass, ring in the Lit
--       state (it is the selected card) and RowGap of padding; the caller fills it with the living card or its words
--   MoonAlbumPane.details(draw, parts, parent, pane, actions) -> Frame   in `parent`: the name (Item tier) with the
--       group (Tag) at its right, the star's role under it (Body) when it has one, a rule, COLLECTED (Body) with its day
--       (Value) at the right TargetHeight tall, then FLIP (Secondary, TargetHeight) beside HOLD (Primary,
--       MainButtonHeight), and with `actions.back` BACK (Secondary) under them; PaneGap apart
--   Actions = { flip, hold, back? }: what each button does
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonAlbumPane. Mirror of studio/player/client/MoonAlbumPane.luau in
-- the project folder.
local HudLines = require("./HudLines")
local HudNames = require("./HudNames")
local MoonAlbumFace = require("./MoonAlbumFace")
local MoonAlbumParts = require("./MoonAlbumParts")
local MoonLook = require("./MoonLook")
local MoonType = require("./MoonType")

type Draw = MoonLook.Draw
type Parts = MoonAlbumParts.Parts
export type Actions = { flip: () -> (), hold: () -> (), back: (() -> ())? }

local MoonAlbumPane = {}

local TIER = MoonType.Tier
local MIDDLE = 0.5

function MoonAlbumPane.cardSize(V: any): (number, number)
	return math.round(V.CardHeight / V.CardAspect), V.CardHeight
end

function MoonAlbumPane.card(draw: Draw, parts: Parts, parent: Instance): Frame
	local look, D = draw.look, draw.D
	local w, h = MoonAlbumPane.cardSize(draw.V)
	local card = Instance.new("Frame")
	card.BackgroundColor3 = D.Button
	card.BackgroundTransparency = D.ButtonTransparency
	card.BorderSizePixel = 0
	card.Size = UDim2.fromOffset(w, h)
	look.corner(card, look.cardCorner)
	parts.ring(card, HudNames.State.Lit)
	look.padAll(card, look.rowGap)
	look.place(card, parent)
	return card
end

-- a row labelH tall: `left` at its left end and `right` at its right, each centred down it
local function pairRow(draw: Draw, parent: Instance, left: TextLabel, right: TextLabel?)
	local f = draw.look.row(parent, draw.look.labelH)
	left.AnchorPoint = Vector2.new(0, MIDDLE)
	left.Position = UDim2.fromScale(0, MIDDLE)
	left.Parent = f
	if right ~= nil then
		right.AnchorPoint = Vector2.new(1, MIDDLE)
		right.Position = UDim2.fromScale(1, MIDDLE)
		right.Parent = f
	end
end

function MoonAlbumPane.details(
	draw: Draw,
	parts: Parts,
	parent: Instance,
	pane: MoonAlbumFace.Pane,
	actions: Actions
): Frame
	local look, D, V = draw.look, draw.D, draw.V
	local column = look.box(parent, V.PaneGap)
	local identity = look.box(column, D.Unit)
	local name = look.text(nil, TIER.Item, pane.name)
	local tag = if pane.tag ~= nil then look.text(nil, TIER.Tag, pane.tag) else nil
	pairRow(draw, identity, name, tag)
	if pane.role ~= nil then
		pairRow(draw, identity, look.text(nil, TIER.Body, pane.role), nil)
	end
	local rule = HudLines.rule(nil)
	look.place(rule, column)
	local collected = look.row(column, D.TargetHeight)
	local word = look.text(collected, TIER.Body, pane.collected)
	word.AnchorPoint, word.Position = Vector2.new(0, MIDDLE), UDim2.fromScale(0, MIDDLE)
	if pane.date ~= nil then
		local day = look.text(collected, TIER.Value, pane.date)
		day.AnchorPoint, day.Position = Vector2.new(1, MIDDLE), UDim2.fromScale(1, MIDDLE)
	end
	local ROLE = HudNames.ButtonRole
	parts.pair(column, {
		words = pane.flip,
		role = ROLE.Secondary,
		state = HudNames.State.Rest,
		height = D.TargetHeight,
		onActivated = actions.flip,
	}, {
		words = pane.hold,
		role = ROLE.Primary,
		state = pane.holdState,
		height = D.MainButtonHeight,
		onActivated = actions.hold,
	})
	if actions.back ~= nil then
		parts.button(column, {
			words = draw.V.Back,
			role = ROLE.Secondary,
			state = HudNames.State.Rest,
			height = D.TargetHeight,
			onActivated = actions.back,
		})
	end
	return column
end

return table.freeze(MoonAlbumPane)
