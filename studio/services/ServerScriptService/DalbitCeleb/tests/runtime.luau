-- Offline tests for the celebrity visits' runtime (CelebRuntime, phase 6b2) with the real Kit.Celeb, CelebRules and
-- CelebLookData, and stubs for what the place gives it: the CardGranted and ToastedWith events, builder2's toast and
-- held item (6b2 interfaces 5, 6, 9-11), players, and the house's handles on the visits' parties. Kit comes in as
-- source text with the stubs' host (studio/npc/tests/kitload.luau loads it), Plan straight from studio/build. Run from
-- the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitCeleb/tests/runtime.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local CelebRules = require("../CelebRules")
local CelebLookData = require("../CelebLookData")
local CelebRuntime = require("../CelebRuntime")
local HouseRules = require("../../../../npc/HouseRules")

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

-- a STAFF press: its reason, and ok true exactly for a start or a send-home
local REASON = CelebRules.REASON
local function visited(R, key: string, reason: string, what: string?)
	local ok, got = R.visit(key)
	eq(got, reason, what or key)
	eq(ok, reason == REASON.Started or reason == REASON.SentHome, (what or key) .. ": ok")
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
	local clock = { t = 0 }
	local offered = {}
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
		now = function()
			return clock.t
		end,
		prompts = {
			offer = function(model, starId, o)
				offered[model] = { star = starId, seated = o.seated, open = o.open }
			end,
		},
		guestSet = opts.guestSet,
	})
	return R, events, toasts, clock, offered
end

-- a house handle for a visit: seated at a table of seats at points, or walking with its leader at `at`; on its way
-- out with spec.leaving
local function handle(spec)
	local h = { played = {} }
	function h.seated()
		return spec.seats ~= nil
	end
	function h.leaving()
		return spec.leaving == true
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
	function h.play(name, starId)
		table.insert(h.played, name)
		h.lastFor = starId
	end
	function h.pose(starId, name, seconds)
		h.posed = { star = starId, name = name, seconds = seconds }
	end
	return h
end

-- ---------------------------------------------------------------- the STAFF row
test("visit: a star's id starts a visit waiting to come in; the second press sends it home", function()
	local R = runtime()
	visited(R, "han_seoah", REASON.Started, "first press")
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
	visited(R, "han_seoah", REASON.SentHome, "second press")
	eq(#R.waiting(), 0, "a waiting visit sent home is gone at once")
	eq(#R.active(), 0, "and not active")
	visited(R, "nobody", REASON.Unknown, "an unknown key")
end)

-- the waiting visit of act
local function waitingOf(R, act: string)
	for _, w in R.waiting() do
		if w.act == act then
			return w
		end
	end
	error("no waiting visit of " .. act, 2)
end

test(
	"visit: Overlap parties at most; one sent home or leaving frees its slot at once, gone only when the house says",
	function()
		eq(C.Overlap, 3, "Kit.Celeb.Overlap")
		local R = runtime()
		visited(R, "hexa", REASON.Started)
		visited(R, "lena_kwon", REASON.Started)
		visited(R, "mara_jung", REASON.Started)
		visited(R, "glitch_moon", REASON.Full, "three in already (57)")
		local hexa = waitingOf(R, "hexa")
		R.entered(hexa, handle({ stars = { "hexa" } }))
		eq(#R.waiting(), 2, "an entered visit no longer waits")
		visited(R, "hexa", REASON.SentHome, "HEXA's chip again")
		eq(hexa.home, true, "marked home: the house sends its party out")
		eq(#R.active(), 3, "still in till the house says gone")
		visited(R, "glitch_moon", REASON.Started, "HEXA sent home: its slot is free at once")
		visited(R, "oda_ryu", REASON.Full, "three counted again")
		local lena = waitingOf(R, "lena_kwon")
		R.entered(lena, handle({ stars = { "lena_kwon" }, leaving = true }))
		visited(R, "RANDOM", REASON.Started, "LENA leaving: her slot is free")
		R.gone(hexa)
		eq(#R.active(), 4, "gone")
	end
)

test(
	"visit: UNBROKEN sent home and still on its way out starts again on its chip; the leaving one stays home",
	function()
		local R = runtime()
		visited(R, "UNBROKEN", REASON.Started)
		local first = waitingOf(R, "UNBROKEN")
		R.entered(first, handle({ stars = first.stars, leaving = true }))
		visited(R, "UNBROKEN", REASON.SentHome, "the chip again sends it home")
		eq(first.home, true, "marked home")
		visited(R, "UNBROKEN", REASON.Started, "a third press starts a new visit while the first walks out")
		local second = waitingOf(R, "UNBROKEN")
		truthy(second ~= first, "a new visit")
		eq(#R.active(), 2, "both in the books till the house says the first is gone")
		visited(R, "UNBROKEN", REASON.SentHome, "the new one sent home on the next press")
		eq(#R.waiting(), 0, "the waiting one is gone at once")
		R.gone(first)
		eq(#R.active(), 0, "the first gone when the house says")
	end
)

test("waitingKeys: the visits not yet in and not sent home, a VIP as Random; reasons all have panel text", function()
	local R = runtime()
	R.visit("hexa")
	R.visit("UNBROKEN")
	eq(table.concat(R.waitingKeys(), ","), "hexa,UNBROKEN", "both wait for a table")
	R.entered(waitingOf(R, "hexa"), handle({ stars = { "hexa" } }))
	eq(table.concat(R.waitingKeys(), ","), "UNBROKEN", "brought in: no longer waiting")
	R.sendHome("UNBROKEN")
	eq(#R.waitingKeys(), 0, "sent home: not waiting")
	R.gone(R.active()[1])
	-- a VIP's visit waits under the draw chip's key
	for _ = 1, 40 do
		R.visit("RANDOM")
		local w = R.waiting()
		if #w > 0 and w[1].kind ~= "Star" then
			break
		end
		R.sendHome(w[1].act)
	end
	local w = R.waiting()
	truthy(#w == 1 and w[1].kind ~= "Star", "a VIP drawn")
	eq(table.concat(R.waitingKeys(), ","), C.Random, "a VIP waits as the draw chip")
	for _, reason in CelebRules.REASON do
		truthy(type(C.ReasonText[reason]) == "string", "Kit.Celeb.ReasonText." .. reason)
		truthy(not string.find(C.ReasonText[reason], "\u{00B7}"), reason .. "'s text: no middle dot")
	end
end)

test("visit: the house takes a visit's record as the visit's own party, never its fans' (HouseRules.fansOf)", function()
	-- the record carries lobby, its fans' members: a table, empty or not, so it is never what tells the two apart
	local R = runtime({ seed = 5 })
	for _, key in { "hexa", "UNBROKEN" } do
		visited(R, key, REASON.Started, key)
	end
	for _, v in R.waiting() do
		eq(type(v.lobby), "table", v.act .. "'s record carries its fans' members as lobby")
		eq(HouseRules.fansOf(v), nil, v.act .. "'s record: the visit's own party")
		-- the fans' spec as the house makes it (Life's controller): the star party it goes with
		local star = { visit = v }
		local fans = { members = v.lobby, starParty = star, itinerary = { "Lobby" } }
		eq(HouseRules.fansOf(fans), star, v.act .. "'s fans go with its party")
	end
	eq(HouseRules.fansOf({ members = {}, lobby = {}, seated = 1 }), nil, "an empty lobby list too")
end)

test("visit: UNBROKEN's chip brings members of the group; their fans carry the lightstick", function()
	local R = runtime({ seed = 5 })
	visited(R, "UNBROKEN", REASON.Started)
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
test(
	"step: a visit still waiting for a table after Kit.Celeb.WaitLimit gives up and is gone; one brought in stays",
	function()
		local R, _, _, clock = runtime()
		visited(R, "hexa", REASON.Started)
		visited(R, "lena_kwon", REASON.Started)
		local hexa = waitingOf(R, "hexa")
		R.entered(hexa, handle({ stars = { "hexa" } }))
		clock.t = C.WaitLimit - 1
		R.step({})
		eq(#R.waiting(), 1, "before the limit still waiting")
		clock.t = C.WaitLimit
		R.step({})
		eq(#R.waiting(), 0, "at the limit the waiting visit gave up")
		eq(#R.active(), 1, "the one in the house stays")
		eq(R.active()[1], hexa, "it is HEXA's")
		visited(R, "lena_kwon", REASON.Started, "its slot is free: the act may come again")
	end
)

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
	-- Toast.start's opts.anim is an animation id (Toast.gesture loads rbxassetid://<anim>), never a name
	eq(type(t.opts.anim), "number", "the toast animation's id")
	eq(t.opts.anim, Kit.Npc.Anim[C.ToastAnim], "ToastAnim's id in Kit.Npc.Anim")
	eq(t.opts.clink, nil, "the clink left to the toast's own default (an asset id)")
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

-- ---------------------------------------------------------------- the players' prompts (52)
-- a visit of `act` in the house, seated at a table with these players near
local function inHouse(R, act, spec)
	visited(R, act, REASON.Started, act .. " starts")
	local v
	for _, w in R.waiting() do
		if w.act == act then
			v = w
		end
	end
	spec = spec or {}
	spec.stars = spec.stars or v.stars
	local h = handle(spec)
	R.entered(v, h)
	return v, h
end

test("interact: WAVE plays the star's wave on that star; a second press too soon is ignored", function()
	local R, _, _, clock = runtime()
	local _, h = inHouse(R, "hexa")
	local p = newPlayer("P")
	eq(R.interact(p, "hexa", "Wave"), "Wave")
	eq(h.played[1], C.Prompts.Wave.anim, "the wave")
	eq(h.lastFor, "hexa", "on that star")
	eq(R.interact(p, "hexa", "Wave"), "Soon", "within the gap")
	clock.t += C.Prompts.Gap
	eq(R.interact(p, "hexa", "Wave"), "Wave", "after the gap")
	eq(R.interact(newPlayer("Q"), "hexa", "Wave"), "Wave", "another player is not held up")
	eq(R.interact(p, "mara_jung", "Wave"), "Gone", "a star not in")
	truthy(not pcall(R.interact, p, "hexa", "Dance"), "an unknown action is refused")
end)

test("interact: leaving drops only the departing visitor's cooldown", function()
	local R = runtime()
	inHouse(R, "hexa")
	local other = newPlayer("other")
	eq(R.interact(other, "hexa", "Wave"), "Wave")
	for i = 1, 20 do
		local p = newPlayer(tostring(i))
		eq(R.interact(p, "hexa", "Wave"), "Wave")
		R.forget(p)
		eq(R.interact(p, "hexa", "Wave"), "Wave")
		R.forget(p)
	end
	eq(R.interact(other, "hexa", "Wave"), "Soon")
end)

test("interact: PHOTO holds the pose PhotoHold seconds", function()
	local R = runtime()
	local _, h = inHouse(R, "lena_kwon")
	eq(R.interact(newPlayer("P"), "lena_kwon", "Photo"), "Photo")
	eq(h.posed.star, "lena_kwon", "that star")
	eq(h.posed.name, C.Prompts.Photo.anim, "PhotoPose")
	eq(h.posed.seconds, C.PhotoHold, "for PhotoHold")
end)

test("interact: AUTOGRAPH signs, grants the card once per session and puts it in the hand", function()
	local R, events, _, clock = runtime()
	local _, h = inHouse(R, "oda_ryu")
	local p = newPlayer("P")
	eq(R.interact(p, "oda_ryu", "Autograph"), "Autograph")
	eq(h.played[1], C.Prompts.Autograph.anim, "the signing")
	eq(p:GetAttribute(C.CardPrefix .. "oda_ryu"), true, "the session's card")
	eq(p.Character:GetAttribute(C.Held.item), "oda_ryu", "in the hand")
	eq(p.Character:GetAttribute(C.Held.kind), C.Held.card, "as a card")
	clock.t += C.Prompts.Gap
	eq(R.interact(p, "oda_ryu", "Autograph"), "Autograph", "signs again")
	eq(#events.CardGranted.fired, 1, "CardGranted once per player and star")
end)

test("interact: TOAST only from the star's table or the next; ToastedWith per member id", function()
	local R, events, toasts = runtime({ seed = 5 })
	local near, far = newPlayer("Near"), newPlayer("Far")
	local v, h = inHouse(R, "UNBROKEN", { seats = { { 0, 0 }, { 4, 6 } }, key = "Grill:3", players = { near } })
	eq(R.interact(far, v.stars[1], "Toast"), "Refused", "not seated near")
	eq(#toasts, 0, "no toast")
	eq(R.interact(near, v.stars[1], "Toast"), "Toast")
	eq(#toasts, 1, "a toast")
	eq(toasts[1].opts.key, "Grill:3", "at the star's table's key")
	eq(#toasts[1].members, #v.stars + 1, "the members there and the player")
	eq(#events.ToastedWith.fired, #v.stars, "once per member's id")
	for i, f in events.ToastedWith.fired do
		eq(f[1], near, "the player")
		eq(f[2], v.stars[i], "each member")
	end
	local walking = handle({ stars = { "hexa" }, at = { 0, 0 }, players = { near } })
	R.visit("hexa")
	for _, w in R.waiting() do
		R.entered(w, walking)
	end
	eq(R.interact(near, "hexa", "Toast"), "Refused", "a star not seated takes no toast")
	eq(#h.played, 0, "builder2's toast plays it")
end)

test("prompts: offered on each star in the house, TOAST while seated; taken off when sent home", function()
	local R, _, _, _, offered = runtime()
	local v = inHouse(R, "mara_jung", { seats = { { 0, 0 } } })
	R.step(nil)
	local o = offered["Model:mara_jung"]
	truthy(o, "offered")
	eq(o.star, "mara_jung", "with its id")
	eq(o.seated, true, "seated: TOAST shows")
	eq(o.open, true, "open")
	R.sendHome("mara_jung")
	R.step(nil)
	eq(offered["Model:mara_jung"].open, false, "sent home: taken off")
	R.gone(v)
end)

test("visiting: the named acts in or waiting, not those sent home, never a VIP", function()
	local R = runtime()
	R.visit("UNBROKEN")
	R.visit("han_seoah")
	eq(table.concat(R.visiting(), ","), "UNBROKEN,han_seoah", "both chips lit")
	local seoah
	for _, w in R.waiting() do
		if w.act == "han_seoah" then
			seoah = w
		end
	end
	R.entered(seoah, handle({ stars = { "han_seoah" } }))
	R.sendHome("han_seoah")
	eq(table.concat(R.visiting(), ","), "UNBROKEN", "sent home: unlit at once")
end)

test("fans: the delay counts from the party leaving the lift", function()
	local R = runtime()
	R.visit("hexa")
	local v = R.waiting()[1]
	eq(R.fansDue(v, 1e6), false, "not before it is out of the lift")
	R.leftLift(v, 100)
	R.leftLift(v, 150)
	eq(R.fansDue(v, 100 + v.lobbyDelay - 1), false, "not yet")
	eq(R.fansDue(v, 100 + v.lobbyDelay), true, "lobbyDelay after it came out (the first time)")
end)

test(
	"seating: the whole UNBROKEN sits its members and managers at a room's two tables, or one table past PartyMax",
	function()
		-- a seed whose UNBROKEN draw is the whole group
		local R, v
		for seed = 1, 200 do
			R = runtime({ seed = seed })
			R.visit("UNBROKEN")
			v = R.waiting()[1]
			if #v.stars == #C.Groups.UNBROKEN.members then
				break
			end
		end
		eq(#v.stars, #C.Groups.UNBROKEN.members, "a whole visit found")
		local managers = 0
		for _, m in v.members do
			managers += if m.role == "Manager" then 1 else 0
		end
		eq(v.seated, #v.stars + managers, "the members and the managers sit")
		eq(v.seating.pairs, true, "a room's two tables")
		eq(v.seating.least, Kit.Npc.PartyMax, "or a table of PartyMax")
		-- at a six-seat table the rest stand: every member past the six has a stand
		local six = { { 0, 0 }, { 4, 0 }, { 8, 0 }, { 0, 6 }, { 4, 6 }, { 8, 6 } }
		local stands = R.stands(v, six)
		for k = #six + 1, #v.members do
			truthy(stands[k], "member " .. k .. " stands")
		end
		eq(stands[#six], nil, "the sixth sits")
		local few = runtime()
		few.visit("hexa")
		eq(few.waiting()[1].seating, nil, "a solo star: one table")
	end
)

-- ---------------------------------------------------------------- the guest set (56, 72; 6b2 interfaces 15)
-- the club's GuestSet: start takes the lent body (showing from then), stop logs, give(star) gives it back; showing is
-- nil with no club
local function clubStub(present: boolean)
	local c = { calls = {}, shown = {}, body = nil :: any, refuse = false }
	function c.start(body, star, loan)
		table.insert(c.calls, "start:" .. star)
		if c.refuse then
			return nil
		end
		c.body = body
		c.shown[star] = loan
		return true
	end
	function c.stop(star)
		table.insert(c.calls, "stop:" .. star)
		return c.shown[star] ~= nil
	end
	function c.showing(star)
		if not present then
			return nil
		end
		return c.shown[star] ~= nil
	end
	function c.give(star)
		local loan = c.shown[star]
		c.shown[star] = nil
		loan.returned()
	end
	function c.revoke(loan)
		for star, request in c.shown do
			if request == loan then
				table.insert(c.calls, "revoke:" .. star)
				c.give(star)
				return true
			end
		end
		return false
	end
	return c
end

-- a house handle with the walks: away logs each walk (the test ends it: walks[id].there = true or false), lend gives
-- the star's body, back logs; club says whether its party stays in its ECLIPSE leg
local function walker(spec)
	local h = handle(spec)
	h.club = spec.club == true
	h.walks, h.log = {}, {}
	function h.inClub()
		return h.club
	end
	function h.away(id, spot, floor, _holds, o)
		table.insert(h.log, "away:" .. id)
		h.walks[id] = { spot = spot, floor = floor, opts = o or {} }
		return true
	end
	function h.arrived(id)
		local w = h.walks[id]
		if not w then
			return false
		end
		return w.there
	end
	function h.lend(id)
		table.insert(h.log, "lend:" .. id)
		return { model = "Model:" .. id }
	end
	function h.back(id)
		table.insert(h.log, "back:" .. id)
		h.walks[id] = nil
	end
	return h
end

local function inClubHouse(R, act, spec)
	visited(R, act, REASON.Started, act .. " starts")
	local v
	for _, w in R.waiting() do
		if w.act == act then
			v = w
		end
	end
	spec = spec or {}
	spec.stars = spec.stars or v.stars
	local h = walker(spec)
	R.entered(v, h)
	return v, h
end

local function logged(log: { string }, entry: string): number
	local n = 0
	for _, e in log do
		n += if e == entry then 1 else 0
	end
	return n
end

test(
	"guestSet: HEXA walks from its party's ECLIPSE leg to the hand-over point, is lent there and rejoins once given"
		.. " back; once a visit",
	function()
		local club = clubStub(true)
		local R, _, _, _, offered = runtime({ guestSet = club })
		local _, h = inClubHouse(R, "hexa", { seats = { { 0, 0 } } })
		R.step(nil)
		eq(#h.log, 0, "dining: nothing yet")
		h.club = true
		R.step(nil)
		eq(h.log[1], "away:hexa", "in the club: it walks")
		eq(h.walks.hexa.spot, C.GuestSet.front, "to the hand-over point")
		eq(h.walks.hexa.floor, C.GuestSet.floor, "on the club's floor")
		R.step(nil)
		eq(#club.calls, 0, "walking: nothing asked")
		h.walks.hexa.there = true
		R.step(nil)
		eq(h.log[2], "lend:hexa", "there: lent")
		eq(club.calls[1], "start:hexa", "the club asked")
		eq(club.body.model, "Model:hexa", "with its own body: no second HEXA")
		eq(offered["Model:hexa"].open, false, "no prompts on it while the club has it")
		R.step(nil)
		eq(#h.log, 2, "the club has it")
		club.give("hexa")
		R.step(nil)
		eq(h.log[3], "back:hexa", "given back: it rejoins its party")
		eq(offered["Model:hexa"].open, true, "its prompts again")
		R.step(nil)
		eq(#h.log, 3, "one set a visit")
	end
)

test(
	"guestSet: UNBROKEN's members walk to the rail spots (claimed) while the club has HEXA, cheer there, and walk"
		.. " back after",
	function()
		local club = clubStub(true)
		local R, _, _, clock = runtime({ guestSet = club })
		local g, gh = inClubHouse(R, "UNBROKEN", { seats = { { 0, 0 } } })
		local _, h = inClubHouse(R, "hexa", { club = true })
		R.step(nil)
		h.walks.hexa.there = true
		R.step(nil)
		eq(#gh.log, 0, "none before the club has HEXA")
		R.step(nil)
		eq(#gh.log, #g.stars, "every member in walks")
		for i, id in g.stars do
			local w = gh.walks[id]
			eq(w.spot, C.GuestSet.rail[i], id .. " to rail spot " .. i)
			eq(w.floor, C.GuestSet.floor, id .. " on the club's floor")
			eq(w.opts.claim, C.GuestSet.railKey .. i, id .. "'s spot claimed")
			eq(w.opts.venue, C.GuestSet.venue, id .. " into the club")
			w.there = true
		end
		R.step(nil)
		eq(#gh.played, 0, "there: a gap before the first cheer")
		clock.t += C.GuestSet.gap[2]
		R.step(nil)
		eq(#gh.played, #g.stars, "each cheers")
		truthy(table.find(C.GuestSet.moves, gh.played[1]), "one of the rail's moves")
		club.give("hexa")
		R.step(nil)
		for _, id in g.stars do
			eq(logged(gh.log, "back:" .. id), 1, id .. " back to its party")
		end
		eq(logged(h.log, "back:hexa"), 1, "HEXA back")
		R.step(nil)
		eq(#gh.log, 2 * #g.stars, "the rail over")
	end
)

test(
	"guestSet: sent home mid-set the set is stopped, the members go back at once and HEXA leaves with its party once"
		.. " given back; gone stops it too",
	function()
		local club = clubStub(true)
		local R = runtime({ guestSet = club })
		local g, gh = inClubHouse(R, "UNBROKEN", { club = true })
		local v, h = inClubHouse(R, "hexa", { club = true })
		R.step(nil)
		h.walks.hexa.there = true
		R.step(nil)
		R.step(nil)
		R.sendHome("hexa")
		eq(club.calls[2], "stop:hexa", "stopped")
		for _, id in g.stars do
			eq(logged(gh.log, "back:" .. id), 1, id .. " back")
		end
		R.step(nil)
		eq(logged(h.log, "back:hexa"), 0, "the club walks it out first")
		club.give("hexa")
		R.step(nil)
		eq(logged(h.log, "back:hexa"), 1, "given back: with its party's leave")
		R.gone(v)
		eq(#club.calls, 2, "over: gone stops nothing more")
		-- gone mid-set
		local club2 = clubStub(true)
		local R2 = runtime({ guestSet = club2 })
		local v2, h2 = inClubHouse(R2, "hexa", { club = true })
		R2.step(nil)
		h2.walks.hexa.there = true
		R2.step(nil)
		R2.gone(v2)
		eq(club2.calls[2], "revoke:hexa", "its party gone: revoked")
	end
)

test(
	"guestSet: no club, a refused ask, or the party moving on before the hand-over: HEXA stays with its party",
	function()
		local R = runtime({ guestSet = clubStub(false) })
		local _, h = inClubHouse(R, "hexa", { club = true })
		R.step(nil)
		eq(#h.log, 0, "no club: no walk")
		local refusing = clubStub(true)
		refusing.refuse = true
		local R2 = runtime({ guestSet = refusing })
		local _, h2 = inClubHouse(R2, "hexa", { club = true })
		R2.step(nil)
		h2.walks.hexa.there = true
		R2.step(nil)
		eq(table.concat(h2.log, ","), "away:hexa,lend:hexa,back:hexa", "refused: straight back")
		local club = clubStub(true)
		local R3 = runtime({ guestSet = club })
		local _, h3 = inClubHouse(R3, "hexa", { club = true })
		R3.step(nil)
		h3.club = false
		R3.step(nil)
		eq(table.concat(h3.log, ","), "away:hexa,back:hexa", "its party moved on: with it")
		R3.step(nil)
		eq(#club.calls, 0, "never asked")
		local R4 = runtime()
		local _, h4 = inClubHouse(R4, "hexa", { club = true })
		R4.step(nil)
		eq(#h4.log, 0, "no guestSet adapter: nothing")
	end
)

-- ---------------------------------------------------------------- the security's HOLD BACK
test(
	"fans and holdBack: the lobby's bodies listed once, stepped back once per visit, a house with no lobby lists none",
	function()
		local R = runtime()
		R.visit("hexa")
		local v = waitingOf(R, "hexa")
		local h = handle({ stars = { "hexa" } })
		local stepped = {}
		function h.lobby()
			return { "Fan1", "Fan2" }
		end
		function h.stepBack(back, hold)
			table.insert(stepped, back .. ":" .. hold)
			return 2
		end
		R.entered(v, h)
		local fans = R.fans()
		eq(#fans, 1, "one visit with fans standing")
		eq(fans[1].visit, v, "its visit")
		eq(#fans[1].models, 2, "both bodies")
		eq(R.holdBack(v, 3, 4), 2, "two stepped")
		eq(stepped[1], "3:4", "by the asked distance and hold")
		eq(R.holdBack(v, 3, 4), 0, "the same visit is held back once")
		eq(#R.fans(), 0, "and no longer listed")
		local R2 = runtime()
		R2.visit("hexa")
		R2.entered(waitingOf(R2, "hexa"), handle({ stars = { "hexa" } }))
		eq(#R2.fans(), 0, "a handle with no lobby lists none")
	end
)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
