--!strict
-- luau studio/player/tests/hud_tween.luau
-- Model each disposable Fusion scope as one timer. Numeric targets stand in
-- for distinct GUI states. Interpolation itself belongs to Fusion.
local Life = require("../client/HudTweenLife")

local starts, cleanups = 0, 0
local function mount()
	local delayed: { () -> () } = {}
	local targets: { number } = {}
	local commits: { number } = {}
	local function start(): Life.Animation<number>
		starts += 1
		return {
			retarget = function(target: number)
				table.insert(targets, target)
			end,
			cleanup = function()
				cleanups += 1
			end,
		}
	end
	local set, destroy = Life.new(0, start, function(settle)
		table.insert(delayed, settle)
	end, function(target)
		table.insert(commits, target)
	end)
	return { set = set, destroy = destroy, delayed = delayed, targets = targets, commits = commits }
end

local fade = mount()
fade.set(0)
assert(starts == 0 and #fade.delayed == 0, "idle mount started a timer")
fade.set(1)
fade.set(1)
fade.set(0)
fade.set(1)
assert(starts == 1 and #fade.delayed == 3, "duplicate or interrupted goal restarted the burst")
assert(table.concat(fade.targets, ",") == "1,0,1", "wrong retarget order")
fade.delayed[1]()
fade.delayed[2]()
assert(cleanups == 0 and #fade.commits == 0, "stale settlement won")
fade.delayed[3]()
fade.set(1)
assert(
	starts == 1 and cleanups == 1 and #fade.commits == 1 and fade.commits[1] == 1,
	"wrong final value or duplicate restart"
)
fade.set(0)
fade.destroy()
fade.set(1)
assert(starts == 2 and cleanups == 2, "destroy leaked or restarted")
local fresh = mount()
fresh.set(1)
fade.delayed[4]()
assert(#fade.commits == 1 and #fresh.commits == 0 and starts - cleanups == 1, "old settlement affected remount")
fresh.delayed[1]()
fresh.destroy()
assert(fresh.commits[1] == 1 and starts == cleanups, "fresh mount failed to settle")

-- Audit sample sizes, independent of the limit on food and drink tools.
for _, slots in { 0, 1, 10 } do
	local controllers = { mount() } -- indicator
	for _ = 1, slots do
		table.insert(controllers, mount())
	end
	assert(starts == cleanups, "idle slot started a timer")
	for i, controller in controllers do
		controller.set(i)
		assert(starts - cleanups == i, "expected one timer per active controller")
	end
	for i, controller in controllers do
		controller.delayed[1]()
		assert(
			controller.commits[1] == i and starts - cleanups == #controllers - i,
			"settlement changed another controller"
		)
		controller.destroy()
	end
	assert(starts == cleanups, "settled timers leaked")
	print("PASS", slots, "slots plus indicator", #controllers, "active timers, zero settled")
end
