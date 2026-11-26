--!strict
-- One show rig's session, whichever venue it lights (brief 46 item 50): one owner of the frame's order and the writers
-- both venues share, so a show feature added here reaches both and a family nothing lights warns at the start. RigClub
-- (ECLIPSE: a rig with a ClubRig script) and RigStadium (a rig with none) are its two drives; what really differs between
-- them is in their hooks. RaveRig's runner picks the drive and stops every session through this module.
--   RigSession.start(deps, make) -> Session
--     deps.venueId, deps.venue  the rig's venue id and its Kit.ShowVenues entry
--     deps.bus                  the venue's bus (RaveBuses.of its id): the session is its one writer
--     deps.show                 the venue's show session (RaveRigVenue's handle), or nil when the venue runs none: no input
--                               is set, no frame is stepped and the hooks' frame is nil
--     deps.coverage             the venue's RigFamilies coverage
--     deps.sight                the rig's sight (RigSight.of), or nil for a rig that runs wherever it is: asked once each
--                               frame, before anything else
--     deps.warn                 Roblox's warn
--     make(parts) -> Drive      builds the drive's own parts over parts.scope (the session's lifetime: what it adds is
--                               cleaned at stop) and parts.roomBus (the venue's room writers, which the drive turns off)
--     At the start, in order: the family check (RigFamilies.check, one warn line for every family nothing lights); the
--     scope; the room writers (RoomBus over the venue's Families with the coverage's absent ones off, RigFamilies.present,
--     its Arch and the show's fixtures); the session as the venue's VenueShows entry until stop (this module is the
--     entry's one writer, and the handle stops with it); make; the frame a render step (RunService:BindToRenderStep,
--     Kit.ClientGate.Render: SessionStep and the venue id, SessionAfter after Enum.RenderPriority.Camera), so a reader
--     bound after it (ClubRig, RigAfter) renders this frame's bus; unbound at stop.
--     Each frame, in order:
--       deps.sight(dt)                a session out of sight does nothing more: it is handed back at once (drive.release,
--                                     once, as the sight turns false; the room writers' bus and the drive's parts as at
--                                     stop) and runs no hook until the sight is true again. Coming back is the join-mid-
--                                     set path: the music's position has moved on, which the drive's seek check takes
--                                     as any other jump
--       drive.input(dt) -> Input?     the music, the comfort's values and everything the drive reads for the frame
--       drive.resolve(dt)             the pattern slot's frame (CoordVenue.resolve, brief 85), once, from the drive's own
--                                     music read, before the frame or the rest, so both read this frame's (nil: a drive
--                                     with no slot)
--       (input nil)                   no frame this tick: drive.rest(dt), and nothing below runs
--       drive.comfort                 the show's comfort record from the Input, with or without a show
--       VenueStep.begin               with a show
--       drive.heads(input)            the heads' levels on the bus, which BASELINE reads when the session steps
--       VenueStep.frame               the frame (nil with no show); a reader inside drive.heads may have stepped it first
--       drive.step(frame, input, dt)  what precedes the room writers; it may set input.level and input.lease
--       RoomBus.write                 the bus's strobe, wash, led and vip, when input.writesBus
--       drive.render(frame, input, dt)
--   RigSession.idle() -> Session
--     a session that runs nothing (a rig whose venue runs no session, or has no show): nothing to clean or hand back
--   RigSession.stop(session)
--     its connections off (its Scope cleaned), then drive.release: everything handed back to what owned it before
-- State: each session's own, made at start and dropped at stop; the module holds none. Nothing it sets replicates.
-- Test: studio/club/tests/rave_runner.luau (the runner, side by side rigs and the family warning); the frames' writes
-- through rave_golden.sh (ECLIPSE) and stadium_render_session.luau (a rig with no ClubRig script).
-- ModuleScript at ReplicatedStorage.DalbitClub.RigSession. Mirror of studio/club/client/RigSession.luau.
local RunService = game:GetService("RunService")

local RaveBuses = require("./RaveBuses")
local RaveRigVenue = require("./RaveRigVenue")
local RigFamilies = require("./RigFamilies")
local RoomBus = require("./RoomBus")
local ShowTypes = require("./Show/ShowTypes")
local VenueBeams = require("./VenueBeams")
local VenueShow = require("./VenueShow")
local VenueShows = require("./VenueShows")
local VenueStep = require("./VenueStep")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

type Frame = VenueShow.Frame

export type Venue = RaveRigVenue.Venue
-- whether the rig is in sight this frame (RigSight.Sight), asked once each frame with its seconds
export type Sight = (dt: number) -> boolean
export type Session = { scope: Scope.Scope, release: () -> () }
-- what the runner hands a drive's start; RigClub's and RigStadium's headers say which fields each reads
export type RigDeps = {
	rig: Model,
	venueId: string,
	venue: Venue,
	bus: RaveBuses.Bus,
	zone: Instance,
	fallback: Instance,
	track: string,
	show: RaveRigVenue.Handle?,
	beams: VenueBeams.Beams,
	sight: Sight?,
	warn: (message: string) -> (),
}
export type Deps = {
	venueId: string,
	venue: Venue,
	bus: RaveBuses.Bus,
	show: RaveRigVenue.Handle?,
	coverage: RigFamilies.Coverage,
	sight: Sight?,
	warn: (message: string) -> (),
}
-- what the session built for the drive
export type Parts = { scope: Scope.Scope, roomBus: RoomBus.Handle }
-- one frame's record, the drive's one table reused every frame (nothing allocated per frame): VenueStep.begin's arguments,
-- the comfort's values and how the room writers run
export type Input = {
	track: string?,
	pos: number,
	length: number?,
	jumped: boolean,
	forced: ShowTypes.SceneId?,
	calm: boolean,
	flashMaxRate: number,
	level: string,
	lease: string?,
	writesBus: boolean,
}
export type Drive = {
	comfort: ShowTypes.ComfortPolicy,
	input: (dt: number) -> Input?,
	resolve: ((dt: number) -> ())?,
	rest: (dt: number) -> (),
	heads: (input: Input) -> (),
	step: (frame: Frame?, input: Input, dt: number) -> (),
	render: (frame: Frame?, input: Input, dt: number) -> (),
	release: () -> (),
}

local RigSession = {}

-- the frame's order (the header's)
local function frameHandler(
	show: RaveRigVenue.Handle?,
	roomBus: RoomBus.Handle,
	drive: Drive,
	sight: Sight?
): (dt: number) -> ()
	-- whether the session runs: it starts in sight, and a sight that turns false hands everything back once
	local seen = true
	return function(dt: number)
		if sight ~= nil then
			local now = sight(dt)
			if now ~= seen then
				seen = now
				if not now then
					drive.release()
				end
			end
			if not now then
				return
			end
		end
		local input = drive.input(dt)
		local resolve = drive.resolve
		if resolve ~= nil then
			resolve(dt)
		end
		if input == nil then
			drive.rest(dt)
			return
		end
		local comfort = drive.comfort
		comfort.reduceMotion, comfort.flashMaxRate = input.calm, input.flashMaxRate
		if show ~= nil then
			VenueStep.begin(show.stepper, input.track, input.pos, input.length, input.jumped, input.forced)
		end
		drive.heads(input)
		local frame = if show ~= nil then VenueStep.frame(show.stepper) else nil
		drive.step(frame, input, dt)
		if input.writesBus then
			RoomBus.write(roomBus, frame, input.level, input.lease)
		end
		drive.render(frame, input, dt)
	end
end

function RigSession.start(deps: Deps, make: (parts: Parts) -> Drive): Session
	local venue, show = deps.venue, deps.show
	RigFamilies.check(deps.venueId, venue.Show, deps.coverage, deps.warn)
	local scope = Scope.new()
	local roomBus = RoomBus.new({
		show = {
			Families = RigFamilies.present(venue.Show.Families, deps.coverage),
			Arch = venue.Show.Arch,
		},
		fixtures = if show ~= nil then show.fixtures else nil,
		warn = deps.warn,
	}, deps.bus)
	if show ~= nil then
		local session = show.session
		VenueShows.set(deps.venueId, session)
		scope:add(function()
			VenueShows.clear(deps.venueId, session)
			show.stop()
		end)
	end
	local drive = make({ scope = scope, roomBus = roomBus })
	local render = Kit.ClientGate.Render
	local step = render.SessionStep .. deps.venueId
	RunService:BindToRenderStep(
		step,
		Enum.RenderPriority.Camera.Value + render.SessionAfter,
		frameHandler(show, roomBus, drive, deps.sight)
	)
	scope:add(function()
		RunService:UnbindFromRenderStep(step)
	end)
	return { scope = scope, release = drive.release }
end

function RigSession.idle(): Session
	return { scope = Scope.new(), release = function() end }
end

function RigSession.stop(session: Session)
	session.scope:clean()
	session.release()
end

return table.freeze(RigSession)
