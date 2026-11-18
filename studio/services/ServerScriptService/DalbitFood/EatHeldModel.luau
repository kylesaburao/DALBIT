--!strict
-- The held model in the hand (part of Eat; phase 6b1, brief 22 A6; brief 31 B0): the Roblox side of holding. Holding a
-- glass or a bottle builds a server copy of its entry from its recipe's full (TableDetail), welded in the hand as Model
-- <Eat.HeldName> carrying TableKey and ItemId, and marks the entry Held (the clients hide theirs); food rides its
-- utensil, built as the Utensil is (HeldUtensil: the chopsticks or the tongs a pair, the spoon a handle and bowl), with
-- a morsel coloured from its dish. It owns the bookkeeping of which entry is held by whom and as which
-- copy.
--   A carried portion (an entry standing as EatNames.KIND.Morsel: a morsel, side, wrap or spoonful laid on a plate or
-- minted for a Tool) rides its utensil as a real piece of its dish (brief 37 answer 145): its entry's recipe built as
-- the table draws it (TableDetail's full: FoodRecipes' Morsel, Side and Wrap), fitted to Kit.Food.Eat.Morsel's longest
-- side (never made larger), at the utensil's tip as a Model named EatNames.PART.Morsel. A dish in the bare hand (a
-- banchan, a stew, a grill piece) shows a plain morsel coloured from its dish (morselLook).
--
--   EatHeldModel.install(world, m)   adds to EatWorld's world: copies ([entry] = its held copy), holders ([entry] = the
--       character), holderOf(entry), setFill(entry, f) (the entry's Fill, shown on its copy), hold(char, entry) ->
--       entry?, holdFood(char, source, utensil?) -> the utensil's Model? (a Hand.UTENSIL; the chopsticks when nil),
--       release(char, record),
--       consume(entry), rebuild(entry) -> boolean (the held copy built again from its entry); the bites (EatFood's):
--       setBitesLeft(char, left?) (Hand.ATTR.BitesLeft, C3), trimHeld(char, scale) -> shown (the held food at that
--       fraction of its full size: the piece or morsel on the utensil about its tip, or a whole copy about its held
--       part) and heldLevel(entry, level) (a held dish's copy at that Level, FoodModels.setLevel), keepBites(entry,
--       left?) and keptBites(entry) ->
--       number? (Hand.ATTR.EntryBitesLeft: a half-eaten food's bites left on its entry); m is EatWorld.new's, with Hand
--       (ReplicatedStorage.DalbitFood.Hand) when the hand is wired: a held glass's or bottle's Fill is also the
--       holder's Hand.ATTR.Fill (HeldFill, C3)
--   The tools' (brief 37, brief 40): toolModel(entry, utensil?, kind) -> Model? (a carried item's visible copy, built
--       loose for its Tool: the entry's recipe's full, or with a utensil the morsel on that pair; named Eat.HeldName,
--       unanchored and weightless, not yet in a hand; Kit.Food.Tools.HeldScale times its table size, the utensil kept
--       its size (HeldSize.set), before any bite records a full size; its grip box and its Hand.ITEM kind kept on it
--       once, as built: Kit.Food.Tools' GripAttribute, GripSizeAttribute, GripKindAttribute);
--       gripModel(char, entry, model, left?) -> boolean (that copy welded at the hand, in the Tool, and the entry held by
--       the character as hold's copy is: the right hand, or the left for a LEFT-HANDED player (left true; Kit.Food.Eat
--       GripPartLeft, GripPartLeftR6), seated by ToolGrip from its kind's Kit.Food.Tools.Grip row, its grip box, the
--       hand's fist (its grip attachment, Kit.Food.Eat GripAttachment or GripAttachmentLeft; without one, warned once,
--       the hand's and forearm's (Kit.Food.Hand.Arm's Lower) boxes instead) and the hold pose (Kit.Food.Tools.HoldPose,
--       mirrored for the left) when posed: an R15 hand with that hand's hold (Kit.Food.Tools.Anims) uploaded in
--       Kit.Npc.Anim, else the arm hanging. Each grip replaces the last weld and reads only what the build kept, so
--       every equip seats it alike; false, warned, with no hand, PrimaryPart or grip attributes);
--       letGo(char, entry) (the copy off the hand and the entry no longer held, the copy kept for the Tool);
--       gripSeat(char, model, gear, left?) -> boolean (a seat Tool's model, the seated CHOPSTICKS or SCISSORS of brief 74
--       item 35, welded at the hand as gripModel welds a copy, by its gear's Kit.Food.Tools.Grip row, with no entry held:
--       its grip box and the gear kept on it the first time; false, warned, with no part or hand) and
--       letGoSeat(char, model) (that model off the hand, kept for its Tool);
--       toolLook(model, kind) -> Model? (a model built elsewhere, a given drink's, made ready as toolModel's copy);
--       toolScale(model, scale) -> boolean (a Tool's copy at that scale of its table size, HeldSize.set: 1 for a dropped
--       item; false, warned, when it can't be). Whichever model the character holds, a Tool's or one under the
--       character, is the one trimHeld trims (heldModel). A utensil's parts carry Kit.Food.Tools.UtensilAttribute, so
--       the hotbar's picture leaves them out. The copy's pivot stays where its build put it on its parts (scaled with
--       them), so the hotbar frames it as before. hold and holdFood (a copy in the hand, never shown in the hold pose)
--       hold in the right hand, the left for a LEFT-HANDED player (m.Players finds the character's player; without it,
--       as offline, the right), at the hanging-arm offset (GripDown, GripOut) from the hand's fist (ToolGrip.offset:
--       its grip attachment, else its centre).
-- Values: Kit.Food.Eat (GripPart, GripPartR6, GripPartLeft, GripPartLeftR6, GripAttachment, GripAttachmentLeft,
-- GripDown, GripOut, HeldName, Piece, Chopsticks, Morsel), Kit.Food.Hand.Tools, Kit.Food.Hand.Arm,
-- Kit.Food.Hand.LeftHandedAttr, Kit.Food.Setting.Pieces.Spoon (the held spoon's bowl),
-- Kit.Food.Detail.Attr, Kit.Food.Tools (UtensilAttribute, GripAttribute, GripSizeAttribute, GripKindAttribute,
-- ScaleAttribute, FullSizeAttribute, FullAtAttribute, HeldScale, Grip, HoldPose, Anims), Kit.Npc.Anim, FoodModels.ATTR
-- (RelCF, FullH), Kit.Finish (Banchan, Stew), Kit.Food.Table.CutKind and Kit.Food.Grill.
local EatNames = require("./EatNames")
local HeldSize = require("./HeldSize")
local HeldUtensil = require("./HeldUtensil")
local ToolGrip = require("./ToolGrip")

local KIND, PART = EatNames.KIND, EatNames.PART

-- Roblox's class names read here
local CLASS = table.freeze({ Part = "BasePart", Attachment = "Attachment" })

-- the world's values, as Eat.core's modules name them (EatHold.Diner, EatHold.Entry): Instances, typed as any so the
-- offline luau-analyze, which has no Roblox type definitions, reports only real problems
type Diner = any -- a character Model
type Entry = any -- a TableItems entry (or a held model)
type Inst = any -- any other Instance (a part, a folder, a Humanoid)

local EatHeldModel = {}

-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })
-- why a Tool's copy can't be gripped (warned once each)
local NO_GRIP = table.freeze({ Hand = "gripHand", Attributes = "gripAt", Fist = "gripFist" })

local weld = HeldSize.weld

local function parts(model: Inst): { Inst }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA(CLASS.Part) then
			table.insert(out, d)
		end
	end
	return out
end

-- the largest part that is not a liquid or a foam (setFill resizes those): the held model's PrimaryPart
local function largest(model: Inst): Inst?
	local best, size = nil, -1
	for _, p in parts(model) do
		local v = p.Size.X * p.Size.Y * p.Size.Z
		if p.Name ~= PART.Liquid and p.Name ~= PART.Foam and v > size then
			best, size = p, v
		end
	end
	return best
end

function EatHeldModel.install(world: any, m: any)
	local V, A, Kit, FoodModels, Grill, TableItems, TableDetail =
		m.V, m.A, m.Kit, m.FoodModels, m.Grill, m.TableItems, m.TableDetail

	-- [entry] = its held copy (a Model under the holder, or in its Tool); [entry] = the character holding it; [char] =
	-- the model in its hand. Where a tool's copy sits on the hand is an attribute on the copy itself (gripAttr): a weak
	-- table keyed by the copy would lose it once nothing in Luau holds the copy's wrapper, though the copy lives on
	local copies: { [Entry]: Inst } = {}
	local holders: { [Entry]: Diner } = {}
	local heldModel: { [Diner]: Inst } = {}
	setmetatable(copies, WEAK)
	setmetatable(holders, WEAK)
	setmetatable(heldModel, WEAK)
	local T = Kit.Food.Tools
	local utensilAttr = T.UtensilAttribute
	local gripAttr, gripSizeAttr, gripKindAttr = T.GripAttribute, T.GripSizeAttribute, T.GripKindAttribute
	local fullSizeAttr, fullAtAttr = T.FullSizeAttribute, T.FullAtAttribute
	-- the names HeldSize reads and writes on a Tool's copy
	local sizeNames: HeldSize.Names = {
		utensil = utensilAttr,
		scale = T.ScaleAttribute,
		fullSize = fullSizeAttr,
		fullAt = fullAtAttr,
		relCF = FoodModels.ATTR.RelCF,
		fullH = FoodModels.ATTR.FullH,
		morsel = PART.Morsel,
		weld = PART.HeldWeld,
	}
	world.copies, world.holders = copies, holders

	function world.holderOf(entry: Entry): Diner?
		return if entry:GetAttribute(A.Held) == true then holders[entry] else nil
	end

	-- the entry's Fill, shown on its held copy: the copy's liquid and foam are welded to its PrimaryPart, so they come
	-- off for setFill to move them, and back on
	function world.setFill(entry: Entry, f: number)
		TableItems.set(entry, { [A.Fill] = f })
		local holder = holders[entry]
		if holder ~= nil and m.Hand ~= nil then
			holder:SetAttribute(m.Hand.ATTR.Fill, f)
		end
		local copy = copies[entry]
		-- a look with no liquid of its own (the tower's coupe, built by DalbitBars) has no level to show
		if copy == nil or copy:FindFirstChild(PART.Liquid) == nil then
			return
		end
		local primary = copy.PrimaryPart
		local loose: { Inst } = {}
		for _, name in { PART.Liquid, PART.Foam } do
			local p = copy:FindFirstChild(name)
			local w = if p ~= nil then p:FindFirstChild(PART.HeldWeld) else nil
			if p ~= nil and w ~= nil then
				w:Destroy()
				table.insert(loose, p)
			end
		end
		FoodModels.setFill(copy, f)
		for _, p in loose do
			weld(primary, p, PART.HeldWeld)
		end
	end

	-- a warning, once per reason for this world's life
	local warned: { [string]: boolean } = {}
	local function warnOnce(reason: string, message: string)
		if warned[reason] == nil then
			warned[reason] = true
			warn("EatHeldModel: " .. message)
		end
	end

	local function listOf(v: Vector3): { number }
		return { v.X, v.Y, v.Z }
	end
	local function vector(l: { number }): Vector3
		return Vector3.new(l[1], l[2], l[3])
	end

	-- the hand a held copy is in (the left when left), and whether it is R15's (an R6 arm otherwise)
	local function handOf(char: Diner, left: boolean): (Inst?, boolean)
		local found = char:FindFirstChild(if left then V.GripPartLeft else V.GripPart)
		if found ~= nil then
			return found, true
		end
		return char:FindFirstChild(if left then V.GripPartLeftR6 else V.GripPartR6), false
	end

	-- the character's player is LEFT-HANDED (Kit.Food.Hand.LeftHandedAttr); an NPC, or a world with no Players (the
	-- offline tests), holds in the right
	local Players = m.Players
	local function isLeft(char: Diner): boolean
		local player = if Players ~= nil then Players:GetPlayerFromCharacter(char) else nil
		return player ~= nil and player:GetAttribute(Kit.Food.Hand.LeftHandedAttr) == true
	end

	-- the fist on the hand: its grip attachment's position in the hand's axes (Kit.Food.Eat GripAttachment,
	-- GripAttachmentLeft; ToolGrip), nil (warned once) when the hand has none, so the copy is held from its centre
	local function fistOf(grip: Inst, left: boolean): { number }?
		local at = grip:FindFirstChild(if left then V.GripAttachmentLeft else V.GripAttachment)
		if at ~= nil and at:IsA(CLASS.Attachment) then
			return listOf(at.Position)
		end
		warnOnce(NO_GRIP.Fist, "a hand has no grip attachment: its items are held from the hand's centre")
		return nil
	end

	-- the pivot `by` (in the hand's axes) from the hand's fist (ToolGrip.offset), as a CFrame on the hand
	local function fromFist(grip: Inst, left: boolean, by: { number }): any
		return grip.CFrame * CFrame.new(vector(ToolGrip.offset(fistOf(grip, left), by)))
	end

	-- welds the model's parts to its PrimaryPart, unanchored and weightless
	local function weldParts(model: Inst, primary: Inst)
		for _, p in parts(model) do
			if p ~= primary then
				weld(primary, p, PART.HeldWeld)
			end
		end
		for _, p in parts(model) do
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
		end
		model.Name = V.HeldName
	end

	-- welds the model's parts to its PrimaryPart and that to the hand, under the character
	local function attach(char: Diner, model: Inst, grip: Inst, primary: Inst)
		weldParts(model, primary)
		weld(grip, primary, PART.HeldGrip)
		model.Parent = char
		heldModel[char] = model
	end

	-- a copy of the entry from its recipe's full, its held part leading and its pivot where it was on it (a part's
	-- PivotOffset), and where it sits on the hand; nil when the recipe builds nothing
	-- a built model led by its largest part, its pivot kept where it was on it, and where it sits on the hand; a model
	-- with no part to lead goes
	local function lead(copy: Inst): (Inst?, Inst?, { number }?)
		local primary = largest(copy)
		if primary == nil then
			copy:Destroy()
			return nil, nil, nil
		end
		local pivot = copy:GetPivot()
		copy.PrimaryPart = primary
		primary.PivotOffset = primary.CFrame:ToObjectSpace(pivot)
		local height = copy:GetExtentsSize().Y
		return copy, primary, { 0, -height * V.GripDown, -V.GripOut }
	end

	local function copyOf(entry: Entry): (Inst?, Inst?, { number }?)
		local def = TableDetail.recipe(entry:GetAttribute(A.Recipe))
		if def == nil then
			return nil, nil, nil
		end
		local ok, built = pcall(def.full, nil, TableItems.read(entry), entry)
		if not ok or typeof(built) ~= "Instance" then
			return nil, nil, nil
		end
		return lead(built)
	end

	-- a copy of the entry from its recipe's full, in the hand (the left for a LEFT-HANDED player); the entry is Held
	function world.hold(char: Diner, entry: Entry): Entry?
		local left = isLeft(char)
		local grip = handOf(char, left)
		if grip == nil then
			return nil
		end
		local copy, primary, at = copyOf(entry)
		if copy == nil or primary == nil or at == nil then
			return nil
		end
		copy:PivotTo(fromFist(grip, left, at))
		copy:SetAttribute(A.TableKey, world.tableOf(entry))
		copy:SetAttribute(A.ItemId, entry.Name)
		attach(char, copy, grip, primary)
		copies[entry], holders[entry] = copy, char
		TableItems.set(entry, { [A.Held] = true })
		if m.Hand ~= nil then
			char:SetAttribute(m.Hand.ATTR.Fill, entry:GetAttribute(A.Fill))
		end
		return entry
	end

	-- the held copy built again from its entry as it is now (a recipe changed in the hand: a beer glass turned somaek);
	-- false when the entry is not in a hand
	function world.rebuild(entry: Entry): boolean
		local copy, holder = copies[entry], holders[entry]
		if copy == nil or holder == nil then
			return false
		end
		copy:Destroy()
		copies[entry], holders[entry] = nil, nil
		return world.hold(holder, entry) ~= nil
	end

	-- each trimmed part's full size and its place about its anchor (the held part, or a piece's tip), as first trimmed
	-- or as mounted, so every bite scales from full: kept on the part itself (fullSizeAttr, fullAtAttr), which lasts as
	-- long as the part does
	local function fullOf(p: Inst, anchor: any): (any, any)
		local size, at = p:GetAttribute(fullSizeAttr), p:GetAttribute(fullAtAttr)
		if typeof(size) == "Vector3" and typeof(at) == "CFrame" then
			return size, at
		end
		size, at = p.Size, anchor:ToObjectSpace(p.CFrame)
		p:SetAttribute(fullSizeAttr, size)
		p:SetAttribute(fullAtAttr, at)
		return size, at
	end

	-- the parts at `scale` of their full size about `anchor`, the held part staying where it is (welded to the hand):
	-- the other parts come off their welds to move, and back on, as setFill's liquid does
	local function scaleAbout(list: { Inst }, primary: Inst, anchor: any, scale: number)
		for _, p in list do
			local size, at = fullOf(p, anchor)
			p.Size = size * scale
			if p ~= primary then
				local w = p:FindFirstChild(PART.HeldWeld)
				if w ~= nil then
					w:Destroy()
				end
				p.CFrame = anchor * (at.Rotation + at.Position * scale)
				weld(primary, p, PART.HeldWeld)
			end
		end
	end

	-- the colour and material of the food a dish holds, for the morsel: a banchan's food, the stew, a taken piece's down
	-- side as it was taken; the chopsticks' own for anything else
	local function morselLook(source: Entry): (any, any)
		local C = V.Chopsticks
		local food = nil
		local kind = world.kindOf(source)
		if kind == KIND.Banchan then
			food = Kit.Finish.Banchan[source:GetAttribute(A.Food) or 1]
		elseif kind == KIND.Stew then
			food = Kit.Finish.Stew
		elseif kind == KIND.Morsel and source:GetAttribute(A.Food) ~= nil then
			-- a morsel laid on a plate keeps its banchan's food
			food = Kit.Finish.Banchan[source:GetAttribute(A.Food)]
		elseif kind == V.Piece then
			local piece = Grill.decode(source:GetAttributes())
			local cutKind = if piece ~= nil then Kit.Food.Table.CutKind[piece.cls] else nil
			if piece ~= nil and cutKind ~= nil then
				local stage, fraction = Grill.stage(piece, piece.down, piece.downAt, Kit.Food.Grill)
				local color, material = FoodModels.tone(cutKind, stage, fraction, source:GetAttribute(A.MeatClass))
				local enum = Enum.Material:FromName(material)
				if enum ~= nil then
					return enum, color
				end
				warnOnce(
					tostring(material),
					"no Enum.Material " .. tostring(material) .. "; the morsel keeps the chopsticks' look"
				)
			end
		end
		food = food or C.Finish
		return food[1], food[2]
	end

	-- a carried portion's piece, built by its entry's recipe as the table draws it; nil for any other source, and
	-- (warned) for a portion whose recipe builds nothing
	local function portionPiece(source: Entry): Inst?
		if world.kindOf(source) ~= KIND.Morsel then
			return nil
		end
		local recipe = source:GetAttribute(A.Recipe)
		local def = TableDetail.recipe(recipe)
		local ok, built = false, nil
		if def ~= nil then
			ok, built = pcall(def.full, nil, TableItems.read(source), source)
		end
		if ok and typeof(built) == "Instance" and #parts(built) > 0 then
			return built
		elseif ok and typeof(built) == "Instance" then
			built:Destroy()
		end
		warnOnce(
			"piece" .. tostring(recipe),
			"a " .. tostring(recipe) .. " portion builds no piece: a plain morsel shows"
		)
		return nil
	end

	-- the piece at the utensil's tip, no longer than a morsel's longest side, named PART.Morsel: each part's full size
	-- and place about the tip kept on it, and the tip's place on the utensil's held part kept on the piece (fullAtAttr),
	-- so a trim scales the whole piece about the tip
	local function mount(piece: Inst, model: Inst, tip: any, primary: Inst)
		local M = V.Morsel
		local extent = piece:GetExtentsSize()
		local longest, fit = math.max(extent.X, extent.Y, extent.Z), math.max(M.L, M.W, M.H)
		local k = if longest > fit then fit / longest else 1
		local pivot = piece:GetPivot()
		for _, p in parts(piece) do
			local rel = pivot:ToObjectSpace(p.CFrame)
			local at = rel.Rotation + rel.Position * k
			p.Size = p.Size * k
			p.CFrame = tip * at
			p.Anchored = true
			p:SetAttribute(fullSizeAttr, p.Size)
			p:SetAttribute(fullAtAttr, at)
		end
		piece.Name = PART.Morsel
		piece:SetAttribute(fullAtAttr, primary.CFrame:ToObjectSpace(tip))
		piece.Parent = model
	end

	-- the utensils' sizes HeldUtensil.shape chooses from: the chopsticks, Kit.Food.Hand.Tools' rows, the table spoon's
	-- bowl, and Hand.UTENSIL's names when the hand is wired
	local utensilSizes: HeldUtensil.Sizes = {
		chopsticks = V.Chopsticks,
		tools = Kit.Food.Hand.Tools,
		bowl = Kit.Food.Setting.Pieces.Spoon,
		names = if m.Hand ~= nil then m.Hand.UTENSIL else nil,
	}

	-- the food on its utensil at `base` (its foot): the utensil as HeldUtensil.shape makes it for `utensil` (a
	-- Hand.UTENSIL; the chopsticks when nil), its parts marked as the utensil's; then a portion's piece, else the plain
	-- morsel, at its tip; its pivot is the base
	local function utensilModel(source: Entry, utensil: string?, base: any): (Inst, Inst)
		local shape, M = HeldUtensil.shape(utensil, utensilSizes), V.Morsel
		local model = Instance.new("Model")
		local function part(name: string, size: any, at: any, material: any, color: any): Inst
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.CFrame = at
			p.Material, p.Color = material, color
			p.Anchored = true
			p.Parent = model
			return p
		end
		local L, W, finish = shape.length, shape.width, shape.finish
		local stick: Inst? = nil
		for _, s in shape.sticks do
			local p = part(s.name, Vector3.new(W, W, L), base * CFrame.new(s.across, 0, -L / 2), finish[1], finish[2])
			p:SetAttribute(utensilAttr, true)
			stick = p
		end
		local primary: Inst = stick
		local tip = base * CFrame.new(0, 0, -L)
		local bowl = shape.bowl
		if bowl ~= nil then
			-- a disc lying flat at the tip, its top level with it, so the food sits in it
			local t, r = bowl.thickness, bowl.radius
			local p = part(
				bowl.name,
				Vector3.new(t, 2 * r, 2 * r),
				tip * CFrame.new(0, -t / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
				finish[1],
				finish[2]
			)
			p.Shape = Enum.PartType.Cylinder
			p:SetAttribute(utensilAttr, true)
		end
		local piece = portionPiece(source)
		if piece ~= nil then
			mount(piece, model, tip, primary)
		else
			local material, color = morselLook(source)
			part(PART.Morsel, Vector3.new(M.W, M.H, M.L), tip, material, color)
		end
		model.PrimaryPart = primary
		primary.PivotOffset = primary.CFrame:ToObjectSpace(base)
		return model, primary
	end

	-- the morsel on its utensil (a Hand.UTENSIL; the chopsticks when nil), in the hand (the left for a LEFT-HANDED
	-- player)
	function world.holdFood(char: Diner, source: Entry, utensil: string?): Entry?
		local left = isLeft(char)
		local grip = handOf(char, left)
		if grip == nil then
			return nil
		end
		local model, primary = utensilModel(source, utensil, fromFist(grip, left, { 0, 0, -V.GripOut }))
		attach(char, model, grip, primary)
		return model
	end

	-- a Tool's copy made ready: HeldScale times its table size, then its parts welded, and its grip box and kind kept
	-- on it (the box measured once, from the full copy, so bites never move the grip)
	local function ready(model: Inst, primary: Inst, kind: string): Inst
		if not HeldSize.set(model, T.HeldScale, sizeNames) then
			warnOnce("scale", "a " .. kind .. " tool's copy could not be scaled: it shows at its table size")
		end
		weldParts(model, primary)
		local centre, size = HeldSize.box(model, sizeNames)
		model:SetAttribute(gripAttr, CFrame.new(centre))
		model:SetAttribute(gripSizeAttr, size)
		model:SetAttribute(gripKindAttr, kind)
		return model
	end

	-- a carried item's copy for its Tool, loose: the entry's own copy, or the morsel on that utensil
	function world.toolModel(entry: Entry, utensil: string?, kind: string): Inst?
		if utensil ~= nil then
			local model, primary = utensilModel(entry, utensil, CFrame.identity)
			return ready(model, primary, kind)
		end
		local copy, primary = copyOf(entry)
		if copy == nil or primary == nil then
			return nil
		end
		return ready(copy, primary, kind)
	end

	-- a model built elsewhere (a given drink's own look) made ready for its Tool as toolModel's copy is; nil when it has
	-- no part
	function world.toolLook(model: Inst, kind: string): Inst?
		local copy, primary = lead(model)
		if copy == nil or primary == nil then
			return nil
		end
		return ready(copy, primary, kind)
	end

	function world.toolScale(model: Inst, scale: number): boolean
		if HeldSize.set(model, scale, sizeNames) then
			return true
		end
		warnOnce(
			"rescale",
			"a tool's copy could not be scaled to " .. scale .. " of its table size: it stays as it was"
		)
		return false
	end

	-- where the copy's pivot sits on the hand (ToolGrip.seat), from what its build kept on it; nil and the reason (a
	-- warnOnce key) without a hand or the grip attributes
	local function seatOf(char: Diner, model: Inst, left: boolean): (Inst?, any, string?)
		local kind, centre, size =
			model:GetAttribute(gripKindAttr), model:GetAttribute(gripAttr), model:GetAttribute(gripSizeAttr)
		local rule = if type(kind) == "string" then T.Grip[kind] else nil
		if rule == nil or typeof(centre) ~= "CFrame" or typeof(size) ~= "Vector3" then
			return nil, nil, NO_GRIP.Attributes
		end
		local grip, r15 = handOf(char, left)
		if grip == nil then
			return nil, nil, NO_GRIP.Hand
		end
		local arm = if left then Kit.Food.Hand.Arm.Left else Kit.Food.Hand.Arm.Right
		local forearm = if r15 then char:FindFirstChild(arm.Lower) else nil
		local posed = ToolGrip.posed(r15, Kit.Npc.Anim[if left then T.Anims.HoldLeft else T.Anims.Hold])
		local pose = if not posed then nil elseif left then ToolGrip.mirror(T.HoldPose) else T.HoldPose
		local form: ToolGrip.Form = if HeldSize.isUtensil(model, sizeNames)
			then ToolGrip.FORM.Utensil
			else ToolGrip.FORM.Upright
		local f = ToolGrip.seat(rule, { form = form, centre = listOf(centre.Position), size = listOf(size) }, {
			hand = listOf(grip.Size),
			forearm = if forearm ~= nil and forearm:IsA(CLASS.Part) then listOf(forearm.Size) else nil,
			pose = pose,
			grip = fistOf(grip, left),
		})
		return grip, CFrame.fromMatrix(vector(f.pos), vector(f.right), vector(f.up), vector(f.back)), nil
	end

	-- a Tool's copy welded at the character's hand (the left when left), where it stays in its Tool; the entry held as
	-- hold's copy is. False (warned once per reason) when the character has no hand, the copy no PrimaryPart or no grip
	-- attributes
	-- the copy welded at the hand by seatOf, the last weld replaced; false (warned once per reason) without a hand or
	-- the grip attributes
	local function seatAt(char: Diner, model: Inst, primary: Inst, left: boolean): boolean
		local grip, seat, why = seatOf(char, model, left)
		if grip == nil or seat == nil then
			local message = if why == NO_GRIP.Hand
				then "a character has no hand for a tool's copy"
				else "a tool's copy has no " .. gripAttr .. ", " .. gripSizeAttr .. " or known " .. gripKindAttr
			warnOnce(if why ~= nil then why else NO_GRIP.Attributes, message .. ": it stays in the Backpack")
			return false
		end
		local old = primary:FindFirstChild(PART.HeldGrip)
		if old ~= nil then
			old:Destroy()
		end
		model:PivotTo(grip.CFrame * seat)
		weld(grip, primary, PART.HeldGrip)
		return true
	end

	function world.gripModel(char: Diner, entry: Entry, model: Inst, left: boolean?): boolean
		local primary = model.PrimaryPart
		if primary == nil then
			warnOnce("gripPrimary", "a tool's copy has no PrimaryPart: it stays in the Backpack")
			return false
		end
		if not seatAt(char, model, primary, left == true) then
			return false
		end
		copies[entry], holders[entry], heldModel[char] = model, char, model
		TableItems.set(entry, { [A.Held] = true })
		if m.Hand ~= nil then
			char:SetAttribute(m.Hand.ATTR.Fill, entry:GetAttribute(A.Fill))
		end
		return true
	end

	-- a seat Tool's model (the seated CHOPSTICKS or SCISSORS, brief 74 item 35) welded at the hand by its gear's
	-- Kit.Food.Tools.Grip row, with no entry held: made ready once (led by its largest part, its pivot kept, its parts
	-- welded, its grip box and the gear kept on it as a Tool's copy's), then seated as gripModel seats a copy
	function world.gripSeat(char: Diner, model: Inst, gear: string, left: boolean?): boolean
		if model:GetAttribute(gripKindAttr) == nil then
			local copy, primary = lead(model)
			if copy == nil or primary == nil then
				warnOnce("seatPrimary", "a " .. gear .. " seat tool has no part: it stays in the Backpack")
				return false
			end
			weldParts(copy, primary)
			local centre, size = HeldSize.box(copy, sizeNames)
			copy:SetAttribute(gripAttr, CFrame.new(centre))
			copy:SetAttribute(gripSizeAttr, size)
			copy:SetAttribute(gripKindAttr, gear)
		end
		local primary = model.PrimaryPart
		return primary ~= nil and seatAt(char, model, primary, left == true)
	end

	-- a seat Tool's model off the hand, kept for its Tool
	function world.letGoSeat(_char: Diner, model: Inst)
		local primary = model.PrimaryPart
		local w = if primary ~= nil then primary:FindFirstChild(PART.HeldGrip) else nil
		if w ~= nil then
			w:Destroy()
		end
	end

	-- the Tool's copy off the hand (kept for its Tool), and the entry no longer held
	function world.letGo(char: Diner, entry: Entry)
		local copy = copies[entry]
		local w = if copy ~= nil and copy.PrimaryPart ~= nil
			then copy.PrimaryPart:FindFirstChild(PART.HeldGrip)
			else nil
		if w ~= nil then
			w:Destroy()
		end
		if heldModel[char] == copy then
			heldModel[char] = nil
		end
		copies[entry], holders[entry] = nil, nil
		if entry.Parent ~= nil then
			TableItems.set(entry, { [A.Held] = TableItems.NONE })
		end
		if m.Hand ~= nil then
			char:SetAttribute(m.Hand.ATTR.Fill, nil)
		end
	end

	-- the item goes back: a held entry's copy goes and the entry shows on its table again (its Fill is already
	-- written); the chopsticks just go (the food stays in the dish), and an entry they carried shows again
	function world.release(char: Diner, rec: { model: Entry?, source: Entry?, whole: boolean? })
		local source = rec.source
		if rec.whole == true and source ~= nil and copies[source] == nil and holders[source] == char then
			holders[source] = nil
			if source.Parent ~= nil then
				TableItems.set(source, { [A.Held] = TableItems.NONE })
			end
		end
		local model = rec.model
		if model == nil then
			return
		end
		local copy = copies[model]
		if heldModel[char] == copy or heldModel[char] == model then
			heldModel[char] = nil
		end
		if copy ~= nil then
			local holder = holders[model]
			copies[model], holders[model] = nil, nil
			copy:Destroy()
			if holder ~= nil and m.Hand ~= nil then
				holder:SetAttribute(m.Hand.ATTR.Fill, nil)
			end
			TableItems.set(model, { [A.Held] = TableItems.NONE })
			return
		end
		model:Destroy()
	end
	-- C3's BitesLeft on the holder (nil clears it)
	function world.setBitesLeft(char: Diner, left: number?)
		if m.Hand ~= nil then
			char:SetAttribute(m.Hand.ATTR.BitesLeft, left)
		end
	end

	-- the held food at `scale` of its full size: the piece on the utensil about its tip, the plain morsel, else the
	-- whole held copy about its held part; false when the character has no held model to show it on (EatFood warns),
	-- or (warned) a piece with no tip kept on it
	function world.trimHeld(char: Diner, scale: number): boolean
		local mine = heldModel[char]
		local held = if mine ~= nil and mine.Parent ~= nil then mine else char:FindFirstChild(V.HeldName)
		local primary = if held ~= nil then held.PrimaryPart else nil
		if held == nil or primary == nil then
			return false
		end
		local morsel = held:FindFirstChild(PART.Morsel)
		if morsel ~= nil and morsel:IsA(CLASS.Part) then
			local size = fullOf(morsel, primary.CFrame)
			morsel.Size = size * scale
			return true
		elseif morsel ~= nil then
			local tip = morsel:GetAttribute(fullAtAttr)
			if typeof(tip) ~= "CFrame" then
				warnOnce("trimTip", "a held piece has no " .. fullAtAttr .. " tip: it stays its size")
				return false
			end
			scaleAbout(parts(morsel), primary, primary.CFrame * tip, scale)
			return true
		end
		scaleAbout(parts(held), primary, primary.CFrame, scale)
		return true
	end

	-- a half-eaten food's bites left on its entry (nil clears it: whole, or eaten up); an entry already gone keeps none
	function world.keepBites(entry: Entry, left: number?)
		if m.Hand ~= nil and entry.Parent ~= nil then
			TableItems.set(entry, { [m.Hand.ATTR.EntryBitesLeft] = if left ~= nil then left else TableItems.NONE })
		end
	end
	function world.keptBites(entry: Entry): number?
		local left = if m.Hand ~= nil then entry:GetAttribute(m.Hand.ATTR.EntryBitesLeft) else nil
		return if type(left) == "number" then left else nil
	end

	-- a held dish's copy (a rice bowl) at a level, as its entry is
	function world.heldLevel(entry: Entry, level: string)
		local copy = copies[entry]
		if copy ~= nil then
			FoodModels.setLevel(copy, level)
		end
	end

	function world.consume(entry: Entry)
		local copy = copies[entry]
		if copy ~= nil then
			copy:Destroy()
		end
		copies[entry], holders[entry] = nil, nil
		TableItems.remove(entry)
	end
end

return EatHeldModel
