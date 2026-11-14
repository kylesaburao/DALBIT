--!strict
-- The HUD button roles' look (brief 61 item 112; Kit.Display's button roles): the attribute each role's token is read
-- from, and a role's paint in a chip state. Pure Luau, no Roblox API: the tokens and the unavailable look are passed in
-- (HudLook.role reads them; HudChips paints them).
--   ButtonRoles.Token.<t>       a role's tokens: Fill, FillTransparency (the face), TextRest, TextLit (text roles),
--                               Ring, RingTransparency, RingLitTransparency (the ring), Focus (the gamepad focus ring's
--                               colour), Height (px at ReferenceHeight)
--   ButtonRoles.List            the role names in order (Kit.Display.ButtonRoles' order)
--   ButtonRoles.attr(role, token) -> string   Kit.Display's attribute for it: Button<Role><Token>
--   ButtonRoles.paint(tokens, state, off) -> Paint   the face, text role and ring of a button of these tokens in a
--                               HudNames.State: Rest its rest text and ring, Lit its lit text and ring, Unavailable the
--                               `off` look (the glass, the Disabled ring and text), never stronger than the role's own
--                               face and ring (a role with no face or ring keeps none)
--   ButtonRoles.filled(tokens) -> boolean     whether a role's face is solid (Primary, SpendMain, RobuxMain): a view's
--                               main action
--   ButtonRoles.keyRole(paint, own) -> text role   a key cap's text role on a face painted `paint`: on a solid face
--                               the face's own text role (ink on the Led face, the sky car boards' Primary), else `own`
--                               (the cap's own, Primary); an Unavailable face paints as glass, so it keeps `own`
-- The house Button (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md section 3): six roles, one height, five
-- widths.
--   ButtonRoles.Roles           the six roles a Button takes (HudNames.Role), in components.md's order
--   ButtonRoles.look(role, main?) -> HudNames.ButtonRole   the look a role draws: Spend and Robux with `main` are filled
--                               (SpendMain, RobuxMain), without it their full ring with words in its colour (SpendRing,
--                               RobuxRing, item 179.3); every other role is its own look (Primary is always filled)
--   ButtonRoles.looks(buttons) -> { HudNames.ButtonRole }   the looks of a view's buttons ({ role, main? } each), for
--                               oneFilled
--   ButtonRoles.width(width, sizes, wordsPx) -> px   a Button's width (HudNames.Width): Stack the StackWidth, Half the
--                               stack less RowGap, halved, Row the RowActionWidth, Fit its words' px plus ChipPaddingX
--                               each side and never under ButtonHeight, Panel the lift-slot Pane's content width
--                               (sizes.panelWidth) or Fit's where that is wider, the least its Pane gives it (wordsPx is
--                               read for Fit and Panel only)
--   ButtonRoles.panelContent(slotWidth, ringWidth, padding) -> px   the lift-slot Pane's content width, a Panel
--                               Button's least: the slot's width (Kit.Lifts.Hud.Width, its edge line included) less its
--                               edge line and PanelPadding each side (components.md section 3, "Widths")
--   ButtonRoles.faceHeight(sizes, compact?) -> px   a Button's face: ButtonHeight, or ButtonCompactHeight when compact
--                               (inside a SlotPill only, item 179.1); its hit box is ButtonHeight either way
--   ButtonRoles.RingInside: true, the face's RingWidth ring is drawn inside its edge (components.md section 3
--                               "Anatomy"), so the drawn face is its box and stacked faces stand RowGap apart
--   ButtonRoles.drawnHeight(sizes, ringWidth, compact?) -> px   the face as drawn, ring included: faceHeight, the ring
--                               adding nothing inside the edge (2 x ringWidth were it outside)
--   ButtonRoles.oneFilled(roles, tokensOf) -> boolean   whether the buttons of a view (their roles, tokensOf reading a
--                               role's tokens) hold at most one filled button (note n1: never two)
--   ButtonRoles.focusFill(tokens, tint) -> transparency   the gamepad focus ring's fill: `tint` (Kit.Display's
--                               SelectedFillTransparency) on a role with no face (Tertiary: its focus is the Led ring plus
--                               the tint, a look no role has at rest), else clear
--   ButtonRoles.takesMain(role) -> boolean   whether `main` changes a role's look (Spend, Robux)
--   ButtonRoles.state(state) -> StateLook   a Button's state (HudNames.ButtonState) as paint (the HudNames.State its
--                               face, ring and words take: Pending paints as Rest), presses (whether a press acts: Rest
--                               and Lit), pending (whether the pending pulse runs, after PendingDelay) and clock (whether a
--                               spec's clock shows: Unavailable only, a countdown to when the button returns)
--   ButtonRoles.pending(tokens, ink, ringWidth) -> PendingLook   how a role shows pending: outline (a pulsing line
--                               inside its edge) in its ring colour, or `ink` (Kit.Display's InvertInk) over a filled
--                               face, inset ringWidth inside the face's edge so it stands inside the face's own ring and
--                               shows on the fill (components.md section 3 "States", brief 68 item 74); a role with no
--                               face and no ring (Tertiary) has no outline, its words carry the state
--   ButtonRoles.Interaction.<i> a pointer on a Button: Idle, Hover, Press (the button's GuiState)
--   ButtonRoles.interact(tokens, ring, interaction, presses, tints) -> Interact   the tint over a Button's face and
--                               its ring's transparency (`ring` its painted one): Hover tints.hover, Press tints.press,
--                               in ink over a filled face (ink true) or Led otherwise; a Hover lifts a ring weaker than
--                               tints.hoverRing to it (Secondary's); Idle, or a button that takes no press, no tint and
--                               `ring` as it is
--   ButtonRoles.contentWidth(parts, gap) -> px   a row of parts' px widths (icon, words, key) with `gap` between each
--                               pair, for a Fit width
-- ModuleScript at ReplicatedStorage.DalbitPlayer.ButtonRoles. Mirror of studio/player/client/ButtonRoles.luau in the
-- project folder.
local HudNames = require("./HudNames")

local Role, State = HudNames.ButtonRole, HudNames.State

export type Tokens = {
	fill: Color3,
	fillTransparency: number,
	textRest: string,
	textLit: string,
	ring: Color3,
	ringTransparency: number,
	ringLitTransparency: number,
	focus: Color3,
	height: number,
}

-- the look of an unavailable button, whatever its role
export type Off = {
	face: Color3,
	faceTransparency: number,
	ring: Color3,
	ringTransparency: number,
	text: string,
}

export type Paint = {
	fill: Color3,
	fillTransparency: number,
	text: string,
	ring: Color3,
	ringTransparency: number,
}

-- a Button's sizes, px at ReferenceHeight (Kit.Display's ButtonHeight, ButtonCompactHeight, StackWidth, RowGap,
-- RowActionWidth and ChipPaddingX, and panelWidth, ButtonRoles.panelContent's)
export type Sizes = {
	buttonHeight: number,
	compactHeight: number,
	stackWidth: number,
	rowGap: number,
	rowActionWidth: number,
	chipPaddingX: number,
	panelWidth: number,
}

-- a button of a view, as oneFilled counts it
export type Choice = { role: HudNames.Role, main: boolean? }

local Token = table.freeze({
	Fill = "Fill",
	FillTransparency = "FillTransparency",
	TextRest = "TextRest",
	TextLit = "TextLit",
	Ring = "Ring",
	RingTransparency = "RingTransparency",
	RingLitTransparency = "RingLitTransparency",
	Focus = "Focus",
	Height = "Height",
})

local PREFIX = "Button"

local ButtonRoles = {}

ButtonRoles.Token = Token
local LIST: { HudNames.ButtonRole } = {
	Role.Primary,
	Role.Secondary,
	Role.Tertiary,
	Role.Spend,
	Role.Robux,
	Role.Danger,
	Role.SpendMain,
	Role.RobuxMain,
	Role.SpendRing,
	Role.RobuxRing,
}
ButtonRoles.List = table.freeze(LIST)

local House = HudNames.Role
local ROLES: { HudNames.Role } =
	{ House.Primary, House.Secondary, House.Tertiary, House.Spend, House.Robux, House.Danger }
ButtonRoles.Roles = table.freeze(ROLES)

-- each role's look, and the look of the roles `main` fills
local LOOK: { [HudNames.Role]: HudNames.ButtonRole } = table.freeze({
	[House.Primary] = Role.Primary,
	[House.Secondary] = Role.Secondary,
	[House.Tertiary] = Role.Tertiary,
	[House.Spend] = Role.SpendRing,
	[House.Robux] = Role.RobuxRing,
	[House.Danger] = Role.Danger,
})
local MAIN_LOOK: { [HudNames.Role]: HudNames.ButtonRole } = table.freeze({
	[House.Spend] = Role.SpendMain,
	[House.Robux] = Role.RobuxMain,
})

function ButtonRoles.look(role: HudNames.Role, main: boolean?): HudNames.ButtonRole
	if main == true then
		local filled: HudNames.ButtonRole? = MAIN_LOOK[role]
		if filled ~= nil then
			return filled
		end
	end
	return LOOK[role]
end

function ButtonRoles.looks(buttons: { Choice }): { HudNames.ButtonRole }
	local out: { HudNames.ButtonRole } = {}
	for _, b: Choice in buttons do
		table.insert(out, ButtonRoles.look(b.role, b.main))
	end
	return out
end

local Width = HudNames.Width

function ButtonRoles.width(width: HudNames.Width, sizes: Sizes, wordsPx: number): number
	if width == Width.Stack then
		return sizes.stackWidth
	elseif width == Width.Half then
		return (sizes.stackWidth - sizes.rowGap) / 2
	elseif width == Width.Row then
		return sizes.rowActionWidth
	end
	local fit = math.max(wordsPx + 2 * sizes.chipPaddingX, sizes.buttonHeight)
	if width == Width.Panel then
		return math.max(sizes.panelWidth, fit)
	end
	return fit
end

function ButtonRoles.panelContent(slotWidth: number, ringWidth: number, padding: number): number
	return slotWidth - 2 * (ringWidth + padding)
end

function ButtonRoles.faceHeight(sizes: Sizes, compact: boolean?): number
	return if compact == true then sizes.compactHeight else sizes.buttonHeight
end

ButtonRoles.RingInside = true

function ButtonRoles.drawnHeight(sizes: Sizes, ringWidth: number, compact: boolean?): number
	local outside = if ButtonRoles.RingInside then 0 else 2 * ringWidth
	return ButtonRoles.faceHeight(sizes, compact) + outside
end

function ButtonRoles.attr(role: HudNames.ButtonRole, token: string): string
	return PREFIX .. role .. token
end

function ButtonRoles.paint(t: Tokens, state: HudNames.State, off: Off): Paint
	if state == State.Unavailable then
		return {
			fill = off.face,
			fillTransparency = math.max(off.faceTransparency, t.fillTransparency),
			text = off.text,
			ring = off.ring,
			ringTransparency = math.max(off.ringTransparency, t.ringTransparency),
		}
	end
	local lit = state == State.Lit
	return {
		fill = t.fill,
		fillTransparency = t.fillTransparency,
		text = if lit then t.textLit else t.textRest,
		ring = t.ring,
		ringTransparency = if lit then t.ringLitTransparency else t.ringTransparency,
	}
end

-- a face fully drawn, and one not drawn at all
local SOLID, CLEAR = 0, 1

function ButtonRoles.filled(t: Tokens): boolean
	return t.fillTransparency == SOLID
end

function ButtonRoles.keyRole(p: Paint, own: string): string
	return if p.fillTransparency == SOLID then p.text else own
end

function ButtonRoles.oneFilled(roles: { HudNames.ButtonRole }, tokensOf: (HudNames.ButtonRole) -> Tokens): boolean
	local count = 0
	for _, role: HudNames.ButtonRole in roles do
		if ButtonRoles.filled(tokensOf(role)) then
			count += 1
		end
	end
	return count <= 1
end

function ButtonRoles.focusFill(t: Tokens, tint: number): number
	return if t.fillTransparency == CLEAR then tint else CLEAR
end

function ButtonRoles.takesMain(role: HudNames.Role): boolean
	return MAIN_LOOK[role] ~= nil
end

local ButtonState = HudNames.ButtonState

-- a Button's state as its paint, whether a press acts and whether the pending pulse runs
export type StateLook = { paint: HudNames.State, presses: boolean, pending: boolean, clock: boolean }

local STATES: { [HudNames.ButtonState]: StateLook } = table.freeze({
	[ButtonState.Rest] = table.freeze({ paint = State.Rest, presses = true, pending = false, clock = false }),
	[ButtonState.Lit] = table.freeze({ paint = State.Lit, presses = true, pending = false, clock = false }),
	[ButtonState.Unavailable] = table.freeze({
		paint = State.Unavailable,
		presses = false,
		pending = false,
		clock = true,
	}),
	[ButtonState.Pending] = table.freeze({ paint = State.Rest, presses = false, pending = true, clock = false }),
})

function ButtonRoles.state(state: HudNames.ButtonState): StateLook
	local look = STATES[state]
	if look == nil then
		error("ButtonRoles.state: no state " .. tostring(state), 2)
	end
	return look
end

-- how a role shows pending: a pulsing outline in `colour`, `inset` px inside the face's edge, or none (its words
-- carry it)
export type PendingLook = { outline: boolean, colour: Color3, inset: number }

function ButtonRoles.pending(t: Tokens, ink: Color3, ringWidth: number): PendingLook
	local filled = ButtonRoles.filled(t)
	return {
		outline = filled or t.ringTransparency < CLEAR,
		colour = if filled then ink else t.ring,
		inset = if filled then ringWidth else 0,
	}
end

export type Interaction = "Idle" | "Hover" | "Press"
local Interaction: { Idle: Interaction, Hover: Interaction, Press: Interaction } = table.freeze({
	Idle = "Idle" :: Interaction,
	Hover = "Hover" :: Interaction,
	Press = "Press" :: Interaction,
})
ButtonRoles.Interaction = Interaction

-- Kit.Display's tints: HighlightTransparency (hover), SelectedFillTransparency (press), HoverRingTransparency
export type Tints = { hover: number, press: number, hoverRing: number }
-- the tint over a face (ink: InvertInk over a filled face, else Led) and the ring's transparency
export type Interact = { ink: boolean, tint: number, ring: number }

function ButtonRoles.interact(
	t: Tokens,
	ring: number,
	interaction: Interaction,
	presses: boolean,
	tints: Tints
): Interact
	local ink = ButtonRoles.filled(t)
	if not presses or interaction == Interaction.Idle then
		return { ink = ink, tint = CLEAR, ring = ring }
	end
	if interaction == Interaction.Press then
		return { ink = ink, tint = tints.press, ring = ring }
	end
	return { ink = ink, tint = tints.hover, ring = if ring < CLEAR then math.min(ring, tints.hoverRing) else ring }
end

function ButtonRoles.contentWidth(parts: { number }, gap: number): number
	local w = 0
	for _, part: number in parts do
		w += part
	end
	return w + gap * math.max(#parts - 1, 0)
end

return table.freeze(ButtonRoles)
