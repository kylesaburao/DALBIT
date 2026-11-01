--!strict
-- A shop request's scroll (README section 30): the row of the item a shop request asked for (state.scrollItem; SHOP
-- records the row it drew in state.scrollRow) brought to the panel body's top once the layout has settled, then the
-- request is done. Each frame while the request stands and the panel is open on SHOP with the row drawn: the row's place
-- on the canvas (from the shown tab's box, the canvas's top), the canvas's height and the window's; once two frames read
-- alike (MoonRules.settled), or after ScrollSettleFrames with the row drawn, the body scrolls (MoonRules.scrollTo). A
-- redraw draws the row anew and the watch reads it there. The watch (a Heartbeat connection) lasts only that long.
--   MoonScroll.new(state, body, tabBoxes, settleFrames) -> Scroll
--   scroll.settle()   starts the watch, unless one runs
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonScroll. Mirror of studio/player/client/MoonScroll.luau in the
-- project folder.
local RunService = game:GetService("RunService")

local MoonHudState = require("./MoonHudState")
local MoonRules = require("./MoonRules")

local MoonScroll = {}

export type Scroll = { settle: () -> () }

-- screen px per CanvasPosition unit: CanvasPosition counts the ScrollingFrame's own screen px, as its
-- AbsoluteCanvasSize and AbsoluteWindowSize do, the HUD's UIScale already in them
local CANVAS_PX = 1

function MoonScroll.new(
	state: MoonHudState.State,
	body: ScrollingFrame,
	tabBoxes: { [string]: Frame },
	settleFrames: number
): Scroll
	local settling: RBXScriptConnection? = nil
	local function stop()
		if settling ~= nil then
			settling:Disconnect()
			settling = nil
		end
	end

	-- the last frame's reading and this frame's, two records swapped each frame (nothing made per frame)
	local was: MoonRules.Reading = { at = 0, canvas = 0, window = 0 }
	local now: MoonRules.Reading = { at = 0, canvas = 0, window = 0 }
	local hasWas = false
	local frames = 0
	local function step()
		local target = state.scrollRow :: Frame?
		local shown = state.shown
		local tabBox = if shown ~= nil then tabBoxes[shown] else nil
		if not state.open or state.scrollItem == nil then
			stop()
			return
		end
		if target == nil or target.Parent == nil or tabBox == nil then
			hasWas = false
			return
		end
		now.at = target.AbsolutePosition.Y - tabBox.AbsolutePosition.Y
		now.canvas = body.AbsoluteCanvasSize.Y
		now.window = body.AbsoluteWindowSize.Y
		frames += 1
		if not MoonRules.settled(if hasWas then was else nil, now) and frames < settleFrames then
			was, now = now, was
			hasWas = true
			return
		end
		local y =
			MoonRules.scrollTo(target.AbsolutePosition.Y, tabBox.AbsolutePosition.Y, now.canvas, now.window, CANVAS_PX)
		body.CanvasPosition = Vector2.new(0, y)
		state.scrollItem = nil
		stop()
	end

	local scroll = {} :: Scroll
	function scroll.settle()
		if settling ~= nil then
			return
		end
		hasWas, frames = false, 0
		settling = RunService.Heartbeat:Connect(step)
	end
	return scroll
end

return table.freeze(MoonScroll)
