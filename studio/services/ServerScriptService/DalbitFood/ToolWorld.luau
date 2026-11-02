--!strict
-- The tools' world on Roblox (brief 37): the functions ToolActs and ToolHold read (ToolActs.World), added to Eat's world
-- beside EatHeldModel's held model, EatHandWorld's spots and CarriedItems' entries.
--   A carried item's Tool (item 4: the server makes every one) is made in its owner's Backpack: RequiresHandle false (no
-- Handle, so Roblox's own straight-arm tool pose never plays), CanBeDropped false (a drop is the Tools remote's Drop,
-- ToolDrop's), ManualActivationOnly true (a bite is the Tools remote's Use, never the Tool's own click); its Name the item's key, its
-- ToolTip the menu's name for it (MenuData, the hotbar's name pill); Kit.Food.Tools.ToolAttr's attributes (Id, Kind,
-- BitesLeft, BitesTotal, Fill, Empty, MealKey) for the hotbar; Kit.Food.Tools.BurntAttribute, true on a piece's Tool
-- while its piece is burnt (Grill.state on the entry's Grill attributes, at each dress: answer 28's grimace on the
-- client); and its visible copy as a child Model named
-- Kit.Food.Eat.HeldName (EatHeldModel.toolModel, or a given drink's own builder through toolLook, at
-- Kit.Food.Tools.HeldScale), utensil parts marked Kit.Food.Tools.UtensilAttribute. Equipped, the copy is welded at the
-- hand, the left one for a LEFT-HANDED owner (EatHeldModel.gripModel, seated by its kind's grip), so others see it in
-- hand (answer 46). Each Tool's Equipped and Unequipped call the hooks ToolServer sets, an Unequipped
-- with its owner's character, at most once per Kit.Food.Tools.Gaps.Equip per Tool (ToolFlip: a flip inside the gap
-- waits it out, then the Tool's state then applies, so a burst ends in its real state); a Tool destroyed calls the
-- Unequipped hook at once, so a Tool gone while out (with no Unequipped reaching a Player) never leaves its item held;
-- their connections and any wait go with the Tool.
--   The hold pose (answers 94, 130, 82): Kit.Food.Tools.Anims' Hold (HoldLeft for a LEFT-HANDED player,
-- Kit.Food.Hand.LeftHandedAttr) from Kit.Npc.Anim at Kit.Food.Tools.HoldPriority, looped while a tool is out; an id not
-- uploaded yet is skipped, warned once. Its track is found by its id among the Animator's playing tracks (no Luau table
-- keyed by the character): a stow stops every hold pose playing, an equip with one playing loads no second. A track
-- stopped and still fading out (listed as playing, its WeightTarget 0) is not the pose playing: a stow and an equip in
-- one frame (one Tool replacing another, a pick with a tool out) plays a new track.
--   The servers' empties (answers 29, 81): a laid-back empty vessel's entry carries the CollectionService tag
-- Kit.Food.Tools.EmptyTag and Kit.Food.Tools.SpotKeyAttribute (its table's key); one counts while it lies in a table
-- folder still empty.
--   ToolsResult (seq, ok, reason) on the Remotes ToolServer makes: a refusal the hotbar hears (HANDS FULL).
--
--   ToolWorld.install(world, m) -> Hooks   m: { Kit, Hand, Grill, MenuData, Scope, ToolRules, items (CarriedItems'),
--       result (the ToolsResult RemoteEvent) }; world.pieceOf (EatHandWorld's) reads a piece entry's Grill attributes
--   hooks.equipped(char, tool) / hooks.unequipped(char, tool)   set by ToolServer: a Tool's Equipped and Unequipped
--   hooks.sync(carried)   set by ToolServer: the hold's sync, run when a carried drink's entry changes its Fill, item or
--       recipe (a sip, a pour into it, a shot making it somaek)
--   world.sipsOf(entry, kind) -> number   the sips a full glass of the entry's drink gives (PourRules.sipsKey,
--       ToolRules.sipsFor), or for a bottle's tool (ToolRules.isBottle) the swigs a full bottle gives (ToolRules.swigsFor
--       on Kit.Food.Pour.BottleShots and SwigShots)
-- Values: Kit.Food.Tools (ToolAttr, UtensilAttribute, EmptyTag, SpotKeyAttribute, StowFoodAttribute, Anims,
-- HoldPriority, BurntAttribute, WaterSips, Gaps.Equip), Kit.Food.Eat.Sips, Kit.Food.Pour (WaterItem, BottleShots, SwigShots),
-- Kit.Food.Grill, Kit.Food.Eat (HeldName, TablesFolder, WorkspaceFolder), Kit.Food.Detail.Attr.Fill, Kit.Npc.Anim,
-- Kit.Food.Hand.LeftHandedAttr.
-- ModuleScript at ServerScriptService.DalbitFood.ToolWorld. Mirror of
-- studio/services/ServerScriptService/DalbitFood/ToolWorld.luau.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local CarriedItems = require("./CarriedItems")
local PourRules = require("./PourRules")
local ToolFlip = require("./ToolFlip")
local ToolStore = require("./ToolStore")

type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type HandT = typeof(require(game.ReplicatedStorage.DalbitFood.Hand))
type GrillT = typeof(require(game.ReplicatedStorage.DalbitFood.Grill))
type ScopeT = typeof(require(game.ReplicatedStorage.DalbitFood.Scope))
type ToolRulesT = typeof(require(game.ReplicatedStorage.DalbitFood.ToolRules))
type MenuDataT = typeof(require(game.ReplicatedStorage.DalbitFood.MenuData))
type Carried = ToolStore.Carried

export type Deps = {
	Kit: KitT,
	Hand: HandT,
	Grill: GrillT,
	MenuData: MenuDataT,
	Scope: ScopeT,
	ToolRules: ToolRulesT,
	items: CarriedItems.Items,
	result: RemoteEvent,
}

export type Hooks = {
	equipped: ((char: Model, tool: Tool) -> ())?,
	unequipped: ((char: Model, tool: Tool) -> ())?,
	-- the hold's sync (ToolHold): a carried drink's Tool attributes from its entry, the attributes' one writer
	sync: ((carried: Carried) -> ())?,
}

local ToolWorld = {}

-- Roblox's own names: the classes found on a character and a player
local ROBLOX = table.freeze({
	Humanoid = "Humanoid",
	Animator = "Animator",
	Backpack = "Backpack",
	Tool = "Tool",
	Model = "Model",
})
local ASSET = "rbxassetid://" -- an animation id's content prefix

-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })

-- the tool attributes (ToolAttr) a carried item shows, by name
local function numbers(T: any, tool: Tool, left: number?, total: number?, fill: number?, empty: boolean)
	local N = T.ToolAttr
	tool:SetAttribute(N.BitesLeft, left)
	tool:SetAttribute(N.BitesTotal, total)
	tool:SetAttribute(N.Fill, fill)
	tool:SetAttribute(N.Empty, empty)
end

function ToolWorld.install(world: any, m: Deps): Hooks
	local Kit, items = m.Kit, m.items
	local T, E, A = Kit.Food.Tools, Kit.Food.Eat, Kit.Food.Detail.Attr
	local hooks: Hooks = {}
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, message: string)
		if warned[key] ~= true then
			warned[key] = true
			warn("ToolWorld: " .. message)
		end
	end

	local function humanoid(char: Model?): Humanoid?
		local h = if char ~= nil then char:FindFirstChildOfClass(ROBLOX.Humanoid) else nil
		return if h ~= nil and h:IsA(ROBLOX.Humanoid) then h :: Humanoid else nil
	end

	function world.ownerOf(char: Model?): Player?
		return if char ~= nil then Players:GetPlayerFromCharacter(char) else nil
	end
	function world.characterOf(owner: Player): Model?
		return owner.Character
	end

	-- the Tool's visible copy, welded at the hand: the left for a LEFT-HANDED owner (Kit.Food.Hand.LeftHandedAttr),
	-- read at each grip
	function world.grip(char: Model, carried: Carried): boolean
		local tool = carried.tool
		local model = if tool ~= nil then tool:FindFirstChild(E.HeldName) else nil
		if model == nil or not model:IsA(ROBLOX.Model) then
			warnOnce("noCopy", "a Tool has no " .. E.HeldName .. " copy: nothing shows in hand")
			return false
		end
		local owner = world.ownerOf(char)
		local left = owner ~= nil and owner:GetAttribute(Kit.Food.Hand.LeftHandedAttr) == true
		return world.gripModel(char, carried.entry, model, left)
	end

	-- the hold pose's content ids (both hands'), its tracks found by them on the character's Animator: the Animator
	-- outlives any Luau wrapper of the character, so a stow always finds the playing pose to stop
	local function poseId(key: string): string?
		local id = (Kit.Npc.Anim :: { [string]: number })[key]
		return if id ~= nil and id ~= 0 then ASSET .. id else nil
	end
	local function animatorOf(char: Model): Animator?
		local h = humanoid(char)
		local found = if h ~= nil then h:FindFirstChildOfClass(ROBLOX.Animator) else nil
		return if found ~= nil and found:IsA(ROBLOX.Animator) then found :: Animator else nil
	end
	-- the hold pose tracks playing on the animator: stopped (all but `keep`'s id), and whether one of `keep` plays. A
	-- stopped track stays listed while it fades out, its WeightTarget 0: it is never kept, so an equip right after a
	-- stow plays a new track rather than finding the one fading
	local function stopPoses(animator: Animator, keep: string?): boolean
		local hold, holdLeft = poseId(T.Anims.Hold), poseId(T.Anims.HoldLeft)
		local kept = false
		for _, track in animator:GetPlayingAnimationTracks() do
			local animation: Animation? = track.Animation
			local id = if animation ~= nil then animation.AnimationId else nil
			local fading = track.WeightTarget <= 0
			if id ~= nil and id == keep and not fading then
				kept = true
			elseif id ~= nil and not fading and (id == hold or id == holdLeft) then
				track:Stop()
			end
		end
		return kept
	end

	function world.holdPose(char: Model, on: boolean)
		local animator = animatorOf(char)
		if not on then
			if animator ~= nil then
				stopPoses(animator, nil)
			end
			return
		end
		local owner = world.ownerOf(char)
		local left = owner ~= nil and owner:GetAttribute(Kit.Food.Hand.LeftHandedAttr) == true
		local key = if left then T.Anims.HoldLeft else T.Anims.Hold
		local id = poseId(key)
		if id == nil then
			warnOnce(key, "no Kit.Npc.Anim." .. key .. " yet (an upload): the hold pose is skipped")
			return
		elseif animator == nil then
			warnOnce("animator", "a character has no Animator: the hold pose is skipped")
			return
		elseif stopPoses(animator, id) then
			return -- already playing: never a second track
		end
		local priority = Enum.AnimationPriority:FromName(T.HoldPriority)
		if priority == nil then
			warnOnce(T.HoldPriority, "no Enum.AnimationPriority." .. T.HoldPriority .. ": the hold pose is skipped")
			return
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
		if not ok then
			warnOnce(key .. "load", "the hold pose did not load: " .. tostring(loaded))
			return
		end
		loaded.Priority = priority
		loaded.Looped = true
		loaded:Play()
	end

	function world.unequip(char: Model)
		local h = humanoid(char)
		if h ~= nil then
			h:UnequipTools()
		end
	end
	function world.equip(char: Model, tool: Tool): boolean
		local h = humanoid(char)
		if h == nil or tool.Parent == nil then
			return false
		end
		h:EquipTool(tool)
		return true
	end
	function world.toolOut(char: Model, tool: Tool): boolean
		return tool.Parent == char
	end
	function world.toolAlive(tool: Tool): boolean
		return tool.Parent ~= nil
	end
	function world.stowFood(char: Model): boolean
		return char:GetAttribute(T.StowFoodAttribute) == true
	end

	function world.sipsOf(entry: Instance, kind: string): number
		local P = Kit.Food.Pour
		local recipe = world.recipeOf(entry)
		if m.ToolRules.isBottle(kind) then
			-- a swig draws SwigShots of the bottle's pours (EatDrinks' swig, PourRules.draw)
			return m.ToolRules.swigsFor(PourRules.byRecipe(P.BottleShots, recipe), P.SwigShots)
		end
		local key = PourRules.sipsKey(recipe, world.item(entry), P.WaterItem, T.WaterSips)
		return m.ToolRules.sipsFor(key, Kit.Food.Eat.Sips)
	end

	function world.syncTool(carried: Carried, left: number?, total: number?, fill: number?, empty: boolean)
		local tool = carried.tool
		if tool ~= nil and tool.Parent ~= nil then
			numbers(T, tool, left, total, fill, empty)
		end
	end

	function world.result(owner: Player, seq: number?, ok: boolean, why: string?)
		m.result:FireClient(owner, seq, ok, why)
	end

	world.carry = items.carry
	world.mint = items.mint
	world.mintGiven = items.mintGiven
	world.lay = items.lay

	function world.tagEmpty(entry: Instance, key: string)
		entry:SetAttribute(T.SpotKeyAttribute, key)
		CollectionService:AddTag(entry, T.EmptyTag)
	end
	-- a tagged vessel still lying empty in a table folder (not taken back into a hand)
	function world.isEmptyVessel(vessel: Instance): boolean
		local folder = vessel.Parent
		local tables = if folder ~= nil then folder.Parent else nil
		local fill = vessel:GetAttribute(A.Fill)
		return CollectionService:HasTag(vessel, T.EmptyTag)
			and tables ~= nil
			and tables.Name == E.TablesFolder
			and (type(fill) ~= "number" or fill <= 0)
	end
	function world.untagEmpty(vessel: Instance)
		CollectionService:RemoveTag(vessel, T.EmptyTag)
		vessel:SetAttribute(T.SpotKeyAttribute, nil)
	end

	-- the Tool's name and ToolTip from its item (the menu's name for it)
	local function name(tool: Tool, carried: Carried)
		local item = world.item(carried.entry)
		local found = if type(item) == "string" then m.MenuData.find(m.MenuData.items, item) else nil
		tool.Name = if type(item) == "string" then item else carried.kind
		tool.ToolTip = if found ~= nil then found.name else ""
	end

	-- a drink's Tool follows its entry: a pour into it while it is out (answers 13, 93) fills it again, a shot dropped in
	-- makes it somaek (63); its numbers through the hold's sync (hooks.sync); one connection a Tool, for the entry it
	-- carries now
	local follows: { [Tool]: RBXScriptConnection } = {}
	setmetatable(follows, WEAK)
	local function follow(tool: Tool, carried: Carried)
		local was: RBXScriptConnection? = follows[tool]
		if was ~= nil then
			was:Disconnect()
			follows[tool] = nil
		end
		if not m.ToolRules.isDrink(carried.kind) then
			return
		end
		follows[tool] = carried.entry.AttributeChanged:Connect(function(attr: string)
			if attr ~= A.Fill and attr ~= A.FoodItem and attr ~= A.Recipe then
				return
			end
			if attr == A.FoodItem then
				name(tool, carried)
			end
			local sync = hooks.sync
			if sync == nil then
				warnOnce("noSync", "no hooks.sync yet: a drink Tool's fill and sips stay as they were")
				return
			end
			sync(carried)
		end)
	end

	-- whether a carried piece is burnt (answer 28): its entry's Grill state now; any other kind is not
	local function burnt(carried: Carried): boolean
		if carried.kind ~= m.Hand.ITEM.Piece then
			return false
		end
		local piece = world.pieceOf(carried.entry)
		if piece == nil then
			warnOnce("noPiece", "a piece's entry has no Grill attributes: its Tool is never burnt")
			return false
		end
		return m.Grill.state(piece, world.now(), Kit.Food.Grill) == m.Grill.STATE.Burnt
	end

	-- the Tool's name, its look and its numbers for a carried item
	local function dress(tool: Tool, carried: Carried): boolean
		local entry = carried.entry
		local build = carried.build
		local built = if build ~= nil then build() else nil
		local model = if build ~= nil
			then (if built ~= nil then world.toolLook(built, carried.kind) else nil)
			else world.toolModel(entry, carried.utensil, carried.kind)
		if model == nil then
			return false
		end
		local old = tool:FindFirstChild(E.HeldName)
		if old ~= nil then
			old:Destroy()
		end
		model.Name = E.HeldName
		name(tool, carried)
		follow(tool, carried)
		local N = T.ToolAttr
		tool:SetAttribute(N.Id, entry.Name)
		tool:SetAttribute(N.Kind, carried.kind)
		tool:SetAttribute(N.MealKey, carried.mealKey)
		tool:SetAttribute(T.BurntAttribute, burnt(carried))
		model.Parent = tool
		return true
	end

	-- the Tool's Equipped and Unequipped, to ToolServer's hooks, at most once per T.Gaps.Equip (ToolFlip: the client
	-- equips at any rate, and each flip applied welds or unwelds the held copy); a flip inside the gap waits out the rest
	-- of it, then the Tool's state then applies. Destroying reaches the unequipped hook at once and ends any wait. The
	-- unequipped hook gets the owner's character (the Tool may have no Player ancestor by then); for a Tool the tools let
	-- go of first (eaten, put back, dropped) the hook finds no carried item and does nothing. Gone with the Tool
	local function watch(tool: Tool, owner: Player)
		-- told: the state last applied, at toldAt (os.clock; nil before the first); waiting: the look due once the gap
		-- has passed
		local rec = { told = false, toldAt = nil :: number?, waiting = nil :: thread? }
		local function unequipped()
			local char = owner.Character
			local fn = hooks.unequipped
			if fn ~= nil and char ~= nil then
				fn(char, tool)
			end
		end
		local function equipped()
			local char = tool.Parent
			local fn = hooks.equipped
			if fn == nil or char == nil or not char:IsA(ROBLOX.Model) then
				warnOnce("noEquipHook", "a Tool's equip found no hook or no character: its copy is not in hand")
				return
			end
			fn(char :: Model, tool)
		end
		local function sync()
			local char = tool.Parent
			local want = char ~= nil and char == owner.Character
			local now = os.clock()
			local step, wait = ToolFlip.flip(want, rec.told, rec.toldAt, now, T.Gaps.Equip, rec.waiting ~= nil)
			if step == ToolFlip.STEP.Apply then
				rec.told, rec.toldAt = want, now
				if want then
					equipped()
				else
					unequipped()
				end
			elseif step == ToolFlip.STEP.Wait then
				rec.waiting = task.delay(wait, function()
					rec.waiting = nil
					sync()
				end)
			end
		end
		local scope = m.Scope.new()
		scope:add(tool.Equipped:Connect(sync))
		scope:add(tool.Unequipped:Connect(sync))
		scope:add(tool.Destroying:Connect(function()
			local waiting = rec.waiting
			if waiting ~= nil then
				rec.waiting = nil
				task.cancel(waiting)
			end
			unequipped()
			local f: RBXScriptConnection? = follows[tool]
			if f ~= nil then
				f:Disconnect()
				follows[tool] = nil
			end
			scope:clean()
		end))
	end

	function world.makeTool(carried: Carried): Tool?
		local owner: Player = carried.owner
		local backpack = owner:FindFirstChildOfClass(ROBLOX.Backpack)
		if backpack == nil then
			warnOnce("backpack", owner.Name .. " has no Backpack: a carried item has no Tool")
			return nil
		end
		local tool = Instance.new("Tool")
		tool.RequiresHandle = false
		tool.CanBeDropped = false
		tool.ManualActivationOnly = true
		if not dress(tool, carried) then
			tool:Destroy()
			return nil
		end
		watch(tool, owner)
		tool.Parent = backpack
		return tool
	end
	function world.retool(tool: Tool, carried: Carried): boolean
		return tool.Parent ~= nil and dress(tool, carried)
	end
	function world.dropTool(tool: Tool)
		tool:Destroy()
	end

	return hooks
end

return table.freeze(ToolWorld)
