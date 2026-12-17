--!strict
-- Swing-door proximity in hinge coordinates. Project each oriented leaf part
-- onto the hinge axis once, then test roots against the leaf span and radius.
-- Tested by tests/door_clearance.luau.
local DoorClearance = {}
export type Span = { low: number, high: number }
function DoorClearance.include(span: Span, center: number, x: number, y: number, z: number)
	local extent = (math.abs(x) + math.abs(y) + math.abs(z)) / 2
	span.low = math.min(span.low, center - extent)
	span.high = math.max(span.high, center + extent)
end
function DoorClearance.near(span: Span, height: number, radius: number, reach: number): boolean
	return height >= span.low and height <= span.high and radius <= reach
end
return table.freeze(DoorClearance)
