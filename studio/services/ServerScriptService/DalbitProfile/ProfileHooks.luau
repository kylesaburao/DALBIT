--!strict
-- ProfileHooks: the profile's earnings from 6b's events (Kit.Profile.Hooks), each hooked when it appears, so none needs
-- to be there. Each event's arguments are checked here before a rule sees them.
--   MealComplete (builder2): (player, mealId "<tableKey>:<userId>:<sitting start ms>", { items, bites, checked, chef =
--     { grilled, burnt }, left = when the player left the seat, the server clock's seconds }): MEAL and CHEF.
--   Spill (builder2's FoodMeals): (player, mealId, count), each spill in a meal; the rule takes its MOON back once.
--   ToastDone (builder2): (tableKey or nil for a standing toast, players, count clinking with NPCs, kind, meals: meals[i]
--     players[i]'s served meal's id or false). Only a toast during a meal earns Toast, each meal's first (review F3-04,
--     the user: "the toast's +5 MOON pays only during a meal"); every one counts, and at a table the count is FULL
--     TABLE's.
--   CardGranted (builder4): (player, starId), the album's card and the star met (an autograph).
--   ToastedWith (builder4): (player, starId), the star met.
--
--   ProfileHooks.connect(d)   d: { H (Kit.Profile.Hooks), watch, scope, Rules, R, now, grantState, grant, met }
--       grantState(player, hook) -> State? the state a grant goes to, or nil with a warning (the server's)
--       grant(player, s, ok, e) the grant rule's result, toasted and published (the server's)
--       met(player, star)       a star met (the server's; once per star per server night)
-- Types: Deps. Owner: the profile server. Offline test: none (BindableEvents).
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileHooks. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau.
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local ProfileState = require("./ProfileState")

local ProfileHooks = {}

export type Deps = {
	H: any,
	watch: (path: string, onFound: (Instance) -> ()) -> (),
	scope: Scope.Scope,
	Rules: any,
	R: any,
	now: () -> number,
	grantState: (player: any, hook: string) -> ProfileState.State?,
	grant: (player: Player, s: ProfileState.State, ok: boolean, e: any) -> boolean,
	met: (player: any, star: any) -> (),
}

-- the mealId "<tableKey>:<userId>:<start ms>": its table key and start (ms), nil when it is not of that form
local MEAL_ID = "^(.+):[^:]*:([^:]*)$"
local MS = 1000 -- the ids carry milliseconds, the server clock's seconds

-- an event's BindableEvent, or nil
local function eventOf(e: Instance): BindableEvent?
	if e:IsA("BindableEvent") then
		return e
	end
	return nil
end

local function onMeal(d: Deps, player: any, mealId: any, info: any)
	local s = d.grantState(player, d.H.MealComplete)
	if s == nil or type(mealId) ~= "string" or type(info) ~= "table" then
		return
	end
	local tableKey, startMs = string.match(mealId, MEAL_ID)
	if tableKey == nil then
		return
	end
	local start = tonumber(startMs)
	local ev = {
		id = mealId,
		seat = tableKey,
		bites = info.bites,
		start = if start ~= nil then start / MS else nil,
		left = info.left,
	}
	d.grant(player, s, d.Rules.meal(s.session, ev, d.now(), d.R))
	local chef = info.chef
	if type(chef) == "table" then
		local chefEv = { id = mealId, checked = info.checked == true, grilled = chef.grilled, burnt = chef.burnt }
		d.grant(player, s, d.Rules.chef(s.session, chefEv, d.now(), d.R))
	end
end

local function onToast(d: Deps, key: any, players: any, count: any, meals: any)
	if type(players) ~= "table" then
		return
	end
	local atTable = if type(key) == "string" and type(count) == "number" then count else nil
	for i, player in players do
		local s = d.grantState(player, d.H.ToastDone)
		if s ~= nil then
			local meal = if type(meals) == "table" then meals[i] else nil
			local ev = { meal = if type(meal) == "string" then meal else nil, atTable = atTable }
			d.grant(player, s, d.Rules.toast(s.session, ev, d.now(), d.R))
		end
	end
end

function ProfileHooks.connect(d: Deps)
	local H = d.H
	d.watch(H.MealComplete, function(e)
		local event = eventOf(e)
		if event ~= nil then
			d.scope:add(event.Event:Connect(function(player, mealId, info)
				onMeal(d, player, mealId, info)
			end))
		end
	end)
	d.watch(H.Spill, function(e)
		local event = eventOf(e)
		if event ~= nil then
			d.scope:add(event.Event:Connect(function(player, mealId, n)
				local s = d.grantState(player, H.Spill)
				if s ~= nil and type(mealId) == "string" and type(n) == "number" then
					d.grant(player, s, d.Rules.spill(s.session, { id = mealId, count = n }, d.now(), d.R))
				end
			end))
		end
	end)
	d.watch(H.ToastDone, function(e)
		local event = eventOf(e)
		if event ~= nil then
			d.scope:add(event.Event:Connect(function(key, players, count, _kind, meals)
				onToast(d, key, players, count, meals)
			end))
		end
	end)
	d.watch(H.CardGranted, function(e)
		local event = eventOf(e)
		if event ~= nil then
			d.scope:add(event.Event:Connect(function(player, star)
				local s = d.grantState(player, H.CardGranted)
				if s ~= nil and type(star) == "string" then
					d.grant(player, s, d.Rules.card(s.session, star, d.now(), d.R))
					d.met(player, star)
				end
			end))
		end
	end)
	d.watch(H.ToastedWith, function(e)
		local event = eventOf(e)
		if event ~= nil then
			d.scope:add(event.Event:Connect(d.met))
		end
	end)
end

return table.freeze(ProfileHooks)
