--!strict
-- One frame of a venue's blasts on its music (brief 41 item 20; brief 46 item 37): the peaks the music reached (ClubPeaks,
-- over the venue's cue map) and which path drives the blasts (RoomBlasts): on Mode.Show RoomBlasts has fired the show's
-- events; on Mode.Today each frame with a peak fires today's blasts, the jets every night and the confetti on an event
-- night. ClubPeaks steps on every frame either way, so today's path never fires a peak it passed while the show drove the
-- blasts. Pure Luau, no Roblox API: ClubBlastsWire (ECLIPSE) and StadiumBlasts (the stadium) read their venue's values
-- and pass them in.
--   BlastsPeakStep.new(prefix, warn) -> Step
--     prefix the cue map attributes' (RaveRigNames.Life.CueMapPrefix); warn takes the reader's skipped entries
--   BlastsPeakStep.mapName(s, track) -> string?
--     the cue map attribute's name for the playing track, made again only when the track changes; nil with no track
--   BlastsPeakStep.step(s, blasts, today, input)
--     one frame with music: input.map the track's cue map as read (nil for none), input.pos its TimePosition, input.ran
--     the playback the frame should have advanced (0 while it isn't playing), input.seekJump Kit.ClubLife.Client.SeekJump
--   BlastsPeakStep.idle(s, blasts)
--     a frame with no music: the next frame with music starts afresh, so a cue or event it passed never fires
-- Types: Step, Input, Today. State: each Step's own (its reader, last position and RoomBlasts' frame record, filled in
-- place). Test: studio/club/tests/blasts_room.luau. ModuleScript at ReplicatedStorage.DalbitClub.BlastsPeakStep. Mirror
-- of studio/club/client/BlastsPeakStep.luau.
local ClubPeaks = require("./ClubPeaks")
local RoomBlasts = require("./RoomBlasts")

export type Input = {
	track: string?,
	map: string?,
	pos: number,
	ran: number,
	seekJump: number,
	reduceMotion: boolean,
	eventNight: boolean,
}
-- today's blasts: the jets from every nozzle, one confetti fall
export type Today = { co2: () -> (), confetti: () -> () }
export type Step = {
	prefix: string,
	reader: ClubPeaks.Reader,
	prev: number?,
	frame: RoomBlasts.Frame,
	mapTrack: string?,
	mapAttr: string?,
}

local BlastsPeakStep = {}

function BlastsPeakStep.new(prefix: string, warn: (string) -> ()): Step
	return {
		prefix = prefix,
		reader = ClubPeaks.new(warn),
		prev = nil,
		frame = { trackKey = nil, songTime = 0, discontinuity = true, reduceMotion = false, eventNight = false },
		mapTrack = nil,
		mapAttr = nil,
	}
end

function BlastsPeakStep.mapName(s: Step, track: string?): string?
	if track ~= s.mapTrack then
		s.mapTrack, s.mapAttr = track, if track ~= nil then s.prefix .. track else nil
	end
	return s.mapAttr
end

function BlastsPeakStep.step(s: Step, blasts: RoomBlasts.RoomBlasts, today: Today, input: Input)
	local frame, pos, prev = s.frame, input.pos, s.prev
	local peaks = ClubPeaks.step(s.reader, input.track, input.map, pos, prev, input.ran, input.seekJump)
	frame.trackKey, frame.songTime = input.track, pos
	frame.discontinuity = RoomBlasts.jumped(pos, prev, input.ran, input.seekJump)
	frame.reduceMotion, frame.eventNight = input.reduceMotion, input.eventNight
	s.prev = pos
	if blasts.step(frame) == RoomBlasts.Mode.Today and peaks > 0 then
		today.co2()
		if input.eventNight then
			today.confetti()
		end
	end
end

function BlastsPeakStep.idle(s: Step, blasts: RoomBlasts.RoomBlasts)
	s.prev = nil
	s.frame.trackKey = nil
	blasts.step(s.frame)
end

return table.freeze(BlastsPeakStep)
