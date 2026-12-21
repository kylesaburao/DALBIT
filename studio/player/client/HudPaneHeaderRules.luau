--!strict
-- The house PaneHeader's rules (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md section 4 "PaneHeader"):
-- which parts a header holds, left to right, and whether its spec is a house header. Pure Luau, no Roblox API:
-- HudPaneHeader draws from it and the offline test (studio/player/tests/hud_pane_header.luau) drives it.
--   HudPaneHeaderRules.Part.<p>   a header's parts: Back (a TERTIARY Fit BACK), Title (TITLE, filling the room), Tag (a
--       META word on the right content edge), Trailing (one TERTIARY Fit button at the right)
--   HudPaneHeaderRules.parts(spec) -> { Part }   the parts the spec holds, left to right: Back when it has `back`, the
--       Title always, then Tag and Trailing when given
--   HudPaneHeaderRules.check(spec) -> (ok, reason?)   whether the trailing button is Tertiary (Reason.Trailing)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudPaneHeaderRules. Mirror of
-- studio/player/client/HudPaneHeaderRules.luau in the project folder.
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

export type Part = "Back" | "Title" | "Tag" | "Trailing"
local Part: { Back: "Back", Title: "Title", Tag: "Tag", Trailing: "Trailing" } = table.freeze({
	Back = "Back" :: "Back",
	Title = "Title" :: "Title",
	Tag = "Tag" :: "Tag",
	Trailing = "Trailing" :: "Trailing",
})

local Reason = table.freeze({ Trailing = "a header's trailing button is Tertiary" })

local HudPaneHeaderRules = {}

HudPaneHeaderRules.Part = Part
HudPaneHeaderRules.Reason = Reason

-- Preserve the immediate return target when its name will not fit.
function HudPaneHeaderRules.breadcrumb(parent: string?, available: number, needed: number): string
	if parent == nil or needed > available then
		return "‹"
	end
	return "‹  " .. parent
end

function HudPaneHeaderRules.parts(spec: HudTypes.HeaderSpec): { Part }
	local out: { Part } = {}
	if spec.back ~= nil then
		table.insert(out, Part.Back)
	end
	table.insert(out, Part.Title)
	if spec.tag ~= nil and spec.tag ~= "" and (spec.back == nil or spec.tag ~= spec.parent) then
		table.insert(out, Part.Tag)
	end
	if spec.trailing ~= nil then
		table.insert(out, Part.Trailing)
	end
	return out
end

function HudPaneHeaderRules.check(spec: HudTypes.HeaderSpec): (boolean, string?)
	local trailing = spec.trailing
	if trailing ~= nil and trailing.role ~= HudNames.Role.Tertiary then
		return false, Reason.Trailing
	end
	return true, nil
end

return table.freeze(HudPaneHeaderRules)
