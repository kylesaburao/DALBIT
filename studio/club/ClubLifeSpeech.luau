--!strict
-- A venue's DJs' lines (ClubLife): each goes through the house's staff speech (ClubLifeDeps.staffSpeech(S.speech), the
-- house life's StaffSpeech.say), which picks the line from its action (StaffSpeech.ACTION) and holds the rate limit. Without
-- the staff speech the line is skipped, warned once (ClubLifeNames.Warn.StaffSpeech, booked in S.warned).
--
--   ClubLifeSpeech.hype(S, npc) -> boolean    -- a hype DJ's line at its drop move (StaffSpeech.ACTION.DjHype)
--   ClubLifeSpeech.setEnd(S, npc) -> boolean  -- a DJ's line as its set ends, leaving the deck (StaffSpeech.ACTION.DjSetEnd)
--   Each returns whether the line was said. S is the venue's state (ClubLifeState), as in every ClubLife module.
-- Owns no state. Mirror of studio/club/ClubLifeSpeech.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")

type S = State.State

local ClubLifeSpeech = {}

-- the staff speech, or nil (warned once) when the club has none
local function speech(S: S): D.StaffSpeech?
	local found = D.staffSpeech(S.speech)
	if found == nil and Rules.firstTime(S.warned, N.Warn.StaffSpeech) then
		warn("ClubLifeSpeech: no staff speech in ServerScriptService.DalbitNpcs, so the DJs' lines are skipped")
	end
	return found
end

function ClubLifeSpeech.hype(S: S, npc: State.Npc): boolean
	local found = speech(S)
	if found == nil then
		return false
	end
	return found.say(npc.model, found.ACTION.DjHype)
end

function ClubLifeSpeech.setEnd(S: S, npc: State.Npc): boolean
	local found = speech(S)
	if found == nil then
		return false
	end
	return found.say(npc.model, found.ACTION.DjSetEnd)
end

return table.freeze(ClubLifeSpeech)
