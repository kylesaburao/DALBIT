--!strict
-- Run from the repo root with luau studio/sound/tests/room_tween.luau
local RoomTween = require("../client/RoomTween")
type Level = { value: number }
type Job = { active: boolean }
local starts, cancels = 0, 0
local job = { active = false }
local update = RoomTween.new(function(target: Level)
	return target.value
end, function(_target: Level, _goal: number): Job
	starts += 1
	job = { active = true }
	return job
end, function(t: Job)
	return t.active
end, function(t: Job)
	t.active = false
	cancels += 1
end)
local a, b = { value = 0 }, { value = 0 }
update(a, 1)
update(a, 1)
assert(starts == 1, "restarted an active fade")
a.value, job.active = 1, false
update(a, 1)
assert(starts == 1, "restarted a settled fade")
a.value = 0
update(a, 1)
assert(starts == 2, "ignored drift")
update(b, 1)
assert(starts == 3 and cancels == 1, "missed replacement at same goal")
update(b, 0)
assert(starts == 3 and cancels == 2, "a reversal at the starting level left the old tween running")
update(b, 1)
update(nil, 1)
assert(cancels == 3, "stream-out left an active tween")
update(b, 1)
assert(starts == 5, "stream-in missed goal")
print("1 passed, 0 failed")
