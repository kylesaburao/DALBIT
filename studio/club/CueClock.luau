-- The server's clock on ECLIPSE's cue maps (the club's drop signal and the B2B, ClubLife): which cues of the playing
-- track fall between one tick and the next, and when the track changed. Pure Luau, plain numbers and tables, so the
-- offline tests (studio/club/tests/cueclock.luau) drive it. The caller gives the track's position in seconds (on the
-- server: Transport.at(TrackStart, PausedAt, GetServerTimeNow()) of the ECLIPSE player) and the server time.
--
--   CueClock.new()                                       -- a clock that has seen no track yet
--   CueClock.step(c, track, pos, now, paused, cues, seekJump)
--       -- the cues (ClubCues.parse's, sorted by time) whose time t is in this tick's window, in time order, and the
--       -- change: "join" on the first track the clock sees, "new" on a later track change, else nil.
-- The window is (last pos, pos]: a cue exactly at a tick's position fires on that tick, and never again on the next.
-- A track change is a new key, or the same key started again (pos back by more than seekJump). A changed track's
-- window opens at its start ([0, pos], so a cue at 0 fires) when pos is within seekJump of it; joined further in, or
-- after a seek (pos more than seekJump off where the last tick's pos and the server time since put it; paused, off
-- the last pos), the window is empty and the cues passed are skipped. Paused, pos holds, so nothing fires.
-- ModuleScript at ServerScriptService.DalbitClub.CueClock. Mirror of studio/club/CueClock.luau in the project folder.
local CueClock = {}

export type Cue = { t: number, kind: string, peak: boolean? }
export type Clock = { track: string?, pos: number?, now: number? }

function CueClock.new(): Clock
	return { track = nil, pos = nil, now = nil }
end

function CueClock.step(c: Clock, track: string, pos: number, now: number, paused: boolean, cues: { Cue },
	seekJump: number): ({ Cue }, string?)
	local change = nil
	local from = nil
	if c.track == nil or c.pos == nil or c.now == nil then
		change = "join"
	elseif track ~= c.track or pos < c.pos - seekJump then
		change = "new"
	else
		local expected = if paused then c.pos else c.pos + (now - c.now)
		from = if math.abs(pos - expected) > seekJump then pos else c.pos
	end
	if change then
		from = if pos <= seekJump then -math.huge else pos
	end
	local out = {}
	for _, cue in cues do
		if cue.t > from and cue.t <= pos then
			table.insert(out, cue)
		end
	end
	c.track, c.pos, c.now = track, pos, now
	return out, change
end

return table.freeze(CueClock)
