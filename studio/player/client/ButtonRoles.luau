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
--   ButtonRoles.oneFilled(roles, tokensOf) -> boolean   whether the buttons of a view (their roles, tokensOf reading a
--                               role's tokens) hold at most one filled button (note n1: never two)
--   ButtonRoles.focusFill(tokens, tint) -> transparency   the gamepad focus ring's fill: `tint` (Kit.Display's
--                               SelectedFillTransparency) on a role with no face (Tertiary: its focus is the Led ring plus
--                               the tint, a look no role has at rest), else clear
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

return table.freeze(ButtonRoles)
