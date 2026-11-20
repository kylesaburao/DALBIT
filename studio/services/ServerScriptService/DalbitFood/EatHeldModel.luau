--!strict
-- The held model in the hand (part of Eat; phase 6b1, brief 22 A6; brief 31 B0): the Roblox side of holding. Holding a
-- glass or a bottle builds a server copy of its entry from its recipe's full (TableDetail), welded in the hand as Model
-- <Eat.HeldName> carrying TableKey and ItemId, and marks the entry Held (the clients hide theirs); food rides the
-- chopsticks (brief 74 item 35: they hold every food; HeldTools.chopsticks, the holder's cosmetic or the house pair),
-- with the item's own model at their tips. It owns the bookkeeping of which entry is held by whom and as which copy.
--   The item at the tips (brief 37 answer 145; brief 74 item 35) is the recipe of what it is carried as, built as the
-- table draws it (TableDetail's full), at the utensil's tip as a Model named EatNames.PART.Morsel. A morsel-sized
-- item (a Morsel or Side recipe: a morsel, a side, a spoonful) is fitted to Kit.Food.Eat.Morsel's longest side (never
-- made larger), the tips at its centre; a grill piece of any length (a platter's strip, a whole or cut grill Piece), a
-- leaf and a wrap (the Piece, Leaf and Wrap recipes) keep their own size and are pinched at one end (the user, brief
-- 72): TipGrip lays them lengthwise, the longest side along the sticks, the thinnest across the gap between them, the
-- tips Kit.Food.Eat.TipGripShare of the length in from the near end and the rest reaching on past the tips.
-- By its source: an entry standing as EatNames.KIND.Morsel (a morsel,
-- side or wrap laid on a plate or minted for a Tool) or as a taken grill piece (Eat.Piece) is its own recipe on its own
-- attributes; a platter's strip (KIND.Meat) is a Piece on the raw strip's Grill attributes (the platter's cut and class,
-- no seconds, Frozen); any other dish gives what its Hand.ITEM kind lays as (world.laidOf, EatHandWorld's: a
-- banchan or plate a Morsel, a grill side a Side by its Class, a stew's spoonful a Morsel, a leaf a Leaf), with the
-- source's Seed. Where nothing builds (no kind given and no own model, or a recipe that builds nothing) a plain morsel
-- coloured from its dish shows (morselLook), warned once.
--
--   EatHeldModel.install(world, m)   adds to EatWorld's world: copies ([entry] = its held copy), holders ([entry] = the
--       character), holderOf(entry), setFill(entry, f) (the entry's Fill, shown on its copy: a meshed copy restaged to
--       it first, then every direct child carrying RelCF taken off its weld, moved by setFill and welded back),
--       hold(char, entry) ->
--       entry?, holdFood(char, source, utensil?, kind?) -> the chopsticks' Model? (HeldTools.chopsticks by
--       world.flairOf(char), when ToolActs has set it; the item at the tips by kind, a Hand.ITEM; utensil kept for the
--       callers' shape), holdWhole(char, entry, utensil?, kind?) -> entry? (holdFood's pair as the entry's held copy, as
--       hold's: the entry Held, release and consume take the pair with it; a lifted grill piece's),
--       release(char, record),
--       consume(entry), rebuild(entry) -> boolean (the held copy built again from its entry); the bites (EatFood's):
--       setBitesLeft(char, left?) (Hand.ATTR.BitesLeft, C3), trimHeld(char, scale, left) -> shown (the held food at
--       that fraction of its full size: the piece or morsel on the utensil about its tip, or a whole copy about its held
--       part; a meshed one whose item has bite stages, FoodMeshModels.meshedIn and bitten, keeps its size and shows the
--       bite stage of `left`, its bites left, through FoodMeshModels.restage on Hand.ATTR.EntryBitesLeft; a meshed one
--       without, a slab meat standing for a long piece, is scaled as a parts one is) and heldLevel(entry, level) (a held dish's copy at
--       that Level, FoodModels.setLevel, a meshed one restaged to it), keepBites(entry,
--       left?) and keptBites(entry) ->
--       number? (Hand.ATTR.EntryBitesLeft: a half-eaten food's bites left on its entry); m is EatWorld.new's, with Hand
--       (ReplicatedStorage.DalbitFood.Hand) when the hand is wired: a held glass's or bottle's Fill is also the
--       holder's Hand.ATTR.Fill (HeldFill, C3)
--   The tools' (brief 37, brief 40): toolModel(entry, utensil?, kind, flairId?) -> Model? (a carried item's visible
--       copy, built loose for its Tool: the entry's recipe's full, or with a utensil the morsel on the chopsticks, the
--       owner's cosmetic by flairId; named Eat.HeldName,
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
-- GripDown, GripOut, HeldName, Piece, Chopsticks, Morsel),
-- Kit.Food.Hand.Arm, Kit.Food.Hand.LeftHandedAttr, Kit.Food.Detail.Attr, Kit.Food.Tools (UtensilAttribute, GripAttribute, GripSizeAttribute, GripKindAttribute,
-- ScaleAttribute, FullSizeAttribute, FullAtAttribute, HeldScale, Grip, HoldPose, Anims), Kit.Npc.Anim, FoodModels.ATTR
-- (RelCF, FullH), Kit.Finish (Banchan, Stew), Kit.Food.Table.CutKind and Kit.Food.Grill.
local EatNames = require("./EatNames")
local HeldSize = require("./HeldSize")
local HeldTools = require("./HeldTools")
local FoodMeshModels = require("../../ReplicatedStorage/DalbitFood/FoodMeshModels")
local TipGrip = require("./TipGrip")
local ToolGrip = require("./ToolGrip")

local KIND, PART, RECIPE = EatNames.KIND, EatNames.PART, EatNames.RECIPE

-- Grill.Piece.len of a strip not yet cut: the whole of its length (the Piece type's own definition of the share)
local WHOLE_STRIP = 1

-- the axes of a Vector3, by index
local AXES = table.freeze({ "X", "Y", "Z" })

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

	-- the entry's Fill, shown on its held copy: a meshed copy shows the stage of it first (which hands the liquid and
	-- its riders their RelCF); the copy's liquid and what rides on it (each direct child carrying RelCF) are welded to
	-- its PrimaryPart, so they come off for setFill to move them, and back on
	function world.setFill(entry: Entry, f: number)
		TableItems.set(entry, { [A.Fill] = f })
		local holder = holders[entry]
		if holder ~= nil and m.Hand ~= nil then
			holder:SetAttribute(m.Hand.ATTR.Fill, f)
		end
		local copy = copies[entry]
		if copy ~= nil then
			FoodMeshModels.restage(copy, { [A.Fill] = f })
		end
		-- a look with no liquid of its own (the tower's coupe, built by DalbitBars) has no level to show
		if copy == nil or copy:FindFirstChild(PART.Liquid) == nil then
			return
		end
		local primary = copy.PrimaryPart
		local loose: { Inst } = {}
		for _, p in copy:GetChildren() do
			local w = if p ~= primary and p:GetAttribute(FoodModels.ATTR.RelCF) ~= nil
				then p:FindFirstChild(PART.HeldWeld)
				else nil
			if w ~= nil then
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
				local stage, fraction = Grill.stage(piece, piece.since, Kit.Food.Grill)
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

	-- the raw strip a platter holds, as the Grill's attributes read it: Grill.encode of an uncut (the whole strip's share),
	-- raw (no seconds), frozen strip of the platter's cut and class, the platter's meat class on it
	local function stripAttrs(platter: Entry): { [string]: any }
		local cut = platter:GetAttribute(A.FoodItem)
		local piece = {
			id = 0,
			cut = if type(cut) == "string" then cut else "",
			cls = platter:GetAttribute(A.Class),
			since = 0,
			secs = 0,
			frozen = true,
			strip = 0,
			cutIndex = 0,
			len = WHOLE_STRIP,
			slots = Kit.Food.Grill.Strip.Pieces,
		}
		local attrs = Grill.encode(piece)
		attrs[A.FoodKind], attrs[A.FoodItem], attrs[A.MeatClass] = V.Piece, piece.cut, platter:GetAttribute(A.MeatClass)
		return attrs
	end

	-- whether the item at the tips keeps its own size, by its recipe: a grill Piece of any length, a leaf and a wrap do;
	-- a Morsel and a Side (a morsel, a side, a spoonful) are fitted to a morsel
	local function keepsSize(recipe: string?): boolean
		return recipe == RECIPE.Piece or recipe == RECIPE.Leaf or recipe == RECIPE.Wrap
	end

	-- the recipe and attributes of the item at the chopsticks' tips, by what its source is: an entry that already stands as
	-- its own (a morsel, side or wrap laid, a frozen grill piece) is built as itself; a platter's strip is a raw Piece; any
	-- other dish gives the portion its Hand.ITEM kind lays as (world.laidOf, EatHandWorld's, when the hand is wired). Each
	-- is placed at the origin with the source's Seed; nil (no recipe) for a kind that lays as nothing or none given. The
	-- third value is whether the item keeps its own size (keepsSize), not fitted to a morsel
	local function tipSpec(source: Entry, kind: string?): (string?, { [string]: any }?, boolean)
		local sourceKind = world.kindOf(source)
		local recipe: string?, attrs: { [string]: any }?
		if sourceKind == KIND.Morsel or sourceKind == V.Piece then
			recipe, attrs = source:GetAttribute(A.Recipe), TableItems.read(source)
			return recipe, attrs, keepsSize(recipe)
		elseif sourceKind == KIND.Meat then
			recipe, attrs = RECIPE.Piece, stripAttrs(source)
		elseif kind ~= nil and world.laidOf ~= nil then
			local from = {
				item = source:GetAttribute(A.FoodItem),
				food = source:GetAttribute(A.Food),
				recipe = source:GetAttribute(A.Recipe),
			}
			recipe, attrs = world.laidOf(kind, from)
		end
		if attrs ~= nil then
			attrs[A.Pivot], attrs[A.Seed] = CFrame.identity, source:GetAttribute(A.Seed)
		end
		return recipe, attrs, keepsSize(recipe)
	end

	-- the item's own piece, built by its recipe as the table draws it, and whether it keeps its own size (tipSpec's); nil
	-- (warned, with why) when none builds
	local function tipPiece(source: Entry, kind: string?): (Inst?, boolean)
		local recipe, attrs, keeps = tipSpec(source, kind)
		local def = TableDetail.recipe(recipe)
		local ok, built = false, "no recipe for it"
		if def ~= nil and attrs ~= nil then
			ok, built = pcall(def.full, nil, attrs)
		end
		if ok and typeof(built) == "Instance" and #parts(built) > 0 then
			return built, keeps
		elseif ok and typeof(built) == "Instance" then
			built:Destroy()
		end
		local why = if ok then "it builds nothing" else tostring(built)
		warnOnce(
			"piece" .. tostring(recipe) .. tostring(kind),
			"a "
				.. tostring(kind)
				.. " of a "
				.. tostring(world.kindOf(source))
				.. " source, recipe "
				.. tostring(recipe)
				.. ": "
				.. why
				.. "; a plain morsel shows"
		)
		return nil, false
	end

	-- the parts' box in `frame`'s axes (each part's turn counted): its low and high corners
	local function boxIn(list: { Inst }, frame: any): ({ number }, { number })
		local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
		for _, p in list do
			local rel, half = frame:ToObjectSpace(p.CFrame), p.Size * 0.5
			local c, x, y, z = rel.Position, rel.XVector, rel.YVector, rel.ZVector
			for i, axis in AXES do
				local reach = math.abs(x[axis]) * half.X + math.abs(y[axis]) * half.Y + math.abs(z[axis]) * half.Z
				lo[i], hi[i] = math.min(lo[i], c[axis] - reach), math.max(hi[i], c[axis] + reach)
			end
		end
		return lo, hi
	end

	-- the piece at the utensil's tip, named PART.Morsel: each part's full size and place about the tip kept on it, and
	-- the tip's place on the utensil's held part kept on the piece (fullAtAttr), so a trim scales the whole piece about
	-- the tip. A piece that keeps its own size (`keeps`: a strip, a leaf, a wrap) is pinched at one end, laid along the
	-- sticks by TipGrip (`across`: the axis of the tip's frame the sticks lie apart along); any other is no longer than a
	-- morsel's longest side, the tips at its centre
	local function mount(piece: Inst, model: Inst, tip: any, primary: Inst, keeps: boolean, across: { number })
		local M = V.Morsel
		local extent = piece:GetExtentsSize()
		local longest, fit = math.max(extent.X, extent.Y, extent.Z), math.max(M.L, M.W, M.H)
		local k = if keeps or longest <= fit then 1 else fit / longest
		local pivot = piece:GetPivot()
		local list = parts(piece)
		local lay: TipGrip.Lay? = nil
		if keeps then
			local lo, hi = boxIn(list, pivot)
			lay = TipGrip.lay(lo, hi, V.TipGripShare, across)
		end
		local turn = if lay ~= nil
			then CFrame.fromMatrix(Vector3.zero, vector(lay.right), vector(lay.up), vector(lay.back))
			else CFrame.identity
		for _, p in list do
			local rel = pivot:ToObjectSpace(p.CFrame)
			local from = rel.Position
			local at = if lay ~= nil
				then CFrame.new(vector(TipGrip.place(lay, listOf(from)))) * turn * rel.Rotation
				else rel.Rotation + from * k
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

	-- the food on the chopsticks at `base` (their foot; brief 74 item 35: the chopsticks hold every food):
	-- HeldTools.chopsticks (the holder's CHOPSTICKS cosmetic by flairId, else the house pair; its length along base's
	-- -z, Kit.Food.Eat.Chopsticks L long), every part marked here as the utensil's; then the item's own piece (tipPiece,
	-- by the Hand.ITEM `kind` it is carried as), else the plain morsel, at their tip. Its PrimaryPart is the pair's
	-- largest part and its pivot the base
	local function utensilModel(source: Entry, base: any, flairId: string?, kind: string?): (Inst, Inst)
		local M = V.Morsel
		local model = HeldTools.chopsticks(flairId)
		local stick = largest(model)
		-- each part moved from the pair's pivot to the base (a Model's pivot is its PrimaryPart's once set, below)
		local from = model:GetPivot()
		for _, p in parts(model) do
			p.CFrame = base * from:ToObjectSpace(p.CFrame)
			p:SetAttribute(utensilAttr, true) -- the pair, not the food (the hotbar's picture leaves it out)
		end
		local tip = base * CFrame.new(0, 0, -V.Chopsticks.L)
		-- the plain morsel at the tip, coloured from its dish
		local function plain(): Inst
			local material, color = morselLook(source)
			local p = Instance.new("Part")
			p.Name = PART.Morsel
			p.Size = Vector3.new(M.W, M.H, M.L)
			p.CFrame = tip
			p.Material, p.Color = material, color
			p.Parent = model
			return p
		end
		local primary: Inst
		if stick == nil then
			warnOnce("noSticks", "the held chopsticks have no part: a plain morsel is held alone")
			primary = plain()
		else
			primary = stick
			local piece, keeps = tipPiece(source, kind)
			if piece ~= nil then
				mount(piece, model, tip, primary, keeps, TipGrip.across(boxIn(parts(model), tip)))
			else
				plain()
			end
		end
		model.PrimaryPart = primary
		primary.PivotOffset = primary.CFrame:ToObjectSpace(base)
		return model, primary
	end

	-- the item on the chopsticks, in the hand (the left for a LEFT-HANDED player): the holder's CHOPSTICKS cosmetic
	-- (world.flairOf, ToolActs', when wired), else the house pair, the item's own model at the tips by its Hand.ITEM kind
	-- (none: a plain morsel, warned, unless the source stands as its own). utensil is the held record's
	-- (Hand.utensilFor's: the chopsticks for every food), kept for the callers' shape
	function world.holdFood(char: Diner, source: Entry, _utensil: string?, kind: string?): Entry?
		local left = isLeft(char)
		local grip = handOf(char, left)
		if grip == nil then
			return nil
		end
		local flairOf = world.flairOf
		local flairId = if flairOf ~= nil then flairOf(char) else nil
		local model, primary = utensilModel(source, fromFist(grip, left, { 0, 0, -V.GripOut }), flairId, kind)
		attach(char, model, grip, primary)
		return model
	end

	-- an entry held whole on the chopsticks (a lifted grill piece, frozen): holdFood's pair is its copy, as hold's is, so
	-- release and consume take the pair with the entry; the entry is Held and its holder the character
	function world.holdWhole(char: Diner, entry: Entry, utensil: string?, kind: string?): Entry?
		local model = world.holdFood(char, entry, utensil, kind)
		if model == nil then
			return nil
		end
		copies[entry], holders[entry] = model, char
		TableItems.set(entry, { [A.Held] = true })
		return entry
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

	-- a carried item's copy for its Tool, loose: the entry's own copy (utensil nil), or the morsel on the chopsticks (the
	-- owner's CHOPSTICKS cosmetic by flairId, else the house pair)
	function world.toolModel(entry: Entry, utensil: string?, kind: string, flairId: string?): Inst?
		if utensil ~= nil then
			local model, primary = utensilModel(entry, CFrame.identity, flairId, kind)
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
	-- Kit.Food.Tools.Grip row, with no entry held: made ready once, while it has no PrimaryPart (led by its largest part,
	-- its pivot kept, its parts welded, its grip box and the gear kept on it as a Tool's copy's), then seated as
	-- gripModel seats a copy
	function world.gripSeat(char: Diner, model: Inst, gear: string, left: boolean?): boolean
		if model.PrimaryPart == nil then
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
	function world.trimHeld(char: Diner, scale: number, left: number): boolean
		local mine = heldModel[char]
		local held = if mine ~= nil and mine.Parent ~= nil then mine else char:FindFirstChild(V.HeldName)
		local primary = if held ~= nil then held.PrimaryPart else nil
		if held == nil or primary == nil then
			return false
		end
		-- a meshed food with bite stages shows its bite stage (sculpted smaller) at the size it was built; one without
		-- (a slab meat standing for a long piece) is scaled below as a parts one is
		local meshed = FoodMeshModels.meshedIn(held)
		if meshed ~= nil and m.Hand ~= nil and FoodMeshModels.bitten(meshed) then
			FoodMeshModels.restage(meshed, { [m.Hand.ATTR.EntryBitesLeft] = left })
			return true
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
			FoodMeshModels.restage(copy, { [A.Level] = level })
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
