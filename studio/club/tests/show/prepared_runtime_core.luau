--!strict
-- Prepared heads keep compiler parity, plain data, live baseline readers and independent sessions.
-- Run from the repo root:
--     luau studio/club/tests/show/prepared_runtime_core.luau
local Core = require("../../client/Show/ShowCore")
local Names = require("../../client/Show/ShowNames")
local Types = require("../../client/Show/ShowTypes")
local Rig = require("./rig")
local scenes: { Types.SceneId } = { Names.SceneId.Baseline, Names.SceneId.Orbit, Names.SceneId.Hammer }
local config = Rig.config(scenes)
local made = Core.prepare(config)
assert(made.ok, "preparation failed")
local data = made.value
local plain: (unknown) -> ()
plain = function(value: unknown)
	local kind = type(value)
	assert(kind ~= "function" and kind ~= "thread" and kind ~= "userdata", "prepared data contains runtime state")
	if type(value) == "table" then
		for key, child in value :: { [unknown]: unknown } do
			plain(key)
			plain(child)
		end
	end
end
plain(data)
local oracle = Core.new(config)
assert(oracle.ok, "oracle failed")
local hydrated = Core.hydrate(data, config.baselineSource)
local normal: Types.ComfortPolicy = { flashMaxRate = 3, reduceMotion = false }
local calm: Types.ComfortPolicy = { flashMaxRate = 3, reduceMotion = true }
local function same(a: { Types.FixtureIntent }, b: { Types.FixtureIntent })
	assert(#a == #b, "fixture count")
	for i, value in a do
		local other = b[i]
		assert(
			value.fixtureId == other.fixtureId
				and value.pan == other.pan
				and value.tilt == other.tilt
				and value.speed == other.speed
				and value.intensity == other.intensity
				and value.valid == other.valid
				and value.reason == other.reason
				and value.beamWidth == other.beamWidth,
			"prepared intent differs"
		)
		local left, right = value.color, other.color
		assert((left == nil) == (right == nil), "color presence")
		if left ~= nil and right ~= nil then
			assert(left.x == right.x and left.y == right.y and left.z == right.z, "color values")
		end
	end
end
for _, policy in { normal, calm } do
	for _, time in { 0, 0.125, 3, 17.5, 41, 56.25, 70, 99 } do
		local a: { Types.FixtureIntent }, b: { Types.FixtureIntent } = {}, {}
		oracle.value.evaluate(time, policy, a)
		hydrated.evaluate(time, policy, b)
		same(a, b)
		for _, scene: Types.SceneId in scenes do
			oracle.value.evaluateForced(scene, time, policy, a)
			hydrated.evaluateForced(scene, time, policy, b)
			same(a, b)
		end
	end
end
local level = 0.1
local function live(_id: string, _time: number, _beat: number): Types.BaselineLight
	return { intensity = level }
end
local first, second = Core.hydrate(data, live), Core.hydrate(data, config.baselineSource)
local a: { Types.FixtureIntent }, b: { Types.FixtureIntent } = {}, {}
first.evaluateForced(Names.SceneId.Baseline, 3, normal, a)
second.evaluateForced(Names.SceneId.Baseline, 3, normal, b)
local initial = a[1].intensity
level = 0.2
first.evaluateForced(Names.SceneId.Baseline, 3, normal, a)
assert(a[1].intensity > initial, "baseline reader was saved instead of rebound")
assert(a ~= b and a[1] ~= b[1], "sessions share output")
print("PASS prepared runtime core ordinary/forced/comfort/live baseline parity")
