--!strict
-- The Roblox side of a bite's moment and the wrap book (brief 74 items 2, 3 and 6 to 8; part of the food loop,
-- Food.server). It makes EatMoments and FoodWraps with their real deps, creates the BiteMoment and WrapBook remotes
-- and hears Eat's bites. FoodTablets builds it and hands it the Eat API once Eat connects (FoodHooks.eatConnected).
--
--   EatMomentsWorld.new(m, world) -> EatMomentsWorld   m: { Kit }; world: FoodWorld's (its remotes folder)
--   watchBooks(players, scope, send) owns each CharacterAdded connection until departure or scope cleanup
--   stop()                      lets go of the connections made here (they otherwise last as long as the server script)
--   eatConnected(eat, meals)    Eat has connected: every bite with an ActInfo (eat.onAct's 4th argument) gets its moment;
--       meals is FoodMeals' (notePerfect). Each player's book is sent when their profile loads and with each character
--       they spawn (the WrapsTab's client may start after the load)
-- BiteMoment goes to every client as (char, Moment); WrapBook to its own player as the found classic ids in book order. The
-- book needs ProfileApi (found under ServerScriptService by name, looked for again at each use until it is there); with no
-- profile a bite still gets its moment and a wrap its name, and the book and the PERFECT pay wait for the profile (warned
-- once). The SSAM MASTER badge is Kit.Food.Wraps.BadgeId (0 until the user makes it: none is awarded), awarded in pcall
-- with Kit.Food.Wraps.BadgeTries tries BadgeGap seconds apart.
-- Values: Kit.Food.Eat.React (and Word), Kit.Food.Wraps (Classics, BadgeId, BadgeTries, BadgeGap), Kit.Profile (Earn,
-- ToastWords).
-- ModuleScript at ServerScriptService.DalbitFood.EatMomentsWorld. Mirror of
-- studio/services/ServerScriptService/DalbitFood/EatMomentsWorld.luau.
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local EatMoments = require("./EatMoments")
local EatNames = require("./EatNames")
local FoodProfile = require("./FoodProfile")
local FoodNames = require("./FoodNames")
local FoodWraps = require("./FoodWraps")

type BookScope = typeof(require(game.ReplicatedStorage.DalbitFood.Scope).new())
type ScopeT = typeof(require(game.ReplicatedStorage.DalbitFood.Scope))
type SayOnceT = typeof(require(game.ReplicatedStorage.DalbitShared.SayOnce))

-- Instances, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only real problems
type Inst = any

export type EatMomentsWorld = {
	eatConnected: (eat: Inst, meals: Inst) -> (),
	stop: () -> (),
}

local EatMomentsWorldModule = {}

function EatMomentsWorldModule.watchBooks(players: Inst, scope: BookScope, send: (Inst) -> ())
	local handles: { [Inst]: RBXScriptConnection } = {}
	local function unwatch(player: Inst)
		local handle: RBXScriptConnection? = handles[player]
		if handle ~= nil then
			handles[player] = nil
			handle:Disconnect()
		end
	end
	local function watch(player: Inst)
		unwatch(player)
		handles[player] = player.CharacterAdded:Connect(function()
			send(player)
		end)
	end
	scope:add(function()
		for player in handles do
			unwatch(player)
		end
	end)
	scope:add(players.PlayerRemoving:Connect(unwatch))
	scope:add(players.PlayerAdded:Connect(watch))
	for _, player in players:GetPlayers() do
		watch(player)
		send(player)
	end
end

function EatMomentsWorldModule.new(m: any, world: Inst): EatMomentsWorld
	local Kit = m.Kit
	local E, W, P = Kit.Food.Eat, Kit.Food.Wraps, Kit.Profile
	local DataModel = game
	local Players, BadgeService = DataModel:GetService("Players"), DataModel:GetService("BadgeService")
	local SayOnce = require(
		DataModel:GetService("ReplicatedStorage")
			:WaitForChild(EatNames.MODULE.Shared)
			:WaitForChild(EatNames.MODULE.SayOnce)
	) :: SayOnceT
	local sayOnce = SayOnce.new(function(why: string)
		warn("EatMomentsWorld: " .. why)
	end)
	local function say(why: string)
		sayOnce(why, why)
	end

	local function remote(name: string): Inst
		local found = world.remotes:FindFirstChild(name)
		if found ~= nil then
			return found
		end
		local made = Instance.new(EatDepthNames.REMOTE_CLASS[name])
		made.Name = name
		made.Parent = world.remotes
		return made
	end
	-- the connections made here last as long as the server script (Eat's listener has no disconnect, and a new Building
	-- changes nothing they hear); stop() lets go of them
	local Scope = require(m.shared:WaitForChild(FoodNames.MODULE.Scope)) :: ScopeT
	local scope = Scope.new()
	local biteMoment, wrapBook = remote(EatDepthNames.REMOTE.BiteMoment), remote(EatDepthNames.REMOTE.WrapBook)

	-- ProfileApi, looked for until it is there; its loaded signal sends a player their book
	local api: FoodProfile.ProfileApi? = nil
	local wraps: FoodWraps.FoodWraps? = nil
	local function profile(): FoodProfile.ProfileApi?
		if api == nil then
			api = FoodProfile.find(sayOnce)
			local found = api
			if found ~= nil then
				scope:add(found.loaded:Connect(function(player: Inst)
					local book = wraps
					if book ~= nil then
						book.send(player)
					end
				end))
			end
		end
		return api
	end

	local function awardBadge(player: Inst)
		if W.BadgeId == 0 then
			return
		end
		task.spawn(function()
			for attempt = 1, W.BadgeTries do
				local ok, err = pcall(BadgeService.AwardBadge, BadgeService, player.UserId, W.BadgeId)
				if ok then
					return
				end
				if attempt == W.BadgeTries then
					warn("EatMomentsWorld: the SSAM MASTER badge for " .. player.Name .. ": " .. tostring(err))
				else
					task.wait(W.BadgeGap)
				end
			end
		end)
	end

	local book = FoodWraps.new({
		classics = W.Classics,
		points = P.Earn.Wrap,
		word = P.ToastWords.Wrap,
		read = function(player: Inst): FoodProfile.Read?
			local found = profile()
			return if found ~= nil then found.read(player) else nil
		end,
		section = function(player: Inst): { [string]: any }?
			local found = profile()
			return if found ~= nil then found.section(player, EatDepthNames.SECTION.Wraps) else nil
		end,
		setSection = function(player: Inst, data: { [string]: any }): boolean
			local found = profile()
			return found ~= nil and found.setSection(player, EatDepthNames.SECTION.Wraps, data)
		end,
		grant = function(player: Inst, id: string, points: number, word: string): boolean
			local found = profile()
			return found ~= nil and found.grantPlay(player, id, points, word)
		end,
		bump = function(player: Inst, stat: string, delta: number): boolean
			local found = profile()
			return found ~= nil and found.bump(player, stat, delta)
		end,
		badge = awardBadge,
		send = function(player: Inst, ids: { string })
			wrapBook:FireClient(player, ids)
		end,
		say = say,
	})
	wraps = book

	local function eatConnected(eat: Inst, meals: Inst)
		local moments = EatMoments.new({
			react = {
				ByKind = E.React.ByKind,
				Order = E.React.Order,
				Clips = E.React.Clips,
				Sounds = E.React.Sounds,
				Word = E.Word.Text,
			},
			perfectPoints = P.Earn.Perfect,
			playerOf = function(char: Inst): Inst?
				return Players:GetPlayerFromCharacter(char)
			end,
			notePerfect = meals.notePerfect,
			grant = function(player: Inst, id: string, points: number): boolean
				local found = profile()
				if found == nil then
					say("ProfileApi is not there: PERFECT is not paid")
					return false
				end
				return FoodProfile.grantQuiet(found, player, id, points, E.Word.Text)
			end,
			newWrap = book.discover,
			fire = function(char: Inst, moment: EatDepthNames.Moment)
				biteMoment:FireAllClients(char, moment)
			end,
		})
		eat.onAct(moments.onAct)
		EatMomentsWorldModule.watchBooks(Players, scope, book.send)
	end

	return {
		eatConnected = eatConnected,
		stop = function()
			scope:clean()
		end,
	}
end

return table.freeze(EatMomentsWorldModule)
