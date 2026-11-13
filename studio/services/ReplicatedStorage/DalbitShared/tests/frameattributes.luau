--!strict
-- Offline tests for FrameAttributes (ReplicatedStorage.DalbitShared.FrameAttributes), on a stand-in instance holding
-- attributes in a table. Run from the repo root (the bundle resolves the BuildingFrame symlink beside FrameAttributes):
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/frameattributes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The frame is the
-- tests' own, turned by a yaw no float32 holds exactly.
local FrameAttributes = require("../FrameAttributes")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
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

-- an instance's attributes, as GetAttribute and SetAttribute give them
local function stand(): any
	local attrs: { [string]: any } = {}
	return {
		GetAttribute = function(_, k: string): any
			return attrs[k]
		end,
		SetAttribute = function(_, k: string, v: any)
			attrs[k] = v
		end,
	}
end

local FRAME =
	table.freeze({ plateX = 1.25, plateY = -3.5, siteX = 1468.864, siteY = -616.338, yaw = -29.037, y0 = -299 })

-- Catches a frame that reaches the client changed (a field lost, renamed or rounded).
test("write then read gives the same numbers", function()
	local inst = stand()
	FrameAttributes.write(inst, FRAME)
	local whole, f = FrameAttributes.read(inst)
	eq(whole, true, "whole")
	assert(f ~= nil, "a frame")
	for k, v in FRAME do
		eq((f :: any)[k], v, k)
	end
end)

-- Catches an unframed box read as broken, or a broken frame read as a frame.
test("no attributes: no frame; some, or a non-number: not whole", function()
	local whole, f = FrameAttributes.read(stand())
	eq(whole, true, "none set: whole")
	eq(f, nil, "none set: no frame")
	local part = stand()
	part:SetAttribute(FrameAttributes.Attr.yaw, FRAME.yaw)
	whole, f = FrameAttributes.read(part)
	eq(whole, false, "one set: not whole")
	eq(f, nil, "one set: no frame")
	local wrong = stand()
	FrameAttributes.write(wrong, FRAME)
	wrong:SetAttribute(FrameAttributes.Attr.y0, "high")
	whole, f = FrameAttributes.read(wrong)
	eq(whole, false, "a string: not whole")
	eq(f, nil, "a string: no frame")
end)

test("the attribute names are frozen and distinct", function()
	assert(table.isfrozen(FrameAttributes.Attr), "frozen")
	local seen: { [string]: boolean } = {}
	local n = 0
	for _, v in FrameAttributes.Attr do
		eq(seen[v], nil, v .. " once")
		seen[v] = true
		n += 1
	end
	eq(n, 6, "one per Frame field")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
