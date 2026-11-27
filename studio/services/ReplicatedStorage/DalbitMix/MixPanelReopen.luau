--!strict
-- MixPanelReopen: the rules of the DJ panel's reopen prompt (brief 61 item 198): a ProximityPrompt the player's own client
-- makes at the bound venue's console (MixPanel through MixPanelReopenPrompt), so only that player sees it, which opens their
-- closed DJ panel again. Pure Luau, no Roblox API; requires MixLineNames.
--   MixPanelReopen.Name     the prompt's instance name, its own: MixLineHud finds the line's prompts by
--                           MixLineNames.Console.Prompt, so it never finds this one
--   MixPanelReopen.Parts    the console parts it may hang on (MixLineNames.Console), in preference order: DeckPart (the part
--                           at the decks, where a venue's booth has one: HANMADANG's), then Part (the JOIN point's, which
--                           the DJ's stand reaches across the console at the hall and ECLIPSE)
--   MixPanelReopen.shown(owns, open) -> boolean   it shows: the player has the panel (owns, MixPanel's hasPanel) and it is
--                           closed (open false)
--   MixPanelReopen.lineShown(word, reopenShown) -> boolean   the line's console prompt shows (brief 86 item 7.8, one console
--                           prompt per state): it has words (`word` non-empty) and the panel is not closed on a deck holder
--                           (`reopenShown`, MixPanelReopen.shown): a holder sees OPEN DECKS only while the panel is closed and the
--                           line's prompt (LEAVE THE DECKS) only while it is open
--   MixPanelReopen.anchor(present) -> string?   the part it hangs on: the first of Parts that `present` (part name ->
--                           found) holds true, nil while none is found
-- ModuleScript at ReplicatedStorage.DalbitMix.MixPanelReopen. Tested by tests/mix_panel_reopen.luau.
local MixLineNames = require("./MixLineNames")

local Console = MixLineNames.Console

local MixPanelReopen = {}

MixPanelReopen.Name = "DecksReopenPrompt"
MixPanelReopen.Parts = table.freeze({ Console.DeckPart, Console.Part })

function MixPanelReopen.shown(owns: boolean, open: boolean): boolean
	return owns and not open
end

function MixPanelReopen.lineShown(word: string, reopenShown: boolean): boolean
	return word ~= "" and not reopenShown
end

function MixPanelReopen.anchor(present: { [string]: boolean }): string?
	for _, part in MixPanelReopen.Parts do
		if present[part] == true then
			return part
		end
	end
	return nil
end

return table.freeze(MixPanelReopen)
