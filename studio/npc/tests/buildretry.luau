-- Offline tests for BuildRetry (a failed body build is tried again, then built plain; F4-09). Run from the repo root:
--     luau studio/npc/tests/buildretry.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The attempts, the
-- waits and the warnings are scripted in the tests, so no clock runs, and every expectation is worked by hand.
local BuildRetry = require("../BuildRetry")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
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

-- a run of attempts: outcomes[i] is whether the i-th build succeeds; records the kinds built, waits and warnings
local function drive(spec: BuildRetry.Spec, outcomes: { boolean })
	local kinds: { string }, waits: { number }, said: { string } = {}, {}, {}
	local body = BuildRetry.run(spec, function(plain: boolean)
		table.insert(kinds, if plain then "plain" else "look")
		local ok = outcomes[#kinds]
		if ok == nil then
			error("attempted past the scripted outcomes")
		end
		return if ok then { plain = plain } else nil, "load failed"
	end, function(seconds: number)
		table.insert(waits, seconds)
	end, function(line: string)
		table.insert(said, line)
	end)
	return body, table.concat(kinds, ","), waits, said
end

local LOOK = { name = "Hana", look = true, tries = 2, gap = 7 }

test("next: retry up to tries, then plain for a look, then give for the plain body", function()
	eq(BuildRetry.next(1, false, 2), BuildRetry.Step.Retry, "first failure")
	eq(BuildRetry.next(2, false, 2), BuildRetry.Step.Retry, "second failure")
	eq(BuildRetry.next(3, false, 2), BuildRetry.Step.Plain, "past the tries: plain")
	eq(BuildRetry.next(3, true, 2), BuildRetry.Step.Give, "the plain body's own tries are spent")
	eq(BuildRetry.next(1, false, 0), BuildRetry.Step.Plain, "no tries: straight to plain")
end)

test("a look that builds first time is built once, no wait, no warning", function()
	local body, kinds, waits, said = drive(LOOK, { true })
	eq(body ~= nil, true, "a body")
	eq(kinds, "look", "one look build")
	eq(#waits + #said, 0, "no wait or warning")
end)

test("a transient failure is retried, so the post gets its body", function()
	local body, kinds, waits, said = drive(LOOK, { false, true })
	eq(body ~= nil and not body.plain, true, "the look's own body")
	eq(kinds, "look,look", "tried twice")
	eq(#waits, 1, "one wait")
	eq(waits[1], 7, "for the gap")
	eq(#said, 0, "no warning when the retry works")
end)

test("a look that never builds is retried tries times, then built plain with one warning", function()
	local body, kinds, waits, said = drive(LOOK, { false, false, false, true })
	eq(body ~= nil and body.plain, true, "a plain body")
	eq(kinds, "look,look,look,plain", "the look three times (one and tries), then plain")
	eq(#waits, 2, "waited between the look's tries only")
	eq(#said, 1, "one warning")
	eq(string.find(said[1], "Hana", 1, true) ~= nil and string.find(said[1], "plain", 1, true) ~= nil, true, "names it")
end)

test("a nil look is the plain body from the start, retried, and given up on with one warning", function()
	local body, kinds, waits, said = drive({ name = "Min", look = false, tries = 2, gap = 7 }, { false, false, false })
	eq(body, nil, "no body")
	eq(kinds, "plain,plain,plain", "never a look build")
	eq(#waits, 2, "two waits")
	eq(#said, 1, "one warning")
end)

test("the plain fall-back's failures are counted afresh, not on top of the look's", function()
	local body, kinds = drive(LOOK, { false, false, false, false, true })
	eq(body ~= nil and body.plain, true, "the plain body after one failed plain build")
	eq(kinds, "look,look,look,plain,plain", "plain gets its own retry")
end)

test("a look and its plain body both failing gives nil and two warnings", function()
	local body, _, waits, said = drive(LOOK, { false, false, false, false, false, false })
	eq(body, nil, "no body")
	eq(#waits, 4, "two waits for the look, two for the plain")
	eq(#said, 2, "the fall-back, then the give-up")
end)

test("staff post: entry failure after fallback backs off, stops on success, exhaustion or teardown", function()
	local attempts, waits, alive = 0, {}, true
	local function live(): boolean
		return alive
	end
	local function enter(): boolean
		attempts += 1
		return attempts == 3
	end
	local function wait(seconds: number)
		table.insert(waits, seconds)
	end
	eq(BuildRetry.post(3, 2, live, enter, wait), true, "restored")
	eq(attempts, 3, "no duplicate")
	eq(table.concat(waits, ","), "2,4", "bounded backoff")
	attempts = 0
	eq(BuildRetry.post(1, 2, live, enter, wait), false, "exhausted")
	eq(attempts, 2, "bounded attempts")
	eq(
		BuildRetry.post(3, 2, live, function()
			attempts += 1
			return false
		end, function()
			alive = false
		end),
		false,
		"house gone"
	)
	eq(attempts, 3, "no entry after teardown")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
