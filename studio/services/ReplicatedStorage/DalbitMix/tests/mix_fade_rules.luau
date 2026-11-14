--!strict
-- Offline test of the micro-fade rules (DalbitMix/MixFadeRules.luau). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_fade_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixFadeRules = require("../MixFadeRules")

local S = MixConfig.Fade.Seconds
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function near(a: number, b: number, tolerance: number, what: string)
	expect(math.abs(a - b) <= tolerance, what .. ": " .. tostring(a) .. " vs " .. tostring(b))
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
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

test("no fade is full gain and inactive", function()
	local f = MixFadeRules.new()
	expect(MixFadeRules.gain(f, 5, S) == 1 and not MixFadeRules.active(f, 5, S), "idle")
	expect(not MixFadeRules.falling(f) and not MixFadeRules.stopDue(f, 5, S), "no stop waiting")
	-- failure caught: a deck muted or stopped with no discontinuity
end)

test("rise: silent at once, full after the fade seconds", function()
	local f = MixFadeRules.new()
	MixFadeRules.rise(f, 10)
	expect(MixFadeRules.gain(f, 10, S) == 0 and MixFadeRules.active(f, 10, S), "silent at the start")
	near(MixFadeRules.gain(f, 10 + S / 2, S), 0.5, 1e-9, "half way")
	expect(MixFadeRules.gain(f, 10 + 2 * S, S) == 1 and not MixFadeRules.active(f, 10 + 2 * S, S), "full at the end")
	-- failure caught: a click at a seek or start, or a gate that never opens
end)

test("fall: ends in silence and then the stop is due, once", function()
	local f = MixFadeRules.new()
	MixFadeRules.fall(f, 10)
	expect(MixFadeRules.falling(f) and not MixFadeRules.stopDue(f, 10 + S / 2, S), "not yet")
	expect(MixFadeRules.gain(f, 10 + 2 * S, S) == 0 and MixFadeRules.stopDue(f, 10 + 2 * S, S), "due at silence")
	MixFadeRules.fall(f, 10 + S / 2) -- a second stop request keeps the first ramp
	expect(MixFadeRules.stopDue(f, 10 + 2 * S, S), "the ramp was not restarted")
	MixFadeRules.clear(f)
	expect(MixFadeRules.gain(f, 11, S) == 1 and not MixFadeRules.falling(f), "cleared")
	-- failure caught: a stop that never fires, or one pushed back by every pass that asks again
end)

test("a stop wanted playing again rises from silence", function()
	local f = MixFadeRules.new()
	MixFadeRules.fall(f, 10)
	MixFadeRules.rise(f, 10 + S / 2)
	expect(not MixFadeRules.falling(f) and not MixFadeRules.stopDue(f, 10 + 2 * S, S), "no stop waits")
	-- failure caught: a deck stopped after a Play pressed during its ramp out
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
