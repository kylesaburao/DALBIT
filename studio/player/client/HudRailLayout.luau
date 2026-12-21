--!strict
-- One physical grid per HudHost batch. Owners request participation, never a
-- position. See studio/player/tests/hud_rail_layout.luau.
local EdgeSlot = require("./EdgeSlot")
local HudLayout = require("./HudLayout")
local HudRegions = require("./HudRegions")
local Layout = {}

-- EdgeSlot measures from the safe GUI. Translate back to HudRegions' full screen
-- once, reserving the full rail even when a second column is present.
function Layout.rail(
	screen: HudLayout.PanelScreen & { scale: number },
	order: string,
	name: string,
	shown: { [string]: boolean },
	spacing: EdgeSlot.Spacing
): (HudRegions.Rect?, number)
	local safe = screen.safe
	local h = screen.h - safe.top - safe.bottom
	local right = screen.w - safe.right
	local jump = screen.movement.Jump
	local jumpTop = if jump ~= nil then jump.y - safe.top else nil
	local s = screen.scale
	local slot = EdgeSlot.place(order, name, shown, h, s, spacing, jumpTop, safe.right)
	if slot == nil then
		return nil, 0
	end
	local _, count = EdgeSlot.index(order, name, shown)
	local x, y, size = EdgeSlot.hit(slot, right, h)
	local extent = EdgeSlot.extent(count, h, s, spacing, jumpTop, safe.right)
	return {
		x = x - size / 2,
		y = safe.top + y - size / 2,
		w = size,
		h = size,
	},
		right - extent - spacing.ButtonGap * s
end

-- A resize precedes the mounted discs' new absolute bounds. Use their fresh
-- slots on this one solve, before the opening anchor records the new top.
function Layout.midpoint(
	screen: HudLayout.PanelScreen & { scale: number },
	order: string,
	shown: { [string]: boolean },
	spacing: EdgeSlot.Spacing
): number?
	local spans: { EdgeSlot.Span } = {}
	for _, name in string.split(order, ",") do
		if shown[name] ~= false then
			local slot = Layout.rail(screen, order, name, shown, spacing)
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
type Spacing = EdgeSlot.Spacing & { EdgeButtons: string }
function Layout.solve(
	screen: Screen,
	requests: { [string]: HudRegions.Claim },
	spacing: Spacing,
	presence: { [string]: boolean },
	cover: unknown
): { [string]: HudRegions.Rect }
	local claims = table.clone(requests)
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
				local box = assert(Layout.rail(screen, order, name, shown, spacing))
				claims[name] = {
					region = HudRegions.Region.Rail,
					priority = claims[name].priority,
					visible = true,
					size = box,
					at = box,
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
