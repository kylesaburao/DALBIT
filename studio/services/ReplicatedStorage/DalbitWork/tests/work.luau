-- Offline tests for the shift rules (WorkRules) and WorkConfig against the roster and the menu (6c-design.md decisions 1-15). Plan.luau and Kit.luau are loaded in a shim
-- environment (as the profile tests'); WorkConfig.build derives the config from them. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitWork/tests/work.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expected numbers
-- are worked by hand from the config's values as the tests read them.
local WorkRules = require("../WorkRules")
local JobRules = require("../JobRules")
local DeckRules = require("../DeckRules")
local WorkConfig = require("../WorkConfig")
local WorkNames = require("../WorkNames")
local MenuData = require("../../DalbitFood/MenuData")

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
local Plan = modules.Plan
local Kit = load(kitSrc, "Kit")
local W = WorkConfig.build(Kit, Plan)
local N, F = Kit.Npc, Kit.Food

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

local function chipOf(chips, id)
	for _, c in chips do
		if c.id == id then
			return c
		end
	end
	return nil
end

local menu = {}
for _, item in MenuData.items do
	menu[item.key] = item.class
end

-- ---------------------------------------------------------------- WorkConfig against the roster and the menu
test("every roster entry stands in one chip, and every chip name is a roster entry", function()
	local seen = {}
	for _, chip in W.Chips do
		for _, name in chip.names or {} do
			assert(not seen[name], name .. " in two chips")
			seen[name] = chip.id
		end
	end
	for _, e in N.Staff do
		assert(seen[e.name], "roster entry " .. e.name .. " in no chip")
	end
	for name, chip in seen do
		assert(WorkRules.entry(N.Staff, name), chip .. ": " .. name .. " is no roster entry")
	end
end)

test("chips: every chip is kept, its roles come from the roster", function()
	local chips = WorkRules.chips(W, N.Staff)
	eq(#chips, #W.Chips, "every chip has a roster entry")
	eq(chipOf(chips, "Cart").role, "Bartender")
	eq(chipOf(chips, "Cook").role, "Cook")
	eq(chipOf(chips, "Runner").role, "Server")
	eq(chipOf(chips, "HallDj").role, "Dj")
	eq(#chipOf(chips, "LowerServer").names, 4)
	local without = {}
	for _, e in N.Staff do
		if e.name ~= "CartBartender" then
			table.insert(without, e)
		end
	end
	local cut = WorkRules.chips(W, without)
	eq(chipOf(cut, "Cart"), nil, "a chip none of whose names is in the roster is left out")
	eq(#cut, #W.Chips - 1)
end)

test("the earned titles' shift roles are chips' roles (HEAD CHEF's Cook, SELECTA's Dj)", function()
	local roles = {}
	for _, chip in WorkRules.chips(W, N.Staff) do
		roles[chip.role] = true
	end
	assert(roles.Cook and roles.Dj, "Cook and Dj")
end)

test("every cooked menu item has a cook method; every bar drink has a recipe", function()
	for _, item in MenuData.items do
		local kclass = F.Table.KitchenClass[item.class]
		if F.Kitchen.Classes[kclass].cook then
			local t = { items = { [kclass] = 1 }, payload = { basket = { [item.key] = 1 } } }
			local method = JobRules.cookMethod(t, menu, W, F)
			assert(method, item.key .. ": no cook method")
		end
		if kclass == "Drink" then
			assert(W.Bar.Recipes[item.key], item.key .. ": no recipe")
		end
	end
	for key in W.Bar.Recipes do
		assert(menu[key], "recipe " .. key .. " is no menu item")
	end
	for key in W.Cook.Items do
		assert(menu[key], "cook item " .. key .. " is no menu item")
	end
end)

test("every job verb's kind is a queue kind some chip role may take", function()
	local chips = WorkRules.chips(W, N.Staff)
	for _, chip in chips do
		for _, verb in chip.jobs do
			local kind = W.Verbs[verb].kind
			-- GRILL FOR GUESTS is taken with Service.take, not takeAs: the chip's verb is the role gate (JobRoles names the NPC server)
			if kind and kind ~= WorkNames.Kind.GrillFor then
				-- a bar chip's Mix and Carry are its lane's: the bartender may take Plate and Carry
				assert(
					N.JobRoles[kind][chip.role],
					chip.id .. " " .. verb .. ": " .. chip.role .. " may not take " .. kind
				)
			end
		end
	end
end)

test("every job verb's stat is a profile counter", function()
	for verb, v in W.Verbs do
		if v.stat then
			assert(table.find(Kit.Profile.Counters, v.stat), verb .. ": " .. v.stat .. " is no counter")
		end
	end
end)

-- ---------------------------------------------------------------- WorkConfig against Kit
test("every chip has a group, a uniform, known verbs and a playlist deck; names are roster entries", function()
	for _, chip in W.Chips do
		assert(table.find(W.Groups, chip.group), chip.id .. ": no group " .. chip.group)
		assert(W.Uniforms[chip.uniform], chip.id .. ": no uniform " .. chip.uniform)
		for _, verb in chip.jobs do
			assert(W.Verbs[verb], chip.id .. ": no verb " .. verb)
			assert(WorkNames.Verb[verb] == verb, verb .. " is no WorkNames.Verb")
		end
		if chip.deck ~= nil then
			assert(Kit.Sound.Playlists[chip.deck], chip.id .. ": no playlist " .. chip.deck)
		end
	end
	for verb, v in W.Verbs do
		if v.kind ~= nil then
			assert(Kit.Npc.JobRoles[v.kind], verb .. ": " .. v.kind .. " is no Kit.Npc.JobRoles key")
		end
	end
	for kind in WorkNames.Kind do
		assert(Kit.Npc.JobRoles[kind], kind .. " is no Kit.Npc.JobRoles key")
	end
end)

test("the cook's methods, stations, words and items agree; the bar's recipes use the back bar", function()
	for name, method in W.Cook.Items do
		assert(W.Cook.Methods[method], "Cook.Items." .. name .. ": no method " .. method)
	end
	for class, method in W.Cook.Classes do
		assert(W.Cook.Methods[method], "Cook.Classes." .. class .. ": no method " .. method)
	end
	for _, m in W.Cook.Methods do
		assert(W.Cook.Stations[m.station], "no station " .. m.station)
		for _, step in m.steps do
			assert(W.Cook.Words[step], "no word for " .. step)
		end
	end
	for item, r in W.Bar.Recipes do
		assert(table.find(W.Bar.Methods, r.method), item .. ": no method " .. r.method)
		assert(#r.taps <= W.Bar.MaxTaps, item .. ": more taps than MaxTaps")
		for _, tap in r.taps do
			assert(table.find(W.Bar.BackBar, tap), item .. ": no back-bar " .. tap)
		end
	end
	for _, tap in W.Bar.BackBar do
		assert(W.Bar.Words[tap], "no word for the tap " .. tap)
	end
	assert(Kit.Sound.Assets[W.Pass.Bell], "no sound asset " .. W.Pass.Bell)
end)

test("the words cover the kitchen's classes and the looks; Client is attributes only", function()
	for _, class in F.Table.KitchenClass do
		assert(W.ClassWords[class], "no word for the kitchen class " .. class)
	end
	for look, word in W.LookWords do
		assert(W.Bar.Looks[look], "no look " .. look)
		eq(W.Client["Look_" .. look], word)
	end
	for _, group in W.Groups do
		eq(W.Client["Group_" .. group], W.GroupWords[group])
	end
	for name, value in W.Client do
		eq(type(value) ~= "table", true, "Client." .. tostring(name) .. " is a table")
	end
	eq(W.Client.RequestGap, Kit.Settings.Client.ChangeGap)
	eq(W.Client.LineSeconds, Kit.Profile.Client.ToastSeconds)
	eq(W.Client.DisplayOrder, Kit.ClubLife.Client.DisplayOrder)
	eq(W.Client.ScreenMargin, Kit.Display.ScreenMargin)
	eq(W.Clock.Mount, Plan.AVATAR_H * 2 / 3)
	eq(W.OfferHeight, W.Clock.Mount)
end)

test("the config is frozen all the way down", function()
	assert(table.isfrozen(W) and table.isfrozen(W.Chips) and table.isfrozen(W.Chips[1].names))
	assert(table.isfrozen(W.Bar.Recipes.Somaek.taps) and table.isfrozen(W.Client))
end)

test("every Plan point and Kit name WorkConfig points to exists", function()
	for _, name in { "CORE", "SVC_DOOR_MAIN", "SVC_DOOR_LOWER", "AVATAR_H", "CLEAR_AISLE", "Z_MAIN", "Z_LOWER" } do
		assert(Plan[name] ~= nil, "Plan." .. name)
	end
	for _, key in { Kit.Lifts.MAIN, Kit.Lifts.LOWER } do
		assert(Kit.Lifts.Floors[key], "Kit.Lifts.Floors." .. key)
	end
	assert(Kit.Food.Kitchen.Zone and Kit.Food.Kitchen.Bar.Role, "Kit.Food.Kitchen")
	for item in W.Cook.Items do
		assert(menu[item], "menu item " .. item)
	end
end)

-- ---------------------------------------------------------------- the book
local chips = WorkRules.chips(W, N.Staff)
local AT = { 0, 0, 0 }

test("state: OPEN until every entry is held, then FULL; free lists the rest", function()
	local book = WorkRules.new()
	local cook = chipOf(chips, "Cook")
	eq(WorkRules.state(book, cook), WorkNames.State.Open)
	assert(WorkRules.clockIn(book, "p1", cook, "CookA", 0, AT))
	eq(WorkRules.state(book, cook), WorkNames.State.Open, "one cook left")
	assert(WorkRules.free(book, cook).CookB and not WorkRules.free(book, cook).CookA)
	assert(WorkRules.clockIn(book, "p2", cook, "CookB", 0, AT))
	eq(WorkRules.state(book, cook), WorkNames.State.Full)
	local s, why = WorkRules.clockIn(book, "p3", cook, "CookA", 0, AT)
	eq(s, nil)
	eq(why, WorkNames.Refusal.Full)
end)

test("clockIn: one shift a player; clockOut frees the entry", function()
	local book = WorkRules.new()
	local pass, cook = chipOf(chips, "Pass"), chipOf(chips, "Cook")
	assert(WorkRules.clockIn(book, "p1", pass, "PassCook", 0, AT))
	local _, why = WorkRules.clockIn(book, "p1", cook, "CookA", 0, AT)
	eq(why, WorkNames.Refusal.Shift)
	eq(WorkRules.state(book, pass), WorkNames.State.Full)
	eq(WorkRules.clockOut(book, "p1").name, "PassCook")
	eq(WorkRules.state(book, pass), WorkNames.State.Open)
	eq(WorkRules.clockOut(book, "p1"), nil, "nothing more")
end)

test("the ECLIPSE deck is a seat chip: kept whole with its role, OPEN until held or closed by the club", function()
	local seat = chipOf(chips, "EclipseDj")
	assert(seat ~= nil and seat.seat == true, "EclipseDj is a seat chip")
	eq(seat.role, WorkNames.Role.Dj, "its role")
	eq(seat.deck, Kit.ClubLife.SoundZone, "its deck is ECLIPSE's zone")
	eq(chipOf(chips, "HallDj").role, WorkNames.Role.Dj, "the hall's Dj role is the same word")
	eq(seat.names[1], "EclipseDj", "its one seat is named by the chip")
	assert(WorkRules.entry(N.Staff, seat.id) == nil, "no roster entry stands behind it")
	local book = WorkRules.new()
	eq(WorkRules.state(book, seat), WorkNames.State.Open, "open")
	book.closed[seat.id] = true
	eq(WorkRules.state(book, seat), WorkNames.State.Full, "FULL while the club says closed")
	book.closed[seat.id] = nil
	local s = WorkRules.clockIn(book, "p1", seat, seat.id, 0, AT)
	assert(s ~= nil and s.role == WorkNames.Role.Dj, "a player takes the seat as a Dj")
	eq(WorkRules.state(book, seat), WorkNames.State.Full, "FULL while held")
	local hall = chipOf(chips, "HallDj")
	eq(WorkRules.state(book, hall), WorkNames.State.Line, "the hall deck is its own chip: the DJ line's")
	local ended = WorkRules.clockOut(book, "p1")
	assert(ended ~= nil and ended.chip == "EclipseDj", "the seat's shift ends")
	eq(WorkRules.state(book, seat), WorkNames.State.Open, "open again")
end)

test("the line chip: the hall's alone; Line from a fresh book, claimed or not, so no one clocks into it", function()
	-- catches a line chip on ECLIPSE's deck, or a line chip that reads OPEN on a fresh server (no DJ line has claimed
	-- the hall yet), where a WORK press would clock in the old way and take the NPC name a called DJ's seat needs
	local lineChips = {}
	for _, chip in chips do
		if chip.line == true then
			table.insert(lineChips, chip.id)
		end
	end
	eq(#lineChips, 1, "one line chip")
	eq(lineChips[1], "HallDj", "the hall's")
	local book = WorkRules.new()
	local hall, cook = chipOf(chips, "HallDj"), chipOf(chips, "Cook")
	eq(WorkRules.state(book, hall), WorkNames.State.Line, "Line on a fresh book: the press joins the DJ line")
	eq(WorkRules.state(book, cook), WorkNames.State.Open, "other chips untouched")
	for _, row in WorkRules.view(book, chips, "p2", true).chips do
		if row.id == hall.id then
			eq(row.state, WorkNames.State.Line, "the panel's view reads Line")
		end
	end
	assert(WorkRules.seat(book, "p1", hall, "HallDj", 0, AT, false), "a called DJ's seat takes the hall's roster name")
	eq(WorkRules.state(book, hall), WorkNames.State.Line, "Line while a DJ seat holds it")
	eq(W.JoinLine, W.Client.JoinLine, "the chip's word reaches the HUD")
end)

test("seat: a DJ seat books beside a held name, never twice for a player, with seat set", function()
	-- catches a second DJ refused FULL on the one-name chip, or a player booked on two shifts
	local book = WorkRules.new()
	local hall = chipOf(chips, "HallDj")
	local first = WorkRules.seat(book, "p1", hall, "HallDj", 0, AT, false)
	assert(first ~= nil and first.seat == true and first.role == WorkNames.Role.Dj, "the first DJ seated as a Dj")
	local again, why = WorkRules.seat(book, "p2", hall, "HallDj", 0, AT, false)
	eq(again, nil, "the same name twice")
	eq(why, WorkNames.Refusal.Full)
	local name = string.format(WorkNames.SeatName, hall.id, 2)
	assert(WorkRules.seat(book, "p2", hall, name, 0, AT, false) ~= nil, "the second DJ under a seat name")
	local _, twice = WorkRules.seat(book, "p2", hall, string.format(WorkNames.SeatName, hall.id, 3), 0, AT, false)
	eq(twice, WorkNames.Refusal.Shift, "one shift a player")
	local ended = WorkRules.clockOut(book, "p2")
	eq(if ended ~= nil then ended.name else nil, name, "clockOut ends the seat")
end)

test("heir: the NPC a leaving DJ stepped aside stays aside for a seat still on the chip; back when none is", function()
	-- catches the NPC DJ walking back into the booth at a back-to-back handover, or kept off with no player there
	local book = WorkRules.new()
	local hall = chipOf(chips, "HallDj")
	local seatB = string.format(WorkNames.SeatName, hall.id, 2)
	assert(WorkRules.seat(book, "pA", hall, "HallDj", 0, AT, false), "A stepped the NPC aside")
	assert(WorkRules.seat(book, "pB", hall, seatB, 0, AT, false), "B beside")
	local b = WorkRules.clockOut(book, "pB")
	assert(b ~= nil, "B ends first")
	eq(WorkRules.heir(book, hall, b), nil, "B held no NPC: nothing to hand over")
	assert(WorkRules.seat(book, "pB", hall, seatB, 0, AT, false), "B again")
	local a = WorkRules.clockOut(book, "pA")
	assert(a ~= nil, "A ends")
	eq(WorkRules.heir(book, hall, a), "pB", "B takes the NPC's place")
	local last = WorkRules.clockOut(book, "pB")
	assert(last ~= nil, "B ends")
	last.name = "HallDj" -- as WorkShifts renames the heir's shift
	eq(WorkRules.heir(book, hall, last), nil, "the last DJ gone: the NPC goes back")
end)

test("heir: a seat apart never takes the NPC's name, in either order (catches the hall's next DJ stalled)", function()
	-- a hall DJ's shift ends while a stadium DJ sits on the same chip: the NPC goes back to the house, so the hall's next first
	-- DJ finds it free to step aside; a hall seat beside still inherits, whichever seat was booked first
	local hall = chipOf(chips, "HallDj")
	local roster = hall.names[1]
	local stadium = string.format(WorkNames.SeatName, hall.id, 3)
	local beside = string.format(WorkNames.SeatName, hall.id, 2)

	local book = WorkRules.new()
	assert(WorkRules.seat(book, "pA", hall, roster, 0, AT, false), "the hall's first DJ stepped the NPC aside")
	local apart = WorkRules.seat(book, "pS", hall, stadium, 0, AT, true)
	assert(apart ~= nil and apart.apart == true, "the stadium DJ booked apart")
	local a = WorkRules.clockOut(book, "pA")
	assert(a ~= nil, "the hall DJ ends")
	eq(WorkRules.heir(book, hall, a), nil, "the stadium seat takes no NPC's name")
	eq(WorkRules.free(book, hall)[roster], true, "the NPC is free for the hall's next first DJ")
	assert(WorkRules.seat(book, "pN", hall, roster, 0, AT, false), "the next first DJ steps the NPC aside")
	local s = WorkRules.clockOut(book, "pS")
	assert(s ~= nil, "the stadium DJ ends")
	eq(WorkRules.heir(book, hall, s), nil, "a seat apart hands nothing on")

	for _, apartFirst in { true, false } do
		local both = WorkRules.new()
		assert(WorkRules.seat(both, "pA", hall, roster, 0, AT, false), "A stepped the NPC aside")
		if apartFirst then
			assert(WorkRules.seat(both, "pS", hall, stadium, 0, AT, true), "the stadium seat first")
			assert(WorkRules.seat(both, "pB", hall, beside, 0, AT, false), "the hall seat beside")
		else
			assert(WorkRules.seat(both, "pB", hall, beside, 0, AT, false), "the hall seat beside first")
			assert(WorkRules.seat(both, "pS", hall, stadium, 0, AT, true), "the stadium seat")
		end
		local ended = WorkRules.clockOut(both, "pA")
		assert(ended ~= nil, "A ends")
		eq(
			WorkRules.heir(both, hall, ended),
			"pB",
			"the hall seat beside inherits (apart first: " .. tostring(apartFirst) .. ")"
		)
	end
end)

test("CROSSFADE is the hall deck's alone: ECLIPSE's seat chip has none", function()
	for _, chip in W.Chips do
		if chip.fade == true then
			assert(chip.deck ~= nil and chip.seat ~= true, chip.id .. ": a CROSSFADE deck is a roster chip with a zone")
			assert(chip.deck ~= Kit.ClubLife.SoundZone, chip.id .. ": ECLIPSE's saved shows follow one track at a time")
		end
	end
	eq(chipOf(W.Chips, "HallDj").fade, true, "the hall keeps CROSSFADE")
	eq(chipOf(W.Chips, "EclipseDj").fade, nil, "ECLIPSE has none")
	eq(W.Decks.Fade.Least, 4, "4 to 16 s")
	eq(W.Decks.Fade.Most, 16, "4 to 16 s")
end)

test("clockIn refuses an entry the chip doesn't have or one held", function()
	local book = WorkRules.new()
	local host = chipOf(chips, "Host")
	local _, why = WorkRules.clockIn(book, "p1", host, "CookA", 0, AT)
	eq(why, WorkNames.Refusal.Full, "not the chip's entry")
	assert(WorkRules.clockIn(book, "p1", host, "Host", 0, AT))
	_, why = WorkRules.clockIn(book, "p2", host, "Host", 0, AT)
	eq(why, WorkNames.Refusal.Full)
end)

test("idle: IdleSeconds with no job and no move; a step or a job restarts it", function()
	local book = WorkRules.new()
	local s = assert(WorkRules.clockIn(book, "p1", chipOf(chips, "Server"), "ServerSouth", 0, { 0, 0, 0 }))
	eq(WorkRules.idle(s, W.IdleSeconds - 1, W), false)
	eq(WorkRules.idle(s, W.IdleSeconds, W), true)
	WorkRules.moved(s, { W.IdleMove / 2, 0, 0 }, 100, W)
	eq(WorkRules.idle(s, W.IdleSeconds, W), true, "a shuffle in place is not a move")
	WorkRules.moved(s, { W.IdleMove + 1, 0, 0 }, 100, W)
	eq(WorkRules.idle(s, W.IdleSeconds, W), false, "a step")
	eq(WorkRules.idle(s, 100 + W.IdleSeconds, W), true)
	WorkRules.jobDone(s, 200)
	eq(WorkRules.idle(s, 100 + W.IdleSeconds, W), false, "a job")
end)

test("stale: a held job goes back after HoldSeconds", function()
	eq(WorkRules.stale(10, 10 + W.HoldSeconds - 1, W), false)
	eq(WorkRules.stale(10, 10 + W.HoldSeconds, W), true)
end)

test("zonesOf: as the house builds an NPC's (kitchen roles and runners take the kitchen's zone)", function()
	local K = F.Kitchen
	local cook = WorkRules.zonesOf(WorkRules.entry(N.Staff, "CookA"), N.JobRoles, K)
	assert(cook and cook[K.Zone], "a cook covers the kitchen")
	local runner = WorkRules.zonesOf(WorkRules.entry(N.Staff, "ServerFloater"), N.JobRoles, K)
	assert(runner[K.Zone] and runner.DiningSouth, "a runner: the kitchen and its areas")
	local server = WorkRules.zonesOf(WorkRules.entry(N.Staff, "ServerSouth"), N.JobRoles, K)
	assert(server.DiningSouth and not server[K.Zone], "a server: its areas only")
	eq(WorkRules.zonesOf(WorkRules.entry(N.Staff, "Security"), N.JobRoles, K), nil, "a posted worker")
	local glass = WorkRules.zonesOf(WorkRules.entry(N.Staff, "GlassBartender"), N.JobRoles, K)
	assert(glass and next(glass) ~= nil and not glass[K.Zone], "a bartender with a lane: its lane only")
	eq(WorkRules.zonesOf({ name = "X", role = K.Bar.Role }, N.JobRoles, K), nil, "a bartender with no lane")
	local lane = WorkRules.zonesOf({ name = "X", role = K.Bar.Role, zones = { "Bar:GlassBar" } }, N.JobRoles, K)
	assert(lane and lane["Bar:GlassBar"] and not lane[K.Zone], "a lane bartender: its lane")
end)

test("npcCan and cover: a job no NPC can take is the house's after CoverSeconds", function()
	local K = F.Kitchen
	eq(WorkRules.npcCan(N.Staff, {}, "Plate", K.Zone, N.JobRoles, K), true, "the pass plates")
	eq(WorkRules.npcCan(N.Staff, { PassCook = true }, "Plate", K.Zone, N.JobRoles, K), false, "the pass is a player")
	eq(WorkRules.npcCan(N.Staff, { CookA = true }, "Cook", K.Zone, N.JobRoles, K), true, "CookB still cooks")
	-- a Lift: the pass and the runners may
	eq(WorkRules.npcCan(N.Staff, { PassCook = true }, "Lift", K.Zone, N.JobRoles, K), true, "the runners")
	local job = { staff = nil, posted = 0 }
	eq(WorkRules.cover(job, W.CoverSeconds - 1, W, false), false)
	eq(WorkRules.cover(job, W.CoverSeconds, W, false), true)
	eq(WorkRules.cover(job, W.CoverSeconds, W, true), false, "an NPC can")
	eq(WorkRules.cover({ staff = "p", posted = 0 }, W.CoverSeconds, W, false), false, "taken")
	eq(WorkRules.cover({ posted = 0, waiting = true }, W.CoverSeconds, W, false), false, "still riding")
end)

test("stat and view", function()
	eq(WorkRules.stat(W, "Carry"), "traysCarried")
	eq(WorkRules.stat(W, "Mix"), "drinksMixed")
	eq(WorkRules.stat(W, "Cook"), nil)
	local book = WorkRules.new()
	WorkRules.clockIn(book, "p1", chipOf(chips, "Host"), "Host", 5, AT)
	local v = WorkRules.view(book, chips, "p1", true)
	eq(v.open, true)
	eq(v.shift.chip, "Host")
	eq(v.shift.since, 5)
	eq(#v.chips, #chips)
	eq(WorkRules.view(book, chips, "p2").shift, nil)
end)

-- ---------------------------------------------------------------- the cook
test("cookMethod: by the basket's item (decision 8's lists), else by the slowest class", function()
	local function m(items, basket)
		return JobRules.cookMethod({ items = items, payload = basket and { basket = basket } }, menu, W, F)
	end
	eq(m({ Stew = 1 }, { KimchiJjigae = 1 }), "Stew")
	eq(m({ Stew = 1 }, { GyeranJjim = 1 }), "Egg")
	eq(m({ Plate = 1 }, { HaemulPajeon = 1 }), "Fry")
	eq(m({ Plate = 1 }, { Japchae = 1 }), "Cold")
	eq(m({ Plate = 1 }, { SteamedRice = 1 }), "Rice")
	eq(m({ Plate = 1 }, { PineCloudTeaSet = 1 }), "Tea")
	eq(m({ MeatSet = 1 }, { Samgyeopsal = 1 }), "Meat")
	local method, item = m({ Stew = 1, Plate = 1 }, { Japchae = 1, DoenjangJjigae = 1 })
	eq(method, "Stew", "the slowest class (a stew's 70 s) decides")
	eq(item, "DoenjangJjigae")
	eq(m({ MeatSet = 2 }), "Meat", "an NPC party's ticket")
	eq(m({ Stew = 1, Plate = 1 }), "Stew")
	eq(m({ Drink = 2 }), nil, "nothing cooked")
end)

test("steps: in order, a wrong step refused, the last finishes; SIMMER is a hold", function()
	local p = JobRules.newCook("Stew")
	local steps, station = JobRules.steps("Stew", W)
	assert(steps ~= nil)
	eq(station, "Range")
	eq(#steps, 3)
	eq((JobRules.step(p, "Ladle", W)), false, "out of order")
	local ok, done = JobRules.step(p, "Add", W)
	assert(ok and not done)
	eq(JobRules.holdOf("Simmer", W), W.Cook.Holds.Simmer)
	eq(JobRules.holdOf("Add", W), nil)
	ok, done = JobRules.step(p, "Simmer", W)
	assert(ok and not done)
	ok, done = JobRules.step(p, "Ladle", W)
	assert(ok and done, "the last step")
end)

-- ---------------------------------------------------------------- the pass
test("plates: every Ready ticket once, shuffled the same for a seed; a plate matches its own ticket", function()
	local tickets = { { id = 3 }, { id = 7 }, { id = 9 }, { id = 12 } }
	local a, b = JobRules.plates(tickets, 42), JobRules.plates(tickets, 42)
	eq(#a, 4)
	local seen = {}
	for i, id in a do
		eq(id, b[i], "stable")
		seen[id] = true
	end
	assert(seen[3] and seen[7] and seen[9] and seen[12])
	eq(JobRules.match(7, 7), true)
	eq(JobRules.match(7, 9), false)
	eq(JobRules.dish({ items = { Plate = 1 }, payload = { basket = { Japchae = 1 } } }, menu), "Japchae")
	eq(JobRules.dish({ items = { Stew = 1, Drink = 1 } }, menu), "Drink", "an NPC party's: its first class")
end)

-- ---------------------------------------------------------------- the bar
test("mix: the right taps and method; wrong taps look Off, a wrong method Cloudy; order where it matters", function()
	local L = W.Bar.Looks
	eq(JobRules.mix("Somaek", { "Soju", "Beer" }, "Stir", W), L.Right, "any order")
	eq(JobRules.mix("Somaek", { "Soju", "Beer" }, "Shake", W), L.Cloudy)
	eq(JobRules.mix("Somaek", { "Soju" }, "Stir", W), L.Off, "a tap missing")
	eq(JobRules.mix("Somaek", { "Soju", "Beer", "Ice" }, "Stir", W), L.Off, "one too many")
	eq(JobRules.mix("Moonwater", { "Yuja", "Soda", "ButterflyPea" }, "Pour", W), L.Right)
	eq(JobRules.mix("Moonwater", { "ButterflyPea", "Yuja", "Soda" }, "Pour", W), L.Off, "the pea goes last")
	eq(JobRules.mix("ChampagneTower", { "Stack", "Champagne" }, "Pour", W), L.Right)
	eq(JobRules.mix("Gramophone", { "DarkRum", "BlackSesame", "Cream", "Ice" }, "Shake", W), L.Right)
	eq(JobRules.mix("Unknown", {}, "Pour", W), L.Right, "no recipe")
	eq(JobRules.drinkOf({ payload = { basket = { Japchae = 1, Halo = 2 } } }, W), "Halo")
	eq(JobRules.drinkOf({ items = { Drink = 1 } }, W), nil, "an NPC party's")
end)

-- ---------------------------------------------------------------- the decks
test("decks: NEXT queues from the list and plays a lead before the end; a staff change clears it", function()
	local D = W.Decks
	local deck = DeckRules.new()
	local list = { "A", "B", "C" }
	eq(DeckRules.queue(deck, "Z", list), false, "not on the list")
	eq(DeckRules.queue(deck, "B", list), true)
	eq(DeckRules.due(deck, 0, 100, 97, 2), nil, "three seconds left")
	eq(DeckRules.due(deck, 0, 100, 98, 2), "B")
	eq(deck.next, nil)
	eq(DeckRules.seen(deck, "B"), false, "our own pick")
	DeckRules.queue(deck, "C", list)
	eq(DeckRules.seen(deck, "A"), true, "a change we did not make")
	eq(deck.next, nil, "NEXT cleared")
	local played, left = DeckRules.clock(10, 60, 40)
	eq(played, 30)
	eq(left, 30)
	eq(DeckRules.hype(deck, 0, D), true)
	eq(DeckRules.hype(deck, D.HypeGap - 1, D), false)
	eq(DeckRules.hype(deck, D.HypeGap, D), true)
	eq(DeckRules.pad(deck, "Filter", 0, D), true)
	eq(DeckRules.pad(deck, "Filter", D.PadSeconds / 2, D), false, "still playing")
	eq(DeckRules.pad(deck, "Nope", 0, D), false)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("work tests failed: " .. table.concat(failed, "; "))
end
