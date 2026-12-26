--!strict
-- The Roblox side of the table's bond and meal summary (brief 74 items 9, 10 and 13; part of the food loop, Food.server):
-- it makes FoodBond and FoodSummary with their real deps and connects what feeds them. FoodTablets builds it, steps it
-- with its notes pass and resets it.
--
--   FoodBondWorld.new(m, world, st) -> FoodBondWorld   m: { Kit, Tables, TableItems }; world: FoodWorld's; st: FoodState's
--   poured(char, target)        a positive pour's end (FoodHooks.poured): FoodBond.poured
--   eatConnected(eat)           Eat has connected (FoodHooks.eatConnected): eat.onAct's sips are FoodBond.drank
--   checked(player, key, origin?)   a CHECK (FoodHooks.onCheck): pays the table's bond as it stands to the player (once per
--       their meal, a Play grant: the profile's multipliers apply), writes the table's summary on its tablet and sends the
--       player their own MOON for it
--   step()                      one pass over the tables a meal or tab is at (FoodState.heldKeys: seated, or held after the diner
--       stood up, so a CHECK from a held place still pays): connects, once, the profile's granted signal and the ToastDone and
--       Spill events (each is looked up until it exists), then FoodBond.step
--   reset()                     FoodBond and FoodSummary forget their tables, and the connections go (a new Building)
-- The private route: a player's own MOON (decision 23) is never written to the tablet Model, whose attributes every
-- client reads. FoodSummary tallies it from ProfileApi.granted (the points of the meal's earning grants) and this module
-- fires it to that player alone, on the RemoteEvent EatDepthNames.REMOTE.OwnMoon (made under world.remotes, kept across a
-- reset), as (summaryAt, moon): at their CHECK, and again as a later grant of that meal lands (the MEAL and CHEF grants
-- come when the meal ends). The tablet client shows the MOON line only on the tablet whose SummaryAt equals summaryAt.
-- NPC diners seated at a table play the bond's reaction (Toast.gesture with the Kit.Npc.Anim clip Kit.Food.Eat.Etiquette.
-- ReactAnim names; a clip not in Kit.Npc.Anim yet plays nothing). ProfileApi is found through FoodProfile; the
-- bond is not paid, and the summary not tallied, while it is missing, which is warned once.
-- Values: Kit.Food.Eat (Etiquette, ServerFolder, ToastEvent, Summary: LateSeconds is how long a late grant still counts),
-- Kit.Food.Table.SpillEvent, Kit.Food.Detail
-- (Attr, SeatRef), Kit.Profile (Bond, ToastWords), Kit.Food.Wraps.Classics, Kit.Npc.Anim.
-- ModuleScript at ServerScriptService.DalbitFood.FoodBondWorld. Mirror of
-- studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau.
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local FoodBond = require("./FoodBond")
local FoodNames = require("./FoodNames")
local FoodProfile = require("./FoodProfile")
local FoodState = require("./FoodState")
local FoodSummary = require("./FoodSummary")
local EatNames = require("./EatNames")
local ProfileKinds = require("../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local Toast = require("./Toast")

type ProfileApi = FoodProfile.ProfileApi
type ScopeT = typeof(require(game.ReplicatedStorage.DalbitFood.Scope))
type SayOnceT = typeof(require(game.ReplicatedStorage.DalbitShared.SayOnce))

-- Instances, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only real problems
type Inst = any

export type FoodBondWorld = {
	poured: (char: Inst, target: Inst) -> (),
	eatConnected: (eat: Inst) -> (),
	checked: (player: Inst, key: string, origin: FoodState.Origin?) -> (),
	step: () -> (),
	reset: () -> (),
}

local RIG, MODULE, CLASS = FoodNames.RIG, FoodNames.MODULE, FoodNames.CLASS

local FoodBondWorldModule = {}

function FoodBondWorldModule.new(m: any, world: any, st: FoodState.State): FoodBondWorld
	local Kit, Tables, TableItems = m.Kit, m.Tables, m.TableItems
	local E, T, D = Kit.Food.Eat, Kit.Food.Table, Kit.Food.Detail
	local A = D.Attr
	local DataModel = game
	local Players, ServerStorage, HttpService =
		DataModel:GetService("Players"), DataModel:GetService("ServerStorage"), DataModel:GetService("HttpService")
	local function say(why: string)
		warn("FoodBondWorld: " .. why)
	end
	local SayOnce = require(
		DataModel:GetService("ReplicatedStorage")
			:WaitForChild(EatNames.MODULE.Shared)
			:WaitForChild(EatNames.MODULE.SayOnce)
	) :: SayOnceT
	local sayOnce = SayOnce.new(say)
	local Scope = require(m.shared:WaitForChild(MODULE.Scope)) :: ScopeT
	local scope = Scope.new() -- the connections the bond and the summary are fed by

	local api: ProfileApi? = nil

	-- ---------------------------------------------------------------- the bond's world
	local function humanoidOf(char: Inst): Inst?
		return char:FindFirstChildOfClass(RIG.Humanoid)
	end
	local function keyOfChar(char: Inst): string?
		local humanoid = humanoidOf(char)
		local seat = if humanoid ~= nil then humanoid.SeatPart else nil
		return if seat ~= nil then Tables.ofSeat(seat) else nil
	end
	local function occupantOf(seat: Inst): Inst?
		local humanoid = seat.Occupant
		return if humanoid ~= nil then humanoid.Parent else nil
	end
	local function whoOf(char: Inst): string
		local player = Players:GetPlayerFromCharacter(char)
		return if player ~= nil then tostring(player.UserId) else char.Name
	end
	-- the diner whose glass the target is: a diner is their own; a glass entry's is the one seated at its Seat (a place
	-- cup's), else the player who ordered it (Owner: a delivered drink's UserId); nil for a glass nobody owns (an NPC's)
	local function ownerOf(target: Inst): Inst?
		if target:IsA(CLASS.Model) then
			return target
		end
		local attrs = TableItems.read(target)
		local seat = attrs[D.SeatRef]
		if seat ~= nil then
			return occupantOf(seat)
		end
		local userId = attrs[A.Owner]
		local player = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
		return if player ~= nil then player.Character else nil
	end
	local function glasses(key: string): { Inst }
		local out: { Inst } = {}
		for _, root in { world.tablesRoot, world.settingsRoot } do
			for _, entry in TableItems.entries(root:FindFirstChild(key)) do
				if entry:GetAttribute(A.FoodKind) == EatNames.KIND.Glass then
					table.insert(out, entry)
				end
			end
		end
		return out
	end
	-- a glass with no Fill is full (EatWorld.fill)
	local function fillOf(glass: Inst): number
		local fill = glass:GetAttribute(A.Fill)
		return if type(fill) == "number" then fill else 1
	end
	-- Carry storage preserves a watch. Only a folder directly under a table root assigns a key.
	local function belongs(key: string, folder: Instance?): boolean
		if folder == nil then
			return false
		end
		local root = folder.Parent
		return (root ~= world.tablesRoot and root ~= world.settingsRoot) or folder.Name == key
	end
	local function watch(key: string, glass: Inst, onFill: (fill: number) -> (), onGone: () -> ()): () -> ()
		local fillConnection = glass:GetAttributeChangedSignal(A.Fill):Connect(function()
			onFill(fillOf(glass))
		end)
		local goneConnection = glass.AncestryChanged:Connect(function(changed: Instance, parent: Instance?)
			-- A direct move can already be followed by pickup when deferred signals run.
			local folder = if changed == glass then parent else glass.Parent
			if parent == nil or not belongs(key, folder) then
				onGone()
			end
		end)
		return function()
			fillConnection:Disconnect()
			goneConnection:Disconnect()
		end
	end
	local function react(key: string, reaction: string)
		local clip = Kit.Npc.Anim[E.Etiquette.ReactAnim[reaction]]
		if clip == nil then
			return
		end
		for _, seat in Tables.seatsOf(key) do
			local char = occupantOf(seat)
			if char ~= nil and Players:GetPlayerFromCharacter(char) == nil then
				xpcall(Toast.gesture, function(err: any)
					sayOnce("react", "an NPC diner's reaction did not play: " .. tostring(err))
				end, char, clip)
			end
		end
	end
	local function grant(player: Inst, id: string, points: number, word: string): boolean
		local profile = api
		if profile == nil then
			sayOnce("noprofile", "ProfileApi is not there: the table bond is not paid")
			return false
		end
		return profile.grantPlay(player, id, points, word)
	end
	local B = Kit.Profile.Bond
	local bond = FoodBond.new({
		cfg = { RefillSeconds = E.Etiquette.RefillSeconds, Polite = B.Polite, Breach = B.Breach },
		cap = B.Cap,
		word = Kit.Profile.ToastWords.Bond,
		now = world.now,
		keyOfChar = keyOfChar,
		whoOf = whoOf,
		ownerOf = ownerOf,
		seated = function(key: string): number
			return #world.occupiedSeats(key)
		end,
		glasses = glasses,
		fillOf = fillOf,
		belongs = function(key: string, glass: Instance): boolean
			return belongs(key, glass.Parent)
		end,
		watch = watch,
		react = react,
		grant = grant,
		say = say,
	})

	-- ---------------------------------------------------------------- the summary's world
	local function classicName(id: string): string?
		for _, classic in Kit.Food.Wraps.Classics do
			if classic.id == id then
				return classic.name
			end
		end
		return nil
	end
	-- the OwnMoon remote, found or made (idempotent, as HandServer's remotes)
	local function remoteOf(name: string): Inst
		local found: Inst? = world.remotes:FindFirstChild(name)
		if found ~= nil then
			return found
		end
		local made: Inst = Instance.new(EatDepthNames.REMOTE_CLASS[name])
		made.Name = name
		made.Parent = world.remotes
		return made
	end
	local ownMoon = remoteOf(EatDepthNames.REMOTE.OwnMoon)
	local earnKinds: { [string]: boolean } = {}
	for _, kind in
		{
			ProfileKinds.Kind.Meal,
			ProfileKinds.Kind.Toast,
			ProfileKinds.Kind.Chef,
			ProfileKinds.Kind.Play,
		}
	do
		earnKinds[kind] = true
	end
	local summary = FoodSummary.new({
		st = st,
		earnKinds = earnKinds,
		lateSeconds = E.Summary.LateSeconds,
		moonChanged = function(player: Inst, at: number, moon: number)
			ownMoon:FireClient(player, at, moon)
		end,
		codec = {
			encode = function(value: any): string
				return HttpService:JSONEncode(value)
			end,
			decode = function(text: string): any
				return HttpService:JSONDecode(text)
			end,
		},
		playKind = ProfileKinds.Kind.Play,
		now = world.now,
		tabletOf = function(key: string): Inst?
			local record = st.tables[key]
			local tablet = if record ~= nil then record.tablet else nil
			return if tablet ~= false then tablet else nil
		end,
		bondOf = bond.bondOf,
		toastsAt = bond.toastsAt,
		classicName = classicName,
		say = say,
	})

	-- ---------------------------------------------------------------- what feeds them
	local function connectEvent(name: string, handler: (...any) -> ()): boolean
		local folder = ServerStorage:FindFirstChild(E.ServerFolder)
		local event = if folder ~= nil then folder:FindFirstChild(name) else nil
		if event == nil then
			return false
		end
		scope:add(event.Event:Connect(handler))
		return true
	end
	local toastConnected, spillConnected = false, false
	local function connectProfile()
		local loaded = FoodProfile.find(sayOnce)
		if loaded == nil then
			return
		end
		api = loaded
		scope:add(loaded.granted:Connect(summary.granted))
	end

	local function eatConnected(eat: Inst)
		eat.onAct(function(char: Inst, act: string)
			if act == EatNames.ACT.sip then
				bond.drank(char)
			end
		end)
	end

	local function step()
		if api == nil then
			connectProfile()
		end
		if not toastConnected then
			toastConnected = connectEvent(E.ToastEvent, function(key: string?)
				bond.toasted(key)
			end)
		end
		if not spillConnected then
			spillConnected = connectEvent(T.SpillEvent, function(player: Inst, _mealId: string, count: number)
				summary.spilled(player, count)
			end)
		end
		bond.step(st, world.now())
		summary.prune()
	end

	return {
		poured = bond.poured,
		eatConnected = eatConnected,
		checked = function(player: Inst, key: string, origin: FoodState.Origin?)
			bond.pay(player, origin, key)
			summary.checked(player, key)
		end,
		step = step,
		reset = function()
			scope:clean()
			api, toastConnected, spillConnected = nil, false, false
			bond.reset()
			summary.reset()
		end,
	}
end

return table.freeze(FoodBondWorldModule)
