--!strict
-- Offline tests for WorkGearPlan (brief 61 items 88 and 103): a kit change's take and give, the grip hand, a round
-- part's turn, the steel tongs, the flair's fit, the tray's seat and
-- when letting go of a tool ends the hold pose. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitWork/tests/workgearplan.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. WorkGear (the Tools
-- themselves) needs the Roblox runtime and is checked in Studio; what it decides is here.
local WorkGearNames = require("../../../ReplicatedStorage/DalbitWork/WorkGearNames")
local WorkGearPlan = require("../WorkGearPlan")

local P = WorkGearPlan
local Tool = WorkGearNames.Tool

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

local function eq(got: any, want: any, what: string)
	if got ~= want then
		error(what .. ": got " .. tostring(got) .. ", want " .. tostring(want), 2)
	end
end

local function list(t: { any }): string
	local out = {}
	for _, v in t do
		table.insert(out, tostring(v))
	end
	return table.concat(out, ",")
end

-- catches: a renewed shift stripping the tools, a kit change re-making a tool it keeps, or a lost order
test("a kit change takes and gives only what differs", function()
	local d = P.diff({ Tool.Knife, Tool.Ladle }, { Tool.Knife, Tool.Ladle })
	eq(#d.take + #d.give, 0, "the same kit")
	d = P.diff({}, { Tool.Cloth, Tool.Tray })
	eq(list(d.give), "Cloth,Tray", "clock-in gives the kit in order")
	eq(#d.take, 0, "clock-in takes nothing")
	d = P.diff({ Tool.Cloth, Tool.Tray }, {})
	eq(list(d.take), "Cloth,Tray", "clock-out takes the kit")
	d = P.diff({ Tool.Cloth, Tool.Tray }, { Tool.Tray, Tool.Knife })
	eq(list(d.take), "Cloth", "a chip change takes what goes")
	eq(list(d.give), "Knife", "and gives only what is new")
end)

local NAMES: WorkGearPlan.HandNames = {
	GripPart = "RH",
	GripPartR6 = "RA",
	GripPartLeft = "LH",
	GripPartLeftR6 = "LA",
	GripAttachment = "RG",
	GripAttachmentLeft = "LG",
}

-- catches: a LEFT-HANDED player's tool in the right hand, or an R6 body with no hand found
test("the grip hand: the left for a LEFT-HANDED player, R15's hand before R6's arm", function()
	local right = P.hand(false, NAMES)
	eq(list(right.parts), "RH,RA", "right parts")
	eq(right.attachment, "RG", "right grip")
	local left = P.hand(true, NAMES)
	eq(list(left.parts), "LH,LA", "left parts")
	eq(left.attachment, "LG", "left grip")
end)

-- catches: a round part lying across the handle (Roblox's cylinder runs along x) or a config table changed in place
test("a round part turns to run up the handle", function()
	local part = { size = { 0.3, 0.15, 0.2 }, at = { 0, 0.75, 0 }, finish = "Stainless", round = true }
	local s = P.shape(part)
	eq(list(s.size), "0.15,0.3,0.2", "size, y first")
	eq(s.roll, true, "rolled")
	eq(list(s.at), "0,0.75,0", "at")
	s.at[1] = 9
	eq(part.at[1], 0, "the config's part is not changed")
	local flat = P.shape({ size = { 0.4, 0.05, 0.3 }, at = { 0, 0, 0 }, finish = "OatmealLinen" })
	eq(list(flat.size), "0.4,0.05,0.3", "a box keeps its size")
	eq(flat.roll, false, "a box does not roll")
end)

-- catches: steel tongs off the fist, sticks touching, or lying across the hand
test("the steel tongs: two sticks Gap apart, the hinge at the fist, the tips up", function()
	local sticks = P.steelTongs({ L = 1, W = 0.04, Gap = 0.08 })
	eq(#sticks, 2, "two sticks")
	eq(list(sticks[1].size), "0.04,1,0.04", "a stick's size")
	eq(sticks[1].at[1], -0.04, "the left stick")
	eq(sticks[2].at[1], 0.04, "the right stick")
	eq(sticks[1].at[2], 0.5, "from the fist up")
end)

-- catches: the jade tongs at their table size in the hand, or a zero-length model dividing by zero
test("the flair fits the steel tongs' length", function()
	eq(P.fit(2, 1), 0.5, "halved")
	eq(P.fit(1, 1), 1, "kept")
	eq(P.fit(0, 1), nil, "no length")
	eq(P.fit(1, 0), nil, "no target")
end)

-- catches: the tray's board through the hand
test("the tray rests on the fist", function()
	eq(list(P.trayAt(0.07)), "0,0,0.035", "half its thickness above")
end)

-- catches: the kit taken back with a tool in hand leaving the hold pose looping (JOB-R1-3)
test("letting go of a tool in hand ends the pose unless another tool is out", function()
	eq(P.poseEnds(true, false), true, "the last tool in hand put away or taken back")
	eq(P.poseEnds(true, true), false, "another tool still out keeps the pose")
	eq(P.poseEnds(false, false), false, "a tool never in hand started no pose")
	eq(P.poseEnds(false, true), false, "nor with another out")
end)

-- catches: the finish map naming a tool that does not exist
test("the finish map names known tools", function()
	for tool in P.FINISH do
		eq(WorkGearNames.Tool[tool], tool, "a known tool")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
