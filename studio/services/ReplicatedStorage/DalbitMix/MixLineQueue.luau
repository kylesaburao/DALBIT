--!strict
-- MixLineQueue: the DJ line and its call-up window. Pure Luau, no Roblox API; requires MixConfig, MixNames, MixLineNames and
-- MixLineData. Time is passed in; each function appends the Events it caused to the list it is given. None of these starts a
-- handover: MixLineTurn.advance runs after them.
--   join(line, id, now, events), leave(line, id, events), dequeue(line, id)
--   placeOf(line, id), ordinal(n) (3RD), placeText(line, id) (YOU ARE 3RD), stateOf(line, id) (a MixNames.LineState name, nil for a stranger)
--   hasCallable(line) (a waiting player the line may call: none while it is paused), anyCalled(line), callNext(line, now, events)
--   (calls the first waiting player who is not at the decks, when the line is open, nobody is called and the decks are free or
--   handing over), expireCalls(line, now, events) (a miss goes to the back once, a second drops), drop(line, id, reason, events)
--   setClosed(line, closed, now, events) -- pauses (closed true) or resumes the line; a change emits LineClosed or LineOpened
--       (at = now), setting what it already is emits nothing. Pausing withdraws an outstanding call: the player called stays
--       where they are in the line with their misses, waiting, and LineClosed names them (id; nil with no call out). While paused the line treats itself as empty for calling: nobody
--       is called (callNext) and hasCallable is false, so no handover begins and one left with nobody called is cancelled
--       (MixLineTurn.advance). JOIN and LEAVE work and the order is kept. MixLineRules.setClosed states the whole rule.
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineQueue. Tested through tests/mix_line_rules.luau.
local MixConfig = require("./MixConfig")
local MixLineData = require("./MixLineData")
local MixLineNames = require("./MixLineNames")
local MixNames = require("./MixNames")

type Line = MixLineData.Line
type Event = MixLineData.Event

local Kind, Refusal, Reason, Ordinal =
	MixLineNames.Kind, MixLineNames.Refusal, MixLineNames.Reason, MixLineNames.Ordinal
local LineState, Words = MixNames.LineState, MixNames.Words
local LineCfg = MixConfig.Line
local emit, refuse, isPair = MixLineData.emit, MixLineData.refuse, MixLineData.isPair

local MixLineQueue = {}

function MixLineQueue.dequeue(line: Line, id: number)
	local at = table.find(line.queue, id)
	if at ~= nil then
		table.remove(line.queue, at)
	end
	line.entries[id] = nil
end

function MixLineQueue.hasCallable(line: Line): boolean
	if line.closed == true then
		return false
	end
	for _, id in line.queue do
		if not isPair(line, id) and not MixLineData.awaitingVote(line, id) then
			return true
		end
	end
	return false
end

function MixLineQueue.anyCalled(line: Line): boolean
	for _, entry in line.entries do
		if entry.calledAt ~= nil then
			return true
		end
	end
	return false
end

function MixLineQueue.callNext(line: Line, now: number, events: { Event })
	local t = line.turn
	if line.closed == true or (t ~= nil and not t.handover) or line.incoming ~= nil or MixLineQueue.anyCalled(line) then
		return
	end
	for _, id in line.queue do
		if not isPair(line, id) and not MixLineData.awaitingVote(line, id) then
			local entry = line.entries[id]
			entry.calledAt = now
			emit(events, { kind = Kind.CallUp, id = id, at = now, expiresAt = now + LineCfg.CallUpSeconds })
			return
		end
	end
end

function MixLineQueue.setClosed(line: Line, closed: boolean, now: number, events: { Event })
	if (line.closed == true) == closed then
		return
	end
	if closed then
		line.closed = true
		local withdrawn: number? = nil
		for id, entry in line.entries do
			if entry.calledAt ~= nil then
				entry.calledAt = nil
				withdrawn = id
			end
		end
		emit(events, { kind = Kind.LineClosed, id = withdrawn, at = now })
	else
		line.closed = nil
		emit(events, { kind = Kind.LineOpened, at = now })
	end
end

function MixLineQueue.join(line: Line, id: number, now: number, events: { Event })
	if MixLineData.isBarred(line, id, now) then
		refuse(events, id, Refusal.Barred)
	elseif line.entries[id] ~= nil or isPair(line, id) or (line.incoming ~= nil and line.incoming.dj == id) then
		refuse(events, id, Refusal.AlreadyQueued)
	else
		line.entries[id] = { id = id, misses = 0, calledAt = nil }
		table.insert(line.queue, id)
		emit(events, { kind = Kind.Joined, id = id, place = #line.queue })
	end
end

function MixLineQueue.leave(line: Line, id: number, events: { Event })
	if line.entries[id] == nil then
		refuse(events, id, Refusal.NotQueued)
		return
	end
	MixLineQueue.dequeue(line, id)
	emit(events, { kind = Kind.LeftLine, id = id })
end

function MixLineQueue.drop(line: Line, id: number, reason: string, events: { Event })
	MixLineQueue.dequeue(line, id)
	emit(events, { kind = Kind.Dropped, id = id, reason = reason })
end

function MixLineQueue.expireCalls(line: Line, now: number, events: { Event })
	local late: { number } = {}
	for _, id in line.queue do
		local entry = line.entries[id]
		if entry.calledAt ~= nil and now - entry.calledAt >= LineCfg.CallUpSeconds then
			table.insert(late, id)
		end
	end
	for _, id in late do
		local entry = line.entries[id]
		entry.misses += 1
		entry.calledAt = nil
		if entry.misses >= LineCfg.MissesBeforeDrop then
			MixLineQueue.drop(line, id, Reason.Missed, events)
		else
			table.remove(line.queue, table.find(line.queue, id) :: number)
			table.insert(line.queue, id)
			emit(events, { kind = Kind.Missed, id = id, count = entry.misses, place = #line.queue })
		end
		MixLineQueue.callNext(line, now, events)
	end
end

function MixLineQueue.placeOf(line: Line, id: number): number?
	return table.find(line.queue, id)
end

function MixLineQueue.ordinal(n: number): string
	local tail = n % Ordinal.Hundred
	local suffix = Ordinal.Other
	if tail < Ordinal.TeenFirst or tail > Ordinal.TeenLast then
		local named = Ordinal.Suffix[n % Ordinal.Tens]
		if named ~= nil then
			suffix = named
		end
	end
	return tostring(n) .. suffix
end

function MixLineQueue.placeText(line: Line, id: number): string?
	local place = MixLineQueue.placeOf(line, id)
	if place == nil then
		return nil
	end
	return string.format(Words.YourPlace, MixLineQueue.ordinal(place))
end

function MixLineQueue.stateOf(line: Line, id: number): string?
	local t, incoming = line.turn, line.incoming
	if t ~= nil and t.dj == id then
		if incoming ~= nil then
			return LineState.HandingOver
		end
		return LineState.OnDecks
	elseif incoming ~= nil and incoming.dj == id then
		return LineState.OnDecks
	elseif t ~= nil and t.guest == id then
		return LineState.Guest
	end
	local entry = line.entries[id]
	if entry == nil then
		return nil
	elseif entry.calledAt ~= nil then
		return LineState.CalledUp
	end
	return LineState.Waiting
end

return table.freeze(MixLineQueue)
