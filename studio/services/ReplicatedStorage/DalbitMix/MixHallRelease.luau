--!strict
-- MixHallRelease: when the DJ system gives the hall back to the house (docs/detail-notes/61/dj-workflow.md section 1 "Turn end
-- and handover", brief 61 item 153.2). Pure Luau, no Roblox API; the line and the clock come in.
--   MixHallRelease.due(houseHeld, line) -> boolean   true when the house holds the decks (a turn ended with no next DJ on them)
--       and nobody is on the decks, incoming, called or waiting in the line (a paused line, closed true, counts as empty: nobody
--       in it is called; MixLineRules.setClosed): MixLineApply then releases the hall (decks:release:
--       Playlists.release and the hall claim given back, so DROP and the house's music rules return until the next take). A
--       take that lands first puts a DJ on the decks, so no release is due (and a take while a release is pending calls it off:
--       MixDecks.take)
--   MixHallRelease.at(endsAt, now) -> number   the server time the house takes the music back: the held deck's end (endsAt) or
--       now when that end has passed or is unknown (nil)
-- Types: LineLike. ModuleScript at ReplicatedStorage.DalbitMix.MixHallRelease. Test: tests/mix_hall_release.luau.
export type LineLike = { turn: unknown?, incoming: unknown?, queue: { number }, closed: boolean? }

local MixHallRelease = {}

function MixHallRelease.due(houseHeld: boolean, line: LineLike): boolean
	return houseHeld and line.turn == nil and line.incoming == nil and (line.closed == true or #line.queue == 0)
end

function MixHallRelease.at(endsAt: number?, now: number): number
	if endsAt == nil then
		return now
	end
	return math.max(endsAt, now)
end

return table.freeze(MixHallRelease)
