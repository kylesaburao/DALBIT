-- Where a disc stands among the screen's right-edge discs (Kit.Display.EdgeButtons, README section 28): pure Luau on
-- plain values, shared by every disc's client (the STAFF disc, SkyPanel; the emote disc, EmoteWheel; the settings gear,
-- Settings; the dance disc, DanceHud; the photo disc) and driven by the offline tests (studio/player/tests/edge.luau).
-- The discs stand in rows ButtonSize + ButtonGap apart (a pitch), ScreenMargin in from the right edge
-- (Kit.Display's spacing system, whole Units, at the HUD scale), the lowest one pitch under the dance disc's spot at the screen's
-- middle (so in ECLIPSE the settings gear, first in EdgeButtons, stands under DANCE, second, at that spot). The rows
-- are those whose disc stays ScreenMargin under the screen's top, at least one. The discs this player has take them
-- in EdgeButtons' order, upward in the edge column from the lowest; when the rows run out the order continues in the
-- next column in (a pitch to the left), downward from its top row, then upward in the one after, and so on. So every
-- disc keeps a pitch from its neighbours both ways (none overlaps another), stays inside the screen's top and right
-- margins and no lower than the lowest row, and the order reads as one path.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EdgeSlot. Mirror of studio/player/client/EdgeSlot.luau in the
-- project folder.
local EdgeSlot = {}

-- A disc's place, in the units of the screen size given (screen px at scale s): `inset` from the screen's right edge
-- to the disc's right edge, `rise` from the screen's middle up to the disc's centre, `size` its diameter; `column`
-- (1 the edge column) and `row` (1 the lowest, one pitch under the middle) on the grid. With AnchorPoint (1, 0.5)
-- its Position is UDim2.new(1, -inset, 0.5, -rise).
export type Slot = { inset: number, rise: number, size: number, column: number, row: number }

-- The discs this player has before `name` in `order` (EdgeButtons, comma-separated), counting `name` itself: its
-- place along the path from 1. `has[disc] == false` leaves a disc out (a disc the player lacks, such as STAFF for
-- everyone but staff, or one hidden here, such as DANCE outside the club); any other disc counts. nil when `name`
-- isn't in `order`.
function EdgeSlot.index(order: string, name: string, has: { [string]: boolean }): number?
	local count = 0
	for _, disc in string.split(order, ",") do
		if disc == name then
			return count + 1
		elseif has[disc] ~= false then
			count += 1
		end
	end
	return nil
end

-- The lowest row's rise: one pitch under the dance disc's spot (the screen's middle, rise 0).
local function base(pitch: number): number
	return -pitch
end

-- The rows one column holds on a screen screenH tall at scale s: from the lowest row up, those whose disc stays
-- ScreenMargin under the top, at least one.
function EdgeSlot.rows(screenH: number, s: number, p): number
	local size, pitch = p.ButtonSize * s, (p.ButtonSize + p.ButtonGap) * s
	return math.max(1, math.floor((screenH / 2 - p.ScreenMargin * s - size / 2 - base(pitch)) / pitch) + 1)
end

-- Where disc `name` stands on a screen screenH tall (the ScreenGui's height, under the topbar's inset) at the HUD
-- scale s, with `p` Kit.Display's ScreenMargin, ButtonSize and ButtonGap (read by name): see Slot. nil when
-- `name` isn't in `order`. The screen's width doesn't enter: the columns grow inward from the right edge.
function EdgeSlot.place(order: string, name: string, has: { [string]: boolean }, screenH: number, s: number, p): Slot?
	local i = EdgeSlot.index(order, name, has)
	if i == nil then
		return nil
	end
	local rows = EdgeSlot.rows(screenH, s, p)
	local column, along = (i - 1) // rows + 1, (i - 1) % rows + 1
	-- odd columns run upward, even ones downward from their top row
	local row = if column % 2 == 1 then along else rows + 1 - along
	local size, pitch = p.ButtonSize * s, (p.ButtonSize + p.ButtonGap) * s
	return {
		inset = p.ScreenMargin * s + (column - 1) * pitch,
		rise = base(pitch) + (row - 1) * pitch,
		size = size,
		column = column,
		row = row,
	}
end

return EdgeSlot
