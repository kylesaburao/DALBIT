-- Offline tests for the seated poses (brief 34): the Config (studio/player/client/SeatPoses.luau), its names
-- (SeatPoseNames.luau) and the pure rules (SeatPoseRules.luau). Run from the repo root:
--     luau studio/player/tests/seat_poses.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local N = require("../client/SeatPoseNames")
local SeatPoses = require("../client/SeatPoses")
local SeatPoseRules = require("../client/SeatPoseRules")

local D = N.Decision
local P = N.Pose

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

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local SEATED = { seated = true, holding = false }
local STANDING = { seated = false, holding = false }
local HOLDING = { seated = true, holding = true }
local READY = { [P.LeanBack] = 101, [P.CrossLegs] = 0 }

test("the Config names the four poses in the wheel's order", function()
	local order = { P.LeanBack, P.CrossLegs, P.ChinRest, P.ArmOverBack }
	eq(#SeatPoses.Order, #order, "pose count")
	for i, pose in order do
		eq(SeatPoses.Order[i], pose, "pose " .. i)
	end
end)

test("every pose has an id, an upload name and an upper-case label with no middle dot", function()
	for _, pose in SeatPoses.Order do
		local id, label = SeatPoses.Ids[pose], SeatPoses.Labels[pose]
		eq(type(id), "number", pose .. "'s id")
		assert(id >= 0, pose .. "'s id is negative")
		eq(type(N.Upload[pose]), "string", pose .. "'s upload name")
		eq(type(label), "string", pose .. "'s label")
		eq(label, string.upper(label), pose .. "'s label in upper case")
		eq(string.find(label, "\u{00B7}", 1, true), nil, pose .. "'s label has a middle dot")
	end
	eq(SeatPoses.PageLabel, string.upper(SeatPoses.PageLabel), "the page label in upper case")
end)

test("the labels are the user's words", function()
	eq(SeatPoses.Labels[P.LeanBack], "LEAN BACK", "LeanBack")
	eq(SeatPoses.Labels[P.CrossLegs], "CROSS LEGS", "CrossLegs")
	eq(SeatPoses.Labels[P.ChinRest], "CHIN ON HAND", "ChinRest")
	eq(SeatPoses.Labels[P.ArmOverBack], "ARM OVER BACK", "ArmOverBack")
	-- the wheel's shorter names (the user's, 2026-11-01); the others show their labels
	eq(SeatPoses.Short[P.ChinRest], "CHIN REST", "ChinRest short")
	eq(SeatPoses.Short[P.ArmOverBack], "ARM BACK", "ArmOverBack short")
	eq(SeatPoses.Short[P.LeanBack], nil, "LeanBack short")
	eq(SeatPoses.Short[P.CrossLegs], nil, "CrossLegs short")
end)

test("the upload names are the plain asset names", function()
	eq(N.Upload[P.LeanBack], "SeatLeanBack", "LeanBack")
	eq(N.Upload[P.CrossLegs], "SeatCrossLegs", "CrossLegs")
	eq(N.Upload[P.ChinRest], "SeatChinRest", "ChinRest")
	eq(N.Upload[P.ArmOverBack], "SeatArmOverBack", "ArmOverBack")
end)

test("the fade is the design's", function()
	eq(SeatPoses.FadeSeconds, 0.4, "FadeSeconds")
end)

test("holding: a non-empty item or kind", function()
	eq(SeatPoseRules.holding(nil, nil), false, "nothing")
	eq(SeatPoseRules.holding("", ""), false, "empty strings")
	eq(SeatPoseRules.holding("Soju", nil), true, "an item")
	eq(SeatPoseRules.holding(nil, "Glass"), true, "a kind")
	eq(SeatPoseRules.holding(false, 0), false, "not strings")
end)

test("a pose holds while seated and empty-handed", function()
	eq(SeatPoseRules.holds(SEATED), true, "seated")
	eq(SeatPoseRules.holds(STANDING), false, "stood")
	eq(SeatPoseRules.holds(HOLDING), false, "picked something up")
end)

test("pick: plays a ready pose while seated", function()
	eq(SeatPoseRules.pick(SEATED, P.LeanBack, READY, nil), D.Play, "first pose")
	eq(SeatPoseRules.pick(SEATED, P.LeanBack, READY, P.CrossLegs), D.Play, "swap from another")
end)

test("pick: the pose playing stops", function()
	eq(SeatPoseRules.pick(SEATED, P.LeanBack, READY, P.LeanBack), D.Stop, "same pose")
	eq(SeatPoseRules.pick(STANDING, P.LeanBack, READY, P.LeanBack), D.Stop, "same pose after standing")
end)

test("pick: refused for an unknown pose, an id of 0, standing or holding", function()
	eq(SeatPoseRules.pick(SEATED, P.ChinRest, READY, nil), D.Unknown, "no id")
	eq(SeatPoseRules.pick(SEATED, P.CrossLegs, READY, nil), D.Unready, "id 0")
	eq(SeatPoseRules.pick(STANDING, P.LeanBack, READY, nil), D.NotSeated, "standing")
	eq(SeatPoseRules.pick(HOLDING, P.LeanBack, READY, nil), D.Holding, "holding")
end)

test("ready: only a pose that would play", function()
	eq(SeatPoseRules.ready(SEATED, P.LeanBack, READY), true, "ready")
	eq(SeatPoseRules.ready(SEATED, P.CrossLegs, READY), false, "id 0")
	eq(SeatPoseRules.ready(HOLDING, P.LeanBack, READY), false, "holding")
end)

test("every pose is unready until its upload's id comes back", function()
	for _, pose in SeatPoses.Order do
		local expected = if SeatPoses.Ids[pose] > 0 then D.Play else D.Unready
		eq(SeatPoseRules.pick(SEATED, pose, SeatPoses.Ids, nil), expected, pose)
	end
end)

test("page: the poses in order under the page label", function()
	local page = SeatPoseRules.page(SeatPoses, N.PageKey)
	eq(page.group.key, N.PageKey, "group key")
	eq(page.group.name, SeatPoses.PageLabel, "group name")
	eq(#page.slices, #SeatPoses.Order, "slice count")
	for i, slice in page.slices do
		local pose = SeatPoses.Order[i]
		eq(slice.pose, pose, "slice " .. i .. " pose")
		eq(slice.name, SeatPoses.Labels[pose], "slice " .. i .. " name")
		eq(slice.short, SeatPoses.Short[pose], "slice " .. i .. " short name")
		eq(slice.id, SeatPoses.Ids[pose], "slice " .. i .. " id")
	end
end)

test("page: a pose with no label stops with an error", function()
	local broken = {
		Ids = { [P.LeanBack] = 1 },
		Order = { P.LeanBack },
		Labels = {},
		Short = {},
		PageLabel = SeatPoses.PageLabel,
		FadeSeconds = SeatPoses.FadeSeconds,
		AssetPrefix = SeatPoses.AssetPrefix,
	}
	local ok = pcall(SeatPoseRules.page, broken, N.PageKey)
	eq(ok, false, "missing label")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("seat_poses: " .. table.concat(failed, ", "))
end
