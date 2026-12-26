--!strict
-- Offline test for ProfileView, the State's JSON. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/profile_view.luau
-- It prints one line per test and ends with the totals. The encoder is a fake that keeps the table, so the fields are read
-- directly.
local ProfileView = require("../ProfileView")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local err: any = nil
	local ok = xpcall(fn, function(e: any)
		err = e
	end)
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

local captured: any = nil
local deps: ProfileView.Deps = {
	canGiftMoon = false,
	encode = function(value: any): string
		captured = value
		return ""
	end,
	Catalogue = { List = { { id = "a" }, { id = "b" } }, Slots = { "HAND" } },
	Rules = {
		statRows = function(): { any }
			return {}
		end,
	},
	R = {},
	passKeys = { "Vip", "Dj", "Chef" },
	multiplier = {
		of = function(passes: { [string]: any }, staff: boolean): number
			return if staff then 1 elseif passes.Vip ~= nil then 1.5 else 1
		end,
		scale = function(_kind: string, points: number): number
			return points
		end,
	},
	momentsOf = function(_: any, _staff: boolean): any
		return { next = {}, full = false, freeConfetti = false }
	end,
}

test(
	"the held passes are listed in the pass order and nothing else (a pass the profile lacks must not show)",
	function()
		local v = {
			balance = 5,
			earned = 7,
			owned = { b = true },
			gifts = { b = "Zed" },
			equipped = { HAND = "b" },
			album = {},
			passes = { Chef = true, Vip = true },
		}
		ProfileView.json(deps, v, true, false, false, true, false)
		eq(captured.canGift, true, "canGift")
		eq(captured.canGiftMoon, false, "Robux policy does not enable MOON gifts")
		eq(captured.canBuy, false, "canBuy: the player's policy turns Robux buying off")
		eq(table.concat(captured.passes, ","), "Vip,Chef", "passes in order")
		eq(#captured.owned, 1, "owned")
		eq(captured.owned[1].from, "Zed", "the ribbon")
		eq(captured.equipped[1].slot, "HAND", "equipped")
		eq(captured.saving, true, "saving")
		eq(captured.balance, 5, "balance")
		eq(captured.multiplier, 1.5, "the play multiplier")
		ProfileView.json(deps, v, false, false, true, false, true)
		eq(captured.canGiftMoon, false, "STAFF and a failed read do not enable MOON gifts")
		deps.canGiftMoon = true
		ProfileView.json(deps, v, false, false, true, false, true)
		eq(captured.canGiftMoon, true, "session-only gifts can be available without saving")
		eq(captured.canBuy, true, "canBuy")
		eq(captured.multiplier, 1, "STAFF earn none")
		eq(captured.moments.full, false, "the moments view is in the State")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
