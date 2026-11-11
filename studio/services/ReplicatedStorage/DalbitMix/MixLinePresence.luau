--!strict
-- MixLinePresence: who is in the hall, and the drop of a waiting line holder who stays out. Pure Luau, no Roblox API; requires
-- MixConfig, MixLineNames, MixLineData and MixLineQueue.
--   setInHall(line, id, inHall, now) -- every player in the hall, line or not; going out starts a waiting entry's clock, coming
--                                       back resets it
--   dropOutOfHall(line, now, events) -- a waiting entry out for MixConfig.Line.OutOfHallSeconds is dropped; a called-up one is not
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLinePresence. Tested through tests/mix_line_rules.luau.
local MixConfig = require("./MixConfig")
local MixLineData = require("./MixLineData")
local MixLineNames = require("./MixLineNames")
local MixLineQueue = require("./MixLineQueue")

type Line = MixLineData.Line
type Event = MixLineData.Event

local MixLinePresence = {}

function MixLinePresence.setInHall(line: Line, id: number, inHall: boolean, now: number)
	local entry = line.entries[id]
	if inHall then
		line.hall[id] = true
		if entry ~= nil then
			entry.outSince = nil
		end
	else
		line.hall[id] = nil
		if entry ~= nil and entry.outSince == nil then
			entry.outSince = now
		end
	end
end

function MixLinePresence.dropOutOfHall(line: Line, now: number, events: { Event })
	local gone: { number } = {}
	for _, id in line.queue do
		local entry = line.entries[id]
		if
			entry.calledAt == nil
			and entry.outSince ~= nil
			and now - entry.outSince >= MixConfig.Line.OutOfHallSeconds
		then
			table.insert(gone, id)
		end
	end
	for _, id in gone do
		MixLineQueue.drop(line, id, MixLineNames.Reason.OutOfHall, events)
	end
end

return table.freeze(MixLinePresence)
