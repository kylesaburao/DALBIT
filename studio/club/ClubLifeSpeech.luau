--!strict
-- A venue's DJs' lines (ClubLife and VenueStage): each goes through the house's staff speech (ClubLifeDeps.staffSpeech(
-- venue.speech), the house life's StaffSpeech.say), which picks the line from its action (StaffSpeech.ACTION) and holds the
-- rate limit. Without the staff speech the line is skipped, warned once (ClubLifeNames.Warn.StaffSpeech, booked in
-- venue.warned).
--
--   ClubLifeSpeech.hype(venue, npc, action?, at?) -> boolean
--                                                 -- a hype DJ's line at its drop move: action's (a StaffSpeech action, a
--                                                 -- Kit.ShowVenues entry's Djs.HypeAction), else StaffSpeech.ACTION.DjHype
--                                                 -- (ECLIPSE's, whose entry names none); at, the drop move's start as a
--                                                 -- server time (StaffSpeech.say's stamp: each client shows the bubble
--                                                 -- when its ListenerClock reaches it), now where nil
--   ClubLifeSpeech.setEnd(venue, npc) -> boolean  -- a DJ's line as its set ends, leaving the deck (StaffSpeech.ACTION.DjSetEnd)
--   Each returns whether the line was said. venue (Venue below) is ECLIPSE's state (ClubLifeState) or a show venue's stage
--   (VenueStage), which both carry those two fields; npc is the DJ's record, whose model speaks.
-- Owns no state. Mirror of studio/club/ClubLifeSpeech.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local Rules = require("./ClubLifeRules")

export type Venue = { speech: D.SpeechLookup, warned: { [string]: boolean } }
export type Npc = { [string]: any }

local ClubLifeSpeech = {}

-- the staff speech, or nil (warned once) when the club has none
local function speech(venue: Venue): D.StaffSpeech?
	local found = D.staffSpeech(venue.speech)
	if found == nil and Rules.firstTime(venue.warned, N.Warn.StaffSpeech) then
		warn("ClubLifeSpeech: no staff speech in ServerScriptService.DalbitNpcs, so the DJs' lines are skipped")
	end
	return found
end

function ClubLifeSpeech.hype(venue: Venue, npc: Npc, action: string?, at: number?): boolean
	local found = speech(venue)
	if found == nil then
		return false
	end
	return found.say(npc.model, if action ~= nil then action else found.ACTION.DjHype, nil, at)
end

function ClubLifeSpeech.setEnd(venue: Venue, npc: Npc): boolean
	local found = speech(venue)
	if found == nil then
		return false
	end
	return found.say(npc.model, found.ACTION.DjSetEnd)
end

return table.freeze(ClubLifeSpeech)
