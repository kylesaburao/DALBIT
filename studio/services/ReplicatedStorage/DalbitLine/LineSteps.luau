--!strict
-- LineSteps: one cook's progress through a dish's steps, graded on server times passed in (brief 61 item 52;
-- docs/detail-notes/61/phase2-design.md "THE LINE"). Pure: no Roblox API; requires LineRules, LineConfig and
-- LineNames. A client never supplies a time: the caller passes the server's clock. ReplicatedStorage.DalbitLine.LineSteps.
--
--   LineSteps.new(info, at)                  State with the first step current since at
--   LineSteps.current(s)                     the current step (nil after the last) and since when
--   LineSteps.hold(s, step, at)              a hold began on the current step; false (ignored) when step is not the
--                                            current one or is not a held step
--   LineSteps.unhold(s)                      forgets the hold start: the server ended the hold without grading it
--                                            (LineHooks.holdEnded), so a later press is graded as with no hold begun
--   LineSteps.press(s, step, at, lead?)      the step's press; false when step is not current. By the step's kind
--                                            (LineConfig.Kinds):
--                                              Hold  held = at - hold start. No hold start recorded: accepted as PLAIN
--                                                    (a lost hold begin never blocks a dish). Released too early
--                                                    (LineRules.holdMark nil): false, the hold start clears, the step
--                                                    stays current.
--                                              Gap   LineRules.flipMark of the previous step's press time to at; PLAIN
--                                                    with no cookSeconds or no previous press.
--                                              Ring  LineRules.ringMark at the phase of at - lead (lead is the caller's
--                                                    latency allowance in seconds; LineSteps does not choose it).
--                                              untimed: accepted, no mark.
--                                            On accept the next step is current since at and the hold start clears.
--   LineSteps.done(s)                        every step pressed
--   LineSteps.mark(s)                        LineRules.dishMark of the recorded marks (nil with no timed step)
-- Types: Info, State.
local LineConfig = require("./LineConfig")
local LineNames = require("./LineNames")
local LineRules = require("./LineRules")

local Kind, Mark = LineNames.Kind, LineNames.Mark

export type Info = { ticket: number, steps: { string }, cookSeconds: number? }
export type State = {
	ticket: number,
	steps: { string },
	cookSeconds: number?,
	index: number,
	since: number,
	pressedAt: { number }, -- pressedAt[i] is when step i was accepted
	holdStart: number?,
	marks: { LineRules.Mark },
}

local LineSteps = {}

function LineSteps.new(info: Info, at: number): State
	return {
		ticket = info.ticket,
		steps = info.steps,
		cookSeconds = info.cookSeconds,
		index = 1,
		since = at,
		pressedAt = {},
		holdStart = nil,
		marks = {},
	}
end

function LineSteps.current(s: State): (string?, number)
	return s.steps[s.index], s.since
end

function LineSteps.done(s: State): boolean
	return s.index > #s.steps
end

function LineSteps.hold(s: State, step: string, at: number): boolean
	if s.steps[s.index] ~= step or LineConfig.Kinds[step] ~= Kind.Hold then
		return false
	end
	s.holdStart = at
	return true
end

function LineSteps.unhold(s: State)
	s.holdStart = nil
end

-- (accepted, mark): mark is nil for an untimed step; accepted is false when the press cancels
local function grade(s: State, step: string, at: number, lead: number): (boolean, LineRules.Mark?)
	local kind = LineConfig.Kinds[step]
	if kind == Kind.Hold then
		local start = s.holdStart
		if start == nil then
			return true, Mark.Plain
		end
		local mark = LineRules.holdMark(step, at - start)
		if mark == nil then
			s.holdStart = nil
			return false, nil
		end
		return true, mark
	elseif kind == Kind.Gap then
		local cook = s.cookSeconds
		if cook == nil or s.index < 2 then
			return true, Mark.Plain
		end
		return true, LineRules.flipMark(s.pressedAt[s.index - 1], at, cook)
	elseif kind == Kind.Ring then
		local ring = LineConfig.Rings[step]
		return true, LineRules.ringMark(step, LineRules.ringPhase(at - lead, s.since, ring.period))
	end
	return true, nil
end

function LineSteps.press(s: State, step: string, at: number, lead: number?): boolean
	if s.steps[s.index] ~= step then
		return false
	end
	local accepted, mark = grade(s, step, at, if lead ~= nil then lead else 0)
	if not accepted then
		return false
	end
	if mark ~= nil then
		table.insert(s.marks, mark)
	end
	s.pressedAt[s.index] = at
	s.index += 1
	s.since = at
	s.holdStart = nil
	return true
end

function LineSteps.mark(s: State): LineRules.Mark?
	return LineRules.dishMark(s.marks)
end

return LineSteps
