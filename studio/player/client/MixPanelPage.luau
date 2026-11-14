--!strict
-- MixPanelPage: the hall player DJ panel's per-deck page state in one place the panel's glue shares (brief 61 items 213 to
-- 216, 225): which decks show their TOOLS page and each deck's shared size and QUANTIZE. Thin glue over
-- MixPanelDeckView (the rules); MixPanel.client reads it for the layout input and the view, MixPanelInput presses through it.
--   MixPanelPage.new(relayout) -> Page
--     page.tools()                       the layout input's `tools`: each deck whose page is open
--     page.settings(id)                  the deck's size and QUANTIZE (MixGridRules.Settings; the live table)
--     page.press(part, id) -> Outcome?   a deck button's local effect (MixPanelDeckView.press); calls relayout when the layout
--                                        changed; nil for a button with none
--     page.closeShown(shown) -> boolean  closes every open page whose deck `shown` names (its controls are on screen), relays
--                                        out and returns true when one was open: the gamepad's B steps back to the face
--     page.reset()                       every page closed (the panel closed), no relayout
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelPage. Mirror of studio/player/client/MixPanelPage.luau.
local MixGridRules = require("../DalbitMix/MixGridRules")
local MixNames = require("../DalbitMix/MixNames")
local MixPanelDeckView = require("../DalbitMix/MixPanelDeckView")

export type Page = {
	tools: () -> { [string]: boolean },
	settings: (string) -> MixGridRules.Settings,
	press: (string, string) -> MixPanelDeckView.Outcome?,
	closeShown: ((string) -> boolean) -> boolean,
	reset: () -> (),
}

local MixPanelPage = {}

function MixPanelPage.new(relayout: () -> ()): Page
	local state = MixPanelDeckView.new()
	return {
		tools = function()
			return state.tools
		end,
		settings = function(id: string): MixGridRules.Settings
			return MixPanelDeckView.settings(state, id)
		end,
		press = function(part: string, id: string): MixPanelDeckView.Outcome?
			local outcome = MixPanelDeckView.press(state, part, id)
			if outcome ~= nil and outcome.relayout then
				relayout()
			end
			return outcome
		end,
		closeShown = function(shown: (string) -> boolean): boolean
			local closed = false
			for _, id in MixNames.Deck.Ids do
				if MixPanelDeckView.toolsOpen(state, id) and shown(id) then
					MixPanelDeckView.setTools(state, id, false)
					closed = true
				end
			end
			if closed then
				relayout()
			end
			return closed
		end,
		reset = function()
			MixPanelDeckView.closeTools(state)
		end,
	}
end

return table.freeze(MixPanelPage)
