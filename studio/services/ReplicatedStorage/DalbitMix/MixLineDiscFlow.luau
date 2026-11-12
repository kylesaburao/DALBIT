--!strict
-- MixLineDiscFlow: the DJ LINE disc and panel's client flow as one state machine (brief 61 items 159, 165 and 174;
-- docs/ops/rules.md "Code quality", "States and screen space are explicit"). Pure Luau, no Roblox API; requires MixLinePanel
-- (Act, Ask) and MixLinePress (a press waiting on the server). The client feeds it events and applies the effects it returns; it keeps nothing else.
-- Phases: Absent (no disc: out of a music area, or on the decks), Closed (the disc, the panel shut), Open (the panel open),
-- Asking (open with a confirm asked: LEAVE DJ LINE?, START A SKIP VOTE?, UNLOCK THE DJ ROLE?).
-- Events: AreaEntered and AreaLeft (the disc's presence, Kit.DjLine.MusicAreaAttribute: one event however the player left,
-- walked out, died, respawned or left the server), Toggle (the disc pressed), Opened and Closed (the edge panel opened or
-- shut, by this disc or another: EdgeSlot.panel), Back (the gamepad's B), Press (a panel button: its verb or act, and
-- whether it can be pressed), Answer (an attribute the panel reads changed: the line answered), AskLapsed (the model no
-- longer applies the confirm: MixLinePanel.model's ask is nil).
-- The general rules:
--   - leaving the area from any phase goes Absent: the panel shuts, the confirm goes and the unseen news is dropped (seenAt
--     is stamped); entering it shows the disc (Closed) and never opens the panel;
--   - opening the panel or shutting it stamps seenAt (the disc's pending ring clears, MixLineDisc.pending) and drops the
--     confirm; the disc and B ask the edge panel to shut (effect Panel Close) and the disc to open it (Panel Open);
--   - a press counts only while the panel is open and the button can be pressed: a verb is sent unless one is still
--     waiting (MixLinePress.busy) and closes the confirm; AskLeave, AskSkip and AskUnlock ask; Cancel closes the confirm;
--     Unlock and Pass go to the profile server (Unlock closes the confirm);
--   - B with a confirm asked closes the confirm only; Answer ends the waiting press in any phase.
--   MixLineDiscFlow.new() -> State
--   MixLineDiscFlow.step(state, event, now) -> (State, Effects)   the next state (a new table) and what the client does
--   MixLineDiscFlow.handles(phase, kind) -> boolean   the transition table has the pair (every pair is there)
-- Types: State, Event, Effects. Names: Phase, Kind, PanelAction.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineDiscFlow. Tested by tests/mix_line_disc_flow.luau.
local MixLinePanel = require("./MixLinePanel")
local MixLinePress = require("./MixLinePress")

local Phase = table.freeze({ Absent = "Absent", Closed = "Closed", Open = "Open", Asking = "Asking" })
local Kind = table.freeze({
	AreaEntered = "AreaEntered",
	AreaLeft = "AreaLeft",
	Toggle = "Toggle",
	Opened = "Opened",
	Closed = "Closed",
	Back = "Back",
	Press = "Press",
	Answer = "Answer",
	AskLapsed = "AskLapsed",
})
local PanelAction = table.freeze({ Open = "Open", Close = "Close" })
local Act, Ask = MixLinePanel.Act, MixLinePanel.Ask

export type State = {
	phase: string,
	ask: string?,
	seenAt: number?,
	press: MixLinePress.Press,
	pressed: { row: number, part: number }?, -- the button whose press waits
}
-- an event: its Kind, and for a Press the button's verb or act, whether it can be pressed and its place in the rows
export type Event = { kind: string, verb: string?, act: string?, enabled: boolean?, row: number?, part: number? }
-- what the client does: open or shut the edge panel, send a verb, ask the profile server (an Act: Unlock or Pass), put
-- the gamepad's focus on the state's default control
export type Effects = { panel: string?, send: string?, profile: string?, focus: boolean }

local ASKS: { [string]: string } = {}
ASKS[Act.AskLeave :: string] = Ask.Leave
ASKS[Act.AskSkip :: string] = Ask.Skip
ASKS[Act.AskUnlock :: string] = Ask.Unlock
table.freeze(ASKS)

local MixLineDiscFlow = {}
MixLineDiscFlow.Phase = Phase
MixLineDiscFlow.Kind = Kind
MixLineDiscFlow.PanelAction = PanelAction

function MixLineDiscFlow.new(): State
	return { phase = Phase.Absent, ask = nil, seenAt = nil, press = MixLinePress.new(), pressed = nil }
end

local function none(): Effects
	return { panel = nil, send = nil, profile = nil, focus = false }
end

local function copy(s: State): State
	return { phase = s.phase, ask = s.ask, seenAt = s.seenAt, press = s.press, pressed = s.pressed }
end

-- the news so far is seen: the panel opened or shut, or the disc went
local function stamp(s: State, now: number)
	s.seenAt = if s.seenAt ~= nil and s.seenAt > now then s.seenAt else now
end

type Step = (s: State, e: Event, now: number, out: Effects) -> ()

local function stay(_s: State, _e: Event, _now: number, _out: Effects) end

local function leave(s: State, _e: Event, now: number, out: Effects)
	if s.phase == Phase.Open or s.phase == Phase.Asking then
		out.panel = PanelAction.Close
	end
	s.phase, s.ask = Phase.Absent, nil
	stamp(s, now)
end

local function enter(s: State, _e: Event, _now: number, _out: Effects)
	s.phase = Phase.Closed
end

local function askOpen(_s: State, _e: Event, _now: number, out: Effects)
	out.panel = PanelAction.Open
end

local function askClose(_s: State, _e: Event, _now: number, out: Effects)
	out.panel = PanelAction.Close
end

local function opened(s: State, _e: Event, now: number, out: Effects)
	s.phase, s.ask = Phase.Open, nil
	stamp(s, now)
	out.focus = true
end

local function shut(s: State, _e: Event, now: number, _out: Effects)
	s.phase, s.ask = Phase.Closed, nil
	stamp(s, now)
end

local function answer(s: State, _e: Event, _now: number, _out: Effects)
	s.press, s.pressed = MixLinePress.new(), nil
end

local function unask(s: State, _e: Event, _now: number, out: Effects)
	s.phase, s.ask = Phase.Open, nil
	out.focus = true
end

local function press(s: State, e: Event, now: number, out: Effects)
	if e.enabled ~= true then
		return
	end
	local verb, act = e.verb, e.act
	if verb ~= nil then
		if MixLinePress.busy(s.press, now) then
			return
		end
		s.press = { verb = verb, at = now }
		s.pressed = if e.row ~= nil and e.part ~= nil then { row = e.row, part = e.part } else nil
		out.send = verb
		s.phase, s.ask = Phase.Open, nil
	elseif act ~= nil and ASKS[act] ~= nil then
		s.phase, s.ask = Phase.Asking, ASKS[act]
		out.focus = true
	elseif act == Act.Cancel then
		unask(s, e, now, out)
	elseif act == Act.Unlock or act == Act.Pass then
		out.profile = act
		if act == Act.Unlock then
			unask(s, e, now, out)
		end
	end
end

-- the transition table: every phase against every event
local TABLE: { [string]: { [string]: Step } } = {
	[Phase.Absent] = {
		[Kind.AreaEntered] = enter,
		[Kind.AreaLeft] = leave,
		[Kind.Toggle] = stay,
		[Kind.Opened] = stay, -- the edge panel can't stay open without its disc (EdgeSlot.panel closes it)
		[Kind.Closed] = stay,
		[Kind.Back] = stay,
		[Kind.Press] = stay,
		[Kind.Answer] = answer,
		[Kind.AskLapsed] = stay,
	},
	[Phase.Closed] = {
		[Kind.AreaEntered] = stay,
		[Kind.AreaLeft] = leave,
		[Kind.Toggle] = askOpen,
		[Kind.Opened] = opened,
		[Kind.Closed] = stay,
		[Kind.Back] = stay,
		[Kind.Press] = stay,
		[Kind.Answer] = answer,
		[Kind.AskLapsed] = stay,
	},
	[Phase.Open] = {
		[Kind.AreaEntered] = stay,
		[Kind.AreaLeft] = leave,
		[Kind.Toggle] = askClose,
		[Kind.Opened] = stay,
		[Kind.Closed] = shut,
		[Kind.Back] = askClose,
		[Kind.Press] = press,
		[Kind.Answer] = answer,
		[Kind.AskLapsed] = stay,
	},
	[Phase.Asking] = {
		[Kind.AreaEntered] = stay,
		[Kind.AreaLeft] = leave,
		[Kind.Toggle] = askClose,
		[Kind.Opened] = stay,
		[Kind.Closed] = shut,
		[Kind.Back] = unask,
		[Kind.Press] = press,
		[Kind.Answer] = answer,
		[Kind.AskLapsed] = unask,
	},
}
for _, row in TABLE do
	table.freeze(row)
end
table.freeze(TABLE)

function MixLineDiscFlow.handles(phase: string, kind: string): boolean
	local row = TABLE[phase]
	return row ~= nil and row[kind] ~= nil
end

function MixLineDiscFlow.step(state: State, event: Event, now: number): (State, Effects)
	local row = TABLE[state.phase]
	local f = if row ~= nil then row[event.kind] else nil
	assert(f ~= nil, "MixLineDiscFlow: no transition for " .. state.phase .. " on " .. event.kind)
	local s, out = copy(state), none()
	f(s, event, now, out)
	return s, out
end

return table.freeze(MixLineDiscFlow)
