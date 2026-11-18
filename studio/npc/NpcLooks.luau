--!strict
-- Turning a look into a character (phases 6e and 6a), shared by every NPC script's looks (ClubLooks' crowd, the
-- house's HouseLooks). Server only. A look is data: skin, the six body scales and Roblox-made catalogue items (each
-- id kept beside its catalogue name), optionally a pair of layered shoes; describe(look, torso) turns it into a
-- HumanoidDescription and build(look, torso) into a rig the caller parents and places. The torso colour is the
-- caller's: a base layer under the layered clothes, so a gap between a top and the trousers reads as clothing.
--
--   NpcLooks.describe(look, torso)   -- the look's HumanoidDescription
--   NpcLooks.buildFrom(desc, name)   -- a fresh R15 character from desc named name, unparented, at rest pose; yields
--                                    -- while the engine loads the catalogue assets. It has no Animate script: the
--                                    -- caller animates it.
--   NpcLooks.build(look, torso)      -- buildFrom(describe(look, torso), look.name)
--   NpcLooks.plain(name)             -- buildFrom an empty HumanoidDescription: Roblox's default body, no items
--   NpcLooks.BASE_LAYER              -- the usual torso colour
--
-- build: Players:CreateHumanoidModelFromDescription, R15. The engine returns the rig unsettled (the classic head off its
-- neck, accessories off their welds) and settles it only a frame after it is parented under the Workspace, and a part
-- anchored before then stays off. restPose places every part from its joints (AnimationConstraints and welds, which
-- nothing but physics solves), so the model comes back whole. The Humanoid's name display is off: no name shows over
-- anyone.
-- Mirror of studio/npc/NpcLooks.luau in the project folder.
local Players = game:GetService("Players")

local NpcLooks = {}

-- The usual torso colour: a dark charcoal base layer under the layered clothes, so a gap between a top and the
-- trousers reads as clothing, not bare skin.
NpcLooks.BASE_LAYER = Color3.fromRGB(38, 38, 42)

export type Item = { id: number, name: string, kind: string }
export type Scales = {
	height: number,
	width: number,
	depth: number,
	head: number,
	proportion: number,
	bodyType: number,
}
-- Body parts by HumanoidDescription property; a look without one wears the default body.
export type Body = { Torso: Item, LeftArm: Item, RightArm: Item, LeftLeg: Item, RightLeg: Item }
-- A pair of layered shoes (a shoe bundle's two assets, kinds LeftShoe and RightShoe); a look without one wears the
-- body's own feet (under its classic pants, when it has them).
export type Shoes = { left: Item, right: Item }
export type Look = {
	name: string,
	role: string?, -- the caller's (ClubLooks.DANCER or ClubLooks.DJ; a house look's uniform or none)
	skin: Color3,
	scales: Scales,
	head: Item,
	body: Body?,
	face: Item,
	pants: Item?, -- classic pants (the club's); none for a look whose layered clothes cover the legs
	layered: { Item }, -- innermost first
	hair: Item,
	accessories: { Item },
	shoes: Shoes?, -- worn inside the layered clothes, so the trousers fall over them
	garments: { string }?, -- a house look's Part garments (Garments' kinds), dressed by HouseLooks.build
	intent: string?, -- a house look's intended appearance in one line, what its captures are judged against
}

local CONSTANTS = table.freeze({
	RIG_TYPE = Enum.HumanoidRigType.R15,
	ROOT_PART = "HumanoidRootPart",
	-- The item kinds a look's slots take: classic head, face, pants and hair and the body parts go into the
	-- HumanoidDescription property of that name; rigid accessories into the slot of their kind; layered clothing
	-- through SetAccessories as the Enum.AccessoryType of its kind, in the look's order.
	CLASSIC_FACE = "ClassicFace",
	CLASSIC_HEAD = "ClassicHead",
	CLASSIC_PANTS = "ClassicPants",
	HAIR = "Hair",
	ACCESSORY_KINDS = table.freeze({ Hat = true, Face = true, Back = true }),
	LAYERS = table.freeze({
		TShirt = Enum.AccessoryType.TShirt,
		Shirt = Enum.AccessoryType.Shirt,
		Sweater = Enum.AccessoryType.Sweater,
		Jacket = Enum.AccessoryType.Jacket,
		Pants = Enum.AccessoryType.Pants,
		Shorts = Enum.AccessoryType.Shorts,
		DressSkirt = Enum.AccessoryType.DressSkirt,
		LeftShoe = Enum.AccessoryType.LeftShoe,
		RightShoe = Enum.AccessoryType.RightShoe,
	}),
})

local function expect(it: Item, kind: string): number
	assert(it.kind == kind, `NpcLooks: {it.name} is {it.kind}, worn as {kind}`)
	return it.id
end

-- A look's HumanoidDescription; torso is the torso's body colour (the caller's base layer under the clothes).
function NpcLooks.describe(look: Look, torso: Color3): HumanoidDescription
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = look.skin
	desc.TorsoColor = torso
	desc.LeftArmColor = look.skin
	desc.RightArmColor = look.skin
	desc.LeftLegColor = look.skin
	desc.RightLegColor = look.skin
	desc.HeightScale = look.scales.height
	desc.WidthScale = look.scales.width
	desc.DepthScale = look.scales.depth
	desc.HeadScale = look.scales.head
	desc.ProportionScale = look.scales.proportion
	desc.BodyTypeScale = look.scales.bodyType
	desc.Head = expect(look.head, CONSTANTS.CLASSIC_HEAD)
	local body = look.body
	if body then
		desc.Torso = expect(body.Torso, "Torso")
		desc.LeftArm = expect(body.LeftArm, "LeftArm")
		desc.RightArm = expect(body.RightArm, "RightArm")
		desc.LeftLeg = expect(body.LeftLeg, "LeftLeg")
		desc.RightLeg = expect(body.RightLeg, "RightLeg")
	end
	desc.Face = expect(look.face, CONSTANTS.CLASSIC_FACE)
	if look.pants then
		desc.Pants = expect(look.pants, CONSTANTS.CLASSIC_PANTS)
	end
	desc.HairAccessory = tostring(expect(look.hair, CONSTANTS.HAIR))
	local slots: { [string]: { string } } = { Hat = {}, Face = {}, Back = {} }
	for _, it in look.accessories do
		assert(CONSTANTS.ACCESSORY_KINDS[it.kind], `NpcLooks: {it.name} is not a rigid accessory ({it.kind})`)
		table.insert(slots[it.kind], tostring(it.id))
	end
	desc.HatAccessory = table.concat(slots.Hat, ",")
	desc.FaceAccessory = table.concat(slots.Face, ",")
	desc.BackAccessory = table.concat(slots.Back, ",")
	-- The layered list, innermost first: the shoes (when the look has them, so the trousers fall over them), then the
	-- clothes in the look's order. Without shoes the list is the look's layered clothes alone.
	local worn: { Item } = {}
	local shoes = look.shoes
	if shoes then
		expect(shoes.left, "LeftShoe")
		expect(shoes.right, "RightShoe")
		table.insert(worn, shoes.left)
		table.insert(worn, shoes.right)
	end
	for _, it in look.layered do
		table.insert(worn, it)
	end
	if #worn > 0 then
		local layered = {}
		for order, it in worn do
			local accessoryType = CONSTANTS.LAYERS[it.kind]
			assert(accessoryType, `NpcLooks: {it.name} is not layered clothing ({it.kind})`)
			table.insert(layered, { AssetId = it.id, AccessoryType = accessoryType, IsLayered = true, Order = order })
		end
		-- false: the list holds only layered clothing and shoes; the rigid accessories set above stay.
		desc:SetAccessories(layered, false)
	end
	return desc
end

-- The rest pose. A joint's Transform (the animated offset) is left out, so Part1 = Part0 * C0 * C1:Inverse(), with C0
-- and C1 an AnimationConstraint's or RigidConstraint's attachment CFrames, or a Motor6D's or Weld's C0 and C1. A
-- WeldConstraint keeps its parts' present relative place. Disabled joints and joints to parts outside the model are
-- left out; a part no joint reaches from the root keeps its CFrame. Joints are not changed.
type Edge = { a: BasePart, b: BasePart, ca: CFrame, cb: CFrame }

local function partIn(model: Model, x: Instance?): BasePart?
	if x and x:IsA("BasePart") and x:IsDescendantOf(model) then
		return x
	end
	return nil
end

-- The model's joints as edges between its BaseParts, in descendant order.
local function edgesOf(model: Model): { Edge }
	local out: { Edge } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") or d:IsA("RigidConstraint") then
			local c = d :: Constraint
			local a0, a1 = c.Attachment0, c.Attachment1
			local p0 = a0 and partIn(model, a0.Parent)
			local p1 = a1 and partIn(model, a1.Parent)
			if c.Enabled and a0 and a1 and p0 and p1 then
				table.insert(out, { a = p0, b = p1, ca = a0.CFrame, cb = a1.CFrame })
			end
		elseif d:IsA("Motor6D") or d:IsA("Weld") then
			local j = d :: Weld
			local p0, p1 = partIn(model, j.Part0), partIn(model, j.Part1)
			if j.Enabled and p0 and p1 then
				table.insert(out, { a = p0, b = p1, ca = j.C0, cb = j.C1 })
			end
		elseif d:IsA("WeldConstraint") then
			local w = d :: WeldConstraint
			local p0, p1 = partIn(model, w.Part0), partIn(model, w.Part1)
			if w.Enabled and p0 and p1 then
				table.insert(out, { a = p0, b = p1, ca = CFrame.identity, cb = p1.CFrame:ToObjectSpace(p0.CFrame) })
			end
		end
	end
	return out
end

-- Every part reached from `root` through `edges`, placed so each edge on the way holds; the first edge to reach a part
-- places it (breadth-first, edges in their order).
local function solve(root: BasePart, rootCFrame: CFrame, edges: { Edge }): { [BasePart]: CFrame }
	local placed: { [BasePart]: CFrame? } = { [root] = rootCFrame }
	local queue = { root }
	local head = 1
	while head <= #queue do
		local key = queue[head]
		head += 1
		local cf = placed[key] :: CFrame
		for _, e in edges do
			if e.a == key and placed[e.b] == nil then
				placed[e.b] = cf * e.ca * e.cb:Inverse()
				table.insert(queue, e.b)
			elseif e.b == key and placed[e.a] == nil then
				placed[e.a] = cf * e.cb * e.ca:Inverse()
				table.insert(queue, e.a)
			end
		end
	end
	return placed :: { [BasePart]: CFrame }
end

-- Moves every part the root reaches to its rest place (the root stays).
local function restPose(model: Model)
	local root = model.PrimaryPart or partIn(model, model:FindFirstChild(CONSTANTS.ROOT_PART))
	assert(root, "NpcLooks: the model has no root part")
	for part, cf in solve(root, root.CFrame, edgesOf(model)) do
		if part ~= root then
			part.CFrame = cf
		end
	end
end

-- A fresh character from a HumanoidDescription, unparented, whole at rest pose, named name.
function NpcLooks.buildFrom(desc: HumanoidDescription, name: string): Model
	local model = Players:CreateHumanoidModelFromDescription(desc, CONSTANTS.RIG_TYPE)
	restPose(model)
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild(CONSTANTS.ROOT_PART)
	assert(humanoid, "NpcLooks: the built character has no Humanoid")
	assert(root and root:IsA("BasePart"), "NpcLooks: the built character has no root part")
	assert(humanoid.HipHeight > 0, "NpcLooks: the built character has no HipHeight")
	if model.PrimaryPart == nil then
		model.PrimaryPart = root
	end
	humanoid.DisplayName = name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	return model
end

-- A fresh character for `look`, unparented, whole at rest pose, named look.name; torso as in describe.
function NpcLooks.build(look: Look, torso: Color3): Model
	return NpcLooks.buildFrom(NpcLooks.describe(look, torso), look.name)
end

-- A plain character (Roblox's default body, no items), named name, by the same path: the stand-in while a look is
-- missing.
function NpcLooks.plain(name: string): Model
	return NpcLooks.buildFrom(Instance.new("HumanoidDescription"), name)
end

return table.freeze(NpcLooks)
