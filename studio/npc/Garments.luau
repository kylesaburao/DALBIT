-- Part garments (phase 6a, the user's round 4, Q14; the harness and the chain phase 5q): the pieces no Roblox-made
-- catalogue item gives (the house uniforms' long apron, chef coat front and waistcoat; the club looks' leather harness
-- and the experienced clubbers' steel neck chain), built from Parts welded to a built R15 rig, so they move with it.
-- Server only at run time; it loads anywhere (no Roblox API at load), so the offline tests can read KINDS.
--
--   Garments.KINDS                    -- { [kind] = true }: Apron, Chain, ChefFront, Harness, Waistcoat
--   Garments.dress(model, kinds, cfg) -- welds each listed kind's pieces onto model (an R15 rig at rest pose, as
--                                     -- NpcLooks.build returns it); kinds nil or empty dresses nothing. Each kind's
--                                     -- pieces go in a Folder named Garment_<kind> under the model.
--
-- cfg (Kit.Npc.Garments): Cloth, the material of every cloth piece; per piece colour a Kit.Palette entry ({ material,
-- colour }): Apron, ChefWhite, ChefButton, Waistcoat, WaistcoatButton, Harness, HarnessRing, Chain. A cloth piece takes
-- its entry's colour in Cloth; a button, a harness strap and its ring, and the chain's links and pendant take their
-- entry's material and colour. HarnessFit and ChainFit: the harness's and the chain's fit fractions.
--
-- Fit: every size and offset is a fraction (CONSTANTS, the harness's HarnessFit, the chain's ChainFit) of the rig's own
-- parts at rest (UpperTorso, LowerTorso, LeftUpperLeg), so a garment fits any body and any body scale. Each piece is
-- welded (a Weld, C0 its place in the torso part's frame) to the torso part it hangs from: the apron to LowerTorso (it
-- moves with the hips), the chef front, the waistcoat, the harness and the chain to UpperTorso. Pieces are massless and
-- take no collision, query or touch, and cast shadows.
-- Scale: HouseLooks.build and ClubLooks.build dress, before NpcBody.spawn's Model:ScaleTo(NpcScale), which scales
-- the pieces and their welds with the rig; dressing an already scaled rig fits it too, since sizes come from its parts.
-- In a torso part's frame the rig faces -Z and its right is +X.
-- Mirror of studio/npc/Garments.luau in the project folder.
local Garments = {}

local CONSTANTS = table.freeze({
	-- every piece: how far it stands off its torso part's box and how thick it is, as fractions of that part's depth
	-- (Z): the standoff clears the layered shirt or trousers over the body; the cloth reads thin from the side
	STANDOFF = 0.08,
	CLOTH = 0.04,
	-- the apron (on LowerTorso): the front panel from the waist (LowerTorso's top) to the knee (LeftUpperLeg's bottom)
	APRON_WIDTH = 0.9, -- of LowerTorso's width: the front of the hips, short of the sides
	APRON_LENGTH = 1, -- of the waist-to-knee drop: the hem at the knee, the design's long bistro apron
	APRON_FLARE = math.rad(6), -- the panel tilts forward from the waist, so its hem stands off the thighs
	TIE_HEIGHT = 0.25, -- of LowerTorso's height: the waist tie's band, round the sides and the back
	KNOT = 1.8, -- the knot at the back, in tie heights (wide and tall) and cloth thicknesses (deep): a bow's bulk
	TAIL_LENGTH = 0.3, -- of the waist-to-knee drop: the tie's two ends hanging from the knot
	TAIL_SPLAY = math.rad(12), -- each end leans out from the centre by this
	-- the chef coat's front (on UpperTorso): a panel over the front, a double-breasted flap over it carrying both rows
	-- of buttons; the white base shirt gives the sleeves and the collar
	CHEF_WIDTH = 0.92, -- of UpperTorso's width: the front, short of the arms
	CHEF_TOP = 0.88, -- of UpperTorso's height from its bottom: below the neckline
	CHEF_FLAP_EDGE = 0.3, -- of UpperTorso's width, right of the centre: the flap's edge, past the right row
	CHEF_ROW = 0.17, -- of UpperTorso's width, each side of the centre: the two button rows
	CHEF_BUTTON_HEIGHTS = table.freeze({ 0.3, 0.5, 0.7 }), -- of UpperTorso's height from its bottom: three per row
	-- the waistcoat (on UpperTorso): a front with a V neckline, and no back: a flat back panel stood off the shirt like a
	-- board, and the shirt's flare poked through it on the Man body (TestPlace captures, 2026-10-30), so the white shirt
	-- shows behind, as the apron's and the chef front's do
	WAISTCOAT_DROP = 0.5, -- of LowerTorso's height, below UpperTorso's bottom: the front covers the trousers' waist
	WAISTCOAT_V = 0.5, -- of UpperTorso's height from its bottom: the V's point
	WAISTCOAT_TOP = 0.95, -- of UpperTorso's height from its bottom: the shoulders
	WAISTCOAT_NECK = 0.55, -- of half UpperTorso's width: how wide the V opens at the top
	WAISTCOAT_BUTTON_HEIGHTS = table.freeze({ 0.2, 0.5, 0.8 }), -- of the span from the front's bottom to the V's point
	-- buttons: a short cylinder facing out
	BUTTON = 0.07, -- across, of UpperTorso's width
	BUTTON_DEPTH = 0.5, -- of its own width: a flat disc
})

type Ctx = { folder: Instance, cfg: any }

-- one piece: size, its place in part's frame, a Kit.Palette entry and its material (nil: the entry's own), welded
local function piece(ctx: Ctx, part: BasePart, name: string, size: Vector3, at: CFrame, entry, material, class: string?)
	local p = Instance.new(class or "Part") :: BasePart
	p.Name = name
	p.Size = size
	p.Material = material or entry[1]
	p.Color = entry[2]
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.CFrame = part.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0 = part
	weld.Part1 = p
	weld.C0 = at
	weld.C1 = CFrame.identity
	weld.Parent = p
	p.Parent = ctx.folder
	return p
end

local function cloth(ctx: Ctx, part: BasePart, name: string, size: Vector3, at: CFrame, entry)
	return piece(ctx, part, name, size, at, entry, ctx.cfg.Cloth)
end

-- a button on a front face at (x, y) of part's frame, z the face's front
local function button(ctx: Ctx, part: BasePart, name: string, x: number, y: number, z: number, across: number, entry)
	local depth = across * CONSTANTS.BUTTON_DEPTH
	-- a Cylinder's axis is its X: turned to the part's Z, so the disc faces out
	local at = CFrame.fromMatrix(Vector3.new(x, y, z - depth / 2), Vector3.zAxis, Vector3.yAxis)
	local b = piece(ctx, part, name, Vector3.new(depth, across, across), at, entry, nil)
	b.Shape = Enum.PartType.Cylinder
	return b
end

local function rigPart(model: Model, name: string): BasePart
	local p = model:FindFirstChild(name)
	assert(p and p:IsA("BasePart"), `Garments: the rig has no {name}`)
	return p
end

-- the apron on LowerTorso in colour entry: the panel, the tie round the sides and the back, the knot and its two ends
local function apron(ctx: Ctx, model: Model, entry)
	local C = CONSTANTS
	local lower = rigPart(model, "LowerTorso")
	local leg = rigPart(model, "LeftUpperLeg")
	local s = lower.Size
	local off, thick = C.STANDOFF * s.Z, C.CLOTH * s.Z
	local top = s.Y / 2
	local knee = lower.CFrame:PointToObjectSpace(leg.CFrame * Vector3.new(0, -leg.Size.Y / 2, 0)).Y
	local drop = top - knee
	local length = C.APRON_LENGTH * drop
	local front = -(s.Z / 2 + off + thick / 2)
	local back = s.Z / 2 + off + thick / 2
	cloth(ctx, lower, "Panel", Vector3.new(C.APRON_WIDTH * s.X, length, thick),
		CFrame.new(0, top, front) * CFrame.Angles(C.APRON_FLARE, 0, 0) * CFrame.new(0, -length / 2, 0), entry)
	local tie = C.TIE_HEIGHT * s.Y
	local y = top - tie / 2
	local side = s.X / 2 + off + thick / 2
	for _, sx in { -1, 1 } do
		cloth(ctx, lower, if sx < 0 then "TieLeft" else "TieRight", Vector3.new(thick, tie, s.Z + 2 * off),
			CFrame.new(sx * side, y, 0), entry)
	end
	cloth(ctx, lower, "TieBack", Vector3.new(s.X + 2 * off, tie, thick), CFrame.new(0, y, back), entry)
	cloth(ctx, lower, "Knot", Vector3.new(C.KNOT * tie, C.KNOT * tie, C.KNOT * thick),
		CFrame.new(0, y, back + thick / 2), entry)
	local tail = C.TAIL_LENGTH * drop
	for _, sx in { -1, 1 } do
		cloth(ctx, lower, if sx < 0 then "TailLeft" else "TailRight", Vector3.new(tie, tail, thick),
			CFrame.new(0, y, back + thick) * CFrame.Angles(0, 0, -sx * C.TAIL_SPLAY) * CFrame.new(0, -tail / 2, 0),
			entry)
	end
end

local function chefFront(ctx: Ctx, model: Model)
	local C, cfg = CONSTANTS, ctx.cfg
	local upper = rigPart(model, "UpperTorso")
	local s = upper.Size
	local off, thick = C.STANDOFF * s.Z, C.CLOTH * s.Z
	local bottom = -s.Y / 2
	local height = C.CHEF_TOP * s.Y
	local width = C.CHEF_WIDTH * s.X
	local z = -(s.Z / 2 + off + thick / 2)
	cloth(ctx, upper, "Front", Vector3.new(width, height, thick), CFrame.new(0, bottom + height / 2, z), cfg.ChefWhite)
	-- the flap: from the coat's left edge to past the right row, one cloth thickness out
	local left, edge = -width / 2, C.CHEF_FLAP_EDGE * s.X
	cloth(ctx, upper, "Flap", Vector3.new(edge - left, height, thick),
		CFrame.new((left + edge) / 2, bottom + height / 2, z - thick), cfg.ChefWhite)
	local face = z - thick - thick / 2
	for _, sx in { -1, 1 } do
		for k, h in C.CHEF_BUTTON_HEIGHTS do
			button(ctx, upper, `Button{if sx < 0 then "L" else "R"}{k}`, sx * C.CHEF_ROW * s.X, bottom + h * s.Y, face,
				C.BUTTON * s.X, cfg.ChefButton)
		end
	end
	apron(ctx, model, cfg.ChefWhite)
end

local function waistcoat(ctx: Ctx, model: Model)
	local C, cfg = CONSTANTS, ctx.cfg
	local upper = rigPart(model, "UpperTorso")
	local lower = rigPart(model, "LowerTorso")
	local s = upper.Size
	local off, thick = C.STANDOFF * s.Z, C.CLOTH * s.Z
	local bottom = -s.Y / 2 - C.WAISTCOAT_DROP * lower.Size.Y
	local v = -s.Y / 2 + C.WAISTCOAT_V * s.Y
	local top = -s.Y / 2 + C.WAISTCOAT_TOP * s.Y
	local half = s.X / 2
	local neck = C.WAISTCOAT_NECK * half
	local z = -(s.Z / 2 + off + thick / 2)
	local colour = cfg.Waistcoat
	-- the front below the V's point, full width
	cloth(ctx, upper, "Front", Vector3.new(s.X, v - bottom, thick), CFrame.new(0, (bottom + v) / 2, z), colour)
	-- above it, each side: a strap from the V's opening out to the side, and a wedge whose slope is the V's edge
	-- (a WedgePart's right angle is at its bottom back, the slope rising from its front edge to its top back edge;
	-- turned so its X is the thickness and its Z runs along the chest, the right angle sits at the strap's foot)
	local h = top - v
	for _, sx in { -1, 1 } do
		local tag = if sx < 0 then "Left" else "Right"
		cloth(ctx, upper, "Strap" .. tag, Vector3.new(half - neck, h, thick),
			CFrame.new(sx * (neck + half) / 2, (v + top) / 2, z), colour)
		piece(ctx, upper, "Lapel" .. tag, Vector3.new(thick, h, neck),
			CFrame.fromMatrix(Vector3.new(sx * neck / 2, (v + top) / 2, z), Vector3.zAxis * -sx, Vector3.yAxis),
			colour, cfg.Cloth, "WedgePart")
	end
	for k, f in C.WAISTCOAT_BUTTON_HEIGHTS do
		button(ctx, upper, `Button{k}`, 0, bottom + f * (v - bottom), z - thick / 2, C.BUTTON * s.X,
			cfg.WaistcoatButton)
	end
end

-- a strap piece from a to b in part's frame (both points on its centre line): the part's Z runs along the strap, its Y
-- along `normal` (the strap's thin side faces the body), so size is (width, thickness, length)
local function strapBetween(ctx: Ctx, part: BasePart, name: string, a: Vector3, b: Vector3, normal: Vector3,
	width: number, thick: number, entry)
	local at = CFrame.lookAt((a + b) / 2, b, normal)
	return piece(ctx, part, name, Vector3.new(width, thick, (b - a).Magnitude), at, entry, nil)
end

-- the harness on UpperTorso (cfg.HarnessFit's fractions of the part): a band round the ribs, two straps from it up the
-- chest, over the top of each shoulder (on the trapezius, out from the neck) and down the back to the band, and a short
-- chest strap between the front straps with a ring at its middle; straps in cfg.Harness, the ring in cfg.HarnessRing
-- (each its entry's material)
local function harness(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.HarnessFit
	local upper = rigPart(model, "UpperTorso")
	local s = upper.Size
	local thick = CONSTANTS.CLOTH * s.Z
	local off = fit.Standoff * s.Z
	local strap = fit.Strap * s.X
	local entry = cfg.Harness
	local band = -s.Y / 2 + fit.Band * s.Y
	local shoulder = -s.Y / 2 + fit.Shoulder * s.Y
	-- the band hugs the narrower waist: its own width and depth, a cloth thickness off them
	local bw, bd = fit.BandWidth * s.X, fit.BandDepth * s.Z
	local bandFront = -(bd / 2 + off + thick / 2)
	local bandBack = bd / 2 + off + thick / 2
	piece(ctx, upper, "BandFront", Vector3.new(bw + 2 * off, strap, thick), CFrame.new(0, band, bandFront), entry, nil)
	piece(ctx, upper, "BandBack", Vector3.new(bw + 2 * off, strap, thick), CFrame.new(0, band, bandBack), entry, nil)
	-- the straps run from the band up to the chest's and the back's full depth
	local chestFront = -(s.Z / 2 + off + thick / 2)
	local chestBack = s.Z / 2 + off + thick / 2
	for _, sx in { -1, 1 } do
		local tag = if sx < 0 then "Left" else "Right"
		piece(ctx, upper, "Band" .. tag, Vector3.new(thick, strap, bd + 2 * off),
			CFrame.new(sx * (bw / 2 + off + thick / 2), band, 0), entry, nil)
		local x = sx * fit.StrapX * s.X
		strapBetween(ctx, upper, "Front" .. tag, Vector3.new(x, band, bandFront), Vector3.new(x, shoulder, chestFront),
			-Vector3.zAxis, strap, thick, entry)
		strapBetween(ctx, upper, "Back" .. tag, Vector3.new(x, band, bandBack), Vector3.new(x, shoulder, chestBack),
			Vector3.zAxis, strap, thick, entry)
		-- over the shoulder's top, front to back, lying on it
		strapBetween(ctx, upper, "Shoulder" .. tag, Vector3.new(x, shoulder, chestFront),
			Vector3.new(x, shoulder, chestBack), Vector3.yAxis, strap, thick, entry)
	end
	-- the chest strap between the front straps, one thickness out, and the ring at its middle facing out
	local chest = -s.Y / 2 + fit.Chest * s.Y
	local reach = (chest - band) / (shoulder - band) -- how far up the front straps the chest strap crosses
	local z = bandFront + (chestFront - bandFront) * reach - thick
	piece(ctx, upper, "Chest", Vector3.new(2 * fit.StrapX * s.X, strap, thick), CFrame.new(0, chest, z), entry, nil)
	button(ctx, upper, "Ring", 0, chest, z - thick / 2, fit.Ring * s.X, cfg.HarnessRing)
end

-- the chain on UpperTorso (cfg.ChainFit's fractions of the part), in cfg.Chain (its entry's material): a V of links on
-- the chest from the collar each side of the neck down to its point on the sternum, the links alternately flat and on
-- edge so the run reads as a chain; a disc pendant hanging from the point, facing out; a short run over the top of each
-- shoulder, front to back, and one across the back of the collar
local function chain(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.ChainFit
	local entry = cfg.Chain
	local upper = rigPart(model, "UpperTorso")
	local s = upper.Size
	local link = fit.Link * s.X
	local thick = fit.Thick * link
	local off = fit.Standoff * s.Z
	-- every link's centre stands half a link off the chest, so the links on edge clear it too
	local front = -(s.Z / 2 + off + link / 2)
	local back = s.Z / 2 + off + link / 2
	local collar = -s.Y / 2 + fit.Collar * s.Y
	local point = -s.Y / 2 + fit.Point * s.Y
	local neck = fit.NeckX * s.X
	local tip = Vector3.new(0, point, front)
	for _, sx in { -1, 1 } do
		local tag = if sx < 0 then "Left" else "Right"
		local from = Vector3.new(sx * neck, collar, front)
		local run = tip - from
		-- the in-plane side of the run: a link on edge turns its thin side to it
		local side = run.Unit:Cross(Vector3.zAxis)
		for k = 1, fit.Links do
			local a = from + run * ((k - 1) / fit.Links)
			local b = from + run * (k / fit.Links)
			local normal = if k % 2 == 1 then -Vector3.zAxis else side
			strapBetween(ctx, upper, `Link{tag}{k}`, a, b, normal, link, thick, entry)
		end
		strapBetween(ctx, upper, "Shoulder" .. tag, Vector3.new(sx * neck, collar, front),
			Vector3.new(sx * neck, collar, back), Vector3.yAxis, link, thick, entry)
	end
	strapBetween(ctx, upper, "Back", Vector3.new(-neck, collar, back), Vector3.new(neck, collar, back), Vector3.zAxis,
		link, thick, entry)
	local pendant = fit.Pendant * s.X
	button(ctx, upper, "Pendant", 0, point - pendant / 2, front - link / 2, pendant, entry)
end

local DRESS = table.freeze({
	Apron = function(ctx: Ctx, model: Model)
		apron(ctx, model, ctx.cfg.Apron)
	end,
	ChefFront = chefFront,
	Waistcoat = waistcoat,
	Harness = harness,
	Chain = chain,
})

local kinds = {}
for kind in DRESS do
	kinds[kind] = true
end
Garments.KINDS = table.freeze(kinds)

function Garments.dress(model: Model, kinds: { string }?, cfg)
	for _, kind in kinds or {} do
		local make = DRESS[kind]
		assert(make, `Garments: no garment {kind}`)
		local folder = Instance.new("Folder")
		folder.Name = "Garment_" .. kind
		make({ folder = folder, cfg = cfg }, model)
		folder.Parent = model
	end
end

return table.freeze(Garments)
