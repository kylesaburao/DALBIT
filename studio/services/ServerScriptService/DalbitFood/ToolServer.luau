--!strict
-- The food and drink tools' remotes and lifetimes on the server (brief 37): the runtime glue between the clients (the
-- hotbar, and the hand client's tool clicks, T9) and ToolActs. Remote names are ToolNames.REMOTE's, their classes
-- ToolNames.REMOTE_CLASS's; nothing here trusts a client value.
--   ToolServer.prepare(remotes, world, m) runs before Eat.core: it makes Remotes.Tools and Remotes.ToolsResult (made
-- once, found again after), the carried items' entries (CarriedItems), the tools' world on Eat's world (ToolWorld) and
-- the dropped items' (ToolDrop, its TAKE prompts calling tools.take once connected).
--   ToolServer.connect(prepared, tools, hand, m) runs after: Remotes.Tools (seq, act, ...): seq a whole number, act one
-- of ToolNames.ACT, then the act's rate (Kit.Food.Tools.Gaps, Interact.limiter, per player), its arguments checked by
-- type and length, a table act's access as the hand's (hand.mayAct: PutBack, Grill and Scrap as a Place, with a spot
-- within reach on foot; Fold as a Wrap; Mix into an entry as a PourBegin, into a diner's held glass that diner within
-- reach, hand.target), then the act. Every act answers on Remotes.ToolsResult (seq, ok, reason?); a refusal FoodNotice
-- names (an empty glass) also shows the player its toast through m.notice.
--     Use ()                          a bite or sip of the tool out
--     PutBack, Grill, Scrap (key, spotId, at?)   onto that spot of that table (at: a world point, area spots)
--     Fold (key, leafId)              the piece out folded with that leaf (an entry)
--     Mix (key, id)                   the shot out into a glass: an entry by key and id, or Hand.TARGET.Held and a
--                                     diner's name
--     Dip (key, spotId, at?)          the piece or wrap out into the dipping dish's sauce (hand.mayAct as a Place; tools.dip)
--     Equip (tool)                    one of the player's own carried Tools out (Humanoid:EquipTool)
--     Drop ()                         the tool out dropped as a loose item (tools.drop, ToolDrop's world)
--   A character's Humanoid SeatPart changing (resolved to a table key by Eat's world, world.seatKey, which prepare keeps
-- on Prepared) reaches tools.seat(char, key): the seated tools (CHOPSTICKS and SCISSORS, brief 74 item 35) are given at
-- a table seat and taken at any other seat or none. The current SeatPart is fed once when a character is wired, a stood
-- (nil key) when its character is removed; every table seat gets both tools (no grill filter).
--   A Tool's Equipped and Unequipped reach ToolActs (ToolWorld's hooks), and a carried drink's entry changing its Fill,
-- item or recipe reaches the hold's sync (hooks.sync: its Tool's fill and sips left; a soju or beer bottle run dry by a
-- pour goes, tools.drain, deferred past the pour's end). A character's StowFoodAttribute changing stows
-- or restores a food tool (tools.stowFood). A player's Kit.Food.Hand.LeftHandedAttr changing (SETTINGS, applied by
-- the Settings server at most once per its change gap) moves the tool out, if any, to the other hand at once
-- (tools.hold.regrip: gripped again and its hold pose restarted; brief 40 item 8). Each new character gets the carried items' Tools again once its Backpack is
-- there (tools.reissue, waiting Kit.Food.Tools.ReissueWait). A leaving player's carried entries and Tools go
-- (tools.forget, CarriedItems' folder).
--
--   ToolServer.prepare(remotes, world, m) -> Prepared   m: { Kit, TableItems, Spots, Hand, Grill, MenuData, ToolNames,
--       ToolRules, Scope, DropRules } (the shared modules, found by the runtime and passed in)
--   ToolServer.connect(prepared, tools, hand, m) -> Server   m: { Kit, Hand, TableItems, Interact, ToolNames, Scope,
--       notice? }
--   server.collectEmpty(npc, vessel) -> boolean   FoodBus.collectEmpty's (answers 29, 81: tools.collectEmpty)
-- Connections: the remote's and Players' last as long as the server (wired once); each player's as long as that player;
-- each character's as long as that character.
-- ModuleScript at ServerScriptService.DalbitFood.ToolServer. Mirror of
-- studio/services/ServerScriptService/DalbitFood/ToolServer.luau.
local Players = game:GetService("Players")

local CarriedItems = require("./CarriedItems")
local DropPlace = require("./DropPlace")
local FoodNotice = require("./FoodNotice")
local HandServer = require("./HandServer")
local ToolActs = require("./ToolActs")
local ToolDrop = require("./ToolDrop")
local ToolWorld = require("./ToolWorld")

type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type TableItemsT = typeof(require(game.ReplicatedStorage.DalbitFood.TableItems))
type SpotsT = typeof(require(game.ReplicatedStorage.DalbitFood.Spots))
type HandT = typeof(require(game.ReplicatedStorage.DalbitFood.Hand))
type GrillT = typeof(require(game.ReplicatedStorage.DalbitFood.Grill))
type MenuDataT = typeof(require(game.ReplicatedStorage.DalbitFood.MenuData))
type InteractT = typeof(require(game.ReplicatedStorage.DalbitFood.Interact))
type ToolNamesT = typeof(require(game.ReplicatedStorage.DalbitFood.ToolNames))
type ToolRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.ToolRules))
type ScopeT = typeof(require(game.ReplicatedStorage.DalbitFood.Scope))
type DropRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.DropRules))

export type Prepared = {
	tools: RemoteEvent,
	result: RemoteEvent,
	items: CarriedItems.Items,
	hooks: ToolWorld.Hooks,
	drops: ToolDrop.Drops,
	seatKey: (char: Model) -> string?, -- Eat's world.seatKey: the table key of the seat a character sits on
}

export type Server = {
	collectEmpty: (npc: any, vessel: any) -> boolean,
}

local ToolServer = {}

-- Roblox's own names: the classes a client value or a player's child is checked against
local ROBLOX = table.freeze({
	Backpack = "Backpack",
	Tool = "Tool",
	Humanoid = "Humanoid",
	SeatPart = "SeatPart", -- the Humanoid property naming the seat it sits on
	RemoteEvent = "RemoteEvent",
})
local VECTOR = "Vector3" -- typeof a world point
local INSTANCE = "Instance" -- typeof an Instance
-- the longest key, id or name a client may send (a table key, an entry id, a character's name)
local MAX_NAME = 64

local function validName(v: any): boolean
	return type(v) == "string" and #v > 0 and #v <= MAX_NAME
end

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function point(v: any): boolean
	return typeof(v) == VECTOR and finite(v.X) and finite(v.Y) and finite(v.Z)
end

function ToolServer.prepare(
	remotes: Instance,
	world: any,
	m: {
		Kit: KitT,
		TableItems: TableItemsT,
		Spots: SpotsT,
		Hand: HandT,
		Grill: GrillT,
		MenuData: MenuDataT,
		ToolNames: ToolNamesT,
		ToolRules: ToolRulesT,
		Scope: ScopeT,
		DropRules: DropRulesT,
	}
): Prepared
	local ToolNames = m.ToolNames
	local function remote(name: string): RemoteEvent
		local found = remotes:FindFirstChild(name)
		if found ~= nil and found:IsA(ROBLOX.RemoteEvent) then
			return found :: RemoteEvent
		end
		local made = Instance.new("RemoteEvent")
		made.Name = name
		made.Parent = remotes
		return made
	end
	for name, class in ToolNames.REMOTE_CLASS do
		assert(
			class == ROBLOX.RemoteEvent,
			"ToolServer: Remotes." .. name .. " is a " .. class .. ", not a RemoteEvent"
		)
	end
	local tools, result = remote(ToolNames.REMOTE.Tools), remote(ToolNames.REMOTE.ToolsResult)
	local items = CarriedItems.new({
		Kit = m.Kit,
		TableItems = m.TableItems,
		Spots = m.Spots,
		Hand = m.Hand,
		ToolRules = m.ToolRules,
		tablesFolder = world.tablesFolder,
	})
	local hooks = ToolWorld.install(world, {
		Kit = m.Kit,
		Hand = m.Hand,
		Grill = m.Grill,
		MenuData = m.MenuData,
		Scope = m.Scope,
		ToolRules = m.ToolRules,
		items = items,
		result = result,
	})
	local drops = ToolDrop.install(world, {
		Kit = m.Kit,
		TableItems = m.TableItems,
		Scope = m.Scope,
		DropRules = m.DropRules,
		place = DropPlace.new({ Kit = m.Kit, DropRules = m.DropRules, Spots = m.Spots }),
	})
	return {
		tools = tools,
		result = result,
		items = items,
		hooks = hooks,
		drops = drops,
		seatKey = world.seatKey,
	}
end

-- the act's call, its arguments checked: ok and why, or false and a refused value's reason
local function dispatch(
	player: Player,
	char: Model,
	act: string,
	args: { any },
	tools: ToolActs.Tools,
	hand: HandServer.Server,
	m: { Hand: HandT, TableItems: TableItemsT, ToolNames: ToolNamesT }
): (boolean, string?)
	local Hand, ACT = m.Hand, m.ToolNames.ACT
	local R = Hand.REASON
	local a, b, c = args[1], args[2], args[3]
	if act == ACT.Use then
		return tools.use(char)
	elseif act == ACT.Drop then
		return tools.drop(char)
	elseif act == ACT.PutBack or act == ACT.Grill or act == ACT.Scrap then
		if not validName(a) or not validName(b) or (c ~= nil and not point(c)) then
			return false, R.Gone
		end
		local ok, why = hand.mayAct(player, char, Hand.ACT.Place, a, { a, b })
		if not ok then
			return false, why
		end
		if act == ACT.PutBack then
			return tools.putBack(char, a, b, c)
		elseif act == ACT.Grill then
			return tools.grill(char, a, b, c)
		end
		return tools.scrap(char, a, b, c)
	elseif act == ACT.Dip then
		if not validName(a) or not validName(b) or (c ~= nil and not point(c)) then
			return false, R.Gone
		end
		local ok, why = hand.mayAct(player, char, Hand.ACT.Place, a, { a, b })
		if not ok then
			return false, why
		end
		return tools.dip(char, a, b, c)
	elseif act == ACT.Fold then
		local leaf, why = HandServer.entryArg(a, b, Hand, m.TableItems.find)
		if leaf == nil then
			return false, why
		end
		local ok, refused = hand.mayAct(player, char, Hand.ACT.Wrap, a, { leaf })
		if not ok then
			return false, refused
		end
		return tools.fold(char, leaf)
	elseif act == ACT.Mix then
		local target, key = hand.target(char, a, b)
		if target == nil then
			return false, R.Gone
		end
		local ok, why
		if a == Hand.TARGET.Held then
			ok, why = hand.mayMixHeld(char, target)
		else
			ok, why = hand.mayAct(player, char, Hand.ACT.PourBegin, key or a, { target })
		end
		if not ok then
			return false, why
		end
		return tools.mix(char, target)
	elseif act == ACT.Equip then
		local h = char:FindFirstChildOfClass(ROBLOX.Humanoid)
		if typeof(a) ~= INSTANCE or not a:IsA(ROBLOX.Tool) or not a:IsDescendantOf(player) then
			return false, R.Gone
		elseif h == nil or not h:IsA(ROBLOX.Humanoid) then
			return false, R.Gone
		end
		(h :: Humanoid):EquipTool(a)
		return true, nil
	end
	return false, R.Gone
end

function ToolServer.connect(
	prepared: Prepared,
	tools: ToolActs.Tools,
	hand: HandServer.Server,
	m: {
		Kit: KitT,
		Hand: HandT,
		TableItems: TableItemsT,
		Interact: InteractT,
		ToolNames: ToolNamesT,
		Scope: ScopeT,
		notice: FoodNotice.Notice?,
	}
): Server
	local Kit, Hand, Scope = m.Kit, m.Hand, m.Scope
	local ACT = m.ToolNames.ACT
	local T, R = Kit.Food.Tools, Hand.REASON
	local limiter = m.Interact.limiter(T.Gaps)
	local result = prepared.result
	local acts: { [string]: boolean } = {}
	for _, act: string in pairs(ACT) do
		acts[act] = true
	end
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, message: string)
		if warned[key] ~= true then
			warned[key] = true
			warn("ToolServer: " .. message)
		end
	end

	local notice = m.notice
	local function answer(player: Player, seq: number, ok: boolean, why: string?)
		result:FireClient(player, seq, ok, why)
		local told = if not ok and why ~= nil then FoodNotice.forHand(why) else nil
		if told == nil then
			return
		elseif notice == nil then
			warnOnce(told, "no notice wired: the " .. told .. " toast is not shown")
			return
		end
		notice.tell(player, told)
	end

	prepared.tools.OnServerEvent:Connect(function(player: Player, seq: any, act: any, ...: any)
		if not finite(seq) or seq ~= math.floor(seq) then
			return
		end
		local char = player.Character
		if char == nil or type(act) ~= "string" or acts[act] ~= true then
			answer(player, seq, false, R.Gone)
			return
		end
		if not limiter.allow(player, act, os.clock()) then
			answer(player, seq, false, R.Rate)
			return
		end
		local ran, ok, why = pcall(dispatch, player, char, act, { ... }, tools, hand, m)
		if not ran then
			warn("ToolServer: " .. act .. " by " .. player.Name .. ": " .. tostring(ok))
			answer(player, seq, false, R.Gone)
			return
		end
		answer(player, seq, ok == true, if ok == true then nil else why)
	end)

	prepared.hooks.equipped = function(char: Model, tool: Tool)
		tools.equip(char, tool)
	end
	prepared.hooks.unequipped = function(char: Model, tool: Tool)
		tools.unequip(char, tool)
	end
	-- a carried drink's entry changed: its Tool's numbers; a bottle a pour ran dry goes once the pour has ended (deferred,
	-- so EatDrinks' pour finishes on its entries first; answer 149)
	prepared.hooks.sync = function(carried)
		if tools.drained(carried) then
			task.defer(tools.drain, carried)
		else
			tools.hold.sync(carried)
		end
	end
	prepared.drops.take = tools.take

	local active: { [Player]: Model } = {}
	local function joined(player: Player)
		local playerScope = Scope.new()
		local charScope = Scope.new()
		-- each character: its StowFood watched, the carried items' Tools given again once its Backpack is there
		local function character(char: Model)
			active[player] = char
			charScope:add(char:GetAttributeChangedSignal(T.StowFoodAttribute):Connect(function()
				tools.stowFood(char, char:GetAttribute(T.StowFoodAttribute) == true)
			end))
			-- the seat the character sits on: the seated tools follow it (a Humanoid may arrive after the character)
			local function seated()
				tools.seat(char, prepared.seatKey(char))
			end
			local function watch(humanoid: Instance?)
				if humanoid == nil or not humanoid:IsA(ROBLOX.Humanoid) then
					return
				end
				charScope:add(humanoid:GetPropertyChangedSignal(ROBLOX.SeatPart):Connect(seated))
				seated()
			end
			local humanoid = char:FindFirstChildOfClass(ROBLOX.Humanoid)
			if humanoid ~= nil then
				watch(humanoid)
			else
				task.defer(function()
					watch(char:WaitForChild(ROBLOX.Humanoid, T.ReissueWait))
				end)
			end
			task.defer(function()
				local backpack = player:WaitForChild(ROBLOX.Backpack, T.ReissueWait)
				if active[player] ~= char or player.Parent ~= Players or player.Character ~= char then
					return
				end
				if backpack == nil or backpack ~= player:FindFirstChildOfClass(ROBLOX.Backpack) then
					warn("ToolServer: " .. player.Name .. " has no Backpack: the carried items get no Tools")
					return
				end
				tools.reissue(player)
			end)
		end
		-- LEFT-HANDED switched: the tool out (ToolHold's applied record) to the new hand
		playerScope:add(player:GetAttributeChangedSignal(Kit.Food.Hand.LeftHandedAttr):Connect(function()
			local char = player.Character
			if char ~= nil then
				tools.hold.regrip(char)
			end
		end))
		playerScope:add(player.CharacterAdded:Connect(function(char: Model)
			charScope:clean()
			character(char)
		end))
		playerScope:add(player.CharacterRemoving:Connect(function(char: Model)
			active[player] = nil
			tools.seat(char, nil)
			charScope:clean()
		end))
		playerScope:add(player.AncestryChanged:Connect(function()
			if player.Parent == nil then
				charScope:clean()
				playerScope:clean()
			end
		end))
		if player.Character ~= nil then
			character(player.Character)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		active[player] = nil
		tools.forget(player)
		prepared.items.forget(player)
		limiter.forget(player)
	end)

	return { collectEmpty = tools.collectEmpty }
end

return table.freeze(ToolServer)
