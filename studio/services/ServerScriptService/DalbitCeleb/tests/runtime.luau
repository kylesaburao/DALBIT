-- Offline tests for the celebrity visits' runtime (CelebRuntime, phase 6b2) with the real Kit.Celeb, CelebRules and
-- CelebLookData, and stubs for what the place gives it: the CardGranted and ToastedWith events, builder2's toast and
-- held item (6b2 interfaces 5, 6, 9-11), players, and the house's handles on the visits' parties. Run from the repo
-- root with studio/services/ServerScriptService/DalbitCeleb/tests/run.sh (it makes the stubbed Kit copy first).
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../npc/tests/.kitcheck/Kit")
local CelebRules = require("../CelebRules")
local CelebLookData = require("../CelebLookData")
local CelebRuntime = require("../CelebRuntime")

local C = Kit.Celeb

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- a seeded generator with Random's NextNumber and NextInteger
local function rngOf(seed: number)
	return CelebRules.rng(seed, 0)
end

-- ---------------------------------------------------------------- stubs
local function newEvent()
	local e = { fired = {} }
	function e:Fire(...)
		table.insert(self.fired, { ... })
	end
	return e
end

local function newAttributes(name: string)
	local o = { Name = name, attrs = {} }
	function o:GetAttribute(k)
		return self.attrs[k]
	end
	function o:SetAttribute(k, v)
		self.attrs[k] = v
	end
	return o
end

local function newPlayer(name: string)
	local p = newAttributes(name)
	p.Character = newAttributes(name .. "Character")
	return p
end

local function runtime(opts)
	opts = opts or {}
	local events = { CardGranted = newEvent(), ToastedWith = newEvent() }
	local toasts = {}
	local held = {
		put = function(character, item, kind)
			character:SetAttribute(C.Held.item, item)
			character:SetAttribute(C.Held.kind, kind)
		end,
		clear = function(character, kind)
			if character:GetAttribute(C.Held.kind) == kind then
				character:SetAttribute(C.Held.item, nil)
				character:SetAttribute(C.Held.kind, nil)
			end
		end,
	}
	local R = CelebRuntime.new({
		cfg = C,
		rules = CelebRules,
		looks = CelebLookData,
		partyMax = Kit.Npc.PartyMax,
		rng = rngOf(opts.seed or 11),
		seed = opts.seed or 11,
		events = events,
		toast = function(origin, members, o)
			table.insert(toasts, { origin = origin, members = members, opts = o })
			return if opts.noToast then nil else {}
		end,
		held = held,
		guestSet = opts.guestSet,
	})
	return R, events, toasts
end

-- a house handle for a visit: seated at a table of seats at points, or walking with its leader at `at`
local function handle(spec)
	local h = { played = {} }
	function h.seated()
		return spec.seats ~= nil
	end
	function h.walking()
		return spec.at ~= nil
	end
	function h.leaderAt()
		return spec.at
	end
	function h.seatPoints()
		return spec.seats
	end
	function h.tableKey()
		return spec.key
	end
	function h.stars()
		local out = {}
		for _, id in spec.stars do
			table.insert(out, { id = id, model = "Model:" .. id })
		end
		return out
	end
	function h.playersNear()
		return spec.players or {}
	end
	function h.play(name)
		table.insert(h.played, name)
	end
	return h
end

-- ---------------------------------------------------------------- the STAFF row
test("visit: a star's id starts a visit waiting to come in; the second press sends it home", function()
	local R = runtime()
	eq(R.visit("han_seoah"), "Start", "first press")
	local w = R.waiting()
	eq(#w, 1, "one waiting")
	local v = w[1]
	eq(v.act, "han_seoah", "the act")
	eq(v.members[1].star, "han_seoah", "the star first")
	eq(v.members[1].look, CelebLookData.STARS.HanSeoah, "in her look")
	truthy(v.seated >= 1 and v.seated <= Kit.Npc.PartyMax, "seated within a table")
	eq(v.size, #v.members, "every member counts toward the ceiling")
	eq(v.zones, C.StarZones, "a star's zones")
	eq(v.lobbyDelay, C.LobbyDelay, "the fans' delay")
	for _, m in v.members do
		eq(m.work, C.Work[m.role], m.role .. "'s work")
		eq(m.walkAnim, C.WalkAnims[m.role], m.role .. "'s walk animation")
	end
	local photographers = 0
	for _, m in v.lobby do
		eq(m.post, if m.role == "Photographer" then "Photo" else "Lobby", m.role .. "'s post")
		photographers += if m.role == "Photographer" then 1 else 0
	end
	eq(photographers, 1, "one photographer")
	eq(R.visit("han_seoah"), "Home", "second press")
	eq(#R.waiting(), 0, "a waiting visit sent home is gone at once")
	eq(#R.active(), 0, "and not active")
	eq(R.visit("nobody"), "Unknown", "an unknown key")
end)

test("visit: Overlap parties at most; a visit in the house is sent home, not removed, till the house says gone", function()
	local R = runtime()
	eq(R.visit("hexa"), "Start")
	eq(R.visit("lena_kwon"), "Start")
	eq(R.visit("mara_jung"), "Full", "two in already (57)")
	local hexa = R.waiting()[1]
	R.entered(hexa, handle({ stars = { "hexa" } }))
	eq(#R.waiting(), 1, "an entered visit no longer waits")
	eq(R.visit("hexa"), "Home", "HEXA's chip again")
	eq(hexa.home, true, "marked home: the house sends its party out")
	eq(#R.active(), 2, "still in till the house says gone")
	R.gone(hexa)
	eq(#R.active(), 1, "gone")
	eq(R.visit("RANDOM"), "Start", "RANDOM draws while there is room")
end)

test("visit: UNBROKEN's chip brings members of the group; their fans carry the lightstick", function()
	local R = runtime({ seed = 5 })
	eq(R.visit("UNBROKEN"), "Start")
	local v = R.waiting()[1]
	eq(v.act, "UNBROKEN", "the group's act")
	truthy(#v.stars >= 1, "members came")
	for i, id in v.stars do
		eq(v.members[i].star, id, "the members first, in line-up order")
	end
	for _, m in v.lobby do
		if m.role == "Fan" then
			truthy(table.find(m.look.garments, C.Groups.UNBROKEN.fanProp), "a fan's lightstick")
		end
	end
	truthy(R.sendHome(v.stars[1]), "a member's id sends the visit home")
	eq(#R.active(), 0, "gone")
end)

-- ---------------------------------------------------------------- cards
test("grant: the session's card attribute; CardGranted once per player and star, never on a restore", function()
	local R, events = runtime()
	local a, b = newPlayer("A"), newPlayer("B")
	R.grant(a, "hexa")
	eq(a:GetAttribute(C.CardPrefix .. "hexa"), true, "the card's attribute")
	eq(#events.CardGranted.fired, 1, "fired")
	eq(events.CardGranted.fired[1][1], a, "with the player")
	eq(events.CardGranted.fired[1][2], "hexa", "and the star")
	R.grant(a, "hexa")
	eq(#events.CardGranted.fired, 1, "not again for the same star")
	R.grant(b, "unbroken_ira", { restore = true })
	eq(b:GetAttribute(C.CardPrefix .. "unbroken_ira"), true, "a restore sets the card")
	eq(#events.CardGranted.fired, 1, "a restore never fires")
	truthy(not pcall(R.grant, a, "nobody"), "an unknown star is refused")
end)

test("hold: a card in the hand (HeldItem the id, HeldKind Card), put away; fires nothing, sets no card", function()
	local R, events = runtime()
	local a = newPlayer("A")
	eq(R.hold(a, "oda_ryu"), true, "held")
	eq(a.Character:GetAttribute(C.Held.item), "oda_ryu", "HeldItem")
	eq(a.Character:GetAttribute(C.Held.kind), C.Held.card, "HeldKind")
	eq(a:GetAttribute(C.CardPrefix .. "oda_ryu"), nil, "no card attribute")
	eq(#events.CardGranted.fired, 0, "nothing fired")
	eq(R.hold(a, nil), true, "put away")
	eq(a.Character:GetAttribute(C.Held.item), nil, "HeldItem cleared")
	a.Character:SetAttribute(C.Held.item, "SOJU")
	a.Character:SetAttribute(C.Held.kind, "Bottle")
	R.hold(a, nil)
	eq(a.Character:GetAttribute(C.Held.item), "SOJU", "a held bottle is left alone")
	a.Character = nil
	eq(R.hold(a, "hexa"), false, "no character")
end)

-- ---------------------------------------------------------------- the night
test("step: the night's visits when their time comes, once, at most Overlap; a new night draws again", function()
	local R = runtime({ seed = 3 })
	local plan = CelebRules.night(3, 1, C)
	R.step({ number = 1, fraction = nil })
	eq(#R.active(), 0, "by day nothing comes")
	R.step({ number = 1, fraction = plan[1].at - 1e-6 })
	eq(#R.active(), 0, "before the first visit's time")
	R.step({ number = 1, fraction = 1 })
	eq(#R.active(), math.min(#plan, C.Overlap), "the night's visits")
	eq(R.active()[1].act, plan[1].who.act, "the first as drawn")
	R.step({ number = 1, fraction = 1 })
	eq(#R.active(), math.min(#plan, C.Overlap), "none twice")
	for _, v in R.active() do
		R.gone(v)
	end
	R.step(nil)
	eq(#R.active(), 0, "no sky, no visit")
	R.step({ number = 2, fraction = 1 })
	eq(#R.active(), math.min(#CelebRules.night(3, 2, C), C.Overlap), "the next night's")
end)

-- ---------------------------------------------------------------- the house's rules
test("follow and stands: the diamond point off the leader; the standing members at the table's posts", function()
	local R = runtime()
	R.visit("mara_jung")
	local v = R.waiting()[1]
	local f = CelebRules.formation({ 10, 20 }, { 0, 1 }, 1, v.guards, #v.members - v.guards - 1, C)
	for i = 1, v.guards do
		local at = R.follow(v, i, { 10, 20 }, { 0, 1 })
		eq(at[1], f.guards[i].at[1], "guard " .. i .. " x")
		eq(at[2], f.guards[i].at[2], "guard " .. i .. " y")
	end
	-- a four-seat table: two seats each side of a top 4 long
	local seats = { { 0, 0 }, { 4, 0 }, { 0, 6 }, { 4, 6 } }
	local stands = R.stands(v, seats)
	local rect = CelebRules.tableRect(seats, C.SeatInset)
	local posts = CelebRules.tableGuards(rect, v.guards, C)
	local g = 0
	for k, m in v.members do
		if k <= v.seated then
			eq(stands[k], nil, "a seated member has no stand")
		elseif m.guard then
			g += 1
			eq(stands[k].at[1], posts[g].at[1], "guard on its post")
			eq(stands[k].face[2], posts[g].face[2], "facing out")
		end
	end
	eq(g, v.guards, "every guard stands")
end)

-- ---------------------------------------------------------------- meetings
test("meeting: a walking star passing a seated star's table toasts once; its players ToastedWith each star", function()
	local R, events, toasts = runtime()
	R.visit("hexa")
	R.visit("lena_kwon")
	local hexa, lena
	for _, v in R.waiting() do
		if v.act == "hexa" then
			hexa = v
		else
			lena = v
		end
	end
	local p1, p2 = newPlayer("P1"), newPlayer("P2")
	local seats = { { 0, 0 }, { 4, 0 }, { 0, 6 }, { 4, 6 } }
	local hl = handle({ stars = { "lena_kwon" }, seats = seats, key = "Table:7", players = { p1, p2 } })
	local hh = handle({ stars = { "hexa" }, at = { 2, -100 } })
	R.entered(lena, hl)
	R.entered(hexa, hh)
	R.step(nil)
	eq(#toasts, 0, "far away: no toast")
	hh = handle({ stars = { "hexa" }, at = { 2, -1 } })
	R.entered(hexa, hh)
	R.step(nil)
	eq(#toasts, 1, "passing her table: a toast")
	local t = toasts[1]
	eq(t.opts.key, "Table:7", "at the seated star's table's key")
	eq(t.opts.anim, C.ToastAnim, "the toast animation")
	eq(t.origin, "Model:hexa", "the passer's star starts it")
	eq(#t.members, 4, "both stars and both players")
	eq(#events.ToastedWith.fired, 4, "each player with each star")
	local seen = {}
	for _, f in events.ToastedWith.fired do
		seen[f[1].Name .. ":" .. f[2]] = true
	end
	truthy(seen["P1:hexa"] and seen["P1:lena_kwon"] and seen["P2:hexa"] and seen["P2:lena_kwon"], "every pair")
	R.step(nil)
	eq(#toasts, 1, "once per pair")
	eq(#hh.played, 0, "builder2's toast plays it: the stars play nothing themselves")
end)

test("meeting: where builder2's toast is absent the stars play the toast themselves", function()
	local R, events = runtime({ noToast = true })
	R.visit("hexa")
	R.visit("lena_kwon")
	local w = R.waiting()
	local seated = handle({ stars = { w[2].act }, seats = { { 0, 0 }, { 4, 6 } }, key = "T" })
	local walking = handle({ stars = { w[1].act }, at = { 2, 3 } })
	R.entered(w[2], seated)
	R.entered(w[1], walking)
	R.step(nil)
	eq(walking.played[1], C.ToastAnim, "the passer's stars")
	eq(seated.played[1], C.ToastAnim, "the seated stars")
	eq(#events.ToastedWith.fired, 0, "no player there: nothing fired")
end)

-- ---------------------------------------------------------------- the guest set (56, 72)
test("guestSet: HEXA's visit asks the club for its set as it comes in, with its body and UNBROKEN's members as the rail;"
	.. " stopped when sent home and when gone", function()
	local calls = {}
	local stub = {
		start = function(look, star, o)
			table.insert(calls, { "start", look, star, o })
		end,
		stop = function(star)
			table.insert(calls, { "stop", star })
		end,
	}
	local R = runtime({ guestSet = stub })
	eq(R.visit("UNBROKEN"), "Start", "UNBROKEN's chip")
	eq(R.visit("hexa"), "Start", "HEXA's chip")
	local w = R.waiting()
	local group, hexa = w[1], w[2]
	eq(#calls, 0, "nothing asked while waiting")
	R.entered(group, handle({ stars = group.stars }))
	eq(#calls, 0, "UNBROKEN has no guest set of its own")
	R.entered(hexa, handle({ stars = { "hexa" } }))
	eq(#calls, 1, "one ask for HEXA")
	local c = calls[1]
	eq(c[1], "start", "a start")
	eq(c[2], C.Stars.hexa.look, "HEXA's look key")
	eq(c[3], "hexa", "HEXA's star key")
	eq(c[4].model(), "Model:hexa", "its body from the house's handle")
	local rail = c[4].rail()
	eq(#rail, #group.stars, "every UNBROKEN member in the house on the rail")
	for i, m in rail do
		eq(C.Stars[m.star].group, C.Stars.hexa.guestSet.rail, "rail member " .. i .. " of the rail group")
		eq(m.look, C.Stars[m.star].look, "rail member " .. i .. "'s look key")
	end
	R.sendHome("UNBROKEN")
	eq(#c[4].rail(), 0, "a group sent home leaves the rail")
	eq(#calls, 1, "sending UNBROKEN home stops nothing")
	R.sendHome("hexa")
	eq(calls[2][1] .. ":" .. calls[2][2], "stop:hexa", "HEXA sent home: its set stopped")
	R.gone(hexa)
	eq(calls[3][1] .. ":" .. calls[3][2], "stop:hexa", "gone: stopped again (the club ignores a second stop)")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
