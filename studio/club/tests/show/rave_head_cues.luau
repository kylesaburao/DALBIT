--!strict
-- Offline tests for the heads' own sections under Kit.ClubLife.Show.Heads (studio/club/client/RaveHeadCues.luau) on
-- Kit's published rave values (ClubRave.params of Kit.ClubLife.Client): with the heads' cue list unlike the Kit map's,
-- the heads' State follows the heads' list (its section and cone peak) while a State run on the Kit map follows that
-- map; a peak drop only in the heads' list starts a moment on the heads alone; a forced moment starts on the heads with
-- no drop in their list; the moments are made again only when the list or the event mode changes. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/rave_head_cues.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs. It prints one line per test and ends with the totals; it exits with an error when a test
-- fails.
local RaveHeadCues = require("../../client/RaveHeadCues")
local ClubRave = require("../../client/ClubRave")
local ClubCues = require("../../client/ClubCues")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

-- the test's beat: 120 BPM
local BEAT = 0.5
-- the Kit map's cues and the heads' own: at 20 s the map drops while the heads' list breaks, and the heads' list
-- alone flags its 40 s drop peak
local KIT_MAP = "4 drop, 20 drop, 30 break, 40 drop, 50 break"
local HEAD_MAP = "4 drop, 18 break, 30 break, 40 drop peak, 50 break"
-- seconds into the test's sections
local IN_SPLIT = 22
local AFTER_PEAK = 41
local QUIET = 33
-- the cones' places (the rig's 12 heads and 4 pars)
local PLACES = 16

local P = assert(ClubRave.params(Kit.ClubLife.Client), "ClubRave.params on Kit.ClubLife.Client")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

-- a State's frame at song time pos at level on list, as RaveRig's heads' path runs it
local function run(
	h: RaveHeadCues.HeadCues,
	list: { ClubRave.Cue },
	level: string,
	pos: number,
	forced: ClubRave.Moment?
)
	local f = h.frame
	f.level, f.b, f.beatLen, f.pos, f.breath, f.base, f.phraseBase = level, pos / BEAT, BEAT, pos, 1, 0, 0
	f.unison, f.n, f.fastest, f.forced, f.factor = false, PLACES, 1 / Kit.Detail.FLASH_CAP_RATE, forced, 1
	return RaveHeadCues.frame(h, list, P, f)
end

local kitCues = ClubCues.parse(KIT_MAP)
local headList = ClubCues.parse(HEAD_MAP)

test("frame: the heads' State follows their own list, a State on the Kit map follows the map", function()
	local heads = run(RaveHeadCues.new(), headList, ClubRave.RAVE, IN_SPLIT)
	local room = run(RaveHeadCues.new(), kitCues, ClubRave.RAVE, IN_SPLIT)
	eq(heads.section, ClubRave.BREAK, "the heads' section")
	eq(room.section, ClubRave.DROP, "the Kit map's section")
	assert(heads.conePeak ~= nil and room.conePeak ~= nil, "no cone peak")
	assert(heads.conePeak < room.conePeak, "the heads' break peak not under the map's drop")
end)

test("frame: a peak drop only in the heads' list starts a moment on the heads alone", function()
	local heads = run(RaveHeadCues.new(), headList, ClubRave.RAVE, AFTER_PEAK)
	local room = run(RaveHeadCues.new(), kitCues, ClubRave.RAVE, AFTER_PEAK)
	assert(heads.momentBlend ~= nil, "no moment on the heads after their peak drop")
	eq(room.momentBlend, nil, "a moment on the Kit map, which flags no peak")
end)

test("frame: a forced moment starts on the heads with no drop in their list", function()
	local h = RaveHeadCues.new()
	eq(run(h, headList, ClubRave.RAVE, QUIET).momentBlend, nil, "a moment before it is forced")
	local forced: ClubRave.Moment = { t = QUIET, shape = ClubRave.CIRCLE }
	assert(run(h, headList, ClubRave.RAVE, QUIET + BEAT, forced).momentBlend ~= nil, "the forced moment not started")
end)

test("frame: the moments are made again only on a new list or event mode", function()
	local h = RaveHeadCues.new()
	run(h, headList, ClubRave.RAVE, QUIET)
	local made = h.moments
	run(h, headList, ClubRave.RAVE, QUIET + BEAT)
	eq(h.moments, made, "the moments made again on the same list")
	run(h, headList, ClubRave.EVENT, QUIET + BEAT)
	assert(h.moments ~= made, "the moments kept through the event mode turning")
	local again = h.moments
	run(h, kitCues, ClubRave.EVENT, QUIET + BEAT)
	assert(h.moments ~= again, "the moments kept on a new list")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("rave_head_cues: " .. table.concat(failed, ", "))
end
