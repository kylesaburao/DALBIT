--!strict
-- A show rig's session for a rig with no ClubRig script (brief 42 answers 143 and 144: the Seoul stadium's), on each
-- client: RaveRig's runner starts it in place of RaveRigSession for such a rig, with the same start, idle and stop
-- shape (RaveRigSession.Session). There is no bus and no ClubRig handshake: the venue's show session alone drives the
-- rig, rendered by StadiumRig.
--   VenueRigSession.start(deps) -> RaveRigSession.Session
--     deps.rig      the rig model (tagged VenueNames.Tag.Rig; its fixture models stream in with it)
--     deps.venueId  the rig's venue id (a Kit.ShowVenues key); deps.venue its entry
--     deps.show     the venue's show session (RaveRigVenue.start's handle: its manifest, session, stepper and comfort)
--     deps.track    the music player's attribute naming the playing Kit.Sound.Assets key (SoundNames.Attr.Track)
--     deps.warn     Roblox's warn
--     The session is the venue's VenueShows entry while it runs (set at start, cleared at stop). The music is the
--     venue's placed player: the AudioPlayer tagged Kit.Sound.PlacedTag whose Kit.Sound.PlacedZoneAttribute is the
--     venue's Zone (the tagged ones present and those added; dropped when untagged). Each RenderStepped frame: the
--     comfort record (deps.show.comfort) takes the local player's reduce motion (Kit.House.ReduceMotion) and the
--     venue's Show.Flash.MaxRate; the frame's input is set (VenueStep.begin: the player's track, its TimePosition and
--     TimeLength, whether it jumped by VenueStep.jumped at the venue's Rave.NominalBeat, the venue having no beat
--     clock, and no forced scene); the session steps once (VenueStep.frame) and StadiumRig renders it. With no music
--     player the rig rests dark, warned once. Values: the heads' light Kit.Light.ClubHead's Brightness and Color (the
--     venue's own colour), its beams' Kit.Detail.BEAM_T and BEAM_GLOW_T; the lasers' the venue's Show.RoomClub
--     (LaserT, LaserBrightness, LaserWidth) in Kit.LightColorLed; every level in Kit.Detail.BEAM_FADE_STEPS steps.
--     With no show session (deps.show nil: the venue's heads off or its manifest missing) it warns and runs nothing
--     (RaveRigSession.idle)
--   RaveRigSession.stop(session) stops it: its connections off (its Scope cleaned) and the rig back as built
--     (StadiumRig.rest)
-- State: each session's own; the module holds none. Nothing it sets replicates. ModuleScript at
-- ReplicatedStorage.DalbitClub.VenueRigSession. Mirror of studio/club/client/VenueRigSession.luau.
-- Test: python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render.luau (its header has the sources).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local RaveRigSession = require("./RaveRigSession")
local RaveRigVenue = require("./RaveRigVenue")
local StadiumHeads = require("./StadiumHeads")
local StadiumLasers = require("./StadiumLasers")
local StadiumRig = require("./StadiumRig")
local VenueShows = require("./VenueShows")
local VenueStep = require("./VenueStep")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local MODULE = "VenueRigSession"

type Session = RaveRigSession.Session
type Venue = RaveRigSession.Venue
export type Deps = {
	rig: Model,
	venueId: string,
	venue: Venue,
	show: RaveRigVenue.Handle?,
	track: string,
	warn: (message: string) -> (),
}

local VenueRigSession = {}

-- the heads' and the lasers' values (the header's)
local function values(venue: Venue): (StadiumHeads.Values, StadiumLasers.Values)
	local head, D, room = Kit.Light.ClubHead, Kit.Detail, venue.Show.RoomClub
	local c: Color3 = head.Color
	return {
		brightness = head.Brightness,
		coreT = D.BEAM_T,
		glowT = D.BEAM_GLOW_T,
		venue = { x = c.R, y = c.G, z = c.B },
		steps = D.BEAM_FADE_STEPS,
	}, {
		laserT = room.LaserT,
		brightness = room.LaserBrightness,
		width = room.LaserWidth,
		colour = Kit.LightColorLed,
		steps = D.BEAM_FADE_STEPS,
	}
end

-- the venue's placed music player, kept current as players are tagged and untagged: a reader of it
local function musicOf(scope: Scope.Scope, zone: string): () -> AudioPlayer?
	local music: AudioPlayer? = nil
	local function take(inst: Instance)
		if inst:IsA("AudioPlayer") and inst:GetAttribute(Kit.Sound.PlacedZoneAttribute) == zone then
			music = inst
		end
	end
	for _, inst in CollectionService:GetTagged(Kit.Sound.PlacedTag) do
		take(inst)
	end
	scope:add(CollectionService:GetInstanceAddedSignal(Kit.Sound.PlacedTag):Connect(take))
	scope:add(CollectionService:GetInstanceRemovedSignal(Kit.Sound.PlacedTag):Connect(function(inst: Instance)
		if inst == music then
			music = nil
		end
	end))
	return function(): AudioPlayer?
		local m = music
		return if m ~= nil and m.Parent ~= nil then m else nil
	end
end

-- the frame handler over the rig, the show and the music
local function renderer(deps: Deps, show: RaveRigVenue.Handle, rig: StadiumRig.Rig, music: () -> AudioPlayer?)
	local player = Players.LocalPlayer
	local venue, comfort, stepper = deps.venue, show.comfort, show.stepper
	local lastPos: number? = nil
	local lit, warned = false, false
	return function(dt: number)
		local m = music()
		if m == nil then
			if lit then
				lit = false
				StadiumRig.rest(rig)
			end
			if not warned then
				warned = true
				deps.warn(
					MODULE
						.. " ("
						.. deps.venueId
						.. "): no music player for zone "
						.. venue.Zone
						.. "; the rig rests dark"
				)
			end
			lastPos = nil
			return
		end
		local value = m:GetAttribute(deps.track)
		local pos = m.TimePosition
		local jumped = VenueStep.jumped(pos, lastPos, dt, m.PlaybackSpeed, venue.Rave.NominalBeat)
		lastPos = pos
		comfort.reduceMotion = player ~= nil and player:GetAttribute(Kit.House.ReduceMotion) == true
		comfort.flashMaxRate = venue.Show.Flash.MaxRate
		VenueStep.begin(stepper, if type(value) == "string" then value else nil, pos, m.TimeLength, jumped, nil)
		StadiumRig.render(rig, VenueStep.frame(stepper), dt)
		lit = true
	end
end

function VenueRigSession.start(deps: Deps): Session
	local show = deps.show
	if show == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): the venue runs no show session; its rig stays as built")
		return RaveRigSession.idle()
	end
	local scope = Scope.new()
	local heads, lasers = values(deps.venue)
	local rig = StadiumRig.new(deps.rig, { manifest = show.manifest, heads = heads, lasers = lasers, warn = deps.warn })
	StadiumRig.watch(rig, scope)
	local session = show.session
	VenueShows.set(deps.venueId, session)
	scope:add(function()
		VenueShows.clear(deps.venueId, session)
		show.stop()
	end)
	local music = musicOf(scope, deps.venue.Zone)
	scope:add(RunService.RenderStepped:Connect(renderer(deps, show, rig, music)))
	return {
		scope = scope,
		release = function()
			StadiumRig.rest(rig)
		end,
	}
end

return table.freeze(VenueRigSession)
