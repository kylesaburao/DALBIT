--!strict
-- What the sky car panel shows (brief 68 items 65 and 73; the boards docs/ui-spec/sky-car-hud/, Parts section 1 and
-- Main rules R5, R7 and R12): the one mapping from SkyCarHudModel's view and pick view to the panel's words. Pure Luau,
-- no Roblox API: the words come in from Kit.SkyCar (Words and Hud.Words), so the offline test drives it.
-- A ride's panel: the title (the bay), the status row (a label in the label's slot, a clock in the clock's slot) and one
-- action. The pick view: the title and one action per bay.
--   SkyCarHudView.show(view, pick, result, words, hud, clock) -> Show
--       view: SkyCarRide.View or nil; pick: the pick view's Dests the landed panel's RIDE opened, or nil; result: the
--       press the server answered Failed, or nil (SkyCarHudModel's); words: Kit.SkyCar.Words; hud: Kit.SkyCar.Hud.Words;
--       clock: Kit.SkyCar.Hud.Clock. No view: None, whatever else is open (R1: only a seated rider has a panel). The pick
--       view (a Pick view, or pick while a view shows) is the panel: the title hud.Pick, one Choose per bay, its name; a
--       Choose the server refused reads hud.RideFailed as a Notice (Failed) in its row's place (R12). Otherwise the
--       view, titled with its bay, by kind:
--         Countdown  label Leaving, the clock its seconds, RIDE NOW (Go, the panel's one filled action);
--         Waiting    label words.Waiting, no clock, SKIP (Skip);
--         Flying     label Arriving, the clock its seconds to touchdown (none when unknown), SKIP (Skip);
--         Landed     label Landed while the rider's state is Landed (flown), label Boarding for a rider Seated in a Docked
--                    car (items 83, 84), no clock, its words (Ride: RIDE TO a bay, words.Ride its fallback, R7; or
--                    words.Ride, which opens the pick view).
--       A refused SKIP reads hud.SkipFailed and a refused RIDE TO hud.RideFailed in the label's place at full strength
--       (result true); a refused RIDE NOW shows no words (R12). The slots keep their places whatever they hold.
--       Its stage is the state the words belong to (the view's kind, or Pick while the pick view is open; nil with no
--       view): a new stage cross-fades the panel's words, a tick or a result within one changes them in place (the
--       boards' Metrics section 8)
--   SkyCarHudView.clockText(seconds, clock) -> string     m:ss, whole seconds, never under 0
--   SkyCarHudView.status(words, hud) -> { string }       every word the label can show, the label slot's reserve (R5)
--   SkyCarHudView.clocks(clock) -> { string }            the clocks the slot reserves for: one per digit d, d:dd, so
--       the widest digit sets the slot (flights take about 25 s, so one minute digit; R5)
--   SkyCarHudView.actions(words, seen) -> { string }     every action words a ride can show: RIDE NOW, SKIP and the
--       RIDE TO words `seen` this ride (the panel's width rule, R7)
-- Names: Kind (None, Ride, Pick), Verb (Go, Skip, Ride, Choose). Types: Kind, Verb, Act, Show, HudWords.
-- Test: tests/skycar_hud_view.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarHudView. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudView.luau.
local SkyCarRide = require("./SkyCarRide")
local SkyCarTypes = require("./SkyCarTypes")

type View = SkyCarRide.View
type Dest = SkyCarRide.Dest
-- a press the server answered Failed (SkyCarHudModel.Press: its verb and a Choose's bay)
type Press = { verb: Verb, key: string? }
type Words = SkyCarTypes.Words

export type Kind = "None" | "Ride" | "Pick"
export type Verb = "Go" | "Skip" | "Ride" | "Choose"
-- one action: its verb, its words, whether it is the panel's filled one, the bay a Choose picks, the words a Ride
-- reads where its own don't fit (R7) and, for a pick row the server refused, the Notice (Failed) words in its place
export type Act = { verb: Verb, text: string, filled: boolean, key: string?, fallback: string?, notice: string? }
export type Show = {
	kind: Kind,
	title: string, -- the panel's TITLE words, "" for none
	label: string, -- the status label, "" for none (the pick view)
	result: boolean, -- the label is a result, shown at full strength
	stage: string?, -- the state the words belong to (a SkyCarRide view kind); nil with no view
	clock: string, -- the clock's words, "" for none
	acts: { Act },
}
-- Kit.SkyCar.Hud.Words
export type HudWords = {
	Leaving: string,
	Arriving: string,
	Landed: string,
	Boarding: string,
	SkipFailed: string,
	RideFailed: string,
	Pick: string,
}

local Kind = table.freeze({ None = "None" :: Kind, Ride = "Ride" :: Kind, Pick = "Pick" :: Kind })
local Verb = table.freeze({
	Go = "Go" :: Verb,
	Skip = "Skip" :: Verb,
	Ride = "Ride" :: Verb,
	Choose = "Choose" :: Verb,
})
local VIEW = SkyCarRide.Kind
local SECONDS_PER_MINUTE = 60
local DIGITS = 9 -- the clock slot's reserve: each digit 0 to DIGITS
local DIGIT_REPEAT = 11 -- d * 11 writes a two-digit dd

local NONE: Show =
	table.freeze({ kind = Kind.None, title = "", label = "", result = false, stage = nil, clock = "", acts = {} })

local function clockText(seconds: number, clock: string): string
	local whole = math.max(0, math.floor(seconds))
	return string.format(clock, whole // SECONDS_PER_MINUTE, whole % SECONDS_PER_MINUTE)
end

local function act(verb: Verb, text: string, filled: boolean): Act
	return { verb = verb, text = text, filled = filled, key = nil, fallback = nil, notice = nil }
end

local function ride(stage: string, title: string, label: string, clock: string, a: Act): Show
	return { kind = Kind.Ride, title = title, label = label, result = false, stage = stage, clock = clock, acts = { a } }
end

local function pickShow(pick: { Dest }, result: Press?, hud: HudWords): Show
	local acts: { Act } = {}
	for _, dest in pick do
		local a = act(Verb.Choose, dest.name, false)
		a.key = dest.key
		if result ~= nil and result.verb == Verb.Choose and result.key == dest.key then
			a.notice = hud.RideFailed
		end
		table.insert(acts, a)
	end
	return { kind = Kind.Pick, title = hud.Pick, label = "", result = false, stage = VIEW.Pick, clock = "", acts = acts }
end

-- the label, or the result in its place when the server refused this press
local function labelled(s: Show, result: Press?, verb: Verb, failed: string): Show
	if result ~= nil and result.verb == verb then
		s.label, s.result = failed, true
	end
	return s
end

local function show(view: View?, pick: { Dest }?, result: Press?, words: Words, hud: HudWords, clock: string): Show
	if view == nil then
		return NONE
	elseif view.kind == VIEW.Pick then
		return pickShow(view.dests, result, hud)
	elseif pick ~= nil then
		return pickShow(pick, result, hud)
	elseif view.kind == VIEW.Countdown then
		local go = act(Verb.Go, words.RideNow, true)
		return ride(view.kind, view.title, hud.Leaving, clockText(view.seconds, clock), go)
	elseif view.kind == VIEW.Waiting then
		local s = ride(view.kind, view.title, words.Waiting, "", act(Verb.Skip, words.Skip, false))
		return labelled(s, result, Verb.Skip, hud.SkipFailed)
	elseif view.kind == VIEW.Flying then
		local seconds = view.seconds
		local s = ride(
			view.kind,
			view.title,
			hud.Arriving,
			if seconds ~= nil then clockText(seconds, clock) else "",
			act(Verb.Skip, words.Skip, false)
		)
		return labelled(s, result, Verb.Skip, hud.SkipFailed)
	end
	local home = act(Verb.Ride, view.text, false)
	home.fallback = if view.text ~= words.Ride then words.Ride else nil
	local label = if view.flown then hud.Landed else hud.Boarding
	return labelled(ride(view.kind, view.title, label, "", home), result, Verb.Ride, hud.RideFailed)
end

local function status(words: Words, hud: HudWords): { string }
	return { hud.Leaving, words.Waiting, hud.Arriving, hud.SkipFailed, hud.Landed, hud.Boarding, hud.RideFailed }
end

local function clocks(clock: string): { string }
	local out: { string } = {}
	for d = 0, DIGITS do
		table.insert(out, string.format(clock, d, d * DIGIT_REPEAT))
	end
	return out
end

local function actions(words: Words, seen: { string }): { string }
	local out = { words.RideNow, words.Skip }
	for _, text in seen do
		if table.find(out, text) == nil then
			table.insert(out, text)
		end
	end
	return out
end

return table.freeze({
	Kind = Kind,
	Verb = Verb,
	show = show,
	clockText = clockText,
	status = status,
	clocks = clocks,
	actions = actions,
})
