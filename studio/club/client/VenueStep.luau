--!strict
-- A rig session's one step of its venue's show session a frame (brief 41 items 16, 20 and 21,
-- docs/detail-notes/show-control/venues.md section 4): RaveRig's frame sets the frame's input once, the first reader
-- that needs the session's frame steps it, and every later reader that frame gets the same frame, so the venue's show
-- compiles and evaluates once however many of the rig's parts read it. It also maps the frame onto the parts' own
-- inputs. Pure Luau, no Roblox API: the session and the logged analyses are passed in.
--   VenueStep.new(session, tracks, comfort) -> Stepper
--     a stepper over the venue's session (VenueShow.Session), the logged analyses by Kit.Sound.Assets key (the
--     session's deps.tracks) and the comfort record the rig writes each frame (the frames read it, never copy it)
--   VenueStep.begin(h, trackKey, songTime, duration, jumped, scene)
--     this frame's input: the playing track (nil: no music), its song time and length, whether the music jumped and
--     the forced scene (nil: the plan). A logged track the session hasn't compiled yet (its warm-up still running)
--     steps as no track, so no logged track compiles in a frame; any other track compiles on its first frame, as the
--     session does
--   VenueStep.frame(h) -> VenueShow.Frame
--     this frame's session frame: the session stepped on the first call after begin, the same frame after that. Before
--     the first begin, the session's step on its empty input
--   VenueStep.haze(frame, out)
--     the haze frame's (RoomHaze.Frame) puffs, hasAtmosphere and atmosphere from the session frame: the frame's
--     RoomShow's puffs (nil with no RoomShow this frame), its output's atmosphere flag (false with no room row) and its
--     samples; out's other fields stay the caller's
--   VenueStep.jumped(pos, lastPos, dt, speed, beat) -> boolean
--     whether the music jumped this frame (a seek): its TimePosition pos moved more than beat seconds off its run from
--     the last frame's lastPos (dt seconds at PlaybackSpeed speed); false on the first frame (lastPos nil). The input's
--     jumped for begin, shared by every rig session (RaveRigSession's beat length, VenueRigSession's nominal beat)
--   VenueStep.lasers(frame) -> (lasers?, arch?)
--     the room's laser and architecture frames for RaveRigRoom.feed: each nil when the frame has no room row or its
--     family has no intent (hasLasers, hasArch)
-- Allocation per frame: none. State: each stepper's own (its input, the frame it last stepped); the module holds none.
-- Test: studio/club/tests/show/venue_wire.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueStep. Mirror of studio/club/client/VenueStep.luau.
local RoomHaze = require("./RoomHaze")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")
local VenueShow = require("./VenueShow")

type Frame = VenueShow.Frame
type SceneId = ShowTypes.SceneId
type ComfortPolicy = ShowTypes.ComfortPolicy

export type Stepper = {
	session: VenueShow.Session,
	tracks: { [string]: ShowTypes.TrackAnalysis },
	input: VenueShow.Input,
	-- the frames begun and the frame last stepped (stepped == begun: this frame's session frame is last)
	begun: number,
	stepped: number,
	last: Frame?,
}

local VenueStep = {}

function VenueStep.new(
	session: VenueShow.Session,
	tracks: { [string]: ShowTypes.TrackAnalysis },
	comfort: ComfortPolicy
): Stepper
	return {
		session = session,
		tracks = tracks,
		input = { trackKey = nil, songTime = 0, duration = nil, comfort = comfort, jumped = false, scene = nil },
		begun = 0,
		stepped = -1,
		last = nil,
	}
end

function VenueStep.begin(
	h: Stepper,
	trackKey: string?,
	songTime: number,
	duration: number?,
	jumped: boolean,
	scene: SceneId?
)
	local warming = trackKey ~= nil and h.tracks[trackKey] ~= nil and h.session.trackOf(trackKey) == nil
	local input = h.input
	input.trackKey = if warming then nil else trackKey
	input.songTime, input.duration, input.jumped, input.scene = songTime, duration, jumped, scene
	h.begun += 1
end

function VenueStep.frame(h: Stepper): Frame
	local last = h.last
	if last ~= nil and h.stepped == h.begun then
		return last
	end
	local frame = h.session.step(h.input)
	h.last, h.stepped = frame, h.begun
	return frame
end

function VenueStep.haze(frame: Frame, out: RoomHaze.Frame)
	local show, room = frame.roomShow, frame.room
	out.puffs = if show ~= nil then show.puffs else nil
	out.hasAtmosphere = room ~= nil and frame.row ~= nil and room.hasAtmosphere
	if room ~= nil then
		out.atmosphere = room.atmosphere
	end
end

function VenueStep.jumped(pos: number, lastPos: number?, dt: number, speed: number, beat: number): boolean
	return lastPos ~= nil and math.abs(pos - lastPos - dt * speed) > beat
end

function VenueStep.lasers(frame: Frame): ({ RoomTypes.LaserFrame }?, { RoomTypes.ArchFrame }?)
	local room = frame.room
	if room == nil or frame.row == nil then
		return nil, nil
	end
	return if room.hasLasers then room.lasers else nil, if room.hasArch then room.arch else nil
end

return table.freeze(VenueStep)
