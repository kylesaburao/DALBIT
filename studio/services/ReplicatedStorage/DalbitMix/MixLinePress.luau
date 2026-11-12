--!strict
-- MixLinePress: a DJ LINE panel press waiting on the server (brief 61 item 159; the DjLine board's states 15 and 16). Pure Luau,
-- no Roblox API; requires MixLineConfig and MixNames. The caller holds the Press and the times.
--   MixLinePress.new() -> Press                      no press out
--   MixLinePress.press(press, verb, now)             a button sent `verb` at `now`; a second press while one waits is the
--                                                    caller's to drop (MixLinePress.busy)
--   MixLinePress.answer(press)                       the line answered (an attribute the panel reads changed): the press is done
--   MixLinePress.busy(press, now) -> boolean         a press waits: further presses are ignored
--   MixLinePress.look(press, now) -> Look            Rest; Waiting once it has waited MixLineConfig.Panel.PendingSeconds (the
--                                                    button dims and its edge pulses); Refused for a JOIN or LEAVE DJ LINE with
--                                                    no answer after Panel.AnswerSeconds, for MixLineConfig.Notice.Seconds
--                                                    (the tag reads COULDN'T JOIN, the button back at rest)
--   MixLinePress.nextChange(press, now) -> number?   the time its look next changes, nil when it never will on its own
-- Types: Press. Names: Look (Rest, Waiting, Refused).
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLinePress. Tested by tests/mix_line_press.luau.
local MixLineConfig = require("./MixLineConfig")
local MixNames = require("./MixNames")

export type Press = { verb: string?, at: number }

local Look = table.freeze({ Rest = "Rest", Waiting = "Waiting", Refused = "Refused" })
-- the presses whose silence the panel reports (COULDN'T JOIN): a JOIN or LEAVE the line didn't take
local TOLD: { [string]: boolean } = {}
TOLD[MixNames.Verb.JoinLine :: string] = true
TOLD[MixNames.Verb.LeaveLine :: string] = true
table.freeze(TOLD)
local NEVER = -math.huge

local MixLinePress = {}
MixLinePress.Look = Look

function MixLinePress.new(): Press
	return { verb = nil, at = NEVER }
end

function MixLinePress.press(press: Press, verb: string, now: number)
	press.verb, press.at = verb, now
end

function MixLinePress.answer(press: Press)
	press.verb = nil
end

function MixLinePress.look(press: Press, now: number): string
	local verb = press.verb
	if verb == nil then
		return Look.Rest
	end
	local P = MixLineConfig.Panel
	local answerBy = press.at + P.AnswerSeconds
	if now < press.at + P.PendingSeconds then
		return Look.Rest
	elseif now < answerBy then
		return Look.Waiting
	elseif TOLD[verb] == true and now < answerBy + MixLineConfig.Notice.Seconds then
		return Look.Refused
	end
	return Look.Rest
end

function MixLinePress.busy(press: Press, now: number): boolean
	return press.verb ~= nil and now < press.at + MixLineConfig.Panel.AnswerSeconds
end

function MixLinePress.nextChange(press: Press, now: number): number?
	local verb = press.verb
	if verb == nil then
		return nil
	end
	local P = MixLineConfig.Panel
	local answerBy = press.at + P.AnswerSeconds
	local ends = { press.at + P.PendingSeconds, answerBy }
	if TOLD[verb] == true then
		table.insert(ends, answerBy + MixLineConfig.Notice.Seconds)
	end
	for _, at in ends do
		if at > now then
			return at
		end
	end
	return nil
end

return table.freeze(MixLinePress)
