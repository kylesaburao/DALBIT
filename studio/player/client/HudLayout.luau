--!strict
-- The shared HUD components' geometry and layering (docs/detail-notes/36/hud-components.md "HudLayout"; the spec's
-- docs/ui-spec/moonlight-hud/docs/calculations.md): pure, no Roblox API, every size passed in (px at
-- Kit.Display.ReferenceHeight, read by the caller from Kit.Display through HudLook). HudTracks and HudInputs place
-- their parts from it, and the offline tests drive it (studio/player/tests/hud_layout.luau).
-- API:
--   HudLayout.clamp01(v) -> v held to 0..1.
--   HudLayout.share(x, min, max) -> where x sits from min (0) to max (1), held to 0..1 (a speed of 0.5X..2X -> v).
--   HudLayout.knob(width, knob, v) -> px from the rail's left to the knob's centre and the fill's end: knob / 2 +
--     (width - knob) x v, so the knob stays inside the rail at both ends (calculations section 6).
--   HudLayout.knobSpan(knob, v) -> (scale, offset): the same place as a UDim on a rail of any width (scale of its
--     width plus px), for a knob or fill that follows the rail's width.
--   HudLayout.valueAt(x, width, knob) -> the value whose knob centre is x px from the rail's left, held to 0..1.
--   HudLayout.snap(v, snaps?) -> the nearest of snaps (v itself with none).
--   HudLayout.tick(index, count, at, width, knob) -> (x, anchor): a tick label's px from the rail's left and its
--     AnchorPoint X: the first pinned left (0, 0), the last pinned right (width, 1), the rest centred on their notch.
--   HudLayout.tickSpan(index, count, at, knob) -> (scale, offset, anchor): HudLayout.tick as a UDim on a rail of any
--     width.
--   HudLayout.listHeight(rows, option, gap, padding, border) -> a list box's height.
--   HudLayout.thumb(rows, total, first, minShare) -> (height, top): the scrollbar thumb's height and top as shares of
--     the bar (0..1); a list that fits shows a full thumb.
--   HudLayout.firstFor(index, first, rows, total) -> the first visible row that keeps row `index` in view.
--   HudLayout.shareOf(first, rows, total) -> how far down a list is scrolled (0 at the top, 1 at its end) for a first
--     visible row; HudLayout.firstAt(share, rows, total) is its inverse.
--   HudLayout.listOffset(first, option, gap) -> px the list's rows scroll up for `first` to be the top row.
--   HudLayout.stepper(width, ring, padding, button) -> Stepper: its two buttons' and readout's px.
--   HudLayout.tabRows(count, columns?) -> (rows, columns): a tab track's rows and columns (all in one row by default).
--   HudLayout.tabCell(width, columns, border, padding, gap) -> one tab's width in a track `width` wide.
--   HudLayout.tabPlace(index, columns, cell, height, gap) -> (x, y): a tab's px inside the track's padding.
--   HudLayout.tabSpan(index, columns, gap) -> (xScale, xOffset, wScale, wOffset): a tab's left and width as UDims of
--     the track's inner width (any width): the same cells as tabCell and tabPlace.
--   HudLayout.tabsHeight(rows, tab, gap, padding, border) -> a tab track's height.
--   HudLayout.switchThumb(width, height, thumb, on) -> px from a switch's left to its thumb's left: centred in the
--     height's inset at the left when off, at the right when on.
--   HudLayout.hoverLabel(disc, gap) -> px from a disc's right edge to its hover label's right edge (the label stands
--     `gap` left of the disc).
--   HudLayout.discFace(size, ring) -> a disc's face across inside its ring, so the ring (a line `ring` wide drawn
--     outside the face's border) ends at the disc's outer edge `size` across, as the spec draws a disc (its 64 px
--     include the ring).
--   HudLayout.fitText(width, room, px, minPx) -> (size, fits): the text size that keeps a one-row text inside `room`:
--     `px` when its width there (`width`) fits, else shrunk just enough (a whole px), never below `minPx`; fits is
--     whether the whole text fits at that size (false only at the floor).
--   HudLayout.over(top, under) -> the transparency of a layer at `top` laid over one at `under` in the same colour, as
--     one layer: a CSS border drawn over its own fill (the spec's cancel button) for a UIStroke drawn outside the face.
--   HudLayout.rowPlan(oldKeys, newKeys) -> { [newIndex]: oldIndex }: which of a list box's rows each new option keeps
--     when its items change: the first row not yet taken whose key is the option's; an option with none gets a new row,
--     and every old row no option keeps goes. Keys may repeat (each row is kept once).
--   HudLayout.listPress(selected, index, repress) -> whether a press on a list box's option `index` reaches its
--     onSelect: always for an option not selected; for the selected one only when the list takes a re-press
--     (`repress`, a list whose selected option is also a live action, as VISIT's act on stage).
--   HudLayout.estimateWidth(text, px, advance) -> a one-row text's width when it can't be measured: its characters
--     (UTF-8; bytes when not valid UTF-8) times its text size `px` times `advance` (Kit.Display.TextAdvanceEstimate).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudLayout. Mirror of studio/player/client/HudLayout.luau in the
-- project folder.
local HudLayout = {}

-- A stepper's parts, px from its left edge: the minus button's left, the readout's left and width, the plus button's
-- left, and each button's width.
export type Stepper = { minusX: number, readoutX: number, readout: number, plusX: number, button: number }

function HudLayout.clamp01(v: number): number
	return math.clamp(v, 0, 1)
end

function HudLayout.share(x: number, min: number, max: number): number
	if max <= min then
		return 0
	end
	return HudLayout.clamp01((x - min) / (max - min))
end

function HudLayout.knob(width: number, knob: number, v: number): number
	return knob / 2 + (width - knob) * HudLayout.clamp01(v)
end

function HudLayout.knobSpan(knob: number, v: number): (number, number)
	local share = HudLayout.clamp01(v)
	return share, knob / 2 - knob * share
end

function HudLayout.valueAt(x: number, width: number, knob: number): number
	local travel = width - knob
	if travel <= 0 then
		return 0
	end
	return HudLayout.clamp01((x - knob / 2) / travel)
end

function HudLayout.snap(v: number, snaps: { number }?): number
	if snaps == nil or #snaps == 0 then
		return v
	end
	local best, bestGap = v, math.huge
	for _, s in snaps do
		local gap = math.abs(s - v)
		if gap < bestGap then
			best, bestGap = s, gap
		end
	end
	return best
end

function HudLayout.tick(index: number, count: number, at: number, width: number, knob: number): (number, number)
	if index == 1 then
		return 0, 0
	end
	if index == count then
		return width, 1
	end
	return HudLayout.knob(width, knob, at), 0.5
end

function HudLayout.tickSpan(index: number, count: number, at: number, knob: number): (number, number, number)
	if index == 1 then
		return 0, 0, 0
	end
	if index == count then
		return 1, 0, 1
	end
	local scale, offset = HudLayout.knobSpan(knob, at)
	return scale, offset, 0.5
end

function HudLayout.listHeight(rows: number, option: number, gap: number, padding: number, border: number): number
	return rows * option + math.max(rows - 1, 0) * gap + 2 * padding + 2 * border
end

function HudLayout.thumb(rows: number, total: number, first: number, minShare: number): (number, number)
	if total <= rows then
		return 1, 0
	end
	local height = math.max(minShare, rows / total)
	local top = (1 - height) * (math.clamp(first, 1, total - rows + 1) - 1) / (total - rows)
	return height, top
end

function HudLayout.firstFor(index: number, first: number, rows: number, total: number): number
	local last = math.max(total - rows + 1, 1)
	local f = first
	if index < f then
		f = index
	elseif index > f + rows - 1 then
		f = index - rows + 1
	end
	return math.clamp(f, 1, last)
end

function HudLayout.shareOf(first: number, rows: number, total: number): number
	if total <= rows then
		return 0
	end
	return HudLayout.clamp01((first - 1) / (total - rows))
end

function HudLayout.firstAt(share: number, rows: number, total: number): number
	if total <= rows then
		return 1
	end
	return 1 + HudLayout.clamp01(share) * (total - rows)
end

function HudLayout.listOffset(first: number, option: number, gap: number): number
	return (first - 1) * (option + gap)
end

function HudLayout.stepper(width: number, ring: number, padding: number, button: number): Stepper
	local inset = ring + padding
	return {
		minusX = inset,
		readoutX = inset + button,
		readout = width - 2 * inset - 2 * button,
		plusX = width - inset - button,
		button = button,
	}
end

function HudLayout.tabRows(count: number, columns: number?): (number, number)
	local cols = if columns ~= nil and columns > 0 then math.min(columns, math.max(count, 1)) else math.max(count, 1)
	return math.max(math.ceil(count / cols), 1), cols
end

function HudLayout.tabCell(width: number, columns: number, border: number, padding: number, gap: number): number
	return (width - 2 * border - 2 * padding - (columns - 1) * gap) / columns
end

function HudLayout.tabPlace(index: number, columns: number, cell: number, height: number, gap: number): (number, number)
	local column, row = (index - 1) % columns, (index - 1) // columns
	return column * (cell + gap), row * (height + gap)
end

function HudLayout.tabSpan(index: number, columns: number, gap: number): (number, number, number, number)
	local column = (index - 1) % columns
	return column / columns, column * gap / columns, 1 / columns, -(columns - 1) * gap / columns
end

function HudLayout.tabsHeight(rows: number, tab: number, gap: number, padding: number, border: number): number
	return HudLayout.listHeight(rows, tab, gap, padding, border)
end

function HudLayout.switchThumb(width: number, height: number, thumb: number, on: boolean): number
	local inset = (height - thumb) / 2
	return if on then width - inset - thumb else inset
end

function HudLayout.hoverLabel(disc: number, gap: number): number
	return disc + gap
end

function HudLayout.discFace(size: number, ring: number): number
	return size - 2 * ring
end

function HudLayout.fitText(width: number, room: number, px: number, minPx: number): (number, boolean)
	if width <= room then
		return px, true
	end
	local size = math.max(minPx, math.floor(px * room / width))
	return size, width * size / px <= room
end

-- each layer lets through its own transparency's share of what is under it
function HudLayout.over(top: number, under: number): number
	return top * under
end

function HudLayout.rowPlan(oldKeys: { string }, newKeys: { string }): { [number]: number }
	local free: { [string]: { number } } = {} -- each key's old rows not yet taken, in order
	for i, key in oldKeys do
		local rows = free[key]
		if rows == nil then
			rows = {}
			free[key] = rows
		end
		table.insert(rows, i)
	end
	local plan: { [number]: number } = {}
	for i, key in newKeys do
		local rows = free[key]
		local old = if rows ~= nil then table.remove(rows, 1) else nil
		if old ~= nil then
			plan[i] = old
		end
	end
	return plan
end

function HudLayout.listPress(selected: number?, index: number, repress: boolean): boolean
	return selected ~= index or repress
end

function HudLayout.estimateWidth(text: string, px: number, advance: number): number
	local chars = utf8.len(text)
	return (if chars ~= nil then chars else #text) * px * advance
end

-- Expanding panes keep their heading fixed. Only the body below it scrolls.
function HudLayout.expand(top: number, wanted: number, bottom: number): number
	return math.clamp(wanted, 0, math.max(0, bottom - top))
end
type Box = { x: number, y: number, w: number, h: number }
export type PanelScreen = {
	w: number,
	h: number,
	safe: { left: number, top: number, right: number, bottom: number },
	chat: Box?,
	movement: { [string]: Box },
}
-- One anchor per open window. Navigation and changes to rail membership
-- share it. A viewport resize starts a fresh measurement.
export type Anchor = { w: number?, h: number?, top: number? }
export type ViewSize = { w: number, h: number }
function HudLayout.anchor(): Anchor
	return {}
end

function HudLayout.openingTop(
	screen: ViewSize,
	topLimit: number,
	bottomLimit: number,
	height: number,
	anchor: Anchor?,
	midpoint: number?
): number
	if anchor ~= nil and anchor.w == screen.w and anchor.h == screen.h and anchor.top ~= nil then
		return math.max(topLimit, anchor.top)
	end
	local center = midpoint or screen.h / 2
	local top = math.clamp(center - height / 2, topLimit, math.max(topLimit, bottomLimit - height))
	if anchor ~= nil and height > 0 and bottomLimit > topLimit then
		anchor.w, anchor.h, anchor.top = screen.w, screen.h, top
	end
	return top
end

-- A panel requiring a minimum usable viewport may stand beside chat, or
-- below it on entry. A zero-sized result means the host should hide it.
export type Minimum = { w: number, h: number }
function HudLayout.panel(
	screen: PanelScreen,
	right: number,
	width: number,
	height: number,
	gap: number,
	anchor: Anchor?,
	midpoint: number?,
	minimum: Minimum?
): Box
	local safe = screen.safe
	local top = safe.top + gap
	local bottom = screen.h - safe.bottom - gap
	local edge = math.min(right, screen.w - safe.right - gap)
	local left = safe.left + gap
	local stick = screen.movement.Stick
	if stick ~= nil and screen.w > screen.h then
		left = math.max(left, stick.x + stick.w + gap)
	end
	local chat = screen.chat
	local fixed = if anchor ~= nil and anchor.w == screen.w and anchor.h == screen.h then anchor.top else nil
	if chat ~= nil and chat.x < edge and chat.y + chat.h + gap > (fixed or top) then
		local beside = math.max(left, chat.x + chat.w + gap)
		if minimum ~= nil and edge - beside < minimum.w and fixed == nil then
			top = chat.y + chat.h + gap
		else
			left = beside
		end
	end
	local x = math.max(left, edge - width)
	for _, box in screen.movement do
		if box.x < edge + gap and box.x + box.w + gap > x then
			bottom = math.min(bottom, box.y - gap)
		end
	end
	if minimum ~= nil and (edge - x < minimum.w or bottom - (fixed or top) < minimum.h) then
		return { x = edge, y = fixed or top, w = 0, h = 0 }
	end
	top = HudLayout.openingTop(screen, top, bottom, height, anchor, midpoint)
	return { x = x, y = top, w = math.max(0, edge - x), h = HudLayout.expand(top, height, bottom) }
end
return table.freeze(HudLayout)
