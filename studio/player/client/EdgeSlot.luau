--!strict
-- Where a disc stands among the screen's right-edge discs (Kit.Display.EdgeButtons, README section 29), shared by every
-- disc's client (the settings gear, Settings; the STAFF disc, SkyPanel; the dance disc, DanceHud; the emote disc,
-- EmoteWheel; the MOON disc, MoonHud; the photo disc, PhotoCamera; the DECKS disc, MixPanel through MixPanelEdge; the
-- away copy, DalbitFood's AwayTimer; the DJ LINE disc, DjLine) and driven by the offline tests (studio/player/tests/edge.luau).
-- Which discs are present is the module's too: Kit.Display.EdgePresence names the discs that come and go and the
-- LocalPlayer attribute set while each is shown (EdgeSlot.present: any value but nil and false, so true for STAFF, the venue's
-- id for DJ LINE); every other disc in EdgeButtons (DANCE among them) is always present. HudHost packs the mounted, eligible discs
-- from one snapshot whenever presence or viewport geometry changes. One edge disc's panel is open at a time (photo mode counts as one): the LocalPlayer
-- attribute Kit.Display.EdgeOpenAttribute (set locally, never by the server) names the disc whose panel is open, and
-- each disc's client holds an EdgeSlot.panel that opens, closes and toggles its own and follows that attribute, so
-- opening one closes the other; a disc that stops being present (Kit.Display.EdgePresence) closes its panel. It touches
-- a Player only through GetAttribute, SetAttribute and GetAttributeChangedSignal.
-- The present discs stand in rows ButtonSize + ButtonGap apart (a pitch), the edge column's right edge flush to the
-- device's safe inset on the right, or ScreenMargin in from the screen's right edge where the inset is smaller
-- (EdgeSlot.margin; Kit.Display's spacing system, whole Units, at the HUD scale; the phone boards' discs stand flush to
-- the notch's inset), in EdgeButtons' order upward from the lowest, the
-- column centred on the screen's vertical middle. A column holds the rows whose discs stay ScreenMargin inside the
-- screen's top and its floor (at least one): ScreenMargin over the bottom, and on a touch screen ScreenMargin over the
-- touch jump button's top, the edge column lifted from the middle just enough to stand on that floor where centred it
-- would cross it (on a landscape phone it stands on the floor). When the present discs don't fit one column at
-- ButtonGap, the gap tightens to RowGap (the spacing system's gap between buttons in a row) only where RowGap at the
-- HUD scale keeps Kit.Display.TargetSpacing device px (ui-loop metric 6), else it stays ButtonGap; when they still don't fit, the edge column fills and the rest continue in the next column in (a pitch to
-- the left), downward from its top, then upward in the one after, and so on, each column centred on the edge column's
-- middle on its own (a shorter column stands half a pitch off the edge column's rows when their counts differ by an
-- odd number; half a pitch is whole Units). With all eight discs up: one column at 1366x768, 1024x768, 1510x855 and
-- 1920x1080; two (7 + 1, at ButtonGap) at 1280x600 and 1000x585; three (3, 3, 2) on a touch phone at 844x390 and
-- 667x375. So every disc keeps a pitch from its neighbours (none overlaps another, and none is nearer another than
-- TargetSpacing), stays inside the screen's margins and over the jump button, the first present disc in EdgeButtons is
-- the lowest, and the order reads as one path.
-- Every disc's client passes the same inputs, so all discs agree on one layout: its ScreenGui's height in screen px,
-- the HUD scale (SettingsRules.scale of the viewport's height; a client drawing under a UIScale divides the slot by
-- it), and on touch the jump button's top in its GUI's px: the box the Sprint client publishes in the LocalPlayer
-- attribute Kit.Display.EdgeJumpAttribute (a Rect in absolute GUI px, measured from PlayerGui.TouchGui's JumpButton,
-- else EdgeSlot.jumpRule's, nil off touch), read with EdgeBox.read against the GUI's AbsolutePosition. A client watches
-- that attribute with EdgeSlot.watch's `jump`. Each passes too the device's safe inset at its GUI's right
-- (HudViewport.safeRight of that GUI, which keeps to the safe insets).
-- A panel that covers the rail (on a phone, the hall DJ panel, the DJ LINE panel and the MOON panel while open; brief 61
-- items 158, 165.4 and 186.1) keeps one disc there: the LocalPlayer attribute Kit.Display.EdgeCoverAttribute (set locally
-- by that panel's client, nil while nothing covers the rail) names the disc that keeps showing, and every other disc hides
-- until it clears (EdgeSlot.shows, watched with EdgeSlot.watch's `cover`). The hidden discs keep their places meanwhile,
-- so they come back where they were; the MOON panel's own disc stands alone in the edge column (EdgeSlot.standing).
--   EdgeSlot.shows(name, keep) -> boolean   disc `name` shows: nothing covers the rail (`keep`, the attribute's value, not
--                                           a string) or it is the disc kept
--   EdgeSlot.clear(name, keep, open, panel) -> boolean   a control off the rail that an edge panel can reach (the touch RUN
--                                           disc) shows: EdgeSlot.shows(name, keep) and the edge panel open (`open`, the
--                                           Kit.Display.EdgeOpenAttribute value) is not `panel` (the hall DJ panel: nothing
--                                           overlaps it, brief 61 item 155.2)
-- On a phone every open edge panel keeps only its own disc on the rail (brief 61 item 186.1; items 158 and 165.4 are cases
-- of it), the disc that closes it, standing alone in the edge column, so the panel gets the room the rest leave:
--   EdgeSlot.phone(w, h, shortSide) -> boolean   a phone: the screen's short side is `shortSide` (Kit.Display.PhoneShortSide)
--                                           or less
--   EdgeSlot.kept(phone, open) -> string?   the one disc the rail keeps: on a phone while an edge panel is open (`open`, the
--                                           Kit.Display.EdgeOpenAttribute value, any type), that panel's disc; nil (every
--                                           disc) otherwise
--   EdgeSlot.alone(order, keep) -> { [string]: boolean }   the presence that stands `keep` alone: every other disc of
--                                           `order` (EdgeButtons, comma-separated) absent, for EdgeSlot.place and index
--   EdgeSlot.standing(order, name, shown, keep) -> { [string]: boolean }   the presence disc `name` stands among:
--                                           EdgeSlot.alone(order, name) while the rail's cover (`keep`, the
--                                           EdgeCoverAttribute's value) is its own, else `shown` (EdgeSlot.shown)
--   EdgeSlot.cover(player, attribute, name, on)   a panel's cover on the rail (`attribute`, Kit.Display.EdgeCoverAttribute):
--                                           `name`, its own disc, while `on` (the panel open on a phone); off, cleared
--                                           only while it holds `name`, so another panel's cover stays. It writes only
--                                           on a change. The MOON, MENU, DESK and STAFF panels' clients publish their covers by it
--   EdgeSlot.coverOpen(player, open, attribute, name, phone)   EdgeSlot.cover for a panel that is the open edge panel
--                                           (`open`, Kit.Display.EdgeOpenAttribute, names `name`): on while `phone` and
--                                           it is open (the settings panel's and the DANCE panel's clients publish by it)
--   EdgeSlot.extent(n, screenH, s, p, jumpTop, safeRight) -> number   the rail's width from its GUI's right edge,
--                                           screen px: its columns of `n` present discs (EdgeSlot.grid) and the edge
--                                           column's place (EdgeSlot.place's)
--   EdgeSlot.top(order, shown, screenH, s, p, jumpTop, safeRight) -> number   the highest present disc's top edge, px from
--                                           the screen's top (math.huge with none present): where the rail reaches up
--   EdgeSlot.margin(inset, margin) -> number   how far a HUD element stands from the screen's edge on one side, px: flush
--                                           to the device's safe inset there (`inset`), or `margin` in where the inset
--                                           is smaller. The rail's right edge and the compact MOON panel's other sides
--                                           (MoonLayout) stand by it
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EdgeSlot. Mirror of studio/player/client/EdgeSlot.luau in the
-- project folder.
local EdgeSlot = {}

-- A disc's place, in the units of the screen size given (screen px at scale s): `inset` from its GUI's right edge (the
-- safe area's, as every disc's GUI keeps to the device's safe insets) to the disc's right edge, `rise` from the screen's middle up to the disc's centre, `size` its diameter; `column`
-- (1 the edge column) and `row` (1 the column's lowest) on the grid. With AnchorPoint (1, 0.5) its Position is
-- UDim2.new(1, -inset, 0.5, -rise).
export type Slot = { inset: number, rise: number, size: number, column: number, row: number }

-- Kit.Display's spacing values a place is worked out from (read by name), px at ReferenceHeight (TargetSpacing device
-- px).
export type Spacing = {
	ScreenMargin: number,
	ButtonSize: number,
	ButtonGap: number,
	RowGap: number,
	TargetSpacing: number,
}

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

-- Whether a presence attribute's value shows its disc: set to anything but false
function EdgeSlot.present(value: unknown): boolean
	return value ~= nil and value ~= false
end

-- Which of the discs that come and go `player` shows now (by Kit.Display.EdgePresence `spec`): disc -> its attribute
-- is present (EdgeSlot.present). Every disc not named there is always present.
function EdgeSlot.shown(player: any, spec: string): { [string]: boolean }
	local shown = {}
	for disc, attribute in EdgeSlot.presence(spec) do
		shown[disc] = EdgeSlot.present(player:GetAttribute(attribute))
	end
	return shown
end

-- Calls `callback` whenever one of the presence attributes (Kit.Display.EdgePresence `spec`) changes on `player`, as
-- every disc moves when one comes or goes, when `jump` (Kit.Display.EdgeJumpAttribute) is given, whenever the jump
-- button's published box does, and when `cover` (Kit.Display.EdgeCoverAttribute) is given, whenever a panel starts or
-- stops covering the rail; returns the connections.
function EdgeSlot.watch(player: any, spec: string, callback: () -> (), jump: string?, cover: string?): { any }
	local connections = {}
	for _, attribute in EdgeSlot.presence(spec) do
		local connection = player:GetAttributeChangedSignal(attribute):Connect(callback)
		table.insert(connections, connection)
	end
	if jump ~= nil then
		table.insert(connections, player:GetAttributeChangedSignal(jump):Connect(callback))
	end
	if cover ~= nil then
		table.insert(connections, player:GetAttributeChangedSignal(cover):Connect(callback))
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
-- State: EdgeSlot alone owns the active controller per player and attribute.
-- Attribute notifications may be deferred past several replacements. Release the
-- previous panel synchronously and let only the current controller clear its name.
type Owner = { current: Panel?, name: string? }
local players = setmetatable({} :: { [Player]: { [string]: Owner } }, { __mode = "k" })

local function ownerFor(player: Player, attribute: string): Owner
	local owners = players[player]
	if owners == nil then
		owners = {}
		players[player] = owners
	end
	local owner = owners[attribute]
	if owner == nil then
		owner = { current = nil, name = nil }
		owners[attribute] = owner
	end
	return owner
end

function EdgeSlot.panel(player: any, attribute: string, spec: string?, name: string, apply: (boolean) -> ()): Panel
	local owner = ownerFor(player, attribute)
	local panel = {} :: Panel
	local isOpen = false
	local function set(open: boolean)
		if open ~= isOpen then
			isOpen = open
			apply(open)
		end
	end
	function panel.open()
		local prior = owner.current
		local previousName = player:GetAttribute(attribute)
		owner.current = panel
		owner.name = name
		if prior ~= nil and prior ~= panel then
			prior.close()
		end
		if owner.current == panel then
			set(true)
		end
		if owner.current == panel and player:GetAttribute(attribute) ~= name then
			player:SetAttribute(attribute, name)
		elseif owner.current == nil and player:GetAttribute(attribute) == previousName then
			player:SetAttribute(attribute, nil)
		end
	end
	function panel.close()
		if owner.current == panel then
			owner.current = nil
			owner.name = nil
			set(false)
			if owner.current == nil and player:GetAttribute(attribute) == name then
				player:SetAttribute(attribute, nil)
			end
		else
			set(false)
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
			if player:GetAttribute(attribute) == name then
				if owner.name ~= name then
					panel.open()
				end
			elseif owner.current == panel then
				panel.close()
			end
		end),
	}
	local shownBy = if spec ~= nil then EdgeSlot.presence(spec)[name] else nil
	if shownBy ~= nil then
		local connection = player:GetAttributeChangedSignal(shownBy):Connect(function()
			if not EdgeSlot.present(player:GetAttribute(shownBy)) then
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

-- The lowest a disc's bottom may stand on a screen screenH tall at scale s, px from the screen's top: ScreenMargin over
-- its bottom and, on a touch screen (`jumpTop` given), ScreenMargin over the jump button's top.
local function floorOf(screenH: number, s: number, p: Spacing, jumpTop: number?): number
	local floor = screenH - p.ScreenMargin * s
	if jumpTop ~= nil then
		floor = math.min(floor, jumpTop - p.ScreenMargin * s)
	end
	return floor
end

-- The rows one column holds on a screen screenH tall at scale s with `gap` (px at ReferenceHeight) between discs:
-- those whose disc stays ScreenMargin inside the screen's top and its floor (ScreenMargin over the bottom, or on touch
-- over the jump button's top `jumpTop`), at least one.
function EdgeSlot.rows(screenH: number, s: number, p: Spacing, gap: number, jumpTop: number?): number
	local size, pitch = p.ButtonSize * s, (p.ButtonSize + gap) * s
	local room = floorOf(screenH, s, p, jumpTop) - p.ScreenMargin * s
	return math.max(1, math.floor((room - size) / pitch) + 1)
end

-- The gap between `n` present discs on a screen screenH tall at scale s (px at ReferenceHeight): ButtonGap when they
-- fit one column at it, else RowGap where it keeps TargetSpacing device px at s (ButtonGap where it doesn't).
function EdgeSlot.gap(n: number, screenH: number, s: number, p: Spacing, jumpTop: number?): number
	if EdgeSlot.rows(screenH, s, p, p.ButtonGap, jumpTop) >= n then
		return p.ButtonGap
	end
	return if p.RowGap * s >= p.TargetSpacing then p.RowGap else p.ButtonGap
end

-- The grid `n` present discs stand in on a screen screenH tall at scale s (on touch, over `jumpTop`): the gap between
-- them (px at ReferenceHeight), the rows a column holds and the columns.
export type Grid = { gap: number, rows: number, columns: number }
function EdgeSlot.grid(n: number, screenH: number, s: number, p: Spacing, jumpTop: number?): Grid
	local gap = EdgeSlot.gap(n, screenH, s, p, jumpTop)
	local rows = EdgeSlot.rows(screenH, s, p, gap, jumpTop)
	return { gap = gap, rows = rows, columns = math.max(1, math.ceil(n / rows)) }
end

-- Roblox's touch jump button where none is measured: its small-screen place (the PlayerModule's TouchJump) on a
-- screen w x h px, from Kit.Player's SprintJumpSize, SprintJumpRight and SprintJumpBottom (read by name): its left
-- and top, px from the screen's top left, and its size.
export type JumpRule = { SprintJumpSize: number, SprintJumpRight: number, SprintJumpBottom: number }
export type Jump = { x: number, y: number, size: number }
function EdgeSlot.jumpRule(w: number, h: number, rule: JumpRule): Jump
	local size = rule.SprintJumpSize
	return { x = w - rule.SprintJumpRight - size, y = h - rule.SprintJumpBottom - size, size = size }
end

function EdgeSlot.margin(inset: number, margin: number): number
	return math.max(inset, margin)
end

-- The edge column's right edge in from its GUI's right edge at scale s, px: EdgeSlot.margin of the device's safe inset
-- on the right (`safeRight`, px; nil where the GUI has none, as on a desktop) and ScreenMargin, less that inset, which
-- the GUI already keeps
local function edgeIn(s: number, p: Spacing, safeRight: number?): number
	local right = if safeRight ~= nil then safeRight else 0
	return EdgeSlot.margin(right, p.ScreenMargin * s) - right
end

-- Where disc `name` stands on a screen screenH tall (the ScreenGui's height, under the topbar's inset) at the HUD
-- scale s, among the discs present by `shown` (EdgeSlot.shown), with `p` Kit.Display's ScreenMargin, ButtonSize,
-- ButtonGap, RowGap and TargetSpacing (read by name): see Slot. On a touch screen `jumpTop` is the touch jump button's
-- top, px from the screen's top (its measured box, or EdgeSlot.jumpRule's), and nil off touch. `safeRight` is the
-- device's safe inset at the GUI's right (HudViewport.safeRight), nil for none. nil when `name` isn't in `order`. The
-- screen's width doesn't enter: the columns grow inward from the right edge.
function EdgeSlot.place(
	order: string,
	name: string,
	shown: { [string]: boolean },
	screenH: number,
	s: number,
	p: Spacing,
	jumpTop: number?,
	safeRight: number?
): Slot?
	local i, n = EdgeSlot.index(order, name, shown)
	if i == nil then
		return nil
	end
	local grid = EdgeSlot.grid(n, screenH, s, p, jumpTop)
	local rows = grid.rows
	local column, along = (i - 1) // rows + 1, (i - 1) % rows + 1
	local held = math.min(rows, n - (column - 1) * rows) -- the discs in this column
	-- odd columns run upward, even ones downward from their top row
	local row = if column % 2 == 1 then along else held + 1 - along
	local size, pitch = p.ButtonSize * s, (p.ButtonSize + grid.gap) * s
	-- the edge column's middle, risen from the screen's: on touch, lifted just enough that its lowest disc clears the
	-- floor (centred where it already does)
	local middle = 0
	if jumpTop ~= nil then
		local edgeHeld = math.min(rows, n)
		local bottom = screenH / 2 + (size + (edgeHeld - 1) * pitch) / 2 -- the centred edge column's lowest edge
		middle = math.max(0, bottom - floorOf(screenH, s, p, jumpTop))
	end
	return {
		inset = edgeIn(s, p, safeRight) + (column - 1) * pitch,
		rise = middle + (row - (held + 1) / 2) * pitch,
		size = size,
		column = column,
		row = row,
	}
end

-- UDim offsets are integers. Match a native right-anchored disc's offsets
-- before translating a slot to another origin or through a parent UIScale.
-- The hit centre is in safe GUI pixels and may fall between two pixels.
function EdgeSlot.hit(slot: Slot, w: number, h: number): (number, number, number)
	local size = math.floor(slot.size)
	local rise = math.modf(slot.rise)
	return w - math.floor(slot.inset) - size / 2, h / 2 - rise, size
end

-- A scaled GUI still spans the same physical width and height. Put the centre
-- there as a fraction, so there is no second truncation in reference units.
function EdgeSlot.relative(slot: Slot, w: number, h: number): (number, number)
	local x, y = EdgeSlot.hit(slot, w, h)
	return x / math.max(1, w), y / math.max(1, h)
end

-- Centre the opening panel on the outer limits of the visible discs.
-- A partial second column cannot bias the result towards its populated rows.
export type Span = { y: number, h: number }
function EdgeSlot.midpoint(spans: { Span }): number?
	local top, bottom = math.huge, -math.huge
	for _, span in spans do
		if span.h > 0 then
			top = math.min(top, span.y)
			bottom = math.max(bottom, span.y + span.h)
		end
	end
	return if top < bottom then (top + bottom) / 2 else nil
end

function EdgeSlot.extent(
	n: number,
	screenH: number,
	s: number,
	p: Spacing,
	jumpTop: number?,
	safeRight: number?
): number
	local grid = EdgeSlot.grid(n, screenH, s, p, jumpTop)
	return edgeIn(s, p, safeRight) + (grid.columns - 1) * (p.ButtonSize + grid.gap) * s + p.ButtonSize * s
end

function EdgeSlot.top(
	order: string,
	shown: { [string]: boolean },
	screenH: number,
	s: number,
	p: Spacing,
	jumpTop: number?,
	safeRight: number?
): number
	local top = math.huge
	for _, disc in string.split(order, ",") do
		if shown[disc] ~= false then
			local slot = EdgeSlot.place(order, disc, shown, screenH, s, p, jumpTop, safeRight)
			if slot ~= nil then
				top = math.min(top, screenH / 2 - slot.rise - slot.size / 2)
			end
		end
	end
	return top
end

function EdgeSlot.shows(name: string, keep: unknown): boolean
	return type(keep) ~= "string" or name == keep
end

function EdgeSlot.phone(w: number, h: number, shortSide: number): boolean
	return math.min(w, h) <= shortSide
end

function EdgeSlot.kept(phone: boolean, open: unknown): string?
	return if phone and type(open) == "string" then open else nil
end

function EdgeSlot.alone(order: string, keep: string): { [string]: boolean }
	local shown = {}
	for _, disc in string.split(order, ",") do
		shown[disc] = disc == keep
	end
	return shown
end

function EdgeSlot.standing(
	order: string,
	name: string,
	shown: { [string]: boolean },
	keep: unknown
): { [string]: boolean }
	return if keep == name then EdgeSlot.alone(order, name) else shown
end

function EdgeSlot.cover(player: any, attribute: string, name: string, on: boolean)
	local current = player:GetAttribute(attribute)
	if on and current ~= name then
		player:SetAttribute(attribute, name)
	elseif not on and current == name then
		player:SetAttribute(attribute, nil)
	end
end

function EdgeSlot.coverOpen(player: any, open: string, attribute: string, name: string, phone: boolean)
	EdgeSlot.cover(player, attribute, name, phone and player:GetAttribute(open) == name)
end

function EdgeSlot.clear(name: string, keep: unknown, open: unknown, panel: string): boolean
	return EdgeSlot.shows(name, keep) and open ~= panel
end

-- `slot` (screen px at the HUD scale s, as EdgeSlot.place gives) in the units of a GUI drawn under a UIScale of s: its
-- inset, rise and size over s, its cell the same (the dance disc's and the STAFF disc's)
function EdgeSlot.inUnits(slot: Slot, s: number): Slot
	return { inset = slot.inset / s, rise = slot.rise / s, size = slot.size / s, column = slot.column, row = slot.row }
end

return EdgeSlot
