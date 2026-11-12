--!strict
-- Offline test of the DJ LINE disc and panel's client flow (DalbitMix/MixLineDiscFlow.luau; brief 61 items 159, 165 and 174):
-- every phase against every event has a row in the transition table, and the flow's general rules hold from every phase:
-- leaving the music area (however the player left) drops the panel, the confirm and the unseen news; entering shows the
-- disc and never opens the panel; opening or shutting stamps the news seen; presses count only while the panel is open and
-- the button can be pressed; a confirm asks, B and CANCEL close it; one press waits on the server at a time. Each test names
-- the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_disc_flow.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixLineConfig = require("../MixLineConfig")
local MixLineDiscFlow = require("../MixLineDiscFlow")
local MixLinePanel = require("../MixLinePanel")
local MixNames = require("../MixNames")

local Phase, Kind, PanelAction = MixLineDiscFlow.Phase, MixLineDiscFlow.Kind, MixLineDiscFlow.PanelAction
local Act, Ask = MixLinePanel.Act, MixLinePanel.Ask
local Verb = MixNames.Verb
local NOW = 1000

local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function event(kind: string): MixLineDiscFlow.Event
	return { kind = kind, verb = nil, act = nil, enabled = nil, row = nil, part = nil }
end
local function pressVerb(verb: string, enabled: boolean): MixLineDiscFlow.Event
	return { kind = Kind.Press, verb = verb, act = nil, enabled = enabled, row = 1, part = 1 }
end
local function pressAct(act: string): MixLineDiscFlow.Event
	return { kind = Kind.Press, verb = nil, act = act, enabled = true, row = 1, part = 1 }
end

-- a state in each phase, its news seen at `seenAt`
local function inPhase(phase: string, seenAt: number?): MixLineDiscFlow.State
	local s = MixLineDiscFlow.new()
	s.phase, s.seenAt = phase, seenAt
	if phase == Phase.Asking then
		s.ask = Ask.Leave
	end
	return s
end
local PHASE_NAMES: { [string]: string } = Phase
local KIND_NAMES: { [string]: string } = Kind
local PHASES: { string } = {}
for _, p in PHASE_NAMES do
	table.insert(PHASES, p)
end
local KINDS: { string } = {}
for _, k in KIND_NAMES do
	table.insert(KINDS, k)
end

test("the transition table has a row for every phase against every event", function()
	local missing: { string } = {}
	for _, p in PHASES do
		for _, k in KINDS do
			if not MixLineDiscFlow.handles(p, k) then
				table.insert(missing, p .. " x " .. k)
			end
		end
	end
	expect(#missing == 0, "missing: " .. table.concat(missing, ", "))
	for _, p in PHASES do
		for _, k in KINDS do
			local s = MixLineDiscFlow.step(inPhase(p, nil), event(k), NOW)
			expect(table.find(PHASES, s.phase) ~= nil, p .. " x " .. k .. " gave no phase")
		end
	end
end)

test("leaving the music area, from any phase: Absent, the panel shut, the confirm gone, the news seen", function()
	for _, p in PHASES do
		local s, out = MixLineDiscFlow.step(inPhase(p, NOW - 5), event(Kind.AreaLeft), NOW)
		expect(s.phase == Phase.Absent and s.ask == nil, p .. ": " .. s.phase)
		expect(s.seenAt == NOW, p .. ": the unseen news survived leaving")
		local open = p == Phase.Open or p == Phase.Asking
		expect((out.panel == PanelAction.Close) == open, p .. ": the panel shut " .. tostring(out.panel))
	end
end)

test("entering the music area shows the disc and never opens the panel", function()
	for _, p in PHASES do
		local s, out = MixLineDiscFlow.step(inPhase(p, nil), event(Kind.AreaEntered), NOW)
		expect(out.panel ~= PanelAction.Open, p .. ": the panel opened on entering")
		expect(p ~= Phase.Absent or s.phase == Phase.Closed, "the disc did not come")
		expect(p == Phase.Absent or s.phase == p, p .. ": entering again changed the phase")
	end
end)

test("the disc opens and shuts the panel through the edge panel; Opened and Closed stamp the news seen", function()
	local _, out = MixLineDiscFlow.step(inPhase(Phase.Closed, nil), event(Kind.Toggle), NOW)
	expect(out.panel == PanelAction.Open, "the disc did not ask to open")
	local opened, o2 = MixLineDiscFlow.step(inPhase(Phase.Closed, NOW - 9), event(Kind.Opened), NOW)
	expect(opened.phase == Phase.Open and opened.seenAt == NOW and o2.focus, "opening")
	for _, p in { Phase.Open, Phase.Asking } do
		local _, t = MixLineDiscFlow.step(inPhase(p, nil), event(Kind.Toggle), NOW)
		expect(t.panel == PanelAction.Close, p .. ": the disc did not ask to shut")
		local shut = MixLineDiscFlow.step(inPhase(p, NOW - 9), event(Kind.Closed), NOW)
		expect(shut.phase == Phase.Closed and shut.ask == nil and shut.seenAt == NOW, p .. ": shutting")
	end
	local _, absent = MixLineDiscFlow.step(inPhase(Phase.Absent, nil), event(Kind.Toggle), NOW)
	expect(absent.panel == nil, "a press on no disc opened a panel")
end)

test("B: with a confirm it closes the confirm only; open, it shuts the panel", function()
	local s, out = MixLineDiscFlow.step(inPhase(Phase.Asking, nil), event(Kind.Back), NOW)
	expect(s.phase == Phase.Open and s.ask == nil and out.panel == nil, "B on a confirm")
	local _, o2 = MixLineDiscFlow.step(inPhase(Phase.Open, nil), event(Kind.Back), NOW)
	expect(o2.panel == PanelAction.Close, "B on the open panel")
end)

test("presses count only while the panel is open and the button can be pressed", function()
	for _, p in { Phase.Absent, Phase.Closed } do
		local _, out = MixLineDiscFlow.step(inPhase(p, nil), pressVerb(Verb.JoinLine, true), NOW)
		expect(out.send == nil, p .. ": a press with no panel sent")
	end
	local _, off = MixLineDiscFlow.step(inPhase(Phase.Open, nil), pressVerb(Verb.JoinLine, false), NOW)
	expect(off.send == nil, "an unavailable button sent")
	local s, out = MixLineDiscFlow.step(inPhase(Phase.Open, nil), pressVerb(Verb.JoinLine, true), NOW)
	expect(out.send == Verb.JoinLine and s.pressed ~= nil, "JOIN not sent")
	local _, again = MixLineDiscFlow.step(s, pressVerb(Verb.JoinLine, true), NOW + 0.1)
	expect(again.send == nil, "a second press sent while the first waits")
	local answered = MixLineDiscFlow.step(s, event(Kind.Answer), NOW + 0.1)
	expect(answered.pressed == nil, "the answer left the press waiting")
	local _, after = MixLineDiscFlow.step(answered, pressVerb(Verb.LeaveLine, true), NOW + 0.2)
	expect(after.send == Verb.LeaveLine, "a press after the answer is refused")
	local late = NOW + MixLineConfig.Panel.AnswerSeconds
	local _, unanswered = MixLineDiscFlow.step(s, pressVerb(Verb.JoinLine, true), late)
	expect(unanswered.send == Verb.JoinLine, "an unanswered press blocks for ever")
end)

test("the confirms: AskLeave, AskSkip and AskUnlock ask; CANCEL, a sent confirm and a lapse close it", function()
	local asks = { [Act.AskLeave] = Ask.Leave, [Act.AskSkip] = Ask.Skip, [Act.AskUnlock] = Ask.Unlock }
	for act, ask in asks do
		local s = MixLineDiscFlow.step(inPhase(Phase.Open, nil), pressAct(act), NOW)
		expect(s.phase == Phase.Asking and s.ask == ask, act .. " did not ask")
		local cancelled = MixLineDiscFlow.step(s, pressAct(Act.Cancel), NOW)
		expect(cancelled.phase == Phase.Open and cancelled.ask == nil, act .. ": CANCEL")
		local lapsed = MixLineDiscFlow.step(s, event(Kind.AskLapsed), NOW)
		expect(lapsed.phase == Phase.Open and lapsed.ask == nil, act .. ": a lapsed confirm stayed")
	end
	local asking = inPhase(Phase.Asking, nil)
	local sent, out = MixLineDiscFlow.step(asking, pressVerb(Verb.LeaveLine, true), NOW)
	expect(out.send == Verb.LeaveLine and sent.phase == Phase.Open and sent.ask == nil, "LEAVE")
end)

test("UNLOCK's CONFIRM and DJ PASS go to the profile server; CONFIRM closes the confirm", function()
	local asking = inPhase(Phase.Asking, nil)
	asking.ask = Ask.Unlock
	local s, out = MixLineDiscFlow.step(asking, pressAct(Act.Unlock), NOW)
	expect(out.profile == Act.Unlock and s.phase == Phase.Open and s.ask == nil, "CONFIRM")
	local p, pass = MixLineDiscFlow.step(inPhase(Phase.Open, nil), pressAct(Act.Pass), NOW)
	expect(pass.profile == Act.Pass and p.phase == Phase.Open, "DJ PASS")
end)

test("step never changes the state it was given", function()
	local s = inPhase(Phase.Open, NOW - 3)
	MixLineDiscFlow.step(s, event(Kind.AreaLeft), NOW)
	MixLineDiscFlow.step(s, pressVerb(Verb.JoinLine, true), NOW)
	expect(s.phase == Phase.Open and s.seenAt == NOW - 3 and s.pressed == nil, "the given state changed")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
