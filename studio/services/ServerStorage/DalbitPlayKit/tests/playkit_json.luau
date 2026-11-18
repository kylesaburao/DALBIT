--!strict
-- Offline tests for the PlayKit's JSON (ServerStorage.DalbitPlayKit.PlayKitJson; brief 70 item 2). They catch: an
-- object's keys out of sorted order, or opts.keys not keeping only its keys in its order; an array read as an object or
-- the reverse; a number not rounded to DECIMALS places, a "-0", or NaN and the infinities not null; a string not
-- escaped; a cycle or a deep table that never ends; and a long reply not cut at maxChars with the trim marker, or cut
-- inside a UTF-8 character; an object's lists before its scalar fields, so a cut loses them; and a Roblox kind shaped
-- wrong (shape, driven with tables). Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_json.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitJson = require("../PlayKitJson")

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
local function same(got: string, want: string)
	if got ~= want then
		error("got " .. got .. ", want " .. want, 2)
	end
end

test("scalars and nil", function()
	same(PlayKitJson.encode(nil), "null")
	same(PlayKitJson.encode(true), "true")
	same(PlayKitJson.encode(false), "false")
	same(PlayKitJson.encode(42), "42")
	same(PlayKitJson.encode("hi"), '"hi"')
end)

test("numbers round to DECIMALS places, with no -0, and NaN and the infinities are null", function()
	local step = 10 ^ -PlayKitJson.DECIMALS
	same(PlayKitJson.encode(1.23456789), "1.235")
	same(PlayKitJson.encode(2.5), "2.5")
	same(PlayKitJson.encode(-step / 10), "0")
	same(PlayKitJson.encode(3 + step / 10), "3")
	same(PlayKitJson.encode(0 / 0), "null")
	same(PlayKitJson.encode(math.huge), "null")
	same(PlayKitJson.encode(-math.huge), "null")
	same(PlayKitJson.encode({ 1.0004, -7 }), "[1,-7]")
end)

test("strings are escaped", function()
	same(PlayKitJson.encode('a"b\\c\nd\te\1'), '"a\\"b\\\\c\\nd\\te\\u0001"')
	same(PlayKitJson.encode("달빛"), '"달빛"')
end)

test("arrays, objects and the empty table", function()
	same(PlayKitJson.encode({}), "[]")
	local mixed: { any } = { 1, "a", true }
	same(PlayKitJson.encode(mixed), '[1,"a",true]')
	same(PlayKitJson.encode({ b = 1, a = 2, c = { x = 1 } }), '{"a":2,"b":1,"c":{"x":1}}')
	same(PlayKitJson.encode({ [1] = "a", [3] = "c" }), '{"1":"a","3":"c"}')
	same(PlayKitJson.encode({ 1, 2, x = 3 }), '{"1":1,"2":2,"x":3}')
end)

test("opts.keys keeps only its keys, in its order, at the top level", function()
	local value = { a = 1, b = { a = 1, z = 2 }, c = 3 }
	same(PlayKitJson.encode(value, { keys = { "c", "b", "missing" } }), '{"c":3,"b":{"a":1,"z":2}}')
end)

test("a cycle and a deep table end", function()
	local loop: { [string]: any } = { name = "x" }
	loop.self = loop
	same(PlayKitJson.encode(loop), '{"name":"x","self":"<cycle>"}')
	local shared = { 1 }
	same(PlayKitJson.encode({ shared, shared }), "[[1],[1]]")
	local deep: { [string]: any } = {}
	local at = deep
	for _ = 1, PlayKitJson.MAX_DEPTH + 5 do
		local inner = {}
		at.d = inner
		at = inner
	end
	local text = PlayKitJson.encode(deep, { maxChars = math.huge })
	assert(string.find(text, "<depth>", 1, true) ~= nil, "no depth marker in " .. text)
end)

test("a long reply is cut at maxChars with the trim marker", function()
	local list = table.create(500, "abcdefghij")
	local whole = PlayKitJson.encode(list, { maxChars = math.huge })
	local limit = 100
	local text = PlayKitJson.encode(list, { maxChars = limit })
	local marker = string.format(PlayKitJson.TRIM_MARKER, limit, #whole)
	same(text, string.sub(whole, 1, limit) .. marker)
	local short = PlayKitJson.encode(list, { maxChars = #whole })
	same(short, whole)
	local default = PlayKitJson.encode(list)
	assert(#default < #whole, "the default limit did not cut a reply of " .. #whole .. " chars")
	assert(
		string.sub(default, 1, PlayKitJson.DEFAULT_MAX_CHARS) == string.sub(whole, 1, PlayKitJson.DEFAULT_MAX_CHARS),
		"the default cut is not at DEFAULT_MAX_CHARS"
	)
end)

test("an object's scalar fields come before its tables, so a cut keeps them", function()
	same(PlayKitJson.encode({ a = { 1 }, z = 1, b = "x", c = {} }), '{"b":"x","z":1,"a":[1],"c":[]}')
	local errors = {}
	for i = 1, 400 do
		errors[i] = { message = "an error line", count = 1, at = i }
	end
	local text = PlayKitJson.encode({ errors = errors, ready = true, undone = 3, failed = { "x" } })
	local marker = string.find(text, "...[trimmed", 1, true)
	assert(marker ~= nil, "the long reply was not trimmed")
	for _, field in { '"ready":true', '"undone":3' } do
		local at = string.find(text, field, 1, true)
		assert(at ~= nil and at < marker, field .. " is not before the cut")
	end
end)

test("shape encodes the Roblox kinds from their fields", function()
	same(assert(PlayKitJson.shape("Vector3", { X = 1, Y = 2.00049, Z = -3 })), "[1,2,-3]")
	same(assert(PlayKitJson.shape("Vector2", { X = 0.5, Y = 4 })), "[0.5,4]")
	same(assert(PlayKitJson.shape("Color3", { R = 1, G = 0.5, B = 0 })), "[255,127.5,0]")
	local cframe = {
		Position = { X = 1, Y = 2, Z = 3 },
		ToEulerAnglesYXZ = function(_self: any): (number, number, number)
			return 0, math.pi / 2, 0
		end,
	}
	same(assert(PlayKitJson.shape("CFrame", cframe)), "[1,2,3,0,90,0]")
	local part = {
		GetFullName = function(_self: any): string
			return "Workspace.Part"
		end,
	}
	same(assert(PlayKitJson.shape("Instance", part)), '"Workspace.Part"')
	same(assert(PlayKitJson.shape("EnumItem", { Name = "Custom" })), '"Custom"')
	assert(PlayKitJson.shape("UDim2", {}) == nil, "an unshaped kind gave an encoding")
end)

test("a cut never splits a UTF-8 character", function()
	local text = PlayKitJson.encode("달빛달빛", { maxChars = 3 })
	-- '"' then the first character's three bytes: a limit of 3 falls inside it, so the cut keeps only the quote
	local kept = string.format(PlayKitJson.TRIM_MARKER, 1, #PlayKitJson.encode("달빛달빛"))
	same(text, '"' .. kept)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("playkit_json: " .. table.concat(failed, ", "))
end
