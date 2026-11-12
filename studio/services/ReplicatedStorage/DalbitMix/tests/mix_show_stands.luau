--!strict
-- Offline test of the ShowStands attribute's encoding (DalbitMix/MixShowStands.luau, brief 61 item 148): the stands a player
-- holding the decks plays at round-trip through the string the server writes; nil or empty reads as none; anything else that
-- isn't whole positive stand indexes is unreadable. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_show_stands.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixShowStands = require("../MixShowStands")
local MixVenueNames = require("../MixVenueNames")

local passed, failed = 0, {}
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
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

test("the attribute is MixVenueNames' ShowStands", function()
	expect(MixShowStands.Attr == MixVenueNames.Attr.ShowStands, "a second name for the attribute")
end)

test("two stands round-trip in their order", function()
	local text = MixShowStands.encode({ 2, 3 })
	expect(text == "2" .. MixVenueNames.Encoding.StandSeparator .. "3", "encoded as " .. text)
	local stands, ok = MixShowStands.decode(text)
	expect(ok and stands ~= nil and #stands == 2 and stands[1] == 2 and stands[2] == 3, "decoded wrong")
	local one, oneOk = MixShowStands.decode(MixShowStands.encode({ 4 }))
	expect(oneOk and one ~= nil and #one == 1 and one[1] == 4, "one stand")
end)

test("nil or empty: none, readable", function()
	for _, value in { nil, "" } :: { unknown } do
		local stands, ok = MixShowStands.decode(value)
		expect(stands == nil and ok, "a stand from " .. tostring(value))
	end
end)

test("anything else: unreadable", function()
	for _, value in { 2, true, "2,", "a", "0", "-1", "1.5", "2;3" } :: { unknown } do
		local stands, ok = MixShowStands.decode(value)
		expect(stands == nil and not ok, "read " .. tostring(value))
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_show_stands: " .. table.concat(failed, ", "))
end
