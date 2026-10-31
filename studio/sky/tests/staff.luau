-- Offline tests for the staff tools' rules (the pure module studio/sky/StaffRules.luau: the MUSIC, CROWD, BANNER and
-- EVENT requests and /music's words) and the values Kit publishes for them (Kit.Sound.Staff and Party,
-- Kit.Atmosphere.Event, Banner and the Panel's tool entries). Plan.luau and Kit.luau are passed in as source text and
-- loaded in a shim environment (as studio/lifts/tests/hud.luau's). Run from the repo root:
--     luau studio/sky/tests/staff.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules' tests use
-- their own zones, verbs and lists (Kit's shape, not its tracks), so they don't move when the playlists change.
local StaffRules = require("../StaffRules")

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

-- ---------------------------------------------------------------- the rules, on the tests' own values
local ZONES = { "Dj", "Hwa", "Eclipse" }
local LABELS = { Dj = "Hall", Hwa = "HWA", Eclipse = "ECLIPSE" }
local VERBS = { skip = "Skip", pause = "Pause", resume = "Resume", pick = "Pick" }
local LISTS = { Dj = { "DjA", "DjB" }, Hwa = { "HwaA" }, Eclipse = { "ClubA", "ClubB" }, Umbra = { "JazzA" } }
local TITLES = { DjA = "Deep Hotel Lobby", DjB = "Smooth Horizon", ClubA = "Dark Techno", ClubB = "Dark House" }
local function listOf(zone)
	return LISTS[zone]
end

test("a cue request: one of the cues, else nothing", function()
	eq(StaffRules.cue({ "Low", "Normal", "Busy" }, "Busy"), "Busy", "a level")
	eq(StaffRules.cue({ "Low", "Normal", "Busy" }, "busy"), nil, "the panel sends the exact cue")
	eq(StaffRules.cue({ "Low" }, 3), nil, "not a string")
	eq(StaffRules.word({ "Low", "Normal", "Busy" }, "  BUSY now"), "Busy", "chat: the first word, any case")
	eq(StaffRules.word({ "Low" }, ""), nil, "chat: no word")
end)

test("a MUSIC request: a staff zone, a verb, and a pick's key on the list in force", function()
	local zone, verb, key = StaffRules.music("Eclipse Skip", ZONES, VERBS, listOf)
	eq(zone, "Eclipse", "skip's zone")
	eq(verb, "skip", "skip's verb")
	eq(key, nil, "skip takes no key")
	zone, verb, key = StaffRules.music("Dj Pick DjB", ZONES, VERBS, listOf)
	eq(verb, "pick", "pick")
	eq(key, "DjB", "pick's key")
	eq(StaffRules.music("Dj Pick ClubA", ZONES, VERBS, listOf), nil, "a key off the zone's list")
	eq(StaffRules.music("Umbra Skip", ZONES, VERBS, listOf), nil, "not a staff zone")
	eq(StaffRules.music("Hwa Rewind", ZONES, VERBS, listOf), nil, "not a verb")
	eq(StaffRules.music("Hwa Pause now", ZONES, VERBS, listOf), nil, "a word too many")
	eq(StaffRules.music("Dj Pick", ZONES, VERBS, listOf), nil, "a pick with no key")
	eq(StaffRules.music("Dj Pick", ZONES, VERBS, function()
		return nil
	end), nil, "no playlists running")
end)

test("/music: the zone by key or label, the verb and a pick's title, any case", function()
	local function chat(rest)
		return StaffRules.chatMusic(rest, ZONES, LABELS, VERBS, listOf, TITLES)
	end
	eq(chat("hall skip"), "Dj Skip", "label")
	eq(chat("ECLIPSE pause"), "Eclipse Pause", "label in capitals")
	eq(chat("hwa RESUME"), "Hwa Resume", "key")
	eq(chat("hall pick smooth horizon"), "Dj Pick DjB", "a title with spaces")
	eq(chat("hall pick SmoothHorizon"), "Dj Pick DjB", "a title without")
	eq(chat("hall pick dja"), "Dj Pick DjA", "a key")
	eq(chat("hall pick dark techno"), nil, "a title off the zone's list")
	eq(chat("hall skip now"), nil, "words after a skip")
	eq(chat("umbra skip"), nil, "not a staff zone")
	eq(chat("hall"), nil, "no verb")
end)

test("a banner: one line, trimmed, within the limit", function()
	eq(StaffRules.banner("  Doors\nat   nine ", 20), "Doors at nine", "white space folded")
	eq(StaffRules.banner("   ", 20), nil, "nothing left")
	eq(StaffRules.banner(string.rep("a", 21), 20), nil, "too long")
	eq(StaffRules.banner(string.rep("가", 20), 20), string.rep("가", 20), "counted in characters, not bytes")
	eq(StaffRules.banner(nil, 20), nil, "not a string")
end)

test("the event: on keeps what is in force and sets the party; off puts it back", function()
	local E = { sky = "Night", crowd = "Busy" }
	local party = { Dj = { "ClubA" }, Eclipse = { "ClubA", "ClubB" } }
	local before = { sky = "Golden", crowd = "Low", lists = { Dj = { "DjA", "DjB" }, Eclipse = { "ClubA" } }, club = false }
	local target, kept = StaffRules.event(true, before, nil, E, party)
	assert(target and kept, "on: a state and a copy kept")
	eq(target.sky, "Night", "on: the sky")
	eq(target.crowd, "Busy", "on: the crowd")
	eq(target.club, true, "on: the club's event")
	eq(table.concat(target.lists.Eclipse, ","), "ClubA,ClubB", "on: ECLIPSE's party list")
	eq(table.concat(target.lists.Dj, ","), "ClubA", "on: the hall's party list")
	target.lists.Eclipse[1] = "changed"
	eq(party.Eclipse[1], "ClubA", "on: the party list is a copy")
	before.lists.Dj[1] = "changed"
	eq(kept.lists.Dj[1], "DjA", "on: what is kept is a copy")
	local again, still = StaffRules.event(true, target, kept, E, party)
	eq(again, nil, "on while on: nothing")
	eq(still, kept, "on while on: the kept state stays")
	local back, none = StaffRules.event(false, target, kept, E, party)
	assert(back, "off: a state")
	eq(none, nil, "off: nothing kept")
	eq(back.sky, "Golden", "off: the sky back")
	eq(back.crowd, "Low", "off: the crowd back")
	eq(back.club, false, "off: the club's event back")
	eq(table.concat(back.lists.Dj, ","), "DjA,DjB", "off: the hall's list back")
	eq((StaffRules.event(false, back, nil, E, party)), nil, "off while off: nothing")
end)

-- ---------------------------------------------------------------- Kit's values for the tools
test("Kit: the staff zones are the hall, HWA and ECLIPSE, each labelled", function()
	local S = Kit.Sound.Staff
	eq(table.concat(S.zones, ","), "Dj,Hwa,Eclipse", "the zones (brief 18 §5 item 5)")
	eq(Kit.Atmosphere.Panel.MusicZones, "Dj,Hwa,Eclipse", "published")
	for _, zone in S.zones do
		assert(Kit.Sound.Playlists[zone], zone .. ": no playlist")
	end
	eq(Kit.Atmosphere.Panel.MusicPick, S.verbs.pick, "the pick verb published")
end)

test("Kit: the party lists (ECLIPSE's three, the hall's falling back to them)", function()
	local P = Kit.Sound.Party
	eq(table.concat(P.Eclipse, ","), "EclipseDarkTechno,EclipseDarkHouse,EclipseTechnoPulse", "ECLIPSE (brief 18 §5 item 1)")
	assert(#P.Dj > 0, "the hall's party list is empty")
	for zone, list in P do
		assert(table.find(Kit.Sound.Staff.zones, zone), zone .. ": a party zone the staff can't control")
		for _, key in list do
			assert(Kit.Atmosphere.Panel.TrackTitles[key], zone .. ": " .. key .. " has no pick title")
		end
	end
	for _, key in P.Eclipse do
		assert(Kit.ClubLife.Cues[key] and Kit.ClubLife.Cues[key] ~= "", key .. ": an ECLIPSE party track with no cue map")
	end
end)

test("Kit: every pick title is short English, no middle dot", function()
	for key, title in Kit.Atmosphere.Panel.TrackTitles do
		assert(title ~= "" and not string.find(title, "(", 1, true), key .. ": the credit is left in '" .. title .. "'")
		assert(not string.find(title, "[\128-\255]"), key .. ": a non-ASCII title '" .. title .. "'")
	end
	for _, zone in Kit.Sound.Staff.zones do
		for _, key in Kit.Sound.Playlists[zone] do
			assert(Kit.Atmosphere.Panel.TrackTitles[key], key .. ": no pick title")
		end
	end
	for _, label in string.split(Kit.Atmosphere.Panel.MusicLabels, ",") do
		assert(not string.find(label, "[\128-\255]"), "a non-ASCII zone label " .. label)
	end
end)

test("Kit: the crowd levels and the event's values", function()
	local levels = string.split(Kit.Atmosphere.Panel.CrowdLevels, ",")
	eq(#levels, 3, "three levels")
	for _, level in levels do
		assert(Kit.Npc.CrowdScale[level], level .. ": not a crowd level")
	end
	assert(Kit.Npc.CrowdScale[levels[1]] < Kit.Npc.CrowdScale[levels[2]], "quietest first")
	assert(Kit.Npc.CrowdScale[levels[2]] < Kit.Npc.CrowdScale[levels[3]], "busiest last")
	eq(Kit.Atmosphere.Event.crowd, "Busy", "the event's crowd")
	eq(Kit.Atmosphere.Event.sky, "Night", "the event's sky")
	assert(Kit.Atmosphere.Attributes.Event and Kit.Atmosphere.Attributes.BannerText and Kit.Atmosphere.Attributes.BannerAt,
		"SkySync's new attributes are listed")
end)

test("Kit: the banner fits its limit on a phone and shows long enough to fade", function()
	local B = Kit.Atmosphere.Banner
	assert(B.Max > 0 and B.Hold > 2 * B.Fade, "Hold covers the fade in and out")
	assert(B.MaxWidth > 0 and B.MaxWidth <= 1, "MaxWidth is a share")
	eq(B.ReferenceHeight, Kit.ClubLife.Client.ReferenceHeight, "scaled as the panel")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
