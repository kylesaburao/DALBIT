--!strict
-- MixLinePresence: who is in the music area, and the one rule for a place holder out of it (brief 61 item 174, the state audit's
-- finding 5; brief 86 item 7.5). Pure Luau, no Roblox API; requires MixConfig, MixLineData, MixLineNames, MixLineQueue and
-- MixLineSeat. A place holder is anyone the line holds: an entry (waiting or called up), the turn's DJ or guest, the incoming DJ or
-- a seat's player. Every place holder out of the area has a clock (line.away, since when), and none other does. Out of the area
-- ends every place they hold through one path, whatever the place: an entry leaves the line (Dropped, MixLineNames.Reason.OutOfHall)
-- and a seat or turn ends as MixLineSeat.ended(..., SeatEnd.OutOfArea). When it ends is the one rule:
--   - a deck holder (MixLineSeat.holdsDecks: the DJ, the guest, the incoming DJ) whose character is present and out of the area
--     ends at the first tick (endOutOfArea) that sees them so;
--   - anyone else out of the area, and a deck holder with no character to place (absent, MixLineAbsence: from a character's death
--     or removal until the new one is inside the area), ends once out for MixConfig.Line.OutOfHallSeconds.
--   setInHall(line, id, inHall, now) -- the one in or out event (the server feeds it when the player's venue changes); coming in
--                                       stops the clock, going out starts it
--   setAbsent(line, id, absent)      -- whether the player has no character to place now (the server feeds it every tick before
--                                       the line's tick); kept until it changes or the player leaves the server
--   track(line, now)                 -- keeps the clocks to the place holders: one who is out and has none starts it now (a place
--                                       taken while out), one who holds no place or is in loses it; runs after every change
--   endOutOfArea(line, now, events)  -- each place holder the rule above ends loses every place they hold, once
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

function MixLinePresence.setAbsent(line: Line, id: number, absent: boolean)
	if absent then
		line.absent[id] = true
	else
		line.absent[id] = nil
	end
end

-- a present deck holder out of the area ends now; anyone else once out for the grace
local function due(line: Line, id: number, since: number, now: number): boolean
	if line.absent[id] ~= true and MixLineSeat.holdsDecks(line, id) then
		return true
	end
	return now - since >= MixConfig.Line.OutOfHallSeconds
end

function MixLinePresence.endOutOfArea(line: Line, now: number, events: { Event })
	local gone: { number } = {}
	for id, since in line.away do
		if due(line, id, since, now) then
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
