--!strict
-- HandHold: the press held with a hot piece out (brief 74 items 1 and 4), pure Luau with no Roblox API: the clock and
-- the hold's length are passed in, so the offline tests (tests/hand_hold.luau) drive it. HandTools wires it.
--   A press that ToolIntent calls a Hold waits for its release. Released before holdSeconds (Kit.Food.Eat.Hot.HoldSeconds)
-- it is a bite (Use). Held holdSeconds it is a blow (Blow) at once, without waiting for the release; the release after a
-- blow does nothing. One hold at a time, tied to the input that began it: another input's release leaves it alone.
--
--   HandHold.new(holdSeconds) -> Hold
--   hold:begin(input, kind, now)       a hold of that input starts; kind is the tool's Hand.ITEM kind
--   hold:step(now) -> Result?          { act = Blow, kind } once, when the hold has lasted holdSeconds; nil before and
--                                      after
--   hold:release(input, now) -> Result?   { act = Use, kind } when that input's hold ends before holdSeconds; nil when
--                                      there is none, it is another input's, or it already blew
--   hold:cancel()                      the hold is dropped (the tool left the hand)
--   hold:active() -> boolean           a hold is waiting
-- Types: Hold, Result.
-- ModuleScript at ReplicatedStorage.DalbitFood.HandHold. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandHold.luau.

local ToolNames = require("./ToolNames")

local HandHold = {}
HandHold.__index = HandHold

export type Result = { act: ToolNames.ToolAct, kind: string }

type Fields = {
	holdSeconds: number,
	input: string?,
	kind: string,
	since: number,
	blown: boolean,
}
export type Hold = typeof(setmetatable({} :: Fields, HandHold))

local ACT = ToolNames.ACT

function HandHold.new(holdSeconds: number): Hold
	return setmetatable({ holdSeconds = holdSeconds, input = nil, kind = "", since = 0, blown = false }, HandHold)
end

function HandHold.begin(self: Hold, input: string, kind: string, now: number)
	self.input, self.kind, self.since, self.blown = input, kind, now, false
end

function HandHold.step(self: Hold, now: number): Result?
	if self.input == nil or self.blown or now - self.since < self.holdSeconds then
		return nil
	end
	self.blown = true
	return { act = ACT.Blow, kind = self.kind }
end

function HandHold.release(self: Hold, input: string, now: number): Result?
	if self.input == nil or self.input ~= input then
		return nil
	end
	local late = self.blown or now - self.since >= self.holdSeconds
	local kind = self.kind
	self.input, self.blown = nil, false
	if late then
		return nil
	end
	return { act = ACT.Use, kind = kind }
end

function HandHold.cancel(self: Hold)
	self.input, self.blown = nil, false
end

function HandHold.active(self: Hold): boolean
	return self.input ~= nil
end

return HandHold
