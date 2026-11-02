--!strict
-- The dropped food and drink items on Roblox (brief 37 T7, answers 11, 12, 31, 47, 48, 50, 60, 66, 67): the world
-- functions ToolActs' drop reads (park, dropItem, spillPoint), added to Eat's world, and each loose item's life. DropRules decides
-- the limit and the tidy-away; ToolActs decides what drops, spills and is taken.
--   park(entry): a dropped item's entry leaves its owner's carried folder for ServerStorage.<Kit.Food.Tools.DroppedFolder>,
-- so it outlives a leaving dropper and no longer counts as carried (the MOON meal's count).
--   spillPoint(char, carried): where the item would land from the hand (DropPlace.ground), for a soju or beer bottle
-- that spills: ToolActs lays its puddle there and the bottle goes, never lying empty (brief 37 answer 149).
--   dropItem(char, carried, spills): the loose item is the Tool's own copy (its look and trims) taken out of the Tool, or,
-- for a drink that spills, a copy built again from its entry with its Fill at 0 (an empty glass), set where the copy was
-- in the hand, at its table size (EatHeldModel.toolScale back from Kit.Food.Tools.HeldScale). Every part unanchored,
-- with mass and colliding, simulated by the server (so it lands on what the server holds, the street included when it
-- rolls off the junction: DropPlace.ground), thrown ahead of the player at
-- Kit.Food.Tools.DropToss and turning at DropSpin, in Workspace.<DropsFolder>. Over a table it lies loose on the top,
-- never as that table's food. Its ProximityPrompt (on the copy's PrimaryPart, in Roblox's default style, so
-- HousePrompts draws it in the house look) reads DropRules.promptText(TakeWord, the Tool's ToolTip: the menu's name),
-- within TakeReach. It returns where the item lands (DropPlace.ground under the hand), the spill's point.
--   Each player keeps at most DropMax loose items (DropRules.add: the oldest goes); each goes after DropSeconds untaken
-- (DropRules.isExpired); one whose parts leave the Workspace (fallen past FallenPartsDestroyHeight) goes too. A gone
-- item's entry goes with it.
--   TAKE: the prompt's Triggered calls drops.take (ToolServer sets it to ToolActs' take) with the item's Dropped record;
-- taken, the model goes and the entry stays the taker's. Refused (HANDS FULL at Kit.Food.Tools.Max), the item stays and
-- its prompt still shows (answer 60).
--
--   ToolDrop.install(world, m) -> Drops   m: { Kit, TableItems, Scope, DropRules, place (DropPlace's) }
--   drops.take: ((char, dropped) -> (boolean, string?))?   set by ToolServer.connect
-- Connections: each loose item's (its prompt, its parts leaving) last as long as it; none outlives it.
-- Types: Deps, Drops.
-- Values: Kit.Food.Tools (DroppedFolder, DropsFolder, DropToss, DropSpin, TakeReach, TakeWord, DropMax, DropSeconds),
-- Kit.Food.Eat.HeldName, Kit.Food.Hand.Root.
-- ModuleScript at ServerScriptService.DalbitFood.ToolDrop. Mirror of
-- studio/services/ServerScriptService/DalbitFood/ToolDrop.luau.
local ServerStorage = game:GetService("ServerStorage")

local DropPlace = require("./DropPlace")
local EatNames = require("./EatNames")
local ToolActs = require("./ToolActs")
local ToolStore = require("./ToolStore")

type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type TableItemsT = typeof(require(game.ReplicatedStorage.DalbitFood.TableItems))
type ScopeT = typeof(require(game.ReplicatedStorage.DalbitFood.Scope))
type DropRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.DropRules))
type Carried = ToolStore.Carried

export type Deps = {
	Kit: KitT,
	TableItems: TableItemsT,
	Scope: ScopeT,
	DropRules: DropRulesT,
	place: DropPlace.Place,
}

export type Drops = {
	take: ((char: Model, dropped: ToolActs.Dropped) -> (boolean, string?))?,
}

-- one loose item: its id, its dropper's UserId, its entry and model, what a take reads, and the cleanup of its
-- connections
type Loose = {
	id: string,
	owner: number,
	entry: Instance,
	model: Model,
	dropped: ToolActs.Dropped,
	clean: () -> (),
}

local ToolDrop = {}

-- Roblox's own class names
local CLASS = table.freeze({ Folder = "Folder", Model = "Model", BasePart = "BasePart", Player = "Player" })

-- the folder of that name under parent, made when missing
local function folder(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found ~= nil then
		return found
	end
	local made = Instance.new(CLASS.Folder)
	made.Name = name
	made.Parent = parent
	return made
end

-- every part of the model loose, with mass, colliding; the hand's weld gone
local function loosen(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA(CLASS.BasePart) then
			local p = d :: BasePart
			p.Anchored = false
			p.Massless = false
			p.CanCollide = true
			p.CanQuery = true
		end
		if d.Name == EatNames.PART.HeldGrip then
			d:Destroy()
		end
	end
end

function ToolDrop.install(world: any, m: Deps): Drops
	local Kit, TableItems, DropRules = m.Kit, m.TableItems, m.DropRules
	local T, E = Kit.Food.Tools, Kit.Food.Eat
	local drops: Drops = {}
	local lists: { [number]: { any } } = {}
	local live: { [string]: Loose } = {}
	local made = 0
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, message: string)
		if warned[key] ~= true then
			warned[key] = true
			warn("ToolDrop: " .. message)
		end
	end

	-- the loose item goes; its entry too, unless a take made it someone's
	local function remove(id: string, taken: boolean)
		local l = live[id]
		if l == nil then
			return
		end
		live[id] = nil
		local list = lists[l.owner]
		if list ~= nil then
			for i, d in list do
				if d.id == id then
					table.remove(list, i)
					break
				end
			end
		end
		l.clean()
		l.model:Destroy()
		if not taken and l.entry.Parent ~= nil then
			TableItems.remove(l.entry)
		end
	end

	function world.park(entry: Instance): boolean
		return TableItems.rehome(entry, folder(ServerStorage, T.DroppedFolder))
	end

	-- the model the item lies as, back at its table size (world.toolScale): the Tool's copy, or (a spilled drink) one
	-- built again from its entry, now empty
	local function lookOf(carried: Carried, copy: Instance?, spills: boolean): Model?
		local model: Instance? = nil
		if copy ~= nil and copy:IsA(CLASS.Model) and not spills then
			model = copy
		else
			local build = carried.build
			local built = if build ~= nil then build() else nil
			model = if build ~= nil
				then (if built ~= nil then world.toolLook(built, carried.kind) else nil)
				else world.toolModel(carried.entry, carried.utensil, carried.kind)
		end
		if model == nil or not model:IsA(CLASS.Model) then
			return nil
		end
		world.toolScale(model, 1)
		return model :: Model
	end

	-- the prompt, the parts leaving and the tidy-away, for a loose item now in the Workspace
	local function watch(l: Loose, primary: BasePart, name: string)
		local scope = m.Scope.new()
		l.clean = function()
			scope:clean()
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = DropRules.promptText(T.TakeWord, name)
		prompt.ObjectText = ""
		prompt.MaxActivationDistance = T.TakeReach
		prompt.RequiresLineOfSight = false
		prompt.Parent = primary
		scope:add(prompt.Triggered:Connect(function(player: Player)
			local take, char = drops.take, player.Character
			if live[l.id] ~= l or char == nil then
				return
			end
			if take == nil then
				warnOnce("take", "no take wired: a dropped item can't be taken")
				return
			end
			local ok = take(char, l.dropped)
			if ok then
				remove(l.id, true)
			end
		end))
		scope:add(primary.AncestryChanged:Connect(function()
			if not primary:IsDescendantOf(workspace) then
				remove(l.id, false)
			end
		end))
		local at = os.clock()
		task.delay(T.DropSeconds, function()
			if live[l.id] == l and DropRules.isExpired({ id = l.id, at = at }, os.clock(), T.DropSeconds) then
				remove(l.id, false)
			end
		end)
		local kept, removed = DropRules.add(lists[l.owner] or {}, { id = l.id, at = at }, T.DropMax)
		lists[l.owner] = kept
		for _, d in removed do
			remove(d.id, false)
		end
	end

	-- the item thrown from where it was in the hand, simulated by the server
	local function toss(model: Model, primary: BasePart, from: CFrame, root: BasePart?)
		model:PivotTo(from)
		model.Parent = folder(workspace, T.DropsFolder)
		local assembly: BasePart? = primary.AssemblyRootPart
		local rootPart = if assembly ~= nil then assembly else primary
		local ok, why = pcall(rootPart.SetNetworkOwner, rootPart, nil)
		if not ok then
			warnOnce("owner", "a dropped item stays with Roblox's physics owner: " .. tostring(why))
		end
		local ahead = if root ~= nil then root.CFrame else from
		primary.AssemblyLinearVelocity = ahead.LookVector * T.DropToss
		primary.AssemblyAngularVelocity = ahead.RightVector * T.DropSpin
	end

	-- where a dropped item falls from: the Tool's copy in the hand, else the character's root; the copy and the root
	local function fallFrom(char: Model, carried: Carried): (CFrame?, Instance?, BasePart?)
		local tool = carried.tool
		local copy = if tool ~= nil then tool:FindFirstChild(E.HeldName) else nil
		local found = char:FindFirstChild(Kit.Food.Hand.Root)
		local root = if found ~= nil and found:IsA(CLASS.BasePart) then found :: BasePart else nil
		local from = if copy ~= nil and copy:IsA(CLASS.Model)
			then (copy :: Model):GetPivot()
			elseif root ~= nil then root.CFrame
			else nil
		return from, copy, root
	end

	function world.spillPoint(char: Model, carried: Carried): Vector3?
		local from = fallFrom(char, carried)
		if from == nil then
			warnOnce("spillFrom", "a spilled drop with no hand or root to fall from: no puddle")
			return nil
		end
		return m.place.ground(from.Position, { char })
	end

	function world.dropItem(char: Model, carried: Carried, spills: boolean): (boolean, Vector3?)
		local tool = carried.tool
		local from, copy, root = fallFrom(char, carried)
		local owner = carried.owner
		if from == nil or owner == nil or not owner:IsA(CLASS.Player) then
			warnOnce("from", "a drop with no hand or root to fall from: it stays carried")
			return false, nil
		end
		local fill = world.fill(carried.entry)
		if spills then
			world.setFill(carried.entry, 0)
		end
		local model = lookOf(carried, copy, spills)
		local primary = if model ~= nil then model.PrimaryPart else nil
		if model == nil or primary == nil then
			if spills then
				world.setFill(carried.entry, fill)
			end
			warnOnce("look", "a dropped " .. carried.kind .. " has no model to lie as: it stays carried")
			return false, nil
		end
		made += 1
		local name = if tool ~= nil then tool.ToolTip else ""
		local l: Loose = {
			id = tostring(made),
			owner = (owner :: Player).UserId,
			entry = carried.entry,
			model = model,
			dropped = {
				entry = carried.entry,
				kind = carried.kind,
				utensil = carried.utensil,
				mealKey = carried.mealKey,
				build = carried.build,
			},
			clean = function() end,
		}
		loosen(model)
		toss(model, primary, from, root)
		live[l.id] = l
		watch(l, primary, name)
		return true, m.place.ground(from.Position, { model, char })
	end

	return drops
end

return table.freeze(ToolDrop)
