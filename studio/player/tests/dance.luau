-- Offline tests for the players' dances (Kit.Emotes): the wheel's and the DANCE panel's entries resolved against uploaded
-- ids (studio/player/EmoteList.luau), the panel's tabs CLUB, HARD and MORE (studio/player/client/EmotePages.luau), the
-- server's dance session with the paired Jumpstyle, the glowsticks toggle and the pair's placement
-- (studio/player/DanceSession.luau), and the tempo plan with its venue changes (studio/player/client/DancePlay.luau). Run from the repo root:
--     luau studio/player/tests/dance.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Players are plain
-- tables, the tempo module a stand-in with DanceTempo's contract (base, rate, position, scales, scale, hyped, steer,
-- track, downbeat). The Kit's own emotes against the real Kit are checked in studio/npc/tests/kit.luau.
local EmoteList = require("../EmoteList")
local EmoteLimits = require("../EmoteLimits")
local DanceSession = require("../DanceSession")
local DancePlay = require("../client/DancePlay")
local EmotePages = require("../client/EmotePages")
-- the owners of the names follow() reads (DancePlay.Names), both pure Luau
local ClubNames = require("../../club/client/ClubNames")
local SoundNames = require("../../sound/client/SoundNames")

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

-- ---------------------------------------------------------------- id resolution
-- the tests' own emotes: a gesture, a default emote, two dances (one a pair) and a dance outside the dance groups
local EMOTES = {
	DanceGroups = "More,Hard",
	List = {
		{ group = "Gestures", name = "Bow", anim = "Bow", loop = false },
		{ group = "Gestures", name = "Wave", emote = "wave", loop = false },
		{ group = "More", name = "Bounce", anim = "Bounce", loop = true },
		{ group = "Hard", name = "Hakken", anim = "Hakken", loop = true },
		{ group = "Hard", name = "Jump pair", anim = "Jumpstyle", pair = "JumpstyleMirror", loop = true },
	},
}

test("an anim at id 0 or missing is left out; a default emote stays", function()
	local list = EmoteList.resolve(EMOTES, { Bow = 11, Bounce = 0 })
	eq(#list, 2, "slices")
	eq(list[1].name, "Bow", "first")
	eq(list[1].id, 11, "Bow's id")
	eq(list[2].name, "Wave", "second")
	eq(list[2].id, nil, "a default emote has no id")
end)

test("a resolved dance carries its key and its dance flag by group", function()
	local list = EmoteList.resolve(EMOTES, { Bow = 11, Bounce = 12, Hakken = 13 })
	local by = {}
	for _, s in list do
		by[s.name] = s
	end
	eq(by.Bounce.key, "Bounce", "key")
	eq(by.Bounce.dance, true, "Bounce is in a dance group")
	eq(by.Hakken.dance, true, "Hakken is in a dance group")
	eq(by.Bow.dance, false, "Bow is not")
	eq(by.Wave.dance, false, "a default emote is not")
end)

test("the pair entry needs both halves uploaded", function()
	eq(#EmoteList.resolve(EMOTES, { Jumpstyle = 21, JumpstyleMirror = 0 }), 1, "mirror at 0 (only Wave stays)")
	eq(#EmoteList.resolve(EMOTES, { Jumpstyle = 0, JumpstyleMirror = 22 }), 1, "first at 0")
	local list = EmoteList.resolve(EMOTES, { Jumpstyle = 21, JumpstyleMirror = 22 })
	eq(#list, 2, "both uploaded")
	local pair = list[2]
	eq(pair.id, 21, "first half id")
	eq(pair.pairId, 22, "partner half id")
	eq(pair.pair, "JumpstyleMirror", "partner half key")
	eq(pair.key, "Jumpstyle", "key")
end)

test("a default dance on a DANCE tab always stays, with no id and no tempo dance flag (it plays no anim)", function()
	local list = EmoteList.resolve({
		DanceGroups = "More",
		List = { { group = "More", name = "Classic 1", emote = "dance", loop = true } },
	}, {})
	eq(#list, 1, "kept")
	eq(list[1].emote, "dance", "emote")
	eq(list[1].dance, false, "not a tempo dance")
	eq(list[1].id, nil, "no id")
end)

test("the shop's played items: dances on their style's tab, emotes on the page, with item and price", function()
	local catalogue = {
		List = {
			{ id = "cup_a", name = "CUP A", slot = "CUP", price = 150 },
			{ id = "move_a", name = "MOVE A", slot = "MOVE", price = 300 },
			{ id = "emote_a", name = "EMOTE A", slot = "EMOTE", price = 300 },
			{ id = "move_b", name = "MOVE B", slot = "MOVE", price = 300 },
		},
		Anims = { move_a = "MoveA", emote_a = "EmoteA", move_b = "MoveB" },
		Style = { move_a = "Hard", move_b = "Club" },
	}
	local tabs = { { key = "Club" }, { key = "Hard" } }
	local list = EmoteList.shop(catalogue, { MoveA = 31, MoveB = 0 }, { EmoteA = 41 }, tabs, "Page")
	eq(#list, 2, "the item with no animation and the one not uploaded are left out")
	local move, emote = list[1], list[2]
	eq(move.item, "move_a", "the catalogue's order")
	eq(move.group, "Hard", "a dance on its style's tab")
	eq(move.dance, true, "follows the tempo")
	eq(move.loop, true, "loops")
	eq(move.key, "MoveA", "key")
	eq(move.id, 31, "id")
	eq(move.name, "MOVE A", "name")
	eq(move.price, 300, "price")
	eq(emote.group, "Page", "an emote on the page")
	eq(emote.dance, false, "no tempo")
	eq(emote.loop, false, "once")
	eq(emote.id, 41, "id from the emotes")
	catalogue.Style.move_a = "Moon"
	eq(pcall(EmoteList.shop, catalogue, { MoveA = 31 }, {}, tabs, "Page"), false, "a style that is no tab fails")
end)

-- ---------------------------------------------------------------- the DANCE panel's tabs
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

test("the tabs CLUB, HARD and MORE in order, each dance on its tab once, no gesture among them", function()
	local tabs = EmotePages.split(SLICES, TABS)
	local keys = {}
	for _, tab in tabs do
		local names = {}
		for _, slice in tab.slices do
			table.insert(names, slice.name)
		end
		table.insert(keys, tab.group.key .. ":" .. table.concat(names, "+"))
	end
	eq(table.concat(keys, ","), "Club:Jacking,Hard:Hakken+Jumpstyle pair,More:Bounce+Classic 1", "the tabs")
	local seen = {}
	for _, tab in tabs do
		for _, slice in tab.slices do
			eq(seen[slice], nil, slice.name .. " twice")
			seen[slice] = true
			eq(slice.group == "Gestures", false, slice.name .. " is a gesture")
		end
	end
end)

test("the pair entry is found on the HARD tab; a tab without it has none", function()
	local tabs = EmotePages.split(SLICES, TABS)
	local pair = EmotePages.pair(tabs)
	eq(pair and pair.name, "Jumpstyle pair", "the pair")
	eq(pair and pair.group, "Hard", "on HARD")
	eq(EmotePages.pair({ tabs[1], tabs[3] }), nil, "CLUB and MORE hold no pair")
end)

-- ---------------------------------------------------------------- the session
local PAIR = "Jumpstyle"

-- a session over stand-in effects that log what the world was told
local function world(dropHeld)
	local w = { log = {}, sticks = {}, prompts = {}, dances = {} }
	local function note(...)
		table.insert(w.log, table.concat({ ... }, " "))
	end
	w.session = DanceSession.new({
		dropHeld = dropHeld or function() end,
		sticks = function(p)
			w.sticks[p] = (w.sticks[p] or 0) + 1
			note("sticks", p.name)
			return function()
				w.sticks[p] -= 1
				note("unsticks", p.name)
			end
		end,
		offer = function(p, on)
			w.prompts[p] = on
			note("offer", p.name, tostring(on))
		end,
		start = function(first, second)
			note("start", first.name, second.name)
		end,
		solo = function(p)
			note("solo", p.name)
		end,
		-- a list apart from the log, so the log's expectations stay the world's other effects
		dancing = function(p, on)
			table.insert(w.dances, p.name .. " " .. tostring(on))
		end,
	})
	return w
end
local function player(name: string)
	return { name = name }
end

test("a dance is the key reported; none ends it", function()
	local w = world()
	local a = player("a")
	w.session:report(a, "Hakken", false)
	eq(w.session:key(a), "Hakken", "key")
	eq(w.session:role(a), nil, "not offering")
	w.session:report(a, nil, false)
	eq(w.session:key(a), nil, "ended")
end)

test("the sticks toggle on and off without a dance", function()
	local w = world()
	local a = player("a")
	w.session:sticks(a, true)
	eq(w.sticks[a], 1, "on")
	eq(w.session:holding(a), true, "holding")
	eq(w.session:key(a), nil, "no dance")
	w.session:sticks(a, true)
	eq(w.sticks[a], 1, "on twice is one pair")
	w.session:sticks(a, false)
	eq(w.sticks[a], 0, "off")
	eq(w.session:holding(a), false, "not holding")
	w.session:sticks(a, false)
	eq(w.sticks[a], 0, "off twice changes nothing")
end)

test("the sticks stay over a dance, its changes and its end, and toggle off during one", function()
	local w = world()
	local a = player("a")
	w.session:report(a, "Hakken", false)
	w.session:sticks(a, true)
	eq(w.sticks[a], 1, "on over a dance")
	w.session:report(a, "Liquid", false)
	w.session:report(a, "Stomp", false)
	eq(w.sticks[a], 1, "on across dance changes")
	w.session:report(a, nil, false)
	eq(w.sticks[a], 1, "on after the dance ended")
	w.session:report(a, "Jacking", false)
	w.session:sticks(a, false)
	eq(w.sticks[a], 0, "off during a dance")
	eq(w.session:key(a), "Jacking", "the dance carries on")
end)

test("a dance alone never puts the sticks on", function()
	local w = world()
	local a = player("a")
	w.session:report(a, "Liquid", false)
	eq(w.sticks[a], nil, "never")
end)

test("death or leaving takes the sticks off and ends the dance; a walk-off from a pair keeps them", function()
	local w = world()
	local a, b = player("a"), player("b")
	w.session:report(a, "Hakken", false)
	w.session:sticks(a, true)
	w.session:gone(a)
	eq(w.sticks[a], 0, "off at death")
	eq(w.session:key(a), nil, "the dance ended")
	w.session:sticks(b, true)
	w.session:report(b, PAIR, true)
	w.session:leave(b)
	eq(w.sticks[b], 1, "on after a walk-off")
	w.session:gone(b)
	eq(w.sticks[b], 0, "off at leaving")
end)

test("a pair report offers the pair: a prompt, the role offer", function()
	local w = world()
	local a = player("a")
	w.session:report(a, PAIR, true)
	eq(w.session:role(a), DanceSession.ROLE.Offer, "role")
	eq(w.prompts[a], true, "prompt")
end)

test("a join pairs the two: the picker first, the joiner second, one start, the prompt off", function()
	local w = world()
	local a, b = player("a"), player("b")
	w.session:report(a, PAIR, true)
	eq(w.session:join(b, a), true, "joined")
	eq(w.session:role(a), DanceSession.ROLE.First, "picker")
	eq(w.session:role(b), DanceSession.ROLE.Second, "joiner")
	eq(w.session:partner(a), b, "picker's partner")
	eq(w.session:partner(b), a, "joiner's partner")
	eq(w.prompts[a], false, "prompt off")
	eq(w.log[#w.log], "start a b", "the start")
end)

test("a join needs an offer, another player and no pair of the joiner's", function()
	local w = world()
	local a, b, c = player("a"), player("b"), player("c")
	eq(w.session:join(b, a), false, "picker not dancing")
	w.session:report(a, "Hakken", false)
	eq(w.session:join(b, a), false, "picker not offering")
	w.session:report(a, PAIR, true)
	eq(w.session:join(a, a), false, "oneself")
	eq(w.session:join(b, a), true, "joined")
	eq(w.session:join(c, a), false, "the offer is taken")
	w.session:report(c, PAIR, true)
	eq(w.session:join(b, c), false, "the joiner is already paired")
end)

test("a successful JOIN cancels a queued dance change while a refused JOIN leaves it due", function()
	for _, accepted in { false, true } do
		local gap = 1
		local queue = EmoteLimits.playing(gap)
		local w = world(queue.stop)
		local a, b = player("owner"), player("joiner")
		local applied = queue.report(b, { key = "first", pair = false }, 0)
		w.session:report(b, applied.key, applied.pair)
		local _, wait = queue.report(b, { key = "later", pair = false }, 0)
		assert(wait ~= nil, "switch did not queue")
		w.session:report(a, PAIR, accepted)
		eq(w.session:join(b, a), accepted, "join verdict")
		local due = queue.due(b, gap)
		if due ~= nil then
			w.session:report(b, due.key, due.pair)
		end
		eq(w.session:key(b), if accepted then PAIR else "later", "latest accepted selection")
	end
end)

test("a joiner's own earlier dance and offer end when they join; their sticks stay", function()
	local w = world()
	local a, b = player("a"), player("b")
	w.session:report(b, "Liquid", false)
	w.session:sticks(b, true)
	w.session:report(a, PAIR, true)
	w.session:join(b, a)
	eq(w.session:key(b), PAIR, "the joiner dances the pair")
	eq(w.sticks[b], 1, "sticks on")
	local c, d = player("c"), player("d")
	w.session:report(d, PAIR, true)
	w.session:report(c, PAIR, true)
	w.session:join(d, c)
	eq(w.prompts[d], false, "the joiner's own prompt")
	eq(w.session:role(d), DanceSession.ROLE.Second, "joined")
end)

test("the mover leaves; the other carries on solo, offering the pair again", function()
	local w = world()
	local a, b = player("a"), player("b")
	w.session:report(a, PAIR, true)
	w.session:join(b, a)
	w.session:leave(b)
	eq(w.session:key(b), nil, "the mover's dance ended")
	eq(w.session:role(a), DanceSession.ROLE.Offer, "the other offers again")
	eq(w.prompts[a], true, "prompt back")
	eq(w.log[#w.log], "solo a", "told to carry on")
	eq(w.session:partner(a), nil, "no partner")
end)

test("when the picker leaves, the joiner carries on as the picker, and a new join works", function()
	local w = world()
	local a, b, c = player("a"), player("b"), player("c")
	w.session:report(a, PAIR, true)
	w.session:join(b, a)
	w.session:leave(a)
	eq(w.session:role(b), DanceSession.ROLE.Offer, "the joiner is now offering")
	eq(w.prompts[b], true, "prompt on the joiner")
	eq(w.log[#w.log], "solo b", "told")
	eq(w.session:join(c, b), true, "a third joins")
	eq(w.session:role(b), DanceSession.ROLE.First, "now the first")
	eq(w.session:role(c), DanceSession.ROLE.Second, "second")
end)

test("a report of no dance by a paired player ends the pair like a leave", function()
	local w = world()
	local a, b = player("a"), player("b")
	w.session:report(a, PAIR, true)
	w.session:join(b, a)
	w.session:report(a, nil, false)
	eq(w.session:role(b), DanceSession.ROLE.Offer, "carries on")
end)

test("dancing: once as a dance begins and once as it ends, not at a change of dance", function()
	local w = world()
	local a = player("a")
	w.session:report(a, "Hakken", false)
	w.session:report(a, PAIR, true)
	w.session:report(a, nil, false)
	w.session:report(a, nil, false)
	eq(table.concat(w.dances, ","), "a true,a false", "one change each way")
end)

test("dancing: a joiner already dancing stays on; one not dancing begins; a leaver of the pair ends", function()
	local w = world()
	local a, b, c = player("a"), player("b"), player("c")
	w.session:report(a, PAIR, true)
	w.session:report(b, "Hakken", false)
	w.session:join(b, a)
	eq(table.concat(w.dances, ","), "a true,b true", "b's join over its own dance is no change")
	w.session:leave(a)
	eq(table.concat(w.dances, ","), "a true,b true,a false", "a ends; b carries on")
	w.session:join(c, b)
	w.session:gone(c)
	eq(table.concat(w.dances, ","), "a true,b true,a false,c true,c false", "c joins from nothing, then goes")
end)

test("a solo offerer leaving takes the prompt away", function()
	local w = world()
	local a = player("a")
	w.session:report(a, PAIR, true)
	w.session:leave(a)
	eq(w.prompts[a], false, "prompt off")
	eq(w.session:role(a), nil, "no role")
end)

test("paired lists the offering and the paired, not the others", function()
	local w = world()
	local a, b, c = player("a"), player("b"), player("c")
	w.session:report(c, "Stomp", false)
	w.session:report(a, PAIR, true)
	eq(#w.session:paired(), 1, "the offerer")
	w.session:join(b, a)
	eq(#w.session:paired(), 2, "the pair")
end)

test("paired into a buffer clears it, fills it and returns it", function()
	local w = world()
	local a, b = player("a"), player("b")
	local buffer = { "stale", "stale", "stale" }
	w.session:report(a, PAIR, true)
	eq(w.session:paired(buffer), buffer, "the same table back")
	eq(#buffer, 1, "the offerer only, the stale entries cleared")
	eq(buffer[1], a, "the offerer")
	w.session:join(b, a)
	eq(#w.session:paired(buffer), 2, "the pair")
	w.session:leave(a)
	w.session:leave(b)
	eq(#w.session:paired(buffer), 0, "empty once both have left")
end)

-- the pair's placement: stand-in numbers (a gap, a reach), not Kit.Emotes'
local GAP, RANGE, SLACK = 3, 10, 2

test("a join is in reach up to PairRange + PairSlack, in three dimensions", function()
	eq(DanceSession.inReach(0, 0, 0, RANGE, SLACK), true, "on the spot")
	eq(DanceSession.inReach(RANGE + SLACK, 0, 0, RANGE, SLACK), true, "at the edge")
	eq(DanceSession.inReach(0, 0, -(RANGE + SLACK + 0.01), RANGE, SLACK), false, "just beyond")
	eq(DanceSession.inReach(8, 8, 0, RANGE, SLACK), true, "diagonal, inside")
	eq(DanceSession.inReach(8, 8, 8, RANGE, SLACK), false, "diagonal with height, beyond")
end)

test("the joiner stands PairGap along the picker's flat look, at their own height, facing the picker", function()
	local sx, sy, sz, fx, fy, fz = DanceSession.pairStand(10, 20, 1, 0, 2, GAP)
	eq(sx, 10 + GAP, "stand x along +X")
	eq(sy, 2, "stand at the joiner's height")
	eq(sz, 20, "stand z")
	eq(fx, 10, "face the picker's x")
	eq(fy, 2, "face at the joiner's height")
	eq(fz, 20, "face the picker's z")
	-- a look with a slope: its flat part, normalised
	sx, sy, sz = DanceSession.pairStand(0, 0, 3, -4, 0, GAP)
	eq(math.abs(sx - 3 / 5 * GAP) < 1e-9, true, "stand x on the flat unit look")
	eq(math.abs(sz + 4 / 5 * GAP) < 1e-9, true, "stand z on the flat unit look")
	eq(sy, 0, "stand y")
end)

test("a picker looking straight up or down sets the joiner along +Z", function()
	local sx, _, sz = DanceSession.pairStand(1, 2, 0, 0, 0, GAP)
	eq(sx, 1, "x unchanged")
	eq(sz, 2 + GAP, "+Z")
end)

-- ---------------------------------------------------------------- the tempo plan
-- DanceTempo's contract, with stand-in numbers: base is 100, nil for NO_BEAT (a name DanceBeats lacks, as Roblox's
-- default dance); a normal night's rate is bpm over the base (1 with no bpm); hyped it is HYPED times that; with a
-- step, the step times bpm over the base, hyped or not. scales: Hakken (double time, its HardCycle HYPED) offers
-- STEPS, a slow move all but the top, no bpm { 1 }; scale picks the nearest step (the larger on a tie), and with no
-- slider value Hakken's HYPED while hyped, else 1. hyped is the event or the track HARD; position is the seconds since
-- the downbeat at the rate; steer records its call
local HYPED, HARD, BASE, NO_BEAT, DOUBLE = 2, "Hard", 100, "dance", "Hakken"
local STEPS = { 0.5, 1, 1.5, HYPED }
local tempo = {}
tempo.base = function(name)
	return if name == NO_BEAT then nil else BASE
end
tempo.rate = function(name, bpm, hyped, scale)
	if not (bpm and tempo.base(name)) then
		return 1
	end
	return bpm / BASE * (scale or if hyped then HYPED else 1)
end
tempo.scales = function(name, bpm)
	if not bpm then
		return { 1 }
	end
	return if name == DOUBLE then STEPS else table.move(STEPS, 1, #STEPS - 1, 1, {})
end
tempo.scale = function(name, bpm, slider, hyped)
	local steps = tempo.scales(name, bpm)
	if slider == nil then
		return if hyped and table.find(steps, HYPED) then HYPED else 1
	end
	local best = steps[1]
	for _, s in steps do
		if math.abs(slider - s) <= math.abs(slider - best) then
			best = s
		end
	end
	return best
end
tempo.hyped = function(eventOn, key)
	return eventOn or key == HARD
end
tempo.position = function(name, bpm, seconds, downbeat, hyped, scale)
	return (seconds - downbeat) * tempo.rate(name, bpm, hyped, scale)
end

test(
	"a club track in the club: the slider's nearest step times the track's tempo, started on the beat at it",
	function()
		local speed, offset, scale = DancePlay.plan(tempo, true, "Hakken", 0.73, 1, false, 150, 40, 10)
		eq(scale, 0.5, "0.73 is nearest half time")
		eq(speed, 0.75, "speed")
		eq(offset, 30 * 0.75, "offset")
		speed, _, scale = DancePlay.plan(tempo, true, "Hakken", 1.4, 1, false, 150, 40, 10)
		eq(scale, 1.5, "1.4 is nearest 1.5")
		eq(speed, 2.25, "1.5 times the tempo")
		_, _, scale = DancePlay.plan(tempo, true, "Hakken", nil, 1, false, 150, 40, 10)
		eq(scale, 1, "untouched on a club track: 1x")
	end
)

test("hyped in the club: the steps on the move's own beats, untouched a double-time move's HardCycle", function()
	local speed, offset, scale = DancePlay.plan(tempo, true, "Hakken", nil, 1, true, 150, 40, 10)
	eq(scale, HYPED, "untouched: the HardCycle step")
	eq(speed, 1.5 * HYPED, "the crowd's rate")
	eq(offset, 30 * 1.5 * HYPED, "on the beat")
	speed, offset, scale = DancePlay.plan(tempo, true, "Hakken", 1, 1, true, 150, 40, 10)
	eq(scale, 1, "1x: its own beats")
	eq(speed, 1.5, "the track's tempo")
	eq(offset, 30 * 1.5, "on the beat at 1x")
	_, _, scale = DancePlay.plan(tempo, true, "BerlinSway", nil, 1, true, 150, 40, 10)
	eq(scale, 1, "a slow move untouched: 1x")
	_, _, scale = DancePlay.plan(tempo, true, "BerlinSway", 2, 1, true, 150, 40, 10)
	eq(scale, 1.5, "a slow move's top: 1.5x")
end)

test("in the club with no bpm the move plays at its one step, 1x, and the start stays", function()
	local speed, offset = DancePlay.plan(tempo, true, "Hakken", 1.2, 1, false, nil, 40, 10)
	eq(speed, 1, "speed")
	eq(offset, nil, "offset")
	speed, offset = DancePlay.plan(tempo, true, "Hakken", 1, 1, false, 140, nil, 10)
	eq(offset, nil, "no track time: no offset")
	speed, offset = DancePlay.plan(tempo, true, "Hakken", 1, 1, false, 140, 40, nil)
	eq(offset, nil, "no downbeat: no offset")
end)

test(
	"outside the club the slider is smooth: 0.73 gives 0.73, no offset, whatever the hype; untouched the default",
	function()
		local speed, offset, scale = DancePlay.plan(tempo, false, "Hakken", 0.73, 1, true, 150, 40, 10)
		eq(speed, 0.73, "speed: the slider's")
		eq(offset, nil, "offset")
		eq(scale, nil, "no step")
		speed = DancePlay.plan(tempo, false, "Hakken", nil, 1, true, 150, 40, 10)
		eq(speed, 1, "untouched: the default")
	end
)

test(
	"a dance with no beat (Roblox's default) plays at the slider's speed in the club, hyped or not, unplaced",
	function()
		for _, hyped in { false, true } do
			local speed, offset, scale = DancePlay.plan(tempo, true, NO_BEAT, 1.5, 1, hyped, 150, 40, 10)
			eq(speed, 1.5, "speed: the slider's")
			eq(offset, nil, "no beat start")
			eq(scale, nil, "no beat cycle")
		end
	end
)

test("the speed label: each step and a smooth value", function()
	eq(DancePlay.label(0.5), "0.5×", "half time")
	eq(DancePlay.label(1), "1.0×", "1x")
	eq(DancePlay.label(1.5), "1.5×", "1.5x")
	eq(DancePlay.label(2), "2.0×", "2x")
	eq(DancePlay.label(0.73), "0.73×", "a smooth value")
end)

test("a pair's loop position follows the server clock at the track's speed, wrapping", function()
	eq(DancePlay.position(100, 101, 1, 2), 1, "one second in")
	eq(DancePlay.position(100, 103, 1, 2), 1, "wrapped")
	eq(DancePlay.position(100, 101, 2, 4), 2, "double speed")
	eq(DancePlay.position(100, 99, 1, 2), 0, "before the start")
	eq(DancePlay.position(100, 105, 1, 0), 0, "no length")
end)

-- follow() over a stand-in environment: a track that records its speed and position, attributes, signals
local function signal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			table.insert(handlers, fn)
			return { Disconnect = function() end }
		end,
		fire = function()
			for _, fn in handlers do
				fn()
			end
		end,
	}
end

local LOCK_TICK = 0.5 -- the stand-in ClubLife's LockTick (the stand-in every() ignores it)

local function stage(inClub: boolean, attributes: { [string]: any })
	attributes[ClubNames.Config.LockTick] = LOCK_TICK
	local speedChanged, clubChanged, eventChanged = signal(), signal(), signal()
	local slider = 1
	local e = { inClub = inClub, now = 205, event = false, key = "Key", steered = {}, ticks = {} }
	e.env = {
		tempo = {
			base = tempo.base,
			rate = tempo.rate,
			scale = tempo.scale,
			scales = tempo.scales,
			hyped = tempo.hyped,
			position = tempo.position,
			steer = function(track, name, bpm, seconds, downbeat, hyped, scale)
				table.insert(e.steered, {
					track = track,
					name = name,
					bpm = bpm,
					seconds = seconds,
					downbeat = downbeat,
					hyped = hyped,
					scale = scale,
				})
			end,
			track = function()
				return e.key, 40
			end,
			downbeat = function()
				return 10
			end,
		},
		life = {
			GetAttribute = function(_, name)
				return attributes[name]
			end,
		},
		player = {
			GetAttribute = function()
				return slider
			end,
			GetAttributeChangedSignal = function()
				return speedChanged
			end,
		},
		music = function()
			return {
				GetAttributeChangedSignal = function()
					return signal()
				end,
			}
		end,
		inClub = function()
			return e.inClub
		end,
		clubChanged = clubChanged,
		eventOn = function()
			return e.event
		end,
		eventChanged = eventChanged,
		now = function()
			return e.now
		end,
		every = function(_, fn)
			table.insert(e.ticks, fn)
			return function()
				table.remove(e.ticks, table.find(e.ticks, fn))
			end
		end,
		speedAttribute = "DanceSpeed",
		speedDefault = 1,
		tempoPrefix = "Tempo_",
		cuePrefix = "CueMap_",
		names = {
			Track = SoundNames.Attr.Track,
			TrackStart = SoundNames.Attr.TrackStart,
			LockTick = ClubNames.Config.LockTick,
		},
		-- no player DJ zone, so no on-air composer (the on-air tests give their own)
		zoneOf = function()
			return nil
		end,
	}
	e.track = {
		Length = 2,
		TimePosition = 0,
		speed = nil,
		AdjustSpeed = function(self, v)
			self.speed = v
		end,
	}
	e.setSlider = function(v)
		slider = v
		speedChanged.fire()
	end
	e.setClub = function(on)
		e.inClub = on
		clubChanged.fire()
	end
	e.setEvent = function(on)
		e.event = on
		eventChanged.fire()
	end
	e.tick = function()
		for _, fn in table.clone(e.ticks) do
			fn()
		end
	end
	return e
end

test("follow sets the speed and the beat position in the club, and re-sets both with the slider", function()
	local e = stage(true, { Tempo_Key = 150, CueMap_Key = "10.00 drop" })
	local dance = DancePlay.new(e.env)
	dance.follow(e.track, "Hakken")
	eq(e.track.speed, 1.5, "speed")
	eq(e.track.TimePosition, 45, "on the beat")
	e.setSlider(0.5)
	eq(e.track.speed, 0.75, "speed at half time")
	eq(e.track.TimePosition, 30 * 0.75, "re-landed on the beat")
	e.setClub(false)
	eq(e.track.speed, 0.5, "speed outside the club: the slider's on the base tempo")
end)

test("follow with no tempo attribute leaves the speed at the slider's and the position where it is", function()
	local e = stage(true, { CueMap_Key = "10.00 drop" })
	local dance = DancePlay.new(e.env)
	dance.follow(e.track, "Hakken")
	eq(e.track.speed, 1, "speed")
	eq(e.track.TimePosition, 0, "position")
end)

test("a pair's start outside the club comes from the server clock", function()
	local e = stage(false, {})
	local dance = DancePlay.new(e.env)
	dance.follow(e.track, "Jumpstyle", { startedAt = 200 })
	eq(e.track.speed, 1, "speed")
	eq(e.track.TimePosition, 1, "five seconds in on a two second loop")
	local f = stage(false, {})
	DancePlay.new(f.env).follow(f.track, "Jumpstyle", { position = 0.5 })
	eq(f.track.TimePosition, 0.5, "a given position")
end)

test("a pair's dance ignores the slider, in the club and when it changes; solo it follows it again", function()
	local e = stage(true, { Tempo_Key = 150, CueMap_Key = "10.00 drop" })
	local dance = DancePlay.new(e.env)
	e.setSlider(0.5)
	dance.follow(e.track, "Jumpstyle", { startedAt = 200 })
	eq(e.track.speed, 1.5, "the pair's speed is the tempo's alone")
	eq(e.track.TimePosition, 45, "on the beat")
	e.setSlider(2)
	eq(e.track.speed, 1.5, "unmoved by the slider")
	dance.follow(e.track, "Jumpstyle", nil)
	eq(e.track.speed, 2.25, "solo, the slider applies: a slow move's top step, 1.5x")
end)

test("follow while hyped: the slider's step, on the beat, re-landed as the event or the slider changes", function()
	local e = stage(true, { Tempo_Hard = 150, CueMap_Hard = "10.00 drop", Tempo_Key = 150, CueMap_Key = "10.00 drop" })
	e.key = HARD
	local dance = DancePlay.new(e.env)
	e.setSlider(nil)
	dance.follow(e.track, "Hakken")
	eq(e.track.speed, 1.5 * HYPED, "a hard track, untouched: the HardCycle step, as the crowd")
	local shown, steps = dance.reading("Hakken")
	eq(shown, HYPED, "the slider shows the HardCycle step")
	eq(table.concat(steps :: { number }, ","), table.concat(STEPS, ","), "its notches")
	e.setSlider(0.5)
	eq(e.track.speed, 1.5 * 0.5, "the slider at half time")
	eq(e.track.TimePosition, 30 * 1.5 * 0.5, "on the beat at half time")
	eq(dance.reading("Hakken"), 0.5, "the slider shows half time")
	e.setSlider(1.2)
	eq(e.track.speed, 1.5, "the slider moved to 1x")
	eq(e.track.TimePosition, 30 * 1.5, "re-landed on the beat")
	eq(dance.reading("Hakken"), 1, "the slider shows 1x")
	local f = stage(true, { Tempo_Key = 150, CueMap_Key = "10.00 drop" })
	local other = DancePlay.new(f.env)
	f.setSlider(nil)
	other.follow(f.track, "Hakken")
	eq(f.track.speed, 1.5, "a club track on a normal night, untouched: 1x")
	f.setSlider(1.2)
	eq(other.reading("Hakken"), 1, "a normal night in the club: the slider shows its step")
	f.setSlider(nil)
	f.setEvent(true)
	eq(f.track.speed, 1.5 * HYPED, "the event starts: the HardCycle step")
	eq(f.track.TimePosition, 30 * 1.5 * HYPED, "re-landed on the beat")
	f.setEvent(false)
	eq(f.track.speed, 1.5, "the event ends")
	f.setClub(false)
	f.setSlider(0.73)
	eq(other.reading("Hakken"), 0.73, "outside the club: the slider shows its value")
	f.setSlider(nil)
	local _, none = other.reading("Hakken")
	eq(other.reading("Hakken"), 1, "untouched outside: the default")
	eq(none, nil, "no notches outside")
end)

test(
	"the lock steers the dance while hyped in the club, never on a normal night or outside, and stops with it",
	function()
		local e =
			stage(true, { Tempo_Hard = 150, CueMap_Hard = "10.00 drop", Tempo_Key = 150, CueMap_Key = "10.00 drop" })
		local dance = DancePlay.new(e.env)
		local handle = dance.follow(e.track, "Hakken")
		e.tick()
		eq(#e.steered, 0, "a normal night: no lock")
		e.key = HARD
		e.setSlider(2)
		e.tick()
		eq(#e.steered, 1, "hyped: locked")
		local s = e.steered[1]
		eq(s.track, e.track, "the track")
		eq(s.hyped, true, "hyped")
		eq(s.scale, 2, "at the slider's beat cycle")
		eq(s.seconds, 40, "the track's time")
		eq(s.downbeat, 10, "the downbeat")
		e.inClub = false
		e.tick()
		eq(#e.steered, 1, "outside the club: no lock")
		e.inClub = true
		handle.stop()
		e.tick()
		eq(#e.steered, 1, "stopped")
	end
)

test(
	"a dance with no beat while hyped in the club: the slider's speed, never locked, the slider reads its value",
	function()
		local e = stage(true, { Tempo_Hard = 150, CueMap_Hard = "10.00 drop" })
		e.key = HARD
		local dance = DancePlay.new(e.env)
		e.setSlider(1.5)
		dance.follow(e.track, NO_BEAT)
		eq(e.track.speed, 1.5, "the slider's speed")
		eq(e.track.TimePosition, 0, "where it starts")
		e.tick()
		eq(#e.steered, 0, "no lock")
		eq(dance.reading(NO_BEAT), 1.5, "the slider reads its value")
	end
)

-- a track whose animation arrives after `after` waits of `step` seconds each: its Length 0 until then
local function arriving(track, after: number, step: number, length: number): () -> number
	local waits = 0
	return function()
		waits += 1
		if waits >= after then
			track.Length = length
		end
		return step
	end
end

test("loaded: waits for the animation's Length, at most its bound", function()
	local track = { Length = 0 }
	eq(DancePlay.loaded(track, 5, arriving(track, 3, 0.1, 3.4)), true, "arrives within the bound")
	eq(track.Length, 3.4, "the whole emote's length")
	local late = { Length = 0 }
	local waits = 0
	eq(
		DancePlay.loaded(late, 1, function()
			waits += 1
			return 0.25
		end),
		false,
		"never arrives"
	)
	eq(waits, 4, "waited the bound, no more")
	eq(
		DancePlay.loaded({ Length = 2 }, 5, function()
			error("a loaded track waits")
		end),
		true,
		"already loaded: no wait"
	)
end)

test("follow places a dance again once its animation has loaded; not after stop", function()
	local e = stage(false, {})
	e.track.Length = 0
	e.env.loadWait = 5
	e.env.wait = arriving(e.track, 2, 0.1, 2)
	local later
	e.env.spawn = function(fn)
		later = fn
	end
	local handle = DancePlay.new(e.env).follow(e.track, "Jumpstyle", { startedAt = 200 })
	eq(e.track.TimePosition, 0, "no length yet: the loop's start")
	later()
	eq(e.track.TimePosition, 1, "loaded: five seconds in on a two second loop")
	local f = stage(false, {})
	f.track.Length = 0
	f.env.loadWait = 5
	f.env.wait = arriving(f.track, 2, 0.1, 2)
	f.env.spawn = function(fn)
		later = fn
	end
	DancePlay.new(f.env).follow(f.track, "Jumpstyle", { startedAt = 200 }).stop()
	later()
	eq(f.track.TimePosition, 0, "stopped first: left alone")
	local g = stage(false, {})
	g.env.spawn = function()
		error("a loaded track waits")
	end
	DancePlay.new(g.env).follow(g.track, "Jumpstyle", { startedAt = 200 })
	eq(g.track.TimePosition, 1, "already loaded: placed once")
	handle.stop()
end)

-- a stand-in AudioPlayer: its own attribute signals, each counted while connected
local function audioPlayer()
	local a = { connected = 0, signals = {} }
	function a.GetAttributeChangedSignal(_, attribute)
		local handlers = {}
		a.signals[attribute] = handlers
		return {
			Connect = function(_, fn)
				table.insert(handlers, fn)
				a.connected += 1
				return {
					Disconnect = function()
						table.remove(handlers, table.find(handlers, fn))
						a.connected -= 1
					end,
				}
			end,
		}
	end
	return a
end

-- a stage with two venues: each with its own Configuration, player and hard track
local function venueStage()
	local eclipseLife = { [ClubNames.Config.LockTick] = LOCK_TICK, Tempo_Key = 150, CueMap_Key = "10.00 drop" }
	local stadiumLife = { Tempo_Key = 75, CueMap_Key = "20.00 drop" }
	local function config(attributes)
		return {
			GetAttribute = function(_, name)
				return attributes[name]
			end,
		}
	end
	local e = stage(true, eclipseLife)
	e.venue = "eclipse"
	e.lives = { eclipse = config(eclipseLife), stadium = config(stadiumLife) }
	e.audio = { eclipse = audioPlayer(), stadium = audioPlayer() }
	e.hards = { stadium = { "StadiumHard" } }
	e.hypedHards = {}
	e.gridVenues = {}
	e.env.venue = function()
		return e.venue
	end
	e.env.lifeHere = function()
		return e.lives[e.venue]
	end
	e.env.music = function()
		return e.audio[e.venue]
	end
	e.env.hard = function()
		return e.hards[e.venue]
	end
	local hyped = e.env.tempo.hyped
	e.env.tempo.hyped = function(event, key, hard)
		table.insert(e.hypedHards, if hard ~= nil then hard else false)
		return hyped(event, key)
	end
	e.env.tempo.grid = function(_key, venue)
		table.insert(e.gridVenues, venue)
		return nil
	end
	e.move = function(venue, inClub)
		e.venue = venue
		e.setClub(inClub)
	end
	return e
end

test("a dance reads the venue's tempo and cue map, and passes its venue to grid and its hard set to hyped", function()
	local e = venueStage()
	e.venue = "stadium"
	DancePlay.new(e.env).follow(e.track, "Hakken")
	eq(e.track.speed, tempo.rate("Hakken", 75, false, tempo.scale("Hakken", 75, 1, false)), "the stadium's tempo")
	eq(e.gridVenues[1], "stadium", "grid's venue")
	eq(e.hypedHards[1], e.hards.stadium, "hyped's hard set")
	e = venueStage()
	DancePlay.new(e.env).follow(e.track, "Hakken")
	eq(e.hypedHards[1], false, "ECLIPSE: no hard set, the published one")
end)

test("no env.venue: the life and the music as given, grid and hyped with no venue", function()
	local e = stage(true, { Tempo_Key = 150, CueMap_Key = "10.00 drop" })
	local gridArg = "unset"
	e.env.tempo.grid = function(_key, venue)
		gridArg = venue
		return nil
	end
	DancePlay.new(e.env).follow(e.track, "Hakken")
	eq(e.track.speed, 1.5, "speed from env.life")
	eq(gridArg, nil, "no venue")
end)

test("a venue change mid-dance moves the music's watch and lands on the new venue's beat", function()
	local e = venueStage()
	local handle = DancePlay.new(e.env).follow(e.track, "Hakken")
	eq(e.audio.eclipse.connected, 2, "watching ECLIPSE's player")
	e.track.TimePosition = -1
	e.move("stadium", true)
	eq(e.audio.eclipse.connected, 0, "ECLIPSE's player let go")
	eq(e.audio.stadium.connected, 2, "the stadium's player watched")
	eq(e.track.TimePosition ~= -1, true, "placed on the stadium's beat")
	handle.stop()
	eq(e.audio.stadium.connected, 0, "stop lets go of the player")
end)

test("the same venue's clubChanged is as before: re-speeded, not placed, the watch kept", function()
	local e = venueStage()
	DancePlay.new(e.env).follow(e.track, "Hakken")
	e.track.TimePosition = -1
	e.setClub(false)
	eq(e.track.TimePosition, -1, "leaving keeps its place")
	eq(e.track.speed, 1, "the slider's speed outside")
	eq(e.audio.eclipse.connected, 2, "the watch kept")
	e.setClub(true)
	eq(e.track.TimePosition, -1, "entering keeps its place")
end)

test("leaving a venue for outside moves the watch to ECLIPSE's and does not place", function()
	local e = venueStage()
	e.venue = "stadium"
	DancePlay.new(e.env).follow(e.track, "Hakken")
	e.track.TimePosition = -1
	e.move("eclipse", false)
	eq(e.audio.stadium.connected, 0, "the stadium's player let go")
	eq(e.audio.eclipse.connected, 2, "ECLIPSE's watched")
	eq(e.track.TimePosition, -1, "not placed outside")
	eq(e.track.speed, 1, "the slider's speed")
end)

test("music arriving after the start is taken up at the lock's tick, in a venue alone", function()
	local e = venueStage()
	e.venue = "stadium"
	local arriving = e.audio.stadium
	e.audio.stadium = nil
	DancePlay.new(e.env).follow(e.track, "Hakken")
	e.inClub = false
	e.audio.stadium = arriving
	e.tick()
	eq(arriving.connected, 0, "outside: not taken up")
	e.inClub = true
	e.track.TimePosition = -1
	e.tick()
	eq(arriving.connected, 2, "watched")
	eq(e.track.TimePosition ~= -1, true, "placed on its beat")
	e.track.TimePosition = -1
	e.tick()
	eq(arriving.connected, 2, "once")
	eq(e.track.TimePosition, -1, "not placed again")
end)

-- the player DJ's deck on air (brief 61 item 146): a venue stage whose zones each have a composer stand-in, which gives
-- e.deck (with key e.deckKey) while it is set, else the house; e.composers counts the composers asked, e.stopped those
-- cleaned, by zone
local ZONES = { eclipse = "EclipseZone", stadium = "StadiumZone" }
local function airStage()
	local e = venueStage()
	e.deck, e.deckKey = nil, nil
	e.composers, e.stopped = {}, {}
	e.env.zoneOf = function(venue)
		return ZONES[if venue ~= nil then venue else "eclipse"]
	end
	e.env.onAir = function(zone)
		e.composers[zone] = (e.composers[zone] or 0) + 1
		local composer = function(house, prepare)
			eq(prepare("Key"), true, "a dance prepares nothing")
			return function()
				if e.deck ~= nil then
					return e.deck, e.deckKey
				end
				return house()
			end
		end
		return composer, function()
			e.stopped[zone] = (e.stopped[zone] or 0) + 1
		end
	end
	return e
end
-- the speed and place the stand-in tempo gives Hakken at bpm, the song's time and downbeat, untouched slider, not hyped
local function expected(bpm, seconds, downbeat)
	local scale = tempo.scale("Hakken", bpm, 1, false)
	return tempo.rate("Hakken", bpm, false, scale), tempo.position("Hakken", bpm, seconds, downbeat, false, scale)
end

test("on air: a dance follows the deck's track, time and speed", function()
	local e = airStage()
	e.deck, e.deckKey = { TimePosition = 52, PlaybackSpeed = 1.12 }, "Key"
	DancePlay.new(e.env).follow(e.track, "Hakken")
	eq(e.composers.EclipseZone, 1, "one composer for ECLIPSE's zone")
	local bpm, seconds, downbeat = DancePlay.onTempo(150, 52, 10, 1.12)
	local speed, place = expected(bpm, seconds, downbeat)
	eq(e.track.speed, speed, "the deck's tempo at its speed")
	eq(e.track.TimePosition, place, "on the deck's beat")
	eq(bpm, 150 * 1.12, "bpm x speed")
	eq(seconds, 52 / 1.12, "seconds / speed")
	eq(downbeat, 10 / 1.12, "downbeat / speed")
	local same = table.pack(DancePlay.onTempo(150, 52, 10, 1))
	eq(same[1] == 150 and same[2] == 52 and same[3] == 10, true, "speed 1: as given")
end)

test("on air: the slider's reading takes the deck's track while a dance follows it", function()
	local e = airStage()
	e.lives.eclipse.GetAttribute = (function(attributes)
		return function(_, name)
			return attributes[name]
		end
	end)({ [ClubNames.Config.LockTick] = LOCK_TICK, Tempo_Key = 150, Tempo_Hard = 150, CueMap_Hard = "10.00 drop" })
	local dance = DancePlay.new(e.env)
	e.setSlider(nil)
	eq(dance.reading("Hakken"), 1, "no session: the house's club track, 1x")
	e.deck, e.deckKey = { TimePosition = 52, PlaybackSpeed = 1 }, HARD
	local handle = dance.follow(e.track, "Hakken")
	eq(dance.reading("Hakken"), HYPED, "following the deck's hard track: the HardCycle step")
	handle.stop()
	eq(dance.reading("Hakken"), 1, "the session stopped: the house again")
end)

test("on air: with no deck the dance takes the house's path, as with no composer", function()
	local e = airStage()
	DancePlay.new(e.env).follow(e.track, "Hakken")
	local plain = venueStage()
	DancePlay.new(plain.env).follow(plain.track, "Hakken")
	eq(e.track.speed, plain.track.speed, "the house's speed")
	eq(e.track.TimePosition, plain.track.TimePosition, "the house's place")
	e.deck, e.deckKey = { TimePosition = 52, PlaybackSpeed = 1 }, nil
	e.tick()
	eq(e.track.speed, 1, "a deck with no key: no tempo")
end)

test(
	"on air: the source switching mid-session re-places the dance; a zone change and stop clean the composer",
	function()
		local e = airStage()
		local handle = DancePlay.new(e.env).follow(e.track, "Hakken")
		local houseSpeed, housePlace = e.track.speed, e.track.TimePosition
		e.deck, e.deckKey = { TimePosition = 52, PlaybackSpeed = 1.12 }, "Key"
		e.tick()
		local speed, place = expected(DancePlay.onTempo(150, 52, 10, 1.12))
		eq(e.track.speed, speed, "the deck came: its tempo")
		eq(e.track.TimePosition, place, "on its beat")
		e.deck, e.deckKey = nil, nil
		e.track.TimePosition = -1
		e.tick()
		eq(e.track.speed, houseSpeed, "the deck went: the house's tempo")
		eq(e.track.TimePosition, housePlace, "on the house's beat")
		e.move("stadium", true)
		eq(e.stopped.EclipseZone, 1, "ECLIPSE's composer cleaned at the zone change")
		eq(e.composers.StadiumZone, 1, "the stadium's composer asked")
		e.move("stadium", false)
		eq(e.composers.StadiumZone, 1, "the same zone: no new composer")
		handle.stop()
		eq(e.stopped.StadiumZone, 1, "stop cleans the session's composer")
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
