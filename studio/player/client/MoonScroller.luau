--!strict
-- The MOON panel's scroller (brief 61 items 108 and 110; note n1 "Size" and "Live previews"; the boards Shop and Focus):
-- a lane's rows in a ScrollingFrame that builds a row only once it comes into view (or within RowsAhead rows of it),
-- pads its content ScrollPad all round so a focus ring ButtonFocusGap out is never clipped, and draws its bar (the
-- house thumb, HudLayout.thumb) in a ScrollLane lane at its right. Its arithmetic is MoonParts' (pure); sizes are px at
-- ReferenceHeight under the panel's UIScale, and the Roblox readings (device px) are divided by the scale the canvas
-- shows (its AbsoluteCanvasSize over its reference height). Every reading is an event (the canvas's position and size,
-- the window's size, the gamepad's selection), never a per-frame watch.
--   MoonScroller.new(parent, opts) -> Scroller   in `parent` (the lane: a Frame the caller sizes), reaching ScrollPad
--     out past the lane's left, top and bottom edges so its content shares the lane's edges; its content is
--     MoonParts.scrollInner(lane width) wide; `flush` scrollers stay inside the lane with no ScrollPad (the slot index,
--     whose options draw their focus rings inside their edges). opts:
--       rows: { Row }   Row = { height: number (reference px), build: (into: Frame) -> () }: each row a clear Frame
--                       its lane's content width and `height` tall, build called once, when the row first comes within
--                       the window or RowsAhead rows of it
--       gap: number?    px between rows (default 0)
--       V: Panel        Kit.MoonPanel by name (ScrollPad, ScrollLane, RowsAhead)
--       flush: boolean? true: no ScrollPad, the content the lane's width less ScrollLane
--   scroller.root (the Frame in the lane), scroller.frame (the ScrollingFrame)
--   scroller.rows(rows)  the rows replaced: the built ones destroyed, the canvas sized anew, scrolled to the top
--   scroller.follow(gui) scrolls the least that shows gui (a descendant) with its pad to spare above and below; the
--                        gamepad's selection is followed this way whenever it lands inside the scroller
--   scroller.destroy()   its connections ended, its root destroyed
-- A row's section title (MoonHeadings.words) partly past the window's top or bottom shows nothing until it is whole in
-- view (MoonHeadings.watch), checked as its row is built.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonScroller. Mirror of studio/player/client/MoonScroller.luau in the
-- project folder.
local GuiService = game:GetService("GuiService")

local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local MoonHeadings = require("./MoonHeadings")
local MoonParts = require("./MoonParts")

local N = HudLook.Name
local CLEAR = 1

-- the Roblox properties whose changes the scroller follows
local PROP = table.freeze({
	CanvasPosition = "CanvasPosition",
	AbsoluteCanvasSize = "AbsoluteCanvasSize",
	AbsoluteWindowSize = "AbsoluteWindowSize",
	SelectedObject = "SelectedObject",
})

-- Kit.MoonPanel, as far as a scroller reads it
export type Panel = { ScrollPad: number, ScrollLane: number, RowsAhead: number }

export type Row = { height: number, build: (into: Frame) -> () }

export type Options = { rows: { Row }, gap: number?, V: Panel, flush: boolean? }

export type Scroller = {
	root: Frame,
	frame: ScrollingFrame,
	rows: (rows: { Row }) -> (),
	follow: (gui: GuiObject) -> (),
	destroy: () -> (),
}

-- the scroller's rows and what is built of them
type Content = {
	rows: { Row },
	heights: { number },
	tops: { number },
	total: number,
	frames: { [number]: Frame },
}

local MoonScroller = {}

-- the clear frames: the root in the lane, the scrolling frame and the bar in its lane
local function frames(parent: Instance, V: Panel, pad: number): (Frame, ScrollingFrame, Frame, Frame)
	local lane = V.ScrollLane
	local root = Instance.new("Frame")
	root.BackgroundTransparency = CLEAR
	root.BorderSizePixel = 0
	root.Position = UDim2.fromOffset(-pad, -pad)
	root.Size = UDim2.new(1, pad, 1, 2 * pad)
	local frame = Instance.new("ScrollingFrame")
	frame.BackgroundTransparency = CLEAR
	frame.BorderSizePixel = 0
	frame.ScrollBarThickness = 0
	frame.ScrollingDirection = Enum.ScrollingDirection.Y
	frame.Size = UDim2.new(1, -lane, 1, 0)
	frame.Parent = root
	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = CLEAR
	bar.BorderSizePixel = 0
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, 0, 0, pad)
	bar.Size = UDim2.new(0, HudLook.number(N.ScrollBarWidth), 1, -2 * pad)
	bar.Parent = root
	local thumb = Instance.new("Frame")
	thumb.BackgroundColor3 = HudLook.color(N.Led)
	thumb.BackgroundTransparency = HudLook.number(N.RingTransparency)
	thumb.BorderSizePixel = 0
	HudLook.corner(thumb)
	thumb.Parent = bar
	root.Parent = parent
	return root, frame, bar, thumb
end

-- the rows' places and the canvas's reference height (the rows and ScrollPad above and below)
local function content(rows: { Row }, gap: number, pad: number): Content
	local heights = table.create(#rows)
	for i, row in rows do
		heights[i] = row.height
	end
	local tops, total = MoonParts.stack(heights, gap)
	return { rows = rows, heights = heights, tops = tops, total = total + 2 * pad, frames = {} }
end

function MoonScroller.new(parent: Instance, opts: Options): Scroller
	local V, gap = opts.V, if opts.gap ~= nil then opts.gap else 0
	local pad = if opts.flush == true then 0 else V.ScrollPad
	local root, frame, bar, thumb = frames(parent, V, pad)
	local c = content(opts.rows, gap, pad)

	-- device px per reference px: the canvas as shown over its reference height (1 until it is laid out)
	local function scale(): number
		local shown = frame.AbsoluteCanvasSize.Y
		return if shown > 0 and c.total > 0 then shown / c.total else 1
	end

	local function refresh()
		local p = scale()
		local scroll, window = frame.CanvasPosition.Y / p, frame.AbsoluteWindowSize.Y / p
		local first, last = MoonParts.inView(c.tops, c.heights, scroll - pad, window, V.RowsAhead)
		for i = first, last do
			local made: Frame? = c.frames[i]
			if made == nil then
				local f = Instance.new("Frame")
				f.BackgroundTransparency = CLEAR
				f.BorderSizePixel = 0
				f.Position = UDim2.fromOffset(pad, pad + c.tops[i])
				f.Size = UDim2.new(1, -2 * pad, 0, c.heights[i])
				f.Parent = frame
				c.frames[i] = f
				c.rows[i].build(f)
			end
		end
		bar.Visible = c.total > window
		-- HudLayout.thumb counts rows from 1: the scroll in reference px is the window's first "row" less one
		local height, top = HudLayout.thumb(window, c.total, scroll + 1, HudLook.number(N.ScrollThumbMin))
		thumb.Size = UDim2.fromScale(1, height)
		thumb.Position = UDim2.fromScale(0, top)
	end

	local scroller = { root = root, frame = frame } :: Scroller
	function scroller.rows(rows: { Row })
		for _, f in c.frames do
			f:Destroy()
		end
		c = content(rows, gap, pad)
		frame.CanvasSize = UDim2.fromOffset(0, c.total)
		frame.CanvasPosition = Vector2.zero
		refresh()
	end
	function scroller.follow(gui: GuiObject)
		local p = scale()
		local scroll, window = frame.CanvasPosition.Y / p, frame.AbsoluteWindowSize.Y / p
		local top = (gui.AbsolutePosition.Y - frame.AbsolutePosition.Y) / p + scroll
		local y = MoonParts.follow(top, gui.AbsoluteSize.Y / p, scroll, window, c.total, pad)
		frame.CanvasPosition = Vector2.new(0, y * p)
	end
	local held: { RBXScriptConnection } = {
		frame:GetPropertyChangedSignal(PROP.CanvasPosition):Connect(refresh),
		frame:GetPropertyChangedSignal(PROP.AbsoluteCanvasSize):Connect(refresh),
		frame:GetPropertyChangedSignal(PROP.AbsoluteWindowSize):Connect(refresh),
		GuiService:GetPropertyChangedSignal(PROP.SelectedObject):Connect(function()
			local selected = GuiService.SelectedObject
			if selected ~= nil and selected:IsDescendantOf(frame) then
				scroller.follow(selected)
			end
		end),
	}
	local stopHeadings = MoonHeadings.watch(frame)
	function scroller.destroy()
		stopHeadings()
		for _, connection in held do
			connection:Disconnect()
		end
		table.clear(held)
		root:Destroy()
	end
	frame.CanvasSize = UDim2.fromOffset(0, c.total)
	refresh()
	return scroller
end

return table.freeze(MoonScroller)
