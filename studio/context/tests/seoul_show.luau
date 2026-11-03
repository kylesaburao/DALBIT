--!strict
-- Offline test of the Seoul 2100 show's marks (brief 42): SeoulShow on seoul_mock with the real Kit and the real
-- VenueNames (studio/club/client/VenueNames.luau, required by its path), injected through the kit record as
-- SeoulBuild.deps() injects it. It checks that a fixture run that is a part and one that is a model get
-- VenueNames.Tag.Fixture, VenueNames.Attr.Run and VenueNames.Attr.Venue; that a rig model gets VenueNames.Tag.Rig and
-- VenueNames.Attr.Venue and no run or fixture mark; and that a kit without VenueNames, or an empty run or venue id,
-- errors naming SeoulShow and marks nothing.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_show.luau kit studio/context/SeoulParts.luau studio/context/SeoulShow.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, showSrc = ...
assert(kitSrc and partsSrc and showSrc, "pass Kit, SeoulParts and SeoulShow (see the header)")
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")
local VenueNames = require("../../club/client/VenueNames")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local SeoulShow = Mock.load(showSrc, "SeoulShow", { SeoulParts = SeoulParts })
local kit = Mock.seoulKit(kitSrc)
kit.VenueNames = VenueNames
local show = SeoulShow.of(kit)

local A, T = VenueNames.Attr, VenueNames.Tag
local RUN_PART, RUN_MODEL, VENUE = "probe-run-part", "probe-run-model", "probe-venue"

local function isUnmarked(inst: any): boolean
	return not inst:HasTag(T.Fixture)
		and not inst:HasTag(T.Rig)
		and inst:GetAttribute(A.Run) == nil
		and inst:GetAttribute(A.Venue) == nil
end

-- a run that is a part
local part = Mock.new("Part")
show.run(part, RUN_PART, VENUE)
check(part:HasTag(T.Fixture), "a part run carries VenueNames.Tag.Fixture")
check(not part:HasTag(T.Rig), "a part run doesn't carry VenueNames.Tag.Rig")
check(part:GetAttribute(A.Run) == RUN_PART, "a part run's VenueNames.Attr.Run is its run id")
check(part:GetAttribute(A.Venue) == VENUE, "a part run's VenueNames.Attr.Venue is the venue id")

-- a run that is a model of parts: the model is marked, its parts aren't
local model = Mock.new("Model")
local inner = Mock.new("Part")
inner.Parent = model
show.run(model, RUN_MODEL, VENUE)
check(model:HasTag(T.Fixture), "a model run carries VenueNames.Tag.Fixture")
check(model:GetAttribute(A.Run) == RUN_MODEL, "a model run's VenueNames.Attr.Run is its run id")
check(model:GetAttribute(A.Venue) == VENUE, "a model run's VenueNames.Attr.Venue is the venue id")
check(isUnmarked(inner), "a model run's own parts stay unmarked")

-- the rig
local rig = Mock.new("Model")
show.rig(rig, VENUE)
check(rig:HasTag(T.Rig), "the rig carries VenueNames.Tag.Rig")
check(rig:GetAttribute(A.Venue) == VENUE, "the rig's VenueNames.Attr.Venue is the venue id")
check(not rig:HasTag(T.Fixture) and rig:GetAttribute(A.Run) == nil, "the rig carries no fixture tag or run id")

-- errors, marking nothing
local function errsNaming(f: () -> ()): boolean
	local ok, err = pcall(f)
	return not ok and string.find(tostring(err), "SeoulShow", 1, true) ~= nil
end
local bare = Mock.seoulKit(kitSrc)
check(
	errsNaming(function()
		SeoulShow.of(bare)
	end),
	"a kit without VenueNames errors naming SeoulShow"
)
local noRun = Mock.new("Part")
check(errsNaming(function()
	show.run(noRun, "", VENUE)
end) and isUnmarked(noRun), "an empty run id errors naming SeoulShow and marks nothing")
local noVenue = Mock.new("Part")
check(errsNaming(function()
	show.run(noVenue, RUN_PART, "")
end) and isUnmarked(noVenue), "an empty venue id on a run errors naming SeoulShow and marks nothing")
local noVenueRig = Mock.new("Model")
check(errsNaming(function()
	show.rig(noVenueRig, "")
end) and isUnmarked(noVenueRig), "an empty venue id on a rig errors naming SeoulShow and marks nothing")

if failures > 0 then
	error(`seoul_show: {failures} check(s) failed`)
end
print("ALL PASS")
