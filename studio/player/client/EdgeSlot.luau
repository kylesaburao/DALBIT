--!strict
-- Where a disc stands among the screen's right-edge discs (Kit.Display.EdgeButtons, README section 29), shared by every
-- disc's client (the settings gear, Settings; the STAFF disc, SkyPanel; the dance disc, DanceHud; the emote disc,
-- EmoteWheel; the MOON disc, MoonHud; the photo disc, PhotoCamera; the DECKS disc, MixPanel through MixPanelEdge) and
-- driven by the offline tests (studio/player/tests/edge.luau).
-- Which discs are present is the module's too: Kit.Display.EdgePresence names the discs that come and go and the
-- LocalPlayer attribute true while each is shown (STAFF for staff); every other disc in EdgeButtons (DANCE among them)
-- is always present. A client calls EdgeSlot.watch once (re-placing on every presence change) and EdgeSlot.place with
-- EdgeSlot.shown on every rescale. One edge disc's panel is open at a time (photo mode counts as one): the LocalPlayer
-- attribute Kit.Display.EdgeOpenAttribute (set locally, never by the server) names the disc whose panel is open, and
-- each disc's client holds an EdgeSlot.panel that opens, closes and toggles its own and follows that attribute, so
-- opening one closes the other; a disc that stops being present (Kit.Display.EdgePresence) closes its panel. It touches
-- a Player only through GetAttribute, SetAttribute and GetAttributeChangedSignal.
-- The present discs stand in rows ButtonSize + ButtonGap apart (a pitch), ScreenMargin in from the right edge
-- (Kit.Display's spacing system, whole Units, at the HUD scale), in EdgeButtons' order upward from the lowest, the
-- column centred on the screen's vertical middle. A column holds the rows whose discs stay ScreenMargin inside the
-- screen's top and bottom (at least one). When the present discs don't fit one column at ButtonGap, the gap tightens
-- to RowGap (the spacing system's gap between buttons in a row) (with all eight discs up a landscape phone needs two);
-- when they don't fit at RowGap either, the edge column fills and the rest continue in the next column in (a pitch to
-- the left), downward from its top, then upward in the one after, and so on, each column centred on the middle on its
-- own (a shorter column stands half a pitch off the edge column's rows when their counts differ by an odd number; half
-- a pitch is whole Units). So every disc keeps a pitch from its neighbours (none overlaps another) and stays inside the
-- screen's margins, the first present disc in EdgeButtons is the lowest, and the order reads as one path.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EdgeSlot. Mirror of studio/player/client/EdgeSlot.luau in the
-- project folder.
local EdgeSlot = {}

-- A disc's place, in the units of the screen size given (screen px at scale s): `inset` from the screen's right edge
-- to the disc's right edge, `rise` from the screen's middle up to the disc's centre, `size` its diameter; `column`
-- (1 the edge column) and `row` (1 the column's lowest) on the grid. With AnchorPoint (1, 0.5) its Position is
-- UDim2.new(1, -inset, 0.5, -rise).
export type Slot = { inset: number, rise: number, size: number, column: number, row: number }

-- Kit.Display's spacing values a place is worked out from (read by name), px at ReferenceHeight.
export type Spacing = { ScreenMargin: number, ButtonSize: number, ButtonGap: number, RowGap: number }

-- The discs that come and go and the attribute that shows each, from Kit.Display.EdgePresence ("<disc>=<attribute>",
-- comma-separated).
function EdgeSlot.presence(spec: string): { [string]: string }
	local map = {}
	for _, pair in string.split(spec, ",") do
		local disc, attribute = string.match(pair, "^([^=]+)=([^=]+)$")
		assert(disc and attribute, "EdgeSlot: not a <disc>=<attribute> pair: " .. pair)
		map[disc] = attribute
	end
	return map
end

-- Which of the discs that come and go `player` shows now (by Kit.Display.EdgePresence `spec`): disc -> its attribute
-- is true. Every disc not named there is always present.
function EdgeSlot.shown(player: any, spec: string): { [string]: boolean }
	local shown = {}
	for disc, attribute in EdgeSlot.presence(spec) do
		shown[disc] = player:GetAttribute(attribute) == true
	end
	return shown
end

-- Calls `callback` whenever one of the presence attributes (Kit.Display.EdgePresence `spec`) changes on `player`, as
-- every disc moves when one comes or goes; returns the connections.
function EdgeSlot.watch(player: any, spec: string, callback: () -> ()): { any }
	local connections = {}
	for _, attribute in EdgeSlot.presence(spec) do
		local connection = player:GetAttributeChangedSignal(attribute):Connect(callback)
		table.insert(connections, connection)
	end
	return connections
end

-- One edge disc's panel, `name` the disc's (Kit.Display.EdgeButtons): `apply(open)` shows or hides it, called once
-- per change of its state. open() opens it and closes whichever other is open; close() closes it; toggle() does
-- either (the disc's press: a panel has no close button); isOpen() says which. The LocalPlayer attribute `attribute`
-- (Kit.Display.EdgeOpenAttribute) holds the open disc's name, nil when none is open: this panel follows it, closing
-- when another disc's name takes it, and starts closed (clearing its own name left over). When the disc stops being
-- present by `spec` (Kit.Display.EdgePresence: STAFF revoked) its panel closes; a nil `spec` leaves the closing to the
-- disc's own client (DECKS, whose presence also goes while its open panel draws a DECKS button of its own).
export type Panel = {
	open: () -> (),
	close: () -> (),
	toggle: () -> (),
	isOpen: () -> boolean,
	connections: { any },
}
function EdgeSlot.panel(player: any, attribute: string, spec: string?, name: string, apply: (boolean) -> ()): Panel
	local isOpen = false
	local function set(open: boolean)
		if open ~= isOpen then
			isOpen = open
			apply(open)
		end
	end
	local panel = {} :: Panel
	function panel.open()
		set(true)
		player:SetAttribute(attribute, name)
	end
	function panel.close()
		set(false)
		if player:GetAttribute(attribute) == name then
			player:SetAttribute(attribute, nil)
		end
	end
	function panel.toggle()
		if isOpen then
			panel.close()
		else
			panel.open()
		end
	end
	function panel.isOpen(): boolean
		return isOpen
	end
	if player:GetAttribute(attribute) == name then
		player:SetAttribute(attribute, nil)
	end
	-- the attribute read when its change arrives (deferred or not), so the latest opening wins
	panel.connections = {
		player:GetAttributeChangedSignal(attribute):Connect(function()
			set(player:GetAttribute(attribute) == name)
		end),
	}
	local shownBy = if spec ~= nil then EdgeSlot.presence(spec)[name] else nil
	if shownBy ~= nil then
		local connection = player:GetAttributeChangedSignal(shownBy):Connect(function()
			if player:GetAttribute(shownBy) ~= true then
				panel.close()
			end
		end)
		table.insert(panel.connections, connection)
	end
	return panel
end

-- The present discs of `order` (EdgeButtons, comma-separated) by `shown` (disc -> false leaves it out; any other
-- counts), with `name`, the disc asking, always among them: `name`'s place along the path from 1 (nil when `name`
-- isn't in `order`) and their count.
function EdgeSlot.index(order: string, name: string, shown: { [string]: boolean }): (number?, number)
	local index, count = nil, 0
	for _, disc in string.split(order, ",") do
		if disc == name then
			count += 1
			index = count
		elseif shown[disc] ~= false then
			count += 1
		end
	end
	return index, count
end

-- The rows one column holds on a screen screenH tall at scale s with `gap` (px at ReferenceHeight) between discs:
-- those whose disc stays ScreenMargin inside the screen's top and bottom, at least one.
function EdgeSlot.rows(screenH: number, s: number, p: Spacing, gap: number): number
	local size, pitch = p.ButtonSize * s, (p.ButtonSize + gap) * s
	return math.max(1, math.floor((screenH - 2 * p.ScreenMargin * s - size) / pitch) + 1)
end

-- The gap between `n` present discs on a screen screenH tall at scale s (px at ReferenceHeight): ButtonGap when they
-- fit one column at it, else RowGap.
function EdgeSlot.gap(n: number, screenH: number, s: number, p: Spacing): number
	return if EdgeSlot.rows(screenH, s, p, p.ButtonGap) >= n then p.ButtonGap else p.RowGap
end

-- Where disc `name` stands on a screen screenH tall (the ScreenGui's height, under the topbar's inset) at the HUD
-- scale s, among the discs present by `shown` (EdgeSlot.shown), with `p` Kit.Display's ScreenMargin, ButtonSize,
-- ButtonGap and RowGap (read by name): see Slot. nil when `name` isn't in `order`. The screen's width doesn't enter:
-- the columns grow inward from the right edge.
function EdgeSlot.place(
	order: string,
	name: string,
	shown: { [string]: boolean },
	screenH: number,
	s: number,
	p: Spacing
): Slot?
	local i, n = EdgeSlot.index(order, name, shown)
	if i == nil then
		return nil
	end
	local gap = EdgeSlot.gap(n, screenH, s, p)
	local rows = EdgeSlot.rows(screenH, s, p, gap)
	local column, along = (i - 1) // rows + 1, (i - 1) % rows + 1
	local held = math.min(rows, n - (column - 1) * rows) -- the discs in this column
	-- odd columns run upward, even ones downward from their top row
	local row = if column % 2 == 1 then along else held + 1 - along
	local size, pitch = p.ButtonSize * s, (p.ButtonSize + gap) * s
	return {
		inset = p.ScreenMargin * s + (column - 1) * pitch,
		rise = (row - (held + 1) / 2) * pitch,
		size = size,
		column = column,
		row = row,
	}
end

return EdgeSlot
