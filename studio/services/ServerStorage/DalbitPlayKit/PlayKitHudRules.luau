--!strict
-- The HUD overlap check's reply (brief 70 item 2): HudOverlapRules.report hands back one text, its header lines and then
-- the verdict line (PASS, FAIL, or FAIL with a count); the kit's reply keeps the verdict as its own field, so a trimmed
-- reply still carries it. Pure Luau, no Roblox API; one of the modules stageClient copies to the client
-- (PlayKitNames.ClientModules), beside PlayKitHud.
--   PlayKitHudRules.split(report) -> Split   { verdict = the report's last line, lines = every line before it }; a
--                                  report with no line gives verdict "" and no lines
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_hud_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitHudRules (staged to PlayerGui.DalbitPlayKitClient). Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitHudRules.luau.

export type Split = { verdict: string, lines: { string } }

local LINE_SEP = "\n"

local PlayKitHudRules = {}

function PlayKitHudRules.split(report: string): Split
	if report == "" then
		return { verdict = "", lines = {} }
	end
	local lines = string.split(report, LINE_SEP)
	local verdict = table.remove(lines) or ""
	return { verdict = verdict, lines = lines }
end

return table.freeze(PlayKitHudRules)
