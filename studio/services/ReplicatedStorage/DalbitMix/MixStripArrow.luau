--!strict
-- MixStripArrow: the solid triangle the hall DJ panel's wave strip draws for its edge chips and its pegged meter (brief 61 item
-- 217; WaveStrip.dc.html: a triangle MixStripConfig.Chip.ArrowDepth long and Chip.ArrowBase across), pure (no Roblox API;
-- requires MixStripConfig). The glue draws it as one Frame per band, each a share of the arrow's box, so it scales with the box.
--   MixStripArrow.bands(pointsLeft) -> { Band }   MixStripConfig.Chip.ArrowBase bands, top to bottom, each a rect in shares of
--                                    the box (x, y, w, h in 0..1): the band's width is the triangle's at the band's middle, its
--                                    base on the box's right edge for a left-pointing arrow and its left edge for a right-pointing one
-- Types: Band. Tested by tests/mix_strip_arrow.luau.
local MixStripConfig = require("./MixStripConfig")

export type Band = { x: number, y: number, w: number, h: number }

local MixStripArrow = {}

function MixStripArrow.bands(pointsLeft: boolean): { Band }
	local count = MixStripConfig.Chip.ArrowBase
	local bands: { Band } = {}
	for index = 1, count do
		local across = (index - 0.5) / count
		local share = 1 - math.abs(2 * across - 1)
		bands[index] = { x = if pointsLeft then 1 - share else 0, y = (index - 1) / count, w = share, h = 1 / count }
	end
	return bands
end

return table.freeze(MixStripArrow)
