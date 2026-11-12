--!strict
-- A show venue's crowd and DJs other than ECLIPSE's (brief 42 answer 39 item 8: the stadium), on the server: thin
-- glue over VenueRun, VenueCrowd and VenueDjs, every Roblox call in the adapters here. ClubLifeVenues starts one per
-- Kit.ShowVenues entry with crowd data that is not the default venue.
--
--   VenueStage.start(owner, entry) -> Handle?
--       -- Handle.hold(on, source?, spot?): the house hold while a player holds the decks (brief 61 item 181): the DJs'
--       -- runner.hold(on, spot) (VenueDjs), no hype line said while on, and the music on air source's (VenueDance.onAir;
--       -- on with none warned, the zone player's). nil when the stage can't be made
--       -- the venue's runners for the ClubLife Script owner, each stopped (its bodies removed) when owner goes:
--       --   the venue (ClubLifeVenue.new: its names, zone player and lists);
--       --   its geometry (entry.Geometry: the module Plan in ServerStorage.DalbitContext, the table at Path in it,
--       --   every z raised by the number at Base when the entry names one; VenueRun.geometry), in the plan's own shape
--       --   when the entry names Gates (the path to the plan's gate records: VenueGeometry.fromPlan);
--       --   its looks (entry.Crowd.Looks, VenueLooks.list: the crowd list for the dancers, the DJ list for the cast);
--       --   the crowd (Crowd.Runner on): a VenueCrowd runner on the geometry's Floor (VenueRun.crowd's spots), through its
--       --   Entrances and Exits, at the venue's crowd level (VenueSignals.level), its bodies in Workspace.<Names.Crowd>,
--       --   each built on a thread of its own so the venue's tick never waits on a build (VenueBuilds), walked on the
--       --   navmesh (NpcWalk; through the stadium's sliding doors, held open for the pass: StadiumDoorPass) and dancing
--       --   through the venue's controller from its arrival (VenueDance):
--       --   its moves by ClubDance's draw at the music's tempo and on its beat, a new one every Kit.ClubLife.MoveChange,
--       --   moments, pairs and glowsticks at ECLIPSE's shares, its sticks gone as it walks out; its drift over the floor's
--       --   spots (VenueFloor, up to Crowd.DriftRoom spots a dancer), pushed off its spot it walks back, all on ECLIPSE's one
--       --   rule (DanceStint); on a peak some throw their sticks (ClubCrowdThrow), on ClubThrow's one floor;
--       --   the DJs (Djs.Runner on, Rotation.Kind Kit.ShowVenueRotation.Set): the cast named by Djs.Cast in the
--       --   DJ list (VenueRun.cast; a name not found is warned and left out), a VenueDjs runner at the geometry's
--       --   Sets, its walks between them on NpcWalk round the lane VenueGeometry.walk gives (Djs.Lane and Step, or the
--       --   two derived from the geometry by Djs.LaneShare and StepShare), its drop move Djs.DropMove; its track changes
--       --   are the zone player's Track (ClubLifeMusic.playerOf) and its drops the peaks of the venue's shared beat;
--       --   each DJ's DjRole attribute while it stands, none on a walk or a swap (ClubLifeDj.setRole's attribute): the
--       --   DJ playing's DjPrimary, for the clients' hands-up (DjHandsUp) and gear (DjGear), any other's DjHype;
--       --   the DJ playing's DjSlot for DjGear: DjDeck at the stand it stands at (its deck), DjWalking on a walk; any
--       --   other DJ has no slot, so no gear acts. The role passes at each track (VenueDjs' role): the DJ taking it
--       --   plays one of Kit.ClubLife.DjLoops, the DJ leaving it one of its Dances, each set going as it stands;
--       --   the stage on the venue's Configuration for the DJ front lights (VenueDjs' stage): Kit.ShowVenueAttr's DjStand
--       --   (the stand playing) then DjSet (the set's plan number), set on a change (warned with no Configuration);
--       --   the mix's state on the venue's Configuration for DjGear, on the music tick: DjOnAir and DjMixEnd (DjMix over
--       --   its own cue clock and ClubLifeMusic.swapAt, as ClubLifeMusic's drop tick does for ECLIPSE; with no
--       --   Configuration, warned, no mix state, so the headliner's mix never reads a player);
--       --   each DJ's act, once it is in: a looped Action track kept on its body (the DJ playing one of Kit.ClubLife.DjLoops,
--       --   any other one of its Dances, each keyed by the venue and the DJ's spawn), its draw this module's, its speed and
--       --   beat lock its own controller's, on ShowBeatDjs (VenueDance.enlist and perform), cleared for a walk and started again on arrival; the
--       --   drop move plays once at Action2 over it at the track's rate, from the drop's beat plus ClubDance.lag
--       --   (VenueDance.dropMove), its one track kept on the body, the DJ saying its hype line as the move starts
--       --   (ClubLifeSpeech.hype, booked on the stage's speech and warned). A body's tracks stop
--       --   when the runner removes it, and a newer move (a later walk, a place) or a removal ends its walk under way.
--       --   A DJ's hype moves differ while Dances has enough (DjRoster.pickMove); a walk skips a point the body stands on,
--       --   a leg of a walk between the sets that fails sets the body on its end (warned once) and goes on, and every walk
--       --   ends with the body set on its last point (Kit.ClubLife.SpotReach says when it stops walking, not where it
--       --   stands, so a move shorter than the reach, the hold's step back, lands too);
--       --   the swaps (brief 46 item 25, VenueDjs' o.swap): the route from the plan's Below (DjSwapRoute, warned once with
--       --   no swaps when it can't be made), the green room's door leaf found once by its Hinge attribute at the gate row
--       --   and held open through HoldOpen for a pass (warned once and walked unheld when not found), the seconds left the
--       --   zone player's NextStart less now; a swapping DJ's body is moved each frame along the route (DjSwapWalk), anchored
--       --   and upright, its root its hip height over the plan's feet, facing along the leg, its gait the walk track at the
--       --   speed's rate with no act over it;
--       --   its one controller and its one music tick, running with the crowd or the DJs alone (VenueDance.start; the
--       --   tick starts once the runners have subscribed, as spawning their bodies yields, so no track signal is lost);
--       -- Each missing part (no venue names, no geometry or plan module, no look module or list, no DJ values) is warned
--       -- once and runs nothing of what needs it
-- Warnings go through one ClubWarn warner per venue (each reason and detail once). Plan points are Kit.world's (x
-- east, y north, z the height). No module state: each venue's lives in its start call.
-- The parts, composed here: VenueStageParts (the Stage record, the entry types, the reasons and shared helpers),
-- VenueStageSetup (the venue, geometry, folder and controller), VenueStageCrowd (the crowd), VenueStageDjs (the DJ
-- runner and its adapters), VenueStageDjActs (the DJ bodies' acts and roles), VenueStageSwaps (the swaps) and
-- VenueStageMix (the mix state).
-- Mirror of studio/club/VenueStage.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local Parts = require("./VenueStageParts")
local StageCrowd = require("./VenueStageCrowd")
local StageDjs = require("./VenueStageDjs")
local StageSetup = require("./VenueStageSetup")
local VenueConfig = require("./VenueConfig")
local VenueDance = require("./VenueDance")
local VenueDjs = require("./VenueDjs")
local VenueLooks = require("./VenueLooks")

local ClubWarn = D.ClubWarn
local MODULE = "VenueStage"
local REASON = Parts.REASON

type Stage = Parts.Stage

export type Entry = Parts.Entry
export type Handle = { hold: (on: boolean, source: VenueDance.OnAirSource?, spot: VenueDjs.HoldSpot?) -> () }

local VenueStage = {}

function VenueStage.start(owner: Script, entry: Entry): Handle?
	local warner = ClubWarn.new(MODULE .. " " .. entry.Id, warn)
	local st = StageSetup.stageOf(owner, entry, warner)
	if st == nil then
		return nil
	end
	local stage: Stage = st
	local handle: Handle = {
		hold = function(on: boolean, source: VenueDance.OnAirSource?, spot: VenueDjs.HoldSpot?)
			if on and source == nil then
				stage.warn(REASON.NoAir, entry.Id)
			end
			stage.held = on
			if stage.djs ~= nil then
				stage.djs.hold(on, spot)
			end
			stage.dance.onAir(if on then source else nil)
		end,
	}
	local stopConfig, config = VenueConfig.publish(st.venue, st.geometry, D)
	st.config = config
	table.insert(st.stops, stopConfig)
	table.insert(
		st.connections,
		owner.Destroying:Connect(function()
			for _, stop in st.stops do
				stop()
			end
			for _, c in st.connections do
				c:Disconnect()
			end
			st.folder:Destroy()
		end)
	)
	local looksName = entry.Crowd.Looks
	if looksName == nil then
		warner(REASON.NoLooks, entry.Id)
		return handle
	end
	local folder = owner.Parent :: Instance
	if entry.Crowd.Runner == true then
		local looks = VenueLooks.list(folder, looksName, N.LookList.Crowd, warner)
		if looks ~= nil then
			StageCrowd.start(st, looks)
		end
	end
	local djs = entry.Djs
	if djs == nil then
		warner(REASON.NoDjs, entry.Id)
	elseif djs.Runner == true then
		local looks = VenueLooks.list(folder, looksName, N.LookList.Djs, warner)
		if looks ~= nil then
			StageDjs.start(st, looks, djs)
		end
	end
	table.insert(st.stops, st.dance.music(st.tick))
	return handle
end

return table.freeze(VenueStage)
