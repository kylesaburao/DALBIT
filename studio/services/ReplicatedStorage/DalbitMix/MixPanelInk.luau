--!strict
-- MixPanelInk: how the hall DJ panel inks each button, pure (values passed in, no Roblox API); requires MixPanelNames.
-- MixPanelView paints what these return through HudChips.dress (Kit.Display's button roles) and HudText. The boards:
-- docs/detail-notes/61/dj-ui/ (Main, Tablet, Phone, States).
--   MixPanelInk.button(role, flags) -> Look   a MixPanelNames.Role's look in a state: Plain the Secondary role (55% words
--       and the resting ring, lit: the Led ring and words), Danger and Tertiary their own roles, Strong Secondary always lit
--       (HYPE, the DECKS disc); Unavailable over everything; a Pad held on a set cue (a recall) the Led tint; a tab no ring
--       and no role, the selected one the tint with Primary words, the others Secondary words
--   MixPanelInk.focusRect(size, gap, radius?) -> (Rect, number?)   the focus outline's rect, gap px outside a control of
--       size (relative to its top left), and its corner (the control's grown by gap; nil for a round one)
-- Names: ButtonRole (HudNames.ButtonRole's names it uses), State (HudNames.State's), TextRole (HudText.Role's).
-- Types: Flags, Look, Rect. ModuleScript at ReplicatedStorage.DalbitMix.MixPanelInk. Tested by tests/mix_panel_ink.luau.
local MixPanelNames = require("./MixPanelNames")

local Role = MixPanelNames.Role

-- the house button roles, states and text roles this module names (Kit.Display's ButtonRoles, the HUD's chip states and
-- TextRoles; the client passes them to HudChips.dress and HudText.role)
local ButtonRole = table.freeze({ Secondary = "Secondary", Tertiary = "Tertiary", Danger = "Danger" })
local State = table.freeze({ Rest = "Rest", Lit = "Lit", Unavailable = "Unavailable" })
local TextRole = table.freeze({ Primary = "Primary", Secondary = "Secondary" })

export type Flags = {
	lit: boolean, -- on: PLAY playing, a set hot cue, a lit loop, HEADPHONE on
	unavailable: boolean, -- not the player's to press
	held: boolean, -- pressed now
}
export type Look = {
	buttonRole: string?, -- a ButtonRole name; nil for a tab, which takes no button role
	state: string, -- a State name
	ring: boolean, -- a ring shows
	tint: boolean, -- the Led tint at Kit.Display.SelectedFillTransparency
	text: string?, -- a tab's text role; nil: the button role's own (HudChips.dress returns it)
}
export type Rect = { x: number, y: number, w: number, h: number }

local ROLE_OF: { [string]: string } = table.freeze({
	[Role.Plain] = ButtonRole.Secondary,
	[Role.Strong] = ButtonRole.Secondary,
	[Role.Pad] = ButtonRole.Secondary,
	[Role.Danger] = ButtonRole.Danger,
	[Role.Tertiary] = ButtonRole.Tertiary,
})

local MixPanelInk = { ButtonRole = ButtonRole, State = State, TextRole = TextRole }

function MixPanelInk.button(role: string, flags: Flags): Look
	if role == Role.Tab or role == Role.TabSelected then
		local selected = role == Role.TabSelected
		return {
			buttonRole = nil,
			state = State.Rest,
			ring = false,
			tint = selected,
			text = if selected then TextRole.Primary else TextRole.Secondary,
		}
	end
	local buttonRole = ROLE_OF[role] or ButtonRole.Secondary
	local state = State.Rest
	if flags.unavailable then
		state = State.Unavailable
	elseif flags.lit or role == Role.Strong then
		state = State.Lit
	end
	return {
		buttonRole = buttonRole,
		state = state,
		ring = true,
		tint = role == Role.Pad and state == State.Lit and flags.held,
		text = nil,
	}
end

function MixPanelInk.focusRect(size: { w: number, h: number }, gap: number, radius: number?): (Rect, number?)
	local rect = { x = -gap, y = -gap, w = size.w + 2 * gap, h = size.h + 2 * gap }
	return rect, if radius ~= nil then radius + gap else nil
end

return table.freeze(MixPanelInk)
