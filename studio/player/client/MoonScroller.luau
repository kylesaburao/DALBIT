--!strict
-- The MOON panel's scroller (brief 61 items 108 and 110; note n1 "Size" and "Live previews"; the boards Shop and Focus):
-- a lane's rows in a ScrollingFrame that builds a row only once it comes into view (or within RowsAhead rows of it),
-- pads its content ScrollPad all round so a focus ring ButtonFocusGap out is never clipped, and draws its bar (MoonFade.bar,
-- the one MOON scroller bar, at MoonLayout.barInset in its ScrollLane lane at the right) and, on a phone, the bottom fade
-- (MoonFade.bottom, opts.fade: MoonLayout.scrollFade). Its arithmetic is MoonParts' (pure); sizes are px at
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
--       fade: number?   px of the glass fade over the window's bottom while more lies under it (MoonLayout.scrollFade;
--                       none: no fade)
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

local Kit = require("../DalbitShared/Kit")

local MoonFade = require("./MoonFade")
local MoonHeadings = require("./MoonHeadings")
local MoonLayout = require("./MoonLayout")
local MoonParts = require("./MoonParts")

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

export type Options = { rows: { Row }, gap: number?, V: Panel, flush: boolean?, fade: number? }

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

-- the clear frames: the root in the lane and the scrolling frame, its bar's lane at its right
local function frames(parent: Instance, V: Panel, pad: number): (Frame, ScrollingFrame)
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
	root.Parent = parent
	return root, frame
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
	local root, frame = frames(parent, V, pad)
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
	-- the scroll cues: the bar (MoonLayout.barInset in from the lane's right, the root's) and a phone's bottom fade
	for _, cue in MoonFade.bar(root, frame, MoonLayout.barInset(Kit.Display), pad) do
		table.insert(held, cue)
	end
	if opts.fade ~= nil then
		for _, cue in MoonFade.bottom(root, frame, opts.fade, 0, Kit.Display) do
			table.insert(held, cue)
		end
	end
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
