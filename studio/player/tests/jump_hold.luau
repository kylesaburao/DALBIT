--!strict
-- Run from the repo root: luau studio/player/tests/jump_hold.luau
local JumpHold = require("../client/JumpHold")
local SprintRules = require("../client/SprintRules")
local Reason = JumpHold.Reason
type Body = { enabled: boolean }
local set = JumpHold.new(function(body: Body)
	return body.enabled
end, function(body: Body, enabled: boolean)
	body.enabled = enabled
end)

for _, initial in { true, false } do
	local old = { enabled = initial }
	local replacement = { enabled = true }
	set(old, Reason.Cover, true)
	set(old, Reason.Cover, true)
	set(old, Reason.Photo, true)
	set(old, Reason.Cover, false)
	assert(not old.enabled and not SprintRules.disc(true, true, old.enabled), "PHOTO lost its hold")
	set(old, Reason.Photo, false)
	assert(
		old.enabled == initial and SprintRules.disc(true, true, old.enabled) == initial,
		"jump or RUN failed to restore"
	)
	set(old, Reason.Ride, true)
	set(old, Reason.Cover, true)
	set(old, Reason.Ride, false)
	assert(not old.enabled, "seat unlock bypassed cover")
	set(replacement, Reason.Photo, true)
	set(old, Reason.Cover, false)
	assert(old.enabled == initial and not replacement.enabled, "old character changed replacement")
	set(replacement, Reason.Photo, false)
	assert(replacement.enabled, "respawn inherited a hold")
end
print("2 passed, 0 failed")
