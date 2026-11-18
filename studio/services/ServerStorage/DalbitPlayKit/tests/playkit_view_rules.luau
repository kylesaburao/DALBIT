--!strict
-- Offline tests for the PlayKit view tool's rules (ServerStorage.DalbitPlayKit.PlayKitViewRules; brief 70 item 2). They
-- catch: a mode other than phone or desktop accepted; a fixture value the attribute does not take accepted (a fractional
-- or negative MOON balance, a non-boolean staff mark) or nil (which clears) refused; an unknown fixture name accepted;
-- and the attribute lookup. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_view_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../PlayKitViewRules")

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

local Fixture = Rules.NAMES.Fixture

test("modes are phone and desktop only", function()
	assert(Rules.isMode(Rules.NAMES.Mode.Phone), "Rules.isMode(Rules.NAMES.Mode.Phone)")
	assert(Rules.isMode(Rules.NAMES.Mode.Desktop), "Rules.isMode(Rules.NAMES.Mode.Desktop)")
	assert(not Rules.isMode("tablet"), "not Rules.isMode('tablet')")
	assert(not Rules.isMode(nil), "not Rules.isMode(nil)")
end)

test("a MOON balance is a whole number of 0 or more, or nil", function()
	assert((Rules.checkFixture(Fixture.MoonBalance, 5000)), "(Rules.checkFixture(Fixture.MoonBalance, 5000))")
	assert((Rules.checkFixture(Fixture.MoonBalance, 0)), "(Rules.checkFixture(Fixture.MoonBalance, 0))")
	assert((Rules.checkFixture(Fixture.MoonBalance, nil)), "(Rules.checkFixture(Fixture.MoonBalance, nil))")
	assert(not Rules.checkFixture(Fixture.MoonBalance, 1.5), "not Rules.checkFixture(Fixture.MoonBalance, 1.5)")
	assert(not Rules.checkFixture(Fixture.MoonBalance, -1), "not Rules.checkFixture(Fixture.MoonBalance, -1)")
	assert(not Rules.checkFixture(Fixture.MoonBalance, "5"), "not Rules.checkFixture(Fixture.MoonBalance, '5')")
end)

test("the staff mark is a boolean, or nil", function()
	assert((Rules.checkFixture(Fixture.Staff, false)), "(Rules.checkFixture(Fixture.Staff, false))")
	assert((Rules.checkFixture(Fixture.Staff, true)), "(Rules.checkFixture(Fixture.Staff, true))")
	assert((Rules.checkFixture(Fixture.Staff, nil)), "(Rules.checkFixture(Fixture.Staff, nil))")
	assert(not Rules.checkFixture(Fixture.Staff, 1), "not Rules.checkFixture(Fixture.Staff, 1)")
end)

test("an unknown fixture has no attribute and takes no value", function()
	assert(
		Rules.fixtureAttr("Nope", { [Fixture.Staff] = "x" }) == nil,
		"Rules.fixtureAttr('Nope', { [Fixture.Staff] = 'x' }) == nil"
	)
	assert(
		Rules.fixtureAttr(Fixture.Staff, { [Fixture.Staff] = "x" }) == "x",
		"Rules.fixtureAttr(Fixture.Staff, { [Fixture.Staff] = 'x' }) == 'x'"
	)
	local ok, why = Rules.checkFixture("Nope", 1)
	assert(not ok and why ~= nil, "not ok and why ~= nil")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("playkit_view_rules: " .. table.concat(failed, ", "))
end
