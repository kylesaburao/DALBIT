--!strict
-- The ECLIPSE DJs' lines (ClubLife): each goes through the house's staff speech (ClubLifeDeps.staffSpeech(), the house
-- life's StaffSpeech.say), which picks the line from its action (StaffSpeech.ACTION) and holds the rate limit. Without
-- the staff speech the line is skipped, warned once (ClubLifeNames.Warn.StaffSpeech, booked in S.warned).
--
--   ClubLifeSpeech.hype(npc) -> boolean    -- a hype DJ's line at its drop move (StaffSpeech.ACTION.DjHype)
--   ClubLifeSpeech.setEnd(npc) -> boolean  -- a DJ's line as its set ends, leaving the deck (StaffSpeech.ACTION.DjSetEnd)
--   Each returns whether the line was said.
-- Owns no state. Mirror of studio/club/ClubLifeSpeech.luau in the project folder.
local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local S = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")

local ClubLifeSpeech = {}

-- the staff speech, or nil (warned once) when the club has none
local function speech(): typeof(D.staffSpeech())
	local found = D.staffSpeech()
	if found == nil and Rules.firstTime(S.warned, N.Warn.StaffSpeech) then
		warn("ClubLifeSpeech: no staff speech in ServerScriptService.DalbitNpcs, so the DJs' lines are skipped")
	end
	return found
end

function ClubLifeSpeech.hype(npc: S.Npc): boolean
	local found = speech()
	if found == nil then
		return false
	end
	return found.say(npc.model, found.ACTION.DjHype)
end

function ClubLifeSpeech.setEnd(npc: S.Npc): boolean
	local found = speech()
	if found == nil then
		return false
	end
	return found.say(npc.model, found.ACTION.DjSetEnd)
end

return table.freeze(ClubLifeSpeech)
