--!strict
-- The held model in the hand (part of Eat; phase 6b1, brief 22 A6; brief 31 B0): the Roblox side of holding. Holding a
-- glass or a bottle builds a server copy of its entry from its recipe's full (TableDetail), welded in the hand as Model
-- <Eat.HeldName> carrying TableKey and ItemId, and marks the entry Held (the clients hide theirs); food is a pair of
-- chopsticks with a morsel coloured from its dish. It owns the bookkeeping of which entry is held by whom and as which
-- copy.
--
--   EatHeldModel.install(world, m)   adds to EatWorld's world: copies ([entry] = its held copy), holders ([entry] = the
--       character), holderOf(entry), setFill(entry, f) (the entry's Fill, shown on its copy), hold(char, entry) ->
--       entry?, holdFood(char, source, tool?) -> chopsticks (or tool's pair) Model?, release(char, record),
--       consume(entry), rebuild(entry) -> boolean (the held copy built again from its entry); the bites (EatFood's):
--       setBitesLeft(char, left?) (Hand.ATTR.BitesLeft, C3), trimHeld(char, scale) -> shown (the held food at that
--       fraction of its full size: the chopsticks' morsel, or a whole copy about its held part) and heldLevel(entry,
--       level) (a held dish's copy at that Level, FoodModels.setLevel), keepBites(entry, left?) and keptBites(entry) ->
--       number? (Hand.ATTR.EntryBitesLeft: a half-eaten food's bites left on its entry); m is EatWorld.new's, with Hand
--       (ReplicatedStorage.DalbitFood.Hand) when the hand is wired: a held glass's or bottle's Fill is also the
--       holder's Hand.ATTR.Fill (HeldFill, C3)
--   The tools' (brief 37): toolModel(entry, utensil?) -> Model? (a carried item's visible copy, built loose for its
--       Tool: the entry's recipe's full, or with a utensil the morsel on that pair; named Eat.HeldName, unanchored and
--       weightless, not yet in a hand; where it sits on the hand kept on it as Kit.Food.Tools.GripAttribute);
--       gripModel(char, entry, model) -> boolean (that copy welded at the hand where it is, in the Tool, and the entry
--       held by the character as hold's copy is; false, warned, with no hand, PrimaryPart or GripAttribute);
--       letGo(char, entry) (the copy off the hand and the entry no longer held, the copy kept for the Tool);
--       toolLook(model) -> Model? (a model built elsewhere, a given drink's, made ready as toolModel's copy). Whichever
--       model the character holds, a Tool's or one under the character, is the one trimHeld trims (heldModel). A
--       utensil's parts carry Kit.Food.Tools.UtensilAttribute, so the hotbar's picture leaves them out.
-- Values: Kit.Food.Eat (GripPart, GripPartR6, GripDown, GripOut, HeldName, Piece, Chopsticks, Morsel),
-- Kit.Food.Detail.Attr, Kit.Food.Tools (UtensilAttribute, GripAttribute, FullSizeAttribute, FullAtAttribute), Kit.Finish
-- (Banchan, Stew), Kit.Food.Table.CutKind and Kit.Food.Grill.
local EatNames = require("./EatNames")

local KIND, PART = EatNames.KIND, EatNames.PART

-- the world's values, as Eat.core's modules name them (EatHold.Diner, EatHold.Entry): Instances, typed as any so the
-- offline luau-analyze, which has no Roblox type definitions, reports only real problems
type Diner = any -- a character Model
type Entry = any -- a TableItems entry (or a held model)
type Inst = any -- any other Instance (a part, a folder, a Humanoid)

local EatHeldModel = {}

-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })

local function weld(a: Inst, b: Inst, name: string): Inst
	local w = Instance.new("WeldConstraint")
	w.Name = name
	w.Part0, w.Part1 = a, b
	w.Parent = b
	return w
end

local function parts(model: Inst): { Inst }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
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
	local utensilAttr = Kit.Food.Tools.UtensilAttribute
	local gripAttr = Kit.Food.Tools.GripAttribute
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

	local function hand(char: Diner): Inst?
		return char:FindFirstChild(V.GripPart) or char:FindFirstChild(V.GripPartR6)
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
	local function lead(copy: Inst): (Inst?, Inst?, any)
		local primary = largest(copy)
		if primary == nil then
			copy:Destroy()
			return nil, nil, nil
		end
		local pivot = copy:GetPivot()
		copy.PrimaryPart = primary
		primary.PivotOffset = primary.CFrame:ToObjectSpace(pivot)
		local height = copy:GetExtentsSize().Y
		return copy, primary, CFrame.new(0, -height * V.GripDown, -V.GripOut)
	end

	local function copyOf(entry: Entry): (Inst?, Inst?, any)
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

	-- a copy of the entry from its recipe's full, in the hand; the entry is Held
	function world.hold(char: Diner, entry: Entry): Entry?
		local grip = hand(char)
		if grip == nil then
			return nil
		end
		local copy, primary, at = copyOf(entry)
		if copy == nil or primary == nil then
			return nil
		end
		copy:PivotTo(grip.CFrame * at)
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

	-- a warning, once per reason for this world's life
	local warned: { [string]: boolean } = {}
	local function warnOnce(reason: string, message: string)
		if warned[reason] == nil then
			warned[reason] = true
			warn("EatHeldModel: " .. message)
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

	-- the morsel on its utensil at `base` (the pair's foot): tool, a pair's sizes ({ L, W, Gap, Finish };
	-- Kit.Food.Hand.Tools'), the chopsticks when nil; the pair's parts marked as the utensil's; its pivot is the base
	local function utensilModel(source: Entry, tool: any?, base: any): (Inst, Inst)
		local C, M = if tool ~= nil then tool else V.Chopsticks, V.Morsel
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
		local stick: Inst? = nil
		for i = -1, 1, 2 do
			local p = part(
				PART.Chopstick,
				Vector3.new(C.W, C.W, C.L),
				base * CFrame.new(i * C.Gap / 2, 0, -C.L / 2),
				C.Finish[1],
				C.Finish[2]
			)
			p:SetAttribute(utensilAttr, true)
			stick = p
		end
		local material, color = morselLook(source)
		part(PART.Morsel, Vector3.new(M.W, M.H, M.L), base * CFrame.new(0, 0, -C.L), material, color)
		local primary: Inst = stick
		model.PrimaryPart = primary
		primary.PivotOffset = primary.CFrame:ToObjectSpace(base)
		return model, primary
	end

	-- the morsel on its utensil, in the hand
	function world.holdFood(char: Diner, source: Entry, tool: any?): Entry?
		local grip = hand(char)
		if grip == nil then
			return nil
		end
		local model, primary = utensilModel(source, tool, grip.CFrame * CFrame.new(0, 0, -V.GripOut))
		attach(char, model, grip, primary)
		return model
	end

	-- a carried item's copy for its Tool, loose: the entry's own copy, or the morsel on that utensil
	function world.toolModel(entry: Entry, utensil: string?): Inst?
		if utensil ~= nil then
			local tools = Kit.Food.Hand.Tools
			local model, primary = utensilModel(entry, tools[utensil], CFrame.identity)
			weldParts(model, primary)
			model:SetAttribute(gripAttr, CFrame.new(0, 0, -V.GripOut))
			return model
		end
		local copy, primary, at = copyOf(entry)
		if copy == nil or primary == nil then
			return nil
		end
		weldParts(copy, primary)
		copy:SetAttribute(gripAttr, at)
		return copy
	end

	-- a model built elsewhere (a given drink's own look) made ready for its Tool as toolModel's copy is; nil when it has
	-- no part
	function world.toolLook(model: Inst): Inst?
		local copy, primary, at = lead(model)
		if copy == nil or primary == nil then
			return nil
		end
		weldParts(copy, primary)
		copy:SetAttribute(gripAttr, at)
		return copy
	end

	-- a Tool's copy welded at the character's hand, where it stays in its Tool; the entry held as hold's copy is. False
	-- (warned once per reason) when the character has no hand, the copy no PrimaryPart or no grip offset
	function world.gripModel(char: Diner, entry: Entry, model: Inst): boolean
		local grip = hand(char)
		local primary = model.PrimaryPart
		local at = model:GetAttribute(gripAttr)
		if grip == nil then
			warnOnce("gripHand", "a character has no " .. V.GripPart .. " for a tool's copy: it stays in the Backpack")
			return false
		elseif primary == nil then
			warnOnce("gripPrimary", "a tool's copy has no PrimaryPart: it stays in the Backpack")
			return false
		elseif typeof(at) ~= "CFrame" then
			warnOnce("gripAt", "a tool's copy has no " .. gripAttr .. " CFrame: it stays in the Backpack")
			return false
		end
		local old = primary:FindFirstChild(PART.HeldGrip)
		if old ~= nil then
			old:Destroy()
		end
		model:PivotTo(grip.CFrame * at)
		weld(grip, primary, PART.HeldGrip)
		copies[entry], holders[entry], heldModel[char] = model, char, model
		TableItems.set(entry, { [A.Held] = true })
		if m.Hand ~= nil then
			char:SetAttribute(m.Hand.ATTR.Fill, entry:GetAttribute(A.Fill))
		end
		return true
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

	-- each trimmed part's full size and its place on the held part, as first trimmed, so every bite scales from full:
	-- kept on the part itself (fullSizeAttr, fullAtAttr), which lasts as long as the part does
	local fullSizeAttr, fullAtAttr = Kit.Food.Tools.FullSizeAttribute, Kit.Food.Tools.FullAtAttribute
	local function fullOf(p: Inst, primary: Inst): (any, any)
		local size, at = p:GetAttribute(fullSizeAttr), p:GetAttribute(fullAtAttr)
		if typeof(size) == "Vector3" and typeof(at) == "CFrame" then
			return size, at
		end
		size, at = p.Size, primary.CFrame:ToObjectSpace(p.CFrame)
		p:SetAttribute(fullSizeAttr, size)
		p:SetAttribute(fullAtAttr, at)
		return size, at
	end

	-- a whole held copy at `scale` of its full size about its PrimaryPart (welded to the hand, so it stays): the other
	-- parts come off their welds to move, and back on, as setFill's liquid does
	local function shrink(copy: Inst, primary: Inst, scale: number)
		for _, p in parts(copy) do
			local size, at = fullOf(p, primary)
			p.Size = size * scale
			if p ~= primary then
				local w = p:FindFirstChild(PART.HeldWeld)
				if w ~= nil then
					w:Destroy()
				end
				p.CFrame = primary.CFrame * (at.Rotation + at.Position * scale)
				weld(primary, p, PART.HeldWeld)
			end
		end
	end

	-- the held food at `scale` of its full size: the morsel on the chopsticks or spoon, else the held copy; false when
	-- the character has no held model to show it on (EatFood warns)
	function world.trimHeld(char: Diner, scale: number): boolean
		local mine = heldModel[char]
		local held = if mine ~= nil and mine.Parent ~= nil then mine else char:FindFirstChild(V.HeldName)
		local primary = if held ~= nil then held.PrimaryPart else nil
		if held == nil or primary == nil then
			return false
		end
		local morsel = held:FindFirstChild(PART.Morsel)
		if morsel ~= nil then
			local size = fullOf(morsel, primary)
			morsel.Size = size * scale
			return true
		end
		shrink(held, primary, scale)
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
