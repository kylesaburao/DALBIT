--!strict
-- HudToastStack: the one owner of the top-centre stack of passing messages (the staff banner, the sky car pilot's
-- warning pill, the MOON toast, the status pills' block): each claims a name and a size, and the stack asks HudRegions.solve for the boxes, so
-- they stack under the top inset, never overlap and stay in the safe area. Pure Luau on plain numbers, no Roblox API: the
-- runtime glue (HudToastStackHost) gives it the screen and Kit.Display's spacing. Tested by
-- studio/player/tests/hud_toast_stack.luau over the screen-size matrix.
-- The order, top of the stack first (Order, a claim's HudRegions priority): Readout (only pinned: a pill its owner places),
-- Banner (the staff banner), Pilot (the pilot's TOO HIGH and TURN BACK pill), Toast (MoonToast), Status (TopStack's block
-- of the status pills: ON SHIFT, the work line, FIRST NIGHT; one box as wide as the widest pill and as tall as the pills
-- stacked), the others all HudRegions' TopStack region. The status block is the lowest and stands at the band's bottom (the
-- `band` the glue gives: the y under the band the passing messages take), never higher, so it does not move while they stay
-- inside the band; when they reach lower it stands a RowGap (at least TargetSpacing) under the lowest of them, and it hides
-- when that leaves it outside the area, so no passing message hides under a status pill. Only Status is placed by this
-- module; the others are HudRegions' solve. A lower one slides down under the higher ones, or hides when no room is left. Boxes are screen px from the
-- screen's top left (HudRegions.Rect); the caller turns one into its own coordinates.
--   HudToastStack.Name                       the claim names: Readout, Banner, Pilot, Toast, Status
--   HudToastStack.Order                      each name's priority
--   HudToastStack.new() -> Stack             an empty stack
--   HudToastStack.shared() -> Stack          the client's one stack
--   stack.bind(refresh) routes changes to HudHost, which reads measure and feeds results to apply.
--   stack.setScreen(screen, spacing, band)   the screen, Kit.Display's spacing (HudRegions') and the band's bottom (screen y
--                                            px), set by the glue; boxes are solved from the first call
--   stack.claim(name, size) -> Handle        a claim by name (one per name; a second returns the first's handle)
--   handle.show(size, at)                    shown (or resized); `at` pins the box to a rect its owner placed
--   handle.hide()                            hidden
--   handle.box() -> Rect?                    its box now; nil hidden or no room
--   handle.onBox(fn) -> () -> ()             fn(box) is called when its box changes (nil: hide it), and at once with a box
--                                            it has; returns the disconnect
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudToastStack. Mirror of studio/player/client/HudToastStack.luau in
-- the project folder.
local HudRegions = require("./HudRegions")

export type Rect = HudRegions.Rect
export type Size = HudRegions.Size
export type Handle = {
	show: (size: Size, at: Rect?) -> (),
	hide: () -> (),
	box: () -> Rect?,
	onBox: (fn: (box: Rect?) -> ()) -> () -> (),
}
export type Stack = {
	bind: (invalidate: () -> ()) -> (),
	measure: (name: string, priority: number, minimum: number?) -> HudRegions.Claim?,
	apply: (name: string, box: Rect?) -> (),
	setScreen: (screen: HudRegions.Screen, spacing: HudRegions.Spacing, band: number) -> (),
	claim: (name: string, size: Size) -> Handle,
}

type Entry = {
	size: Size,
	at: Rect?,
	visible: boolean,
	box: Rect?,
	listeners: { (box: Rect?) -> () },
}

local HudToastStack = {}

local NAME = table.freeze({
	Readout = "Readout",
	Banner = "Banner",
	Pilot = "Pilot",
	Toast = "Toast",
	Status = "Status",
})
HudToastStack.Name = NAME
local ORDER: { [string]: number } = table.freeze({
	[NAME.Readout] = 4,
	[NAME.Banner] = 3,
	[NAME.Pilot] = 2,
	[NAME.Toast] = 1,
	[NAME.Status] = 0,
})
HudToastStack.Order = ORDER
-- every claim is in the one TopStack region: HudRegions keeps a higher claim clear of the places lower claims of other
-- regions would take, which would push a higher one down; within a region the priority order is the stack's order
local REGION: HudRegions.Region = HudRegions.Region.TopStack

local function same(a: Rect?, b: Rect?): boolean
	if a == nil or b == nil then
		return a == b
	end
	return a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h
end

-- the status block's box: centred, at the band's bottom or a gap under the lowest placed box of the rest if that is lower;
-- nil when that is outside the area (its top may stand in the margin, as the band's bottom does)
local function statusBox(
	screen: HudRegions.Screen,
	spacing: HudRegions.Spacing,
	band: number,
	boxes: { [string]: Rect },
	size: Size
): Rect?
	local area = HudRegions.area(screen, spacing)
	local gap = math.max(spacing.RowGap * screen.scale, spacing.TargetSpacing)
	local top = band
	for _, box in boxes do
		top = math.max(top, box.y + box.h + gap)
	end
	local rect: Rect = { x = area.x + (area.w - size.w) / 2, y = top, w = size.w, h = size.h }
	-- the band's bottom may stand above the area's top margin: the block keeps its place there, and must fit below and aside
	local reach = math.min(area.y, band)
	return if HudRegions.inside(rect, { x = area.x, y = reach, w = area.w, h = area.h + area.y - reach })
		then rect
		else nil
end

function HudToastStack.new(): Stack
	local entries: { [string]: Entry } = {}
	local handles: { [string]: Handle } = {}
	local screen: HudRegions.Screen? = nil
	local spacing: HudRegions.Spacing? = nil
	local band = 0 -- the status block's least top, screen y px

	local invalidate: (() -> ())? = nil
	local stack = {} :: Stack
	function stack.bind(refresh: () -> ())
		invalidate = refresh
		refresh()
	end
	function stack.measure(name: string, priority: number, minimum: number?): HudRegions.Claim?
		local e = entries[name]
		if e == nil or not e.visible then
			return nil
		end
		return { region = REGION, size = e.size, priority = priority, visible = true, at = e.at, minTop = minimum }
	end
	function stack.apply(name: string, box: Rect?)
		local e = entries[name]
		if e ~= nil and not same(box, e.box) then
			e.box = box
			for _, fn in table.clone(e.listeners) do
				fn(box)
			end
		end
	end
	local function resolve()
		if invalidate ~= nil then
			invalidate()
			return
		end
		if screen == nil or spacing == nil then
			return
		end
		local claims: { [string]: HudRegions.Claim } = {}
		for name, e in entries do
			if name ~= NAME.Status then
				claims[name] =
					{ region = REGION, size = e.size, priority = ORDER[name], visible = e.visible, at = e.at }
			end
		end
		local boxes = HudRegions.solve(screen, claims, spacing)
		local status = entries[NAME.Status]
		if status ~= nil then
			local box = if status.visible then statusBox(screen, spacing, band, boxes, status.size) else nil
			if box ~= nil then
				boxes[NAME.Status] = box
			end
		end
		for name in entries do
			stack.apply(name, boxes[name])
		end
	end

	function stack.setScreen(s: HudRegions.Screen, sp: HudRegions.Spacing, b: number)
		screen, spacing, band = s, sp, b
		resolve()
	end

	function stack.claim(name: string, size: Size): Handle
		local kept = handles[name]
		if kept ~= nil then
			return kept
		end
		assert(ORDER[name] ~= nil, "HudToastStack: unknown claim " .. name)
		local e: Entry = { size = size, at = nil, visible = false, box = nil, listeners = {} }
		entries[name] = e
		local handle = {} :: Handle
		function handle.show(sz: Size, at: Rect?)
			if e.visible and e.size.w == sz.w and e.size.h == sz.h and same(e.at, at) then
				return
			end
			e.size, e.at, e.visible = sz, at, true
			resolve()
		end
		function handle.hide()
			if not e.visible then
				return
			end
			e.visible = false
			resolve()
		end
		function handle.box(): Rect?
			return e.box
		end
		function handle.onBox(fn: (box: Rect?) -> ()): () -> ()
			table.insert(e.listeners, fn)
			if e.box ~= nil then
				fn(e.box)
			end
			return function()
				local i = table.find(e.listeners, fn)
				if i ~= nil then
					table.remove(e.listeners, i)
				end
			end
		end
		handles[name] = handle
		return handle
	end

	return stack
end

local shared: Stack? = nil

function HudToastStack.shared(): Stack
	local s = shared
	if s == nil then
		s = HudToastStack.new()
		shared = s
	end
	return s :: Stack
end

return table.freeze(HudToastStack)
