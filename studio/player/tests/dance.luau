-- Offline tests for the players' dances (Kit.Emotes): the wheel's and the DANCE panel's entries resolved against uploaded
-- ids (studio/player/EmoteList.luau), the panel's tabs CLUB, HARD and MORE (studio/player/client/EmotePages.luau), the
-- server's dance session with the paired Jumpstyle and the glowsticks toggle
-- (studio/player/DanceSession.luau), and the tempo plan (studio/player/client/DancePlay.luau). Run from the repo root:
--     luau studio/player/tests/dance.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Players are plain
-- tables, the tempo module a stand-in with DanceTempo's contract (speed, offset, track, downbeat). The Kit's own
-- emotes against the real Kit are checked in studio/npc/tests/kit.luau.
local EmoteList = require("../EmoteList")
local DanceSession = require("../DanceSession")
local DancePlay = require("../client/DancePlay")
local EmotePages = require("../client/EmotePages")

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
	{ group = "Hard", name = "Jumpstyle pair", key = "Jumpstyle", id = 4, pair = "JumpstyleMirror", pairId = 5,
		dance = true, loop = true },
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
local function world()
	local w = { log = {}, sticks = {}, prompts = {} }
	local function note(...)
		table.insert(w.log, table.concat({ ... }, " "))
	end
	w.session = DanceSession.new({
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
	eq(w.session:role(a), "offer", "role")
	eq(w.prompts[a], true, "prompt")
end)

test("a join pairs the two: the picker first, the joiner second, one start, the prompt off", function()
	local w = world()
	local a, b = player("a"), player("b")
	w.session:report(a, PAIR, true)
	eq(w.session:join(b, a), true, "joined")
	eq(w.session:role(a), "first", "picker")
	eq(w.session:role(b), "second", "joiner")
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
	eq(w.session:role(d), "second", "joined")
end)

test("the mover leaves; the other carries on solo, offering the pair again", function()
	local w = world()
	local a, b = player("a"), player("b")
	w.session:report(a, PAIR, true)
	w.session:join(b, a)
	w.session:leave(b)
	eq(w.session:key(b), nil, "the mover's dance ended")
	eq(w.session:role(a), "offer", "the other offers again")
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
	eq(w.session:role(b), "offer", "the joiner is now offering")
	eq(w.prompts[b], true, "prompt on the joiner")
	eq(w.log[#w.log], "solo b", "told")
	eq(w.session:join(c, b), true, "a third joins")
	eq(w.session:role(b), "first", "now the first")
	eq(w.session:role(c), "second", "second")
end)

test("a report of no dance by a paired player ends the pair like a leave", function()
	local w = world()
	local a, b = player("a"), player("b")
	w.session:report(a, PAIR, true)
	w.session:join(b, a)
	w.session:report(a, nil, false)
	eq(w.session:role(b), "offer", "carries on")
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

-- ---------------------------------------------------------------- the tempo plan
-- DanceTempo's contract, with stand-in numbers: speed is bpm over a base of 100; lock snaps a target from HYPE up to
-- LOCKED and below it to 1; hype is HYPE in the event or on the track HARD; offset is the seconds since the downbeat
-- at the speed given
local HYPE, LOCKED, HARD = 1.4, 1.5, "Hard"
local tempo = {}
tempo.speed = function(_, bpm)
	return if bpm then bpm / 100 else 1
end
tempo.lock = function(name, bpm, target)
	return tempo.speed(name, bpm) * (if target >= HYPE then LOCKED else 1)
end
tempo.hype = function(eventOn, key)
	return if eventOn or key == HARD then HYPE else 1
end
tempo.offset = function(_, _, seconds, downbeat, speed)
	return (seconds - downbeat) * (speed or 1)
end

test("in the club the speed is the lock's times the slider, started on the beat at the lock's speed", function()
	local speed, offset = DancePlay.plan(tempo, true, "Hakken", 0.5, 1, 150, 40, 10)
	eq(speed, 0.75, "speed")
	eq(offset, 45, "offset")
	speed, offset = DancePlay.plan(tempo, true, "Hakken", 0.5, HYPE, 150, 40, 10)
	eq(speed, 1.5 * LOCKED * 0.5, "speed with the hype: the lock times the slider")
	eq(offset, 30 * 1.5 * LOCKED, "offset at the lock's speed, the slider aside")
end)

test("in the club with no bpm the speed is the lock's times the slider and the start stays", function()
	local speed, offset = DancePlay.plan(tempo, true, "Hakken", 1.2, 1, nil, 40, 10)
	eq(speed, 1.2, "speed")
	eq(offset, nil, "offset")
	speed = DancePlay.plan(tempo, true, "Hakken", 1.2, HYPE, nil, 40, 10)
	eq(speed, LOCKED * 1.2, "speed with the hype")
	speed, offset = DancePlay.plan(tempo, true, "Hakken", 1, 1, 140, nil, 10)
	eq(offset, nil, "no track time: no offset")
	speed, offset = DancePlay.plan(tempo, true, "Hakken", 1, 1, 140, 40, nil)
	eq(offset, nil, "no downbeat: no offset")
end)

test("outside the club a dance plays at its base tempo times the slider, no offset, whatever the hype", function()
	local speed, offset = DancePlay.plan(tempo, false, "Hakken", 1.5, HYPE, 150, 40, 10)
	eq(speed, 1.5, "speed: the slider's")
	eq(offset, nil, "offset")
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

local function stage(inClub: boolean, attributes: { [string]: any })
	local speedChanged, clubChanged, eventChanged = signal(), signal(), signal()
	local slider = 1
	local e = { inClub = inClub, now = 205, event = false, key = "Key" }
	e.env = {
		tempo = {
			speed = tempo.speed,
			lock = tempo.lock,
			hype = tempo.hype,
			offset = tempo.offset,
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
		speedAttribute = "DanceSpeed",
		speedDefault = 1,
		tempoPrefix = "Tempo_",
		cuePrefix = "CueMap_",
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
	return e
end

test("follow sets the speed and the beat position in the club, and re-sets the speed with the slider", function()
	local e = stage(true, { Tempo_Key = 150, CueMap_Key = "10.00 drop" })
	local dance = DancePlay.new(e.env)
	dance.follow(e.track, "Hakken")
	eq(e.track.speed, 1.5, "speed")
	eq(e.track.TimePosition, 45, "on the beat")
	e.setSlider(0.5)
	eq(e.track.speed, 0.75, "speed with the slider")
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
	eq(e.track.speed, 3, "solo, the slider applies")
end)

test("follow plays at the hype's lock on a hard track and in the event, times the slider, re-set as the event changes", function()
	local e = stage(true, { Tempo_Hard = 150, CueMap_Hard = "10.00 drop", Tempo_Key = 150, CueMap_Key = "10.00 drop" })
	e.key = HARD
	local dance = DancePlay.new(e.env)
	e.setSlider(0.5)
	dance.follow(e.track, "Hakken")
	eq(e.track.speed, 1.5 * LOCKED * 0.5, "a hard track: the lock times the slider")
	eq(e.track.TimePosition, 30 * 1.5 * LOCKED, "on the beat at the lock's speed")
	local f = stage(true, { Tempo_Key = 150, CueMap_Key = "10.00 drop" })
	local other = DancePlay.new(f.env)
	other.follow(f.track, "Hakken")
	eq(f.track.speed, 1.5, "a club track on a normal night")
	f.setEvent(true)
	eq(f.track.speed, 1.5 * LOCKED, "the event starts")
	eq(f.track.TimePosition, 30 * 1.5 * LOCKED, "re-landed on the beat")
	f.setEvent(false)
	eq(f.track.speed, 1.5, "the event ends")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
