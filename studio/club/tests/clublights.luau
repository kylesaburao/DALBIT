-- Offline tests for ECLIPSE's LIGHTS cues (README "ECLIPSE LIGHTS"): the names (studio/club/client/ClubLightsNames.luau),
-- the values (ClubLightsConfig.luau) and the pure rules (ClubLightsRules.luau). Run from the repo root:
--     luau studio/club/tests/clublights.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules run on
-- the test's own track (its cue map, tempo and lead) against ClubLightsConfig's values.
local ClubCues = require("../client/ClubCues")
local Names = require("../client/ClubLightsNames")
local Config = require("../client/ClubLightsConfig")
local Rules = require("../client/ClubLightsRules")
local RaveNames = require("../client/RaveNames")

local K, CUE = Names.Kind, Names.RigCue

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

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- the test's track: drops at 20 and 60 s, a break between, 120 BPM, 4-beat bars, a 0.5 s lead
local LEAD = 0.5
local CUES = ClubCues.parse("20 drop, 40 break, 60 drop peak")
local function trackAt(pos: number, key: string?, bpm: number?): Rules.Track
	return { key = key or "A", pos = pos, cues = CUES, lead = LEAD, bpm = bpm, barBeats = 4 }
end
-- a cue published at `at` (server time), as ClubLights writes it
local function published(kind: string, at: number): Rules.Published
	return { kind = kind, at = at, untilAt = at + Config.Span[kind] }
end

test("names: the six kinds in the row's order, each labelled upper case, and the attributes", function()
	local want = { "Blackout", "Strobe", "Sweep", "Fog", "Auto", "Confetti" }
	truthy(#Names.KINDS == #want, "six kinds")
	for i, kind in want do
		truthy(Names.KINDS[i] == kind and Names.Kind[kind] == kind, "kind " .. kind)
		local label = Names.Label[kind]
		truthy(label ~= nil and label == string.upper(label), "label of " .. kind)
		truthy(string.find(label, "\u{00B7}", 1, true) == nil, "no middle dot in " .. kind)
	end
	truthy(Names.Label.Blackout == "BLACKOUT DROP" and Names.Label.Confetti == "CONFETTI", "labels")
	truthy(Names.Attr.Kind ~= nil and Names.Attr.At ~= nil and Names.Attr.Until ~= nil, "attributes")
	truthy(Names.Attr.ConfettiAt ~= nil, "CONFETTI's own channel")
	truthy(Names.Attr.FogAt ~= nil and Names.Attr.FogAt ~= Names.Attr.ConfettiAt, "FOG BLAST's own channel")
	truthy(Names.RigCue.Music == RaveNames.MUSIC, "Music is RaveNames'")
end)

test("config: every kind but AUTO, CONFETTI and FOG BLAST has a span; the design's lengths", function()
	for _, kind in Names.KINDS do
		local span = Config.Span[kind]
		if kind == K.Auto or kind == K.Confetti or kind == K.Fog then
			truthy(span == nil, kind .. " has no span")
		else
			truthy(type(span) == "number" and span > 0, "span of " .. kind)
		end
	end
	near(Config.Span[K.Blackout], 32, "blackout gives up after 32 s")
	near(Config.Span[K.Strobe], 4, "strobe 4 s")
	near(Config.FogSeconds, 6, "fog's puff 6 s")
	truthy(Config.SweepBars == 8, "sweep 8 bars")
	truthy(Config.ConfettiWindow > 0, "confetti window")
end)

test("no cue, AUTO and an unknown kind: Music and nothing running", function()
	local l = Rules.newLatch()
	local cue, kind = Rules.step(l, {}, 0, trackAt(0), Config)
	truthy(cue == CUE.Music and kind == nil, "no cue")
	cue, kind = Rules.step(l, { kind = K.Auto, at = 0, untilAt = 0 }, 0, trackAt(0), Config)
	truthy(cue == CUE.Music and kind == nil, "AUTO")
	cue, kind = Rules.step(l, { kind = "Spin", at = 0, untilAt = 10 }, 1, trackAt(0), Config)
	truthy(cue == CUE.Music and kind == nil, "unknown kind")
end)

test("blackout: Off until the next drop's lead less the margin, then Music for good", function()
	local l = Rules.newLatch()
	local p = published(K.Blackout, 100)
	-- requested at track 10 s: the drop at 20 s
	local cue, kind = Rules.step(l, p, 100, trackAt(10), Config)
	truthy(cue == CUE.Off and kind == K.Blackout, "dark at once")
	local handBack = 20 - LEAD - Config.DropMargin
	cue = Rules.step(l, p, 109, trackAt(handBack - 0.01), Config)
	truthy(cue == CUE.Off, "dark just before the lead")
	cue, kind = Rules.step(l, p, 109.5, trackAt(handBack), Config)
	truthy(cue == CUE.Music and kind == nil, "Music at the lead less the margin")
	-- past the drop the next one is ahead, but the blackout is over
	cue = Rules.step(l, p, 111, trackAt(21), Config)
	truthy(cue == CUE.Music, "stays handed back")
end)

test("blackout: a drop already inside its lead is left to the music; it waits for the next", function()
	local l = Rules.newLatch()
	local p = published(K.Blackout, 0)
	local cue = Rules.step(l, p, 0, trackAt(19.8), Config)
	truthy(cue == CUE.Off, "dark past the imminent drop")
	truthy(l.drop == 60, "the next drop")
	cue = Rules.step(l, p, 1, trackAt(21), Config)
	truthy(cue == CUE.Off, "still dark after the imminent drop")
end)

test("blackout: gives up at its Until with no drop; no cue map; no track", function()
	local l = Rules.newLatch()
	local p = published(K.Blackout, 0)
	local cue = Rules.step(l, p, 0, trackAt(61), Config)
	truthy(cue == CUE.Off, "dark with no drop ahead")
	cue = Rules.step(l, p, Config.Span[K.Blackout] - 0.01, trackAt(80), Config)
	truthy(cue == CUE.Off, "dark until the give-up")
	cue = Rules.step(l, p, Config.Span[K.Blackout], trackAt(81), Config)
	truthy(cue == CUE.Music, "Music at the give-up")
	l = Rules.newLatch()
	local none = { key = "B", pos = 0, cues = {}, lead = LEAD, bpm = nil, barBeats = 4 }
	truthy(Rules.step(l, p, 1, none, Config) == CUE.Off, "no map: dark")
	truthy(Rules.step(l, p, Config.Span[K.Blackout], none, Config) == CUE.Music, "no map: gives up")
	l = Rules.newLatch()
	truthy(Rules.step(l, p, 1, nil, Config) == CUE.Off, "no track: dark")
	truthy(Rules.step(l, p, Config.Span[K.Blackout], nil, Config) == CUE.Music, "no track: gives up")
end)

test("blackout: a seek past the drop hands back; a new track settles its own drop", function()
	local l = Rules.newLatch()
	local p = published(K.Blackout, 0)
	Rules.step(l, p, 0, trackAt(10), Config)
	truthy(Rules.step(l, p, 1, trackAt(30), Config) == CUE.Music, "seek past the drop")
	l = Rules.newLatch()
	Rules.step(l, p, 0, trackAt(10, "A"), Config)
	truthy(l.drop == 20, "track A's drop")
	-- track B, the same map, starting at 0
	truthy(Rules.step(l, p, 2, trackAt(0, "B"), Config) == CUE.Off, "dark into the new track")
	truthy(l.drop == 20 and l.track == "B", "track B's drop")
end)

test("strobe: Strobe for its span, then Music", function()
	local l = Rules.newLatch()
	local p = published(K.Strobe, 5)
	local cue, kind = Rules.step(l, p, 5, trackAt(0), Config)
	truthy(cue == CUE.Strobe and kind == K.Strobe, "strobe on")
	cue, kind = Rules.step(l, p, 5 + Config.Span[K.Strobe], trackAt(4), Config)
	truthy(cue == CUE.Music and kind == nil, "strobe over")
end)

test("fog: its own channel, a puff for FogSeconds from each FogAt; the running cue goes on", function()
	local F = Config.FogSeconds
	near(Rules.fog(10, 10, Config) :: number, F, "the whole puff at its FogAt")
	near(Rules.fog(10, 10 + F - 1, Config) :: number, 1, "a client arriving late blows what is left")
	truthy(Rules.fog(10, 10 + F, Config) == nil, "over at FogAt + FogSeconds")
	truthy(Rules.fog(nil, 10, Config) == nil, "no FogAt: none")
	near(Rules.fog(13, 14, Config) :: number, F - 1, "a later FogAt starts the puff again")
	-- a strobe running is not touched: FOG BLAST is not a cue
	local l = Rules.newLatch()
	local p = published(K.Strobe, 0)
	truthy(Rules.step(l, p, 0, trackAt(0), Config) == CUE.Strobe, "strobing")
	truthy(Rules.fog(0.5, 1, Config) ~= nil, "a puff during it")
	local cue, kind = Rules.step(l, p, 1, trackAt(1), Config)
	truthy(cue == CUE.Strobe and kind == K.Strobe, "still strobing during the puff")
	cue, kind = Rules.step(Rules.newLatch(), { kind = K.Fog, at = 0, untilAt = F }, 0.1, nil, Config)
	truthy(cue == CUE.Music and kind == nil, "FOG BLAST as a cue runs nothing")
end)

test("confetti: its own channel, fired once per new ConfettiAt within its window; the running cue goes on", function()
	local W = Config.ConfettiWindow
	truthy(Rules.confetti(nil, 10, 10.1, Config), "a new burst fires")
	truthy(not Rules.confetti(10, 10, 10.2, Config), "not again")
	truthy(Rules.confetti(10, 11, 11.1, Config), "a new ConfettiAt fires again")
	truthy(not Rules.confetti(nil, 10, 10 + W, Config), "late: nothing")
	truthy(not Rules.confetti(10, nil, 10.1, Config), "none")
	-- a blackout running is not touched: CONFETTI is not a cue
	local l = Rules.newLatch()
	local p = published(K.Blackout, 0)
	truthy(Rules.step(l, p, 0, trackAt(10), Config) == CUE.Off, "dark")
	truthy(Rules.confetti(nil, 0.5, 0.6, Config), "a burst during it")
	truthy(Rules.step(l, p, 0.6, trackAt(10.6), Config) == CUE.Off, "still dark after the burst")
	local cue, kind = Rules.step(Rules.newLatch(), { kind = K.Confetti, at = 0, untilAt = 1 }, 0.1, nil, Config)
	truthy(cue == CUE.Music and kind == nil, "CONFETTI as a cue runs nothing")
end)

test("sweep: 8 bars at the track's tempo, else its fallback span; settled once", function()
	near(Rules.sweepEnd(10, 25, 120, 4, Config), 10 + 8 * 4 * 0.5, "8 bars at 120 BPM")
	near(Rules.sweepEnd(10, 25, nil, 4, Config), 25, "no tempo: Until")
	local l = Rules.newLatch()
	local p = published(K.Sweep, 0)
	local cue, kind = Rules.step(l, p, 0, trackAt(0, "A", 120), Config)
	truthy(cue == CUE.Music and kind == K.Sweep, "sweep runs under Music")
	-- 16 s at 120 BPM, past the fallback span
	local _, k2 = Rules.step(l, p, 15.9, trackAt(15.9, "A", 140), Config)
	truthy(k2 == K.Sweep, "still sweeping at its settled end's tempo")
	local _, k3 = Rules.step(l, p, 16, trackAt(16, "A", 120), Config)
	truthy(k3 == nil, "over after 8 bars")
end)

test("a new cue replaces the one running", function()
	local l = Rules.newLatch()
	Rules.step(l, published(K.Blackout, 0), 0, trackAt(10), Config)
	local cue, kind = Rules.step(l, published(K.Strobe, 1), 1, trackAt(11), Config)
	truthy(cue == CUE.Strobe and kind == K.Strobe, "strobe over the blackout")
	cue, kind = Rules.step(l, {}, 2, trackAt(12), Config)
	truthy(cue == CUE.Music and kind == nil, "AUTO clears")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
