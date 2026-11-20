-- Offline test for the per-session mesh template cache, studio/services/ReplicatedStorage/DalbitProfile/
-- ProfileMeshCache.luau, with a fake seam (create counts and may error; the cache builds inline). Each test names the
-- failure it catches: the first get of a ready item returning nil (the first equip would show the parts version);
-- a later request starting a second create (duplicate clones); a failing create (an error) leaving the item without a
-- final state, retrying every request, or warning more than once; an item with no entry warning (every parts-only
-- item would spam); an incomplete entry not warning with its reason; fault() repeating its warning; onReady calling its
-- function or its disconnect failing. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_cache.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ProfileMeshCache = require("../ProfileMeshCache")

local passed, failed = 0, {}
local function check(cond: boolean, msg: string)
	if cond then
		passed += 1
	else
		table.insert(failed, msg)
	end
end
local function test(name: string, fn: () -> ())
	local before = #failed
	fn()
	print(string.format("%s %s", #failed == before and "ok  " or "FAIL", name))
end

local function rig(listing: { [string]: string? })
	local r = { creates = 0, warns = {} :: { string }, failNext = false }
	local cache = ProfileMeshCache.new({
		list = function(id: string): (string?, string?)
			local v = listing[id]
			if v == nil then
				return nil, nil
			elseif v == "" then
				return nil, "ids not set"
			end
			return v, nil
		end,
		create = function(id: string, meshes: string): string
			r.creates += 1
			if r.failNext then
				error("create failed")
			end
			return "template:" .. id .. ":" .. meshes
		end,
		warn = function(m: string)
			table.insert(r.warns, m)
		end,
	})
	return r, cache
end

test("the first get of a ready item returns its template, not nil", function()
	local r, cache = rig({ a = "m" })
	check(cache.get("a") == "template:a:m", "the template on the first get")
	check(cache.get("a") == "template:a:m" and r.creates == 1, "later requests create nothing")
	check(#r.warns == 0, "no warning")
end)

test("a failing create is final for the session and warns once", function()
	local r, cache = rig({ a = "m" })
	r.failNext = true
	check(cache.get("a") == nil, "parts on the first request")
	check(#r.warns == 1 and string.find(r.warns[1], "create failed", 1, true) ~= nil, "one warning with the reason")
	r.failNext = false
	check(cache.get("a") == nil, "still parts on a second request")
	check(r.creates == 1, "no retry")
	cache.fault("a", "again")
	check(#r.warns == 1, "fault for an already-warned item stays quiet")
end)

test("an item with no entry is silent, an incomplete one warns once with its reason", function()
	local r, cache = rig({ b = "" })
	check(cache.get("none") == nil and #r.warns == 0, "no entry: nothing")
	check(cache.get("b") == nil, "incomplete gives nothing")
	check(cache.get("b") == nil, "nor on a second request")
	check(#r.warns == 1 and string.find(r.warns[1], "ids not set", 1, true) ~= nil, "one warning with the reason")
	check(r.creates == 0, "nothing created")
end)

test("fault warns once per item and again for another", function()
	local r, cache = rig({})
	cache.fault("x", "no liquid")
	cache.fault("x", "no liquid")
	cache.fault("y", "no liquid")
	check(#r.warns == 2, "one per item")
end)

test("onReady never calls its function and its disconnect is safe", function()
	local _, cache = rig({ a = "m" })
	local called = 0
	local off = cache.onReady(function()
		called += 1
	end)
	cache.get("a")
	off()
	off()
	check(called == 0, "no call: the template is ready inside get")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED:\n" .. table.concat(failed, "\n"))
end
