--!strict
-- WorkAccess: the one seam between a WORK shift and the profile (brief 61 items 34 and 35, no trial): which chips a player
-- may take (the role locks), the rank word of a role, the piping its uniform wears. Booking reads ProfileApi.read(player).
-- Role eligibility and display use ProfileApi.workRead for the current usable roles and ranks. A role with no lock
-- is free; STAFF (the Player attribute Kit.Atmosphere.Staff.attribute, the profile's own staff test)
-- is eligible for every role; any other locked role is usable once the profile says so (opened with MOON,
-- held by its pass, with a saved shift) and is not while the profile has not loaded. ModuleScript at
-- ServerScriptService.DalbitWork.WorkAccess. Offline test: tests/workaccess.luau.
--
--   WorkAccess.new(ctx) -> Access   ctx: { api (ProfileApi: read, workRead), kit (Kit.Profile's RoleLocks and Ranks, Kit.Store's Passes
--                                   and PassOrder, Kit.Atmosphere.Staff's attribute), say }
--   access.read(player) -> Read?    the profile's read, nil while it has none; callers read once and pass it on
--   WorkAccess.accepting(read) -> boolean   a ready ledger can earn even after a failed read, until departure
--   access.canBook(player) -> boolean   checks the current ledger before a new booking, including a DJ takeover
--   access.may(player, chip) -> boolean   whether the player may take the chip: a free role, or a usable one
--   access.mayRole(player, role) -> boolean   the same for a roster role (DeckHooks.may: a DJ who may not earns nothing)
--   access.locks(read, chips) -> ({ [chipId]: lockKey }, { WorkLocks.Row })   the chips locked for the player and the UNLOCK
--                                   rows that cover them (WorkLocks)
--   access.rankWord(read, role) -> string?   the rank word for the ON SHIFT pill ("SENIOR"), nil for NEW or no profile
--   access.piping(read, role) -> string?     the Kit.Profile.Finish name of the piping the role's rank earns, else nil
-- Types: Read, WorkRead, Api, Kit, Ctx, Access.
local ProfileApi = require("../DalbitProfile/ProfileApi")
local ProfileLocks = require("../../ReplicatedStorage/DalbitProfile/ProfileLocks")
local ProfileRanks = require("../../ReplicatedStorage/DalbitProfile/ProfileRanks")
local WorkLocks = require("../../ReplicatedStorage/DalbitWork/WorkLocks")

export type WorkRead = ProfileApi.WorkRead
export type Read = ProfileApi.Read
export type Api = { read: (player: Player) -> Read?, workRead: (player: Player) -> WorkRead? }
export type Kit = {
	Profile: { RoleLocks: ProfileLocks.Config, Ranks: ProfileRanks.Config },
	Store: { Passes: { [string]: WorkLocks.Pass }, PassOrder: { string } },
	Atmosphere: { Staff: { attribute: string } },
}
export type Chip = WorkLocks.Chip
export type Ctx = { api: Api, kit: Kit, say: (reason: string, message: string) -> () }
export type Access = {
	read: (player: Player) -> Read?,
	canBook: (player: Player) -> boolean,
	may: (player: Player, chip: Chip) -> boolean,
	mayRole: (player: Player, role: string) -> boolean,
	locks: (read: WorkRead?, chips: { Chip }) -> ({ [string]: string }, { WorkLocks.Row }),
	rankWord: (read: WorkRead?, role: string) -> string?,
	piping: (read: Read?, role: string) -> string?,
}

local WorkAccess = {}

local function usableSet(read: WorkRead?): { [string]: boolean }?
	if read == nil then
		return nil
	end
	local set: { [string]: boolean } = {}
	for _, role in read.roles do
		set[role] = true
	end
	return set
end

function WorkAccess.accepting(read: WorkRead?): boolean
	return read ~= nil and read.acceptingWork == true
end

function WorkAccess.new(ctx: Ctx): Access
	local locks = ProfileLocks.new(ctx.kit.Profile.RoleLocks)
	local ranks = ProfileRanks.new(ctx.kit.Profile.Ranks)
	local access = {} :: Access

	function access.read(player: Player): Read?
		return ctx.api.read(player)
	end
	function access.canBook(player: Player): boolean
		if WorkAccess.accepting(access.read(player)) then
			return true
		end
		ctx.say(
			"booking:" .. player.Name,
			"DalbitWork.WorkAccess: profile not accepting new shifts for " .. player.Name
		)
		return false
	end
	function access.mayRole(player: Player, role: string): boolean
		if locks.keyOf(role) == nil then
			return true
		end
		if player:GetAttribute(ctx.kit.Atmosphere.Staff.attribute) == true then
			return true -- STAFF bypasses role locks
		end
		local read = ctx.api.workRead(player)
		if read == nil then
			ctx.say(
				"may:" .. player.Name,
				"DalbitWork.WorkAccess: "
					.. player.Name
					.. " has no profile yet, so the role "
					.. role
					.. " stays locked"
			)
			return false
		end
		return table.find(read.roles, role) ~= nil
	end
	function access.may(player: Player, chip: Chip): boolean
		local role = chip.role
		return role == nil or access.mayRole(player, role)
	end
	function access.locks(read: WorkRead?, chips: { Chip }): ({ [string]: string }, { WorkLocks.Row })
		local locked = WorkLocks.chipLocks(chips, locks.keyOf, usableSet(read))
		return locked, WorkLocks.rows(locked, ctx.kit.Profile.RoleLocks, ctx.kit.Store.Passes, ctx.kit.Store.PassOrder)
	end
	function access.rankWord(read: WorkRead?, role: string): string?
		local rank = if read ~= nil then read.ranks[role] else nil
		return if rank ~= nil then ranks.word(rank.rank) else nil
	end
	function access.piping(read: Read?, role: string): string?
		local rank = if read ~= nil then read.ranks[role] else nil
		return if rank ~= nil then ranks.piping(rank.rank) else nil
	end
	return table.freeze(access)
end

return table.freeze(WorkAccess)
