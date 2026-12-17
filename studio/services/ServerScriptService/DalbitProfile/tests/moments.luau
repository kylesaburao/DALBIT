--!strict
-- Offline tests for the bought moments (Moments, MomentQueue, MomentRules, and the free moment's stored field in
-- ProfileStoreFields), on fake ports: the sky, the club, the store's momentDone and the profile. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/moments.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values (the
-- queue's max, the retry, the words) are the tests' own. Each test names the failure it catches.
local Moments = require("../Moments")
local MomentRules = require("../MomentRules")
local ProfileStoreFields = require("../../../ReplicatedStorage/DalbitProfile/ProfileStoreFields")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): any
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local DRONE, CONFETTI = MomentRules.Kind.DroneShow, MomentRules.Kind.Confetti
local START = MomentRules.Start
local MAX, VIP = 5, "Vip"
local CONFETTI_SECONDS, GAP, TRIES = 7, 4, 2
local CFG: Moments.Config = {
	VipPass = VIP,
	MomentQueueMax = MAX,
	MomentWords = { [DRONE] = "%s DRONES", [CONFETTI] = "%s CONFETTI" },
	MomentAnonymous = "ANON",
	MomentNameMax = 6,
	MomentRetry = { Tries = TRIES, Gap = GAP },
	Moments = { [DRONE] = {}, [CONFETTI] = {} },
}

type Timer = { at: number, fn: () -> () }

-- a world of fakes: `delayed` holds the timers (run with advance), `started` what the sky and club were asked
local function world()
	local w = {
		skyResult = START.Started,
		clubOk = true,
		inEclipse = {} :: { [number]: boolean },
		names = { [1] = "Ann", [2] = "Bo", [3] = "Cyrus the Very Long" } :: { [number]: string },
		vip = {} :: { [number]: boolean },
		owed = {} :: { [number]: { Moments.Owed } },
		lastFree = {} :: { [number]: number },
		day = 100,
		drones = 0,
		confetti = 0,
		banners = {} :: { string },
		done = {} :: { string },
		changes = 0,
		warnings = {} :: { string },
		timers = {} :: { Timer },
		clock = 0,
	}
	local m: Moments.Moments
	m = Moments.new({
		cfg = CFG,
		startDrones = function(): string
			w.drones += 1
			return w.skyResult
		end,
		confetti = function(): boolean
			w.confetti += 1
			return w.clubOk
		end,
		confettiSeconds = function(): number
			return CONFETTI_SECONDS
		end,
		inEclipse = function(userId: number): boolean
			return w.inEclipse[userId] == true
		end,
		banner = function(text: string): boolean
			table.insert(w.banners, text)
			return true
		end,
		momentDone = function(_: number, purchaseId: string): boolean
			table.insert(w.done, purchaseId)
			return true
		end,
		canUse = function(userId: number, key: string): boolean
			return key == VIP and w.vip[userId] == true
		end,
		nameOf = function(userId: number): string?
			return w.names[userId]
		end,
		owed = function(userId: number): { Moments.Owed }?
			return w.owed[userId] or {}
		end,
		lastFree = function(userId: number): number?
			return w.lastFree[userId]
		end,
		recordFree = function(userId: number, day: number): boolean
			w.lastFree[userId] = day
			return true
		end,
		today = function(): number
			return w.day
		end,
		delay = function(seconds: number, fn: () -> ())
			table.insert(w.timers, { at = w.clock + seconds, fn = fn })
		end,
		spawn = function(fn: () -> ())
			fn()
		end,
		changed = function()
			w.changes += 1
		end,
		warn = function(_: string, message: string)
			table.insert(w.warnings, message)
		end,
	})
	local function advance(seconds: number)
		w.clock += seconds
		local due: { Timer } = {}
		local keep: { Timer } = {}
		for _, t in w.timers do
			table.insert(if t.at <= w.clock then due else keep, t)
		end
		w.timers = keep
		for _, t in due do
			t.fn()
		end
	end
	return w, m, advance
end

local EMPTY = { passes = {} :: { [string]: boolean }, lastFreeMoment = nil :: number? }

test("one at a time: a second purchase waits until the first ends, and the order is kept", function()
	local w, m, advance = world()
	m.bought(1, DRONE, "p1")
	m.bought(2, CONFETTI, "p2")
	m.bought(1, CONFETTI, "p3")
	eq(w.drones, 1, "drone show started once")
	eq(w.confetti, 0, "the confetti waits")
	local v = m.view(EMPTY, false)
	eq(v.now, DRONE, "now")
	eq(#v.next, 2, "two wait")
	eq(v.next[1].name, "Bo", "queue order")
	m.dronesEnded()
	eq(w.confetti, 1, "the next starts when the show ends")
	eq(w.done[1], "p1", "the first paid moment is marked done")
	eq(m.view(EMPTY, false).now, CONFETTI, "now is the confetti")
	advance(CONFETTI_SECONDS - 1)
	eq(w.confetti, 1, "the burst is still going: nothing else starts")
	advance(1)
	eq(w.confetti, 2, "the third starts after the burst's seconds")
	eq(w.done[2], "p2", "the confetti is marked done after its seconds")
	advance(CONFETTI_SECONDS)
	eq(m.view(EMPTY, false).now, nil, "the slot is empty at the end")
	eq(w.done[3], "p3", "the last is done")
end)

test("the banner shows the buyer's upper-case name, cut to the max, when the moment starts (not before)", function()
	local w, m = world()
	m.bought(3, DRONE, "p1")
	eq(w.banners[1], "CYRUS DRONES", "the name is cut to the max letters and upper case")
	m.bought(2, CONFETTI, "p2")
	eq(#w.banners, 1, "a queued moment shows nothing yet")
	w.names[2] = nil
	m.dronesEnded()
	eq(w.banners[2], "BO CONFETTI", "the second shows when it starts")
end)

test("a buyer who left shows the anonymous name", function()
	local w, m = world()
	m.bought(9, CONFETTI, "p1")
	eq(w.banners[1], "ANON CONFETTI", "anonymous")
end)

test("FULL at the max before the prompt, yet a paid moment is accepted at receipt over it", function()
	local w, m = world()
	w.inEclipse[1] = true
	for i = 1, MAX do
		m.bought(1, DRONE, "p" .. i)
	end
	local ok, reason = m.canBuy(DRONE, 1)
	eq(ok, false, "full refuses the prompt")
	eq(reason, MomentRules.Reason.Full, "the reason")
	m.bought(1, DRONE, "late")
	local v = m.view(EMPTY, false)
	eq(#v.next, MAX, "the running one plus six queued: five wait")
	eq(v.full, true, "full is published")
end)

test("a confetti may be bought only in ECLIPSE; a drone show anywhere", function()
	local w, m = world()
	local ok, reason = m.canBuy(CONFETTI, 1)
	eq(ok, false, "outside ECLIPSE")
	eq(reason, MomentRules.Reason.NotInEclipse, "the reason")
	w.inEclipse[1] = true
	eq((m.canBuy(CONFETTI, 1)), true, "inside ECLIPSE")
	w.inEclipse[1] = false
	eq((m.canBuy(DRONE, 1)), true, "a drone show needs no place")
	m.bought(1, CONFETTI, "p1")
	eq(w.confetti, 1, "a confetti that has arrived fires although the buyer left ECLIPSE")
end)

test("a listener registered before the sky advances to the next effect, once per stable queue", function()
	local Sky = require("../../../../sky/SkyMoments")
	local w, m = world()
	local off = Sky.onDronesEnded(m.dronesEnded)
	local fired = 0
	Sky.register({
		now = function()
			return w.clock
		end,
		isLive = function()
			return false
		end,
		begin = function() end,
		length = GAP,
		dronesEnd = function()
			return w.clock
		end,
		publishBanner = function() end,
		delay = function(_, fn)
			fn()
		end,
	})
	local after = Sky.onDronesEnded(function()
		fired += 1
	end)
	m.bought(1, DRONE, "one")
	eq(w.changes, 1, "idle to running")
	m.bought(2, CONFETTI, "two")
	Sky.noteEnd()
	eq(w.done[1], "one", "drone ended")
	eq(w.confetti, 1, "next effect")
	eq(w.changes, 3, "one notification for handover")
	eq(fired, 1, "listener registered after sky")
	off()
	after()
	Sky.noteEnd()
	eq(fired, 1, "disconnected")
end)

test("the first authoritative profile signal recovers debt after a failed read", function()
	local Api = require("../ProfileApi")
	local Runtime = require("../ProfileApiRuntime")
	local State = require("../ProfileState")
	local player: any = { UserId = 1 }
	local s = State.new({ ledger = { loaded = false } })
	local deps: any = { api = Api, Rules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules") }
	local runtime = Runtime.new(deps)
	local w, m = world()
	local conn = Api.loaded:Connect(function(p)
		m.playerReady(p.UserId)
	end)
	w.owed[1] = { { kind = DRONE, purchaseId = "debt" } }
	runtime.loaded(player, s)
	eq(w.drones, 0, "provisional view")
	s.session.ledger.loaded = true
	runtime.loaded(player, s)
	runtime.loaded(player, s)
	eq(w.drones, 1, "recovered obligation")
	conn:Disconnect()
end)

test("owed moments are queued again on the buyer's join, never twice", function()
	local w, m = world()
	w.owed[1] = { { kind = DRONE, purchaseId = "p1" }, { kind = CONFETTI, purchaseId = "p2" } }
	m.bought(1, DRONE, "p1") -- p1 arrived by receipt in this server already
	m.playerReady(1)
	m.playerReady(1) -- a second ready adds nothing
	local v = m.view(EMPTY, false)
	eq(v.now, DRONE, "p1 runs")
	eq(#v.next, 1, "p2 waits, p1 is not duplicated")
	m.dronesEnded()
	eq(w.confetti, 1, "p2 runs")
	w.owed[1] = { { kind = CONFETTI, purchaseId = "p2" } } -- the done write has not landed yet
	m.playerReady(1)
	eq(#m.view(EMPTY, false).next, 0, "a moment that already ran is not queued again")
	eq(w.drones, 1, "one drone show in all")
end)

test("the free confetti: VIP or staff, in ECLIPSE, once per UTC day, costs nothing and has no purchase", function()
	local w, m = world()
	local ok, reason = m.freeRequest(1)
	eq(reason, MomentRules.Reason.NotVip, "not VIP")
	w.vip[1] = true
	ok, reason = m.freeRequest(1)
	eq(reason, MomentRules.Reason.NotInEclipse, "not in ECLIPSE")
	w.inEclipse[1] = true
	ok, reason = m.freeRequest(1)
	eq(ok, true, "granted")
	eq(w.confetti, 1, "fired")
	eq(w.lastFree[1], w.day, "the day used is saved")
	ok, reason = m.freeRequest(1)
	eq(reason, MomentRules.Reason.Used, "once per day")
	w.day += 1
	eq((m.freeRequest(1)), true, "the next UTC day it is there again")
	eq(#w.done, 0, "a free moment has no owed record to clear")
end)

test("the free confetti's flag: VIP or staff who has not used today's", function()
	local w, m = world()
	w.lastFree[1] = w.day
	local vipView = { passes = { [VIP] = true }, lastFreeMoment = nil :: number? }
	eq(m.view(EMPTY, false).freeConfetti, false, "no pass")
	eq(m.view(vipView, false).freeConfetti, true, "VIP, unused")
	eq(m.view(EMPTY, true).freeConfetti, true, "staff, unused")
	eq(m.view({ passes = { [VIP] = true }, lastFreeMoment = w.day }, false).freeConfetti, false, "VIP, used today")
end)

test("the free confetti is refused while the queue is full", function()
	local w, m = world()
	w.vip[1], w.inEclipse[1] = true, true
	for i = 1, MAX do
		m.bought(2, DRONE, "p" .. i)
	end
	local ok, reason = m.freeRequest(1)
	eq(ok, false, "refused")
	eq(reason, MomentRules.Reason.Full, "full")
	eq(w.lastFree[1], nil, "the day is not used up by a refusal")
end)

test("a drone show refused because a staff show is live waits for its end and starts again", function()
	local w, m = world()
	w.skyResult = START.Live
	m.bought(1, DRONE, "p1")
	eq(w.drones, 1, "asked once")
	eq(#w.banners, 0, "no banner while it waits")
	eq(m.view(EMPTY, false).now, DRONE, "it holds the slot")
	w.skyResult = START.Started
	m.dronesEnded() -- the staff show ends
	eq(w.drones, 2, "asked again at the end")
	eq(#w.banners, 1, "banner when it starts")
	m.dronesEnded() -- ours ends
	eq(w.done[1], "p1", "done")
end)

test("a refusal that isn't a live show is retried after the gap, a bounded number of times, then dropped", function()
	local w, m, advance = world()
	w.skyResult = START.Unavailable
	m.bought(1, DRONE, "p1")
	m.bought(1, CONFETTI, "p2")
	eq(w.drones, 1, "asked")
	advance(GAP)
	eq(w.drones, 2, "retried")
	advance(GAP)
	eq(w.drones, 3, "retried")
	advance(GAP)
	eq(w.drones, 3, "no more after the tries")
	eq(#w.done, 0, "a dropped paid moment stays owed")
	eq(#w.warnings > 0, true, "the drop is warned")
	eq(w.confetti, 1, "the next moment gets the slot")
	w.owed[1] = { { kind = DRONE, purchaseId = "p1" } }
	w.skyResult = START.Started
	m.playerReady(1)
	m.playerReady(1)
	advance(CONFETTI_SECONDS)
	eq(w.drones, TRIES + 2, "one retry on same-server return")
	m.dronesEnded()
	m.playerReady(1)
	eq(w.drones, TRIES + 2, "successful id remains deduplicated")
end)

test("free moments carry no purchase id and the queue never refuses them as duplicates", function()
	local w, m = world()
	w.vip[1], w.inEclipse[1] = true, true
	eq((m.freeRequest(1)), true, "first")
	w.day += 1
	eq((m.freeRequest(1)), true, "a second day's")
	eq(#m.view(EMPTY, false).next, 1, "queued")
end)

test("the stored free-moment day decodes, only grows and ignores junk", function()
	local p: any = {}
	ProfileStoreFields.decode({ lastFreeMoment = 12 }, p)
	eq(p.lastFreeMoment, 12, "decoded")
	ProfileStoreFields.decode({ lastFreeMoment = "x" }, p)
	eq(p.lastFreeMoment, nil, "junk is dropped")
	local out: any = { passes = {}, pendingGifts = {}, owedMoments = {}, lastFreeMoment = 12 }
	ProfileStoreFields.apply(out, { freeMomentDay = 11 })
	eq(out.lastFreeMoment, 12, "an older day never lowers it")
	ProfileStoreFields.apply(out, { freeMomentDay = 13 })
	eq(out.lastFreeMoment, 13, "a newer day raises it")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
