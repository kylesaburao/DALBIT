--!strict
-- MixLeaveConfirm: what LEAVE DECKS asks before it ends the turn (the States board; brief 61 items 157 BC-DJ-2 and
-- 165.9): the question and its actions only, LEAVE (Danger: it sends MixNames.Verb.Leave) and STAY (the view's one
-- Primary: it closes the confirm and the panel), STAY taking a pad's focus first; B on a pad is STAY. Pure Luau, no Roblox API; requires MixNames.
--   MixLeaveConfirm.model() -> Model   { question, buttons (in order: LEAVE, STAY), focus (STAY's index), back (the
--       index B presses) }; a button: { id (Choice), word, role (a HudNames.ButtonRole name), verb (the line verb it sends, nil
--       for none) }
--   MixLeaveConfirm.closesPanel(button) -> boolean   whether choosing `button` also closes the DECKS panel (brief 86 item 7.8):
--       STAY (and B, which is STAY) keeps the player on the decks and closes the panel; LEAVE sends its verb and the panel
--       closes when the player no longer holds a deck
-- Names: Choice, Role. Types: Model, Button. Tested by tests/mix_panel_access.luau.
local MixNames = require("./MixNames")

local Words, Verb = MixNames.Words, MixNames.Verb

export type Button = { id: string, word: string, role: string, verb: string? }
export type Model = { question: string, buttons: { Button }, focus: number, back: number }

local Choice = table.freeze({ Leave = "Leave", Stay = "Stay" })
-- HudNames.ButtonRole's names (a client module this pure one can't require): the client dresses each by it
local Role = table.freeze({ Danger = "Danger", Primary = "Primary" })
local STAY = 2

local function model(): Model
	return {
		question = Words.LeaveQuestion,
		buttons = {
			{ id = Choice.Leave, word = Words.Leave, role = Role.Danger, verb = Verb.Leave },
			{ id = Choice.Stay, word = Words.Stay, role = Role.Primary, verb = nil },
		},
		focus = STAY,
		back = STAY,
	}
end

local function closesPanel(button: Button): boolean
	return button.id == Choice.Stay
end

return table.freeze({ Choice = Choice, Role = Role, model = model, closesPanel = closesPanel })
