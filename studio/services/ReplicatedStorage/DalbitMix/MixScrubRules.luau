--!strict
-- MixScrubRules: the jog top's scrub arithmetic, pure (values passed in, no Roblox API); requires MixConfig and MixNames
-- (brief 61 items 205 and 206). The hand's turn on the platter's top moves the track by turnSeconds of music per full turn
-- (Kit.Display.JogTurnSeconds, passed in by the panel); a backward step is classed by how fast it rewinds, and
-- the server and the DJ's own client classify with the same function (DeckMath.reanchor), so the DJ's predicted event and the
-- published one agree.
--   MixScrubRules.wrapDegrees(degrees) -> number            a turn as the shortest signed angle, -180 exclusive to 180
--   MixScrubRules.seconds(degrees, turnSeconds) -> number   song seconds a turn of that many degrees moves (clockwise forward)
--   MixScrubRules.follow(position, degrees, turnSeconds, duration?) -> number   the target song time after a hand turn of
--                                                           `degrees` (wrapped) from `position`, held inside 0 to duration
--   MixScrubRules.clampTarget(target, duration?) -> number  a requested target held inside 0 to the track's length
--   MixScrubRules.kind(deltaSeconds, dtSeconds) -> MixNames.ScrubKind   a step's sound: Backspin or Chop for a backward step at or
--                                                           over MixConfig.Scrub's BackspinSpeed or ChopSpeed (song seconds
--                                                           per second of the hand's time, dt at least one control period),
--                                                           None for a forward, still or slower one
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_scrub_rules.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")

local FULL_TURN = 360
local HALF_TURN = FULL_TURN / 2
local Kind = MixNames.ScrubKind

local MixScrubRules = {}

function MixScrubRules.wrapDegrees(degrees: number): number
	local wrapped = degrees % FULL_TURN
	if wrapped > HALF_TURN then
		wrapped -= FULL_TURN
	end
	return wrapped
end

function MixScrubRules.seconds(degrees: number, turnSeconds: number): number
	return degrees / FULL_TURN * turnSeconds
end

function MixScrubRules.clampTarget(target: number, duration: number?): number
	local top = if duration ~= nil then math.max(duration, 0) else math.huge
	return math.clamp(target, 0, top)
end

function MixScrubRules.follow(position: number, degrees: number, turnSeconds: number, duration: number?): number
	return MixScrubRules.clampTarget(
		position + MixScrubRules.seconds(MixScrubRules.wrapDegrees(degrees), turnSeconds),
		duration
	)
end

function MixScrubRules.kind(deltaSeconds: number, dtSeconds: number): string
	if deltaSeconds >= 0 then
		return Kind.None
	end
	local dt = math.max(dtSeconds, 1 / MixConfig.Rate.ControlPerSecond)
	local speed = -deltaSeconds / dt
	if speed >= MixConfig.Scrub.BackspinSpeed then
		return Kind.Backspin
	elseif speed >= MixConfig.Scrub.ChopSpeed then
		return Kind.Chop
	end
	return Kind.None
end

return table.freeze(MixScrubRules)
