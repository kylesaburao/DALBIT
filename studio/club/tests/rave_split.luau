--!strict
-- Offline tests for ECLIPSE's rave, one part of the set rave.luau's header names: today's ClubRig (the facade over its
-- ClubRig* parts) beside SPLIT's one-file ClubRig, write for write with the heads' poses, alone and with RaveRig, on
-- the mock rig (RaveRoblox and RaveMock) through RaveSuite's runner. Run from the repo root:
--     sh studio/club/tests/rave_split.sh
-- It prints one line per test and ends with its totals; it exits with an error when a test fails.
local RaveSuite = require("./RaveSuite")
local RaveMock = require("./RaveMock")

local suite = RaveSuite.new(...)
local mock = RaveMock.new(suite)
local test = suite.test
local truthy = suite.truthy
local TRACK_CLUB = mock.TRACK_CLUB
local TRACK_HARD = mock.TRACK_HARD
local writes = mock.writes
local sameLogs = mock.sameLogs
local withHeads = mock.withHeads
local FLASH_HEADS = mock.FLASH_HEADS
local clearBus = mock.clearBus
local withPoses = mock.withPoses
local poseCount = mock.poseCount

-- the split (P7): today's ClubRig, the facade over its ClubRig* parts, writes what SPLIT's (the last one-file ClubRig)
-- does, write for write, with the heads' poses seen: each BulkMoveTo logged per part, and CFrame.Angles kept as a
-- position (opts.angles), so a pose's turns show in its writes. Alone and with RaveRig, both handler orders, on the
-- staff's cues, reduce motion, the event, the floods, Kit's cones off and the headDown Kit; then ClubRig alone under
-- RaveRig's ask with the bus scripted (no field, every room field, the cones' aim, blend, slew and openings, headDown,
-- white heads, the haze's and wash's roles, partial LED and VIP levels), with and without reduce motion. SPLIT has one
-- flash rate, the floor's, so every run takes opts.floorCap.
local SPLIT_RUNS: { any } = {
	{ track = TRACK_CLUB, heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, tempo = 120, heads = FLASH_HEADS, room = true },
	{ track = TRACK_CLUB, event = true, heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, calm = true, heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, event = true, cue = "Strobe", heads = FLASH_HEADS, room = true },
	{ track = TRACK_CLUB, cue = "Scan", heads = FLASH_HEADS },
	{ track = TRACK_HARD, cue = "Hold", heads = FLASH_HEADS },
	{ track = TRACK_CLUB, cue = "Off", heads = FLASH_HEADS, room = true },
	{ track = TRACK_HARD, floods = true },
	{ track = TRACK_HARD, conesOff = true, heads = FLASH_HEADS },
	{ track = TRACK_HARD, heads = FLASH_HEADS, room = true, showHeads = true },
	{ track = TRACK_CLUB, event = true, heads = FLASH_HEADS, room = true, showHeads = true },
}
test(
	"the split: today's ClubRig writes what SPLIT's one-file ClubRig does, poses too, alone and with RaveRig",
	function()
		withPoses(function()
			for _, run0 in SPLIT_RUNS do
				for _, reversed in { false, true } do
					for _, withRave in { false, true } do
						local opts: any = table.clone(run0)
						opts.angles, opts.showHeads, opts.floorCap = true, nil, true
						if run0.showHeads then
							opts.kit = withHeads(true)
						end
						local what = opts.track
							.. (opts.tempo and " tempo" or "")
							.. (opts.event and " event" or "")
							.. (opts.calm and " calm" or "")
							.. (opts.cue and " " .. opts.cue or "")
							.. (opts.floods and " floods" or "")
							.. (opts.conesOff and " conesOff" or "")
							.. (run0.showHeads and " heads" or "")
							.. (reversed and " reversed" or "")
							.. (withRave and " with RaveRig" or " alone")
						local now = writes(opts, withRave and { "ClubRig", "RaveRig" } or { "ClubRig" }, reversed)
						clearBus()
						local before = writes(opts, withRave and { "Split", "RaveRig" } or { "Split" }, reversed)
						clearBus()
						truthy(#now > 0, what .. ": nothing written")
						truthy(poseCount(now) > 0 and poseCount(before) > 0, what .. ": no poses logged")
						sameLogs(now, before, what)
					end
				end
			end
		end)
	end
)

suite.finish()
