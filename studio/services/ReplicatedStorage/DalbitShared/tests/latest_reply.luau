--!strict
-- Run from the repo root: luau studio/services/ReplicatedStorage/DalbitShared/tests/latest_reply.luau
local Latest = require("../LatestReply")
local Staff = require("../../../../sky/StaffRules")
local Layout = require("../../../../sky/client/PanelLayout")
local EmoteFood = require("../../../../player/EmoteFood")
local EmoteNames = require("../../../../player/client/EmoteNames")
local Answers = require("../../../../sky/client/SkyNames").BannerAnswer

for _, reverse in { true, false } do
	local stream: Latest.Stream<string> = Latest.new()
	local first = Latest.send(stream, "first")
	Latest.clear(stream)
	local second = Latest.send(stream, "second")
	local function respond(id: number, drink: string?)
		assert(Latest.valid(id), "invalid generated ID")
		local raised = EmoteFood.cheers(drink, function()
			return true
		end, function()
			return true
		end)
		local verdict = if raised then EmoteNames.Cheers.Glass else EmoteNames.Cheers.Empty
		local selected = Latest.take(stream, id)
		if id == first then
			assert(selected == nil, "stale CHEERS reply consumed the next pick")
		else
			assert(selected == "second" and verdict == EmoteNames.Cheers.Glass, "latest CHEERS verdict lost")
		end
	end
	if not reverse then
		respond(first, nil)
	end
	respond(second, "drink")
	if reverse then
		respond(first, nil)
	end
	assert(Latest.take(stream, second) == nil, "duplicate reply")
end

local drafts: Latest.Stream<string> = Latest.new()
local a = Latest.send(drafts, "A")
local _, _, control = Staff.press(nil, 0, 1, "A", a)
local _, _, queued = Staff.press(control, 0, 1, "B", Latest.send(drafts, "B"))
local _, _, newest = Staff.press(queued, 0, 1, "C", Latest.send(drafts, "C"))
local text = Staff.release(newest, 1, 1)
assert(text == "C" and newest.sequence == drafts.serial, "pending text and sequence went out of step")
assert(Latest.valid(nil) and Latest.take(drafts, nil) == nil, "chat or legacy answer consumed a draft")
assert(Latest.take(drafts, a) == nil and Latest.take(drafts, queued.sequence) == nil, "early banner accepted")
assert(
	not Layout.bannerClears("edited", Latest.take(drafts, newest.sequence), Answers.Taken, Answers.Taken),
	"edit lost"
)
local same = Latest.send(drafts, "C")
assert(Layout.bannerClears("C", Latest.take(drafts, same), Answers.Taken, Answers.Taken), "current draft kept")
local invalidIds: { unknown } = { false, {}, "1", -1, 0, 1.5, math.huge, 0 / 0 }
for _, invalid in invalidIds do
	assert(not Latest.valid(invalid), "invalid sequence accepted")
end
print("3 passed, 0 failed")
