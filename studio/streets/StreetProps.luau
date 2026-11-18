--!strict
-- The street life's held props, built from parts (brief 34; design note items 12, 14 and 16): the umbrella in a
-- walker's right hand, the busker's acoustic guitar on its UpperTorso and the vendor's spatula in its right hand, plus
-- the food on the vendor's griddle. Each prop is a Model of decor parts (no collision, no queries, massless), welded to
-- its body part and parented into the body's model, so it goes when the body goes. Sizes are StreetLifeConfig's;
-- colours are Kit.Palette's.
--
--   StreetProps.umbrella(model, pick, raised) -- the umbrella in model's right hand (canopy colour pick, round the
--                                  -- canopy finishes), its pole along the hand's -Y when raised (UmbrellaWalk plays)
--                                  -- else along +Y; nil and the reason when the body has no RightHand
--   StreetProps.guitar(model)      -- the guitar on model's UpperTorso; nil and the reason without one
--   StreetProps.spatula(model)     -- the spatula in model's right hand; nil and the reason without one
--   StreetProps.food(top, parent)  -- the vendor's food on a griddle: StreetLifeConfig.Vendor.FoodCount anchored discs
--                                  -- along world X, sitting on `top` (the griddle's top centre, a world CFrame), in
--                                  -- parent; the middle one first in the list (the one flipped)
-- Mirror of studio/streets/StreetProps.luau in the project folder.
local ServerStorage = game:GetService("ServerStorage")

local N = require("./StreetNames")
local C = require("./StreetLifeConfig")
-- Kit, found at run time by StreetNames' names and typed from its static path
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi

local StreetProps = {}

local P = Kit.Palette
-- a Kit.Palette entry: material, colour and any transparency or reflectance (Kit.finish's finish)
type Finish = typeof(P.Hood)
-- the canopies' finishes, in turn by walker: black, charcoal, oatmeal, cream
local CANOPIES = { P.Hood, P.CharcoalWool, P.OatmealLinen, P.Fabric }
-- a Cylinder part's axis is its X: these turn it to stand along Y, or to face along Z
local ALONG_Y = CFrame.Angles(0, 0, math.pi / 2)
local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0)

-- a decor piece of a prop at world cf, unparented
local function piece(name: string, size: Vector3, cf: CFrame, finish: Finish, cylinder: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	if cylinder == true then
		p.Shape = Enum.PartType.Cylinder
	end
	Kit.finish(p, finish, { decor = true })
	p.Anchored = false
	p.CanQuery = false
	p.Massless = true
	p.CFrame = cf
	return p
end

-- weld every piece to body where it stands, into a new Model named name in body's model
local function mount(name: string, body: BasePart, pieces: { Part }): Model
	local prop = Instance.new("Model")
	prop.Name = name
	for _, p in pieces do
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = body, p
		weld.C0 = body.CFrame:Inverse() * p.CFrame
		weld.Parent = p
		p.Parent = prop
	end
	prop.Parent = body.Parent
	return prop
end

local function bodyPart(model: Model, name: string): BasePart?
	local part = model:FindFirstChild(name)
	if part ~= nil and part:IsA("BasePart") then
		return part
	end
	return nil
end

-- the fist's grip on a hand: its RightGripAttachment, else the hand's centre
local function grip(hand: BasePart): CFrame
	local at = hand:FindFirstChild(N.Body.RightGrip)
	local local0 = if at ~= nil and at:IsA("Attachment") then CFrame.new(at.Position) else CFrame.identity
	return hand.CFrame * local0
end

function StreetProps.umbrella(model: Model, pick: number, raised: boolean): (Model?, string?)
	local hand = bodyPart(model, N.Body.RightHand)
	if hand == nil then
		return nil, "no " .. N.Body.RightHand
	end
	local R = C.Rain
	local g = grip(hand)
	local s = if raised then -1 else 1
	-- a point along the pole, d studs from the fist (upward along s)
	local function at(d: number): CFrame
		return g * CFrame.new(0, s * d, 0)
	end
	local canopy = CANOPIES[(pick - 1) % #CANOPIES + 1]
	local pieces = {
		piece(
			N.Prop.Umbrella,
			Vector3.new(R.PoleLength + R.Grip, R.PoleWidth, R.PoleWidth),
			at((R.PoleLength - R.Grip) / 2) * ALONG_Y,
			P.Fin,
			true
		),
	}
	local n = #R.Canopy
	for k, d in R.Canopy do
		local along = R.PoleLength - (n - k) * R.CanopyRise
		table.insert(
			pieces,
			piece(N.Prop.Umbrella, Vector3.new(R.CanopyThick, d, d), at(along) * ALONG_Y, canopy, true)
		)
	end
	table.insert(
		pieces,
		piece(
			N.Prop.Umbrella,
			Vector3.new(R.Tip, R.PoleWidth, R.PoleWidth),
			at(R.PoleLength + R.Tip / 2) * ALONG_Y,
			P.Fin,
			true
		)
	)
	table.insert(
		pieces,
		piece(
			N.Prop.Umbrella,
			Vector3.new(R.Grip, R.PoleWidth * 2, R.PoleWidth * 2),
			at(-R.Grip / 2) * ALONG_Y,
			P.Walnut,
			true
		)
	)
	return mount(N.Prop.Umbrella, hand, pieces), nil
end

function StreetProps.guitar(model: Model): (Model?, string?)
	local torso = bodyPart(model, N.Body.UpperTorso)
	if torso == nil then
		return nil, "no " .. N.Body.UpperTorso
	end
	local B = C.Busker
	local t = math.rad(B.NeckTilt)
	-- the guitar's frame: X along the neck (up to the left), Z out of its face (forward), at the lower bout's centre
	local neck = Vector3.new(-math.cos(t), math.sin(t), 0)
	local up = Vector3.new(math.sin(t), math.cos(t), 0)
	local frame = torso.CFrame * CFrame.fromMatrix(Vector3.new(B.Hip[1], B.Hip[2], B.Hip[3]), neck, up)
	local face = B.BodyThick / 2
	local function at(x: number, z: number): CFrame
		return frame * CFrame.new(x, 0, z)
	end
	local neckFrom = B.BoutGap + B.Bout[2] / 2 - B.NeckWidth
	local neckMid = neckFrom + B.NeckLength / 2
	local neckEnd = neckFrom + B.NeckLength
	local bridge = -B.Bout[1] / 4
	local name = N.Prop.Guitar
	local pieces = {
		piece(name, Vector3.new(B.BodyThick, B.Bout[1], B.Bout[1]), at(0, 0) * ALONG_Z, P.Oak, true),
		piece(name, Vector3.new(B.BodyThick, B.Bout[2], B.Bout[2]), at(B.BoutGap, 0) * ALONG_Z, P.Oak, true),
		piece(name, Vector3.new(B.StringWidth, B.Hole, B.Hole), at(B.BoutGap / 2, face) * ALONG_Z, P.Hood, true),
		piece(name, Vector3.new(B.NeckLength, B.NeckWidth, B.NeckWidth / 2), at(neckMid, 0), P.Walnut),
		piece(name, Vector3.new(B.NeckLength, B.NeckWidth, B.StringWidth * 2), at(neckMid, B.NeckWidth / 4), P.Hood),
		piece(
			name,
			Vector3.new(B.HeadLength, B.NeckWidth * 1.4, B.NeckWidth / 2),
			at(neckEnd + B.HeadLength / 2, 0),
			P.Walnut
		),
		piece(name, Vector3.new(B.NeckWidth, B.NeckWidth * 3, B.StringWidth * 4), at(bridge, face), P.Walnut),
	}
	-- the strings, from the bridge to the head, spread across the neck, just over the face
	local length = neckEnd - bridge
	for k = 1, B.Strings do
		local across = (k - (B.Strings + 1) / 2) * B.NeckWidth / B.Strings
		local cf = frame * CFrame.new(bridge + length / 2, across, face + B.StringWidth * 3)
		table.insert(pieces, piece(name, Vector3.new(length, B.StringWidth, B.StringWidth), cf, P.Stainless))
	end
	return mount(name, torso, pieces), nil
end

function StreetProps.spatula(model: Model): (Model?, string?)
	local hand = bodyPart(model, N.Body.RightHand)
	if hand == nil then
		return nil, "no " .. N.Body.RightHand
	end
	local V = C.Vendor
	local g = grip(hand)
	local name = N.Prop.Spatula
	local pieces = {
		piece(
			name,
			Vector3.new(V.HandleWidth, V.HandleLength, V.HandleWidth),
			g * CFrame.new(0, -V.HandleLength / 2, 0),
			P.Walnut
		),
		piece(
			name,
			Vector3.new(V.BladeWidth, V.BladeLength, V.BladeThick),
			g * CFrame.new(0, -V.HandleLength - V.BladeLength / 2, 0),
			P.Stainless
		),
	}
	return mount(name, hand, pieces), nil
end

function StreetProps.food(top: CFrame, parent: Instance): { BasePart }
	local V = C.Vendor
	local out: { BasePart } = {}
	local mid = (V.FoodCount + 1) / 2
	for k = 1, V.FoodCount do
		local cf = top * CFrame.new((k - mid) * V.FoodPitch, V.FoodThick / 2, 0) * ALONG_Y
		local p = piece(N.Prop.Food, Vector3.new(V.FoodThick, V.FoodWidth, V.FoodWidth), cf, P.PorkDone, true)
		p.Anchored = true
		p.Parent = parent
		if k == math.round(mid) then
			table.insert(out, 1, p)
		else
			table.insert(out, p)
		end
	end
	return out
end

return table.freeze(StreetProps)
