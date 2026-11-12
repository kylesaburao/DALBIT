--!strict
-- GuestSetFlag: whether a guest set is on in ECLIPSE, published on the server for the other systems (brief 61 item 192.2: the DJ
-- line pauses while one is on). The attribute GuestSetFlag.Attr on the club event's folder (ServerStorage.<Kit.ClubLife.Event.folder>,
-- ClubLifeSetup's S.clubState) is true while a guest set is on and cleared (nil) otherwise. One writer: ClubLife (ClubLifeGuest.step
-- each Tick, ClubLifeSetup.teardown as its Script goes, since the folder outlives it). DalbitMix's Mix reads it for ECLIPSE's line feed
-- (MixClubFeed). Pure Luau, no Roblox API: the folder comes in as an Access, so the offline test (studio/club/tests/guest.luau)
-- drives it. Owns no module state.
--   GuestSetFlag.Attr
--   GuestSetFlag.on(phase) -> boolean
--       phase: the guest set's (ClubLifeNames.Phase), nil with none under way; on from its take-up to its hand-back (Wait, In and
--       Deck), off once it hands back or never began (Out) and with none. It reads the phase alone: Hina's absence from the booth
--       changes nothing
--   GuestSetFlag.write(access, on)
--       the attribute true when on, else cleared, written only when it differs from what the folder holds
-- Types: Access.
-- ModuleScript at ServerScriptService.DalbitClub.GuestSetFlag. Mirror of studio/club/GuestSetFlag.luau in the project folder.
local N = require("./ClubLifeNames")

export type Access = { get: (name: string) -> unknown, set: (name: string, value: unknown) -> () }

local PHASE = N.Phase

local GuestSetFlag = {}

GuestSetFlag.Attr = "GuestSetOn"

function GuestSetFlag.on(phase: string?): boolean
	return phase == PHASE.Wait or phase == PHASE.In or phase == PHASE.Deck
end

function GuestSetFlag.write(access: Access, on: boolean)
	local value = if on then true else nil
	if access.get(GuestSetFlag.Attr) ~= value then
		access.set(GuestSetFlag.Attr, value)
	end
end

return table.freeze(GuestSetFlag)
