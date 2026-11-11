-- Offline tests for the catalogue on show (phase 6c1; 6c-design decision 27): the pure module
-- studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau on the real catalogue (studio/build/Catalogue.luau)
-- and Kit.Profile.Display as published. Plan.luau and Kit.luau are passed in as source text and loaded in a shim
-- environment (as tests/profile.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitProfile/tests/display.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The featured items
-- are checked over a window of days from DAY0 (profile.luau's T0 day), so every property holds on each of those days.
local DisplayRules = require("../DisplayRules")
local Catalogue = require("../../../../build/Catalogue")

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
local D = Kit.Profile.Display

-- ---------------------------------------------------------------- harness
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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local DAY0 = 20000 -- the first day of the window (profile.luau's T0)
local DAYS = 1000  -- days in the window: about three years of nights
local COUNT = D.Featured

-- the slots with parts by kind, worked from Catalogue.PartSlots
local WEAR = { PIN = true, NECK = true, HEAD = true, FACE = true, POCKET = true, HAND = true }
local FLAIR = { CHOPSTICKS = true, CUP = true, TONGS = true, PLATE = true }

-- ---------------------------------------------------------------- the boutique's lists
test("slots: the ten slots with parts, in Catalogue.Slots' order", function()
	local s = DisplayRules.slots(Catalogue)
	eq(table.concat(s, ","), "CHOPSTICKS,CUP,TONGS,PLATE,PIN,NECK,HEAD,FACE,POCKET,HAND", "slots")
end)

test("slotItems: a slot's sold items in the catalogue's order", function()
	eq(table.concat(DisplayRules.slotItems("CUP", Catalogue), ","), "cup_brass_soju,cup_onggi_shot,"
		.. "cup_smoke_glass_soju,cup_celadon_makgeolli,cup_crystal_tumbler,cup_gold_rim_coupe", "CUP")
	eq(table.concat(DisplayRules.slotItems("PLATE", Catalogue), ","), "plate_black_stoneware,plate_celadon,"
		.. "plate_bangjja_brass", "PLATE")
	eq(table.concat(DisplayRules.slotItems("POCKET", Catalogue), ","), "pocket_umbra_square,pocket_norigae_charm",
		"POCKET")
	eq(#DisplayRules.slotItems("HEAD", Catalogue), 6, "HEAD's count")
	eq(#DisplayRules.slotItems("NOSUCH", Catalogue), 0, "an unknown slot")
end)

test("boutiqueItems: slotItems less the items the boutique leaves out", function()
	eq(table.concat(DisplayRules.boutiqueItems("POCKET", Catalogue), ","), "pocket_umbra_square", "POCKET")
	eq(#DisplayRules.boutiqueItems("HEAD", Catalogue), #DisplayRules.slotItems("HEAD", Catalogue) - 1, "HEAD")
	eq(#DisplayRules.boutiqueItems("NOSUCH", Catalogue), 0, "an unknown slot")
	eq(Catalogue.inBoutique(Catalogue.Items.pocket_norigae_charm), false, "left out")
	eq(Catalogue.inBoutique(Catalogue.Items.pocket_umbra_square), true, "kept")
	eq(Catalogue.inBoutique(nil), false, "no item")
end)

test("slotItems: every item of every part slot, each sold, each in its slot, none twice", function()
	local seen, total = {}, 0
	for _, slot in DisplayRules.slots(Catalogue) do
		local last = 0
		for _, id in DisplayRules.slotItems(slot, Catalogue) do
			local item = Catalogue.Items[id]
			truthy(item and item.price, id .. ": sold")
			eq(item.slot, slot, id .. "'s slot")
			truthy(item.order > last, id .. ": in the catalogue's order")
			truthy(not seen[id], id .. ": listed once")
			last = item.order
			seen[id] = true
			total += 1
		end
	end
	local expected = 0
	for _, item in Catalogue.List do
		if Catalogue.PartSlots[item.slot] and item.price then
			expected += 1
		end
	end
	eq(total, expected, "items listed")
end)

-- ---------------------------------------------------------------- the vitrine's featured items
local function setOf(list)
	local s = {}
	for _, id in list do
		s[id] = true
	end
	return s
end

test("featured: Featured distinct sold wearables and flair on every day of the window", function()
	for day = DAY0, DAY0 + DAYS - 1 do
		local f = DisplayRules.featured(day, Catalogue, COUNT)
		eq(#f, COUNT, "day " .. day .. "'s count")
		local seen = {}
		for _, id in f do
			local item = Catalogue.Items[id]
			truthy(item and item.price, "day " .. day .. ": " .. tostring(id) .. " is sold")
			truthy(WEAR[item.slot] or FLAIR[item.slot], "day " .. day .. ": " .. id .. " is a wearable or flair")
			truthy(not seen[id], "day " .. day .. ": " .. id .. " twice")
			seen[id] = true
		end
	end
end)

test("featured: the same day gives the same items, in the same order", function()
	for day = DAY0, DAY0 + 20 do
		eq(table.concat(DisplayRules.featured(day, Catalogue, COUNT), ","),
			table.concat(DisplayRules.featured(day, Catalogue, COUNT), ","), "day " .. day)
	end
end)

test("featured: each day's six differ from the day before's", function()
	local before = setOf(DisplayRules.featured(DAY0 - 1, Catalogue, COUNT))
	for day = DAY0, DAY0 + DAYS - 1 do
		local f = DisplayRules.featured(day, Catalogue, COUNT)
		local new = false
		for _, id in f do
			if not before[id] then
				new = true
			end
		end
		truthy(new, "day " .. day .. ": the same six as the day before")
		before = setOf(f)
	end
end)

-- whether the day's month has an item new in it (the vitrine then leads with those, so its kinds need not alternate)
local function monthHasNew(day)
	local key = DisplayRules.monthKey(day)
	for _, item in Catalogue.List do
		if Catalogue.isNew(item, key) then
			return true
		end
	end
	return false
end

test("monthKey: the UTC month of a day number", function()
	eq(DisplayRules.monthKey(0), "1970-01", "the epoch")
	eq(DisplayRules.monthKey(30), "1970-01", "31 January 1970")
	eq(DisplayRules.monthKey(31), "1970-02", "1 February 1970")
	eq(DisplayRules.monthKey(11016), "2000-02", "29 February 2000")
	eq(DisplayRules.monthKey(11017), "2000-03", "1 March 2000")
	eq(DisplayRules.monthKey(20758), "2026-11", "1 November 2026")
	eq(DisplayRules.monthKey(20757), "2026-10", "31 October 2026")
	eq(DisplayRules.monthKey(20787), "2026-11", "30 November 2026")
	eq(DisplayRules.monthKey(20788), "2026-12", "1 December 2026")
end)

test("featured: the month's new items first, one a slot, the rest the day's picks", function()
	local found = 0
	for day = DAY0, DAY0 + DAYS - 1 do
		local key = DisplayRules.monthKey(day)
		local f = DisplayRules.featured(day, Catalogue, COUNT)
		local news = {}
		for _, item in Catalogue.List do
			if Catalogue.isNew(item, key) and Catalogue.PartSlots[item.slot] and item.price then
				table.insert(news, item.id)
			end
		end
		for i, id in news do
			eq(f[i], id, "day " .. day .. "'s new item " .. i .. " first")
			found += 1
		end
		for i = #news + 1, #f do
			truthy(not Catalogue.isNew(Catalogue.Items[f[i]], key), "day " .. day .. ": a new item past the first")
		end
	end
	truthy(found > 0, "a month in the window has new items")
end)

test("featured: one item a slot, three wearables and three flair, alternating", function()
	for day = DAY0, DAY0 + DAYS - 1 do
		local f = DisplayRules.featured(day, Catalogue, COUNT)
		if monthHasNew(day) then
			continue
		end
		local slots, wear = {}, 0
		for i, id in f do
			local slot = Catalogue.Items[id].slot
			truthy(not slots[slot], "day " .. day .. ": two from " .. slot)
			slots[slot] = true
			wear += if WEAR[slot] then 1 else 0
			if i > 1 then
				local prev = Catalogue.Items[f[i - 1]].slot
				truthy((WEAR[slot] == nil) ~= (WEAR[prev] == nil), "day " .. day .. ": two of a kind side by side")
			end
		end
		eq(wear, COUNT / 2, "day " .. day .. "'s wearables")
	end
end)

test("featured: the window shows every sold wearable and flair item, and every slot", function()
	local seen, slots = {}, {}
	for day = DAY0, DAY0 + DAYS - 1 do
		for _, id in DisplayRules.featured(day, Catalogue, COUNT) do
			seen[id] = true
			slots[Catalogue.Items[id].slot] = true
		end
	end
	for _, slot in DisplayRules.slots(Catalogue) do
		truthy(slots[slot], slot .. " never shown")
		for _, id in DisplayRules.slotItems(slot, Catalogue) do
			truthy(seen[id], id .. " never shown")
		end
	end
end)

test("featured: past one a slot, each slot's next items; never more than the sold items", function()
	local slots = #DisplayRules.slots(Catalogue)
	local f = DisplayRules.featured(DAY0, Catalogue, slots + 3)
	eq(#f, slots + 3, "a count over the slots")
	local seen = {}
	for _, id in f do
		truthy(not seen[id], id .. " twice")
		seen[id] = true
	end
	-- the first round is one a slot, the same as the plain count's
	local first = DisplayRules.featured(DAY0, Catalogue, slots)
	for i, id in first do
		eq(f[i], id, "the first round's " .. i)
	end
	local all = 0
	for _, slot in DisplayRules.slots(Catalogue) do
		all += #DisplayRules.slotItems(slot, Catalogue)
	end
	eq(#DisplayRules.featured(DAY0, Catalogue, all + 10), all, "every sold item, and no more")
	eq(#DisplayRules.featured(0, Catalogue, COUNT), COUNT, "day 0")
end)

-- ---------------------------------------------------------------- an item fitted to its anchor's room
local function v(x, y, z)
	return { X = x, Y = y, Z = z }
end
local ROOM = v(1.5, 2.6, 0.9) -- a boutique wall vitrine's room per anchor (Shops' boutique)
local function near(a, b, what)
	if math.abs(a - b) > 1e-9 then
		error(string.format("%s: expected %.6f, got %.6f", what, b, a), 2)
	end
end

test("fit: a small item scales up to fill its room, at most MaxScale", function()
	local most = D.MaxScale
	-- 1 x 1 x 0.8 centred: its depth against the room's 0.9 sets the scale, over life size
	near(DisplayRules.fit(v(-0.5, 0, -0.4), v(0.5, 1, 0.4), ROOM, most), 0.9 / 0.8, "within, scaled up")
	eq(DisplayRules.fit(v(-0.1, 0, -0.1), v(0.1, 0.2, 0.1), ROOM, most), most, "a pin, far within: MaxScale")
	eq(DisplayRules.fit(v(-0.75, 0, -0.45), v(0.75, 2.6, 0.45), ROOM, most), 1, "exactly the room")
	eq(DisplayRules.fit(v(-0.1, 0, -0.1), v(0.1, 0.2, 0.1), ROOM, 1), 1, "most 1: life size at most")
end)

test("fit: the tightest axis sets the scale", function()
	local most = D.MaxScale
	-- the black cap: 1.27 wide, 0.45 high, 1.67 deep, centred: its depth against the room's 0.9
	near(DisplayRules.fit(v(-0.635, 0, -0.835), v(0.635, 0.45, 0.835), ROOM, most), 0.9 / 1.67, "depth")
	-- the umbrella standing 2.15 high in a room 1.075 high: half
	near(DisplayRules.fit(v(-0.065, 0, -0.13), v(0.065, 2.15, 0.13), v(1.5, 1.075, 0.9), most), 0.5, "height")
	-- off the anchor's centre: its far side 1.0 from it needs 2.0 across of the room's 1.5
	near(DisplayRules.fit(v(-0.2, 0, -0.1), v(1.0, 0.5, 0.1), ROOM, most), 0.75, "across, off centre")
	-- a flat item (no depth) is judged on the other axes alone
	near(DisplayRules.fit(v(-1.5, 0, 0), v(1.5, 0.1, 0), ROOM, most), 0.5, "flat")
end)

test("fit: scaled about the anchor, every life-size wearable on show fits a boutique room", function()
	-- the scale the cases need from the largest display sizes (tests/parts.luau's builds, rounded up): HEAD, NECK, FACE
	-- and HAND's widest and deepest, each centred
	for _, size in { v(1.55, 1.29, 1.80), v(1.33, 0.86, 1.45), v(1.30, 1.54, 0.75), v(0.21, 2.17, 1.35) } do
		local lo, hi = v(-size.X / 2, 0, -size.Z / 2), v(size.X / 2, size.Y, size.Z / 2)
		local f = DisplayRules.fit(lo, hi, ROOM, D.MaxScale)
		truthy(f > 0 and f <= D.MaxScale, "a scale within 0 .. MaxScale")
		truthy(size.X * f <= ROOM.X + 1e-9 and size.Y * f <= ROOM.Y + 1e-9 and size.Z * f <= ROOM.Z + 1e-9,
			"fits once scaled")
	end
end)

-- ---------------------------------------------------------------- Kit.Profile.Display
test("Kit.Profile.Display: the vitrine's count, places, names and the rig", function()
	eq(D.Featured, 6, "Featured (decision 27: six)")
	truthy(D.Featured <= #DisplayRules.slots(Catalogue), "Featured within the slots: one item a slot")
	truthy(D.Places.Boutique and D.Places.Lift and D.Places.Boutique ~= D.Places.Lift, "two places")
	truthy(D.AnchorTag ~= D.PromptTag, "the anchors' and the prompts' tags apart")
	truthy(string.find(string.format(D.Model, "DisplayAnchor1"), "DisplayAnchor1", 1, true), "Model names the anchor")
	truthy(D.DayCheck > 0 and D.DayCheck < Kit.Profile.DaySeconds, "DayCheck within a day")
	truthy(type(D.RoomAttribute) == "string" and D.RoomAttribute ~= D.ItemAttribute, "the room's attribute")
	truthy(D.MaxScale >= 1, "MaxScale: never below life size")
	truthy(D.Fill > 0 and D.Fill <= 1, "Fill: a share of the room")
	truthy(type(D.FeaturedText) == "string" and D.FeaturedText == string.upper(D.FeaturedText), "FeaturedText upper case")
	eq(Kit.MoonPanel.ShopPromptTag, D.PromptTag, "the panel's copy of the tag")
	eq(Kit.MoonPanel.ShopPromptItemAttribute, D.ItemAttribute, "the panel's copy of the Item attribute")
	-- every rig part a wearable takes its unit from
	for slot, d in Catalogue.PartSlots do
		if d.on then
			truthy(D.Rig[d.on], slot .. ": the rig has no " .. d.on)
		end
	end
	for id, spec in Catalogue.Parts do
		if type(spec.unit) == "table" then
			truthy(D.Rig[spec.unit[1]], id .. ": the rig has no " .. spec.unit[1])
		end
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
