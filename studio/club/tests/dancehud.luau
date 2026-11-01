--!strict
-- Offline tests for the DANCE HUD's pure modules: DanceHudNames (studio/club/client/DanceHudNames.luau: its attribute
-- names against the real Kit), DanceHudLayout (the geometry) and DanceHudRules (the rules). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/dancehud.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim (beside this test) loads Kit behind those stubs.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The geometry's
-- answers are hand-worked from the test's own numbers, not Kit's, so a Kit tune doesn't move them.
-- Not covered: the runtime modules (DanceHudConfig, DanceHudWidgets, DanceHudSlider, DanceHudView, DanceHudDance,
-- DanceHudLook) and DanceHud's wiring, which need the place.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local N = require("../client/DanceHudNames")
local Layout = require("../client/DanceHudLayout")
local Rules = require("../client/DanceHudRules")

-- a names table of DanceHudNames: each name keyed by itself
type NameTable = { [string]: string }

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

local function eq(a: any, b: any, what: string)
	assert(a == b, what .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
end

local function near(a: number, b: number, what: string)
	assert(math.abs(a - b) < 1e-9, what .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
end

-- every name keyed by itself and present in the Kit table that owns it
local function owned(names: any, owner: { [string]: any }, ownerName: string)
	assert(table.isfrozen(names), ownerName .. "'s names are frozen")
	for key, name in names do
		eq(name, key, ownerName .. " name " .. key)
		assert(owner[name] ~= nil, ownerName .. " has no " .. name)
	end
end

test("names: Config are Kit.ClubLife.Client's keys", function()
	owned(N.Config, Kit.ClubLife.Client, "Kit.ClubLife.Client")
end)

test("names: Geometry are ClubLife.server's own, not Kit's", function()
	for key, name in (N.Geometry :: NameTable) do
		eq(name, key, "Geometry name " .. key)
		eq(Kit.ClubLife.Client[name], nil, "Kit.ClubLife.Client's " .. name)
	end
end)

test("names: Display are Kit.Display's keys", function()
	owned(N.Display, Kit.Display, "Kit.Display")
end)

test("names: Emotes are Kit.Emotes' keys", function()
	owned(N.Emotes, Kit.Emotes, "Kit.Emotes")
end)

test("names: HudText's roles and ring roles are Kit.Display's", function()
	local roles = string.split(Kit.Display.TextRoles, ",")
	for _, role in (N.Role :: NameTable) do
		assert(table.find(roles, role) ~= nil, "Kit.Display.TextRoles has no " .. role)
	end
	local rings = string.split(Kit.Display.RingRoles, ",")
	for _, role in (N.Ring :: NameTable) do
		assert(table.find(rings, role) ~= nil, "Kit.Display.RingRoles has no " .. role)
	end
	for _, size in (N.Size :: NameTable) do
		assert(Kit.Display[size .. "TextSize"] ~= nil, "Kit.Display has no " .. size .. "TextSize")
	end
end)

test("names: every table is frozen", function()
	assert(table.isfrozen(N), "DanceHudNames is frozen")
	for key: string, value: NameTable | string in pairs(N) do
		if type(value) == "table" then
			assert(table.isfrozen(value), key .. " is frozen")
		end
	end
end)

local club = {
	clubMin = Layout.point(0, 0, 0),
	clubMax = Layout.point(10, 5, 10),
	vestMin = Layout.point(0, 0, 0),
	vestMax = Layout.point(2, 5, 2),
}

test("layout: inBox includes its edges", function()
	eq(Layout.inBox(10, 5, 10, club.clubMin, club.clubMax), true, "the far corner")
	eq(Layout.inBox(0, 0, 0, club.clubMin, club.clubMax), true, "the near corner")
	eq(Layout.inBox(10.1, 5, 10, club.clubMin, club.clubMax), false, "just past X")
	eq(Layout.inBox(5, -0.1, 5, club.clubMin, club.clubMax), false, "just under Y")
end)

test("layout: inClub leaves out the vestibule", function()
	eq(Layout.inClub(5, 1, 5, club), true, "the floor")
	eq(Layout.inClub(1, 1, 1, club), false, "the vestibule")
	eq(Layout.inClub(11, 1, 5, club), false, "outside")
end)

test("layout: chipWidth keeps the widest name when the tabs fit", function()
	-- 3 tabs of 40 and 2 gaps of 4 = 128; 2 columns, 1 gap of 4: (128 - 4) / 2 = 62, up to the unit 4: 64
	eq(Layout.chipWidth(80, 40, 3, 2, 4, 4), 80, "the names' width")
end)

test("layout: chipWidth widens for the tab row, rounded up to the unit", function()
	eq(Layout.chipWidth(40, 40, 3, 2, 4, 4), 64, "the tab row's width")
	-- (3 * 50 + 2 * 4 - 4) / 2 = 77, up to the unit 4: 80
	eq(Layout.chipWidth(40, 50, 3, 2, 4, 4), 80, "rounded up")
end)

test("layout: content and tab widths", function()
	eq(Layout.contentWidth(64, 2, 4), 132, "two chips and a gap")
	eq(Layout.tabWidth(132, 3, 4), 124 / 3, "three tabs across")
end)

test("layout: scale clamps", function()
	eq(Layout.scale(540, 1080, 0.75, 1.5), 0.75, "the floor")
	eq(Layout.scale(2160, 1080, 0.75, 1.5), 1.5, "the ceiling")
	eq(Layout.scale(1080, 1080, 0.75, 1.5), 1, "the reference")
end)

test("layout: bodyHeight is the content or the room under the head", function()
	-- room: 600 - 2 * (10 + 1) = 578; under a head of 200: 378
	eq(Layout.bodyHeight(600, 10, 1, 200, 100, 8), 108, "the content and its padding")
	eq(Layout.bodyHeight(600, 10, 1, 200, 500, 8), 378, "the room")
	eq(Layout.bodyHeight(600, 10, 1, 700, 500, 8), 0, "no room")
end)

test("layout: panelRise keeps the panel inside the margins", function()
	-- reach: 600 / 2 - 10 - 400 / 2 = 90
	eq(Layout.panelRise(600, 10, 400, 50), 50, "inside")
	eq(Layout.panelRise(600, 10, 400, 200), 90, "above")
	eq(Layout.panelRise(600, 10, 400, -200), -90, "below")
	eq(Layout.panelRise(600, 10, 700, 50), 0, "taller than the screen: centred")
end)

test("layout: fraction clamps along the rail", function()
	eq(Layout.fraction(150, 100, 200), 0.25, "a quarter")
	eq(Layout.fraction(50, 100, 200), 0, "before the rail")
	eq(Layout.fraction(400, 100, 200), 1, "past the rail")
	eq(Layout.fraction(100.5, 100, 0), 0.5, "a rail with no width counts as 1 wide")
end)

test("layout: valueAt snaps to the step within min..max", function()
	near(Layout.valueAt(0.5, 0, 2, nil), 1, "smooth")
	near(Layout.valueAt(0.3, 0, 2, 0.25), 0.5, "0.6 snaps to 0.5")
	near(Layout.valueAt(0.33, 0, 2, 0.25), 0.75, "0.66 snaps to 0.75")
	near(Layout.valueAt(1, 0, 2, 0.75), 2, "the last step past max clamps")
	near(Layout.fractionOf(1.5, 0.5, 2.5), 0.5, "fractionOf")
end)

local roles = { Primary = "P", Secondary = "S", Disabled = "D" }
local alphas = { hairline = 0.4, disabled = 0.7, activeFill = 0.6 }

test("rules: pillLook's three looks", function()
	local active = Rules.pillLook(true, true, roles, alphas)
	eq(active.lit, true, "active lit")
	eq(active.ringAlpha, 0, "active ring")
	eq(active.fillAlpha, 0.6, "active fill")
	eq(active.role, "P", "active role")
	local rest = Rules.pillLook(false, true, roles, alphas)
	eq(rest.lit, false, "rest lit")
	eq(rest.ringAlpha, 0.4, "rest ring")
	eq(rest.fillAlpha, 1, "rest fill")
	eq(rest.role, "S", "rest role")
	local off = Rules.pillLook(false, false, roles, alphas)
	eq(off.ringAlpha, 0.7, "unavailable ring")
	eq(off.role, "D", "unavailable role")
	eq(Rules.pillLook(true, false, roles, alphas).role, "D", "unavailable wins over active")
end)

local function slice(name: string, fields: { [string]: any }?): Rules.Slice
	local s: any = { name = name, dance = false, loop = true }
	for k, v in fields or {} do
		s[k] = v
	end
	return s
end

local solo = slice("Solo", { key = "Solo", id = 1, dance = true })
local other = slice("Other", { key = "Other", id = 2, dance = true })
local pair = slice("Pair", { key = "PairA", id = 3, pair = "PairB", pairId = 4, dance = true })
local default = slice("Dance", { emote = "dance" })
local shop = slice("Shop", { key = "Shop", id = 5, dance = true, item = "shop1", price = 300 })

test("rules: randomPool is every solo anim dance", function()
	local pool = Rules.randomPool({ solo, pair, default, shop, other })
	eq(#pool, 3, "three solo anim dances")
	eq(pool[1], solo, "first")
	eq(pool[2], shop, "second")
	eq(pool[3], other, "third")
end)

test("rules: choices and others", function()
	local pool = { solo, shop, other }
	local choices = Rules.choices(pool, function(s: Rules.Slice): boolean
		return s.item == nil
	end)
	eq(#choices, 2, "the shop dance left out")
	local rest = Rules.others(choices, solo)
	eq(#rest, 1, "the playing one left out")
	eq(rest[1], other, "the other")
	eq(#Rules.others(choices, nil), 2, "nothing playing")
end)

test("rules: tabOf finds the playing dance's tab", function()
	local tabs = {
		{ group = { key = "A", name = "A" }, slices = { solo, default } },
		{ group = { key = "B", name = "B" }, slices = { pair } },
	}
	eq(Rules.tabOf(tabs, pair), 2, "the pair's tab")
	eq(Rules.tabOf(tabs, default), 1, "the default's tab")
	eq(Rules.tabOf(tabs, nil), nil, "nothing playing")
	eq(Rules.tabOf(tabs, other), nil, "on no tab")
end)

test("rules: nameOf", function()
	eq(Rules.nameOf(pair, true), "PairB", "the partner half")
	eq(Rules.nameOf(pair, false), "PairA", "the first half")
	eq(Rules.nameOf(default, false), "dance", "a default dance's emote")
end)

test("rules: isActive and breathAlpha", function()
	eq(Rules.isActive(false, false, false), false, "at rest")
	eq(Rules.isActive(true, false, false), true, "panel open")
	eq(Rules.isActive(false, true, false), true, "dancing")
	eq(Rules.isActive(false, false, true), true, "sticks on")
	near(Rules.breathAlpha(0.4, 0), 0.6, "no swell: GlowMin of full")
	near(Rules.breathAlpha(0.4, 1), 0, "full swell: full")
	eq(Rules.breathAlpha(nil, 0.5), 0, "no rig: full")
	eq(Rules.breathAlpha(0.4, nil), 0, "no swell yet: full")
end)

test("rules: showThrow and throwReady", function()
	eq(Rules.showThrow(true, true), true, "in the club with sticks")
	eq(Rules.showThrow(true, false), false, "no sticks")
	eq(Rules.showThrow(false, true), false, "outside the club")
	eq(Rules.throwReady(nil, 5, 3), true, "never pressed")
	eq(Rules.throwReady(10, 12, 3), false, "inside the gap")
	eq(Rules.throwReady(10, 13, 3), true, "at the gap")
	eq(Rules.throwReady(10, 11, nil), true, "no gap published")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
