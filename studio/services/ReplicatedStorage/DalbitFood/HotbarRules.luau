--!strict
-- The tools' hotbar, its rules (brief 37 answers 9, 26, 34 to 45, 56 to 58, 90): pure Luau on plain values and
-- Kit.Food.Tools.Hotbar's (`V`, passed in), so the offline test
-- (studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_rules.luau) checks them. Each slot's ring is HotbarRing's.
--
-- Slots are positions, not a list: `Slots<T>` maps a slot's index (1 at the left) to the item in it (the glue's Tool),
-- with holes where an item left. Every item has its own slot and identical items never stack (answer 90); a new item
-- takes the first free slot from the left and dragging a slot onto another swaps them (answer 43). Food and drink and
-- gear share the bar (answer 16), so it has no cap here: the server owns the 10-tool limit and HANDS FULL.
--   HotbarRules.firstFree(slots) -> number            the leftmost free slot
--   HotbarRules.indexOf(slots, item) -> number?       the item's slot
--   HotbarRules.add(slots, item) -> (Slots, number)   a copy with the item in the first free slot (or where it is)
--   HotbarRules.remove(slots, item) -> Slots          a copy without the item; its slot stays free
--   HotbarRules.swap(slots, a, b) -> Slots            a copy with slots a and b swapped (either may be free)
--   HotbarRules.sync(slots, items) -> Slots           the bar for the tools carried now (`items`): each keeps its slot,
--                                    the gone ones leave and new ones take the first free slots in `items`' order
--   HotbarRules.span(slots) -> number                 the rightmost taken slot (0 with none): the slots the bar shows
--   HotbarRules.count(slots) -> number                the items carried
-- Showing (answers 26, 56): the bar shows while the player carries any tool, gear included, never in photo mode, and
-- never under a panel it hides under (`under`: the hall DJ panel, which fills the screen's lower part; brief 61 item 141),
-- and never where the open edge panel leaves it no room (`covered`: HotbarRules.layout's, as the compact MOON panel on a
-- phone; board-check R3-7).
--   HotbarRules.visible(count, photo, under, covered?) -> boolean
--   HotbarRules.obstacles(panel?, jump?, rail?) -> { Rect }   what the bar keeps clear of: the right-edge discs' box
--                                    (`rail`, HotbarRules.rail) whenever it is given, so the bar never stands under the
--                                    disc column (beside a full-height panel it hides rather than move under the
--                                    discs); the open panel's box, and with it on touch the jump button's (`jump`,
--                                    Sprint's published box), so the bar never stands beside the panel over the jump
--                                    button (board-check R3-7)
--   HotbarRules.rail(discs, areaW, areaH) -> Rect?   the disc column's box in a GUI areaW x areaH px: the union of the
--                                    discs standing (`discs`, each an EdgeSlot.place slot: `inset` from the GUI's right
--                                    edge to the disc's right edge, `rise` from the GUI's middle up to its centre, `size`
--                                    its diameter); nil with none
-- Input (answers 34, 36, 51, 57, 58): the number keys 1 to 0 pick slots 1 to 10 (V.Keys); the same key or a click on
-- the equipped slot puts the tool away; the gamepad's D-pad steps through the bar (wrapping round its ends), its right
-- trigger takes a bite or sip and B puts the tool away (V.Gamepad). Any other input, the mouse wheel included, is no
-- action, so the wheel keeps zooming. Key numbers show on the keyboard only.
--   HotbarRules.ACTION, HotbarRules.DEVICE            the action kinds and the input devices
--   HotbarRules.action(V, keyName) -> Action?         the action of an Enum.KeyCode name
--   HotbarRules.keyLabel(V, slot) -> string?          the slot's key number ("1" to "9", "0" for the tenth), nil past
--   HotbarRules.showKeys(device) -> boolean           key numbers show (keyboard only)
--   HotbarRules.press(slots, equipped, slot) -> number?  the slot equipped after a key or click on `slot`
--   HotbarRules.step(slots, equipped, dir) -> number?    the slot equipped after a D-pad step (dir -1 left, 1 right)
--   HotbarRules.nameShown(V, hovered, equipped, switchedAt, now) -> boolean   a slot's name pill (answer 37): on hover,
--                                    and above the equipped slot for V.NameSeconds after a switch at `switchedAt`
-- Layout (answers 26, 45, 49, 56), in HUD px (before the HUD's UIScale `scale`, HudLayout.scale): the bar's slots
-- V.Gap apart, centred V.Margin up from the screen's bottom; as many slots as fit between the side margins show and the
-- rest scroll sideways. It sits V.ObstacleGap above any open order bar or panel (`obstacles`, screen px from the top left)
-- that its box would touch, never over it. When that would lift its top past V.Margin from the screen's top (a panel
-- as tall as the screen, as the MENU and MOON panels are on a phone or with long lists), it stays V.Margin up from the
-- bottom and moves sideways instead: into the free stretch of the bottom row (between the side margins, V.ObstacleGap clear of
-- every obstacle reaching into the row) that shows the most of its slots, nearest the centre on a tie, as near the
-- centre as that stretch allows, scrolling when the stretch holds fewer slots than it has. With no stretch holding a
-- slot it stays centred at the bottom, over the obstacle (Layout.covered, which the glue warns of). The HANDS FULL toast
-- sits V.Gap above the bar's top.
--   HotbarRules.layout(V, span, viewW, viewH, scale, obstacles) -> Layout
-- The bar's own scale: it lays out at max(floor, the HUD's scale), `floor` Kit.Display.PanelMinScale as every panel's, so
-- on a phone a slot stays Slot device px (a touch target) and its words at their reference size.
--   HotbarRules.scale(hud, floor) -> number
--   HotbarRules.slotAt(V, layout, x, scroll) -> number?  the slot under HUD px `x`, the bar scrolled `scroll` px
-- ModuleScript at ReplicatedStorage.DalbitFood.HotbarRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HotbarRules.luau in the project folder.
local HotbarRules = {}

local DIGITS = 10 -- the number row's digits: the tenth key reads 0

HotbarRules.ACTION = table.freeze({
	Select = "Select", -- a number key: its slot
	Prev = "Prev",
	Next = "Next",
	Use = "Use", -- a bite or sip
	PutAway = "PutAway",
})

HotbarRules.DEVICE = table.freeze({ Keyboard = "Keyboard", Touch = "Touch", Gamepad = "Gamepad" })

export type Slots<T> = { [number]: T }

export type Gamepad = { Prev: string, Next: string, Use: string, PutAway: string }

-- Kit.Food.Tools.Hotbar's values read here
export type Config = {
	Slot: number,
	Gap: number,
	ObstacleGap: number,
	Margin: number,
	NameSeconds: number,
	Keys: { string },
	Gamepad: Gamepad,
}

export type Action = { kind: string, slot: number? }

export type Rect = { x: number, y: number, w: number, h: number }
-- a right-edge disc's place (EdgeSlot.Slot, as far as the rail's box reads it), px
export type Disc = { inset: number, rise: number, size: number }

-- a stretch of the bottom row, HUD px from `a` to `b` across
type Stretch = { a: number, b: number }
-- the bar moved sideways: the slots it shows and its left, HUD px
type Side = { shown: number, x: number }

export type Layout = {
	shown: number, -- the slots in view
	scrolls: boolean, -- more slots than fit: the bar scrolls sideways
	x: number, -- the bar's left, HUD px
	y: number, -- the bar's top, HUD px
	width: number, -- the bar's width in view
	height: number, -- a slot's side
	contentWidth: number, -- every shown slot's width, scrolled through when wider than `width`
	covered: boolean, -- no place clear of the obstacles: the bar stands over one
}

-- ---------------------------------------------------------------- slots

local function copy<T>(slots: Slots<T>): Slots<T>
	return table.clone(slots)
end

function HotbarRules.firstFree<T>(slots: Slots<T>): number
	local i = 1
	while slots[i] ~= nil do
		i += 1
	end
	return i
end

function HotbarRules.indexOf<T>(slots: Slots<T>, item: T): number?
	for i, it in slots do
		if it == item then
			return i
		end
	end
	return nil
end

function HotbarRules.add<T>(slots: Slots<T>, item: T): (Slots<T>, number)
	local out = copy(slots)
	local at = HotbarRules.indexOf(out, item)
	if at ~= nil then
		return out, at
	end
	local free = HotbarRules.firstFree(out)
	out[free] = item
	return out, free
end

function HotbarRules.remove<T>(slots: Slots<T>, item: T): Slots<T>
	local out = copy(slots)
	local at = HotbarRules.indexOf(out, item)
	if at ~= nil then
		out[at] = nil
	end
	return out
end

function HotbarRules.swap<T>(slots: Slots<T>, a: number, b: number): Slots<T>
	local out = copy(slots)
	out[a], out[b] = slots[b], slots[a]
	return out
end

function HotbarRules.sync<T>(slots: Slots<T>, items: { T }): Slots<T>
	local held: { [T]: boolean } = {}
	for _, item in items do
		held[item] = true
	end
	local out: Slots<T> = {}
	for i, item in slots do
		if held[item] == true then
			out[i] = item
		end
	end
	for _, item in items do
		out = HotbarRules.add(out, item)
	end
	return out
end

function HotbarRules.span<T>(slots: Slots<T>): number
	local top = 0
	for i in slots do
		top = math.max(top, i)
	end
	return top
end

function HotbarRules.count<T>(slots: Slots<T>): number
	local n = 0
	for _ in slots do
		n += 1
	end
	return n
end

function HotbarRules.obstacles(panel: Rect?, jump: Rect?, rail: Rect?): { Rect }
	local out: { Rect } = {}
	if panel ~= nil then
		table.insert(out, panel)
		if jump ~= nil then
			table.insert(out, jump)
		end
	end
	if rail ~= nil then
		table.insert(out, rail)
	end
	return out
end

function HotbarRules.rail(discs: { Disc }, areaW: number, areaH: number): Rect?
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
	for _, d in discs do
		local r = areaW - d.inset
		local mid = areaH / 2 - d.rise
		left, right = math.min(left, r - d.size), math.max(right, r)
		top, bottom = math.min(top, mid - d.size / 2), math.max(bottom, mid + d.size / 2)
	end
	if right < left then
		return nil
	end
	return { x = left, y = top, w = right - left, h = bottom - top }
end

function HotbarRules.visible(count: number, photo: boolean, under: boolean, covered: boolean?): boolean
	return count > 0 and not photo and not under and covered ~= true
end

-- ---------------------------------------------------------------- input

function HotbarRules.action(V: Config, keyName: string): Action?
	for slot, key in V.Keys do
		if key == keyName then
			return { kind = HotbarRules.ACTION.Select, slot = slot }
		end
	end
	local pad = V.Gamepad
	if keyName == pad.Prev then
		return { kind = HotbarRules.ACTION.Prev }
	elseif keyName == pad.Next then
		return { kind = HotbarRules.ACTION.Next }
	elseif keyName == pad.Use then
		return { kind = HotbarRules.ACTION.Use }
	elseif keyName == pad.PutAway then
		return { kind = HotbarRules.ACTION.PutAway }
	end
	return nil
end

function HotbarRules.keyLabel(V: Config, slot: number): string?
	if slot < 1 or slot > #V.Keys then
		return nil
	end
	return tostring(slot % DIGITS)
end

function HotbarRules.showKeys(device: string): boolean
	return device == HotbarRules.DEVICE.Keyboard
end

function HotbarRules.press<T>(slots: Slots<T>, equipped: number?, slot: number): number?
	if slots[slot] == nil then
		return equipped -- a free slot: nothing to take out, the tool in hand stays
	end
	if equipped == slot then
		return nil
	end
	return slot
end

function HotbarRules.step<T>(slots: Slots<T>, equipped: number?, dir: number): number?
	local top = HotbarRules.span(slots)
	if top == 0 then
		return nil
	end
	local from = if equipped ~= nil then equipped elseif dir > 0 then 0 else top + 1
	for k = 1, top do
		local i = (from - 1 + k * dir) % top + 1
		if slots[i] ~= nil then
			return i
		end
	end
	return equipped
end

function HotbarRules.nameShown(
	V: Config,
	hovered: boolean,
	equipped: boolean,
	switchedAt: number?,
	now: number
): boolean
	if hovered then
		return true
	end
	return equipped and switchedAt ~= nil and now - switchedAt < V.NameSeconds
end

-- ---------------------------------------------------------------- layout

local function rowWidth(V: Config, n: number): number
	if n <= 0 then
		return 0
	end
	return n * V.Slot + (n - 1) * V.Gap
end

-- does the box (x, top, w, h), grown by `pad` all round, touch `r`?
local function touches(r: Rect, x: number, top: number, w: number, h: number, pad: number): boolean
	return r.x < x + w + pad and r.x + r.w > x - pad and r.y < top + h + pad and r.y + r.h > top - pad
end

-- the bar's bottom, lifted above every obstacle its box touches; each pass lifts it above at least one more, so it
-- settles within one pass per obstacle
local function settle(V: Config, obstacles: { Rect }, x: number, w: number, bottom: number): number
	for _ = 1, #obstacles + 1 do
		local lifted = bottom
		for _, r in obstacles do
			if touches(r, x, lifted - V.Slot, w, V.Slot, V.ObstacleGap) then
				lifted = math.min(lifted, r.y - V.ObstacleGap)
			end
		end
		if lifted == bottom then
			break
		end
		bottom = lifted
	end
	return bottom
end

-- the slots a stretch `length` HUD px wide holds
local function fitIn(V: Config, length: number): number
	return math.max(0, math.floor((length + V.Gap) / (V.Slot + V.Gap)))
end

-- the stretches of the bottom row (the bar's box with its bottom at `bottom`), HUD px across, between the side margins
-- and V.ObstacleGap clear of every obstacle reaching into the row
local function freeStretches(V: Config, obstacles: { Rect }, w: number, bottom: number): { Stretch }
	local top = bottom - V.Slot
	local blocked: { Stretch } = {}
	for _, r in obstacles do
		if r.y < bottom + V.ObstacleGap and r.y + r.h > top - V.ObstacleGap then
			table.insert(blocked, { a = r.x - V.ObstacleGap, b = r.x + r.w + V.ObstacleGap })
		end
	end
	table.sort(blocked, function(p: Stretch, q: Stretch): boolean
		return p.a < q.a
	end)
	local free: { Stretch } = {}
	local from, right = V.Margin, w - V.Margin
	for _, k in blocked do
		local to = math.min(k.a, right)
		if to > from then
			table.insert(free, { a = from, b = to })
		end
		from = math.max(from, k.b)
	end
	if right > from then
		table.insert(free, { a = from, b = right })
	end
	return free
end

-- the bar moved sideways in the bottom row: the stretch showing the most slots, nearest the centre on a tie; the slots
-- shown and the bar's left, or nil when no stretch holds a slot
local function beside(V: Config, obstacles: { Rect }, span: number, w: number, bottom: number): Side?
	local bestShown, bestX, bestOff = 0, 0, math.huge
	for _, k in freeStretches(V, obstacles, w, bottom) do
		local shown = math.min(span, fitIn(V, k.b - k.a))
		if shown > 0 then
			local width = rowWidth(V, shown)
			local x = math.clamp((w - width) / 2, k.a, k.b - width)
			local off = math.abs(x + width / 2 - w / 2)
			if shown > bestShown or (shown == bestShown and off < bestOff) then
				bestShown, bestX, bestOff = shown, x, off
			end
		end
	end
	if bestShown == 0 then
		return nil
	end
	return { shown = bestShown, x = bestX }
end

function HotbarRules.scale(hud: number, floor: number): number
	return math.max(floor, hud)
end

function HotbarRules.layout(
	V: Config,
	span: number,
	viewW: number,
	viewH: number,
	scale: number,
	obstacles: { Rect }
): Layout
	local w, h = viewW / scale, viewH / scale
	local fit = math.max(1, math.floor((w - 2 * V.Margin + V.Gap) / (V.Slot + V.Gap)))
	local shown = math.min(span, fit)
	local x = (w - rowWidth(V, shown)) / 2
	local inHud: { Rect } = {}
	for i, r in obstacles do
		inHud[i] = { x = r.x / scale, y = r.y / scale, w = r.w / scale, h = r.h / scale }
	end
	local lowest = h - V.Margin -- the bar's bottom at rest
	local bottom = settle(V, inHud, x, rowWidth(V, shown), lowest)
	local covered = false
	if bottom - V.Slot < V.Margin then
		-- lifted past the top margin: sideways along the bottom row instead
		bottom = lowest
		local side = beside(V, inHud, span, w, lowest)
		if side ~= nil then
			shown, x = side.shown, side.x
		else
			covered = true
		end
	end
	return table.freeze({
		shown = shown,
		scrolls = span > shown,
		x = x,
		y = bottom - V.Slot,
		width = rowWidth(V, shown),
		height = V.Slot,
		contentWidth = rowWidth(V, span),
		covered = covered,
	})
end

function HotbarRules.slotAt(V: Config, layout: Layout, x: number, scroll: number): number?
	local along = x - layout.x
	if along < 0 or along > layout.width then
		return nil
	end
	along += scroll
	local pitch = V.Slot + V.Gap
	local i = math.floor(along / pitch) + 1
	if along - (i - 1) * pitch > V.Slot or along > layout.contentWidth then
		return nil -- in the gap between two slots
	end
	return i
end

return HotbarRules
