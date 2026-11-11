--!strict
-- A grid lane's jumps (README section 30; brief 61 S4): SHOP's and OWNED's grid (a MoonScroller) brought to a row, the
-- slot index's pick (its heading) or a shop request's item (ProfileState.openShop, a ShopPrompt: the card's row), with
-- the row's top ScrollPad under the window's top. The rows' places are MoonParts.stack's on their reference heights, so
-- a row not built yet (the scroller builds rows only near the window) is reached all the same; the canvas's scale (device
-- px over reference px) is read from the scroller as laid out, and the jump waits one frame (task.defer) for a scroller
-- not laid out yet.
--   MoonScroll.toRow(scroller, heights, gap, index)   scrolls `scroller` so row `index` of rows `heights` tall, `gap`
--                                                    apart, shows at the window's top
--   MoonScroll.new(state, body, tabBoxes, settleFrames) -> Scroll   MoonHud's handle from before the grids scrolled
--                                                    themselves: scroll.settle() does nothing now (SHOP's own render
--                                                    jumps to a request's row and ends the request); MoonHud's call goes
--                                                    with brief 61's wiring (S1c)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonScroll. Mirror of studio/player/client/MoonScroll.luau in the
-- project folder.
local MoonHudState = require("./MoonHudState")
local MoonParts = require("./MoonParts")
local MoonScroller = require("./MoonScroller")

local MoonScroll = {}

export type Scroll = { settle: () -> () }

-- the scroller's device px per reference px, nil until it is laid out
local function scaleOf(scroller: MoonScroller.Scroller): number?
	local frame = scroller.frame
	local shown, ref = frame.AbsoluteCanvasSize.Y, frame.CanvasSize.Y.Offset
	if shown <= 0 or ref <= 0 then
		return nil
	end
	return shown / ref
end

local function jump(scroller: MoonScroller.Scroller, heights: { number }, gap: number, index: number): boolean
	local p = scaleOf(scroller)
	if p == nil then
		return false
	end
	local tops = MoonParts.stack(heights, gap)
	local top = tops[index]
	if top == nil then
		warn("MoonScroll: no row " .. tostring(index) .. " to scroll to; the grid stays where it is")
		return true
	end
	local frame = scroller.frame
	local most = math.max(0, frame.AbsoluteCanvasSize.Y - frame.AbsoluteWindowSize.Y)
	frame.CanvasPosition = Vector2.new(0, math.clamp(top * p, 0, most))
	return true
end

function MoonScroll.toRow(scroller: MoonScroller.Scroller, heights: { number }, gap: number, index: number)
	if not jump(scroller, heights, gap, index) then
		task.defer(function()
			if scroller.frame.Parent ~= nil and not jump(scroller, heights, gap, index) then
				warn("MoonScroll: the grid isn't laid out; it stays at its top")
			end
		end)
	end
end

function MoonScroll.new(
	_state: MoonHudState.State,
	_body: ScrollingFrame,
	_tabBoxes: { [string]: Frame },
	_settleFrames: number
): Scroll
	return {
		settle = function() end,
	}
end

return table.freeze(MoonScroll)
