-- Offline tests for the staff tools' rules (the pure module studio/sky/StaffRules.luau: the MUSIC, CROWD, BANNER and
-- EVENT requests, /music's words, the VISIT press's answer, the LIGHTS request against the club's ClubLightsNames, and a
-- request's front checks before the staff check: StaffRules.admit, the shared Limiter, the group check's retry;
-- the VISIT row's looks, studio/sky/client/VisitRow.luau; the LIGHTS row's lit chip and momentary windows, studio/sky/client/LightsRow.luau) and the values Kit publishes for them (Kit.Sound.Staff, Party, PartyShare and
-- Rotation, with ECLIPSE's mix drawn by studio/sound/Shuffle.luau; Kit.Atmosphere.Event, Banner and the Panel's tool
-- entries; SkyNames' SkySync attributes, requests and commands against Kit's; the show venues' Kit.ShowCrowd, their
-- party lists apart from the house's, their CROWD rows' fit in the panel and a non-staff venue request). Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- studio/lifts/tests/hud.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/sky/tests/staff.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules' tests use
-- their own zones, verbs and lists (Kit's shape, not its tracks), so they don't move when the playlists change.
local StaffRules = require("../StaffRules")
local CrowdRow = require("../client/CrowdRow")
local VisitRow = require("../client/VisitRow")
local CelebRules = require("../../services/ServerScriptService/DalbitCeleb/CelebRules")
local SkyNames = require("../client/SkyNames")
local DroneConfig = require("../client/DroneConfig")
local LightsRow = require("../client/LightsRow")
local ClubLightsNames = require("../../club/client/ClubLightsNames")
local WeatherConfig = require("../client/WeatherConfig")
local Shuffle = require("../../sound/Shuffle")
local Limiter = require("../../services/ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../services/ReplicatedStorage/DalbitShared/SayOnce")
local VenueCrowdRules = require("../client/VenueCrowdRules")
local VenueCrowdRow = require("../client/VenueCrowdRow")
local PanelLayout = require("../client/PanelLayout")
local HudLayout = require("../../player/client/HudLayout")
local TextWidth = require("../../player/tests/text_width")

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

-- the ECLIPSE mix's draws (studio/sound/Shuffle.luau, on Kit's lists and share): the tests' own seed, count and
-- tolerance on the share of plays
local MIX_SEED, MIX_DRAWS, MIX_TOLERANCE = 18, 20000, 0.02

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
	eq(
		StaffRules.music("Dj Pick", ZONES, VERBS, function()
			return nil
		end),
		nil,
		"no playlists running"
	)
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
	local before =
		{ sky = "Golden", crowd = "Low", lists = { Dj = { "DjA", "DjB" }, Eclipse = { "ClubA" } }, club = false }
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

-- The crowd row's one choice: LOW, NORMAL, BUSY (crowd levels) and EVENT (the event mode), driven through the
-- server's order (a crowd request through StaffRules.crowd, EVENT through StaffRules.event) on the tests' own state
test("the crowd row: EVENT from each level, each level from EVENT, one segment lit", function()
	local E = { sky = "Night", crowd = "Busy" }
	local party = { Dj = { "ClubA" } }
	local levels = { "Low", "Normal", "Busy" }
	local EVENT = "Event"
	-- the server's order on a world `w`: its state in force and what the event kept
	local function crowd(w, level)
		local restore
		restore, w.kept = StaffRules.crowd(level, w.kept)
		if restore then
			w.state = restore
		else
			w.state.crowd = level
		end
	end
	local function event(w, on)
		local target
		target, w.kept = StaffRules.event(on, w.state, w.kept, E, party)
		if target then
			w.state = target
		end
	end
	local function row(w, locked: boolean?)
		return CrowdRow.state(levels, EVENT, w.state.crowd, w.kept ~= nil, locked == true)
	end
	-- the lit segment, checking that it is the only one in the Primary role
	local function lit(w)
		local r = row(w)
		local primary = 0
		for _, role in r.roles do
			primary += if role == "Primary" then 1 else 0
		end
		eq(primary, 1, "one segment lit")
		eq(r.roles[r.lit], "Primary", "the lit segment Primary")
		return r.lit
	end
	for _, from in levels do
		local w = { state = { sky = "Golden", crowd = from, lists = { Dj = { "DjA" } }, club = false }, kept = nil }
		eq(lit(w), from, "at " .. from .. ": its segment lit")
		event(w, true)
		eq(lit(w), EVENT, "EVENT from " .. from .. ": EVENT lit")
		eq(w.state.sky, "Night", "EVENT from " .. from .. ": the night")
		eq(w.state.crowd, "Busy", "EVENT from " .. from .. ": the full club")
		eq(w.state.club, true, "EVENT from " .. from .. ": the club's event")
		event(w, true)
		eq(lit(w), EVENT, "EVENT again: still EVENT alone")
		for _, to in levels do
			local v = { state = w.state, kept = w.kept }
			crowd(v, to)
			eq(v.kept, nil, to .. " from EVENT: the event ended")
			eq(lit(v), to, to .. " from EVENT: " .. to .. " lit, EVENT not")
			eq(v.state.sky, "Golden", to .. " from EVENT: the sky back")
			eq(v.state.club, false, to .. " from EVENT: the club's event back")
			eq(table.concat(v.state.lists.Dj, ","), "DjA", to .. " from EVENT: the music back")
			eq(v.state.crowd, to, to .. " from EVENT: the level asked for")
		end
	end
	local w = { state = { sky = "Noon", crowd = "Low", lists = { Dj = { "DjA" } }, club = false }, kept = nil }
	crowd(w, "Busy")
	eq(w.state.sky, "Noon", "a level while the event is off: the sky as it is")
	eq(lit(w), "Busy", "a level while the event is off: that level lit")
end)

test(
	"the crowd row locked (an automatic event night): EVENT lit, the levels disabled and shut, the reason shown",
	function()
		local levels, EVENT = { "Low", "Normal", "Busy" }, "Event"
		for _, eventOn in { true, false } do
			local r = CrowdRow.state(levels, EVENT, "Busy", eventOn, true)
			eq(r.lit, EVENT, "EVENT lit")
			eq(r.roles[EVENT], "Primary", "EVENT Primary")
			eq(r.open[EVENT], false, "EVENT takes no press")
			for _, level in levels do
				eq(r.roles[level], "Disabled", level .. " Disabled")
				eq(r.open[level], false, level .. " takes no press")
			end
			eq(r.reason, true, "the reason line shown")
		end
		local free = CrowdRow.state(levels, EVENT, "Low", false, false)
		eq(free.reason, false, "unlocked: no reason line")
		for _, segment in { "Low", "Normal", "Busy", EVENT } do
			eq(free.open[segment], true, segment .. " takes a press unlocked")
		end
		local p = Kit.Atmosphere.Panel
		assert(type(p.LockAttribute) == "string" and p.LockAttribute ~= "", "the lock's SkySync attribute named")
		assert(type(p.LockReason) == "string" and p.LockReason ~= "", "the lock's reason line")
		assert(not string.find(p.LockReason, "\u{B7}"), "no middle dot in the reason")
	end
)

-- ---------------------------------------------------------------- Kit's values for the tools
test("Kit: the staff zones start with the hall, HWA and ECLIPSE, each labelled and published", function()
	local S = Kit.Sound.Staff
	eq(
		table.concat({ S.zones[1], S.zones[2], S.zones[3] }, ","),
		"Dj,Hwa,Eclipse",
		"the house's zones (brief 18 §5 item 5)"
	)
	eq(Kit.Atmosphere.Panel.MusicZones, table.concat(S.zones, ","), "published in Kit.Sound.Staff.zones' order")
	for _, zone in S.zones do
		assert(Kit.Sound.Playlists[zone], zone .. ": no playlist")
		assert(type(S.labels[zone]) == "string" and S.labels[zone] ~= "", zone .. ": no label")
	end
	eq(Kit.Atmosphere.Panel.MusicPick, S.verbs.pick, "the pick verb published")
end)

test("Kit: the party lists (ECLIPSE's hard set, the hall's two), each pickable", function()
	local P = Kit.Sound.Party
	eq(
		table.concat(P.Eclipse, ","),
		"EclipseIndustrialHeartbeat,EclipseGravityPulse,EclipseDarkMatter,EclipseAcidWasteland,EclipseHardstyle",
		"ECLIPSE (brief 18 §5 item 9)"
	)
	assert(#P.Dj > 0, "the hall's party list is empty")
	for zone, list in P do
		assert(table.find(Kit.Sound.Staff.zones, zone), zone .. ": a party zone the staff can't control")
		for _, key in list do
			assert(Kit.Atmosphere.Panel.TrackTitles[key], zone .. ": " .. key .. " has no pick title")
		end
	end
	-- every track ECLIPSE plays publishes its cue map, empty until mapped (the rig's loudness detector meanwhile;
	-- docs/ops/adding-music.md): an unmapped track is the fallback, not a failure (the cues gate warns); and its
	-- tempo, which every one has (Kit asserts it)
	for _, list in { Kit.Sound.Playlists.Eclipse, P.Eclipse } do
		for _, key in list do
			eq(Kit.ClubLife.Client["CueMap_" .. key], Kit.ClubLife.Cues[key] or "", key .. "'s published cue map")
			eq(
				Kit.ClubLife.Client[Kit.ClubLife.TempoAttribute .. key],
				Kit.ClubLife.Tempo[key],
				key .. "'s published tempo"
			)
		end
	end
end)

test("Kit: ECLIPSE's normal night mixes its hard set in at its share of the plays, never two running", function()
	local share, hard = Kit.Sound.PartyShare.Eclipse, Kit.Sound.Party.Eclipse
	assert(share, "ECLIPSE has no party share")
	local rotation = Kit.Sound.Rotation.Eclipse
	eq(#rotation, #Kit.Sound.Playlists.Eclipse + #hard, "the normal list: the club set and the hard set")
	for _, key in hard do
		assert(table.find(rotation, key), key .. ": not on the normal list, so not pickable there")
	end
	for _, zone in Kit.Sound.Staff.zones do
		if not Kit.Sound.PartyShare[zone] then
			eq(
				table.concat(Kit.Sound.Rotation[zone], ","),
				table.concat(Kit.Sound.Playlists[zone], ","),
				zone .. ": a normal list with no share"
			)
		end
	end
	math.randomseed(MIX_SEED)
	local function draws(list, last)
		local bags, keys = Shuffle.bags(), {}
		for i = 1, MIX_DRAWS do
			last = Shuffle.draw(list, hard, share, last, bags, math.random)
			keys[i] = last
		end
		return keys
	end
	local function mixed(list, last, what)
		local keys, n = draws(list, last), 0
		for i, key in keys do
			if table.find(hard, key) then
				n += 1
				assert(
					not table.find(hard, keys[i - 1] or last or ""),
					what .. ": two hard tracks running at draw " .. i
				)
			end
		end
		assert(
			math.abs(n / MIX_DRAWS - share) <= MIX_TOLERANCE,
			string.format("%s: hard plays %.4f, the share %.2f", what, n / MIX_DRAWS, share)
		)
		return keys[#keys]
	end
	local last = mixed(rotation, nil, "the normal night")
	-- the event mode on (StaffRules.event puts Kit.Sound.Party in force): the hard set alone; off: the normal list back
	local E = Kit.Atmosphere.Event
	local on, kept = StaffRules.event(
		true,
		{ sky = E.sky, crowd = E.crowd, lists = { Eclipse = rotation }, club = false },
		nil,
		E,
		Kit.Sound.Party
	)
	assert(on and kept, "the event didn't turn on")
	local keys = draws(on.lists.Eclipse, last)
	for i, key in keys do
		assert(table.find(hard, key), "a club track in the event mode at draw " .. i .. ": " .. key)
	end
	local off = StaffRules.event(false, on, kept, E, Kit.Sound.Party)
	assert(off, "the event didn't turn off")
	mixed(off.lists.Eclipse, keys[#keys], "after the event")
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
	assert(
		Kit.Atmosphere.Attributes.Event and Kit.Atmosphere.Attributes.BannerText and Kit.Atmosphere.Attributes.BannerAt,
		"SkySync's new attributes are listed"
	)
end)

test("Kit: the banner fits its limit on a phone and shows long enough to fade", function()
	local B = Kit.Atmosphere.Banner
	assert(B.Max > 0 and B.Hold > 2 * B.Fade, "Hold covers the fade in and out")
	assert(B.MaxWidth > 0 and B.MaxWidth <= 1, "MaxWidth is a share")
	eq(B.ReferenceHeight, Kit.ClubLife.Client.ReferenceHeight, "scaled as the panel")
end)

test("Kit: the event nights' cadence, night, banner, lock and its panel values", function()
	local A = Kit.Atmosphere
	local N = A.EventNights
	eq(N.Cadence, 3, "every third night (brief 18 §5 item 12)")
	eq(A.Rain.night, A.Night, "the rain and the event nights share one night")
	local from, to
	for i, seg in A.Segments do
		from = if seg.from == A.Night.from then i else from
		to = if seg.from == A.Night.to then i else to
	end
	assert(from and to and from < to, "the night's keys don't start segments in the cycle's order")
	eq(StaffRules.banner(N.Banner, A.Banner.Max), N.Banner, "the banner is one line within Banner.Max")
	for what, text in { Banner = N.Banner, LockReason = N.LockReason } do
		assert(not string.find(text, "[\128-\255]"), what .. ": not English ASCII (no middle dot)")
	end
	eq(N.LockReason, string.upper(N.LockReason), "the reason in capitals, as the panel's labels")
	for _, name in { N.LockAttribute, N.CountAttribute, N.DarkAttribute } do
		assert(A.Attributes[name], name .. " is listed in Kit.Atmosphere.Attributes")
	end
	eq(A.Panel.LockAttribute, N.LockAttribute, "the lock's attribute name published on the Panel")
	eq(A.Panel.LockReason, N.LockReason, "the reason published on the Panel")
	eq(table.concat(N.Locks, ","), "Crowd,Event", "the crowd and the event requests are locked")
	assert(N.tick > 0, "a positive tick")
end)

test("Kit: each teleport chip reads its floor as the lift HUD does, its key and its English name", function()
	local keys = string.split(Kit.Atmosphere.Panel.Teleports, ",")
	local labels = string.split(Kit.Atmosphere.Panel.TeleportLabels, ",")
	eq(#labels, #keys, "a label per teleport")
	for i, key in keys do
		eq(labels[i], key .. " " .. Kit.Lifts.Floors[key].en, "the label of " .. key)
	end
end)

test("/visit: a chip's key or label in any case, spaces and underscores optional; nothing else", function()
	local keys = { "RANDOM", "UNBROKEN", "han_seoah", "oda_ryu" }
	local labels = { "RANDOM", "UNBROKEN", "SEOAH", "ODA RYU" }
	eq(StaffRules.chatVisit("seoah", keys, labels), "han_seoah", "a label")
	eq(StaffRules.chatVisit("  Han_Seoah ", keys, labels), "han_seoah", "a key")
	eq(StaffRules.chatVisit("oda ryu", keys, labels), "oda_ryu", "a label of two words")
	eq(StaffRules.chatVisit("odaryu", keys, labels), "oda_ryu", "its spaces optional")
	eq(StaffRules.chatVisit("random", keys, labels), "RANDOM", "the draw")
	eq(StaffRules.chatVisit("unbroken", keys, labels), "UNBROKEN", "the group")
	eq(StaffRules.chatVisit("", keys, labels), nil, "nothing typed")
	eq(StaffRules.chatVisit("nobody", keys, labels), nil, "no such chip")
	eq(StaffRules.cue(keys, "oda_ryu"), "oda_ryu", "the panel's request: a key")
	eq(StaffRules.cue(keys, "ODA RYU"), nil, "the panel sends keys, not labels")
end)

test("Kit: the VISIT row's chips (RANDOM, then each named act) and where the acts in are kept", function()
	local P, C = Kit.Atmosphere.Panel, Kit.Celeb
	local keys, labels = string.split(P.VisitKeys, ","), string.split(P.VisitLabels, ",")
	eq(keys[1], C.Random, "RANDOM first")
	eq(#keys, #C.StaffChips, "a chip each")
	eq(#labels, #keys, "a label each")
	for i, chip in C.StaffChips do
		eq(keys[i], chip.star or chip.group or C.Random, "chip " .. i .. "'s key")
		eq(labels[i], chip.label, "chip " .. i .. "'s label")
		assert(not string.find(labels[i], ","), "a label with a comma")
	end
	for i = 2, #keys do
		assert(C.Stars[keys[i]] or C.Groups[keys[i]], keys[i] .. ": no star or group")
	end
	eq(P.VisitFolder, C.State.folder, "the state's folder")
	eq(P.VisitName, C.State.name, "its Configuration")
	eq(P.VisitAttribute, C.State.visiting, "its attribute")
	eq(Kit.Atmosphere.Staff.commands.visit, "/visit", "the chat command")
end)

test(
	"a VISIT press's answer: \"\" for a press taken, Kit's reason for a refusal, nil for a reason without text",
	function()
		local REASON, texts = CelebRules.REASON, Kit.Celeb.ReasonText
		eq(StaffRules.visitAnswer(true, REASON.Started, texts), "", "a visit started")
		eq(StaffRules.visitAnswer(true, REASON.SentHome, texts), "", "the one in sent home")
		eq(StaffRules.visitAnswer(false, REASON.Full, texts), texts.Full, "every visit slot in use")
		eq(StaffRules.visitAnswer(false, REASON.Unknown, texts), texts.Unknown, "no such guest")
		eq(StaffRules.visitAnswer(false, REASON.Full, {}), nil, "a refusal with no text")
		-- every reason the runtime gives has Kit's word, upper case, one line, no middle dot, and the Panel names where
		-- the visits waiting for a table are kept
		for key, reason in REASON do
			local text = texts[reason]
			eq(type(text), "string", "Kit.Celeb.ReasonText." .. key)
			eq(text, string.upper(text), key .. " upper case")
			eq(string.find(text, "\n", 1, true), nil, key .. " one line")
			eq(string.find(text, "\u{00B7}", 1, true), nil, key .. " no middle dot")
		end
		eq(Kit.Atmosphere.Panel.WaitingAttribute, Kit.Celeb.State.waiting, "the Panel's WaitingAttribute")
		eq(SkyNames.Request.VisitAnswer, "VisitAnswer", "the answer's verb")
	end
)

test("the VISIT row's looks: waiting for a table, else in, else at rest; RANDOM waits for a VIP", function()
	local keys = { "RANDOM", "UNBROKEN", "han_seoah", "oda_ryu" }
	local LOOK = VisitRow.LOOK
	eq(#VisitRow.keys(nil), 0, "no attribute yet")
	eq(#VisitRow.keys(""), 0, "nothing waiting")
	local two = VisitRow.keys("han_seoah,RANDOM")
	eq(#two, 2, "two keys")
	eq(two[1], "han_seoah", "in order")
	eq(two[2], "RANDOM", "RANDOM for a VIP")
	local looks = VisitRow.state(keys, "han_seoah,oda_ryu", "han_seoah,RANDOM")
	eq(looks.han_seoah, LOOK.Waiting, "a star in and waiting for a table shows waiting")
	eq(looks.oda_ryu, LOOK.Lit, "a star seated is lit")
	eq(looks.RANDOM, LOOK.Waiting, "a VIP waiting marks RANDOM")
	eq(looks.UNBROKEN, LOOK.Rest, "an act not in rests")
	local none = VisitRow.state(keys, nil, nil)
	for _, key in keys do
		eq(none[key], LOOK.Rest, key .. " before the state is here")
	end
	eq(VisitRow.state(keys, "nobody", "nobody").nobody, nil, "a key that is no chip has no look")
end)

test("Kit: SkyNames names SkySync's attributes, the staff requests and the chat commands as Kit does", function()
	local A = Kit.Atmosphere
	local EN = A.EventNights
	-- every attribute the server writes on SkySync, and nothing else but the Rain Configuration's two
	for name in A.Attributes do
		eq((SkyNames.Attr :: any)[name], name, "Attr." .. name)
	end
	for key, name in SkyNames.Attr do
		-- or a config's own: the drone show's (DroneConfig.Attributes: DronesStart, DronesEnd and its Drones
		-- Configuration's) or the weather's (WeatherConfig.Attributes), each in only one of Kit and the configs
		local drone = (DroneConfig.Attributes :: any)[name] ~= nil
		local weather = (WeatherConfig.Attributes :: any)[name] ~= nil
		local own = drone or weather
		eq(A.Attributes[name] ~= nil or A.Rain[name] ~= nil or own, true, "Attr." .. key .. " on SkySync or Rain")
		eq(own and A.Attributes[name] ~= nil, false, "Attr." .. key .. " not in both Kit and a config")
		eq(drone and weather, false, "Attr." .. key .. " not in both DroneConfig and WeatherConfig")
	end
	eq(SkyNames.Attr.NightCount, EN.CountAttribute, "EventNights.CountAttribute")
	eq(SkyNames.Attr.NightDark, EN.DarkAttribute, "EventNights.DarkAttribute")
	eq(SkyNames.Attr.EventLocked, EN.LockAttribute, "EventNights.LockAttribute")
	eq(type(A.Rain.inS), "number", "Rain.inS")
	eq(type(A.Rain.outS), "number", "Rain.outS")
	-- the locked requests are requests; each chat command has its request, and each of Kit's commands one
	for _, name in EN.Locks do
		eq((SkyNames.Request :: any)[name], name, "Request." .. name)
	end
	for key in A.Staff.commands do
		eq(type((SkyNames.Command :: any)[key]), "string", "Command." .. key)
	end
	for key, request in SkyNames.Command do
		-- the drone show's or the LIGHTS row's own alias
		local own = (DroneConfig.Commands :: any)[key] ~= nil or (LightsRow.Commands :: any)[key] ~= nil
		eq(A.Staff.commands[key] ~= nil or own, true, "Kit.Atmosphere.Staff.commands." .. key .. " or a sky config")
		eq((SkyNames.Request :: any)[request], request, "Command." .. key .. "'s request")
	end
end)

test("a DRONES request: On or Off as the panel sends them, /drones off in any case", function()
	local values = { DroneConfig.On, DroneConfig.Off }
	eq(StaffRules.cue(values, DroneConfig.On), DroneConfig.On, "START's On")
	eq(StaffRules.cue(values, DroneConfig.Off), DroneConfig.Off, "STOP's Off")
	eq(StaffRules.cue(values, "Later"), nil, "anything else dropped")
	eq(StaffRules.word(values, " " .. string.upper(DroneConfig.Off)), DroneConfig.Off, "/drones off, upper case")
	eq(StaffRules.word(values, ""), nil, "/drones alone: no word (the server starts one)")
end)

test("each control's own limit: a repeat waits for the gap, the latest wins, one pending at most", function()
	local gap = Kit.Atmosphere.Staff.gap
	eq(type(gap) == "number" and gap > 0, true, "Staff.gap")
	eq(Kit.Atmosphere.Staff.queue, nil, "no queue cap")
	-- a free control applies now and is busy for the gap
	local apply, wait, c = StaffRules.press(nil, 10, gap, "a")
	eq(apply, "a", "free: now")
	eq(wait, nil, "nothing to wait for")
	eq(c.free, 10 + gap, "busy for gap")
	-- a repeat inside the gap waits until the gap ends
	apply, wait, c = StaffRules.press(c, 10.1, gap, "b")
	eq(apply, nil, "not applied inside the gap")
	eq(wait, 10 + gap - 10.1, "waits for the gap's end")
	eq(c.pending, "b", "pending")
	-- later repeats replace it and set no second wait
	apply, wait, c = StaffRules.press(c, 10.2, gap, "c")
	eq(apply, nil, "still waiting")
	eq(wait, nil, "one wait only")
	apply, wait, c = StaffRules.press(c, 10.3, gap, "d")
	eq(c.pending, "d", "latest wins")
	eq(c.free, 10 + gap, "gap unchanged")
	-- the gap's end applies the pending value and restarts the gap
	local due, after = StaffRules.release(c, 10 + gap, gap)
	eq(due, "d", "applied after the gap")
	eq(after.pending, nil, "nothing pending")
	eq(after.free, 10 + 2 * gap, "gap restarts")
	local none, same = StaffRules.release(after, 10 + gap, gap)
	eq(none, nil, "nothing to release")
	eq(same, after, "state kept")
	-- long after, a press applies now
	apply = StaffRules.press(after, 20, gap, "e")
	eq(apply, "e", "free again")
	-- different controls are independent
	local _, _, other = StaffRules.press(nil, 10, gap, "x")
	apply = StaffRules.press(other, 10.1, gap, "y")
	eq(apply, nil, "the same control waits")
	apply = StaffRules.press(nil, 10.1, gap, "z")
	eq(apply, "z", "another control (its own state) applies at once")
	-- FOG and CONFETTI each their own control: both apply together
	local L = ClubLightsNames.Kind
	local fog = select(3, StaffRules.press(nil, 10, gap, L.Fog))
	local confettiApply = StaffRules.press(nil, 10.1, gap, L.Confetti)
	eq(confettiApply, L.Confetti, "CONFETTI applies beside FOG")
	eq(fog.pending, nil, "FOG not replaced")
end)

test("a LIGHTS request: one of the club's kinds as the panel sends it, /lights in any case; never locked", function()
	local kinds = ClubLightsNames.KINDS
	for _, kind in kinds do
		eq(StaffRules.cue(kinds, kind), kind, "the chip's kind " .. kind)
		eq(StaffRules.word(kinds, "  " .. string.upper(kind) .. " extra"), kind, "/lights " .. kind .. " in upper case")
		eq(type(ClubLightsNames.Label[kind]), "string", "a chip label for " .. kind)
	end
	eq(StaffRules.cue(kinds, "blackout"), nil, "the request's kind is exact")
	eq(StaffRules.cue(kinds, "Disco"), nil, "an unknown kind")
	eq(StaffRules.cue(kinds, 3), nil, "not a string")
	eq(StaffRules.word(kinds, ""), nil, "/lights alone asks for nothing")
	eq(SkyNames.Command.lights, SkyNames.Request.Lights, "/lights makes the Lights request")
	eq(type(LightsRow.Commands.lights), "string", "/lights' alias")
	for _, name in Kit.Atmosphere.EventNights.Locks do
		eq(name ~= SkyNames.Request.Lights, true, "Lights is not locked on event nights")
	end
end)

test("the LIGHTS row's lit chip: the cue the rig shows while it runs; else AUTO", function()
	local auto = ClubLightsNames.Kind.Auto
	local blackout = ClubLightsNames.Kind.Blackout
	eq(type(ClubLightsNames.Player.Running), "string", "the rig's Running attribute is named")
	eq(LightsRow.lit(blackout, auto), blackout, "the rig's running cue is lit")
	eq(LightsRow.lit(nil, auto), auto, "the rig shows none (its drop came, or no cue): AUTO")
	eq(LightsRow.lit(7, auto), auto, "a value that isn't a kind: AUTO")
end)

test("the LIGHTS row's momentary actions: lit for their seconds from their own channel's stamp", function()
	eq(LightsRow.window(10, 3, 10), 3, "lit for the whole window at its stamp")
	eq(LightsRow.window(10, 3, 12), 1, "the seconds left")
	eq(LightsRow.window(10, 3, 13), nil, "over at stamp + seconds")
	eq(LightsRow.window(nil, 3, 10), nil, "no stamp: at rest")
	eq(LightsRow.window("10", 3, 10), nil, "a stamp that isn't a number: at rest")
end)

test("Kit: the weather's storm cue, misty dawn keys and staff command fit Kit's sky", function()
	local A = Kit.Atmosphere
	local cue = WeatherConfig.Storm.cue
	for _, c in A.Rain.Cues do
		eq(c ~= cue, true, "the storm cue is not one of Kit's rain cues")
	end
	eq(A.Staff.commands.rain ~= nil, true, "/rain carries the storm cue")
	eq(A.Keys[WeatherConfig.Mist.riseFrom] ~= nil, true, "Mist.riseFrom a key")
	eq(A.Keys[WeatherConfig.Mist.fullAt] ~= nil, true, "Mist.fullAt a key")
	local starts = false
	for _, seg in A.Segments do
		starts = starts or seg.from == WeatherConfig.Mist.fullAt
	end
	eq(starts, true, "Mist.fullAt starts a segment (the morning)")
end)

-- a request's front as ServerScriptService.DalbitSky.Sky runs it: StaffRules.admit (with the sender's limiter), then
-- the staff check and the target's parse (spies here, counting their calls); returns the parsed value or the refusal
local function front(limiter, known, max, isStaff, parse, who, attribute, value, now)
	local name, text, why = StaffRules.admit(attribute, value, known, max, limiter.allow, who, now)
	if name == nil or text == nil then
		return nil, why
	end
	if not isStaff(who) then
		return nil, nil
	end
	return parse(text), nil
end

test("a request's front: an unknown control or a non-string never reaches the limiter", function()
	local REQ = SkyNames.Request
	local known = { [REQ.Cue] = true, [REQ.Banner] = true }
	local acts = {}
	local said = {}
	local limiter = Limiter.new(
		StaffRules.requestGaps(known, 1),
		SayOnce.new(function(m)
			table.insert(said, m)
		end)
	)
	local spy = {
		allow = function(who, act, now)
			table.insert(acts, act)
			return limiter.allow(who, act, now)
		end,
	}
	local function ask(attribute, value)
		return front(spy, known, 10, function()
			return true
		end, function(v)
			return v
		end, "p", attribute, value, 0)
	end
	eq(select(2, ask("Nope", "x")), StaffRules.Refusal.Unknown, "an unknown control")
	eq(select(2, ask(7, "x")), StaffRules.Refusal.Malformed, "a non-string control")
	eq(select(2, ask(REQ.Cue, { "x" })), StaffRules.Refusal.Malformed, "a non-string value")
	eq(#acts, 0, "none reached the limiter")
	eq(#said, 0, "the limiter warned of no client string")
	eq(ask(REQ.Cue, "Noon"), "Noon", "a known control goes through")
	eq(acts[1], REQ.Cue, "as its own act")
	local gaps = StaffRules.requestGaps(known, 2)
	eq(gaps[REQ.Cue], 2, "a gap per request")
	eq(gaps.Nope, nil, "none for anything else")
end)

test("a request's front: a non-staff burst is limited before the staff check or the parse", function()
	local REQ = SkyNames.Request
	local known = { [REQ.Music] = true }
	local gap, step = 1, 0.25 -- the tests' own: four presses a gap, exact in binary
	local limiter = Limiter.new(StaffRules.requestGaps(known, gap), SayOnce.new(function() end))
	local checks, parses = 0, 0
	local function isStaff()
		checks += 1
		return false
	end
	local function parse(v)
		parses += 1
		return v
	end
	local refused = 0
	for i = 1, 48 do
		local _, why = front(limiter, known, 100, isStaff, parse, "p", REQ.Music, "Dj Skip", i * step)
		if why == StaffRules.Refusal.Limited then
			refused += 1
		end
	end
	eq(refused, 36, "one in each gap passes the limiter")
	eq(checks, 12, "only those reach the staff check")
	eq(parses, 0, "and a non-staff sender's value is never parsed")
	eq(select(2, front(limiter, known, 100, isStaff, parse, "q", REQ.Music, "Dj Skip", 12)), nil, "another sender")
	limiter.forget("p")
	eq(select(2, front(limiter, known, 100, isStaff, parse, "p", REQ.Music, "Dj Skip", 12)), nil, "forgotten")
end)

test("a request's front: an over-long value is refused before the parse", function()
	local REQ = SkyNames.Request
	local S, B = Kit.Atmosphere.Staff, Kit.Atmosphere.Banner
	local known = { [REQ.Banner] = true }
	local limiter = Limiter.new(StaffRules.requestGaps(known, S.requestGap), SayOnce.new(function() end))
	local parses = 0
	local function parse(v)
		parses += 1
		return StaffRules.banner(v, B.Max)
	end
	local function staff()
		return true
	end
	local long = string.rep(" ", S.valueMax + 1)
	local _, why = front(limiter, known, S.valueMax, staff, parse, "p", REQ.Banner, long, 0)
	eq(why, StaffRules.Refusal.Long, "refused")
	eq(parses, 0, "never parsed")
	-- the longest legal banner in the widest characters still fits
	local widest = string.rep(utf8.char(0x1F319), B.Max)
	eq(#widest <= S.valueMax, true, "Banner.Max four-byte characters fit Staff.valueMax")
	eq(front(limiter, known, S.valueMax, staff, parse, "p", REQ.Banner, widest, 1), widest, "and parse")
	eq(S.requestGap > 0 and S.requestGap < S.gap, true, "Staff.requestGap under Staff.gap")
end)

test("the group check: a failed one is asked again only after Staff.retry", function()
	local retry = Kit.Atmosphere.Staff.retry
	eq(StaffRules.checkDue(nil, 0, retry), true, "never failed: ask")
	eq(StaffRules.checkDue(100, 100, retry), false, "just failed")
	eq(StaffRules.checkDue(100, 100 + retry / 2, retry), false, "inside the interval")
	eq(StaffRules.checkDue(100, 100 + retry, retry), true, "at the interval")
	eq(StaffRules.checkDue(100, 100 + 2 * retry, retry), true, "after it")
end)

-- ---------------------------------------------------------------- the show venues' CROWD rows (Kit.ShowCrowd)
test("Kit: the show venues' crowd names, settings, levels, clock and venues", function()
	local C = Kit.ShowCrowd
	for _, name in { C.folder, C.name, C.settingPrefix, C.levelPrefix, C.eventPrefix } do
		assert(type(name) == "string" and name ~= "", "a name")
	end
	for key, value in C.Setting do
		eq(value, key, "Setting." .. key .. " keyed by itself")
	end
	for key, value in C.Level do
		eq(value, key, "Level." .. key .. " keyed by itself")
	end
	eq(#C.order, 5, "five tabs")
	local seen = {}
	for _, setting in C.order do
		eq(C.Setting[setting], setting, setting .. " is a setting")
		eq(seen[setting], nil, setting .. " once")
		seen[setting] = true
	end
	eq(C.order[1], C.Setting.Auto, "AUTO first")
	eq(C.default, C.Setting.Auto, "AUTO by default")
	for _, setting in C.Setting do
		if setting ~= C.Setting.Auto then
			eq(C.Level[C.Holds[setting]], C.Holds[setting], setting .. " holds a level")
		end
	end
	eq(C.Holds[C.Setting.Auto], nil, "AUTO holds none")
	eq(C.Clock.day, C.Level.Low, "by day LOW (60, answer 36)")
	eq(C.Clock.night, C.Level.Night, "at night NIGHT (90)")
	eq(C.Clock.event, C.Level.Full, "on events FULL (120)")
	local ids, own = {}, {}
	for _, venue in C.Venues do
		table.insert(ids, venue.id)
		own[venue.id] = venue.ownEvent
		eq(venue.label, string.upper(venue.label), venue.id .. "'s label in capitals")
		assert(not string.find(venue.label, "[\128-\255]"), venue.id .. ": English ASCII (no middle dot)")
		assert(Kit.Sound.Playlists[venue.zone], venue.id .. "'s zone is a playlist zone")
	end
	eq(table.concat(ids, ","), "eclipse,hanmadang", "ECLIPSE and the stadium")
	eq(own.eclipse, false, "ECLIPSE follows the house's event")
	eq(own.hanmadang, true, "the stadium has its own")
	assert(table.find(Kit.Sound.Staff.zones, C.Venues[1].zone), "ECLIPSE's MUSIC section is a staff zone")
end)

test("Kit: a venue with its own event has a party list and a normal list; the house's party leaves it alone", function()
	local C = Kit.ShowCrowd
	local house = VenueCrowdRules.houseParty(Kit.Sound.Party, C.Venues)
	for _, venue in C.Venues do
		if venue.ownEvent then
			assert(Kit.Sound.Party[venue.zone], venue.id .. ": a party list to switch to")
			assert(Kit.Sound.Rotation[venue.zone], venue.id .. ": a normal list to switch back to")
			eq(house[venue.zone], nil, venue.id .. ": never switched by the house's event")
		end
	end
	for zone, list in Kit.Sound.Party do
		local owned = false
		for _, venue in C.Venues do
			owned = owned or (venue.ownEvent and venue.zone == zone)
		end
		if not owned then
			eq(house[zone], list, zone .. ": the house's event switches it")
		end
	end
	assert(house.Eclipse and house.Dj, "ECLIPSE and the hall still party with the house")
end)

test("the restaurant's CROWD row stays: LOW NORMAL BUSY and EVENT, its own Configuration", function()
	local P = Kit.Atmosphere.Panel
	eq(P.CrowdLevels, "Low,Normal,Busy", "its levels")
	eq(P.CrowdFolder, Kit.Npc.Crowd.folder, "its folder")
	eq(P.CrowdName, Kit.Npc.Crowd.name, "its Configuration")
	assert(P.CrowdFolder ~= Kit.ShowCrowd.folder or P.CrowdName ~= Kit.ShowCrowd.name, "apart from the venues'")
	eq(table.find(Kit.Atmosphere.EventNights.Locks, SkyNames.Request.VenueCrowd), nil, "the venues' rows never locked")
	eq(table.find(Kit.Atmosphere.EventNights.Locks, SkyNames.Request.VenueEvent), nil, "nor the stadium's event")
end)

test("a venue's five tabs fit one row of the panel, the heading and its state each in its half", function()
	local D, P, C = Kit.Display, Kit.Atmosphere.Panel, Kit.ShowCrowd
	local contentW = PanelLayout.contentWidth(P.Width, D.PanelPadding, D.RingWidth, P.ScrollPadding)
	local cell = HudLayout.tabCell(contentW, #C.order, D.RingWidth, D.TrackPadding, D.TrackPadding)
	for _, setting in C.order do
		local w = TextWidth.width(setting, D.LabelTextSize) + 2 * D.ChipPaddingX
		assert(w <= cell, string.format("%s: %.1f px with its padding in a %.1f px tab", setting, w, cell))
	end
	local half = contentW / 2
	for _, venue in C.Venues do
		local heading = "Crowd " .. venue.label
		assert(TextWidth.width(heading, D.LabelTextSize) <= half, heading .. ": past its half")
	end
	for _, level in C.Level do
		local text = VenueCrowdRow.state(C.order, C.Setting.Auto, level, C.Setting.Auto, C.autoFormat).text
		assert(TextWidth.width(text, D.LabelTextSize) <= half, text .. ": past its half")
		assert(not string.find(text, "[\128-\255]"), text .. ": no middle dot")
	end
end)

test("a venue request from a non-staff sender is limited and never parsed", function()
	local REQ = SkyNames.Request
	local known = { [REQ.VenueCrowd] = true, [REQ.VenueEvent] = true }
	local limiter = Limiter.new(StaffRules.requestGaps(known, 1), SayOnce.new(function() end))
	local parses = 0
	local function parse(v)
		parses += 1
		return v
	end
	local function notStaff()
		return false
	end
	local value = VenueCrowdRules.value(Kit.ShowCrowd.Venues[1].id, Kit.ShowCrowd.Setting.Full)
	eq(select(1, front(limiter, known, 100, notStaff, parse, "p", REQ.VenueCrowd, value, 0)), nil, "refused")
	eq(select(2, front(limiter, known, 100, notStaff, parse, "p", REQ.VenueCrowd, value, 0.5)), StaffRules.Refusal.Limited, "limited")
	eq(parses, 0, "never parsed")
	eq(select(2, front(limiter, known, 100, notStaff, parse, "p", "VenueLevel", value, 0)), StaffRules.Refusal.Unknown, "an unknown request")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
