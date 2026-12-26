--!strict
-- ProfileRoles: the profile's side of player shifts (brief 61 items 34, 35, 43 and 44): the pay for a shift's events, the
-- role ladders' rank-ups, the role locks, and what ProfileApi.read reports of them. The shift server (DalbitWork) fires
-- ServerStorage.DalbitWork.Shift (Kit.Profile.Hooks.Shift) with (player, kind, arg), kind a WorkNames.ShiftEvent: ClockIn
-- (arg the roster role), Job (arg the stat name or nil), ClockOut (arg nil, or a WorkNames.ClockOutWhy: Completed pays SHIFT
-- whatever the shift's length and jobs, Forfeit pays none; ProfileShift.How). Each is checked here before a rule sees it.
--
--   ProfileRoles.new(d) -> Roles         d: Deps; the parts that need no server function (made before ProfileApi binds)
--   roles.usable(v, staff, session) -> { string } the roster roles the profile may work: free ones, opened locks, held passes, roles
--                                        with a saved shift, every role for STAFF (v: ProfileRules.view's value)
--   roles.ranksOf(v) -> { [role]: Rank } each ladder's { shifts, rank, nextAt } (ProfileApi.read's ranks)
--   roles.start(s)                       the shift event hooked: JOB and SHIFT pay, the rank-up grants; s: Start below
--   roles.handle(s, player, kind, arg)   one shift event of a Player (start's connection calls it; the tests do)
--   roles.unlock(player, state, key, staff)  the UnlockRole request (refused for STAFF, who work every role): spends the lock's MOON through grant (a refusal is warned,
--                                        once per reason; too little MOON toasts Kit.Profile.RefusedToast)
-- Pay is the profile's rules' (Kit.Profile.Earn Job and Shift, multiplied as play; FirstShift's lower bar for the first
-- shift ever saved). A rank-up grants Kit.Profile.Ranks.UpMoon once ever (ProfileApi.grantFixed, never multiplied, its id
-- the role and the rank) and fires ProfileApi.granted with Kind.Rank.
-- Types: Deps, Start, Roles. Owner: the profile server. Offline test: tests/profile_roles.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileRoles. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau.
local ProfileApi = require("./ProfileApi")
local ProfileKinds = require("../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local ProfileLocks = require("../../ReplicatedStorage/DalbitProfile/ProfileLocks")
local ProfileRanks = require("../../ReplicatedStorage/DalbitProfile/ProfileRanks")
local ProfileShift = require("../../ReplicatedStorage/DalbitProfile/ProfileShift")
local ProfileState = require("./ProfileState")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local WorkNames = require("../../ReplicatedStorage/DalbitWork/WorkNames")

local ProfileRoles = {}

export type Rules = {
	view: (session: any, R: Resolved) -> any,
	clockIn: (session: any, role: string, now: number) -> (boolean, any?),
	job: (session: any, ev: any, now: number, R: Resolved) -> (boolean, any),
	clockOut: (session: any, now: number, R: Resolved, how: string?) -> (boolean, any),
	record: (session: any, kind: string, fields: { [string]: any }, id: string?) -> (boolean, any),
}
export type Resolved = { [string]: any } -- ProfileRules.new's resolved values
export type RanksConfig = {
	Roles: { string },
	Steps: { ProfileRanks.Step },
	Piping: { [string]: string },
	UpMoon: number,
	UpWord: string,
}
export type Config = {
	Ranks: RanksConfig,
	RoleLocks: ProfileLocks.Config,
	RefusedToast: string,
}
export type Deps = {
	K: Config, -- Kit.Profile
	Rules: Rules,
	R: Resolved,
	sessionOnly: boolean,
	isStaff: (player: Player) -> boolean,
	roster: { string }, -- the roster roles, in order
	now: () -> number,
	say: (key: string, message: string) -> (),
}
export type Start = {
	H: any, -- Kit.Profile.Hooks
	watch: (path: string, onFound: (Instance) -> ()) -> (),
	scope: Scope.Scope,
	stateOf: (player: Player) -> ProfileState.State?,
	grant: Grant,
	toast: (player: Player, words: string) -> (),
}
export type Grant = (player: Player, s: ProfileState.State, ok: boolean, e: any) -> boolean
export type Roles = {
	usable: (v: any, staff: boolean, session: any) -> { string },
	ranksOf: (v: any) -> { [string]: ProfileRanks.Rank },
	start: (s: Start) -> (),
	handle: (s: Start, player: Player, kind: unknown, arg: unknown) -> (),
	unlock: (player: Player, s: ProfileState.State, key: string, staff: boolean) -> boolean,
}

local Shift = WorkNames.ShiftEvent
local Kind = ProfileKinds.Kind
-- the reasons a clock-out pays nothing that are the rules working (a short or jobless shift), never worth a warning
local QUIET = table.freeze({
	[ProfileShift.Why.Short] = true,
	[ProfileShift.Why.Jobs] = true,
	[ProfileShift.Why.Forfeit] = true,
	[ProfileLocks.Why.Owned] = true,
})
-- a ClockOut event's reason (WorkNames.ClockOutWhy) as the shift rule's (ProfileShift.How)
local HOW = table.freeze({
	[WorkNames.ClockOutWhy.Completed] = ProfileShift.How.Completed,
	[WorkNames.ClockOutWhy.Forfeit] = ProfileShift.How.Forfeit,
})
-- the reason an UnlockRole of a STAFF member is refused: they work every role already
ProfileRoles.Why = table.freeze({ Staff = "staff" })

function ProfileRoles.new(d: Deps): Roles
	local Rules, R, K = d.Rules, d.R, d.K
	local ranks = ProfileRanks.new(K.Ranks)
	local locks = ProfileLocks.new(K.RoleLocks, Rules)
	local roles = {} :: Roles
	local started: Start? = nil -- set by start: the server's grant, which an unlock's entry goes through

	function roles.usable(v: any, staff: boolean, session: any): { string }
		-- Pass ownership is live. On backed servers only saved unlocks or
		-- saved shifts can open a role, even while its debit is pending.
		local confirmed = if d.sessionOnly then v else session.stored
		return locks.usable(d.roster, {
			unlocked = if confirmed then confirmed.unlocked else {},
			passes = v.passes,
			shifts = if confirmed then confirmed.shifts else {},
			staff = staff,
		})
	end

	local function mayWork(player: Player, s: ProfileState.State, role: string): boolean
		if locks.keyOf(role) == nil or d.isStaff(player) then
			return true
		end
		return table.find(roles.usable(Rules.view(s.session, R), false, s.session), role) ~= nil
	end
	function roles.ranksOf(v: any): { [string]: ProfileRanks.Rank }
		return ranks.read(v.shifts)
	end

	-- a rule's refusal warned, once per reason, unless it is one of the quiet ones
	local function refused(call: string, player: Player, why: any)
		if QUIET[why] ~= true then
			d.say(
				call .. ":" .. tostring(why),
				"DalbitProfile.ProfileRoles: "
					.. call
					.. " for "
					.. tostring(player)
					.. " is not counted: "
					.. tostring(why)
			)
		end
	end

	-- the rank a role's shifts reached by `after` from `before`: its MOON once and its Rank grant
	local function rankUp(player: Player, role: string, before: number, after: number)
		local rank = ranks.risen(before, after)
		if rank == nil then
			return
		end
		local id = role .. ":" .. rank
		if not ProfileApi.grantFixed(player, id, K.Ranks.UpMoon, K.Ranks.UpWord) then
			return -- refused or counted already: the rank-up is not announced
		end
		ProfileApi.granted:Fire(player, { kind = Kind.Rank, points = 0, id = id, role = role, rank = rank })
	end

	local function shiftsIn(s: ProfileState.State, role: string): number
		return Rules.view(s.session, R).shifts[role] or 0
	end

	local function clockOut(player: Player, s: ProfileState.State, grant: Grant, how: string?)
		local shift = s.session.memory.shift
		local role = if shift ~= nil then shift.role else nil
		if role and not mayWork(player, s, role) then
			how = ProfileShift.How.Forfeit
		end
		local before = if role ~= nil then shiftsIn(s, role) else 0
		local ok, e = Rules.clockOut(s.session, d.now(), R, how)
		if not ok then
			refused("ClockOut", player, e)
			return
		end
		grant(player, s, ok, e)
		if role ~= nil then
			rankUp(player, role, before, shiftsIn(s, role))
		end
	end

	function roles.handle(st: Start, player: Player, kind: unknown, arg: unknown)
		local s = st.stateOf(player)
		if s == nil then
			d.say(
				"shift:state",
				"DalbitProfile.ProfileRoles: a shift event for " .. tostring(player) .. " with no profile here"
			)
			return
		end
		if kind == Shift.ClockIn and type(arg) == "string" and ranks.has(arg) then
			if not mayWork(player, s, arg) then
				return -- an unpaid guest turn opens no paid shift
			end
			local ok, why = Rules.clockIn(s.session, arg, d.now())
			if not ok then
				refused("ClockIn", player, why)
			end
		elseif kind == Shift.Job and (arg == nil or type(arg) == "string") then
			local shift = s.session.memory.shift
			if shift and not mayWork(player, s, shift.role) then
				return
			end
			local ok, e = Rules.job(s.session, { stat = arg }, d.now(), R)
			if ok then
				st.grant(player, s, ok, e)
			else
				refused("Job", player, e)
			end
		elseif kind == Shift.ClockOut then
			if s.session.memory.shift == nil then
				return
			end
			local how = if type(arg) == "string" then HOW[arg] else nil
			if arg ~= nil and how == nil then
				d.say(
					"shift:why",
					"DalbitProfile.ProfileRoles: a ClockOut reason it does not know ends as a plain clock-out"
				)
			end
			clockOut(player, s, st.grant, how)
		else
			d.say(
				"shift:kind",
				"DalbitProfile.ProfileRoles: a Shift event of a kind or role it does not know is dropped"
			)
		end
	end

	function roles.start(st: Start)
		started = st
		st.watch(st.H.Shift, function(e: Instance)
			if e:IsA("BindableEvent") then
				st.scope:add(e.Event:Connect(function(player: unknown, kind: unknown, arg: unknown)
					if typeof(player) == "Instance" and player:IsA("Player") then
						roles.handle(st, player, kind, arg)
					end
				end))
			end
		end)
	end

	function roles.unlock(player: Player, s: ProfileState.State, key: string, staff: boolean): boolean
		if staff then
			refused("UnlockRole", player, ProfileRoles.Why.Staff)
			return false
		end
		if started == nil then
			d.say(
				"unlock:start",
				"DalbitProfile.ProfileRoles: UnlockRole before the shift hooks started is not granted"
			)
			return false
		end
		local ok, e = locks.unlock(s.session, key, R)
		if not ok then
			refused("UnlockRole", player, e)
			if e == ProfileLocks.Why.Balance then
				started.toast(player, K.RefusedToast) -- the player sees why nothing opened
			end
			return false
		end
		return started.grant(player, s, ok, e)
	end

	return table.freeze(roles)
end

return table.freeze(ProfileRoles)
