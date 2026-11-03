--!strict
-- ECLIPSE's CO2 jets' blast state (README "ECLIPSE blasts"; brief 41 item 20): one blast state per nozzle, so a call
-- that names some nozzles restarts only those and never cuts off another still blasting. Pure Luau, no Roblox API: the
-- caller passes the nozzle ids and the functions that end a blast and schedule its end, so the offline test
-- (studio/club/tests/blasts.luau) drives it on a fake clock. ClubBlasts drives it and turns the emitters on.
--   ClubBlastsJets.new(ids, io) -> Jets
--       ids the nozzle ids in ClubBlastsLayout.nozzleIds' order (an index below is a position in it); io.off(index)
--       ends a nozzle's blast, io.after(seconds, fn) schedules fn and returns its handle, io.cancel(handle) drops it
--   jets.blast(ids, seconds) -> Started
--       starts a blast of seconds on each named nozzle: one already blasting starts again, every other nozzle is left
--       as it is. Started.indices are the nozzles to turn on now (each once, in the call's order); Started.unknown the
--       ids no nozzle has, skipped (the caller warns)
--   jets.all(seconds) -> Started   -- blast(ids) over every nozzle
--   jets.blasting(index) -> boolean -- whether a nozzle's blast is still running
--   jets.stop()                    -- cancels every pending end, without calling io.off
-- State: each object's own (its pending ends), none at module level.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubBlastsJets. Mirror of studio/club/client/ClubBlastsJets.luau.
local ClubBlastsJets = {}

export type Io = {
	off: (index: number) -> (),
	after: (seconds: number, fn: () -> ()) -> thread,
	cancel: (handle: thread) -> (),
}

export type Started = { indices: { number }, unknown: { string } }

export type Jets = {
	blast: (ids: { string }, seconds: number) -> Started,
	all: (seconds: number) -> Started,
	blasting: (index: number) -> boolean,
	stop: () -> (),
}

function ClubBlastsJets.new(ids: { string }, io: Io): Jets
	local allIds = table.freeze(table.clone(ids))
	local indexOf: { [string]: number } = {}
	for i, id in allIds do
		indexOf[id] = i
	end
	local ends: { [number]: thread } = {} -- each blasting nozzle's pending end

	local function start(index: number, seconds: number)
		local pending = ends[index]
		if pending ~= nil then
			io.cancel(pending)
		end
		local handle: thread
		handle = io.after(seconds, function()
			if ends[index] == handle then
				ends[index] = nil
			end
			io.off(index)
		end)
		ends[index] = handle
	end

	local function blast(named: { string }, seconds: number): Started
		local started: Started = { indices = {}, unknown = {} }
		local seen: { [number]: boolean } = {}
		for _, id in named do
			local index = indexOf[id]
			if index == nil then
				table.insert(started.unknown, id)
			elseif seen[index] == nil then
				seen[index] = true
				start(index, seconds)
				table.insert(started.indices, index)
			end
		end
		return started
	end

	local function stop()
		for index, pending in ends do
			io.cancel(pending)
			ends[index] = nil
		end
	end

	return table.freeze({
		blast = blast,
		all = function(seconds: number): Started
			return blast(allIds, seconds)
		end,
		blasting = function(index: number): boolean
			return ends[index] ~= nil
		end,
		stop = stop,
	})
end

return table.freeze(ClubBlastsJets)
