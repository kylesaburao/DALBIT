-- Offline tests for the right-edge discs' places and presence (studio/player/client/EdgeSlot.luau) and their outer
-- size (the ring inside it, HudLayout.discFace), on Kit's own
-- values: Kit.Display.EdgeButtons and EdgePresence, Kit.Display's spacing (TargetSpacing among it) and scale clamp,
-- Kit.Player's touch jump button rule (the rail over the jump button on a touch phone),
-- Kit.Atmosphere.Panel.EdgeName (the STAFF disc, only staff have it), Kit.ClubLife.Client.EdgeName (the DANCE
-- disc, always present), Kit.Display.EdgeDecks (the hall DJ panel's DECKS disc, while the player owns a deck) and
-- Kit.DjLine.EdgeName (the DJ LINE disc, while in a music area off the decks); a stand-in Player for the presence helpers
-- and the edge panels (EdgeSlot.panel, and the DJ panel's MixPanelEdge); and that every Settings Configuration attribute
-- the gear's panel reads by name (studio/player/client/SettingsNames.luau's Attr) is a Kit.Settings.Client key.
-- Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as studio/lifts/tests/hud.luau's).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/edge.luau studio/build/Plan.luau kit
-- It prints one line per test (and, under the screen-size matrix test, one line per screen: its scale, columns, rows
-- and gap) and ends with the totals; it exits with an error when a test fails.
local EdgeSlot = require("../client/EdgeSlot")
local MixPanelEdge = require("../client/MixPanelEdge")
local HudLayout = require("../client/HudLayout")
local SettingsNames = require("../client/SettingsNames")
local SprintNames = require("../client/SprintNames")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local P = Kit.Display
local LISTED: string = Kit.Display.EdgeButtons
local AWAY: string = Kit.Food.Place.EdgeName
local DECKS: string = Kit.Display.EdgeDecks
local DJLINE: string = Kit.DjLine.EdgeName
-- the list less one disc
local function without(list: string, name: string): string
	local kept = {}
	for _, disc in string.split(list, ",") do
		if disc ~= name then
			table.insert(kept, disc)
		end
	end
	return table.concat(kept, ",")
end
-- the list less the DJ LINE disc (over STAFF, only while in a music area off the decks)
local HOUSE: string = without(LISTED, DJLINE)
-- the six discs always on offer: that list less the DECKS disc (only while the player owns a hall deck) and the away copy
-- (only while a player is away), each with its own test below
local EDGE: string = string.sub(HOUSE, 1, #HOUSE - #DECKS - #AWAY - 2)
local PRESENCE: string = Kit.Display.EdgePresence
local STAFF: string = Kit.Atmosphere.Panel.EdgeName
local DANCE: string = Kit.ClubLife.Client.EdgeName
-- A longer list than the house's (its own and five more), so the overflow is proven past a second column.
local LONG = EDGE .. ",Seventh,Eighth,Ninth,Tenth,Eleventh"
-- The screens: width and height (the viewport, which sets the HUD scale), and the topbar's inset over them (Roblox's,
-- not a Kit value): desktops, a tablet, landscape phones and a portrait phone.
local TOPBAR = 58
local SCREENS = {
	{ 1920, 1080 },
	{ 1366, 768 },
	{ 1024, 768 },
	{ 844, 390 },
	{ 667, 375 },
	{ 640, 360 },
	{ 390, 844 },
}

local function scale(viewH: number): number
	return math.clamp(viewH / P.ReferenceHeight, P.MinScale, P.MaxScale)
end

local function pitchAt(s: number): number
	return (P.ButtonSize + P.ButtonGap) * s
end

-- The safe insets the edge GUIs keep to (their ScreenGuis keep CoreUISafeInsets under the topbar), px: each side and
-- the bottom; none on a desktop.
type Insets = { side: number, bottom: number }
local NO_INSETS: Insets = { side = 0, bottom = 0 }

-- every disc of `order` present (STAFF for staff; every other disc that comes and goes counts), in order, placed on a
-- screen w x viewH at the HUD scale (or `s` when given), in the edge GUIs' box: under the topbar, inside `insets`
-- (none when not given), on a touch screen when `jumpTop` (the jump button's top, px from the GUI's top) is given.
-- Returns the discs, the GUI's height and the scale.
local function placeAll(
	order: string,
	staff: boolean,
	w: number,
	viewH: number,
	s: number?,
	insets: Insets?,
	jumpTop: number?
)
	local inset = insets or NO_INSETS
	local h, k = viewH - TOPBAR - inset.bottom, s or scale(viewH)
	local shown = { [STAFF] = staff }
	local discs = {}
	for _, name in string.split(order, ",") do
		if shown[name] ~= false then
			local slot = EdgeSlot.place(order, name, shown, h, k, P, jumpTop, inset.side)
			truthy(slot ~= nil, name .. " placed")
			-- its box on the screen, px from the screen's top left
			local right, centre = w - inset.side - slot.inset, TOPBAR + h / 2 - slot.rise
			table.insert(discs, {
				name = name,
				slot = slot,
				right = right,
				left = right - slot.size,
				top = centre - slot.size / 2,
				bottom = centre + slot.size / 2,
			})
		end
	end
	return discs, h, k
end

-- the disc named `name` among `discs`
local function find(discs, name: string)
	for _, d in discs do
		if d.name == name then
			return d
		end
	end
	return nil
end

-- every combination of the discs that come and go: staff or not
local CASES = { true, false }

-- on screen inside ScreenMargin (clear of the topbar; across, inside the safe insets and ScreenMargin from the screen's
-- edges, EdgeSlot.margin; on touch, `jumpTop` given, ScreenMargin
-- over the jump button's top), apart from each other, each column centred on the middle (on touch, on the edge
-- column's middle), and in order as one path
local function check(
	order: string,
	staff: boolean,
	w: number,
	viewH: number,
	s: number?,
	insets: Insets?,
	jumpTop: number?
)
	local inset = insets or NO_INSETS
	local discs, h, k = placeAll(order, staff, w, viewH, s, inset, jumpTop)
	local where = w .. "x" .. viewH .. (if staff then " staff" else "")
	local margin, size = P.ScreenMargin * k, P.ButtonSize * k
	local columns = {}
	for i, d in discs do
		truthy(d.top >= TOPBAR + margin - 1e-9, d.name .. " ScreenMargin clear of the topbar at " .. where)
		truthy(d.bottom <= TOPBAR + h - margin + 1e-9, d.name .. " ScreenMargin over the bottom at " .. where)
		if jumpTop ~= nil then
			truthy(d.bottom <= TOPBAR + jumpTop - margin + 1e-9, d.name .. " ScreenMargin over the jump at " .. where)
		end
		local across = EdgeSlot.margin(inset.side, margin)
		truthy(d.left >= across - 1e-9 and d.right <= w - across + 1e-9, d.name .. " inside the width at " .. where)
		near(d.slot.size, size, d.name .. "'s size at " .. where)
		local c = d.slot.column
		columns[c] = columns[c] or {}
		table.insert(columns[c], d.slot.rise)
		for j = i + 1, #discs do
			local o = discs[j]
			local apart = d.right <= o.left + 1e-9
				or o.right <= d.left + 1e-9
				or d.bottom <= o.top + 1e-9
				or o.bottom <= d.top + 1e-9
			truthy(apart, d.name .. " clear of " .. o.name .. " at " .. where)
		end
		-- the order: the next disc further up the edge column (or an even column's next down), or one column in
		local n = discs[i + 1]
		if n then
			local a, b = d.slot, n.slot
			local up = a.column % 2 == 1
			local next = if b.column == a.column
				then (if up then b.rise > a.rise else b.rise < a.rise)
				else b.column == a.column + 1 and b.inset > a.inset
			truthy(next, n.name .. " follows " .. d.name .. " at " .. where)
		end
	end
	-- each column centred on the middle (on touch, on the edge column's middle): its rises average to it
	local function middle(rises: { number }): number
		local sum = 0
		for _, r in rises do
			sum += r
		end
		return sum / #rises
	end
	local centre = if jumpTop ~= nil then middle(columns[1]) else 0
	for c, rises in columns do
		near(middle(rises), centre, "column " .. c .. " centred at " .. where)
	end
	return discs, h, k
end

test(
	"the list: SETTINGS, STAFF, DJ LINE, DANCE, EMOTE, MOON, PHOTO, DECKS, the away copy, each named by its Kit block",
	function()
		truthy(EDGE == "Settings,Staff,Dance,Emote,Moon,Photo", "EdgeButtons is " .. LISTED)
		truthy(HOUSE == EDGE .. "," .. DECKS .. "," .. AWAY, "DECKS over PHOTO, the away copy last: " .. LISTED)
		truthy(string.split(LISTED, ",")[3] == DJLINE, "DJ LINE just above the gear and STAFF: " .. LISTED)
		local order = string.split(EDGE, ",")
		truthy(order[1] == Kit.Settings.Client.EdgeSelf, "the gear first")
		truthy(order[2] == STAFF, "STAFF right on top of the gear")
		truthy(order[3] == DANCE, "DANCE third")
		truthy(order[4] == Kit.Emotes.EdgeSelf, "the emote wheel fourth")
		truthy(order[5] == Kit.MoonPanel.EdgeSelf, "MOON fifth")
		truthy(order[5] == Kit.Profile.Client.EdgeName, "MOON named by the profile's contract")
		truthy(order[6] == Kit.PhotoMode.EdgeSelf, "PHOTO at the top")
		local discs = placeAll(EDGE, true, 1920, 1080)
		for i = 2, #discs do
			truthy(discs[i].slot.rise > discs[i - 1].slot.rise, discs[i].name .. " over " .. discs[i - 1].name)
		end
	end
)

test("presence: STAFF, DECKS, the away copy and DJ LINE come and go by their attributes, the rest stay", function()
	local map = EdgeSlot.presence(PRESENCE)
	truthy(map[STAFF] == Kit.Atmosphere.Staff.attribute, "STAFF by the staff attribute")
	truthy(map[DANCE] == nil, "DANCE always present")
	local count = 0
	for _ in map do
		count += 1
	end
	truthy(count == 4, "only STAFF, DECKS, the away copy and DJ LINE come and go")
	truthy(map[DJLINE] == Kit.DjLine.MusicAreaAttribute, "DJ LINE by the music-area attribute")
	truthy(map[AWAY] == Kit.Food.Place.EdgeShownAttribute, "the away copy by its attribute")
	truthy(map[DECKS] == Kit.Display.EdgeDecksAttribute, "DECKS by its attribute")
	-- a stand-in Player: its attributes, and a change signal per attribute that records its connections
	local attributes, signals = {}, {}
	local player = {
		GetAttribute = function(_, name)
			return attributes[name]
		end,
		GetAttributeChangedSignal = function(_, name)
			signals[name] = signals[name] or { callbacks = {} }
			local signal = signals[name]
			return {
				Connect = function(_, fn)
					table.insert(signal.callbacks, fn)
					return { Disconnect = function() end }
				end,
			}
		end,
	}
	local shown = EdgeSlot.shown(player, PRESENCE)
	truthy(
		shown[STAFF] == false and shown[AWAY] == false and shown[DECKS] == false and shown[DANCE] == nil,
		"unset attribute: STAFF, DECKS and the away copy not shown, DANCE not in the map"
	)
	attributes[map[STAFF]] = true
	shown = EdgeSlot.shown(player, PRESENCE)
	truthy(shown[STAFF] == true, "staff: STAFF shown")
	attributes[map[DJLINE]] = "Hall"
	shown = EdgeSlot.shown(player, PRESENCE)
	truthy(shown[DJLINE] == true, "in a venue: DJ LINE shown by the venue's id")
	attributes[map[DJLINE]] = nil
	truthy(EdgeSlot.present(false) == false and EdgeSlot.present(nil) == false, "false and nil show nothing")
	truthy(shown[Kit.Emotes.EdgeSelf] == nil, "an always-present disc isn't in the map")
	local calls = 0
	local connections = EdgeSlot.watch(player, PRESENCE, function()
		calls += 1
	end)
	truthy(#connections == count, "one connection per presence attribute")
	for attribute in signals do
		for _, fn in signals[attribute].callbacks do
			fn()
		end
	end
	truthy(calls == count, "the callback on each attribute's change")
	truthy(signals[map[STAFF]] ~= nil, "the attribute watched")
end)

-- A stand-in Player whose attribute changes reach their handlers when flush() runs, as Roblox's deferred signals do
local function fakePlayer()
	local attributes, handlers, queue = {}, {}, {}
	local player = {}
	function player.GetAttribute(_, name)
		return attributes[name]
	end
	function player.SetAttribute(_, name, value)
		if attributes[name] ~= value then
			attributes[name] = value
			table.insert(queue, name)
		end
	end
	function player.GetAttributeChangedSignal(_, name)
		return {
			Connect = function(_, fn)
				handlers[name] = handlers[name] or {}
				table.insert(handlers[name], fn)
				return { Disconnect = function() end }
			end,
		}
	end
	local function flush()
		while #queue > 0 do
			local name = table.remove(queue, 1)
			for _, fn in handlers[name] or {} do
				fn()
			end
		end
	end
	return player, flush
end

-- a panel on the stand-in that records its state as apply() sets it, and how often apply() ran
local function panelOn(player, name: string)
	local state = { open = false, calls = 0 }
	state.panel = EdgeSlot.panel(player, Kit.Display.EdgeOpenAttribute, PRESENCE, name, function(open: boolean)
		state.open = open
		state.calls += 1
	end)
	return state
end

test(
	"one panel open at a time: opening B closes A, a disc toggles its own, the attribute names the open one",
	function()
		local OPEN = Kit.Display.EdgeOpenAttribute
		local player, flush = fakePlayer()
		local a, b = panelOn(player, Kit.Settings.Client.EdgeSelf), panelOn(player, Kit.Emotes.EdgeSelf)
		a.panel.toggle()
		flush()
		truthy(a.open and a.panel.isOpen() and not b.open, "A opens")
		truthy(player:GetAttribute(OPEN) == Kit.Settings.Client.EdgeSelf, "the attribute names A")
		b.panel.toggle()
		flush()
		truthy(b.open and not a.open and not a.panel.isOpen(), "B opens and A closes")
		truthy(player:GetAttribute(OPEN) == Kit.Emotes.EdgeSelf, "the attribute names B")
		b.panel.toggle()
		flush()
		truthy(not b.open and not a.open and player:GetAttribute(OPEN) == nil, "B toggled shut: none open")
		-- toggling A twice: open, then shut
		local before = a.calls
		a.panel.toggle()
		flush()
		truthy(a.open, "A open again")
		a.panel.toggle()
		flush()
		truthy(not a.open and player:GetAttribute(OPEN) == nil, "A toggled twice: shut, the attribute clear")
		truthy(a.calls == before + 2, "apply ran once per change")
		-- B opened before A's opening has reached the handlers: the latest wins
		a.panel.open()
		b.panel.open()
		flush()
		truthy(b.open and not a.open, "the latest opening wins")
		-- closing a panel that isn't open leaves the other's name alone
		a.panel.close()
		flush()
		truthy(b.open and player:GetAttribute(OPEN) == Kit.Emotes.EdgeSelf, "B stays open")
	end
)

test("replacement releases before entry, even with deferred attributes and reentrant close", function()
	local player, flush = fakePlayer()
	local key = Kit.Display.EdgeOpenAttribute
	local a = panelOn(player, Kit.Settings.Client.EdgeSelf)
	local b = EdgeSlot.panel(player, key, PRESENCE, Kit.Emotes.EdgeSelf, function(open)
		if open then
			truthy(not a.open, "released the previous hold before opening")
			truthy(player:GetAttribute(key) ~= Kit.Emotes.EdgeSelf, "can publish the box before signalling")
		end
	end)
	a.panel.open()
	b.open()
	a.panel.close()
	flush()
	truthy(a.calls == 2 and b.isOpen(), "no duplicate release or stale close")
	local cancel
	cancel = EdgeSlot.panel(player, key, PRESENCE, STAFF, function(open)
		if open then
			cancel.close()
		end
	end)
	cancel.open()
	flush()
	truthy(not cancel.isOpen() and player:GetAttribute(key) == nil and not b.isOpen(), "cancelled entry stays closed")
end)

test("external replacement is independent of listener order", function()
	local player, flush = fakePlayer()
	local key = Kit.Display.EdgeOpenAttribute
	local b = panelOn(player, Kit.Emotes.EdgeSelf)
	local a = panelOn(player, Kit.Settings.Client.EdgeSelf)
	a.panel.open()
	flush()
	player:SetAttribute(key, Kit.Emotes.EdgeSelf)
	flush()
	truthy(b.open and not a.open and a.calls == 2 and b.calls == 1, "first listener takes ownership")
	player:SetAttribute(key, Kit.Settings.Client.EdgeSelf)
	flush()
	truthy(a.open and not b.open and a.calls == 3 and b.calls == 2, "last listener takes ownership")
end)

test("a late close cannot take a newly mounted panel with the same name", function()
	local player, flush = fakePlayer()
	local name = Kit.Settings.Client.EdgeSelf
	local prior = panelOn(player, name)
	prior.panel.open()
	local current = panelOn(player, name)
	current.panel.open()
	prior.panel.close()
	flush()
	truthy(
		current.open and not prior.open and player:GetAttribute(Kit.Display.EdgeOpenAttribute) == name,
		"new mount keeps its panel"
	)
end)

test("visible rail midpoint uses its full span, including uneven columns", function()
	truthy(EdgeSlot.midpoint({}) == nil, "empty rail")
	local size = Kit.Display.ScreenDisc
	local gap = Kit.Display.ScreenGap
	local top = gap
	local bottom = top + 3 * size + 2 * gap
	local spans =
		{ { y = bottom - size, h = size }, { y = top, h = size }, { y = top + gap, h = size }, { y = 0, h = 0 } }
	truthy(EdgeSlot.midpoint(spans) == (top + bottom) / 2, "use visible extremes, not mean of centres")
	truthy(EdgeSlot.midpoint({ spans[1] }) == bottom - size / 2, "one kept disc")
end)

test("growing and shrinking panels keep their opening top and cap before jump", function()
	local gap = Kit.Display.ScreenGap
	local screen = { w = 844, h = 390, safe = { top = 44, bottom = 21, left = 47, right = 47 }, movement = {} }
	local jump = EdgeSlot.jumpRule(screen.w, screen.h, Kit.Player)
	screen.movement.Jump = { x = jump.x, y = jump.y, w = jump.size, h = jump.size }
	local size = Kit.Display.ScreenCompactDisc
	local top = screen.safe.top + gap + size
	local anchor = HudLayout.anchor()
	local middle = EdgeSlot.midpoint({ { y = top, h = size } })
	for _, height in { size, screen.h, gap } do
		local box = HudLayout.panel(screen, screen.w, screen.w, height, gap, anchor, middle)
		truthy(box.y == top and box.h == math.min(height, jump.y - gap - top), "content height " .. height)
		middle = screen.h / 2
	end
	screen.h += size
	local resized = HudLayout.panel(screen, screen.w, screen.w, size, gap, anchor, top + size)
	truthy(resized.y == top + size / 2, "a resize remeasures the visible rail")
end)

test("a disc that stops being present closes its panel and clears the attribute", function()
	local OPEN = Kit.Display.EdgeOpenAttribute
	local map = EdgeSlot.presence(PRESENCE)
	for disc in map do
		local player, flush = fakePlayer()
		player:SetAttribute(map[disc], true)
		local p, other = panelOn(player, disc), panelOn(player, Kit.Settings.Client.EdgeSelf)
		flush()
		p.panel.toggle()
		flush()
		truthy(p.open and player:GetAttribute(OPEN) == disc, disc .. " open")
		player:SetAttribute(map[disc], false)
		flush()
		truthy(not p.open and player:GetAttribute(OPEN) == nil, disc .. " closed and the attribute clear once gone")
		-- gone while another panel is open: the other stays
		player:SetAttribute(map[disc], true)
		other.panel.open()
		flush()
		player:SetAttribute(map[disc], nil)
		flush()
		truthy(other.open and player:GetAttribute(OPEN) == Kit.Settings.Client.EdgeSelf, "the other stays open")
	end
	-- a panel starts closed, clearing its own name left over
	local player, flush = fakePlayer()
	player:SetAttribute(OPEN, STAFF)
	local p = panelOn(player, STAFF)
	flush()
	truthy(not p.open and player:GetAttribute(OPEN) == nil, "starts closed")
end)

-- the hall DJ panel's edge state (MixPanelEdge) on the stand-in, recording how often its changed() ran
local function decksOn(player)
	local state = { calls = 0 }
	state.edge = MixPanelEdge.new(player, Kit.Display.EdgeOpenAttribute, Kit.Display.EdgeDecks, function()
		state.calls += 1
	end)
	return state
end

test("the DECKS panel is one of the edge panels: it and MOON close each other, both ways", function()
	local OPEN, MOON = Kit.Display.EdgeOpenAttribute, Kit.MoonPanel.EdgeSelf
	local player, flush = fakePlayer()
	player:SetAttribute(Kit.Display.EdgeDecksAttribute, true)
	local decks, moon = decksOn(player), panelOn(player, MOON)
	flush()
	decks.edge.owned(true)
	flush()
	truthy(decks.edge.isOpen() and player:GetAttribute(OPEN) == DECKS, "taking a deck opens DECKS and names it")
	moon.panel.toggle()
	flush()
	truthy(moon.open and not decks.edge.isOpen(), "with DECKS open, opening MOON closes DECKS")
	truthy(player:GetAttribute(OPEN) == MOON, "the attribute names MOON")
	decks.edge.toggle()
	flush()
	truthy(decks.edge.isOpen() and not moon.open, "with MOON open, opening DECKS closes MOON")
	truthy(player:GetAttribute(OPEN) == DECKS, "the attribute names DECKS")
	decks.edge.close()
	flush()
	truthy(not decks.edge.isOpen() and player:GetAttribute(OPEN) == nil, "the panel's own close clears the attribute")
end)

test("the DECKS panel: open while its disc's presence goes, shut by losing the deck, toggles only with one", function()
	local OPEN, MOON = Kit.Display.EdgeOpenAttribute, Kit.MoonPanel.EdgeSelf
	local player, flush = fakePlayer()
	player:SetAttribute(Kit.Display.EdgeDecksAttribute, true)
	local decks, moon = decksOn(player), panelOn(player, MOON)
	flush()
	decks.edge.toggle()
	flush()
	truthy(not decks.edge.isOpen() and player:GetAttribute(OPEN) == nil, "no deck: the disc's press opens nothing")
	decks.edge.owned(true)
	flush()
	local calls = decks.calls
	-- the tabs layout draws its own DECKS button, so the edge disc's presence goes while the panel stays open
	player:SetAttribute(Kit.Display.EdgeDecksAttribute, nil)
	flush()
	truthy(decks.edge.isOpen() and player:GetAttribute(OPEN) == DECKS, "the disc's presence going leaves it open")
	decks.edge.owned(true)
	flush()
	truthy(decks.calls == calls, "owning still changes nothing")
	decks.edge.owned(false)
	flush()
	truthy(not decks.edge.isOpen() and player:GetAttribute(OPEN) == nil, "losing the deck closes it and clears DECKS")
	-- losing the deck while another panel is open leaves that one named
	decks.edge.owned(true)
	moon.panel.open()
	flush()
	decks.edge.owned(false)
	flush()
	truthy(moon.open and player:GetAttribute(OPEN) == MOON, "MOON stays open and named")
	-- taking a deck again reopens it, closing MOON
	decks.edge.owned(true)
	flush()
	truthy(decks.edge.isOpen() and not moon.open and player:GetAttribute(OPEN) == DECKS, "a deck taken reopens it")
end)

test("index: a disc's place among the discs present, the asking disc always among them", function()
	local order = "A,B,C,D" -- the tests' own list
	local i, n = EdgeSlot.index(order, "C", { A = true })
	truthy(i == 3 and n == 4, "every disc present: third of four")
	i, n = EdgeSlot.index(order, "C", { A = false })
	truthy(i == 2 and n == 3, "one absent: second of three")
	i, n = EdgeSlot.index(order, "A", { A = false })
	truthy(i == 1 and n == 4, "the asking disc counts itself, shown or not")
	truthy(EdgeSlot.index(order, "E", {}) == nil, "a name not in the list")
	truthy(EdgeSlot.place(order, "E", {}, 1000, 1, P) == nil, "no place for a name not in the list")
end)

test("centred on the middle for 1 to 6 present: rise (k - (n + 1) / 2) pitches, on the edge", function()
	local all = string.split(EDGE, ",")
	for n = 1, #all do
		local order = table.concat(all, ",", 1, n)
		for _, screen in { { 1920, 1080 }, { 1366, 768 }, { 1024, 768 } } do
			local discs, _, s = placeAll(order, true, screen[1], screen[2])
			truthy(#discs == n, n .. " discs at " .. screen[1])
			for k, d in discs do
				near(d.slot.inset, P.ScreenMargin * s, d.name .. " on the edge at " .. screen[1])
				near(
					d.slot.rise,
					(k - (n + 1) / 2) * pitchAt(s),
					d.name .. " " .. k .. " of " .. n .. " at " .. screen[1]
				)
				truthy(d.slot.column == 1, d.name .. " in the edge column at " .. screen[1])
			end
		end
	end
end)

test("a disc drawn to the spec's 64 px outer edge, its ring inside it (EdgeDisc's face, HudLayout.discFace)", function()
	local SPEC_DISC = 64 -- the spec's disc across, its ring included (calculations section 4)
	near(P.ButtonSize, SPEC_DISC, "ButtonSize")
	local face = HudLayout.discFace(P.ButtonSize, P.RingWidth)
	near(face + 2 * P.RingWidth, SPEC_DISC, "the face and the ring drawn outside it")
end)

test("every disc on screen, clear of the others, centred, in order: staff and not", function()
	for _, screen in SCREENS do
		for _, case in CASES do
			check(EDGE, case, screen[1], screen[2])
			check(EDGE, case, screen[1], screen[2], P.MinScale)
		end
	end
end)

test("the same past a second column: a longer list", function()
	for _, screen in SCREENS do
		for _, case in CASES do
			check(LONG, case, screen[1], screen[2])
		end
	end
	local discs = check(LONG, true, 667, 375)
	truthy(discs[#discs].slot.column >= 3, "667x375 needs a third column")
end)

test("the list's first disc is the lowest on every screen, staff and not, past any overflow", function()
	local gear = string.split(EDGE, ",")[1]
	for _, screen in SCREENS do
		for _, case in CASES do
			for _, order in { EDGE, LONG } do
				local discs = placeAll(order, case, screen[1], screen[2])
				local mine = find(discs, gear)
				truthy(mine == discs[1], "the gear placed first at " .. screen[1])
				for _, d in discs do
					truthy(
						d.bottom <= mine.bottom + 1e-9,
						d.name .. " not below the gear at " .. screen[1] .. "x" .. screen[2]
					)
				end
			end
		end
	end
end)

-- a disc that comes and goes leaves no gap: the rest close up in order and the column centres again
test("STAFF absent: the rest repack in order and recentre", function()
	for _, screen in { { 1920, 1080 }, { 1366, 768 }, { 1024, 768 } } do
		for _, gone in { STAFF } do
			local full, _, s = placeAll(EDGE, true, screen[1], screen[2])
			local less = placeAll(EDGE, false, screen[1], screen[2])
			truthy(#less == #full - 1 and find(less, gone) == nil, gone .. " left out at " .. screen[1])
			local k = 0
			for _, d in full do
				if d.name ~= gone then
					k += 1
					truthy(less[k].name == d.name, d.name .. " keeps its order without " .. gone)
				end
			end
			for i, d in less do
				near(d.slot.rise, (i - (#less + 1) / 2) * pitchAt(s), d.name .. " recentred without " .. gone)
			end
		end
	end
end)

test("not staff: the gear, DANCE, EMOTE, MOON and PHOTO centred, in the club or not", function()
	local discs, _, s = placeAll(EDGE, false, 1920, 1080)
	local names = {}
	for _, d in discs do
		table.insert(names, d.name)
	end
	truthy(table.concat(names, ",") == table.concat({
		Kit.Settings.Client.EdgeSelf,
		DANCE,
		Kit.Emotes.EdgeSelf,
		Kit.MoonPanel.EdgeSelf,
		Kit.PhotoMode.EdgeSelf,
	}, ","), "the five everyone has: " .. table.concat(names, ","))
	near(discs[1].slot.rise, -2 * pitchAt(s), "the gear two pitches under the middle")
	near(discs[3].slot.rise, 0, "EMOTE on the middle")
	near(discs[5].slot.rise, 2 * pitchAt(s), "PHOTO two pitches over it")
end)

-- The gap a column tightens to at scale s past ButtonGap: RowGap where it keeps TargetSpacing device px, else ButtonGap
local function tightGap(s: number): number
	return if P.RowGap * s >= P.TargetSpacing then P.RowGap else P.ButtonGap
end

-- The smallest supported screen: a landscape phone at 844x390 (the lift HUD's phone, studio/lifts/tests/hud.luau),
-- at the smallest HUD scale, where RowGap falls under TargetSpacing: the gap stays ButtonGap, and six discs take a
-- second column.
local PHONE = { 844, 390 }

test(
	"the smallest supported screen (844x390, MinScale): six at ButtonGap in two columns, RowGap under TargetSpacing",
	function()
		truthy(scale(PHONE[2]) == P.MinScale, "844x390 is at the smallest scale")
		truthy(P.RowGap * P.MinScale < P.TargetSpacing, "RowGap under TargetSpacing at the smallest scale")
		local discs, h, s = placeAll(EDGE, true, PHONE[1], PHONE[2])
		truthy(#discs == #string.split(EDGE, ","), "every disc present")
		local rows = EdgeSlot.rows(h, s, P, P.ButtonGap)
		truthy(rows < #discs, "too short for six at ButtonGap")
		near(EdgeSlot.gap(#discs, h, s, P), P.ButtonGap, "the gap kept at ButtonGap")
		for i, d in discs do
			truthy(d.slot.column == (if i <= rows then 1 else 2), d.name .. " in its column")
		end
		check(EDGE, true, PHONE[1], PHONE[2])
		-- not staff: five discs fit at ButtonGap
		local few, _, k = placeAll(EDGE, false, PHONE[1], PHONE[2])
		near(EdgeSlot.gap(#few, h, k, P), P.ButtonGap, "five keep ButtonGap")
		for i, d in few do
			truthy(d.slot.column == 1, d.name .. " in the edge column when five show")
			near(d.slot.rise, (i - (#few + 1) / 2) * pitchAt(k), d.name .. " centred at the full pitch")
		end
	end
)

-- shorter than any supported screen, or a longer list: the edge column fills at the tightened gap (RowGap where it keeps
-- TargetSpacing, as at 1024x768), the rest one column in, each column centred
test("past one column (667x375, a longer list): the overflow in a second column, each centred", function()
	for _, case in { { EDGE, 667, 375 }, { LONG, PHONE[1], PHONE[2] }, { LONG, 1024, 768 } } do
		local order, w, viewH = case[1], case[2], case[3]
		local discs, h, s = placeAll(order, true, w, viewH)
		local where = w .. "x" .. viewH .. " " .. #discs .. " discs"
		local gap = tightGap(s)
		local rows = EdgeSlot.rows(h, s, P, gap)
		truthy(rows < #discs, "too short for one column at " .. where)
		near(EdgeSlot.gap(#discs, h, s, P), gap, "the gap tightened at " .. where)
		local pitch = (P.ButtonSize + gap) * s
		local second = math.min(rows, #discs - rows)
		for i, d in discs do
			if i <= rows then
				near(d.slot.inset, P.ScreenMargin * s, d.name .. " on the edge at " .. where)
				near(d.slot.rise, (i - (rows + 1) / 2) * pitch, d.name .. " centred in the edge column at " .. where)
			elseif i <= rows + second then
				local j = i - rows
				near(d.slot.inset, P.ScreenMargin * s + pitch, d.name .. " one column in at " .. where)
				-- the second column runs downward from its top, centred
				near(d.slot.rise, ((second + 1) / 2 - j) * pitch, d.name .. " in the second at " .. where)
			end
		end
		check(order, true, w, viewH)
	end
	local _, _, s = placeAll(LONG, true, 1024, 768)
	near(tightGap(s), P.RowGap, "1024x768 tightens to RowGap")
end)

test("the spacing system: every disc's inset, rise and size whole Units at scale 1, on every screen", function()
	for _, screen in SCREENS do
		for _, case in CASES do
			for _, order in { EDGE, LONG } do
				local discs, _, s = placeAll(order, case, screen[1], screen[2])
				for _, d in discs do
					-- at the HUD scale s every length is s times a whole number of Units
					for _, v in { d.slot.inset, d.slot.rise, d.slot.size } do
						local units = v / s / P.Unit
						near(units, math.round(units), d.name .. " on the grid at " .. screen[1] .. "x" .. screen[2])
					end
				end
			end
		end
	end
	-- a half pitch (an even column count's centring) is whole Units too, at either gap
	for _, gap in { P.ButtonGap, P.RowGap } do
		near(((P.ButtonSize + gap) / 2) % P.Unit, 0, "half the pitch on the grid")
	end
end)

-- The screen-size matrix (docs/ops/ui-loop.md stage 2, production metric 1) and the windows the user played in (brief 61
-- item 141's 1000x585, a 1510x855 laptop window): width, height and the safe insets. 844x390 is ui-loop's phone
-- landscape with its insets (Kit.Display's NotchSide and NotchBottom); the top is the topbar's on every screen (TOPBAR).
local MATRIX: { { w: number, h: number, insets: Insets } } = {
	{ w = 1280, h = 600, insets = NO_INSETS },
	{ w = 1366, h = 768, insets = NO_INSETS },
	{ w = 1920, h = 1080, insets = NO_INSETS },
	{ w = 1024, h = 768, insets = NO_INSETS },
	{ w = 667, h = 375, insets = NO_INSETS },
	{ w = 844, h = 390, insets = { side = P.NotchSide, bottom = P.NotchBottom } },
	{ w = 1000, h = 585, insets = NO_INSETS },
	{ w = 1510, h = 855, insets = NO_INSETS },
}

-- Prints one line per screen: the scale, the columns and the rows each holds, and the gap used.
test("all nine discs (STAFF, DECKS, the away copy, DJ LINE up) fit the screen-size matrix, apart and inside", function()
	local count = #string.split(LISTED, ",")
	for _, m in MATRIX do
		local discs, h, s = check(LISTED, true, m.w, m.h, nil, m.insets)
		local where = m.w .. "x" .. m.h
		truthy(#discs == count, "all nine placed at " .. where)
		local columns = 0
		for _, d in discs do
			columns = math.max(columns, d.slot.column)
		end
		local gap = EdgeSlot.gap(count, h, s, P)
		print(
			string.format(
				"      %s: scale %.4f, %d discs, %d column(s) of up to %d, gap %s (%.2f device px)",
				where,
				s,
				count,
				columns,
				EdgeSlot.rows(h, s, P, gap),
				if gap == P.ButtonGap then "ButtonGap" else "RowGap",
				gap * s
			)
		)
	end
end)

-- The rail at TargetSpacing (brief 61 item 151 parts 2 and 3, docs/ops/ui-loop.md metric 6): the most discs ever up at
-- once, eight (DJ LINE and DECKS never show together: the DJ LINE disc goes while the player is on the decks,
-- MixLineDisc.shown, and DECKS shows only then), each of the two eight-disc sets in turn; the columns each screen takes, at least TargetSpacing device px between any two discs (after the HUD scale), every disc
-- inside ScreenMargin. On a touch screen the rail stands on the jump button: Roblox's touch jump button by its
-- small-screen rule (Kit.Player's SprintJumpSize and SprintJumpBottom, from the GUI's bottom), the lowest disc's bottom
-- ScreenMargin over its top.
local DESKTOP_COLUMNS = {
	["1366x768"] = 1,
	["1024x768"] = 1,
	["1510x855"] = 1,
	["1920x1080"] = 1,
	["1280x600"] = 2,
	["1000x585"] = 2,
}
local TOUCH_COLUMNS = { 3, 3, 2 } -- the discs each column holds on a landscape phone, the edge column first
local TOUCH = { ["844x390"] = true, ["667x375"] = true }

-- the least clear distance between any two discs' boxes, px
local function leastGap(discs): number
	local least = math.huge
	for i, d in discs do
		for j = i + 1, #discs do
			local o = discs[j]
			local across = math.max(o.left - d.right, d.left - o.right)
			local down = math.max(o.top - d.bottom, d.top - o.bottom)
			least = math.min(least, math.max(across, down))
		end
	end
	return least
end

-- the discs each column holds, the edge column first
local function held(discs): { number }
	local counts = {}
	for _, d in discs do
		counts[d.slot.column] = (counts[d.slot.column] or 0) + 1
	end
	return counts
end

-- the jump button's top in the edge GUI's box (h tall), px from its top: Roblox's small-screen rule
local function ruleJumpTop(h: number): number
	return h - Kit.Player.SprintJumpBottom - Kit.Player.SprintJumpSize
end

test("TargetSpacing: device px between edge discs, off the grid, among the spacing names the clients copy", function()
	truthy(type(P.TargetSpacing) == "number" and P.TargetSpacing > 0, "Kit.Display.TargetSpacing")
	truthy(table.find(Kit.DisplaySpacing, "TargetSpacing") ~= nil, "TargetSpacing in Kit.DisplaySpacing")
	truthy(table.find(Kit.DisplayGrid, "TargetSpacing") == nil, "TargetSpacing is device px, not on the grid")
	truthy(P.ButtonGap * P.MinScale >= P.TargetSpacing, "ButtonGap keeps TargetSpacing at the smallest scale")
end)

-- one disc set's misses on every screen of the matrix, into `wrong`
local function railAt(order: string, wrong: { string })
	local count = #string.split(order, ",")
	for _, m in MATRIX do
		local where = m.w .. "x" .. m.h
		local label = where .. " " .. order
		local h = m.h - TOPBAR - m.insets.bottom
		local jumpTop = if TOUCH[where] then ruleJumpTop(h) else nil
		local discs, _, s = placeAll(order, true, m.w, m.h, nil, m.insets, jumpTop)
		local counts = held(discs)
		local least = leastGap(discs)
		print(
			string.format(
				"      %s%s: %d column(s) (%s), least gap %.2f device px, lowest bottom %.1f",
				label,
				if jumpTop ~= nil then " touch" else "",
				#counts,
				table.concat(counts, ","),
				least,
				discs[1].bottom
			)
		)
		local function miss(ok: boolean, what: string)
			if not ok then
				table.insert(wrong, label .. ": " .. what)
			end
		end
		miss(#discs == count, "all " .. count .. " placed")
		miss(least >= P.TargetSpacing - 1e-9, string.format("%.2f px between discs", least))
		if jumpTop ~= nil then
			miss(s == P.MinScale, "at the smallest scale")
			miss(table.concat(counts, ",") == table.concat(TOUCH_COLUMNS, ","), "columns " .. table.concat(counts, ","))
			-- the lowest disc stands ScreenMargin over the jump button's top
			local floor = TOPBAR + jumpTop - s * P.ScreenMargin
			miss(
				math.abs(discs[1].bottom - floor) < 1e-6,
				string.format("floor %.1f, not %.1f", discs[1].bottom, floor)
			)
		else
			local want = DESKTOP_COLUMNS[where]
			miss(want == nil or #counts == want, #counts .. " column(s), not " .. tostring(want))
			for _, d in discs do
				local units = d.slot.rise / s / P.Unit
				miss(math.abs(units - math.round(units)) < 1e-9, d.name .. " off the grid")
			end
		end
	end
	for _, m in MATRIX do
		local where = m.w .. "x" .. m.h
		local h = m.h - TOPBAR - m.insets.bottom
		check(order, true, m.w, m.h, nil, m.insets, if TOUCH[where] then ruleJumpTop(h) else nil)
	end
end

test("the rail at TargetSpacing: its columns per screen, the discs apart and inside (item 151)", function()
	local wrong = {} -- every screen's misses, so one run reports them all
	for _, eight in { without(LISTED, DJLINE), without(LISTED, DECKS) } do
		railAt(eight, wrong)
	end
	truthy(#wrong == 0, table.concat(wrong, "; "))
end)

test("the touch jump button's rule (EdgeSlot.jumpRule): Roblox's small-screen place, from Kit.Player", function()
	local box = EdgeSlot.jumpRule(844, 311, Kit.Player)
	near(box.size, Kit.Player.SprintJumpSize, "its size")
	near(box.x, 844 - Kit.Player.SprintJumpRight - Kit.Player.SprintJumpSize, "its left")
	near(box.y, ruleJumpTop(311), "its top")
end)

test("on touch, fewer discs stand on the jump button too, apart and inside, in one column when they fit", function()
	for _, screen in { { 844, 390 }, { 667, 375 }, { 1024, 768 } } do
		for _, case in CASES do
			local h = screen[2] - TOPBAR
			local discs = check(EDGE, case, screen[1], screen[2], nil, nil, ruleJumpTop(h))
			truthy(leastGap(discs) >= P.TargetSpacing - 1e-9, "apart at " .. screen[1])
		end
	end
	-- a touch screen tall enough keeps the column centred: five discs at 1024x768 clear the jump button on the middle
	local tall = 768 - TOPBAR
	local five = placeAll(EDGE, false, 1024, 768, nil, nil, ruleJumpTop(tall))
	for i, d in five do
		near(d.slot.rise, (i - (#five + 1) / 2) * pitchAt(scale(768)), d.name .. " centred on a tall touch screen")
	end
	-- three discs fit one column over the phone's jump button
	local three = table.concat(table.move(string.split(EDGE, ","), 3, 5, 1, {}), ",")
	local h = 375 - TOPBAR
	local discs = check(three, true, 667, 375, nil, nil, ruleJumpTop(h))
	truthy(#held(discs) == 1, "three in one column")
end)

test("inUnits: a place in a GUI's own units under a UIScale of s, the same cell", function()
	local s = scale(390)
	local h = 390 - TOPBAR
	local px = EdgeSlot.place(LISTED, DANCE, { [STAFF] = true }, h, s, P, ruleJumpTop(h))
	truthy(px ~= nil, "DANCE placed")
	local units = EdgeSlot.inUnits(px, s)
	near(units.inset * s, px.inset, "inset")
	near(units.rise * s, px.rise, "rise")
	near(units.size, P.ButtonSize, "size: ButtonSize in the GUI's units")
	truthy(units.column == px.column and units.row == px.row, "the same cell")
end)

test("watch: the jump button's box re-places the discs too", function()
	local player, flush = fakePlayer()
	local calls = 0
	local JUMP: string = Kit.Display.EdgeJumpAttribute
	local connections = EdgeSlot.watch(player, PRESENCE, function()
		calls += 1
	end, JUMP)
	truthy(#connections == #string.split(PRESENCE, ",") + 1, "a connection per presence attribute and the jump's")
	player:SetAttribute(JUMP, true)
	flush()
	truthy(calls == 1, "the jump's box changing calls back")
end)

test("cover: while a panel covers the rail only the disc it keeps shows; watch re-places on it (item 158)", function()
	local DECKS: string = Kit.Display.EdgeDecks
	for _, name in string.split(Kit.Display.EdgeButtons, ",") do
		truthy(EdgeSlot.shows(name, nil), name .. " shows while nothing covers the rail")
		truthy(EdgeSlot.shows(name, DECKS) == (name == DECKS), name .. " under the DJ panel's cover")
		truthy(EdgeSlot.shows(name, true), "a stray value covers nothing")
	end
	local player, flush = fakePlayer()
	local calls = 0
	local COVER: string = Kit.Display.EdgeCoverAttribute
	local connections = EdgeSlot.watch(player, PRESENCE, function()
		calls += 1
	end, nil, COVER)
	truthy(#connections == #string.split(PRESENCE, ",") + 1, "a connection per presence attribute and the cover's")
	player:SetAttribute(COVER, DECKS)
	flush()
	truthy(calls == 1, "the cover changing calls back")
end)

test(
	"clear: the touch RUN disc hides under a cover and while the DJ panel is open, nothing else (items 155.2, 158)",
	function()
		local RUN = SprintNames.Gui.Disc -- a control off the rail: never the disc a cover keeps
		truthy(EdgeSlot.clear(RUN, nil, nil, DECKS), "shows with nothing covering and no panel open")
		truthy(not EdgeSlot.clear(RUN, DECKS, nil, DECKS), "hides while a panel covers the rail")
		truthy(not EdgeSlot.clear(RUN, nil, DECKS, DECKS), "hides while the DJ panel is open")
		for _, other in string.split(Kit.Display.EdgeButtons, ",") do
			if other ~= DECKS then
				truthy(EdgeSlot.clear(RUN, nil, other, DECKS), "shows while the " .. other .. " panel is open")
			end
		end
	end
)

test("phone: an open edge panel keeps only its own disc, alone in the edge column (item 186.1)", function()
	local order = Kit.Display.EdgeButtons
	local short: number = P.PhoneShortSide
	truthy(EdgeSlot.phone(844, 390, short) and EdgeSlot.phone(390, 844, short), "landscape and portrait phones")
	truthy(not EdgeSlot.phone(1024, 768, short) and not EdgeSlot.phone(1280, 600, short), "tablets and laptops")
	for _, open in string.split(order, ",") do
		truthy(EdgeSlot.kept(true, open) == open, open .. " keeps its own disc on a phone")
		truthy(EdgeSlot.kept(false, open) == nil, open .. ": the whole rail off a phone")
		local alone = EdgeSlot.alone(order, open)
		local _, count = EdgeSlot.index(order, open, alone)
		truthy(count == 1, open .. " stands alone")
		for _, size in { { 844, 390 }, { 667, 375 } } do
			local h, s = size[2] - TOPBAR, scale(size[2])
			local slot = EdgeSlot.place(order, open, alone, h, s, P) :: EdgeSlot.Slot
			truthy(slot.column == 1 and math.abs(slot.rise) < 1e-6, open .. " in the edge column's middle")
		end
	end
	truthy(EdgeSlot.kept(true, nil) == nil and EdgeSlot.kept(true, true) == nil, "no panel open: the whole rail")
end)

-- item 186.1 at run time: the MOON panel open on a phone sets the rail's cover to its own disc (EdgeSlot.cover), every
-- other disc hides (EdgeSlot.shows) and its own stands alone in the edge column (EdgeSlot.standing); closed, it clears
-- only its own cover
test("cover: an open panel on a phone covers the rail with its own disc, which stands alone (item 186.1)", function()
	local order = Kit.Display.EdgeButtons
	local moon: string = Kit.MoonPanel.EdgeSelf
	local COVER: string = Kit.Display.EdgeCoverAttribute
	local player, flush = fakePlayer()
	local calls = 0
	EdgeSlot.watch(player, PRESENCE, function()
		calls += 1
	end, nil, COVER)
	EdgeSlot.cover(player, COVER, moon, true)
	EdgeSlot.cover(player, COVER, moon, true)
	flush()
	truthy(player:GetAttribute(COVER) == moon, "the cover names the panel's own disc")
	truthy(calls == 1, "written once: a second publish with no change writes nothing")
	local keep = player:GetAttribute(COVER)
	for _, disc in string.split(order, ",") do
		truthy(EdgeSlot.shows(disc, keep) == (disc == moon), disc .. ": only the MOON disc shows")
	end
	local present = EdgeSlot.shown(player, PRESENCE)
	local standing = EdgeSlot.standing(order, moon, present, keep)
	local _, count = EdgeSlot.index(order, moon, standing)
	truthy(count == 1, "the MOON disc stands alone")
	for _, size in { { 844, 390 }, { 667, 375 } } do
		local slot = EdgeSlot.place(order, moon, standing, size[2] - TOPBAR, scale(size[2]), P) :: EdgeSlot.Slot
		truthy(slot.column == 1, "in the edge column at " .. size[1] .. "x" .. size[2])
	end
	truthy(EdgeSlot.standing(order, moon, present, DECKS) == present, "under another panel's cover: its place stays")
	truthy(EdgeSlot.standing(order, moon, present, nil) == present, "no cover: its place among the present discs")
	EdgeSlot.cover(player, COVER, moon, false)
	truthy(player:GetAttribute(COVER) == nil, "closed: its cover clears")
	player:SetAttribute(COVER, DECKS)
	EdgeSlot.cover(player, COVER, moon, false)
	truthy(player:GetAttribute(COVER) == DECKS, "another panel's cover stays")
end)

-- the settings panel's and the DANCE panel's cover (EdgeSlot.coverOpen): set only on a phone while its panel is the open
-- edge panel, cleared when it closes or the screen is no phone
test("coverOpen: a phone's open panel covers the rail, closed or off a phone it does not", function()
	local COVER: string = Kit.Display.EdgeCoverAttribute
	local OPEN: string = Kit.Display.EdgeOpenAttribute
	local gear: string = Kit.Settings.Client.EdgeSelf
	local player = fakePlayer()
	EdgeSlot.coverOpen(player, OPEN, COVER, gear, true)
	truthy(player:GetAttribute(COVER) == nil, "panel closed: no cover")
	player:SetAttribute(OPEN, gear)
	EdgeSlot.coverOpen(player, OPEN, COVER, gear, false)
	truthy(player:GetAttribute(COVER) == nil, "open off a phone: no cover")
	EdgeSlot.coverOpen(player, OPEN, COVER, gear, true)
	truthy(player:GetAttribute(COVER) == gear, "open on a phone: the cover names its disc")
	for _, disc in string.split(Kit.Display.EdgeButtons, ",") do
		truthy(EdgeSlot.shows(disc, player:GetAttribute(COVER)) == (disc == gear), disc .. ": only the gear shows")
	end
	player:SetAttribute(OPEN, Kit.MoonPanel.EdgeSelf)
	EdgeSlot.coverOpen(player, OPEN, COVER, gear, true)
	truthy(player:GetAttribute(COVER) == nil, "another panel open: the cover clears")
end)

-- item 186: the edge column's right edge stands flush to the device's safe inset at the right where it is wider than
-- ScreenMargin x s (the phone boards' discs, flush to the notch's 47 px), else ScreenMargin x s in from the screen's
-- edge (desktops and tablets, no inset: today's place); the rail's extent follows
test("the edge column: flush to a wider safe inset, ScreenMargin in otherwise (item 186)", function()
	local order = Kit.Display.EdgeButtons
	local n = #string.split(order, ",")
	for _, m in MATRIX do
		local s = scale(m.h)
		local h = m.h - TOPBAR - m.insets.bottom
		local edge = EdgeSlot.margin(m.insets.side, P.ScreenMargin * s)
		local discs = placeAll(order, true, m.w, m.h, nil, m.insets)
		local where = m.w .. "x" .. m.h
		for _, d in discs do
			if d.slot.column == 1 then
				near(d.right, m.w - edge, d.name .. "'s right edge at " .. where)
			end
		end
		local widest = 0
		for _, d in discs do
			widest = math.max(widest, d.slot.inset + d.slot.size)
		end
		near(EdgeSlot.extent(n, h, s, P, nil, m.insets.side), widest, "the extent at " .. where)
		if m.insets.side == 0 then
			local alone = EdgeSlot.place(order, discs[1].name, {}, h, s, P) :: EdgeSlot.Slot
			near(alone.inset, P.ScreenMargin * s, "no inset given: ScreenMargin in at " .. where)
		end
	end
	near(EdgeSlot.margin(P.NotchSide, P.ScreenMargin * scale(390)), P.NotchSide, "the notch's inset is the wider")
	near(EdgeSlot.margin(0, P.ScreenMargin), P.ScreenMargin, "no inset: the margin")
end)

test("extent: the rail's width is its columns of discs and ScreenMargin, its leftmost disc's left edge", function()
	local order = Kit.Display.EdgeButtons
	local n = #string.split(order, ",")
	for _, size in { { 1920, 1080 }, { 1280, 600 }, { 844, 390 }, { 667, 375 } } do
		local h = size[2] - TOPBAR
		local s = scale(size[2])
		local widest = 0
		for _, name in string.split(order, ",") do
			local slot = EdgeSlot.place(order, name, {}, h, s, P) :: EdgeSlot.Slot
			widest = math.max(widest, slot.inset + slot.size)
		end
		near(EdgeSlot.extent(n, h, s, P), widest, size[1] .. "x" .. size[2])
	end
end)

test("top: the highest present disc's top edge stands inside the screen's margin and falls as discs leave", function()
	local h, s = 390, math.clamp(390 / P.ReferenceHeight, P.MinScale, P.MaxScale)
	local jump = h - 80
	local all = EdgeSlot.top(P.EdgeButtons, {}, h, s, P, jump, nil)
	truthy(all >= P.ScreenMargin * s - 1e-6, "the top disc keeps ScreenMargin off the screen's top")
	local first = string.split(P.EdgeButtons, ",")[1]
	local only = {}
	for _, disc in string.split(P.EdgeButtons, ",") do
		only[disc] = disc == first
	end
	truthy(EdgeSlot.top(P.EdgeButtons, only, h, s, P, jump, nil) >= all - 1e-6, "one disc reaches no higher than all")
	truthy(EdgeSlot.top("", {}, h, s, P, jump, nil) >= 0, "no discs: a number")
end)

test("SettingsNames.Attr: every name is a Kit.Settings.Client key, under its own name", function()
	for key, name in SettingsNames.Attr do
		truthy(key == name, "Attr." .. key .. " is its own key")
		truthy(Kit.Settings.Client[name] ~= nil, "Kit.Settings.Client has no " .. name)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
