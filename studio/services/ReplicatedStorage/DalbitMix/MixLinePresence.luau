--!strict
-- MixLinePresence: who is in the music area, and the one rule for a place holder who stays out of it (brief 61 item 174, the
-- state audit's finding 5). Pure Luau, no Roblox API; requires MixConfig, MixLineData, MixLineNames, MixLineQueue and MixLineSeat.
-- A place holder is anyone the line holds: an entry (waiting or called up), the turn's DJ or guest, the incoming DJ or a seat's
-- player. Every place holder out of the area has a clock (line.away, since when), and none other does; being out past
-- MixConfig.Line.OutOfHallSeconds ends every place they hold through one path, whatever the place: an entry leaves the line
-- (Dropped, MixLineNames.Reason.OutOfHall) and a seat or turn ends as MixLineSeat.ended(..., SeatEnd.OutOfArea).
--   setInHall(line, id, inHall, now) -- the one in or out event (the server feeds it when the player's venue changes); coming in
--                                       stops the clock, going out starts it
--   track(line, now)                 -- keeps the clocks to the place holders: one who is out and has none starts it now (a place
--                                       taken while out), one who holds no place or is in loses it; runs after every change
--   endOutOfArea(line, now, events)  -- each place holder out for the grace loses every place they hold, once
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLinePresence. Tested through tests/mix_line_rules.luau.
local MixConfig = require("./MixConfig")
local MixLineData = require("./MixLineData")
local MixLineNames = require("./MixLineNames")
local MixLineQueue = require("./MixLineQueue")
local MixLineSeat = require("./MixLineSeat")

type Line = MixLineData.Line
type Event = MixLineData.Event

local MixLinePresence = {}

local function addTurn(ids: { [number]: boolean }, turn: MixLineData.Turn?)
	if turn ~= nil then
		ids[turn.dj] = true
		if turn.guest ~= nil then
			ids[turn.guest] = true
		end
	end
end

local function holders(line: Line): { [number]: boolean }
	local ids: { [number]: boolean } = {}
	for id in line.entries do
		ids[id] = true
	end
	for id in line.seats do
		ids[id] = true
	end
	addTurn(ids, line.turn)
	addTurn(ids, line.incoming)
	return ids
end

function MixLinePresence.track(line: Line, now: number)
	local ids = holders(line)
	for id in line.away do
		if line.hall[id] == true or ids[id] ~= true then
			line.away[id] = nil
		end
	end
	for id in ids do
		if line.hall[id] ~= true and line.away[id] == nil then
			line.away[id] = now
		end
	end
end

function MixLinePresence.setInHall(line: Line, id: number, inHall: boolean, now: number)
	if inHall then
		line.hall[id] = true
	else
		line.hall[id] = nil
	end
	MixLinePresence.track(line, now)
end

function MixLinePresence.endOutOfArea(line: Line, now: number, events: { Event })
	local gone: { number } = {}
	for id, since in line.away do
		if now - since >= MixConfig.Line.OutOfHallSeconds then
			table.insert(gone, id)
		end
	end
	table.sort(gone)
	for _, id in gone do
		line.away[id] = nil
		if line.entries[id] ~= nil then
			MixLineQueue.drop(line, id, MixLineNames.Reason.OutOfHall, events)
		end
		MixLineSeat.ended(line, id, MixLineNames.SeatEnd.OutOfArea, now, events)
	end
end

return table.freeze(MixLinePresence)
