--!strict
-- One physical grid per HudHost batch. Owners request participation, never a
-- position. See studio/player/tests/hud_rail_layout.luau.
local Disc = require("./EdgeDiscRules")
local EdgeSlot = require("./EdgeSlot")
local HudLayout = require("./HudLayout")
local HudRegions = require("./HudRegions")
local Layout = {}

type View = HudLayout.PanelScreen & { scale: number, phone: boolean? }
type Display = EdgeSlot.Spacing & { ScreenDisc: number, ScreenCompactDisc: number, ScreenGap: number }

-- EdgeSlot wraps the list above Jump. Pass device pixels so each step is
-- one rendered disc plus the same margin even when the column fills.
local function pixels(screen: View, display: Display): (EdgeSlot.Spacing, number)
	local diameter = if screen.phone == true then display.ScreenCompactDisc else display.ScreenDisc
	local scaled = display.ButtonSize * screen.scale
	local size = Disc.diameter(scaled, diameter)
	return {
		ScreenMargin = display.ScreenMargin * screen.scale,
		ButtonSize = size,
		ButtonGap = display.ScreenGap,
		RowGap = display.ScreenGap,
		TargetSpacing = display.TargetSpacing,
	},
		math.floor((scaled - size) / 2)
end

local function bounds(screen: View): (number, number, number?)
	local safe = screen.safe
	local h = screen.h - safe.top - safe.bottom
	local right = screen.w - safe.right
	local jump = screen.movement.Jump
	return h, right, if jump ~= nil then jump.y - safe.top else nil
end

-- Panels reserve the full scaled rail, independently of the visible hit boxes.
function Layout.panelRight(
	screen: View,
	order: string,
	name: string,
	shown: { [string]: boolean },
	spacing: EdgeSlot.Spacing
): number
	local index, count = EdgeSlot.index(order, name, shown)
	if index == nil then
		return 0
	end
	local h, right, jumpTop = bounds(screen)
	local extent = EdgeSlot.extent(count, h, screen.scale, spacing, jumpTop, screen.safe.right)
	return right - extent - spacing.ButtonGap * screen.scale
end

-- Keep the outer column on its centreline. Preserve fractional rises so
-- odd pitches stay equal when translating from safe GUI to screen pixels.
local function box(
	screen: View,
	order: string,
	name: string,
	shown: { [string]: boolean },
	grid: EdgeSlot.Spacing,
	padding: number
): HudRegions.Rect?
	local h, right, jumpTop = bounds(screen)
	local slot = EdgeSlot.place(order, name, shown, h, 1, grid, jumpTop, screen.safe.right)
	if slot == nil then
		return nil
	end
	local size = slot.size
	return {
		x = right - math.floor(slot.inset) - padding - size,
		y = screen.safe.top + (h - size) / 2 - slot.rise,
		w = size,
		h = size,
	}
end

function Layout.rail(
	screen: View,
	order: string,
	name: string,
	shown: { [string]: boolean },
	spacing: Display
): (HudRegions.Rect?, number)
	return box(screen, order, name, shown, pixels(screen, spacing)),
		Layout.panelRight(screen, order, name, shown, spacing)
end

-- A resize precedes the mounted discs' new absolute bounds. Use their fresh
-- slots on this one solve, before the opening anchor records the new top.
function Layout.midpoint(screen: View, order: string, shown: { [string]: boolean }, spacing: Display): number?
	local spans: { EdgeSlot.Span } = {}
	local grid, padding = pixels(screen, spacing)
	for _, name in string.split(order, ",") do
		if shown[name] ~= false then
			local slot = box(screen, order, name, shown, grid, padding)
			if slot ~= nil then
				table.insert(spans, { y = slot.y, h = slot.h })
			end
		end
	end
	return EdgeSlot.midpoint(spans)
end

-- A request depends on its feature and its GUI. Root visibility is an output
-- of the solve, so an unassigned hit box cannot suppress its own restoration.
function Layout.request(enabled: boolean, eligible: (() -> boolean)?, priority: number): HudRegions.Claim?
	if not enabled or (eligible ~= nil and not eligible()) then
		return nil
	end
	return { region = HudRegions.Region.Rail, priority = priority, visible = true, size = { w = 0, h = 0 } }
end

-- Snapshot membership independently of prior output. A hidden claim must be
-- eligible again on the next solve, even if nothing else moved on screen.
type Screen = HudRegions.Screen & HudLayout.PanelScreen
type Spacing = Display & { EdgeButtons: string }
function Layout.solve(
	screen: Screen,
	requests: { [string]: HudRegions.Claim },
	spacing: Spacing,
	presence: { [string]: boolean },
	cover: unknown
): { [string]: HudRegions.Rect }
	local claims = table.clone(requests)
	local grid, padding = pixels(screen, spacing)
	local order = spacing.EdgeButtons
	local names = string.split(order, ",")
	local shown: { [string]: boolean } = {}
	for _, name in names do
		local claim = claims[name]
		local mounted = claim ~= nil and claim.region == HudRegions.Region.Rail
		shown[name] = mounted and claim.visible and presence[name] ~= false and EdgeSlot.shows(name, cover)
		if mounted and not shown[name] then
			claims[name] = nil
		end
	end

	-- Repack around higher priority reservations within this batch. Each retry
	-- removes at least one disc. None of the intermediate boxes reach a GUI.
	local boxes: { [string]: HudRegions.Rect }
	local changed: boolean
	repeat
		for _, name in names do
			if shown[name] then
				local rect = assert(box(screen, order, name, shown, grid, padding))
				claims[name] = {
					region = HudRegions.Region.Rail,
					priority = claims[name].priority,
					visible = true,
					size = rect,
					at = rect,
				}
			end
		end
		boxes = HudRegions.solve(screen, claims, spacing)
		changed = false
		for _, name in names do
			if shown[name] and boxes[name] == nil then
				shown[name] = false
				claims[name] = nil
				changed = true
			end
		end
	until not changed
	return boxes
end

return table.freeze(Layout)
