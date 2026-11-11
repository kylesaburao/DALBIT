-- Offline tests for the role locks on the WORK panel and the rank piping (brief 61 items 34 and 35): WorkLocks (which chips
-- a player's roles lock, the UNLOCK rows), WorkPiping (the band round a uniform's hem), and the Kit's locks against the
-- WORK chips (every locked role has a chip, a free role never lands under a lock). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitWork/tests/locks.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WorkConfig = require("../WorkConfig")
local WorkLocks = require("../WorkLocks")
local WorkPiping = require("../WorkPiping")
local WorkRules = require("../WorkRules")
local WorkKit = require("./WorkKit")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")
local Kit, Plan = WorkKit.load(planSrc, kitSrc)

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

local CHIPS = {
	{ id = "Host", role = "Host" },
	{ id = "Cook", role = "Cook" },
	{ id = "Pass", role = "Pass" },
	{ id = "Glass", role = "Bartender" },
	{ id = "Eclipse", role = "Dj" },
	{ id = "Nothing", role = nil },
}
local function keyOf(role: string): string?
	return ({ Cook = "Chef", Pass = "Chef", Bartender = "Bartender", Dj = "Dj" })[role]
end

test("chipLocks: a chip whose role has a lock and is not usable, none for free roles or a chip with no role", function()
	local locked = WorkLocks.chipLocks(CHIPS, keyOf, { Host = true })
	eq(locked.Cook, "Chef", "Cook")
	eq(locked.Pass, "Chef", "Pass")
	eq(locked.Glass, "Bartender", "Glass")
	eq(locked.Eclipse, "Dj", "Eclipse")
	eq(locked.Host, nil, "Host is free")
	eq(locked.Nothing, nil, "a chip with no role")
end)

test("chipLocks: a role the profile opens is not locked; no profile (nil) locks every lockable chip", function()
	local opened = WorkLocks.chipLocks(CHIPS, keyOf, { Host = true, Cook = true, Pass = true })
	eq(opened.Cook, nil, "Cook opened")
	eq(opened.Pass, nil, "Pass opened")
	eq(opened.Glass, "Bartender", "Glass still locked")
	local blind = WorkLocks.chipLocks(CHIPS, keyOf, nil)
	eq(blind.Cook, "Chef", "no profile: Cook")
	eq(blind.Host, nil, "no profile: Host is still free")
end)

test("rows: one row for each lock covering a locked chip, in the given order, with the pass's availability", function()
	local locks = {
		Bartender = { Moon = 1000, Roles = { "Bartender" } },
		Chef = { Moon = 1500, Roles = { "Cook", "Pass" } },
		Dj = { Moon = 2500, Roles = { "Dj" } },
	}
	local passes =
		{ Bartender = { Robux = 149, Id = 5 }, Chef = { Robux = 199, Id = nil }, Dj = { Robux = 299, Id = 7 } }
	local order = { "Bartender", "Chef", "Dj" }
	local rows = WorkLocks.rows({ Cook = "Chef", Pass = "Chef", Eclipse = "Dj" }, locks, passes, order)
	eq(#rows, 2, "Chef once for Cook and Pass, and Dj")
	eq(rows[1].key, "Chef", "order")
	eq(rows[1].moon, 1500, "Chef MOON")
	eq(rows[1].robux, 199, "Chef Robux")
	eq(rows[1].pass, false, "no Id: unavailable")
	eq(rows[2].key, "Dj", "Dj second")
	eq(rows[2].pass, true, "Dj pass has an Id")
	eq(#WorkLocks.rows({}, locks, passes, order), 0, "nothing locked, no rows")
end)

test("piping: a band wider than the part by Grow each side, Height tall, Rise over its bottom edge", function()
	local cfg = { Grow = 0.1, Height = 0.2, Rise = 0.05 }
	local spec = WorkPiping.spec({ 2, 1, 1 }, cfg)
	eq(spec.size[1], 2.2, "width")
	eq(spec.size[2], 0.2, "height")
	eq(spec.size[3], 1.2, "depth")
	eq(math.abs(spec.y - (-0.5 + 0.05 + 0.1)) < 1e-9, true, "its centre sits Rise plus half its height over the bottom")
	eq(WorkPiping.pipes({ garments = { "Apron" } }), true, "a garment is piped")
	eq(WorkPiping.pipes({ jacket = "HwaHost" }), true, "a jacket is piped")
	eq(WorkPiping.pipes({ garments = {} }), false, "an empty garment list")
	eq(WorkPiping.pipes({}), false, "a headset or parts only has nothing to pipe")
end)

test(
	"Kit: each lock's roles are the WORK chips' roles, a free role is under no lock, and every lock has a pass",
	function()
		local W = WorkConfig.build(Kit, Plan)
		local chips = WorkRules.chips(W, Kit.Npc.Staff)
		local chipRoles: { [string]: boolean } = {}
		for _, c in chips do
			if c.role ~= nil then
				chipRoles[c.role] = true
			end
		end
		local covered: { [string]: string } = {}
		for key, lock in Kit.Profile.RoleLocks do
			eq(Kit.Store.Passes[key] ~= nil, true, key .. ": a pass of the same key")
			for _, role in lock.Roles do
				eq(chipRoles[role], true, role .. ": a WORK chip has it")
				eq(covered[role], nil, role .. ": under one lock only")
				covered[role] = key
			end
		end
		for _, free in { "Host", "Server", "CoatCheck", "Security", "VipHost" } do
			eq(covered[free], nil, free .. " is free")
		end
		eq(W.Piping.Part ~= nil and W.Piping.Height > 0 and W.Piping.Grow > 0, true, "the piping config")
		for _, step in Kit.Profile.Ranks.Steps do
			local finish = Kit.Profile.Ranks.Piping[step.Name]
			if finish ~= nil then
				eq(Kit.Profile.Finish[finish] ~= nil, true, step.Name .. ": its finish is Kit.Profile.Finish's")
			end
		end
	end
)

test("the shift event's path is the work config's folder and event", function()
	local W = WorkConfig.build(Kit, Plan)
	eq(Kit.Profile.Hooks.Shift, "ServerStorage." .. W.Client.Folder .. "." .. W.Client.Event, "the hook path")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
