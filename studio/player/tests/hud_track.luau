--!strict
-- luau studio/player/tests/hud_track.luau
local Rules = require("../client/HudTrackRules")
local Metrics = require("../client/HudFontMetrics")
local Catalogue = require("../../build/Catalogue")
local slots = Catalogue.Slots
for _, width in { 240, 320, 516, 632, 1200 } do
	local style = { Target = 44, Action = if width < 400 then 14 else 16, Support = 14, Gap = 8 }
	local i = 1
	while true do
		local group = Rules.layout(slots, i, width, style)
		local x = 0
		assert(group.cells[i], "selected category visible")
		assert(group.previous == (if i > 1 then i - 1 else nil), "back to previous group")
		for j = i, #slots do
			local cell = group.cells[j]
			if cell == nil then
				break
			end
			assert(cell.x >= x and cell.x + cell.w <= width, "no overlap")
			assert(cell.w >= math.max(style.Target, Metrics.width(slots[j], style.Action) + 2 * style.Gap), slots[j])
			x = cell.x + cell.w + style.Gap
			i = j + 1
		end
		if group.following == nil then
			assert(i == #slots + 1, "last group includes last category")
			break
		end
		assert(group.following == i, "no skipped category")
	end
end
local group = Rules.layout({ "ONE", "TWO" }, 2, 240, { Target = 44, Action = 16, Support = 14, Gap = 8 })
assert(group.cells[1].w == group.cells[2].w and group.previous == nil and group.following == nil, "short equal track")
print("HudTrack groups passed")
