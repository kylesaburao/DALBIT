--!strict
-- Offline tests for the PlayKit's noise filter (ServerStorage.DalbitPlayKit.PlayKitNoise; brief 70 item 2). They catch:
-- a known noise line kept as an error, a game error dropped as noise (a pattern too wide, or read as a Lua pattern),
-- entries before `since` kept, info lines kept or counted, a repeated message listed twice instead of counted, and `at`
-- not measured from the origin, and the dropped sample listing a pattern twice, in the wrong order, with a wrong
-- count, or past SAMPLE_MAX names. The noise lines are the texts seen in Play consoles. Test data only. Run from the repo
-- root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_noise.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitNames = require("../PlayKitNames")
local PlayKitNoise = require("../PlayKitNoise")

local LogKind = PlayKitNames.LogKind

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local CAGE = "No cage data exists for 0ccadb171f385244beadd1f68320df5f. TemporaryReferenceId was not set."
local DATASTORE = "DataStoreService: StudioAccessToApisNotAllowed: Studio access to APIs is not allowed. "
	.. "API: GetAsync, Data Store: DalbitProfile"
local DATASTORE_WRITE = "DataStoreService: StudioAccessToApisNotAllowed: Cannot write to DataStore from studio if API "
	.. "access is not enabled. API: UpdateAsync, Data Store: DalbitProfile"
local CAMERA = "The execute_luau changed camera type. Resetting from Enum.CameraType.Scriptable back to "
	.. "Enum.CameraType.Custom"
local PROBE = "DalbitSound.MusicSync: Workspace.RecipeMixerProbe.AudioPlayer has no Zone; a hand-over to a player DJ "
	.. "won't stop it"
local OTHER_NO_ZONE =
	"DalbitSound.MusicSync: Workspace.Sound_Dj.MusicDj has no Zone; a hand-over to a player DJ won't stop it"
local ASSET = "Failed to load sound rbxassetid://123456789: HttpError: NetFail"
local CONTENT = "ContentId: rbxassetid://123456789 failed due to: HttpError: NetFail"
-- a game script's own HTTP failure, not noise
local GAME_HTTP = "CueRelay: post failed HttpError: ConnectFail"
local GAME = "ServerScriptService.DalbitFood.Eat:12: attempt to index nil with 'Seat'"

test("every known noise line matches a pattern", function()
	for _, line in { CAGE, DATASTORE, DATASTORE_WRITE, CAMERA, ASSET, CONTENT, PROBE } do
		check(PlayKitNoise.match(line) ~= nil, "noise kept: " .. line)
	end
end)

test("a game error matches no pattern, and patterns are plain text", function()
	check(PlayKitNoise.match(GAME) == nil, "a game error matched " .. tostring(PlayKitNoise.match(GAME)))
	check(PlayKitNoise.match(OTHER_NO_ZONE) == nil, "a real player's no-Zone warning is noise")
	check(PlayKitNoise.match(GAME_HTTP) == nil, "a game script's HttpError is noise")
	check(PlayKitNoise.match("No cage data exists for x") == nil, "half a cage line is noise")
	check(PlayKitNoise.match("The execute_luau changed camera") == nil, "a cut camera line is noise")
end)

test("every pattern has a name and at least one part", function()
	local names = {}
	for _, pattern in PlayKitNoise.Patterns do
		check(pattern.name ~= "" and names[pattern.name] == nil, "a pattern without a unique name")
		check(#pattern.all > 0, pattern.name .. " has no parts")
		names[pattern.name] = true
	end
end)

test("filter keeps errors and warnings from since, drops noise and skips info", function()
	local since = 1000
	local entries: { PlayKitNoise.Entry } = {
		{ message = GAME, kind = LogKind.Error, timestamp = since - 5 },
		{ message = CAGE, kind = LogKind.Warning, timestamp = since + 1 },
		{ message = DATASTORE, kind = LogKind.Error, timestamp = since + 2 },
		{ message = GAME, kind = LogKind.Error, timestamp = since + 3 },
		{ message = "NpcWalk: stuck", kind = LogKind.Warning, timestamp = since + 4 },
		{ message = "hello", kind = LogKind.Info, timestamp = since + 5 },
		{ message = GAME, kind = LogKind.Error, timestamp = since + 6 },
		{ message = ASSET, kind = LogKind.Info, timestamp = since + 7 },
	}
	local out = PlayKitNoise.filter(entries, since)
	check(#out.errors == 1, "errors: " .. #out.errors)
	check(out.errors[1].message == GAME and out.errors[1].count == 2, "the repeated error is not one counted line")
	check(out.errors[1].at == 3, "the error's at is " .. out.errors[1].at)
	check(#out.warnings == 1 and out.warnings[1].message == "NpcWalk: stuck", "the game warning is not kept alone")
	check(out.dropped == 2, "dropped " .. out.dropped)
end)

test("an origin measures at, and an early since keeps the whole history", function()
	local entries: { PlayKitNoise.Entry } = {
		{ message = GAME, kind = LogKind.Error, timestamp = 90 },
		{ message = "later", kind = LogKind.Error, timestamp = 110 },
	}
	local out = PlayKitNoise.filter(entries, -math.huge, 100)
	check(#out.errors == 2, "errors: " .. #out.errors)
	check(out.errors[1].at == -10 and out.errors[2].at == 10, "at is not from the origin")
end)

test("droppedSample lists distinct noise names with counts, first-seen, up to SAMPLE_MAX", function()
	local since = 0
	local entries: { PlayKitNoise.Entry } = {
		{ message = ASSET, kind = LogKind.Warning, timestamp = 1 },
		{ message = CAGE, kind = LogKind.Warning, timestamp = 2 },
		{ message = ASSET, kind = LogKind.Error, timestamp = 3 },
		{ message = GAME, kind = LogKind.Error, timestamp = 4 },
		{ message = CAMERA, kind = LogKind.Error, timestamp = 5 },
		{ message = DATASTORE, kind = LogKind.Error, timestamp = 6 },
		{ message = CAGE, kind = LogKind.Error, timestamp = -1 },
	}
	local out = PlayKitNoise.filter(entries, since)
	local sampled = out.droppedSample
	check(out.dropped == 5, "dropped " .. out.dropped)
	check(#sampled == PlayKitNoise.SAMPLE_MAX, "sample size " .. #sampled)
	check(
		sampled[1].name == PlayKitNoise.match(ASSET) and sampled[1].count == 2,
		"first sample is not the asset noise x2"
	)
	check(
		sampled[2].name == PlayKitNoise.match(CAGE) and sampled[2].count == 1,
		"second sample is not the cage noise x1"
	)
	check(sampled[3].name == PlayKitNoise.match(CAMERA), "third sample is not the camera noise")
	check(#PlayKitNoise.filter({}, since).droppedSample == 0, "an empty log has a sample")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("playkit_noise: " .. table.concat(failed, ", "))
end
