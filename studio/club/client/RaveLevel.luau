--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the rave's level and who drives the rig at it.
--   RaveLevel.level(track, hard, event, cue, calm, forced)
--                               -- Normal, Club, Rave or Event: Normal under a cue other than Music or with reduce
--                               -- motion on, Event while the event mode is on, Rave for a hard track or while forced
--                               -- (the staff's LASER SWEEP, ClubLightsNames.Player.Sweep), else Club
--   RaveLevel.scope(level, P)   -- what RaveRig asks ClubRig for at a level: nothing at Normal, the loop alone at Club
--                               -- (P.OwnLoop), the loop and the lasers with the beat flashes at Rave and Event (P.OwnAll)
--   RaveLevel.drive(scope, answer, asked, hookWait, P)
--                               -- how to write, given what ClubRig answered (RaveNames.DRIVE): "none" (nothing asked,
--                               -- or the loop asked of a ClubRig without the hook: ClubRig's show), "wait" (asked, no
--                               -- answer yet), "own" (ClubRig answers the scope) or "over" (the lasers and loop asked,
--                               -- no answer after hookWait seconds: a ClubRig without the hook; write after it)
-- ClubRave re-exports all three. Pure: values in, a name out.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveLevel. Mirror of studio/club/client/RaveLevel.luau in the project
-- folder.
local N = require("./RaveNames")
local RaveParams = require("./RaveParams")

type Params = RaveParams.Params

local RaveLevel = {}

function RaveLevel.level(
	track: string?,
	hard: { [string]: boolean },
	event: boolean,
	cue: string?,
	calm: boolean,
	forced: boolean?
): string
	if (cue ~= nil and cue ~= N.MUSIC) or calm then
		return N.NORMAL
	elseif event then
		return N.EVENT
	elseif forced == true or (track ~= nil and hard[track]) then
		return N.RAVE
	end
	return N.CLUB
end

function RaveLevel.scope(level: string, P: Params): string?
	if level == N.NORMAL then
		return nil
	elseif level == N.CLUB then
		return P.OwnLoop
	end
	return P.OwnAll
end

-- answer is ClubRig's answer attribute as read, of any kind: only compared with the scope
function RaveLevel.drive(scope: string?, answer: unknown, asked: number, hookWait: number, P: Params): string
	if scope == nil then
		return N.DRIVE.NONE
	elseif answer == scope then
		return N.DRIVE.OWN
	elseif asked >= hookWait then
		return if scope == P.OwnAll then N.DRIVE.OVER else N.DRIVE.NONE
	end
	return N.DRIVE.WAIT
end

return table.freeze(RaveLevel)
