--!strict
-- A food or drink Tool's copy, its size and its grip box (brief 40 items 2 and 3; ModuleScript
-- ServerScriptService.DalbitFood.HeldSize): the Roblox side EatHeldModel builds a Tool's copy with, and ToolDrop lays a
-- dropped one down with.
--
--   HeldSize.scaleOf(model, names) -> number      the copy's scale from its table size (names.scale; 1 without one)
--   HeldSize.set(model, scale, names) -> boolean  the copy at `scale` times its table size; false when it can't be (no
--       PrimaryPart, or a utensil copy with no food at its tips), the copy unchanged. A copy with no utensil grows about
--       its PrimaryPart, its pivot staying where it was on its parts (PrimaryPart.PivotOffset scaled with them); a copy
--       on a utensil keeps the utensil (parts marked names.utensil) and grows only its food about the tip (a piece's
--       tip, kept on the piece Model as names.fullAt, or the plain morsel's own centre). Each part's full size and place
--       (names.fullSize, fullAt) and a liquid's or foam's full pose and height (names.relCF, fullH, setFill's:
--       FoodModels.ATTR) scale with it, so bites and sips go on from the copy's own size. A part welded to the
--       PrimaryPart (names.weld) comes off its weld to move and back on, as EatHeldModel's trims do
--   HeldSize.isUtensil(model, names) -> boolean   the copy rides a utensil (a part marked names.utensil)
--   HeldSize.box(model, names) -> (Vector3, Vector3)   the copy's grip box in its pivot's axes, its centre and size: the
--       box round its parts, a utensil copy's round its food (ToolGrip.Item)
--   HeldSize.weld(a, b, name)                      a WeldConstraint named `name` holding b to a, under b
-- Types: Names.
local HeldSize = {}

-- the names read and written on the copy: Kit.Food.Tools' UtensilAttribute, ScaleAttribute, FullSizeAttribute and
-- FullAtAttribute; FoodModels.ATTR's RelCF and FullH; EatNames.PART's Morsel and HeldWeld
export type Names = {
	utensil: string,
	scale: string,
	fullSize: string,
	fullAt: string,
	relCF: string,
	fullH: string,
	morsel: string,
	weld: string,
}

-- Roblox's class names
local CLASS = table.freeze({ Part = "BasePart" })
-- a scale this close to the copy's own is the copy's own
local SAME = 1e-9

function HeldSize.weld(a: BasePart, b: BasePart, name: string)
	local w = Instance.new("WeldConstraint")
	w.Name = name
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

local function parts(root: Instance): { BasePart }
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA(CLASS.Part) then
			table.insert(out, d :: BasePart)
		end
	end
	return out
end

function HeldSize.isUtensil(model: Instance, names: Names): boolean
	for _, p in parts(model) do
		if p:GetAttribute(names.utensil) == true then
			return true
		end
	end
	return false
end

function HeldSize.scaleOf(model: Instance, names: Names): number
	local s = model:GetAttribute(names.scale)
	return if type(s) == "number" and s > 0 then s else 1
end

-- a place with its offset k times as far
local function scaled(cf: CFrame, k: number): CFrame
	return cf.Rotation + cf.Position * k
end

-- the part's recorded full size, place and liquid pose k times as large (place only when kept about the same anchor)
local function rescaleAttributes(p: BasePart, k: number, names: Names, withAt: boolean)
	local size, at = p:GetAttribute(names.fullSize), p:GetAttribute(names.fullAt)
	if typeof(size) == "Vector3" then
		p:SetAttribute(names.fullSize, size * k)
	end
	if withAt and typeof(at) == "CFrame" then
		p:SetAttribute(names.fullAt, scaled(at, k))
	end
	local rel, h = p:GetAttribute(names.relCF), p:GetAttribute(names.fullH)
	if typeof(rel) == "CFrame" then
		p:SetAttribute(names.relCF, scaled(rel, k))
	end
	if type(h) == "number" then
		p:SetAttribute(names.fullH, h * k)
	end
end

-- each part k times its size about anchor, the PrimaryPart staying where it is
local function resize(list: { BasePart }, anchor: CFrame, k: number, primary: BasePart, names: Names, withAt: boolean)
	for _, p in list do
		local rel = anchor:ToObjectSpace(p.CFrame)
		p.Size = p.Size * k
		if p ~= primary then
			local w = p:FindFirstChild(names.weld)
			if w ~= nil then
				w:Destroy()
			end
			p.CFrame = anchor * scaled(rel, k)
			if w ~= nil then
				HeldSize.weld(primary, p, names.weld)
			end
		end
		rescaleAttributes(p, k, names, withAt)
	end
end

function HeldSize.set(model: Model, scale: number, names: Names): boolean
	local k = scale / HeldSize.scaleOf(model, names)
	if math.abs(k - 1) < SAME then
		return true
	end
	local primary = model.PrimaryPart
	if primary == nil then
		return false
	end
	if HeldSize.isUtensil(model, names) then
		local food = model:FindFirstChild(names.morsel)
		local tip = if food ~= nil then food:GetAttribute(names.fullAt) else nil
		if food ~= nil and food:IsA(CLASS.Part) then
			local part = food :: BasePart
			-- the plain morsel's full place is kept about the utensil's held part, not its own centre: left as it is
			resize({ part }, part.CFrame, k, primary, names, false)
		elseif food ~= nil and typeof(tip) == "CFrame" then
			resize(parts(food), primary.CFrame * tip, k, primary, names, true)
		else
			return false
		end
	else
		resize(parts(model), primary.CFrame, k, primary, names, true)
		primary.PivotOffset = scaled(primary.PivotOffset, k)
	end
	model:SetAttribute(names.scale, scale)
	return true
end

function HeldSize.box(model: Model, names: Names): (Vector3, Vector3)
	local pivot = model:GetPivot()
	local utensil = HeldSize.isUtensil(model, names)
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, p in parts(model) do
		if utensil and p:GetAttribute(names.utensil) == true then
			continue
		end
		local rel = pivot:ToObjectSpace(p.CFrame)
		local half = p.Size * 0.5
		local c, x, y, z = rel.Position, rel.XVector, rel.YVector, rel.ZVector
		local centre, axes = { c.X, c.Y, c.Z }, { { x.X, y.X, z.X }, { x.Y, y.Y, z.Y }, { x.Z, y.Z, z.Z } }
		for i = 1, 3 do
			local a = axes[i]
			local reach = math.abs(a[1]) * half.X + math.abs(a[2]) * half.Y + math.abs(a[3]) * half.Z
			lo[i], hi[i] = math.min(lo[i], centre[i] - reach), math.max(hi[i], centre[i] + reach)
		end
	end
	if lo[1] > hi[1] then
		return Vector3.zero, Vector3.zero
	end
	local mid = Vector3.new((lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2)
	return mid, Vector3.new(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3])
end

return table.freeze(HeldSize)
