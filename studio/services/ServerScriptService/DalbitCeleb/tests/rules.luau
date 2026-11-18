-- Offline tests for the celebrity visits' rules (phase 6b2): CelebRules' scheduler, staff chips, overlap cap, party
-- composition, formation, table stands, the guards' sidestep and meetings. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitCeleb/tests/rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's), so the expectations don't move when Kit.Celeb is tuned.
local CelebRules = require("../CelebRules")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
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

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- a generator that always draws the given unit value
local function fixed(u: number)
	return {
		NextNumber = function(_, lo, hi)
			local a, b = lo or 0, hi or 1
			return a + (b - a) * u
		end,
		NextInteger = function(_, lo, hi)
			return math.min(hi, lo + math.floor((hi - lo + 1) * u))
		end,
	}
end

-- a generator that draws the given unit values in turn, then repeats the last
local function seq(units: { number })
	local i = 0
	local function nextUnit(): number
		i += 1
		return units[math.min(i, #units)]
	end
	return {
		NextNumber = function(_, lo, hi)
			local a, b = lo or 0, hi or 1
			return a + (b - a) * nextUnit()
		end,
		NextInteger = function(_, lo, hi)
			return math.min(hi, lo + math.floor((hi - lo + 1) * nextUnit()))
		end,
	}
end

local CFG = {
	Stars = {
		solo_a = { name = "A", kind = "actor" },
		solo_b = { name = "B", kind = "chef", kitchenChance = 0.5 },
		solo_c = { name = "C", kind = "dj", guestSet = { tracks = 2, rail = "BAND" } },
		band_x = { name = "X", kind = "idol", group = "BAND" },
		band_y = { name = "Y", kind = "idol", group = "BAND" },
		band_z = { name = "Z", kind = "idol", group = "BAND" },
	},
	Groups = {
		BAND = {
			members = { "band_x", "band_y", "band_z" },
			whole = 0.5,
			few = { 1, 2 },
			entourage = { Guard = { 4, 4 }, Manager = { 2, 2 }, Stylist = { 1, 1 } },
		},
	},
	Entourage = { Guard = { 2, 3 }, Manager = { 1, 1 }, Stylist = { 1, 1 } },
	Guard = "Guard",
	Followers = { "Manager", "Stylist" },
	Vip = { role = "Vip", size = { 1, 2 }, entourage = { Guard = { 1, 2 } } },
	Lobby = { Fan = { 2, 4 }, Photographer = { 1, 1 } },
	PerNight = { [1] = 1, [2] = 1 },
	Window = { 0.1, 0.5 },
	Who = { Star = 2, Vip = 1 },
	Overlap = 3,
	WaitLimit = 100,
	StarZones = { Rooms = 1, Terrace = 1 },
	StarItineraries = { Hwa = 1, ["Hwa>Eclipse"] = 1 },
	VipItineraries = { Hwa = 1, Umbra = 1 },
	Diamond = {
		reach = 3,
		gap = 2,
		row = 3,
		slots = { { "Front" }, { "Front", "Back" }, { "Front", "Left", "Right" }, { "Front", "Left", "Right", "Back" } },
	},
	TableGap = 4,
	MeetReach = 6,
	Sidestep = { reach = 6, step = 1.5, clear = 3 },
	GuestSet = { venue = "Eclipse" },
}

local function count(list: { string }, value: string): number
	local n = 0
	for _, v in list do
		if v == value then
			n += 1
		end
	end
	return n
end

-- ---------------------------------------------------------------- the scheduler
test("rng: the same seed and night draw the same; another night draws otherwise", function()
	local a, b, c = CelebRules.rng(42, 3), CelebRules.rng(42, 3), CelebRules.rng(42, 4)
	local same, differ = true, false
	for _ = 1, 20 do
		local x, y, z = a:NextNumber(), b:NextNumber(), c:NextNumber()
		same = same and x == y
		differ = differ or x ~= z
		truthy(x >= 0 and x < 1, "a unit draw in [0, 1)")
	end
	truthy(same, "same seed and night, same draws")
	truthy(differ, "another night, other draws")
	local r = CelebRules.rng(0, 0)
	for _ = 1, 50 do
		local n = r:NextInteger(2, 4)
		truthy(n >= 2 and n <= 4 and n == math.floor(n), "NextInteger in its range")
	end
end)

test("acts: the solo stars and the groups, never a group's members", function()
	eq(table.concat(CelebRules.acts(CFG), ","), "BAND,solo_a,solo_b,solo_c", "acts")
end)

test("night: once or twice, inside the window, in time order, reproducible, no named act twice", function()
	local counts = {}
	for night = 1, 200 do
		local visits = CelebRules.night(7, night, CFG)
		counts[#visits] = (counts[#visits] or 0) + 1
		local seen, last = {}, -math.huge
		for _, v in visits do
			truthy(v.at >= CFG.Window[1] and v.at <= CFG.Window[2], "inside the window")
			truthy(v.at >= last, "in time order")
			last = v.at
			if v.who.kind == "Star" then
				truthy(not seen[v.who.act], "no named act twice in a night")
				seen[v.who.act] = true
			end
		end
		local again = CelebRules.night(7, night, CFG)
		eq(#again, #visits, "the same night redraws the same count")
		for i, v in visits do
			eq(again[i].at, v.at, "the same time")
			eq(again[i].who.act, v.who.act, "the same act")
		end
	end
	truthy((counts[1] or 0) > 0 and (counts[2] or 0) > 0, "both once and twice occur")
	eq((counts[0] or 0) + (counts[3] or 0), 0, "never none or three")
end)

test("draw: by Who; a busy named act is skipped; all busy falls back to a VIP", function()
	-- Who sorts Star before Vip: a low draw is a Star, a high one a Vip
	local who = CelebRules.draw(CFG, fixed(0.99), {})
	eq(who.kind, "Vip", "a high draw is a VIP")
	eq(who.act, "Vip", "a VIP's act is its role")
	eq(#who.stars, 0, "a VIP has no star")
	who = CelebRules.draw(CFG, fixed(0), { BAND = true })
	eq(who.kind, "Star", "a low draw is a star")
	eq(who.act, "solo_a", "the first free act")
	who = CelebRules.draw(CFG, fixed(0), { BAND = true, solo_a = true, solo_b = true, solo_c = true })
	eq(who.kind, "Vip", "every named act busy")
end)

test("members: the whole group when the draw is under whole, else one or two in line-up order", function()
	local all = CelebRules.members("BAND", CFG, fixed(0.1))
	eq(table.concat(all, ","), "band_x,band_y,band_z", "the whole line-up")
	-- over whole: few = 2 (a high draw), then the members drawn
	local two = CelebRules.members("BAND", CFG, seq({ 0.9, 0.9, 0.9, 0.0 }))
	eq(#two, 2, "two members")
	eq(table.concat(two, ","), "band_x,band_z", "kept in line-up order")
	local one = CelebRules.members("BAND", CFG, seq({ 0.9, 0.0, 0.5 }))
	eq(#one, 1, "one member")
	-- across many draws, both cases happen about half each
	local r, whole = CelebRules.rng(1, 1), 0
	for _ = 1, 400 do
		if #CelebRules.members("BAND", CFG, r) == 3 then
			whole += 1
		end
	end
	truthy(whole > 150 and whole < 250, "about half the visits are the whole group (" .. whole .. "/400)")
end)

-- ---------------------------------------------------------------- the staff chips and the overlap cap
test("press: a star's chip starts it, a second press sends it home", function()
	local chip = { label = "A", star = "solo_a" }
	local r = CelebRules.press(chip, {}, CFG, fixed(0))
	eq(r.action, "Start", "first press")
	eq(r.who.act, "solo_a", "its star")
	eq(table.concat(r.who.stars, ","), "solo_a", "alone")
	local party = { act = "solo_a", stars = { "solo_a" } }
	r = CelebRules.press(chip, { party }, CFG, fixed(0))
	eq(r.action, "Home", "second press")
	eq(r.party, party, "that party")
end)

test("press: the group's chip sends home whichever members are in", function()
	local chip = { label = "BAND", group = "BAND" }
	local party = { act = "BAND", stars = { "band_y" } }
	local r = CelebRules.press(chip, { party }, CFG, fixed(0))
	eq(r.action, "Home", "the group is in")
	eq(r.party, party, "its party")
	r = CelebRules.press(chip, {}, CFG, fixed(0.1))
	eq(r.action, "Start", "not in")
	truthy(r.who.whole, "a low draw brings the whole group")
end)

test("press: at the overlap cap a new visit is refused, but home still works", function()
	local active = { { act = "solo_a", stars = { "solo_a" } }, { act = "Vip", stars = {} }, { act = "BAND", stars = {} } }
	truthy(not CelebRules.canStart(active, CFG), "three in: full")
	truthy(CelebRules.canStart({ active[1], active[2] }, CFG), "two in: room")
	eq(CelebRules.press({ label = "B", star = "solo_b" }, active, CFG, fixed(0)).action, "Full", "a new star")
	eq(CelebRules.press({ label = "RANDOM" }, active, CFG, fixed(0)).action, "Full", "random")
	eq(CelebRules.press({ label = "A", star = "solo_a" }, active, CFG, fixed(0)).action, "Home", "the one in")
end)

test("gaveUp: a visit waiting for a table gives up at WaitLimit, not before; one in or sent home never", function()
	local w = { since = 10 }
	eq(CelebRules.gaveUp(w, 10 + CFG.WaitLimit - 1, CFG), false, "before the limit")
	eq(CelebRules.gaveUp(w, 10 + CFG.WaitLimit, CFG), true, "at the limit")
	eq(CelebRules.gaveUp(w, 10 + CFG.WaitLimit + 50, CFG), true, "after it")
	eq(CelebRules.gaveUp({ since = 0, handle = {} }, 1e6, CFG), false, "brought in")
	eq(CelebRules.gaveUp({ since = 0, home = true }, 1e6, CFG), false, "sent home")
end)

test("canStart: a visit sent home or on its way out holds no slot; one in the house with no leaving() still does", function()
	local function leavingHandle(on: boolean)
		return { leaving = function()
			return on
		end }
	end
	local three = {
		{ act = "solo_a", stars = { "solo_a" }, handle = {} },
		{ act = "Vip", stars = {}, handle = leavingHandle(false) },
		{ act = "BAND", stars = {} },
	}
	truthy(not CelebRules.canStart(three, CFG), "three holding slots: full")
	local sent = table.clone(three)
	sent[3] = { act = "BAND", stars = {}, home = true }
	truthy(CelebRules.canStart(sent, CFG), "one sent home: room")
	local out = table.clone(three)
	out[2] = { act = "Vip", stars = {}, handle = leavingHandle(true) }
	truthy(CelebRules.canStart(out, CFG), "one leaving: room")
	eq(CelebRules.press({ label = "B", star = "solo_b" }, out, CFG, fixed(0)).action, CelebRules.ACTION.Start,
		"a press starts while one is leaving")
	eq(CelebRules.press({ label = "B", star = "solo_b" }, three, CFG, fixed(0)).action, CelebRules.ACTION.Full,
		"and is refused while all three hold theirs")
end)

test("press: RANDOM draws an act not already in, and never sends anyone home", function()
	local active = { { act = "BAND", stars = { "band_x" } } }
	local r = CelebRules.press({ label = "RANDOM" }, active, CFG, fixed(0))
	eq(r.action, "Start", "a start")
	eq(r.who.act, "solo_a", "the first act not in")
end)

test("press: an act sent home and still on its way out starts again (bug 8: a sent-home visit frees its slot)", function()
	local leaving = { act = "BAND", stars = { "band_x", "band_y", "band_z" }, home = true }
	local r = CelebRules.press({ label = "BAND", group = "BAND" }, { leaving }, CFG, fixed(0))
	eq(r.action, CelebRules.ACTION.Start, "its chip starts a new visit, not a second send-home")
	eq(r.who.act, "BAND", "of that act")
	local back = { act = "BAND", stars = { "band_x" } }
	r = CelebRules.press({ label = "BAND", group = "BAND" }, { leaving, back }, CFG, fixed(0))
	eq(r.action, CelebRules.ACTION.Home, "a press with the new visit in sends that one home")
	eq(r.party, back, "the visit in, not the one already leaving")
	r = CelebRules.press({ label = "RANDOM" }, { leaving }, CFG, fixed(0))
	eq(r.who.act, "BAND", "RANDOM may draw an act whose only visit was sent home")
end)

-- ---------------------------------------------------------------- the party
test("party: a star with 2-3 guards, a manager and a stylist; fans and a photographer outside the size", function()
	local who = { kind = "Star", act = "solo_a", stars = { "solo_a" }, whole = false }
	local low = CelebRules.party(who, CFG, fixed(0))
	eq(count(low.entourage, "Guard"), 2, "the fewest guards")
	eq(count(low.entourage, "Manager"), 1, "a manager")
	eq(count(low.entourage, "Stylist"), 1, "a stylist")
	eq(low.entourage[1], "Guard", "guards first")
	eq(count(low.lobby, "Fan"), 2, "the fewest fans")
	eq(count(low.lobby, "Photographer"), 1, "one photographer")
	eq(low.size, 1 + 4, "the star and the entourage count; the lobby does not")
	local high = CelebRules.party(who, CFG, fixed(0.999))
	eq(count(high.entourage, "Guard"), 3, "the most guards")
	eq(count(high.lobby, "Fan"), 4, "the most fans")
	eq(high.size, 1 + 5, "size")
end)

test("party: the whole group brings 4 guards and 2 managers; part of it the usual entourage", function()
	local whole = CelebRules.party({ kind = "Star", act = "BAND", stars = { "band_x", "band_y", "band_z" },
		whole = true }, CFG, fixed(0))
	eq(count(whole.entourage, "Guard"), 4, "four guards")
	eq(count(whole.entourage, "Manager"), 2, "two managers")
	eq(whole.size, 3 + 7, "three members and seven")
	local part = CelebRules.party({ kind = "Star", act = "BAND", stars = { "band_y" }, whole = false }, CFG, fixed(0))
	eq(count(part.entourage, "Guard"), 2, "the usual guards")
	eq(count(part.entourage, "Manager"), 1, "the usual manager")
	eq(part.size, 1 + 4, "size")
end)

test("party: an anonymous VIP or two with a guard or two, no lobby", function()
	local p = CelebRules.party({ kind = "Vip", act = "Vip", stars = {} }, CFG, fixed(0.999))
	eq(p.vips, 2, "two VIPs")
	eq(count(p.entourage, "Guard"), 2, "two guards")
	eq(#p.entourage, 2, "no manager or stylist")
	eq(#p.lobby, 0, "no fans")
	eq(p.size, 4, "size")
end)

test("route: a star's itinerary and table zones; a VIP's anywhere", function()
	local r = CelebRules.route({ kind = "Star", act = "solo_a", stars = { "solo_a" } }, CFG, fixed(0.99))
	eq(table.concat(r.itinerary, ">"), "Hwa>Eclipse", "a high draw goes on to ECLIPSE")
	eq(r.zones, CFG.StarZones, "the star's zones")
	r = CelebRules.route({ kind = "Vip", act = "Vip", stars = {} }, CFG, fixed(0.99))
	eq(table.concat(r.itinerary, ">"), "Umbra", "the VIP's itinerary")
	eq(r.zones, nil, "anywhere")
end)

test("route: a guest set's star goes on to the club on every draw; the others keep their odds", function()
	for _, u in { 0, 0.25, 0.5, 0.75, 0.99 } do
		local r = CelebRules.route({ kind = "Star", act = "solo_c", stars = { "solo_c" } }, CFG, fixed(u))
		eq(table.concat(r.itinerary, ">"), "Hwa>Eclipse", "the DJ at draw " .. u)
		eq(r.zones, CFG.StarZones, "the DJ's table zones at draw " .. u)
	end
	eq(table.concat(CelebRules.route({ kind = "Star", act = "solo_a", stars = { "solo_a" } }, CFG, fixed(0)).itinerary,
		">"), "Hwa", "another star's low draw stays in HWA")
	local mixed = CelebRules.route({ kind = "Star", act = "duo", stars = { "solo_a", "solo_c" } }, CFG, fixed(0))
	eq(table.concat(mixed.itinerary, ">"), "Hwa>Eclipse", "a party with the DJ in it goes on to the club")
end)

-- ---------------------------------------------------------------- the formation and the table
local function pt(p, x: number, y: number, what: string)
	near(p[1], x, what .. " x")
	near(p[2], y, what .. " y")
end

test("formation: a star heading north, four guards on the diamond, followers behind", function()
	local f = CelebRules.formation({ 10, 20 }, { 0, 5 }, 1, 4, 2, CFG)
	pt(f.stars[1], 10, 20, "the star")
	local at = {}
	for _, g in f.guards do
		at[g.slot] = g.at
	end
	pt(at.Front, 10, 23, "front")
	pt(at.Back, 10, 17, "back")
	pt(at.Left, 7, 20, "left (west, heading north)")
	pt(at.Right, 13, 20, "right")
	eq(#f.followers, 2, "two followers")
	-- behind the back point by a gap, side by side
	near(f.followers[1][2], 15, "followers' row")
	near(f.followers[1][1] + f.followers[2][1], 20, "centred")
	near(math.abs(f.followers[1][1] - f.followers[2][1]), 2, "a gap apart")
end)

test("formation: guards take their slots in order (2: front and back; 3: front and the flanks)", function()
	local f = CelebRules.formation({ 0, 0 }, { 1, 0 }, 1, 2, 0, CFG)
	eq(f.guards[1].slot .. "," .. f.guards[2].slot, "Front,Back", "two")
	pt(f.guards[1].at, 3, 0, "front, heading east")
	f = CelebRules.formation({ 0, 0 }, { 1, 0 }, 1, 3, 0, CFG)
	eq(f.guards[1].slot .. "," .. f.guards[2].slot .. "," .. f.guards[3].slot, "Front,Left,Right", "three")
	pt(f.guards[2].at, 0, 3, "left of east is north")
end)

test("formation: a group's diamond opens round its rows", function()
	-- five stars heading north: a row of 3 at y 20, a row of 2 a gap behind
	local f = CelebRules.formation({ 0, 20 }, { 0, 1 }, 5, 4, 0, CFG)
	eq(#f.stars, 5, "five stars")
	local at = {}
	for _, g in f.guards do
		at[g.slot] = g.at
	end
	pt(at.Front, 0, 23, "front of the first row")
	pt(at.Back, 0, 15, "behind the second row")
	pt(at.Left, -5, 19, "outside the widest row, mid-depth")
	pt(at.Right, 5, 19, "right")
	for _, s in f.stars do
		truthy(math.abs(s[1]) < 5 and s[2] > 15 and s[2] < 23, "every star inside the diamond")
	end
end)

test("tableGuards: the ends first, then the long sides, TableGap out, facing out", function()
	-- a table 8 wide (x) by 4 deep: the ends are west and east
	local g = CelebRules.tableGuards({ 0, 0, 8, 4 }, 4, CFG)
	pt(g[1].at, -4, 2, "west end")
	pt(g[1].face, -8, 2, "facing west")
	pt(g[2].at, 12, 2, "east end")
	pt(g[3].at, 4, -4, "south side")
	pt(g[4].at, 4, 8, "north side")
	pt(g[4].face, 4, 12, "facing north")
	-- a deep table: the ends are south and north
	g = CelebRules.tableGuards({ 0, 0, 4, 8 }, 2, CFG)
	pt(g[1].at, 2, -4, "south end")
	pt(g[2].at, 2, 12, "north end")
end)

-- ---------------------------------------------------------------- meetings, the set, the kitchen
test("meeting: a walking star within reach of another star's table toasts once", function()
	local other = { act = "solo_b", table = { 0, 0, 4, 4 } }
	local passer = { act = "solo_a", at = { 9, 2 } }
	local hit, key = CelebRules.meeting(passer, { other }, {}, CFG)
	eq(hit, other, "5 from the table, within 6")
	eq(key, "solo_a|solo_b", "the pair's key")
	eq(CelebRules.toastKey("solo_b", "solo_a"), key, "either order")
	eq((CelebRules.meeting(passer, { other }, { [key] = true }, CFG)), nil, "only once")
	eq((CelebRules.meeting({ act = "solo_a", at = { 11, 2 } }, { other }, {}, CFG)), nil, "7 away: out of reach")
	eq((CelebRules.meeting({ act = "solo_b", at = { 2, 2 } }, { other }, {}, CFG)), nil, "never with itself")
end)

test("guest set: the DJ's set puts the group's members who are in on the rail", function()
	eq(CelebRules.setStar({ "solo_a", "solo_c" }, CFG), "solo_c", "the DJ")
	eq(CelebRules.setStar({ "solo_a" }, CFG), nil, "no DJ")
	local active = {
		{ act = "solo_c", stars = { "solo_c" } },
		{ act = "BAND", stars = { "band_x", "band_z" } },
	}
	eq(table.concat(CelebRules.railMembers("solo_c", active, CFG), ","), "band_x,band_z", "the members in")
	eq(#CelebRules.railMembers("solo_c", { active[1] }, CFG), 0, "the group not in")
	eq(#CelebRules.railMembers("solo_a", active, CFG), 0, "not a set")
end)

test("kitchen visit: only the chef, about half his visits", function()
	eq(CelebRules.kitchenVisit({ "solo_b" }, CFG, fixed(0.2)), "solo_b", "under his chance")
	eq(CelebRules.kitchenVisit({ "solo_b" }, CFG, fixed(0.7)), nil, "over it")
	eq(CelebRules.kitchenVisit({ "solo_a" }, CFG, fixed(0)), nil, "not a chef")
	local r, n = CelebRules.rng(5, 5), 0
	for _ = 1, 400 do
		if CelebRules.kitchenVisit({ "solo_b" }, CFG, r) then
			n += 1
		end
	end
	truthy(n > 150 and n < 250, "about half (" .. n .. "/400)")
end)

-- ---------------------------------------------------------------- the cast, the table's stands, the night's clock
local function lookOf(name: string, garments: { string }?)
	return table.freeze({ name = name, garments = garments and table.freeze(garments) })
end

local LOOKS = {
	STARS = { A = lookOf("StarA"), X = lookOf("StarX"), Y = lookOf("StarY"), Z = lookOf("StarZ") },
	ENTOURAGE = {
		Guard = { lookOf("G1", { "Earpiece" }), lookOf("G2", { "Earpiece" }) },
		Manager = { lookOf("M1", { "Tablet" }) },
		Stylist = { lookOf("S1", { "GarmentBag" }) },
		Fan = { lookOf("F1"), lookOf("F2", { "Hood" }) },
		Photographer = { lookOf("P1", { "Camera" }) },
		Vip = { lookOf("V1"), lookOf("V2") },
	},
}
local CAST_CFG = table.clone(CFG)
CAST_CFG.Stars = {
	solo_a = { name = "A", kind = "actor", look = "A" },
	band_x = { name = "X", kind = "idol", group = "BAND", look = "X" },
	band_y = { name = "Y", kind = "idol", group = "BAND", look = "Y" },
	band_z = { name = "Z", kind = "idol", group = "BAND", look = "Z" },
}
CAST_CFG.Groups = { BAND = table.clone(CFG.Groups.BAND) }
CAST_CFG.Groups.BAND.fanProp = "Lightstick"

local function names(list): string
	local out = {}
	for _, m in list do
		table.insert(out, m.look.name .. (if m.guard then "!" else ""))
	end
	return table.concat(out, " ")
end

test("cast: the star, the followers, then the guards; the star's own look; the seated ones first", function()
	local who = { kind = "Star", act = "solo_a", stars = { "solo_a" }, whole = false }
	local party = { stars = { "solo_a" }, vips = 0, entourage = { "Guard", "Guard", "Guard", "Manager", "Stylist" },
		lobby = { "Fan", "Fan", "Fan", "Photographer" }, size = 6 }
	local c = CelebRules.cast(who, party, LOOKS, CAST_CFG, 6)
	eq(names(c.members), "StarA M1 S1 G1! G2! G1!", "the order, the guards' looks worn in turn")
	eq(c.members[1].star, "solo_a", "the star's id")
	eq(c.members[1].role, "Star", "the star's role")
	eq(c.seated, 3, "the star and the two followers sit")
	eq(names(c.lobby), "F1 F2 F1 P1", "the fans' looks in turn, then the photographer")
	eq(c.lobby[1].look.garments, nil, "a solo star's fans carry nothing")
end)

test("cast: the whole group sits one table at most; its fans carry the lightstick", function()
	local who = { kind = "Star", act = "BAND", stars = { "band_x", "band_y", "band_z" }, whole = true }
	local party = { stars = who.stars, vips = 0, entourage = { "Guard", "Guard", "Guard", "Guard", "Manager", "Manager",
		"Stylist" }, lobby = { "Fan", "Fan", "Photographer" }, size = 10 }
	local c = CelebRules.cast(who, party, LOOKS, CAST_CFG, 5)
	eq(names(c.members), "StarX StarY StarZ M1 M1 S1 G1! G2! G1! G2!", "members")
	eq(c.seated, 5, "three members and two followers at the table; the stylist stands")
	eq(table.concat(c.lobby[1].look.garments, ","), "Lightstick", "a fan with no garments gets the lightstick")
	eq(table.concat(c.lobby[2].look.garments, ","), "Hood,Lightstick", "added to its own")
	eq(LOOKS.ENTOURAGE.Fan[2].garments[2], nil, "the pool's look is left as it was")
	eq(c.lobby[3].look.garments[1], "Camera", "the photographer carries no lightstick")
end)

test("cast: a whole group with sitRoles seats its members and those roles; the stylist stands", function()
	local cfg = table.clone(CAST_CFG)
	cfg.Groups = { BAND = table.clone(CAST_CFG.Groups.BAND) }
	cfg.Groups.BAND.sitRoles = { Manager = true }
	local who = { kind = "Star", act = "BAND", stars = { "band_x", "band_y", "band_z" }, whole = true }
	local party = { stars = who.stars, vips = 0, entourage = { "Guard", "Guard", "Manager", "Manager", "Stylist" },
		lobby = {}, size = 8 }
	local c = CelebRules.cast(who, party, LOOKS, cfg, 4)
	eq(c.seated, 5, "three members and two managers sit, past one table's 4")
	eq(c.members[6].role, "Stylist", "the stylist comes after them")
	who.whole = false
	who.stars = { "band_x" }
	party.stars = who.stars
	eq(CelebRules.cast(who, party, LOOKS, cfg, 4).seated, 4, "a few members: one table at most")
end)

-- ---------------------------------------------------------------- the guards' sidestep
test("sidestep: towards the player's line to the star, a step at most, never nearer the player than clear", function()
	-- a guard at (4, 0) beside a star at (0, 0); a player coming from the south at (2, -5)
	local at = CelebRules.sidestep({ 4, 0 }, { 0, 0 }, { 2, -5 }, CFG)
	truthy(at, "a step")
	local function d(a, b)
		return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
	end
	truthy(d(at, { 4, 0 }) <= CFG.Sidestep.step + 1e-9, "at most a step")
	truthy(at[1] < 4, "towards the line")
	truthy(d(at, { 2, -5 }) >= CFG.Sidestep.clear - 1e-9, "clear of the player")
	eq(CelebRules.sidestep({ 4, 0 }, { 0, 0 }, { 20, -20 }, CFG), nil, "out of reach: no step")
	-- the player right at the guard's elbow: any step would crowd them
	eq(CelebRules.sidestep({ 4, 0 }, { 0, 0 }, { 3, -0.5 }, CFG), nil, "too close: no step")
end)

test("backOff: straight away from where the fans look, nil with no direction or no step", function()
	-- a fan at (3, 4) looking at (0, 0): 5 away, so 5 more along the same line lands at (6, 8)
	local at = CelebRules.backOff({ 3, 4 }, { 0, 0 }, 5)
	truthy(at, "a point")
	truthy(math.abs(at[1] - 6) < 1e-9 and math.abs(at[2] - 8) < 1e-9, "6, 8")
	eq(CelebRules.backOff({ 1, 1 }, { 1, 1 }, 2), nil, "standing on the face point: no direction")
	eq(CelebRules.backOff({ 3, 4 }, { 0, 0 }, 0), nil, "no distance: no step")
end)

test("cast: an anonymous VIP party, its VIPs in the VIP looks, no lobby", function()
	local who = { kind = "Vip", act = "Vip", stars = {} }
	local party = { stars = {}, vips = 2, entourage = { "Guard" }, lobby = {}, size = 3 }
	local c = CelebRules.cast(who, party, LOOKS, CAST_CFG, 6)
	eq(names(c.members), "V1 V2 G1!", "members")
	eq(c.members[1].star, nil, "no star id")
	eq(c.seated, 2, "the VIPs sit")
	eq(#c.lobby, 0, "no lobby")
end)

test("tableRect: the seats' box inset to the top; seats closer than the inset meet at the middle line", function()
	-- a six-seat table: three seats each long side, 2 apart, the rows 6 apart
	local rect = CelebRules.tableRect({ { 0, 0 }, { 2, 0 }, { 4, 0 }, { 0, 6 }, { 2, 6 }, { 4, 6 } }, 1.5)
	eq(table.concat(rect, ","), "1.5,1.5,2.5,4.5", "inset 1.5 each side")
	rect = CelebRules.tableRect({ { 0, 0 }, { 2, 0 }, { 0, 6 }, { 2, 6 } }, 1.5)
	eq(table.concat(rect, ","), "1,1.5,1,4.5", "two seats a side 2 apart: the middle line across")
end)

test("tableStands: the guards on tableGuards' posts; the seatless followers beyond the first end, facing in", function()
	local s = CelebRules.tableStands({ 0, 0, 8, 4 }, 2, 2, CFG)
	eq(#s.guards, 2, "two guards")
	pt(s.guards[1].at, -4, 2, "the first guard at the west end")
	eq(#s.extras, 2, "two extras")
	-- the west end's post a reach further out (x -7), the row across it (y), CFG.Diamond.gap apart
	pt(s.extras[1].at, -7, 3, "the first extra")
	pt(s.extras[2].at, -7, 1, "the second extra")
	pt(s.extras[1].face, 4, 2, "facing the table's middle")
	eq(#CelebRules.tableStands({ 0, 0, 8, 4 }, 3, 0, CFG).extras, 0, "none without extras")
end)

test("due: each visit once its time in the night has come, never twice", function()
	local plan = { { at = 0.1, who = "a" }, { at = 0.4, who = "b" } }
	local fired = {}
	eq(#CelebRules.due(plan, 0.05, fired), 0, "too early")
	eq(table.concat(CelebRules.due(plan, 0.5, fired), ","), "1,2", "both due, in order")
	fired[1] = true
	eq(table.concat(CelebRules.due(plan, 0.5, fired), ","), "2", "the fired one is not again")
end)

test("fires: CardGranted on the session's first card only, never on a restore", function()
	eq(CelebRules.fires(false, nil), true, "first card")
	eq(CelebRules.fires(true, nil), false, "already had")
	eq(CelebRules.fires(false, { restore = true }), false, "a restore")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
