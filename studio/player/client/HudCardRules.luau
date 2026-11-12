--!strict
-- The house Card's states (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md section 5 "Card"): what a
-- Card shows in each of its states (HudNames.PickState: Rest, Selected, Unavailable) under the pointer
-- (ButtonRoles.Interaction: Idle, Hover, Press). Pure Luau, no Roblox API: the caller passes Kit.Display's
-- transparencies (read by name). Offline tests: studio/player/tests/hud_card.luau.
-- One rule: the state sets the ring, the words' strength and whether the card takes a press; the pointer then lifts a
-- card that takes one (hover: the ring to HoverRingTransparency unless it is lit; press: the SelectedFillTransparency
-- tint over the face). Rest is the RingRest ring on the glass at TrackFillTransparency, its words Full (the amount
-- Rest); Selected the lit ring; Unavailable the RingDisabled ring and Dim words, and no press. A Card has no pending
-- state (its actions pend in its Pane); gamepad focus is its ring outside (HudChips.focus), not a paint.
-- API (HudTypes.CardRulesApi):
--   HudCardRules.look(state, interaction, tokens) -> HudTypes.CardLook   the ring's and face's transparencies, the
--       name's and amount's strengths and whether it presses
-- Kit values (read by name by the caller): RingTransparency (the rest ring), RingLitTransparency,
-- RingDisabledTransparency, HoverRingTransparency, TrackFillTransparency, SelectedFillTransparency.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudCardRules. Mirror of studio/player/client/HudCardRules.luau in the
-- project folder.
local ButtonRoles = require("./ButtonRoles")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

local PickState = HudNames.PickState
local Strength = HudNames.Strength
local Interaction = ButtonRoles.Interaction

local function look(
	state: HudNames.PickState,
	interaction: ButtonRoles.Interaction,
	tokens: HudTypes.CardTokens
): HudTypes.CardLook
	if state == PickState.Unavailable then
		return {
			ring = tokens.ringDisabled,
			face = tokens.face,
			name = Strength.Dim,
			amount = Strength.Dim,
			presses = false,
		}
	end
	local lit = state == PickState.Selected
	local ring = if lit then tokens.ringLit else tokens.ringRest
	if interaction == Interaction.Hover and not lit then
		ring = math.min(ring, tokens.hoverRing)
	end
	return {
		ring = ring,
		face = if interaction == Interaction.Press then tokens.press else tokens.face,
		name = Strength.Full,
		amount = Strength.Rest,
		presses = true,
	}
end

local HudCardRules: HudTypes.CardRulesApi = table.freeze({ look = look })

return HudCardRules
