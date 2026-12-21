--!strict
-- Transit side sheets in device pixels. The activity boards specify a narrower
-- reading column than an edge panel. The caller owns one anchor per opening.
-- Offline coverage: tests/travel_layout.luau
local TravelLayout = {}
export type Metrics = { Target: number, Gap: number, Pad: number }
export type Screen = {
	w: number,
	h: number,
	safe: { left: number, right: number, top: number, bottom: number },
	movement: { [string]: Box },
	chat: Box?,
}
export type Box = { x: number, y: number, w: number, h: number }
export type Bounds = { left: number, right: number, top: number, bottom: number }
local WIDTH, COMPACT_WIDTH = 280, 256 -- activity.js .act-side
local ROUTE_HEIGHT = 56 -- activity.js .act-route
TravelLayout.RouteHeight = ROUTE_HEIGHT

-- Side-sheet padding follows the smaller activity board gutters.
function TravelLayout.padding(m: Metrics, compact: boolean): number
	return m.Pad - (if compact then m.Gap / 2 else m.Gap)
end

function TravelLayout.rows(count: number, m: Metrics): number
	return math.max(0, count * (m.Target + m.Gap) - m.Gap)
end

-- MOON hosts the title, route and two VIP action slots as one scrolling item.
TravelLayout.VipActions = 2
function TravelLayout.vipHeight(target: number, gap: number): number
	return (1 + TravelLayout.VipActions) * (target + gap) + ROUTE_HEIGHT
end

function TravelLayout.bounds(screen: Screen, compact: boolean, m: Metrics, fixed: number?): Bounds
	local safe = screen.safe
	local gap = m.Gap
	local top, bottom = safe.top + gap, screen.h - safe.bottom - gap
	local left, edge = safe.left + gap, screen.w - safe.right - gap
	local width = if compact then COMPACT_WIDTH else WIDTH
	local stick = screen.movement.Stick
	if stick ~= nil and screen.w > screen.h and stick.x + stick.w + gap + width <= edge then
		left = math.max(left, stick.x + stick.w + gap)
	end
	local chat = screen.chat
	if chat ~= nil and chat.x < left + width + gap and chat.y + chat.h + gap > (fixed or top) then
		if chat.x + chat.w + gap + width <= edge then
			left = math.max(left, chat.x + chat.w + gap)
		else
			top = math.max(top, chat.y + chat.h + gap)
		end
	end
	-- In portrait, chat can fill the entire space above the stick. Keep at
	-- least one row and the three pilot holds usable in the remaining lane.
	if stick ~= nil and left < stick.x + stick.w + gap then
		local pad = TravelLayout.padding(m, compact)
		local beside = stick.x + stick.w + gap
		local room = stick.y - gap - math.max(top, fixed or top)
		if room < m.Target + 2 * pad and edge - beside >= TravelLayout.rows(3, m) + 2 * pad then
			left = beside
		end
	end
	local right = math.min(edge, left + width)
	for _, box in screen.movement do
		if box.x < right + gap and box.x + box.w + gap > left then
			bottom = math.min(bottom, box.y - gap)
		end
	end
	return { left = left, right = right, top = top, bottom = bottom }
end

-- Symmetric cubic route from the activity board, normalised to its view box.
function TravelLayout.point(t: number, width: number): (number, number)
	local u = 1 - t
	return (6 * u ^ 3 + 3 * 68 * t * u ^ 2 + 3 * 156 * u * t ^ 2 + 218 * t ^ 3) * width / 224, 46 - 162 * t * u
end

return table.freeze(TravelLayout)
