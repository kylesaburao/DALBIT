--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the rave's level and who drives the rig at it.
--   RaveLevel.showOn(show, switches)
--                               -- whether any show family switch is on: show is Kit.ClubLife.Show, switches the names
--                               -- of its family switches (RaveNames.SHOW_SWITCHES)
--   RaveLevel.level(track, hard, event, cue, calm, forced, shows)
--                               -- Normal, Club, Rave or Event: Normal with reduce motion on, or under a cue other than
--                               -- Music that is not a lease (below); Event while the event mode is on, Rave for a hard
--                               -- track or while forced (the staff's LASER SWEEP, ClubLightsNames.Player.Sweep), else
--                               -- Club
--   RaveLevel.lease(cue, calm, shows)
--                               -- the staff cue run as a scoped override over the level (RaveNames.LEASE), or nil
--   RaveLevel.scope(level, P, lease)
--                               -- what RaveRig asks ClubRig for at a level: nothing at Normal, the loop alone at Club
--                               -- or under the Off lease (P.OwnLoop), the loop and the lasers with the beat flashes at
--                               -- Rave and Event (P.OwnAll)
--   RaveLevel.drive(scope, answer, asked, hookWait, P)
--                               -- how to write, given what ClubRig answered (RaveNames.DRIVE): "none" (nothing asked,
--                               -- or the loop asked of a ClubRig without the hook: ClubRig's show), "wait" (asked, no
--                               -- answer yet), "own" (ClubRig answers the scope) or "over" (the lasers and loop asked,
--                               -- no answer after hookWait seconds: a ClubRig without the hook; write after it)
-- Staff cues as leases (brief 41 item 20): with every show family switch off (shows false), any cue other than Music
-- is Normal, ClubRig's own show. With any switch on, the cues in RaveNames.LEASES keep the level by the track, the
-- event mode and the sweep, and the cue is handed on as a lease:
--   Off     the scope is the loop alone, so ClubRig keeps the lasers (dark under Off, no beat flashes); RaveRig writes
--           the loop dark, the heads' and pars' levels 0 on the bus (the core's aim going on), no haze puff, and hands
--           the DJ front light back;
--   Strobe  the scope by the level; ClubRig flashes the heads and strobes at the flash cap as its Strobe cue does (it
--           reads the cue, and its flashes win over the bus's levels).
-- Hold and Scan (no writer today) and any other cue stay Normal. Reduce motion is Normal under every cue, flag or not.
-- ClubRave re-exports all five. Pure: values in, a name out.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveLevel. Mirror of studio/club/client/RaveLevel.luau in the project
-- folder.
local N = require("./RaveNames")
local RaveParams = require("./RaveParams")

type Params = RaveParams.Params

local RaveLevel = {}

function RaveLevel.showOn(show: { [string]: unknown }, switches: { string }): boolean
	for _, name in switches do
		if show[name] == true then
			return true
		end
	end
	return false
end

function RaveLevel.lease(cue: string?, calm: boolean, shows: boolean?): string?
	if shows == true and not calm and cue ~= nil and N.LEASES[cue] == true then
		return cue
	end
	return nil
end

function RaveLevel.level(
	track: string?,
	hard: { [string]: boolean },
	event: boolean,
	cue: string?,
	calm: boolean,
	forced: boolean?,
	shows: boolean?
): string
	local leased = RaveLevel.lease(cue, calm, shows) ~= nil
	if calm or (cue ~= nil and cue ~= N.MUSIC and not leased) then
		return N.NORMAL
	elseif event then
		return N.EVENT
	elseif forced == true or (track ~= nil and hard[track]) then
		return N.RAVE
	end
	return N.CLUB
end

function RaveLevel.scope(level: string, P: Params, lease: string?): string?
	if level == N.NORMAL then
		return nil
	elseif level == N.CLUB or lease == N.LEASE.OFF then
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
