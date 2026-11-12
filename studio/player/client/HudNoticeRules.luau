--!strict
-- The house Notice's glyphs (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md section 4 "Notice"): which
-- HudIcons glyph stands before a Notice's words for each kind. Pure Luau, no Roblox API: HudNotice draws from it and
-- the offline test (studio/player/tests/hud_notice.luau) checks every kind has a drawn glyph.
--   HudNoticeRules.glyph(kind) -> string   the glyph (a HudIconShapes.Name) for a HudNames.NoticeKind: Done the check,
--       Failed the warning sign, Info the lock (the drawing's cross and circled i are not among the drawn glyphs). An
--       unknown kind is the caller's error and raises.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudNoticeRules. Mirror of studio/player/client/HudNoticeRules.luau in
-- the project folder.
local HudIconShapes = require("./HudIconShapes")
local HudNames = require("./HudNames")

local Kind, Glyph = HudNames.NoticeKind, HudIconShapes.Name

local GLYPH: { [HudNames.NoticeKind]: string } = table.freeze({
	[Kind.Done] = Glyph.check,
	[Kind.Failed] = Glyph.warn,
	[Kind.Info] = Glyph.lock,
})

local HudNoticeRules = {}

function HudNoticeRules.glyph(kind: HudNames.NoticeKind): string
	local glyph = GLYPH[kind]
	if glyph == nil then
		error("HudNoticeRules.glyph: no notice kind " .. tostring(kind), 2)
	end
	return glyph
end

return table.freeze(HudNoticeRules)
