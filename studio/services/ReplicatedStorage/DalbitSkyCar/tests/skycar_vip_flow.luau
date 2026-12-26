--!strict
-- Offline tests for the MOON menu's VIP tab flow (ReplicatedStorage.DalbitSkyCar.SkyCarVipFlow; brief 69 items 25, 26,
-- 47; the boards docs/ui-spec/player-sky-car/Menu.dc.html states 1 to 9) on Kit's own words. Each phase and event is
-- covered once. They catch: a SUMMON that can be pressed twice, while the cooldown runs or without VIP; a cooldown clock
-- that doesn't count down from the server's ready time or never ends; SEND AWAY shown with no car out or missing with
-- one; a SEND AWAY that asks to confirm (it is instant, item 47); GET VIP shown to a player who may fly, without its
-- price, or pressed when not offered; a refusal that doesn't show its words in slot 1 with SUMMON as slot 2's primary;
-- CAR SENT AWAY that doesn't end after its hold; a pending press that never gives up; and the plate word wrong.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_vip_flow.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local SkyCarPilotNames = require("../SkyCarPilotNames")
local SkyCarPilotRemote = require("../SkyCarPilotRemote")
local SkyCarPilotRules = require("../SkyCarPilotRules")
local SkyCarVipFlow = require("../SkyCarVipFlow")

local SCREEN = Kit.SkyCar.Screen
local W = SCREEN.Words
local REASON = SkyCarPilotNames.Reason
local SECTION = SkyCarPilotRules.Summon
local VERB = SkyCarPilotNames.Verb
local Phase, Press, Look, Kind, Role =
	SkyCarVipFlow.Phase, SkyCarVipFlow.Press, SkyCarVipFlow.Look, SkyCarVipFlow.Kind, SkyCarVipFlow.Role
local HOLD = SCREEN.ResultHold
local NOW = 1000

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
local function check(cond: boolean, message: string)
	if not cond then
		error(message, 2)
	end
end

local function flow(plate: SkyCarPilotRules.Plate?): SkyCarVipFlow.Flow
	local f = SkyCarVipFlow.new({
		words = W,
		failed = SCREEN.Failed,
		clock = Kit.SkyCar.Hud.Clock,
		hold = HOLD,
		pending = Kit.SkyCar.Hud.PendingMax,
		plates = Kit.SkyCar.Pilot.Plates,
		robux = Kit.Store.Passes.Vip.Robux,
	})
	SkyCarVipFlow.plate(f, plate)
	return f
end

local function section(over: { [string]: any }): SkyCarPilotRemote.Section
	local s: { [string]: any } =
		{ summon = SECTION.Ready, wait = 0, readyAt = 0, getVip = false, sendAway = false, car = nil }
	for k, v in over do
		s[k] = v
	end
	return s :: any
end

test("no car out: SUMMON is the one live primary, slot 2 empty, the plate says VIP or STAFF", function()
	local f = flow("Vip")
	SkyCarVipFlow.section(f, section({}), NOW)
	local s = SkyCarVipFlow.show(f, NOW)
	check(s.plate == Kit.SkyCar.Pilot.Plates.Vip, "plate " .. s.plate)
	check(s.held, "a VIP plate isn't held: its tag would draw as VIP ONLY, quiet with no ring")
	check(s.first.text == W.Summon and s.first.role == Role.Primary and s.first.look == Look.Rest, "SUMMON isn't live")
	check(s.second.kind == Kind.Empty, "slot 2 isn't empty")
	local staff = flow("Staff")
	SkyCarVipFlow.section(staff, section({}), NOW)
	check(SkyCarVipFlow.show(staff, NOW).plate == Kit.SkyCar.Pilot.Plates.Staff, "staff plate")
end)

test("SUMMON sends once: pending until the server's Section, no second press", function()
	local f = flow("Vip")
	SkyCarVipFlow.section(f, section({}), NOW)
	check(SkyCarVipFlow.press(f, Press.Summon, NOW) == "Summon", "the press sent nothing")
	check(f.phase == Phase.Summoning and SkyCarVipFlow.show(f, NOW).first.look == Look.Pending, "not pending")
	check(SkyCarVipFlow.press(f, Press.Summon, NOW) == nil, "a second press went out")
	SkyCarVipFlow.section(
		f,
		section({ summon = SECTION.Wait, wait = 30, readyAt = NOW + 30, sendAway = true, car = 4 }),
		NOW
	)
	check(f.phase == Phase.Rest, "still pending after the Section")
end)

test(
	"car out and between summons: SEND AWAY live, SUMMON Unavailable with the clock counting to the ready time",
	function()
		local f = flow("Vip")
		SkyCarVipFlow.section(
			f,
			section({ summon = SECTION.Wait, wait = 24, readyAt = NOW + 24, sendAway = true, car = 4 }),
			NOW
		)
		local s = SkyCarVipFlow.show(f, NOW)
		check(s.first.look == Look.Unavailable and s.first.clock == "0:24", "clock " .. tostring(s.first.clock))
		check(
			s.second.text == W.SendAway and s.second.role == Role.Secondary and s.second.look == Look.Rest,
			"SEND AWAY isn't live"
		)
		check(SkyCarVipFlow.show(f, NOW + 10).first.clock == "0:14", "the clock doesn't count down")
		check(
			SkyCarVipFlow.waiting(f, NOW + 10) and not SkyCarVipFlow.waiting(f, NOW + 24),
			"waiting doesn't end with the wait"
		)
		check(SkyCarVipFlow.press(f, Press.Summon, NOW) == nil, "SUMMON pressed in the cooldown")
		local after = SkyCarVipFlow.show(f, NOW + 24)
		check(after.first.look == Look.Rest and after.first.clock == nil, "SUMMON stays Unavailable after the wait")
	end
)

test("SEND AWAY is instant: one press, pending, then CAR SENT AWAY for its hold, then slot 2 is empty", function()
	local f = flow("Vip")
	SkyCarVipFlow.section(f, section({ sendAway = true, car = 4 }), NOW)
	check(SkyCarVipFlow.press(f, Press.SendAway, NOW) == "SendAway", "no send")
	check(SkyCarVipFlow.show(f, NOW).second.look == Look.Pending, "not pending")
	check(SkyCarVipFlow.press(f, Press.SendAway, NOW) == nil, "a second send")
	SkyCarVipFlow.section(f, section({}), NOW + 1)
	local sent = SkyCarVipFlow.show(f, NOW + 1)
	check(
		f.phase == Phase.Sent
			and sent.second.kind == Kind.Notice
			and sent.second.text == W.CarSentAway
			and not sent.second.failed,
		"no notice"
	)
	SkyCarVipFlow.tick(f, NOW + 1 + HOLD - 0.1)
	check(f.phase == Phase.Sent, "the notice ended early")
	SkyCarVipFlow.tick(f, NOW + 1 + HOLD)
	check(
		f.phase == Phase.Rest and SkyCarVipFlow.show(f, NOW + 1 + HOLD).second.kind == Kind.Empty,
		"the notice stayed"
	)
end)

test("a refused summon shows its words in slot 1 and SUMMON as slot 2's primary, then returns", function()
	local f = flow("Vip")
	SkyCarVipFlow.section(f, section({}), NOW)
	SkyCarVipFlow.press(f, Press.Summon, NOW)
	SkyCarVipFlow.failed(f, { what = VERB.Summon, reason = REASON.NoSpot }, NOW)
	local s = SkyCarVipFlow.show(f, NOW)
	check(s.first.kind == Kind.Notice and s.first.failed and s.first.text == SCREEN.Failed.NoSpot, "refusal words")
	check(s.second.text == W.Summon and s.second.role == Role.Primary and s.second.look == Look.Rest, "follow-up")
	SkyCarVipFlow.tick(f, NOW + HOLD)
	check(f.phase == Phase.Rest and SkyCarVipFlow.show(f, NOW + HOLD).first.text == W.Summon, "the refusal stayed")
end)

test("redundant Ready preserves the summon and its refusal, with immediate retry", function()
	for _, ready in { section({}), section({ sendAway = true, car = 4 }) } do
		local f = flow("Vip")
		SkyCarVipFlow.section(f, ready, NOW)
		SkyCarVipFlow.press(f, Press.Summon, NOW)
		local later = NOW + f.cfg.pending / 2
		SkyCarVipFlow.section(f, ready, later)
		check(f.phase == Phase.Summoning and f.endsAt == NOW + f.cfg.pending, "Ready consumed or extended summon")
		check(SkyCarVipFlow.press(f, Press.Summon, later) == nil, "duplicate summon")
		SkyCarVipFlow.failed(f, { what = VERB.SendAway, reason = REASON.NoCar }, later)
		check(f.phase == Phase.Summoning, "unrelated send consumed summon")
		SkyCarVipFlow.failed(f, { what = VERB.Summon, reason = REASON.NoSpot }, later)
		check(SkyCarVipFlow.show(f, later).first.text == SCREEN.Failed.NoSpot, "missing refusal")
		check(SkyCarVipFlow.press(f, Press.Summon, later) == Press.Summon, "retry blocked")
		local cooldown = Kit.SkyCar.Pilot.SummonCooldown
		SkyCarVipFlow.section(
			f,
			section({ summon = SECTION.Wait, wait = cooldown, readyAt = later + cooldown, sendAway = true, car = 5 }),
			later
		)
		check(f.phase == Phase.Rest and SkyCarVipFlow.waiting(f, later), "replacement not acknowledged")
	end
end)

test("access loss, expired cooldown or no assigned car cannot acknowledge a summon", function()
	local f = flow("Vip")
	SkyCarVipFlow.section(f, section({}), NOW)
	SkyCarVipFlow.press(f, Press.Summon, NOW)
	SkyCarVipFlow.section(f, section({ summon = SECTION.Wait, readyAt = NOW, sendAway = true, car = 4 }), NOW)
	SkyCarVipFlow.section(f, section({ summon = SECTION.Wait, readyAt = NOW + Kit.SkyCar.Pilot.SummonCooldown }), NOW)
	SkyCarVipFlow.section(f, section({ summon = SECTION.Locked, getVip = true }), NOW)
	check(f.phase == Phase.Summoning, "premature acceptance")
	SkyCarVipFlow.failed(f, { what = VERB.Summon, reason = REASON.NoAccess }, NOW)
	check(SkyCarVipFlow.show(f, NOW).first.text == SCREEN.Failed.NoAccess, "missing access refusal")
	check(SkyCarVipFlow.press(f, Press.Summon, NOW) == nil, "lost access ignored")
end)

test("a refused send-away ends its pending without a notice", function()
	local f = flow("Vip")
	SkyCarVipFlow.section(f, section({ sendAway = true, car = 4 }), NOW)
	SkyCarVipFlow.press(f, Press.SendAway, NOW)
	SkyCarVipFlow.failed(f, { what = VERB.Summon, reason = REASON.NoSpot }, NOW)
	check(f.phase == Phase.Sending, "unrelated summon consumed send")
	SkyCarVipFlow.failed(f, { what = VERB.SendAway, reason = REASON.NoCar }, NOW)
	check(f.phase == Phase.Rest, "still pending")
end)

test(
	"not VIP: the plate says VIP ONLY, SUMMON is Unavailable, GET VIP is the Robux button with the pass's price",
	function()
		local f = flow(nil)
		SkyCarVipFlow.section(f, section({ summon = SECTION.Locked, getVip = true }), NOW)
		local s = SkyCarVipFlow.show(f, NOW)
		check(s.plate == W.VipOnly, "plate " .. s.plate)
		check(not s.held, "VIP ONLY is held: its tag would draw as a plate, full Led with a ring")
		check(s.first.look == Look.Unavailable and s.first.clock == nil, "SUMMON looks live or counts down")
		check(
			s.second.text == W.GetVip and s.second.role == Role.Robux and s.second.price == Kit.Store.Passes.Vip.Robux,
			"GET VIP"
		)
		check(SkyCarVipFlow.press(f, Press.Summon, NOW) == nil, "SUMMON pressed without VIP")
		check(SkyCarVipFlow.press(f, Press.GetVip, NOW) == "GetVip", "GET VIP sends nothing")
		local vip = flow("Vip")
		SkyCarVipFlow.section(vip, section({}), NOW)
		check(SkyCarVipFlow.press(vip, Press.GetVip, NOW) == nil, "GET VIP pressed by a VIP")
	end
)

test("a press before the first Section does nothing; a pending press gives up at its limit", function()
	local f = flow("Vip")
	check(SkyCarVipFlow.press(f, Press.Summon, NOW) == nil, "pressed with no section")
	SkyCarVipFlow.section(f, section({}), NOW)
	SkyCarVipFlow.press(f, Press.Summon, NOW)
	local deadline = NOW + Kit.SkyCar.Hud.PendingMax
	SkyCarVipFlow.section(f, section({}), NOW + f.cfg.pending / 2)
	check(f.phase == Phase.Summoning, "early timeout")
	SkyCarVipFlow.tick(f, deadline)
	check(f.phase == Phase.Rest, "the pending press never gave up")
	check(SkyCarVipFlow.press(f, Press.Summon, deadline) == Press.Summon, "retry after timeout")
	local cooldown = Kit.SkyCar.Pilot.SummonCooldown
	SkyCarVipFlow.section(
		f,
		section({ summon = SECTION.Wait, wait = cooldown, readyAt = deadline + cooldown, sendAway = true, car = 5 }),
		deadline
	)
	check(f.phase == Phase.Rest, "success after timeout")
end)

test("a car that leaves on its own (reserve over, sent from the staff panel) shows CAR SENT AWAY", function()
	local f = flow("Vip")
	SkyCarVipFlow.section(f, section({ sendAway = true, car = 4 }), NOW)
	SkyCarVipFlow.section(f, section({}), NOW + 5)
	check(f.phase == Phase.Sent, "no notice for a car that went")
end)

print(passed .. " passed, " .. #failed .. " failed")
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
