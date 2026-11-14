--!strict
-- Offline test of the wave strip's lane state (DalbitMix/MixStripState.luau): which ring a lane wears (ON AIR the lit tier at
-- 100%, IN MIX the rest tier at 40%, EMPTY the unavailable tier) and that EMPTY means no track and nothing else. Each test
-- names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_state.luau kit studio/npc/tests/kit.luau
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixStripState = require("../MixStripState")

local Ring = MixStripState.Ring
local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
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

local function lane(loaded: boolean, onAir: boolean, audible: boolean)
	return MixStripState.lane({ loaded = loaded, audible = audible, onAir = onAir, looping = false })
end

test("a loaded deck is never empty, on air or not, playing or not (catches EMPTY over a held track)", function()
	for _, onAir in { true, false } do
		for _, audible in { true, false } do
			expect(not lane(true, onAir, audible).empty, "a loaded lane read empty")
		end
	end
end)

test("only a deck with no track is empty, and wears the empty ring", function()
	local state = lane(false, true, true)
	expect(state.empty and state.ring == Ring.Empty, "no track is not the empty lane")
end)

test("A on air and B in mix: A's ring is Air and B's is Mix (catches both at one tier)", function()
	expect(lane(true, true, true).ring == Ring.Air, "the on-air lane is not Air")
	expect(lane(true, false, false).ring == Ring.Mix, "the in-mix lane is not Mix")
end)

test(
	"each ring draws in its tier: Air at 100%, Mix at 40%, Empty at 20% (catches IN MIX at the lit or the disabled tier)",
	function()
		local display = Kit.Display :: { [string]: any }
		local function opacity(ring: string): number
			local role = MixStripState.RingRole[ring]
			expect(string.find(display.RingRoles, role, 1, true) ~= nil, `{role} is not a Kit.Display ring role`)
			return 1 - display[`Ring{role}Transparency`]
		end
		expect(opacity(Ring.Air) == 1, "the on-air ring is not 100%")
		expect(math.abs(opacity(Ring.Mix) - 0.4) < 1e-9, "the in-mix ring is not 40%")
		expect(math.abs(opacity(Ring.Empty) - 0.2) < 1e-9, "the empty ring is not 20%")
		expect(
			MixStripState.RingRole[lane(true, false, true).ring] == MixStripState.RingRole[Ring.Mix],
			"the in-mix lane is not drawn in the Mix role"
		)
	end
)

test("an empty lane hides the playhead and a loaded one shows it, as soon as a track loads", function()
	expect(not MixStripState.headShown(lane(false, false, false)), "an empty lane showed the playhead")
	for _, onAir in { true, false } do
		for _, audible in { true, false } do
			expect(MixStripState.headShown(lane(true, onAir, audible)), "a loaded lane hid the playhead")
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_strip_state: " .. table.concat(failed, ", "))
end
