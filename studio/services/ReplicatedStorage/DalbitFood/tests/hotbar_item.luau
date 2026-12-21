--!strict
-- Offline test of a carried Tool as the hotbar sees it (brief 37 answers 16, 35, 39, 44, 146): the pure modules
-- studio/services/ReplicatedStorage/DalbitFood/HotbarItem.luau (a Tool's attributes to a ring item, its name, its
-- fallback glyph, a portion's MENU picture, the frame its picture is seen in) and HotbarRingPath.luau (a ring
-- segment's pieces on screen).
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_item.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own attribute names and sizes, so the expectations don't move when Kit's are renamed or tuned.
local HotbarItem = require("../HotbarItem")
local HotbarRing = require("../HotbarRing")
local HotbarRingPath = require("../HotbarRingPath")
local ToolNames = require("../ToolNames")
local Work = require("../../DalbitWork/WorkGearNames")

-- ---------------------------------------------------------------- harness
local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local result = table.pack(pcall(fn))
	if result[1] then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(result[2]))
	end
end

local function eq(actual: unknown, expected: unknown, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- the test's own names
local N: HotbarItem.Names = {
	Kind = "K",
	BitesLeft = "Left",
	BitesTotal = "Total",
	Empty = "IsEmpty",
	Gear = "G",
	GearDance = "Dancey",
	GearWork = ToolNames.GEAR.Work,
}
local ICONS: HotbarItem.Icons = {
	gear = "gearIcon",
	vessel = "glassIcon",
	food = "foodIcon",
	dance = "dance",
	chopsticks = "sticks",
	bottle = "bottle",
	tray = "tray",
	work = "work",
}

local function reader(attrs: { [string]: any }): HotbarItem.Read
	return function(name: string): any
		return attrs[name]
	end
end

-- ---------------------------------------------------------------- HotbarItem.of
test("a piece: its bites and bites left", function()
	local item, problem = HotbarItem.of(reader({ K = ToolNames.KIND.Piece, Total = 3, Left = 2 }), N)
	eq(problem, nil, "problem")
	eq(item.bites, 3, "bites")
	eq(item.left, 2, "left")
	eq(item.vessel, false, "vessel")
	eq(item.gear, false, "gear")
	eq(HotbarItem.icon(item, ICONS), "foodIcon", "icon")
end)

test("a glass is a vessel; empty means none left", function()
	local item = HotbarItem.of(reader({ K = ToolNames.KIND.Glass, Total = 4, Left = 4, IsEmpty = true }), N)
	eq(item.vessel, true, "vessel")
	eq(item.left, 0, "left")
	eq(HotbarItem.icon(item, ICONS), "glassIcon", "icon")
	local cup = HotbarItem.of(reader({ K = ToolNames.KIND.Cup, Total = 2, Left = 1 }), N)
	eq(cup.vessel, true, "a cup is a vessel")
end)

test("a soju or beer bottle: a drink tool, its swigs as segments, no vessel (answers 147, 149)", function()
	local item = HotbarItem.of(reader({ K = ToolNames.KIND.Bottle, Total = 7, Left = 6 }), N)
	eq(item.gear, false, "gear")
	eq(item.vessel, false, "an emptied bottle vanishes: no empty slot")
	eq(item.bites, 7, "swigs")
	eq(item.left, 6, "left")
end)

test("bites left held to 0..bites", function()
	eq(HotbarItem.of(reader({ K = ToolNames.KIND.Side, Total = 2, Left = 9 }), N).left, 2, "over")
	eq(HotbarItem.of(reader({ K = ToolNames.KIND.Side, Total = 2, Left = -1 }), N).left, 0, "under")
end)

test("missing numbers: one segment, none left, and a reason", function()
	local item, problem = HotbarItem.of(reader({ K = ToolNames.KIND.Rice }), N)
	eq(item.bites, 1, "bites")
	eq(item.left, 0, "left")
	assert(problem ~= nil, "a reason")
end)

test("glowsticks: gear in the DANCE tone (44)", function()
	local item, problem = HotbarItem.of(reader({ G = "Dancey" }), N)
	eq(problem, nil, "problem")
	eq(item.gear, true, "gear")
	eq(item.dance, true, "dance")
	eq(HotbarItem.icon(item, ICONS), ICONS.dance, "icon")
	eq(
		HotbarRing.ring({
			Slot = 56,
			Corner = 12,
			SegmentGap = 4,
			LitTransparency = 0,
			RestTransparency = 0.6,
			EatenTransparency = 0.8,
			EmptyScale = 0.5,
			EmptyText = "E",
		}, item, true).tone,
		HotbarRing.TONE.Dance,
		"tone"
	)
end)

test("a work tool: gear in the WORK tone (brief 61)", function()
	local item, problem = HotbarItem.of(reader({ G = ToolNames.GEAR.Work }), N)
	eq(problem, nil, "problem")
	eq(item.gear, true, "gear")
	eq(item.dance, false, "dance")
	eq(item.work, true, "work")
	eq(HotbarItem.icon(item, ICONS), ICONS.work, "icon")
	local sticks = HotbarItem.of(reader({ G = "Dancey" }), N)
	eq(sticks.work, false, "glowsticks are no work tool")
end)

test("seated gear and glowsticks remain distinct without a preview", function()
	local function static(gear: string)
		local item = HotbarItem.of(reader({ G = gear }), N)
		return HotbarItem.icon(item, ICONS, gear, Work.Tool.Shaker)
	end
	local scissors, art = static(ToolNames.GEAR.Scissors)
	eq(scissors, ToolNames.GEAR.Scissors)
	assert(art ~= nil and #art.rings == 2, "two scissor handles")
	eq(static(ToolNames.GEAR.Chopsticks), ICONS.chopsticks)
	local dance, batons = static(N.GearDance)
	eq(dance, ICONS.dance)
	assert(batons ~= nil and batons ~= art, "baton silhouette")
	eq(static("unknown"), ICONS.gear)
end)

test("every work tool has its own static art", function()
	local item = HotbarItem.of(reader({ G = N.GearWork }), N)
	local seen: { [string]: boolean } = {}
	for _, key in Work.ToolOrder do
		local name, art = HotbarItem.icon(item, ICONS, N.GearWork, key)
		assert(name ~= ICONS.work and not seen[name], "missing or duplicate work icon " .. key)
		seen[name] = true
		if name == key then
			assert(art ~= nil, "custom icon " .. name)
		end
	end
	eq(HotbarItem.icon(item, ICONS, N.GearWork, "unknown"), ICONS.work)
end)

test("other gear and a Tool with no attributes: plain gear (16)", function()
	local other = HotbarItem.of(reader({ G = "Torch" }), N)
	eq(other.gear, true, "gear")
	eq(other.dance, false, "dance")
	eq(other.work, false, "work")
	local bare = HotbarItem.of(reader({}), N)
	eq(bare.gear, true, "bare gear")
	local odd = HotbarItem.of(reader({ K = "Water" }), N)
	eq(odd.gear, true, "a kind that is no tool kind")
end)

test("the name: ToolTip, else Name", function()
	eq(HotbarItem.name("Somaek", "Glass"), "Somaek")
	eq(HotbarItem.name("", "Glowsticks"), "Glowsticks")
end)

-- ---------------------------------------------------------------- HotbarRingPath.pieces
local SIZE, CORNER, WIDTH = 56, 12, 2

local function total(pieces: { HotbarRingPath.Piece }): number
	local sum = 0
	for _, p in pieces do
		sum += p.length
	end
	return sum
end

local function inside(pieces: { HotbarRingPath.Piece })
	for i, p in pieces do
		assert(p.x >= 0 and p.x <= SIZE and p.y >= 0 and p.y <= SIZE, "piece " .. i .. " inside the slot")
	end
end

test("the whole ring: straight edges whole, corners in short chords, all inside", function()
	local around = HotbarRing.perimeter(SIZE, CORNER)
	local pieces = HotbarRingPath.pieces(SIZE, CORNER, WIDTH, 0, around)
	inside(pieces)
	local inner = HotbarRing.perimeter(SIZE - WIDTH, CORNER - WIDTH / 2)
	-- chords run a hair short of their arcs
	assert(total(pieces) <= inner + 1e-6 and total(pieces) > inner * 0.99, "the pieces go all the way round")
	for i, p in pieces do
		assert(p.length <= SIZE, "piece " .. i .. " no longer than the slot")
	end
	-- the first piece starts at twelve o'clock running right
	near(pieces[1].rotation, 0, "first piece's rotation")
	near(pieces[1].y, WIDTH / 2, "first piece on the top edge")
end)

test("a segment keeps its share of the way round", function()
	local around = HotbarRing.perimeter(SIZE, CORNER)
	local inner = HotbarRing.perimeter(SIZE - WIDTH, CORNER - WIDTH / 2)
	local pieces = HotbarRingPath.pieces(SIZE, CORNER, WIDTH, around / 4, around / 4)
	inside(pieces)
	assert(math.abs(total(pieces) - inner / 4) < inner * 0.01, "a quarter of the way round")
end)

test("the right edge runs straight down", function()
	local around = HotbarRing.perimeter(SIZE, CORNER)
	local inner = HotbarRing.perimeter(SIZE - WIDTH, CORNER - WIDTH / 2)
	local r = CORNER - WIDTH / 2
	-- the inset path's top right half and corner, then a stretch on the right edge
	local onEdge = ((SIZE - WIDTH) / 2 - r) + r * math.pi / 2 + 1
	local s = onEdge / inner * around
	local pieces = HotbarRingPath.pieces(SIZE, CORNER, WIDTH, s, 10 / inner * around)
	eq(#pieces, 1, "one piece")
	near(pieces[1].rotation, 90, "rotation")
	near(pieces[1].x, SIZE - WIDTH / 2, "x")
	near(pieces[1].length, 10, "length")
end)

test("a corner's chords are no longer than the ring is wide", function()
	local around = HotbarRing.perimeter(SIZE, CORNER)
	local inner = HotbarRing.perimeter(SIZE - WIDTH, CORNER - WIDTH / 2)
	local r = CORNER - WIDTH / 2
	local s = ((SIZE - WIDTH) / 2 - r) / inner * around
	local pieces = HotbarRingPath.pieces(SIZE, CORNER, WIDTH, s, r * math.pi / 2 / inner * around)
	assert(#pieces > 1, "several chords")
	for i, p in pieces do
		assert(p.length <= WIDTH + 1e-6, "chord " .. i .. " short")
	end
end)

test("nothing for an empty span", function()
	eq(#HotbarRingPath.pieces(SIZE, CORNER, WIDTH, 10, 0), 0)
end)

-- ---------------------------------------------------------------- the slot's picture (answer 146)
-- the menu's models, as the client's builder hands them out: one per key it knows
local function menuOf(known: { [string]: string }, asked: { string })
	return function(key: string): string?
		table.insert(asked, key)
		return known[key]
	end
end

test("a portion tool's slot shows the MENU model for its item", function()
	local asked = {}
	eq(HotbarItem.menuPicture(true, "Japchae", menuOf({ Japchae = "japchae plate" }, asked)), "japchae plate")
	eq(asked[1], "Japchae", "asked by the Tool's item key")
end)

test("a whole tool's slot is its own copy: no menu model asked for", function()
	local asked = {}
	eq(HotbarItem.menuPicture(false, "Soju", menuOf({ Soju = "soju glass" }, asked)), nil)
	eq(#asked, 0, "the menu never asked")
end)

test("a portion tool whose item has no menu model (a wrap) keeps its own copy", function()
	eq(HotbarItem.menuPicture(true, "Wrap", menuOf({}, {})), nil)
end)

-- ---------------------------------------------------------------- the slot's picture frame
-- Frames are yaws in degrees round the vertical (stand-ins for CFrames): each equip grips the item wherever the hand
-- is, so its world yaw moves a step per toggle while the copy's world-aligned box stays at 0. The picture's pose is
-- the camera's yaw in the item's frame: the frame's yaw less the item's.
local STEP = 30 -- degrees the hand turns the item per toggle
local TOGGLES = 12

local function poseAfter(toggles: number, handle: boolean): number
	local itemYaw = 0
	local pose = 0
	for i = 0, toggles do
		itemYaw = (i * STEP) % 360
		local frame = HotbarItem.frame(if handle then itemYaw else nil, itemYaw, 0)
		pose = (frame - itemYaw) % 360
	end
	return pose
end

test("toggling a tool any number of times leaves its picture's pose unchanged", function()
	local first = poseAfter(0, false)
	for n = 1, TOGGLES do
		eq(poseAfter(n, false), first, "the pose after " .. n .. " toggles")
	end
end)

test("the frame: the Handle's, else the held copy's pivot, else the box with why", function()
	local f, why = HotbarItem.frame("handle", "held", "box")
	eq(f, "handle")
	eq(why, nil)
	f, why = HotbarItem.frame(nil, "held", "box")
	eq(f, "held")
	eq(why, nil)
	f, why = HotbarItem.frame(nil, nil, "box")
	eq(f, "box")
	assert(why ~= nil, "a box frame says why")
	eq(poseAfter(TOGGLES, true), poseAfter(0, true), "a Handle's frame stays put too")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hotbar_item: " .. table.concat(failed, ", "))
end
