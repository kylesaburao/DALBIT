--!strict
-- MixVenues: the venues a player DJ can play, one typed entry each (brief 61 items 140 and 146 to 148; docs/detail-notes/61/
-- venue-dj-prep.md section 2.3). Pure Luau, no Roblox API: Kit's values come in, and each booth is derived from plan data at run
-- time, never written here. The hall's entry names today's constants (MixNames, MixLineNames, MixAudioRules, MixConfig), so the hall
-- is unchanged; HANMADANG's entry is on. Both seat their DJs through the one DJ chip (WorkConfig's line chip, HallDj): the hall's
-- first DJ retires the chip's NPC DJ (retiresNpc), HANMADANG's DJs book beside it (its NPC DJs stay on stage); HANMADANG's decks
-- publish the show deck its lights follow (showDeck) and its seat ends carry the player back to the floor (Booth.exit). A CLEAN
-- HYPEs (the deck's camera shake, DeckHooks.hype) only at a venue with hype: the hall; HANMADANG has none, by design.
--   MixVenues.build(kit) -> { Entry }   the entries in precedence order (the hall, then HANMADANG): presence takes the first
--       enabled venue whose test holds. kit: Kit's Y0 and ShowVenues (the stadium's zone, show id and plan name come from
--       Kit.ShowVenues.hanmadang)
--   MixVenues.find(entries, id) -> Entry?     the entry of that id
--   MixVenues.enabled(entries) -> { Entry }   the enabled entries, in order
--   MixVenues.hallBooth(plan, gap) -> Booth   the hall's booth: Plan.DJ_SPOT, DJ_FRONT and Z_MAIN as the stand (MixLineSpot.stand),
--       the JOIN prompt MixLineSpot.prompt(plan, gap) (gap: MixLineConfig.Prompt.FrontGap); no side (a guest stands
--       MixConfig.B2b.GuestOffsetStuds aside) and no exit (nobody is carried when a seat ends)
--   MixVenues.stageBooth(plan, show, y0) -> Booth?   the stadium's booth from its show plan (SeoulShowPlan, the clients' copy of
--       SeoulPlan.Production; Kit.ShowVenues.hanmadang.Plan names it): the stand at the middle of Stage.Set's stands
--       Stage.Stands (Set01's stands 2 and 3), facing the set's Facing (degrees counter-clockwise from plan +x); the JOIN prompt
--       on the floor (Spots.Floor) on the line from the floor's Centre through that stand, Stage.JoinGapStuds out from the
--       floor's InnerR, at a standing avatar's middle (plan.AVATAR_H / 2); a back to back guest's side the distance from the
--       middle to either stand (so a guest stands on the one of Stage.Stands' stands on their deck's side, MixLineSpot's Left
--       for deck A and Right for deck B); the exit on the floor at the JOIN point, facing the stand. The show
--       plan's z is raised by its Root.z, less y0 (Kit.Y0), so Kit.world maps every point. nil when the plan has no such set or
--       stand
--   MixVenues.Stage   the stadium's booth values: Set (the DJ set the player plays at), Stands (the two stands the player stands
--       between), NpcStepBackStuds (how far the NPC DJs at those stands step back while a player holds the decks),
--       JoinGapStuds (the JOIN point's distance onto the floor from its InnerR)
-- Every booth point is in Kit.world's plan frame (x east, y north, z up): Kit.world maps it to the world.
-- Types: Entry, Names, Booth, Point3, HallPlan, ShowPlan, KitView, Show. ModuleScript at ReplicatedStorage.DalbitMix.MixVenues.
-- Tested by tests/mix_venues.luau.
local MixAudioRules = require("./MixAudioRules")
local MixConfig = require("./MixConfig")
local MixLineConfig = require("./MixLineConfig")
local MixLineNames = require("./MixLineNames")
local MixLineSpot = require("./MixLineSpot")
local MixNames = require("./MixNames")
local MixVenueNames = require("./MixVenueNames")

export type VenueId = MixVenueNames.VenueId
export type Point3 = MixLineSpot.Point3
-- a venue's own instances: the decks' state Configuration, the line's strip Configuration, the client's chain folder, the JOIN
-- prompt's folder; request and rated: the remotes the venue names (the hall's are the shared ones; nil: it uses those)
export type Names = { state: string, line: string, audio: string, console: string, request: string?, rated: string? }
-- where a player DJs: the stand (MixLineSpot.stand's plan: DJ_SPOT the DJ's feet, DJ_FRONT a point they face, Z_MAIN the
-- stand's floor), the JOIN prompt's point, a back to back guest's side offset in studs (nil: MixConfig.B2b.GuestOffsetStuds)
-- and where a player whose seat ended is carried (nil: nobody is moved)
export type Booth = { stand: MixLineSpot.StandPlan, prompt: Point3, side: number?, exit: MixLineSpot.Stand? }
export type HallPlan = MixLineSpot.PlanLike & MixLineSpot.StandPlan
type Xyz = { x: number, y: number, z: number }
type DjSet = { Set: number, Facing: number, Stands: { Xyz } }
export type ShowPlan = {
	Root: { z: number },
	Production: {
		Spots: {
			Sets: { DjSet },
			Floor: { Centre: Xyz, InnerR: number, Z: number },
		},
	},
}
-- a show venue's Kit.ShowVenues id (what VenueAt answers) and its plan module's name
export type Show = { id: string, plan: string }
export type Entry = {
	id: VenueId,
	enabled: boolean,
	zone: string, -- the Kit.Sound.Playlists zone the decks take over
	word: string, -- the screen word
	names: Names,
	analysis: MixVenueNames.AnalysisKind,
	presence: MixVenueNames.PresenceKind,
	show: Show?, -- the show venue presence reads (ShowVenue presence), nil for Room
	booth: (plan: HallPlan, show: ShowPlan?) -> Booth?,
	retiresNpc: boolean, -- the first DJ of a turn retires the line chip's NPC DJ (the hall's); false: every DJ books beside it
	showDeck: boolean, -- the decks publish MixVenueNames.Attr's ShowDeck and ShowAt (MixShowDeck) for the venue's show
	djWord: string?, -- the shift's word shown as a seat ends (MixVenueNames.DjWord); nil: the chip's own word
	panelTitle: string, -- the DECKS panel's title (the hall's MixNames.Words.PanelTitle, else MixVenueNames.PanelTitle's)
	hype: boolean, -- a CLEAN on its decks HYPEs (DeckHooks.hype, the line chip's deck zone's); false: a CLEAN shakes no camera
}
type ShowVenue = { Id: string, Zone: string, Plan: string }
export type KitView = { Y0: number, ShowVenues: { hanmadang: ShowVenue } }

local Id, Word, Presence, Analysis =
	MixVenueNames.Id, MixVenueNames.Word, MixVenueNames.Presence, MixVenueNames.Analysis

local MixVenues = {}

MixVenues.Stage = table.freeze({
	Set = 1, -- Set01, house.stage.dj_set.001: the set the NPC DJs walk the group to while a player holds the decks
	Stands = table.freeze({ 2, 3 }), -- the inner pair: the player stands at their middle, the set's centre
	-- the NPCs at those stands step back this far while held: the player at the middle is about 2.2 from each stand, so an
	-- avatar's reach (about 2 either side) would cross an NPC's
	NpcStepBackStuds = 1.5,
	-- a few steps onto the floor past its inner edge (the podium's), so the JOIN point stands clear of the parapet behind it
	JoinGapStuds = 3,
})

function MixVenues.hallBooth(plan: HallPlan, gap: number): Booth
	return {
		stand = { DJ_SPOT = plan.DJ_SPOT, DJ_FRONT = plan.DJ_FRONT, Z_MAIN = plan.Z_MAIN },
		prompt = MixLineSpot.prompt(plan, gap),
		side = nil,
		exit = nil,
	}
end

function MixVenues.stageBooth(plan: HallPlan, show: ShowPlan, y0: number): Booth?
	local spots = show.Production.Spots
	local set: DjSet? = nil
	for _, candidate in spots.Sets do
		if candidate.Set == MixVenues.Stage.Set then
			set = candidate
		end
	end
	local a = if set ~= nil then set.Stands[MixVenues.Stage.Stands[1]] else nil
	local b = if set ~= nil then set.Stands[MixVenues.Stage.Stands[2]] else nil
	if set == nil or a == nil or b == nil then
		return nil
	end
	local raise = show.Root.z - y0
	local x, y = (a.x + b.x) / 2, (a.y + b.y) / 2
	local facing = math.rad(set.Facing)
	local floor = spots.Floor
	local dx, dy = x - floor.Centre.x, y - floor.Centre.y
	local length = math.sqrt(dx * dx + dy * dy)
	local reach = floor.InnerR + MixVenues.Stage.JoinGapStuds
	local joinX, joinY, floorZ =
		floor.Centre.x + dx / length * reach, floor.Centre.y + dy / length * reach, floor.Z + raise
	local hx, hy = (b.x - a.x) / 2, (b.y - a.y) / 2
	return {
		stand = {
			DJ_SPOT = { x, y },
			DJ_FRONT = { x + math.cos(facing), y + math.sin(facing) },
			Z_MAIN = (a.z + b.z) / 2 + raise,
		},
		prompt = { joinX, joinY, floorZ + plan.AVATAR_H / 2 },
		side = math.sqrt(hx * hx + hy * hy),
		exit = { at = { joinX, joinY, floorZ }, face = { x, y, floorZ } },
	}
end

function MixVenues.build(kit: KitView): { Entry }
	local stadium = kit.ShowVenues.hanmadang
	local hall: Entry = {
		id = Id.Hall,
		enabled = true,
		zone = MixConfig.Audio.HallZone,
		word = Word.Hall,
		names = {
			state = MixNames.State.Name,
			line = MixLineNames.State.Name,
			audio = MixAudioRules.Names.Container,
			console = MixLineNames.Console.Folder,
			request = MixNames.Remote.Request,
			rated = MixNames.Remote.Rated,
		},
		analysis = Analysis.Hall,
		presence = Presence.Room,
		show = nil,
		booth = function(plan: HallPlan, _show: ShowPlan?): Booth?
			return MixVenues.hallBooth(plan, MixLineConfig.Prompt.FrontGap)
		end,
		retiresNpc = true,
		showDeck = false,
		djWord = nil,
		panelTitle = MixNames.Words.PanelTitle,
		hype = true,
	}
	local hanmadang: Entry = {
		id = Id.Hanmadang,
		enabled = true,
		zone = stadium.Zone,
		word = Word.Hanmadang,
		names = {
			state = MixVenueNames.Hanmadang.State,
			line = MixVenueNames.Hanmadang.Line,
			audio = MixVenueNames.Hanmadang.Audio,
			console = MixVenueNames.Hanmadang.Console,
			request = nil,
			rated = nil,
		},
		analysis = Analysis.Show,
		presence = Presence.ShowVenue,
		show = { id = stadium.Id, plan = stadium.Plan },
		booth = function(plan: HallPlan, show: ShowPlan?): Booth?
			return if show ~= nil then MixVenues.stageBooth(plan, show, kit.Y0) else nil
		end,
		retiresNpc = false,
		showDeck = true,
		djWord = MixVenueNames.DjWord.Hanmadang,
		panelTitle = MixVenueNames.PanelTitle.Hanmadang,
		hype = false,
	}
	return { hall, hanmadang }
end

function MixVenues.find(entries: { Entry }, id: string): Entry?
	for _, entry in entries do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

function MixVenues.enabled(entries: { Entry }): { Entry }
	local out: { Entry } = {}
	for _, entry in entries do
		if entry.enabled then
			table.insert(out, entry)
		end
	end
	return out
end

return table.freeze(MixVenues)
