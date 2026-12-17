--!strict
-- Run from the repo root: luau studio/context/tests/build_progress.luau
local BuildProgress = require("../BuildProgress")
local state = BuildProgress.State
local job: BuildProgress.Job = { state = state.running, t0 = 0, generation = 1, cancel = false }
local visits = 0
local watched = job
setmetatable(watched, {
	__index = function(_, key)
		if key == "folder" then
			visits += 1
		end
		return nil
	end,
})
local function expect(text: string)
	local line = BuildProgress.status("test", job, 1)
	assert(string.find(line, text, 1, true) ~= nil, line)
end
expect("starting")
job.progress = "building"
expect("building")
job.cancel = true
expect("cancelling")
for _, terminal in { state.done, state.failed, state.cancelled } do
	job.state = terminal
	job.result = "terminal"
	expect(terminal)
	expect("terminal")
end
assert(visits == 0, "polls must not touch the unfinished tree")
print("ALL PASS")
