-- Eating, drinking, pouring and the toast on the server (phase 6b1, decisions 8, 9, 22, e; brief 22 A6 and item 22). The
-- server owns what a diner holds: the character attributes HeldItem, HeldKind and SipAt, and the held model welded under
-- the character as Model "Held" (docs/detail-notes/6b/interfaces.md). Diners are character Models, players' and NPCs'
-- alike, so the NPC runtime calls the same functions a player's click reaches through the Act remote.
-- What lies on a table is TableItems entries (data, Workspace.DalbitFood/Tables/<key> and Settings/<key>): every act
-- works on entries, an entry's place is its Pivot. Holding a glass or a bottle builds a server copy of it from its
-- recipe's full (FoodRecipes, through TableDetail), welded in the hand as "Held" and carrying TableKey and ItemId, and
-- marks the entry Held (the clients hide theirs); a sip or a pour writes the entry's Fill and shows it on the copy; the
-- put-back destroys the copy and clears Held. Food is eaten with chopsticks from the dish where it lies.
--
--   Eat.connect(remotes, Tables, Setting) -> api   publishes Kit.Food.Eat (Eat.publish), binds Toast to remotes.ToastCue,
--       wires remotes.Act (the client's ("pick", key, id) | ("bite") | ("sip") | ("pour", key, id) | ("toast") |
--       ("drop"): key the table's GrillKey, id the entry's name, TableItems.find), puts a held item back when its
--       holder's character goes, and makes the command-bar bridge ServerStorage.DalbitFood.EatCall. The runtime calls it
--       once, with its Tables registry (and Setting, the contract's); remotes is ReplicatedStorage.DalbitFood.Remotes,
--       where it makes Act and ToastCue if they are missing (or a table of them).
--   After connect, for the NPC runtime (each returns true, or false and Interact's reason; an item is an entry):
--   Eat.pick(model, item)        picks up a dish's food with chopsticks (HeldKind Food), a glass or a bottle
--   Eat.bite(model) / Eat.sip(model)   a bite of the held food, a sip of the held glass; the dish or glass empties in
--                                visible stages (FoodModels.setLevel, setFill)
--   Eat.pour(fromModel, toGlass, bottle?)   fills toGlass from the held bottle, or (an NPC with a free hand) from
--                                `bottle` or the fullest bottle at its table; the bottle drops a shot
--   Eat.toast(model)             starts the group toast: everyone seated at the model's table holding a glass, NPC
--                                diners with a free hand picking theirs up (Toast.start)
--   Eat.drop(model)              puts the held item back at its entry's Pivot as it is now: where it was picked up,
--                                or where a move to another table re-laid it (brief 22 item 38; Food also sets the held
--                                copy's TableKey to that table); food goes back to the dish
--   Eat.heldOf(model)            -> HeldKind?, HeldItem?
--   Eat.onAct(fn)                fn(model, act, item) after every act that stands (the meal's bites and sips)
-- An NPC's gesture plays here (Toast.gesture); a player plays their own on their Animator (FoodClient) as they click.
-- The rules are Interact's (ReplicatedStorage.DalbitFood.Interact); Eat.core(world, cfg, Interact, toast) is the logic
-- on a world of functions, which the offline tests drive with stand-ins.
-- ModuleScript at ServerScriptService.DalbitFood.Eat. Mirror of studio/services/ServerScriptService/DalbitFood/Eat.luau
-- in the project folder.
local Eat = {}

-- the functions the command-bar bridge may run
Eat.CALLS = table.freeze({
	pick = true, bite = true, sip = true, pour = true, toast = true, drop = true, heldOf = true, seatInfo = true,
})


local EatHold = require(if script then script.Parent.EatHold else "./EatHold")
local EatFood = require(if script then script.Parent.EatFood else "./EatFood")
local EatDrinks = require(if script then script.Parent.EatDrinks else "./EatDrinks")

-- ---------------------------------------------------------------- the logic

-- world: now(); spawn(fn, ...) (task.spawn); alive(char); isPlayer(char); seatKey(char) -> GrillKey?; tableOf(model) -> GrillKey?; kindOf(model)
-- -> FoodKind | cfg.Piece | nil; holderOf(model) -> char?; distance(char, model); level(model); setLevel(model, level);
-- fill(model); setFill(model, f); item(model); recipeOf(model); hold(char, model) -> held model?; holdFood(char, source)
-- -> held model?; release(char, record); consume(model); setHeld(char, item?, kind?); setSipAt(char, t);
-- play(char, act); seats(key) -> { seat }; occupant(seat) -> char?; glassFor(key, char) -> model?;
-- bottleFor(key, char) -> model?; near(char, radius) -> { char }; seatInfo(seat) -> key?, { seat }
-- toast: a Toast runner ({ start(origin, members, opts), busy(model) })
-- The acts are composed from EatHold (pick, drop, forget, heldOf, seatInfo, onAct), EatFood (bite) and EatDrinks
-- (sip, pour, toast) on one shared act context.
function Eat.core(world, cfg, Interact, toast)
	local api = {}
	local ctx = EatHold.new(world, cfg, Interact)
	EatHold.install(api, ctx)
	EatFood.install(api, ctx)
	EatDrinks.install(api, ctx, toast)
	return api
end

-- ---------------------------------------------------------------- publishing Kit.Food.Eat to the clients

-- The Configuration ReplicatedStorage.DalbitFood.<ConfigName> (replacing an old one): each number, string or boolean
-- of Kit.Food.Eat an attribute; a table's scalar entries as <name>_<key>; the anims as Anim_<act> (Kit.Npc.Anim's ids;
-- an id of 0 or none is left out, as the emotes'); Kit.Food.Grill as GrillJson.
function Eat.publish(folder: Instance, Kit)
	local HttpService = game:GetService("HttpService")
	local V = Kit.Food.Eat
	local old = folder:FindFirstChild(V.ConfigName)
	if old then
		old:Destroy()
	end
	local config = Instance.new("Configuration")
	config.Name = V.ConfigName
	local function scalar(v)
		local t = type(v)
		return t == "number" or t == "string" or t == "boolean"
	end
	for name, value in V do
		if scalar(value) then
			config:SetAttribute(name, value)
		elseif type(value) == "table" and name ~= "Anims" then
			for k, v in value do
				if scalar(v) then
					config:SetAttribute(name .. "_" .. k, v)
				end
			end
		end
	end
	for act, key in V.Anims do
		local id = Kit.Npc.Anim[key]
		if id and id ~= 0 then
			config:SetAttribute("Anim_" .. act, id)
		end
	end
	config:SetAttribute("GrillJson", HttpService:JSONEncode(Kit.Food.Grill))
	config.Parent = folder
	return config
end

-- ---------------------------------------------------------------- the game's wiring

local live = nil

function Eat.connect(remotes, Tables, Setting)
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
	local V = Kit.Food.Eat
	local shared = ReplicatedStorage:WaitForChild(Kit.Food.Menu.Folder) -- ReplicatedStorage.DalbitFood, Menu's
	local Interact = require(shared:WaitForChild("Interact"))
	local Grill = require(shared:WaitForChild("Grill"))
	local FoodModels = require(shared:WaitForChild("FoodModels"))
	local TableItems = require(shared:WaitForChild("TableItems"))
	local TableDetail = require(shared:WaitForChild("TableDetail"))
	local Toast = require(script.Parent:WaitForChild("Toast"))
	-- the held copies are built from the food's full recipes
	require(shared:WaitForChild("FoodRecipes")).register(TableDetail)

	Eat.publish(shared, Kit)
	-- Act and ToastCue in the Remotes Folder, made here when the runtime has not (a table of remotes is used as given)
	if typeof(remotes) == "Instance" then
		for _, name in { V.RemoteAct, V.RemoteToastCue } do
			if not remotes:FindFirstChild(name) then
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = remotes
			end
		end
	end
	local cfg = table.clone(V)
	cfg.Levels = Kit.Food.Models.Levels
	-- ServerStorage.<ServerFolder>: the toast's done event (6c's) and, below, the command-bar bridge
	local serverFolder = ServerStorage:FindFirstChild(V.ServerFolder)
	if not serverFolder then
		serverFolder = Instance.new("Folder")
		serverFolder.Name = V.ServerFolder
		serverFolder.Parent = ServerStorage
	end
	local doneEvent = serverFolder:FindFirstChild(V.ToastEvent)
	if not doneEvent then
		doneEvent = Instance.new("BindableEvent")
		doneEvent.Name = V.ToastEvent
		doneEvent.Parent = serverFolder
	end
	local runner = Toast.bind(remotes[V.RemoteToastCue], {
		anim = Kit.Npc.Anim[V.Anims.toast],
		clink = V.Clink.id,
		lead = V.ToastLead,
		settle = V.ToastSettle,
	}, doneEvent)
	local modules = { V = V, A = Kit.Food.Detail.Attr, Kit = Kit, Tables = Tables, FoodModels = FoodModels,
		Grill = Grill, TableItems = TableItems, TableDetail = TableDetail }
	local world = require(script.Parent:WaitForChild("EatWorld")).new(modules)
	require(script.Parent:WaitForChild("EatHeldModel")).install(world, modules)
	world.gesture = Toast.gesture
	-- Setting is the contract's; the live setting's entries are found under Workspace.DalbitFood/Settings
	local api = Eat.core(world, cfg, Interact, runner)
	live = api

	-- a player's clicks: the act's name, and for pick and pour the entry it is on (its table's key and its id); the
	-- rest is Interact's
	local acts = {}
	for _, a in Interact.ACTS do
		acts[a] = true
	end
	remotes[V.RemoteAct].OnServerEvent:Connect(function(player, act, key, id)
		local char = player.Character
		if not char or type(act) ~= "string" or not acts[act] then
			return
		end
		if act == "pick" or act == "pour" then
			local target = type(key) == "string" and type(id) == "string" and TableItems.find(key, id)
			if not target then
				return
			end
			api[act](char, target)
		else
			api[act](char)
		end
	end)

	-- the held item goes back when the character does (death, respawn, leaving); an NPC's when its model leaves the
	-- place (the NPC runtime may also call Eat.drop as a party leaves)
	local function watch(player: Player)
		player.CharacterRemoving:Connect(function(char)
			api.forget(char)
		end)
		player.CharacterAdded:Connect(function(char)
			local h = char:WaitForChild("Humanoid", 10)
			if h then
				(h :: Humanoid).Died:Once(function()
					api.forget(char)
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	local watched = setmetatable({}, { __mode = "k" })
	api.onAct(function(char, act)
		if act == "pick" and not world.isPlayer(char) and not watched[char] then
			watched[char] = true
			char.AncestryChanged:Connect(function()
				if not char.Parent then
					api.forget(char)
				end
			end)
		end
	end)

	-- the command-bar bridge: a command-bar require is not the game's, so a Play run reaches the live Eat through it
	local old = serverFolder:FindFirstChild(V.CallName)
	if old then
		old:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = V.CallName
	bridge.OnInvoke = function(name, ...)
		assert(Eat.CALLS[name], "EatCall: no call " .. tostring(name))
		return api[name](...)
	end
	bridge.Parent = serverFolder
	return api
end

local function connected()
	assert(live, "Eat: not connected (the runtime calls Eat.connect)")
	return live
end

function Eat.pick(model, item)
	return connected().pick(model, item)
end
function Eat.bite(model)
	return connected().bite(model)
end
function Eat.sip(model)
	return connected().sip(model)
end
function Eat.pour(fromModel, toGlass, bottle)
	return connected().pour(fromModel, toGlass, bottle)
end
function Eat.toast(model)
	return connected().toast(model)
end
function Eat.drop(model)
	return connected().drop(model)
end
function Eat.heldOf(model)
	return connected().heldOf(model)
end
function Eat.onAct(fn)
	return connected().onAct(fn)
end

return Eat
