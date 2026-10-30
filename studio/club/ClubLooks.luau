-- The ECLIPSE crowd's 13 looks and the code that turns a look into a character (phase 6e). Server only. A look is
-- data: skin, torso base layer, the six body scales and Roblox-made catalogue items (each id kept beside its
-- catalogue name); describe(look) turns it into a HumanoidDescription and build(look) into a rig the caller parents
-- and places. The looks are the approved RoRapid NPC looks, with Jiwoo without her headphones, Dohyun in a black tee
-- without headphones, and Wei in a black knit sweater; only Hina, the DJ, wears headphones.
--
--   ClubLooks.LOOKS                  -- the 13 looks in order: the 12 dancers, then Hina (role "Dj")
--   ClubLooks.describe(look)         -- the look's HumanoidDescription
--   ClubLooks.build(look)            -- a fresh R15 character named look.name, unparented, at rest pose; yields while
--                                    -- the engine loads the catalogue assets. It has no Animate script: the caller
--                                    -- animates it.
--
-- build: Players:CreateHumanoidModelFromDescription, R15. The engine returns the rig unsettled (the classic head off its
-- neck, accessories off their welds) and settles it only a frame after it is parented under the Workspace, and a part
-- anchored before then stays off. restPose places every part from its joints (AnimationConstraints and welds, which
-- nothing but physics solves), so the model comes back whole. The Humanoid's name display is off: no name shows over
-- anyone.
-- Mirror of studio/club/ClubLooks.luau in the project folder.
local Players = game:GetService("Players")

local ClubLooks = {}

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
export type Look = {
	name: string,
	role: string, -- ClubLooks.DANCER or ClubLooks.DJ
	skin: Color3,
	scales: Scales,
	head: Item,
	body: Body?,
	face: Item,
	pants: Item,
	layered: { Item }, -- innermost first
	hair: Item,
	accessories: { Item },
}

ClubLooks.DANCER = "Dancer"
ClubLooks.DJ = "Dj"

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
	}),
})

local function item(id: number, name: string, kind: string): Item
	return table.freeze({ id = id, name = name, kind = kind })
end

-- The catalogue items the looks use, all made by Roblox, by catalogue name.
local ITEMS = table.freeze({
	-- Classic heads: non-dynamic, so the classic face decal applies.
	WOMAN_HEAD = item(86498113, "Woman Head", "ClassicHead"),
	MAN_HEAD = item(86498048, "Man Head", "ClassicHead"),
	-- Roblox's Woman body (R15 parts), for the female looks.
	WOMAN_TORSO = item(86499666, "Woman Torso", "Torso"),
	WOMAN_RIGHT_ARM = item(86499698, "Woman Right Arm", "RightArm"),
	WOMAN_LEFT_ARM = item(86499716, "Woman Left Arm", "LeftArm"),
	WOMAN_LEFT_LEG = item(86499753, "Woman Left Leg", "LeftLeg"),
	WOMAN_RIGHT_LEG = item(86499793, "Woman Right Leg", "RightLeg"),
	-- Classic faces.
	WOMAN_FACE = item(86487766, "Woman Face", "ClassicFace"),
	CLASSIC_FEMALE_FACE = item(4018627046, "Classic Female - Face", "ClassicFace"),
	SMILING_GIRL = item(209994875, "Smiling Girl", "ClassicFace"),
	JOYFUL_SMILE = item(209995366, "Joyful Smile", "ClassicFace"),
	GOOD_INTENTIONED = item(7317793, "Good Intentioned", "ClassicFace"),
	MAN_FACE = item(86487700, "Man Face", "ClassicFace"),
	SMILE = item(144075659, "Smile", "ClassicFace"),
	CHILL = item(7074764, "Chill", "ClassicFace"),
	CHECK_IT = item(7074786, "Check It", "ClassicFace"),
	-- Hair.
	BLACK_LONG_STRAIGHT = item(1772372988, "Black Long and Straight Hair", "Hair"),
	BLACK_MESSY_BUN = item(80922251, "Black Messy Bun", "Hair"),
	BLACK_PONYTAIL = item(376527350, "Black Ponytail", "Hair"),
	PONY_TAIL_BLACK = item(7193442167, "Pony Tail - Black", "Hair"),
	PONY_TAIL_BROWN = item(9244097555, "Pony Tail - Brown", "Hair"),
	WAVY_MIDDLE_PART_BLACK = item(9244111257, "Wavy Middle Part - Black", "Hair"),
	WAVY_MIDDLE_PART_BROWN = item(7193448258, "Wavy Middle Part - Brown", "Hair"),
	SHORT_SLEEK_BLACK = item(9243992729, "Short and Sleek - Black", "Hair"),
	SHORT_SLEEK_BROWN = item(6993758617, "Short and Sleek - Brown", "Hair"),
	SHORT_FRINGE_BLACK = item(7193401217, "Short Fringe - Black", "Hair"),
	SHORT_FRINGE_BROWN = item(9243976603, "Short Fringe - Brown", "Hair"),
	-- Accessories: glasses (FaceAccessory) and headphones (HatAccessory).
	THICK_RIMMED_GLASSES = item(62690529, "Thick Rimmed Glasses 3.0", "Face"),
	BLACK_HEADPHONES = item(10467314620, "Black Headphones", "Hat"),
	-- Classic pants: dark, with their shoes. Black Slacks under a skirt reads as dark tights.
	BLACK_JEANS_WHITE_SHOES = item(398633812, "Black Jeans with White Shoes", "ClassicPants"),
	BLACK_SLACKS = item(129459077, "Black Slacks", "ClassicPants"),
	DARK_GREEN_JEANS = item(144076760, "Dark Green Jeans", "ClassicPants"),
	-- Layered clothing, men's.
	GRAY_TSHIRT = item(9112474888, "Basic T-Shirt - Gray", "TShirt"),
	BLACK_ZIP_HOODIE = item(7192553841, "Zip Hoodie - Black", "Jacket"),
	BLACK_LEATHER_JACKET = item(7192549218, "Leather Jacket - Black", "Jacket"),
	-- Layered clothing, women's, and the black tee and sweater the men's changed looks wear.
	BLACK_TSHIRT = item(9118511264, "Basic T-Shirt - Black", "TShirt"),
	BLACK_TANK = item(11625093004, "Tank Top - Gray", "TShirt"), -- renders black despite its name
	BLACK_KNIT_SWEATER = item(9240757332, "Knit Sweater - Black", "Sweater"),
	GRAY_KNIT_SWEATER = item(9240758221, "Knit Sweater - Gray", "Sweater"),
	STRIPED_BUSINESS_COAT = item(8516648620, "Business Coat - Striped Gray", "Jacket"),
	GRAY_HOODED_JACKET = item(8516620262, "Hooded Jacket - Gray", "Jacket"),
	BLACK_HOODED_JACKET = item(7272475646, "Outerwear-Jacket-Hoodie-Black", "Jacket"),
	BLACK_FEMININE_JEANS = item(7192669177, "Pants-Jeans-BlackFeminine", "Pants"),
	BLACK_STRAIGHT_LEG = item(7272465495, "Pants-StraightLeg-Black", "Pants"),
	BLACK_SLIM_TROUSERS = item(8721962419, "Motorcycle Pants - Black", "Pants"),
	LONG_BLACK_SKIRT = item(9274510026, "Chiffon Skirt - Black", "DressSkirt"),
	BLACK_RUFFLE_SKIRT = item(7192695838, "Skirt-MediumRuffled-Black", "DressSkirt"),
})

-- One plain Color3 for the head, arms and legs of a look.
local SKIN = table.freeze({
	PORCELAIN = Color3.fromRGB(245, 228, 214),
	LIGHT_NEUTRAL = Color3.fromRGB(240, 219, 200),
	LIGHT_WARM = Color3.fromRGB(242, 214, 186),
	IVORY = Color3.fromRGB(236, 210, 182),
	LIGHT_BEIGE = Color3.fromRGB(233, 205, 178),
	WARM_BEIGE = Color3.fromRGB(230, 200, 168),
})

-- The torso's body colour: a dark charcoal base layer under the layered clothes, so a gap between a top and the
-- trousers reads as clothing, not bare skin.
local TORSO_COLOUR = Color3.fromRGB(38, 38, 42)

-- Each presentation's head and body: the classic Woman or Man head (the face decal needs a classic head) and, for
-- the women, Roblox's Woman body; the men keep the default body.
local FEMALE_BUILD = table.freeze({
	head = ITEMS.WOMAN_HEAD,
	body = table.freeze({
		Torso = ITEMS.WOMAN_TORSO,
		LeftArm = ITEMS.WOMAN_LEFT_ARM,
		RightArm = ITEMS.WOMAN_RIGHT_ARM,
		LeftLeg = ITEMS.WOMAN_LEFT_LEG,
		RightLeg = ITEMS.WOMAN_RIGHT_LEG,
	}),
})
local MALE_BUILD = table.freeze({ head = ITEMS.MAN_HEAD })

local function scales(height: number, width: number, head: number, proportion: number, bodyType: number): Scales
	return table.freeze({
		height = height,
		width = width,
		depth = width, -- depth follows width, as the avatar editor scales it
		head = head,
		proportion = proportion,
		bodyType = bodyType,
	})
end

type LookSpec = {
	name: string,
	role: string,
	skin: Color3,
	scales: Scales,
	face: Item,
	pants: Item,
	layered: { Item },
	hair: Item,
	accessories: { Item }?,
}

local function look(build: { head: Item, body: Body? }, spec: LookSpec): Look
	return table.freeze({
		name = spec.name,
		role = spec.role,
		skin = spec.skin,
		scales = spec.scales,
		head = build.head,
		body = build.body,
		face = spec.face,
		pants = spec.pants,
		layered = table.freeze(spec.layered),
		hair = spec.hair,
		accessories = table.freeze(spec.accessories or {}),
	})
end

local DANCER, DJ = ClubLooks.DANCER, ClubLooks.DJ

-- The looks in order: the 12 dancers, then the DJ.
ClubLooks.LOOKS = table.freeze({
	look(FEMALE_BUILD, {
		name = "Seoyeon",
		role = DANCER,
		skin = SKIN.PORCELAIN,
		scales = scales(0.95, 0.74, 0.97, 0.8, 0.2),
		face = ITEMS.WOMAN_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
	}),
	look(FEMALE_BUILD, {
		name = "Yui",
		role = DANCER,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.94, 0.72, 0.96, 0.85, 0.25),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_FEMININE_JEANS, ITEMS.BLACK_TANK, ITEMS.STRIPED_BUSINESS_COAT },
		hair = ITEMS.PONY_TAIL_BLACK,
		accessories = { ITEMS.THICK_RIMMED_GLASSES },
	}),
	look(FEMALE_BUILD, {
		name = "Mei",
		role = DANCER,
		skin = SKIN.IVORY,
		scales = scales(0.96, 0.75, 0.97, 0.75, 0.15),
		face = ITEMS.SMILING_GIRL,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.GRAY_KNIT_SWEATER },
		hair = ITEMS.BLACK_LONG_STRAIGHT,
	}),
	-- Without the approved look's Black Headphones.
	look(FEMALE_BUILD, {
		name = "Jiwoo",
		role = DANCER,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.93, 0.76, 0.96, 0.8, 0.2),
		face = ITEMS.JOYFUL_SMILE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_HOODED_JACKET },
		hair = ITEMS.BLACK_MESSY_BUN,
	}),
	look(FEMALE_BUILD, {
		name = "Aoi",
		role = DANCER,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.95, 0.75, 0.97, 0.7, 0.1),
		face = ITEMS.GOOD_INTENTIONED,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_SLIM_TROUSERS, ITEMS.BLACK_TANK, ITEMS.GRAY_HOODED_JACKET },
		hair = ITEMS.PONY_TAIL_BROWN,
	}),
	look(FEMALE_BUILD, {
		name = "Xinyi",
		role = DANCER,
		skin = SKIN.LIGHT_NEUTRAL,
		scales = scales(0.97, 0.76, 0.97, 0.75, 0.2),
		face = ITEMS.WOMAN_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_RUFFLE_SKIRT, ITEMS.GRAY_KNIT_SWEATER },
		hair = ITEMS.WAVY_MIDDLE_PART_BROWN,
	}),
	look(FEMALE_BUILD, {
		name = "Haeun",
		role = DANCER,
		skin = SKIN.IVORY,
		scales = scales(0.92, 0.73, 0.96, 0.85, 0.15),
		face = ITEMS.CLASSIC_FEMALE_FACE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_STRAIGHT_LEG, ITEMS.BLACK_KNIT_SWEATER, ITEMS.STRIPED_BUSINESS_COAT },
		hair = ITEMS.BLACK_PONYTAIL,
		accessories = { ITEMS.THICK_RIMMED_GLASSES },
	}),
	look(FEMALE_BUILD, {
		name = "Jiayi",
		role = DANCER,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(0.94, 0.75, 0.97, 0.75, 0.1),
		face = ITEMS.JOYFUL_SMILE,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.LONG_BLACK_SKIRT, ITEMS.GRAY_KNIT_SWEATER, ITEMS.GRAY_HOODED_JACKET },
		hair = ITEMS.WAVY_MIDDLE_PART_BLACK,
	}),
	look(MALE_BUILD, {
		name = "Minjun",
		role = DANCER,
		skin = SKIN.LIGHT_WARM,
		scales = scales(1, 0.86, 1, 0.4, 0.1),
		face = ITEMS.MAN_FACE,
		pants = ITEMS.BLACK_JEANS_WHITE_SHOES,
		layered = { ITEMS.GRAY_TSHIRT, ITEMS.BLACK_ZIP_HOODIE },
		hair = ITEMS.SHORT_FRINGE_BLACK,
	}),
	look(MALE_BUILD, {
		name = "Sota",
		role = DANCER,
		skin = SKIN.PORCELAIN,
		scales = scales(1.02, 0.84, 0.98, 0.4, 0.15),
		face = ITEMS.CHECK_IT,
		pants = ITEMS.DARK_GREEN_JEANS,
		layered = { ITEMS.GRAY_TSHIRT, ITEMS.BLACK_LEATHER_JACKET },
		hair = ITEMS.SHORT_FRINGE_BROWN,
		accessories = { ITEMS.THICK_RIMMED_GLASSES },
	}),
	-- Knit Sweater - Black in place of the approved look's grey tee and flannel.
	look(MALE_BUILD, {
		name = "Wei",
		role = DANCER,
		skin = SKIN.IVORY,
		scales = scales(0.99, 0.87, 1, 0.35, 0.1),
		face = ITEMS.SMILE,
		pants = ITEMS.DARK_GREEN_JEANS,
		layered = { ITEMS.BLACK_KNIT_SWEATER },
		hair = ITEMS.SHORT_SLEEK_BLACK,
	}),
	-- Basic T-Shirt - Black in place of the approved look's flannel, and without its headphones.
	look(MALE_BUILD, {
		name = "Dohyun",
		role = DANCER,
		skin = SKIN.LIGHT_BEIGE,
		scales = scales(1.01, 0.85, 1, 0.5, 0.2),
		face = ITEMS.CHILL,
		pants = ITEMS.BLACK_JEANS_WHITE_SHOES,
		layered = { ITEMS.BLACK_TSHIRT },
		hair = ITEMS.SHORT_SLEEK_BROWN,
	}),
	-- The DJ, as approved: the only look with headphones.
	look(FEMALE_BUILD, {
		name = "Hina",
		role = DJ,
		skin = SKIN.LIGHT_WARM,
		scales = scales(0.96, 0.74, 0.97, 0.8, 0.25),
		face = ITEMS.SMILING_GIRL,
		pants = ITEMS.BLACK_SLACKS,
		layered = { ITEMS.BLACK_FEMININE_JEANS, ITEMS.BLACK_TSHIRT, ITEMS.BLACK_HOODED_JACKET },
		hair = ITEMS.BLACK_LONG_STRAIGHT,
		accessories = { ITEMS.BLACK_HEADPHONES },
	}),
}) :: { Look }

local function expect(it: Item, kind: string): number
	assert(it.kind == kind, `ClubLooks: {it.name} is {it.kind}, worn as {kind}`)
	return it.id
end

-- A look's HumanoidDescription.
function ClubLooks.describe(look: Look): HumanoidDescription
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = look.skin
	desc.TorsoColor = TORSO_COLOUR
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
	desc.Pants = expect(look.pants, CONSTANTS.CLASSIC_PANTS)
	desc.HairAccessory = tostring(expect(look.hair, CONSTANTS.HAIR))
	local slots: { [string]: { string } } = { Hat = {}, Face = {}, Back = {} }
	for _, it in look.accessories do
		assert(CONSTANTS.ACCESSORY_KINDS[it.kind], `ClubLooks: {it.name} is not a rigid accessory ({it.kind})`)
		table.insert(slots[it.kind], tostring(it.id))
	end
	desc.HatAccessory = table.concat(slots.Hat, ",")
	desc.FaceAccessory = table.concat(slots.Face, ",")
	desc.BackAccessory = table.concat(slots.Back, ",")
	if #look.layered > 0 then
		local layered = {}
		for order, it in look.layered do
			local accessoryType = CONSTANTS.LAYERS[it.kind]
			assert(accessoryType, `ClubLooks: {it.name} is not layered clothing ({it.kind})`)
			table.insert(layered, { AssetId = it.id, AccessoryType = accessoryType, IsLayered = true, Order = order })
		end
		-- false: the list holds only layered clothing; the rigid accessories set above stay.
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
	local placed: { [BasePart]: CFrame } = { [root] = rootCFrame }
	local queue = { root }
	local head = 1
	while head <= #queue do
		local key = queue[head]
		head += 1
		local cf = placed[key]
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
	return placed
end

-- Moves every part the root reaches to its rest place (the root stays).
local function restPose(model: Model)
	local root = model.PrimaryPart or partIn(model, model:FindFirstChild(CONSTANTS.ROOT_PART))
	assert(root, "ClubLooks: the model has no root part")
	for part, cf in solve(root, root.CFrame, edgesOf(model)) do
		if part ~= root then
			part.CFrame = cf
		end
	end
end

-- A fresh character for `look`, unparented, whole at rest pose, named look.name.
function ClubLooks.build(look: Look): Model
	local model = Players:CreateHumanoidModelFromDescription(ClubLooks.describe(look), CONSTANTS.RIG_TYPE)
	restPose(model)
	model.Name = look.name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild(CONSTANTS.ROOT_PART)
	assert(humanoid, "ClubLooks: the built character has no Humanoid")
	assert(root and root:IsA("BasePart"), "ClubLooks: the built character has no root part")
	assert(humanoid.HipHeight > 0, "ClubLooks: the built character has no HipHeight")
	if model.PrimaryPart == nil then
		model.PrimaryPart = root
	end
	humanoid.DisplayName = look.name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	return model
end

return table.freeze(ClubLooks)
