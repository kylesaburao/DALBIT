-- The held model in the hand (part of Eat; phase 6b1, brief 22 A6; brief 31 B0): the Roblox side of holding. Holding a
-- glass or a bottle builds a server copy of its entry from its recipe's full (TableDetail), welded in the hand as Model
-- <Eat.HeldName> carrying TableKey and ItemId, and marks the entry Held (the clients hide theirs); food is a pair of
-- chopsticks with a morsel coloured from its dish. It owns the bookkeeping of which entry is held by whom and as which
-- copy.
--
--   EatHeldModel.install(world, m)   adds to EatWorld's world: copies ([entry] = its held copy), holders ([entry] = the
--       character), holderOf(entry), setFill(entry, f) (the entry's Fill, shown on its copy), hold(char, entry) ->
--       entry?, holdFood(char, source) -> chopsticks Model?, release(char, record), consume(entry); m is EatWorld.new's
-- Values: Kit.Food.Eat (GripPart, GripPartR6, GripDown, GripOut, HeldName, Piece, Chopsticks, Morsel),
-- Kit.Food.Detail.Attr, Kit.Finish (Banchan, Stew), Kit.Food.Table.CutKind and Kit.Food.Grill.
local EatHeldModel = {}

local HELD_WELD, HELD_GRIP = "HeldWeld", "HeldGrip"

local function weld(a: BasePart, b: BasePart, name: string)
	local w = Instance.new("WeldConstraint")
	w.Name = name
	w.Part0, w.Part1 = a, b
	w.Parent = b
	return w
end

local function parts(model: Instance): { BasePart }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- the largest part that is not a liquid or a foam (setFill resizes those): the held model's PrimaryPart
local function largest(model: Model): BasePart?
	local best, size = nil, -1
	for _, p in parts(model) do
		local v = p.Size.X * p.Size.Y * p.Size.Z
		if p.Name ~= "Liquid" and p.Name ~= "Foam" and v > size then
			best, size = p, v
		end
	end
	return best
end

function EatHeldModel.install(world, m)
	local V, A, Kit, FoodModels, Grill, TableItems, TableDetail =
		m.V, m.A, m.Kit, m.FoodModels, m.Grill, m.TableItems, m.TableDetail

	world.copies = setmetatable({}, { __mode = "k" }) -- [entry] = its held copy (a Model under the holder)
	world.holders = setmetatable({}, { __mode = "k" }) -- [entry] = the character holding it

	function world.holderOf(entry)
		return if entry:GetAttribute(A.Held) == true then world.holders[entry] else nil
	end

	-- the entry's Fill, shown on its held copy: the copy's liquid and foam are welded to its PrimaryPart, so they come
	-- off for setFill to move them, and back on
	function world.setFill(entry, f)
		TableItems.set(entry, { [A.Fill] = f })
		local copy = world.copies[entry]
		if not copy then
			return
		end
		local primary = copy.PrimaryPart
		local loose = {}
		for _, name in { "Liquid", "Foam" } do
			local p = copy:FindFirstChild(name)
			local w = p and p:FindFirstChild(HELD_WELD)
			if w then
				w:Destroy()
				table.insert(loose, p)
			end
		end
		FoodModels.setFill(copy, f)
		for _, p in loose do
			weld(primary, p, HELD_WELD)
		end
	end

	local function hand(char): BasePart?
		return char:FindFirstChild(V.GripPart) or char:FindFirstChild(V.GripPartR6)
	end

	-- welds the model's parts to its PrimaryPart and that to the hand, unanchored and weightless
	local function attach(char, model: Model, grip: BasePart, primary: BasePart)
		for _, p in parts(model) do
			if p ~= primary then
				weld(primary, p, HELD_WELD)
			end
		end
		weld(grip, primary, HELD_GRIP)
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
	function world.hold(char, entry)
		local grip = hand(char)
		local def = grip and TableDetail.recipe(entry:GetAttribute(A.Recipe))
		if not def then
			return nil
		end
		local ok, copy = pcall(def.full, nil, TableItems.read(entry), entry)
		local primary = ok and typeof(copy) == "Instance" and largest(copy)
		if not primary then
			if ok and typeof(copy) == "Instance" then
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
		world.copies[entry], world.holders[entry] = copy, char
		TableItems.set(entry, { [A.Held] = true })
		return entry
	end

	-- the colour and material of the food a dish holds, for the morsel: a banchan's food, the stew, a taken piece's down
	-- side as it was taken; the chopsticks' own for anything else
	local function morselLook(source): (Enum.Material, Color3)
		local C = V.Chopsticks
		local food = nil
		local kind = world.kindOf(source)
		if kind == "Banchan" then
			food = Kit.Finish.Banchan[source:GetAttribute(A.Food) or 1]
		elseif kind == "Stew" then
			food = Kit.Finish.Stew
		elseif kind == V.Piece then
			local piece = Grill.decode(source:GetAttributes())
			local cutKind = piece and Kit.Food.Table.CutKind[piece.cls]
			if piece and cutKind then
				local stage, fraction = Grill.stage(piece, piece.down, piece.downAt, Kit.Food.Grill)
				local color, material = FoodModels.tone(cutKind, stage, fraction, source:GetAttribute(A.MeatClass))
				return Enum.Material[material], color
			end
		end
		food = food or C.Finish
		return food[1], food[2]
	end

	function world.holdFood(char, source)
		local grip = hand(char)
		if not grip then
			return nil
		end
		local C, M = V.Chopsticks, V.Morsel
		local model = Instance.new("Model")
		local base = grip.CFrame * CFrame.new(0, 0, -V.GripOut)
		local function part(name, size, at, material, color)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.CFrame = at
			p.Material, p.Color = material, color
			p.Anchored = true
			p.Parent = model
			return p
		end
		local stick
		for i = -1, 1, 2 do
			stick = part("Chopstick", Vector3.new(C.W, C.W, C.L), base * CFrame.new(i * C.Gap / 2, 0, -C.L / 2),
				C.Finish[1], C.Finish[2])
		end
		local material, color = morselLook(source)
		part("Morsel", Vector3.new(M.W, M.H, M.L), base * CFrame.new(0, 0, -C.L), material, color)
		model.PrimaryPart = stick
		attach(char, model, grip, stick)
		return model
	end

	-- the item goes back: a held entry's copy goes and the entry shows on its table again (its Fill is already
	-- written); the chopsticks just go (the food stays in the dish)
	function world.release(char, rec)
		local model = rec.model
		if not model then
			return
		end
		local copy = world.copies[model]
		if copy then
			world.copies[model], world.holders[model] = nil, nil
			copy:Destroy()
			TableItems.set(model, { [A.Held] = TableItems.NONE })
			return
		end
		model:Destroy()
	end
	function world.consume(entry)
		local copy = world.copies[entry]
		if copy then
			copy:Destroy()
		end
		world.copies[entry], world.holders[entry] = nil, nil
		TableItems.remove(entry)
	end
end

return EatHeldModel
