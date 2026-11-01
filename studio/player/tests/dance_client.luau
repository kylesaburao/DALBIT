--!strict
-- Offline tests for the dance protocol's typed reader (studio/player/client/DanceClient.luau): the published List,
-- Groups and DanceTabs decoded, the Protocol's names and LoadWait read by EmoteNames.Attr's names, and a missing or
-- mistyped value an error naming it. Run from the repo root:
--     luau studio/player/tests/dance_client.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The Configuration is
-- a plain table of attributes and the JSON decoder a stand-in that maps each JSON attribute's text to its table.
local DanceClient = require("../client/DanceClient")
local EmoteNames = require("../client/EmoteNames")

local ATTR = EmoteNames.Attr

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

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the call fails with an error that mentions `part`
local function fails(fn: () -> (), part: string, what: string)
	local ok, err = pcall(fn)
	if ok then
		error(what .. ": expected an error", 2)
	end
	if string.find(tostring(err), part, 1, true) == nil then
		error(string.format("%s: the error %q does not name %s", what, tostring(err), part), 2)
	end
end

-- the JSON attributes' texts and what the stand-in decoder gives for each
local DECODED: { [string]: unknown } = {
	["list-json"] = {
		{ group = "Gestures", name = "Bow", anim = "Bow", loop = false },
		{ group = "Hard", name = "Jump pair", anim = "Jumpstyle", pair = "JumpstyleMirror", loop = true },
	},
	["groups-json"] = { { key = "Gestures", name = "Gestures" } },
	["tabs-json"] = { { key = "Hard", name = "Hard" } },
	["not-a-list"] = 7,
}
local function decode(text: string): unknown
	return DECODED[text]
end

-- a full Configuration's attributes (the published names are the tests' own)
local function published(): { [string]: unknown }
	return {
		[ATTR.List] = "list-json",
		[ATTR.Groups] = "groups-json",
		[ATTR.DanceTabs] = "tabs-json",
		[ATTR.SpeedAttribute] = "Speed",
		[ATTR.SticksAttribute] = "Sticks",
		[ATTR.PairPromptName] = "Prompt",
		[ATTR.TempoPrefix] = "Bpm_",
		[ATTR.CueMapPrefix] = "Cues_",
		[ATTR.LoadWait] = 4,
		[ATTR.RemotePlaying] = "P",
		[ATTR.RemoteStart] = "A",
		[ATTR.RemoteSolo] = "O",
		[ATTR.RemoteStop] = "S",
		[ATTR.RemoteSticks] = "K",
		[ATTR.RemoteEmote] = "E",
		[ATTR.RemoteCheers] = "C",
		[ATTR.CheersEmote] = "Toast",
		[ATTR.MaxSlices] = 8,
	}
end
local function getter(values: { [string]: unknown }): DanceClient.Get
	return function(name: string): unknown
		return values[name]
	end
end

test("read: the List, Groups and DanceTabs decoded", function()
	local p = DanceClient.read(getter(published()), decode)
	eq(#p.list, 2, "list length")
	eq(p.list[2].pair, "JumpstyleMirror", "the pair entry")
	eq(#p.groups, 1, "groups")
	eq(p.groups[1].key, "Gestures", "the wheel page")
	eq(p.danceTabs[1].key, "Hard", "the DANCE tab")
end)

test("read: the protocol's names and LoadWait", function()
	local p = DanceClient.read(getter(published()), decode).protocol
	eq(p.speedAttribute, "Speed", "speed attribute")
	eq(p.sticksAttribute, "Sticks", "sticks attribute")
	eq(p.pairPromptName, "Prompt", "pair prompt")
	eq(p.tempoPrefix, "Bpm_", "tempo prefix")
	eq(p.cuePrefix, "Cues_", "cue map prefix")
	eq(p.loadWait, 4, "load wait")
	eq(p.remote.playing, "P", "Playing")
	eq(p.remote.start, "A", "Start")
	eq(p.remote.solo, "O", "Solo")
	eq(p.remote.stop, "S", "Stop")
	eq(p.remote.sticks, "K", "Sticks")
	eq(p.remote.emote, "E", "Emote")
	eq(p.remote.cheers, "C", "Cheers")
	eq(p.cheersEmote, "Toast", "the CHEERS TO ALL key")
end)

test("read: a missing protocol value is an error naming it", function()
	local values = published()
	values[ATTR.RemoteStop] = nil
	fails(function()
		DanceClient.read(getter(values), decode)
	end, ATTR.RemoteStop, "missing RemoteStop")
end)

test("read: a mistyped value is an error naming it", function()
	local values = published()
	values[ATTR.LoadWait] = "4"
	fails(function()
		DanceClient.read(getter(values), decode)
	end, ATTR.LoadWait, "LoadWait as text")
	values = published()
	values[ATTR.List] = "not-a-list"
	fails(function()
		DanceClient.read(getter(values), decode)
	end, ATTR.List, "a List that is not a JSON list")
end)

test("number and text: one published value, or an error naming it", function()
	local get = getter(published())
	eq(DanceClient.number(get, ATTR.MaxSlices), 8, "MaxSlices")
	eq(DanceClient.text(get, ATTR.SpeedAttribute), "Speed", "SpeedAttribute")
	fails(function()
		DanceClient.number(get, ATTR.SpeedAttribute)
	end, ATTR.SpeedAttribute, "a string read as a number")
	fails(function()
		DanceClient.text(get, ATTR.WheelHeight)
	end, ATTR.WheelHeight, "an absent value")
end)

test("EmoteNames.Attr: each name is its own key", function()
	for key, name in ATTR do
		eq(name, key, "Attr." .. key)
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
