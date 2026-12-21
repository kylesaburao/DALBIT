--!strict
-- Offline tests for the house Notice's glyphs (brief 61 item 179; components.md section 4 "Notice"): the pure module
-- studio/player/client/HudNoticeRules.luau, which HudNotice draws from. It fails when a Notice kind has no glyph, when
-- its glyph isn't one HudIcons draws (HudIconShapes) or isn't the drawing's, when two kinds share a glyph, or when an
-- unknown kind passes silently. Run from the repo root:
--     luau studio/player/tests/hud_notice.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HudIconShapes = require("../client/HudIconShapes")
local HudNames = require("../client/HudNames")
local HudNoticeRules = require("../client/HudNoticeRules")

local Kind = HudNames.NoticeKind

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("glyph: each kind a drawn glyph of its own", function()
	local seen: { [string]: string } = {}
	for _, kind: HudNames.NoticeKind in { Kind.Done, Kind.Failed, Kind.Info } do
		local glyph = HudNoticeRules.glyph(kind)
		eq(HudIconShapes.Glyphs[glyph] ~= nil, true, kind .. "'s glyph " .. glyph .. " is drawn")
		eq(seen[glyph], nil, kind .. " shares its glyph")
		seen[glyph] = kind
	end
end)

test("glyph: the drawing's icons (components.md section 4)", function()
	eq(HudNoticeRules.glyph(Kind.Done), HudIconShapes.Name.check, "Done")
	eq(HudNoticeRules.glyph(Kind.Failed), HudIconShapes.Name.cross, "Failed")
	eq(HudNoticeRules.glyph(Kind.Info), HudIconShapes.Name.info, "Info")
end)

test("glyph: an unknown kind raises", function()
	local ok = pcall(HudNoticeRules.glyph :: (any) -> string, "Nope")
	eq(ok, false, "an unknown kind")
end)

test("detail disappearance removes the layout item", function()
	eq(HudNoticeRules.detail("0"), "0", "keeps a zero value")
	eq(HudNoticeRules.detail(""), nil, "cleared")
	eq(HudNoticeRules.detail(nil), nil, "absent")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_notice: " .. table.concat(failed, "; "))
end
