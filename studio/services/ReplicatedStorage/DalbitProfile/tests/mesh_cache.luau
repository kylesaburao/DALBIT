-- Offline test for the per-session mesh template cache, studio/services/ReplicatedStorage/DalbitProfile/
-- ProfileMeshCache.luau, with a fake seam (creation is a function the test finishes by hand, as the Roblox create
-- calls yield). Each test names the failure it catches: two requests while one build runs, or a request after it,
-- starting a second create (duplicate asset requests); a request before the build finishes returning something (a
-- half-built template); a failing create (an error) leaving the item without a final state, retrying every request, or
-- warning more than once; an item with no entry warning (every parts-only item would spam); an incomplete entry
-- not warning with its reason; fault() repeating its warning; a ready signal that never fires, fires before the template is served, fires twice, fires after disconnect, or
-- lets one failing listener stop the others or hide its error. Run from the repo root:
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

-- a seam whose spawned jobs run when the test says (pending), whose create counts and may error
local function rig(listing: { [string]: string? })
	local r = { creates = 0, warns = {} :: { string }, pending = {} :: { () -> () }, failNext = false }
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
		spawn = function(fn: () -> ())
			table.insert(r.pending, fn)
		end,
		warn = function(m: string)
			table.insert(r.warns, m)
		end,
	})
	return r, cache
end

local function drain(r: any)
	local jobs = r.pending
	r.pending = {}
	for _, fn in jobs do
		fn()
	end
end

test("concurrent and later requests start one create", function()
	local r, cache = rig({ a = "m" })
	check(cache.get("a") == nil, "nothing before the build finishes")
	check(cache.get("a") == nil, "a second request while building")
	check(#r.pending == 1, "one build spawned")
	drain(r)
	check(r.creates == 1, "one create")
	check(cache.get("a") == "template:a:m", "the template once ready")
	check(cache.get("a") == "template:a:m" and r.creates == 1 and #r.pending == 0, "later requests start nothing")
end)

test("a failing create is final for the session and warns once", function()
	local r, cache = rig({ a = "m" })
	r.failNext = true
	cache.get("a")
	drain(r)
	check(#r.warns == 1 and string.find(r.warns[1], "create failed", 1, true) ~= nil, "one warning with the reason")
	r.failNext = false
	check(cache.get("a") == nil, "still parts")
	check(cache.get("a") == nil, "still parts on a second request")
	check(r.creates == 1 and #r.pending == 0, "no retry")
	cache.fault("a", "again")
	check(#r.warns == 1, "fault for an already-warned item stays quiet")
end)

test("an item with no entry is silent, an incomplete one warns once with its reason", function()
	local r, cache = rig({ b = "" })
	check(cache.get("none") == nil and #r.warns == 0 and #r.pending == 0, "no entry: nothing")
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

test("onReady fires once per item when its template is served, stops after disconnect", function()
	local r, cache = rig({ a = "m", b = "n" })
	local seen: { string } = {}
	local servedAtFire = {}
	local off = cache.onReady(function(id: string)
		table.insert(seen, id)
		servedAtFire[id] = cache.get(id)
	end)
	cache.get("a")
	check(#seen == 0, "not before the build finishes")
	drain(r)
	check(#seen == 1 and seen[1] == "a" and servedAtFire.a == "template:a:m", "once, template already served")
	cache.get("a")
	check(#seen == 1, "not again on later requests")
	off()
	cache.get("b")
	drain(r)
	check(#seen == 1, "nothing after disconnect")
end)

test("a failing build fires no ready; a failing listener warns and the others still run", function()
	local r, cache = rig({ a = "m", b = "n" })
	local ran = 0
	cache.onReady(function()
		error("listener broke")
	end)
	cache.onReady(function()
		ran += 1
	end)
	r.failNext = true
	cache.get("a")
	drain(r)
	check(ran == 0, "a failed build is not ready")
	r.failNext = false
	cache.get("b")
	drain(r)
	check(ran == 1, "the second listener ran")
	check(#r.warns == 2 and string.find(r.warns[2], "listener broke", 1, true) ~= nil, "the listener's error is warned")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED:\n" .. table.concat(failed, "\n"))
end
