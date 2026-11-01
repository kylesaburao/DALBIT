-- Offline tests for the emote wheel's geometry (the pure module studio/player/client/Wheel.luau: the HUD spec's panel
-- 06 and its calculations section 5), its pages (studio/player/client/EmotePages.luau: only the gestures, no dance) and
-- Kit.Emotes' wheel values (the two wheels' px against the spec's table, an icon for every wheel slice, every wheel
-- name on one row inside its chip by the offline width estimate, studio/player/tests/text_width.luau), the page step
-- and the page keys, the sheet's layer, and Kit.Display's estimate for a text that can't be measured. Run from the
-- repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/wheel.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`; kitload loads Kit
-- behind those stubs. It prints one line per test and ends with the totals; it exits with an error when a test fails.
-- The geometry's answers are hand-worked from the tests' own numbers, the spec's (calculations section 5), so a Kit
-- tune shows as a failure of the Kit tests only.
local Wheel = require("../client/Wheel")
local EmotePages = require("../client/EmotePages")
local HudIconShapes = require("../client/HudIconShapes")
local HudLayout = require("../client/HudLayout")
local SeatPoses = require("../client/SeatPoses")
local SeatPoseRules = require("../client/SeatPoseRules")
local SeatPoseNames = require("../client/SeatPoseNames")
local TextWidth = require("./text_width")
local Catalogue = require("../../build/Catalogue")
local EmoteList = require("../EmoteList")
local KitLoad = require("../../npc/tests/kitload")
local Plan = require("../../build/Plan")

local kitSrc, stubsHostSrc = ...
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)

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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string, tolerance: number?)
	if math.abs(actual - expected) > (tolerance or 1e-9) then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

local POSE_PAGE = SeatPoseNames.PageKey
local INNER, OUTER = 0.14, 0.5 -- the tests' own: a hub radius and a wheel radius in the same unit
local SLOTS = 8 -- the spec's slots on a wheel
local TENTH = 0.05 -- the spec's table rounds to a tenth of a px
-- the spec's two wheels (calculations section 5) and its table's answers
local GESTURES = { Diameter = 400, Hub = 124, Slot = 80, Radius = 134 }
local MOON = { Diameter = 320, Hub = 96, Slot = 72, Radius = 116 }

test("angle is clockwise from straight up, in [0, 2 pi)", function()
	near(Wheel.angle(0, -1), 0, "up")
	near(Wheel.angle(1, 0), math.pi / 2, "right")
	near(Wheel.angle(0, 1), math.pi, "down")
	near(Wheel.angle(-1, 0), 3 * math.pi / 2, "left")
	near(Wheel.angle(-1e-9, -1), 2 * math.pi - 1e-9, "just left of up")
end)

test("direction puts slot 1 straight up and the rest clockwise", function()
	local x, y = Wheel.direction(1, 4)
	near(x, 0, "slot 1 x")
	near(y, -1, "slot 1 y")
	x, y = Wheel.direction(2, 4)
	near(x, 1, "slot 2 x")
	near(y, 0, "slot 2 y")
	x, y = Wheel.direction(3, 4)
	near(x, 0, "slot 3 x")
	near(y, 1, "slot 3 y")
end)

test("a slot's own direction picks that slot, for every n", function()
	for n = 1, 12 do
		for i = 1, n do
			local x, y = Wheel.direction(i, n)
			eq(Wheel.index(0.3 * x, 0.3 * y, n, INNER, OUTER), i, string.format("n %d slot %d", n, i))
		end
	end
end)

test("the wedge reaches half a step either side of its centre", function()
	local n = 6
	local step = 2 * math.pi / n
	local function at(a: number): number?
		return Wheel.index(0.3 * math.sin(a), -0.3 * math.cos(a), n, INNER, OUTER)
	end
	eq(at(step / 2 - 0.01), 1, "just inside slot 1, clockwise")
	eq(at(step / 2 + 0.01), 2, "just inside slot 2")
	eq(at(-step / 2 + 0.01), 1, "just inside slot 1, anticlockwise")
	eq(at(-step / 2 - 0.01), n, "just inside the last slot")
end)

test("the hub, outside the wheel and an empty wheel pick nothing", function()
	eq(Wheel.index(0, -0.1, 8, INNER, OUTER), nil, "in the hub")
	eq(Wheel.index(0, -0.6, 8, INNER, OUTER), nil, "outside")
	eq(Wheel.index(0, -0.3, 0, INNER, OUTER), nil, "no slots")
	eq(Wheel.index(0, -INNER, 8, INNER, OUTER), 1, "on the hub's edge")
	eq(Wheel.index(0, -OUTER, 8, INNER, OUTER), 1, "on the wheel's edge")
end)

test("the slots sit at -90 + 45k degrees on the spec's radius (its chip boxes)", function()
	-- the spec's inventory: the gestures wheel's chips' top-left corners in its tile, compared from slot 1's (the tile's
	-- own offsets, the disc's place and its border, cancel out)
	local boxes = { { 243, 93 }, { 338, 132 }, { 377, 227 }, { 338, 322 }, { 243, 361 }, { 148, 322 } }
	local x1, y1 = Wheel.slot(1, SLOTS, GESTURES.Radius)
	for k, box in boxes do
		local x, y = Wheel.slot(k, SLOTS, GESTURES.Radius)
		near(x - x1, box[1] - boxes[1][1], "slot " .. k .. " across", 1)
		near(y - y1, box[2] - boxes[1][2], "slot " .. k .. " down", 1)
	end
end)

test("each slot's centre lies in its own wedge, from the hub's edge to the rim", function()
	for _, g in { GESTURES, MOON } do
		for k = 1, SLOTS do
			local x, y = Wheel.slot(k, SLOTS, g.Radius)
			eq(Wheel.index(x, y, SLOTS, g.Hub / 2, g.Diameter / 2), k, "slot " .. k)
		end
	end
end)

test("spokes fall between slots at 22.5 + 45k degrees, from 2 px past the hub to 2 px inside the rim", function()
	local inset = 2
	for k = 1, SLOTS do
		local bar = Wheel.spoke(k, SLOTS, GESTURES.Hub, GESTURES.Diameter, inset)
		-- the spec's angle from +x (screen, y down): spoke k after slot k, whose angle is -90 + 45 (k - 1)
		near(bar.rotation, -90 + 45 * (k - 1) + 22.5, "spoke " .. k .. " rotation")
		near(bar.length, GESTURES.Diameter / 2 - inset - (GESTURES.Hub / 2 + inset), "spoke " .. k .. " length")
		local mid = (GESTURES.Hub / 2 + inset + GESTURES.Diameter / 2 - inset) / 2
		local a = math.rad(bar.rotation)
		near(bar.x, mid * math.cos(a), "spoke " .. k .. " x")
		near(bar.y, mid * math.sin(a), "spoke " .. k .. " y")
		-- between slot k and slot k + 1: on their wedges' border
		local turned = Wheel.angle(bar.x, bar.y) - (k - 1) * 2 * math.pi / SLOTS
		near(turned, math.pi / SLOTS, "spoke " .. k .. " halfway between its slots")
	end
end)

test("a dashed ring: count bars on the ring's middle line, tangent, each share of its step", function()
	local bars = Wheel.dashes(80, 4, 0.5, 2)
	eq(#bars, 4, "bars")
	local r = 39 -- (80 - 2) / 2
	near(bars[1].x, 0, "top x")
	near(bars[1].y, -r, "top y")
	near(bars[1].rotation, 0, "top lies along x")
	near(bars[2].x, r, "right x")
	near(bars[2].rotation, 90, "right stands upright")
	near(bars[1].length, 0.5 * (2 * math.pi / 4) * r, "length")
end)

test("fit gives the spec's table: chord, gap and outer clearance for both wheels", function()
	local g = Wheel.fit(GESTURES, SLOTS)
	near(g.chord, 102.6, "gestures chord", TENTH)
	near(g.gap, 22.6, "gestures gap", TENTH)
	near(g.clearance, 26, "gestures clearance")
	local m = Wheel.fit(MOON, SLOTS)
	near(m.chord, 88.8, "MOON chord", TENTH)
	near(m.gap, 16.8, "MOON gap", TENTH)
	near(m.clearance, 8, "MOON clearance")
	eq(g.hubGap > 0 and m.hubGap > 0, true, "the hub clears the chips")
end)

-- ---------------------------------------------------------------- the pages
-- the tests' own emotes, shaped as Kit.Emotes': the wheel's one page of gestures, the DANCE panel's three tabs (a dance
-- on each, the pair on HARD, a default dance on MORE)
local GROUPS = { { key = "Gestures", name = "Gestures" } }
local TABS = { { key = "Club", name = "Club" }, { key = "Hard", name = "Hard" }, { key = "More", name = "More" } }
local SLICES = {
	{ group = "Gestures", name = "Toast", key = "Toast", id = 1, loop = false },
	{ group = "Club", name = "Jacking", key = "Jacking", id = 2, dance = true, loop = true },
	{ group = "Gestures", name = "Wave", emote = "wave", loop = false },
	{ group = "Hard", name = "Hakken", key = "Hakken", id = 3, dance = true, loop = true },
	{
		group = "Hard",
		name = "Jumpstyle pair",
		key = "Jumpstyle",
		id = 4,
		pair = "JumpstyleMirror",
		pairId = 5,
		dance = true,
		loop = true,
	},
	{ group = "More", name = "Bounce", key = "Bounce", id = 6, dance = true, loop = true },
	{ group = "More", name = "Classic 1", emote = "dance", loop = true },
}

test("the wheel's pages hold only its groups' slices: the gestures, never a dance", function()
	local pages = EmotePages.split(SLICES, GROUPS)
	eq(#pages, 1, "pages")
	eq(pages[1].group.key, "Gestures", "the page")
	local names = {}
	for _, slice in pages[1].slices do
		eq(slice.dance, nil, slice.name .. " is a dance")
		eq(slice.pair, nil, slice.name .. " is the pair")
		table.insert(names, slice.name)
	end
	eq(table.concat(names, ","), "Toast,Wave", "the gestures, in the list's order")
	eq(EmotePages.pair(pages), nil, "no pair on the wheel")
	eq(#EmotePages.split(SLICES, TABS), 3, "the DANCE tabs split apart")
end)

test("step turns the page on and back, wrapping round both ends", function()
	eq(EmotePages.step(1, 3, 1), 2, "on from the first")
	eq(EmotePages.step(3, 3, 1), 1, "on from the last wraps to the first")
	eq(EmotePages.step(1, 3, -1), 3, "back from the first wraps to the last")
	eq(EmotePages.step(2, 3, -1), 1, "back from the second")
	eq(EmotePages.step(1, 1, 1), 1, "one page stays")
	eq(EmotePages.step(1, 0, -1), 1, "no pages: the first")
end)

-- ---------------------------------------------------------------- Kit.Emotes
local E = Kit.Emotes

test("the open wheel's sheet is under every house HUD and the page keys are their own", function()
	truthy(E.SheetDisplayOrder < Kit.House.HudDisplayOrder, "the sheet under the house HUDs")
	truthy(E.SheetDisplayOrder > 0, "the sheet over Roblox's default GUIs")
	eq(E.DisplayOrder, Kit.House.HudDisplayOrder, "the EMOTE disc among the HUDs")
	truthy(E.PageBackKey ~= E.PageNextKey, "two page keys")
	truthy(E.PageBackKey ~= E.Key and E.PageNextKey ~= E.Key, "neither is the wheel's own key")
	truthy(type(E.PageHint) == "string" and #E.PageHint > 0, "a hint's words")
end)

test("a text estimated when it can't be measured is sized no narrower than the HUD face's mean capital", function()
	local letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	local mean = TextWidth.width(letters, TextWidth.AT) / (#letters * TextWidth.AT)
	local estimate = HudLayout.estimateWidth(letters, TextWidth.AT, Kit.Display.TextAdvanceEstimate)
	truthy(estimate >= TextWidth.width(letters, TextWidth.AT), "the alphabet's estimate at least its measure")
	truthy(Kit.Display.TextAdvanceEstimate >= mean, "the advance over the mean " .. mean)
	truthy(Kit.Display.MeasureTries >= 1, "a measure is tried")
end)

test("Kit.Emotes' wheels are the spec's px and fit their slots", function()
	eq(E.MaxSlices, SLOTS, "MaxSlices")
	for key, value in GESTURES do
		eq(E.Wheel[key], value, "Wheel." .. key)
	end
	for key, value in MOON do
		eq(E.ShopWheel[key], value, "ShopWheel." .. key)
	end
	for _, g in { E.Wheel, E.ShopWheel } do
		local fit = Wheel.fit(g, E.MaxSlices)
		eq(
			fit.gap > 0 and fit.clearance > 0 and fit.hubGap > E.SpokeInset,
			true,
			"the chips clear each other and the rim"
		)
	end
	eq(E.EmptyDashShare > 0 and E.EmptyDashShare < 1, true, "a dash is part of its step")
	eq(string.format(E.PageFormat, 1, 2), "1 / 2", "the spaced page counter")
end)

test("every wheel slice has a HUD icon: the gestures, the shop's emotes, the poses, the lock and the disc", function()
	local glyphs = {}
	for _, glyph in HudIconShapes.Name do
		glyphs[glyph] = true
	end
	local pages = {}
	for _, g in E.Groups do
		pages[g.key] = true
	end
	for _, entry in E.List do
		if pages[entry.group] then
			local key = if entry.anim ~= nil then entry.anim else entry.emote
			eq(glyphs[E.Icons[key]], true, entry.name .. "'s icon " .. tostring(E.Icons[key]))
		end
	end
	for key in Kit.Profile.Emotes do
		eq(glyphs[E.Icons[key]], true, key .. "'s icon " .. tostring(E.Icons[key]))
	end
	for _, glyph in { E.PoseIcon, E.LockIcon, E.ButtonIcon } do
		eq(glyphs[glyph], true, tostring(glyph))
	end
end)

test(
	"every wheel name stands on one row inside its chip at the Label size, the user's short names among them",
	function()
		local label = Kit.Display.LabelTextSize
		local short = E.ShortNames
		-- each name a chip shows (EmotePages.wheelName) with the chip it stands in: the gestures' pages (Wheel), the shop's
		-- emotes and their locked prices (ShopWheel), the seated poses (Wheel)
		local names: { { words: string, g: Wheel.Geometry } } = {}
		local shown: { [string]: boolean } = {}
		local function add(words: string, g: Wheel.Geometry)
			table.insert(names, { words = words, g = g })
			shown[words] = true
		end
		local pages = {}
		for _, group in E.Groups do
			pages[group.key] = true
		end
		for _, entry in E.List do
			if pages[entry.group] then
				add(
					EmotePages.wheelName(
						{ group = entry.group, name = entry.name, key = entry.anim, emote = entry.emote },
						short
					),
					E.Wheel
				)
			end
		end
		local shopPage = Kit.MoonPanel.EmotePage
		local shop = EmoteList.shop(Catalogue, Kit.ClubLife.Anim, Kit.Profile.Emotes, E.DanceTabs, shopPage)
		local onShop = 0
		for _, slice in shop do
			if slice.group == shopPage then
				onShop += 1
				add(EmotePages.wheelName(slice, short), E.ShopWheel)
				add(tostring(slice.price), E.ShopWheel)
			end
		end
		truthy(onShop > 0, "the MOON page's emotes to check")
		for _, slice in SeatPoseRules.page(SeatPoses, POSE_PAGE).slices do
			add(EmotePages.wheelName(slice, short), E.Wheel)
		end
		-- the user's short names (2026-11-01) on the wheel, not the full ones (the shop keeps those)
		local shortened = { "CHEERS", "HEART", "ARM BACK", "CHIN REST" }
		local isShort: { [string]: boolean } = {}
		for _, words in shortened do
			truthy(shown[words] == true, words .. " on the wheel")
			isShort[words] = true
		end
		for _, words in { "CHEERS TO ALL", "FINGER HEART", "ARM OVER BACK", "CHIN ON HAND" } do
			truthy(shown[words] == nil, words .. " not on the wheel")
		end
		truthy(
			E.ChipNameMinTextSize > 0 and E.ChipNameMinTextSize <= label,
			"the fallback floor is at or under Label's"
		)
		for _, n in names do
			local room = n.g.Slot - 2 * E.ChipLabelInset
			local width = TextWidth.width(n.words, label)
			local size, fits = HudLayout.fitText(width, room, label, E.ChipNameMinTextSize)
			local what = string.format("%s (%.1f px at %d in %d)", n.words, width, label, room)
			-- on one row: at the Label size, or a name still too long fitted down (the fallback), never cut
			truthy(fits, what .. " on one row at " .. size)
			if isShort[n.words] then
				truthy(size == label, what .. " at the Label size")
			end
		end
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
