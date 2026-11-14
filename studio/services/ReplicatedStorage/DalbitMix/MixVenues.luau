--!strict
-- MixVenues: the venues a player DJ can play, one typed entry each (brief 61 items 140 and 146 to 148; docs/detail-notes/61/
-- venue-dj-prep.md section 2.3). Pure Luau, no Roblox API: Kit's values come in, and each booth is derived from plan data at run
-- time, never written here. The hall's entry names today's constants (MixNames, MixLineNames, MixAudioRules, MixConfig), so the hall
-- is unchanged; HANMADANG's and ECLIPSE's entries are on. All three seat their DJs through the one DJ chip (WorkConfig's line
-- chip, HallDj; the DJ line is the only way to DJ at any of them): the hall's first DJ retires the chip's NPC DJ (retiresNpc),
-- HANMADANG's and ECLIPSE's DJs book beside it, apart (their NPC DJs stay: on stage, or Hina stepping aside in the booth); their
-- decks publish the show deck their lights follow (showDeck) and their seat ends carry the player back to the JOIN point
-- (Booth.exit). A CLEAN HYPEs only at a venue with hype: the hall; HANMADANG and ECLIPSE have none, by design. A HYPE
-- (DeckHooks.hype through Decks) sets SoundSync's HypeAttribute for the deck's zone, which the clients in earshot play as
-- the crowd's cheer (DecksCheer).
--   MixVenues.build(kit) -> { Entry }   the entries in precedence order (the hall, HANMADANG, then ECLIPSE): presence takes the
--       first enabled venue whose test holds. kit: Kit's Y0, ShowVenues (the stadium's zone, show id and plan name come from
--       Kit.ShowVenues.hanmadang) and ClubLife (the club's zone, Kit.ClubLife.SoundZone, and its booth, Kit.ClubLife.B2B)
--   MixVenues.find(entries, id) -> Entry?     the entry of that id
--   MixVenues.enabled(entries) -> { Entry }   the enabled entries, in order
--   MixVenues.closedPoll(entry, setClosed) -> () -> ()   the poll of the entry's closed feed (Entry.closed, nil: open always):
--       each call reads the feed once and calls setClosed(closed) only when the answer changed from the last one (the line
--       starts open, so a feed true at the first poll pauses it); the poll's last answer is its own, one per poll
--   MixVenues.crowd(entry, fire) -> (rating) -> ()   the venue's crowd seam: fire(rating, entry.zone), for every venue (a crowd
--       listener reacts only to its own zone)
--   MixVenues.hallBooth(plan, gap) -> Booth   the hall's booth: Plan.DJ_SPOT, DJ_FRONT and Z_MAIN as the stand (MixLineSpot.stand),
--       the JOIN prompt MixLineSpot.prompt(plan, gap) (gap: MixLineConfig.Prompt.FrontGap); no side (a guest stands
--       MixConfig.B2b.GuestOffsetStuds aside), no exit (nobody is carried when a seat ends) and no deck prompt (the JOIN point
--       reaches the stand across the console)
--   MixVenues.stageBooth(plan, show, y0) -> Booth?   the stadium's booth from its show plan (SeoulShowPlan, the clients' copy of
--       SeoulPlan.Production; Kit.ShowVenues.hanmadang.Plan names it): the stand at the middle of Stage.Set's stands
--       Stage.Stands (Set01's stands 2 and 3), facing the set's Facing (degrees counter-clockwise from plan +x); the JOIN prompt
--       on the floor (Spots.Floor) on the line from the floor's Centre through that stand, Stage.JoinGapStuds out from the
--       floor's InnerR, at a standing avatar's middle (plan.AVATAR_H / 2); a back to back guest's side the distance from the
--       middle to either stand (so a guest stands on the one of Stage.Stands' stands on their deck's side, MixLineSpot's Left
--       for deck A and Right for deck B); the exit on the floor at the JOIN point, facing the stand; the deck prompt at the
--       stand, a standing avatar's middle above its floor, since the JOIN point is out of a DJ's reach from the stage. The
--       show plan's z is raised by its Root.z, less y0 (Kit.Y0), so Kit.world maps every point. nil when the plan has no such
--       set or stand
--   MixVenues.clubBooth(plan, b2b) -> Booth   the club's booth from Kit.ClubLife.B2B: the stand at its Deck (the primary DJ's
--       spot) on the DJ plinth (plan.Z_LOWER + plan.DJ_PLINTH, as ClubLife stands its DJs), facing its Facing (toward the pit);
--       the JOIN prompt on the lower floor in front of the console (plan.DJ_CLUB), MixLineConfig.Prompt.FrontGap out from its
--       pit-facing edge on the deck's line (the hall's prompt rule, MixLineSpot.prompt), at a standing avatar's middle
--       (plan.AVATAR_H / 2); a back to back guest's side the distance from Deck to B2B.Wait's first spot (the south one, deck
--       A's end by Kit.ClubLife.Gear.Players: facing the pit, the DJ's left, MixLineSpot's Left), so a guest stands on the
--       waiting spot of their deck's side; the exit on the lower floor at the JOIN point, facing the stand (no path reaches
--       the booth, DECISIONS 5q-b4-8, so a seat end carries the player off it); no deck prompt
--   MixVenues.Stage   the stadium's booth values: Set (the DJ set the player plays at), Stands (the two stands the player stands
--       between), NpcStepBackStuds (how far the NPC DJs at those stands step back while a player holds the decks),
--       JoinGapStuds (the JOIN point's distance onto the floor from its InnerR)
-- Every booth point is in Kit.world's plan frame (x east, y north, z up): Kit.world maps it to the world.
-- Types: Entry, Names, Booth, Point3, HallPlan, ClubPlan, VenuePlan, ShowPlan, ClubB2b, KitView, Show. ModuleScript at ReplicatedStorage.DalbitMix.MixVenues.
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
-- stand's floor), the JOIN prompt's point, a back to back guest's side offset in studs (nil: MixConfig.B2b.GuestOffsetStuds),
-- where a player whose seat ended is carried (nil: nobody is moved) and the point of the same prompt's second part at the decks
-- (nil: the JOIN point's is the venue's only one)
export type Booth = {
	stand: MixLineSpot.StandPlan,
	prompt: Point3,
	side: number?,
	exit: MixLineSpot.Stand?,
	deckPrompt: Point3?,
}
export type HallPlan = MixLineSpot.PlanLike & MixLineSpot.StandPlan
-- the club booth's plan values: the club console (DJ_CLUB, a plan rect x0, y0, x1, y1), the lower floor's height (Z_LOWER),
-- the DJ plinth's rise above it (DJ_PLINTH) and a standing avatar's height (AVATAR_H)
export type ClubPlan = { DJ_CLUB: { number }, Z_LOWER: number, DJ_PLINTH: number, AVATAR_H: number }
-- the plan an entry's booth reads (the runtime passes Plan)
export type VenuePlan = HallPlan & ClubPlan
-- Kit.ClubLife.B2B's booth values: Deck (the primary DJ's plan spot), Facing (the way the booth faces, a plan unit vector along
-- x toward the pit) and Wait (the waiting spots either side of Deck: 1 south, 2 north)
export type ClubB2b = { Deck: { number }, Facing: { number }, Wait: { { number } } }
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
	booth: (plan: VenuePlan, show: ShowPlan?) -> Booth?,
	retiresNpc: boolean, -- the first DJ of a turn retires the line chip's NPC DJ (the hall's); false: every DJ books beside it
	showDeck: boolean, -- the decks publish MixVenueNames.Attr's ShowDeck and ShowAt (MixShowDeck) for the venue's show
	djWord: string?, -- the shift's word shown as a seat ends (MixVenueNames.DjWord); nil: the chip's own word
	panelTitle: string, -- the DECKS panel's title (the hall's MixNames.Words.PanelTitle, else MixVenueNames.PanelTitle's)
	hype: boolean, -- a CLEAN on its decks HYPEs (DeckHooks.hype, the line chip's deck zone's); false: a CLEAN raises no HYPE (no cheer)
	-- whether the venue is closed now (its event night, which pauses its DJ line: MixLineRules.setClosed); nil in every entry
	-- build makes, so a client's copy never has one: the server fills it on its own copy (Mix.server); nil: open always
	closed: (() -> boolean)?,
}
type ShowVenue = { Id: string, Zone: string, Plan: string }
type ClubLife = { SoundZone: string, B2B: ClubB2b }
export type KitView = { Y0: number, ShowVenues: { hanmadang: ShowVenue }, ClubLife: ClubLife }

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
		deckPrompt = nil,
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
	local standZ = (a.z + b.z) / 2 + raise
	return {
		stand = {
			DJ_SPOT = { x, y },
			DJ_FRONT = { x + math.cos(facing), y + math.sin(facing) },
			Z_MAIN = standZ,
		},
		prompt = { joinX, joinY, floorZ + plan.AVATAR_H / 2 },
		side = math.sqrt(hx * hx + hy * hy),
		exit = { at = { joinX, joinY, floorZ }, face = { x, y, floorZ } },
		deckPrompt = { x, y, standZ + plan.AVATAR_H / 2 },
	}
end

function MixVenues.clubBooth(plan: ClubPlan, b2b: ClubB2b): Booth
	local x, y = b2b.Deck[1], b2b.Deck[2]
	local fx, fy = b2b.Facing[1], b2b.Facing[2]
	local console = plan.DJ_CLUB
	-- the booth faces along x (Kit.ClubLife.B2B.Facing), so the console's pit-facing edge is its x side toward the pit
	local edgeX = if fx < 0 then console[1] else console[3]
	local joinX, joinY = edgeX + fx * MixLineConfig.Prompt.FrontGap, y
	local floorZ = plan.Z_LOWER
	local wait = b2b.Wait[1]
	local wx, wy = wait[1] - x, wait[2] - y
	return {
		stand = { DJ_SPOT = { x, y }, DJ_FRONT = { x + fx, y + fy }, Z_MAIN = floorZ + plan.DJ_PLINTH },
		prompt = { joinX, joinY, floorZ + plan.AVATAR_H / 2 },
		side = math.sqrt(wx * wx + wy * wy),
		exit = { at = { joinX, joinY, floorZ }, face = { x, y, floorZ } },
		deckPrompt = nil,
	}
end

function MixVenues.build(kit: KitView): { Entry }
	local stadium = kit.ShowVenues.hanmadang
	local club = kit.ClubLife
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
		closed = nil,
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
		closed = nil,
	}
	local eclipse: Entry = {
		id = Id.Eclipse,
		enabled = true,
		zone = club.SoundZone,
		word = Word.Eclipse,
		names = {
			state = MixVenueNames.Eclipse.State,
			line = MixVenueNames.Eclipse.Line,
			audio = MixVenueNames.Eclipse.Audio,
			console = MixVenueNames.Eclipse.Console,
			request = nil,
			rated = nil,
		},
		analysis = Analysis.Show,
		presence = Presence.Room,
		show = nil,
		booth = function(plan: VenuePlan, _show: ShowPlan?): Booth?
			return MixVenues.clubBooth(plan, club.B2B)
		end,
		retiresNpc = false,
		showDeck = true,
		djWord = MixVenueNames.DjWord.Eclipse,
		panelTitle = MixVenueNames.PanelTitle.Eclipse,
		hype = false,
		closed = nil,
	}
	return { hall, hanmadang, eclipse }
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

function MixVenues.closedPoll(entry: Entry, setClosed: (closed: boolean) -> ()): () -> ()
	local was = false
	return function()
		local feed = entry.closed
		local closed = feed ~= nil and feed()
		if closed ~= was then
			was = closed
			setClosed(closed)
		end
	end
end

function MixVenues.crowd(entry: Entry, fire: (rating: string, zone: string) -> ()): (rating: string) -> ()
	local zone = entry.zone
	return function(rating: string)
		fire(rating, zone)
	end
end

return table.freeze(MixVenues)
