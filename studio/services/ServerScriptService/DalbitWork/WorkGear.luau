--!strict
-- WorkGear: a role kit's work Tools on the server (brief 61 items 88 and 103; mech-design.md sections 2 and 4): it makes,
-- gives, reissues and takes back the Tools of the player's chip, and welds each one's model in the grip hand.
-- ModuleScript at ServerScriptService.DalbitWork.WorkGear; Work.server starts it.
--
-- The kit is WorkGearRules.liveKit(chip): for a chip live this slice (WorkGearRules.liveChips), the tools of its verbs
-- worked with tools (WorkGearConfig.Live); any other chip gets none. Every Shift event (Work's BindableEvent: ClockIn,
-- ClockOut, so a clock-out, the idle clock-out, a lost shift and a renewed one alike) sets the player's Tools to the
-- kit of the shift they hold now (WorkGearPlan.diff: a renewed shift on the same chip changes nothing). A new character
-- on shift gets the kit again; leaving drops the player's record. Each Tool goes in the Backpack in the kit's order:
-- RequiresHandle false, ManualActivationOnly true, CanBeDropped false, Name its key and ToolTip its word
-- (WorkGearConfig.Tools), Kit.Food.Tools.GearAttribute set to ToolNames.GEAR.Work (the hotbar's WORK tone, never counted
-- toward the food's Max, the food hand stands down), and WorkGearNames.Attr's Gear (true) and Tool (its key).
--
-- The model: an invisible root at the fist (Kit.Detail.CARRIER_T on a side) and the tool's parts welded to it in the
-- tool's frame (WorkGearConfig: y up the handle, -z ahead), each part's finish Kit.Palette's entry by its key. TRAY is
-- the walnut board (FoodModels.tray, Kit.Food.Models.Tray; its board FoodNames.TRAY.Base) resting on the fist
-- (WorkGearPlan.trayAt). TONGS is the steel pair (Kit.Food.Hand.Tools.Tongs' size and finish), or, for a player whose
-- profile owns the JADE TONGS (ProfileApi.read(player).owns(WorkGearPlan.FLAIR's id)), that flair (ProfileParts.flair
-- with the session's meshes) scaled to the steel pair's length, its hinge end at the fist. Every part is unanchored,
-- massless and never collides, touches or is queried (the WorkTools aim ray passes through).
--
-- In hand: the model rides in its Tool only while its weld is made. Equipped and Unequipped apply at most once per
-- Kit.Food.Tools.Gaps.Equip per Tool (ToolFlip; a flip inside the gap waits it out, then the Tool's state then
-- applies). The root is welded at the grip hand's attachment (WorkGearPlan.hand: the left for a LEFT-HANDED player,
-- Kit.Food.Hand.LeftHandedAttr, read at each equip; Kit.Food.Eat's names), tipped forward by the tool's grip.pitch,
-- and ToolPose's hold pose plays; put away, the weld goes and the pose stops unless another Tool is in hand.
--
-- The TRAY's set: TRAY out calls StaffBus.unstow(player) and TRAY put away StaffBus.stow(player, tool) at once, on the
-- Tool's own Equipped and Unequipped (Life's TrayCarry hand rides inside the Tool while stowed). Taking the TRAY back,
-- and the character's removal with a set stowed in it, unstow first, so the set outlives the Tool and the next
-- character's TRAY picks it up. The tray flag (ToolPose.ATTR.Tray on the character) is LifeHands': while it is set the
-- TRAY's own board hides, and when it clears with a work Tool in hand the hold pose plays again.
--
--   WorkGear.start(deps) -> Gear     deps: Deps below. gear.destroy() takes every kit back and ends every connection
--   WorkGear.held(player) -> string?  the key of the work Tool the character has in hand now (its Attr.Tool), or nil;
--                                    read from the Tool itself, so it needs no start
--   WorkGear.tool(player, key) -> Tool?   the player's work Tool of that key, in hand or in the Backpack, or nil
-- Types: Deps, Gear.
-- Values: Kit.Food.Tools (GearAttribute, Anims' Hold and HoldLeft, HoldPriority, Gaps.Equip), Kit.Food.Hand
-- (LeftHandedAttr, Tools.Tongs), Kit.Food.Eat (GripPart, GripPartR6, GripPartLeft, GripPartLeftR6, GripAttachment,
-- GripAttachmentLeft), Kit.Food.Models.Tray.T, Kit.Detail.CARRIER_T, Kit.Npc.Anim, Kit.Palette.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local FoodModels = require(ReplicatedStorage.DalbitFood.FoodModels)
local ToolNames = require(ReplicatedStorage.DalbitFood.ToolNames)
local ProfileMeshes = require(ReplicatedStorage.DalbitProfile.ProfileMeshes)
local ProfileParts = require(ReplicatedStorage.DalbitProfile.ProfileParts)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkGearConfig = require(ReplicatedStorage.DalbitWork.WorkGearConfig)
local WorkGearNames = require(ReplicatedStorage.DalbitWork.WorkGearNames)
local WorkGearRules = require(ReplicatedStorage.DalbitWork.WorkGearRules)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local FoodNames = require(ServerScriptService.DalbitFood.FoodNames)
local ToolFlip = require(ServerScriptService.DalbitFood.ToolFlip)
local ToolPose = require(ServerScriptService.DalbitFood.ToolPose)
local WorkGearPlan = require("./WorkGearPlan")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type CatalogueT = typeof(require(ServerStorage.DalbitBuild.Catalogue))
type ProfileApiT = typeof(require(ServerScriptService.DalbitProfile.ProfileApi))
type StaffBusT = typeof(require(ServerScriptService.DalbitNpcs.StaffBus))

export type Deps = {
	Kit: KitT,
	Catalogue: CatalogueT,
	W: WorkConfig.Config,
	chipOf: (player: Player) -> string?, -- the chip of the shift the player holds now, nil off shift
	shift: BindableEvent, -- Work's Shift event (WorkRemotes' shift)
	profile: ProfileApiT,
	staffBus: StaffBusT,
	say: SayOnce.Say,
}
export type Gear = {
	destroy: () -> (),
}

-- one Tool: its model (in the Tool only while welded in hand), the hand weld, ToolFlip's told state and the Tool's
-- connections
type Held = {
	key: string,
	tool: Tool,
	model: Model,
	root: BasePart,
	weld: Weld?,
	told: boolean,
	toldAt: number?,
	waiting: thread?,
	dropped: boolean,
	conns: { RBXScriptConnection },
}
-- a player on shift: the kit's keys in order, its Tools by key, the character's watch and the player's
type Record = { kit: { string }, held: { [string]: Held }, charScope: Scope.Scope, scope: Scope.Scope }

local Names = WorkGearNames
local Attr = Names.Attr
-- Roblox's class names made or found here
local CLASS = table.freeze({
	Tool = "Tool",
	Backpack = "Backpack",
	Model = "Model",
	Part = "Part",
	Weld = "Weld",
	BasePart = "BasePart",
	Attachment = "Attachment",
})
local QUARTER = math.pi / 2 -- a quarter turn (a cylinder's roll, the flair's length to the handle, the tray flat)

local WorkGear = {}

local function isWorkTool(inst: Instance): boolean
	return inst:IsA(CLASS.Tool) and inst:GetAttribute(Attr.Gear) == true
end

function WorkGear.held(player: Player): string?
	local char = player.Character
	if char == nil then
		return nil
	end
	for _, child in char:GetChildren() do
		if isWorkTool(child) then
			local key = child:GetAttribute(Attr.Tool)
			return if type(key) == "string" then key else nil
		end
	end
	return nil
end

function WorkGear.tool(player: Player, key: string): Tool?
	local places: { Instance? } = { player.Character, player:FindFirstChildOfClass(CLASS.Backpack) }
	for _, place in places do
		if place ~= nil then
			for _, child in place:GetChildren() do
				if isWorkTool(child) and child:GetAttribute(Attr.Tool) == key then
					return child :: Tool
				end
			end
		end
	end
	return nil
end

local function vec(v: { number }): Vector3
	return Vector3.new(v[1], v[2], v[3])
end

-- every part of a held model: unanchored, weightless, never colliding, touching or queried
local function loosen(model: Model)
	for _, p in model:GetDescendants() do
		if p:IsA(CLASS.BasePart) then
			local part = p :: BasePart
			part.Anchored = false
			part.Massless = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = false
		end
	end
end

-- each part welded to the root where it stands now (the root at the tool frame's origin)
local function weldAll(model: Model, root: BasePart)
	for _, p in model:GetDescendants() do
		if p:IsA(CLASS.BasePart) and p ~= root then
			local part = p :: BasePart
			local weld = Instance.new(CLASS.Weld) :: Weld
			weld.Part0 = root
			weld.Part1 = part
			weld.C0 = root.CFrame:Inverse() * part.CFrame
			weld.Parent = part
		end
	end
end

-- builds a tool's model for a player, read from Kit and the config; every visible part in the tool's frame
local function builder(d: Deps)
	local Kit = d.Kit
	local palette = Kit.Palette :: { [string]: { any } }
	local tongs = Kit.Food.Hand.Tools.Tongs

	local function partFor(model: Model, shape: WorkGearPlan.Shape, finish: { any }, name: string)
		local p = Instance.new(CLASS.Part) :: Part
		p.Name = name
		if shape.roll then
			p.Shape = Enum.PartType.Cylinder
		end
		p.Size = vec(shape.size)
		p.CFrame = CFrame.new(vec(shape.at)) * (if shape.roll then CFrame.Angles(0, 0, QUARTER) else CFrame.identity)
		Kit.finish(p, finish, { decor = true, CastShadow = false })
		p.Parent = model
	end

	local function fromParts(model: Model, key: string, spec: WorkGearConfig.ToolSpec)
		for _, part in spec.parts do
			local finish = palette[part.finish]
			if finish == nil then
				d.say(
					"finish:" .. part.finish,
					"WorkGear: no Kit.Palette." .. part.finish .. ": a part of " .. key .. " is left out"
				)
			else
				partFor(model, WorkGearPlan.shape(part), finish, key)
			end
		end
	end

	local function steel(model: Model, key: string)
		for _, shape in WorkGearPlan.steelTongs(tongs) do
			partFor(model, shape, tongs.Finish, key)
		end
	end

	-- the flair, scaled to the steel pair's length, its -X (hinge) end at the fist and its length up the handle
	local function flair(model: Model, key: string, id: string): boolean
		local built = ProfileParts.flair(id, Kit, d.Catalogue, ProfileMeshes.session())
		if built == nil then
			d.say("flair:" .. id, "WorkGear: " .. id .. " builds no flair: the steel " .. key .. " are issued")
			return false
		end
		local cf, size = built:GetBoundingBox()
		local scale = WorkGearPlan.fit(size.X, tongs.L)
		if scale == nil then
			d.say(
				"flairSize:" .. id,
				"WorkGear: " .. id .. "'s flair has no length: the steel " .. key .. " are issued"
			)
			built:Destroy()
			return false
		end
		built:ScaleTo(built:GetScale() * scale)
		local minX = (cf.X - size.X / 2) * scale
		built:PivotTo(CFrame.Angles(0, 0, QUARTER) * CFrame.new(-minX, 0, 0))
		for _, p in built:GetChildren() do
			p.Parent = model
		end
		built:Destroy()
		return true
	end

	-- the JADE TONGS' id when the player's profile owns them now, else nil
	local function ownedFlair(player: Player, key: string): string?
		local id = WorkGearPlan.FLAIR[key]
		if id == nil then
			return nil
		elseif (d.Catalogue.Items :: { [string]: any })[id] == nil then
			d.say("flairId:" .. id, "WorkGear: the Catalogue has no " .. id .. ": every player gets the steel " .. key)
			return nil
		end
		local read = d.profile.read(player)
		return if read ~= nil and read.owns(id) then id else nil
	end

	local function tray(model: Model)
		local holder = Instance.new(CLASS.Model)
		local built = FoodModels.tray(holder, 0, 0, 0, 0).model :: Model
		local board = built:FindFirstChild(FoodNames.TRAY.Base)
		if board ~= nil and board:IsA(CLASS.BasePart) then
			built.PrimaryPart = board :: BasePart
			built:PivotTo(CFrame.new(vec(WorkGearPlan.trayAt(Kit.Food.Models.Tray.T))) * CFrame.Angles(QUARTER, 0, 0))
		else
			d.say("trayBoard", "WorkGear: the walnut tray has no part: the TRAY shows nothing in hand")
		end
		for _, p in built:GetChildren() do
			p.Parent = model
		end
		holder:Destroy()
	end

	return function(player: Player, key: string, spec: WorkGearConfig.ToolSpec): (Model, BasePart)
		local model = Instance.new(CLASS.Model) :: Model
		model.Name = key
		local root = Instance.new(CLASS.Part) :: Part
		root.Name = key
		root.Size = Vector3.one * Kit.Detail.CARRIER_T
		root.Transparency = 1
		root.CFrame = CFrame.identity
		root.Parent = model
		model.PrimaryPart = root
		if spec.kitModel == Names.KitModel.Tray then
			tray(model)
		elseif spec.kitModel == Names.KitModel.Tongs then
			local id = ownedFlair(player, key)
			if id == nil or not flair(model, key, id) then
				steel(model, key)
			end
		else
			fromParts(model, key, spec)
		end
		weldAll(model, root)
		loosen(model)
		return model, root
	end
end

function WorkGear.start(d: Deps): Gear
	local Kit = d.Kit
	local T = Kit.Food.Tools
	local build = builder(d)
	local pose = ToolPose.new({
		ids = Kit.Npc.Anim :: { [string]: number },
		hold = T.Anims.Hold,
		holdLeft = T.Anims.HoldLeft,
		priority = T.HoldPriority,
	}, "WorkGear")
	local records: { [Player]: Record } = {}
	local scope = Scope.new()

	local function isLeft(player: Player): boolean
		return player:GetAttribute(Kit.Food.Hand.LeftHandedAttr) == true
	end

	-- the grip hand and the fist on it (the grip attachment's position in the hand's axes, else its centre)
	local function gripOf(player: Player, char: Model): (BasePart?, Vector3)
		local hand = WorkGearPlan.hand(isLeft(player), Kit.Food.Eat)
		for _, name in hand.parts do
			local part = char:FindFirstChild(name)
			if part ~= nil and part:IsA(CLASS.BasePart) then
				local at = part:FindFirstChild(hand.attachment)
				if at ~= nil and at:IsA(CLASS.Attachment) then
					return part :: BasePart, (at :: Attachment).Position
				end
				d.say("noGrip", "WorkGear: a hand has no grip attachment: work tools are held at its centre")
				return part :: BasePart, Vector3.zero
			end
		end
		return nil, Vector3.zero
	end

	local function anyOtherOut(char: Model, except: Tool): boolean
		for _, child in char:GetChildren() do
			if child:IsA(CLASS.Tool) and child ~= except then
				return true
			end
		end
		return false
	end

	-- whether the TRAY's board shows: in hand, and no tray set held
	local function showModel(h: Held, char: Model?)
		local hidden = h.key == Names.Tool.Tray and char ~= nil and ToolPose.trayHeld(char)
		h.model.Parent = if h.weld ~= nil and not hidden then h.tool else nil
	end

	local function stowCall(player: Player, h: Held, out: boolean)
		if h.key ~= Names.Tool.Tray then
			return
		end
		local bus = d.staffBus
		local unstow, stow = bus.unstow, bus.stow
		if out and unstow ~= nil then
			unstow(player)
		elseif not out and stow ~= nil then
			stow(player, h.tool)
		else
			d.say("noStow", "WorkGear: StaffBus has no stow or unstow (Life not running): a TRAY set is not moved")
		end
	end

	local function putAway(player: Player, h: Held)
		local char = player.Character
		if h.weld ~= nil then
			h.weld:Destroy()
			h.weld = nil
		end
		showModel(h, char)
		if char ~= nil and not anyOtherOut(char, h.tool) then
			pose.hold(char, false, isLeft(player))
		end
	end

	local function takeOut(player: Player, h: Held, char: Model)
		local hand, fist = gripOf(player, char)
		if hand == nil then
			d.say("noHand", "WorkGear: a character has no grip hand: a work tool shows nothing in hand")
			return
		end
		local spec = WorkGearConfig.Tools[h.key]
		local weld = Instance.new(CLASS.Weld) :: Weld
		weld.Part0 = hand
		weld.Part1 = h.root
		weld.C0 = CFrame.new(fist) * CFrame.Angles(-math.rad(spec.grip.pitch), 0, 0)
		weld.Parent = h.root
		h.weld = weld
		showModel(h, char)
		pose.hold(char, true, isLeft(player))
	end

	-- the Tool's state applied at most once per gap (ToolFlip)
	local function sync(player: Player, h: Held)
		local char = h.tool.Parent
		local want = char ~= nil and char == player.Character
		local now = os.clock()
		local step, wait = ToolFlip.flip(want, h.told, h.toldAt, now, T.Gaps.Equip, h.waiting ~= nil)
		if step == ToolFlip.STEP.Apply then
			h.told, h.toldAt = want, now
			if want then
				takeOut(player, h, char :: Model)
			else
				putAway(player, h)
			end
		elseif step == ToolFlip.STEP.Wait then
			h.waiting = task.delay(wait, function()
				h.waiting = nil
				sync(player, h)
			end)
		end
	end

	-- the Tool and its model gone, its connections first (no Unequipped stows into a Tool going away); a TRAY's stowed
	-- set comes back to the body first (StaffBus.unstow), so it outlives the Tool
	local function drop(player: Player, h: Held)
		h.dropped = true
		local waiting = h.waiting
		if waiting ~= nil then
			h.waiting = nil
			task.cancel(waiting)
		end
		for _, c in h.conns do
			c:Disconnect()
		end
		table.clear(h.conns)
		if h.key == Names.Tool.Tray and h.tool.Parent ~= nil then
			stowCall(player, h, true)
		end
		h.model:Destroy()
		h.tool:Destroy()
	end

	local fill: (player: Player, rec: Record) -> ()

	local function make(player: Player, rec: Record, key: string): Held?
		local spec = WorkGearConfig.Tools[key]
		local backpack = player:FindFirstChildOfClass(CLASS.Backpack)
		if spec == nil or backpack == nil then
			d.say("make:" .. key, "WorkGear: no tool " .. key .. " or no Backpack: a work Tool is not given")
			return nil
		end
		local tool = Instance.new(CLASS.Tool) :: Tool
		tool.Name = key
		tool.ToolTip = spec.word
		tool.RequiresHandle = false
		tool.ManualActivationOnly = true
		tool.CanBeDropped = false
		tool:SetAttribute(T.GearAttribute, ToolNames.GEAR.Work)
		tool:SetAttribute(Attr.Gear, true)
		tool:SetAttribute(Attr.Tool, key)
		local model, root = build(player, key, spec)
		local h: Held = {
			key = key,
			tool = tool,
			model = model,
			root = root,
			weld = nil,
			told = false,
			toldAt = nil,
			waiting = nil,
			dropped = false,
			conns = {},
		}
		table.insert(
			h.conns,
			tool.Equipped:Connect(function()
				stowCall(player, h, true)
				sync(player, h)
			end)
		)
		table.insert(
			h.conns,
			tool.Unequipped:Connect(function()
				stowCall(player, h, false)
				sync(player, h)
			end)
		)
		-- the TRAY's set follows the Tool at once (a stale stow makes the next carry take nothing); the weld and the pose
		-- follow it at most once per gap (sync). A Tool lost while the kit still wants it (its Backpack replaced at a respawn) is made again
		table.insert(
			h.conns,
			tool.Destroying:Connect(function()
				if h.dropped or records[player] ~= rec or rec.held[key] ~= h then
					return
				end
				drop(player, h)
				rec.held[key] = nil
				task.defer(function()
					if records[player] == rec and player.Parent == Players then
						fill(player, rec)
					end
				end)
			end)
		)
		tool.Parent = backpack
		return h
	end

	-- every Tool of the kit the player lacks (a new character's Backpack is empty) made, in the kit's order
	function fill(player: Player, rec: Record)
		for _, key in rec.kit do
			local h = rec.held[key]
			if h == nil or h.tool.Parent == nil then
				if h ~= nil then
					drop(player, h)
				end
				local made = make(player, rec, key)
				if made ~= nil then
					rec.held[key] = made
				else
					rec.held[key] = nil
				end
			end
		end
	end

	-- the character's tray flag: the TRAY board hides while a set is held, the hold pose back when it clears
	local function watchCharacter(player: Player, rec: Record, char: Model)
		rec.charScope:clean()
		rec.charScope:add(char:GetAttributeChangedSignal(ToolPose.ATTR.Tray):Connect(function()
			local outAny = false
			for _, h in rec.held do
				showModel(h, char)
				outAny = outAny or h.weld ~= nil
			end
			if outAny and not ToolPose.trayHeld(char) then
				pose.hold(char, true, isLeft(player))
			end
		end))
	end

	local function release(player: Player)
		local rec = records[player]
		if rec == nil then
			return
		end
		records[player] = nil
		for _, h in rec.held do
			drop(player, h)
		end
		rec.charScope:clean()
		rec.scope:clean()
	end

	local function recordOf(player: Player): Record
		local rec = records[player]
		if rec ~= nil then
			return rec
		end
		local made: Record = { kit = {}, held = {}, charScope = Scope.new(), scope = Scope.new() }
		records[player] = made
		-- a set stowed in the TRAY (put away, the Tool holding more than its own model) is unstowed before the Backpack
		-- goes, so LifeHands keeps it as for a removed character
		made.scope:add(player.CharacterRemoving:Connect(function()
			local h = made.held[Names.Tool.Tray]
			if h == nil or h.tool.Parent == player.Character then
				return
			end
			for _, child in h.tool:GetChildren() do
				if child ~= h.model then
					stowCall(player, h, true)
					return
				end
			end
		end))
		made.scope:add(player.CharacterAdded:Connect(function(char: Model)
			watchCharacter(player, made, char)
			fill(player, made)
		end))
		if player.Character ~= nil then
			watchCharacter(player, made, player.Character)
		end
		return made
	end

	-- the player's Tools set to the kit of the shift they hold now
	local function reconcile(player: Player)
		local chip = if player.Parent == Players then d.chipOf(player) else nil
		local want: { string } = {}
		if chip ~= nil then
			local ok, kit = pcall(WorkGearRules.liveKit, chip, d.W)
			if ok then
				want = kit
			else
				d.say("kit:" .. chip, "WorkGear: no kit for " .. chip .. ": " .. tostring(kit))
			end
		end
		if #want == 0 then
			release(player)
			return
		end
		local rec = recordOf(player)
		for _, key in WorkGearPlan.diff(rec.kit, want).take do
			local h = rec.held[key]
			if h ~= nil then
				drop(player, h)
				rec.held[key] = nil
			end
		end
		rec.kit = want
		fill(player, rec)
	end

	scope:add(d.shift.Event:Connect(function(player: unknown, kind: unknown)
		if kind ~= WorkNames.ShiftEvent.ClockIn and kind ~= WorkNames.ShiftEvent.ClockOut then
			return
		end
		-- a player in the game now (one who left is released by PlayerRemoving)
		local players = Players:GetPlayers()
		local at = table.find(players, player :: Player)
		if at ~= nil then
			reconcile(players[at])
		end
	end))
	scope:add(Players.PlayerRemoving:Connect(release))

	local function destroy()
		scope:clean()
		for player in table.clone(records) do
			release(player)
		end
	end

	return { destroy = destroy }
end

return table.freeze(WorkGear)
