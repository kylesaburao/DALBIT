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
-- Values: Kit.Food.Eat (GripPart, GripPartR6, GripDown, GripOut, HeldName, Piece, Chopsticks, Morsel),
-- Kit.Food.Detail.Attr, Kit.Finish (Banchan, Stew), Kit.Food.Table.CutKind and Kit.Food.Grill.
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

local function weld(a: Inst, b: Inst, name: string)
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

	-- [entry] = its held copy (a Model under the holder); [entry] = the character holding it
	local copies: { [Entry]: Inst } = {}
	local holders: { [Entry]: Diner } = {}
	setmetatable(copies, WEAK)
	setmetatable(holders, WEAK)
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
		if copy == nil then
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

	-- welds the model's parts to its PrimaryPart and that to the hand, unanchored and weightless
	local function attach(char: Diner, model: Inst, grip: Inst, primary: Inst)
		for _, p in parts(model) do
			if p ~= primary then
				weld(primary, p, PART.HeldWeld)
			end
		end
		weld(grip, primary, PART.HeldGrip)
		for _, p in parts(model) do
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
		end
		model.Name = V.HeldName
		model.Parent = char
	end

	-- a copy of the entry from its recipe's full, in the hand; the entry is Held
	function world.hold(char: Diner, entry: Entry): Entry?
		local grip = hand(char)
		local def = if grip ~= nil then TableDetail.recipe(entry:GetAttribute(A.Recipe)) else nil
		if grip == nil or def == nil then
			return nil
		end
		local ok, built = pcall(def.full, nil, TableItems.read(entry), entry)
		local isModel = ok and typeof(built) == "Instance"
		local copy: Inst = built
		local primary = if isModel then largest(copy) else nil
		if primary == nil then
			if isModel then
				copy:Destroy()
			end
			return nil
		end
		-- the held part leads, and the model's pivot stays where it was on it (a part's PivotOffset)
		local pivot = copy:GetPivot()
		copy.PrimaryPart = primary
		primary.PivotOffset = primary.CFrame:ToObjectSpace(pivot)
		local height = copy:GetExtentsSize().Y
		copy:PivotTo(grip.CFrame * CFrame.new(0, -height * V.GripDown, -V.GripOut))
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

	-- the morsel on its utensil: tool, a pair's sizes ({ L, W, Gap, Finish }; Kit.Food.Hand.Tools'), the chopsticks when nil
	function world.holdFood(char: Diner, source: Entry, tool: any?): Entry?
		local grip = hand(char)
		if grip == nil then
			return nil
		end
		local C, M = if tool ~= nil then tool else V.Chopsticks, V.Morsel
		local model = Instance.new("Model")
		local base = grip.CFrame * CFrame.new(0, 0, -V.GripOut)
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
			stick = part(
				PART.Chopstick,
				Vector3.new(C.W, C.W, C.L),
				base * CFrame.new(i * C.Gap / 2, 0, -C.L / 2),
				C.Finish[1],
				C.Finish[2]
			)
		end
		local material, color = morselLook(source)
		part(PART.Morsel, Vector3.new(M.W, M.H, M.L), base * CFrame.new(0, 0, -C.L), material, color)
		local primary: Inst = stick
		model.PrimaryPart = primary
		attach(char, model, grip, primary)
		return model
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

	-- each trimmed part's full size and its place on the held part, as first trimmed, so every bite scales from full
	local fullSize: { [Inst]: { size: any, at: any } } = {}
	setmetatable(fullSize, WEAK)
	local function fullOf(p: Inst, primary: Inst): { size: any, at: any }
		local full = fullSize[p]
		if full == nil then
			full = { size = p.Size, at = primary.CFrame:ToObjectSpace(p.CFrame) }
			fullSize[p] = full
		end
		return full
	end

	-- a whole held copy at `scale` of its full size about its PrimaryPart (welded to the hand, so it stays): the other
	-- parts come off their welds to move, and back on, as setFill's liquid does
	local function shrink(copy: Inst, primary: Inst, scale: number)
		for _, p in parts(copy) do
			local full = fullOf(p, primary)
			p.Size = full.size * scale
			if p ~= primary then
				local w = p:FindFirstChild(PART.HeldWeld)
				if w ~= nil then
					w:Destroy()
				end
				p.CFrame = primary.CFrame * (full.at.Rotation + full.at.Position * scale)
				weld(primary, p, PART.HeldWeld)
			end
		end
	end

	-- the held food at `scale` of its full size: the morsel on the chopsticks or spoon, else the held copy; false when
	-- the character has no held model to show it on (EatFood warns)
	function world.trimHeld(char: Diner, scale: number): boolean
		local held = char:FindFirstChild(V.HeldName)
		local primary = if held ~= nil then held.PrimaryPart else nil
		if held == nil or primary == nil then
			return false
		end
		local morsel = held:FindFirstChild(PART.Morsel)
		if morsel ~= nil then
			morsel.Size = fullOf(morsel, primary).size * scale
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
