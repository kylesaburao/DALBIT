--!strict
-- Part garments (phase 6a, the user's round 4, Q14; the harness and the chain phase 5q; the celebrity visits' phase
-- 6b2; the light lines brief 58): the pieces no Roblox-made catalogue item gives (the house uniforms' long apron, chef
-- coat front and waistcoat; the club looks' leather harness and the experienced clubbers' steel neck chain; the visits'
-- earpiece, hood, headphones, team jacket, six-sided mask, tablet, garment bag, camera and lightstick; the terrace cart
-- bartender's short apron, towel and headband; the dark techno looks' cool-white light lines), built from Parts welded
-- to a built R15 rig, so they move with it. Server only at run time; it loads anywhere (no Roblox API at load), so the
-- offline tests can read KINDS.
--
--   Garments.KINDS                    -- { [kind] = true }: Apron, Camera, Chain, ChefFront, Earpiece, GarmentBag,
--                                     -- Harness, Headband, Headphones, HexMask, Hood, LightLineCap, LightLineCuff,
--                                     -- LightLineCuffSlim, LightLineSeam, LightLineShoulder, LightLineShoulderSlim,
--                                     -- Lightstick, ShortApron, Tablet, TeamJacket, Towel, Waistcoat
--   Garments.dress(model, kinds, cfg) -- welds each listed kind's pieces onto model (an R15 rig at rest pose, as
--                                     -- NpcLooks.build returns it); kinds nil or empty dresses nothing. Each kind's
--                                     -- pieces go in a Folder named Garment_<kind> under the model.
--
-- The light lines: each LightLine kind is one thin line of light, one placement, so a look wears as many lines as it
-- lists kinds: LightLineCap across the front edge of a forward cap's brim (on Head), LightLineSeam down the left of
-- the chest (a jacket's front seam, on UpperTorso), LightLineShoulder along the top of the right shoulder (on
-- RightUpperArm) and LightLineCuff round the left sleeve's end (a cuff: a closed ring off the arm's centre, on
-- LeftLowerArm), for a boxy jacket and a loose sleeve; for a fitted garment, LightLineShoulderSlim along the top of the
-- right shoulder on UpperTorso and LightLineCuffSlim, a closer ring round the left sleeve's end (on LeftLowerArm). One
-- builder draws them all, each a run of rods through its placement's corners (a closed line repeats its first corner
-- last); the kinds differ only by their placement in cfg.LightLineFit.
--
-- cfg (Kit.Npc.Garments): Cloth, the material of every cloth piece; per piece colour a Kit.Palette entry ({ material,
-- colour }): Apron (the short apron's too), Towel, Headband, ChefWhite, ChefButton, Waistcoat, WaistcoatButton,
-- Harness, HarnessRing, Chain; the visits': Earpiece, EarpieceCoil, Hood, HoodString, HoodAglet, Headphones,
-- HeadphoneCushion, HeadphoneRing, TeamJacket, TeamStripe, TeamZip, HexMask, HexEdge, Tablet, TabletScreen,
-- GarmentBag, GarmentHook, Camera, CameraLens, CameraGlass, CameraFlash, LightstickHandle, LightstickCap and Lightstick
-- (Kit.Celeb's signal red); LightLine (the light lines' cool white, Neon). A cloth piece takes its entry's colour in
-- Cloth; a button, a strap, a ring, a link, a light line and the visits' hard pieces (metal, plastic, glass) their
-- entry's material and colour. HarnessFit, ChainFit, ShortApronFit, TowelFit, HeadbandFit, each visit kind's
-- <Kind>Fit, and LightLineFit (Thick, and a placement per light line kind: Cap, Seam, Shoulder, Cuff, ShoulderSlim,
-- CuffSlim): its fit fractions.
--
-- Fit: every size and offset is a fraction (CONSTANTS, or the kind's Fit in cfg) of the rig's own parts at rest
-- (UpperTorso, LowerTorso, LeftUpperLeg, Head, the arms and hands), so a garment fits any body and any body scale. Each
-- piece is welded (a Weld, C0 its place in the part's frame) to the rig part it hangs from: the apron to LowerTorso (it
-- moves with the hips); the chef front, the waistcoat, the harness, the chain, the hood, the headphones, the jacket's
-- body, the garment bag, the camera and the towel to UpperTorso; the headband to Head; the jacket's sleeves to each
-- arm part; the mask and the earpiece's bud to Head (its tube to UpperTorso); the tablet to LeftHand and the
-- lightstick to RightHand; each light line to the part its placement names. Pieces are massless and take no collision,
-- query or touch, and cast shadows.
-- Scale: HouseLooks.build and ClubLooks.build dress, before NpcBody.spawn's Model:ScaleTo(NpcScale), which scales
-- the pieces and their welds with the rig; dressing an already scaled rig fits it too, since sizes come from its parts.
-- In a rig part's frame the rig faces -Z and its right is +X.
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

-- cfg is Kit.Npc.Garments (its entries per kind, read by name)
type Ctx = { folder: Instance, cfg: any }
-- a Kit.Palette entry: { material, colour } (KitPalette's Swatch)
type Swatch = { [number]: Enum.Material | Color3 }

-- one piece: size, its place in part's frame, a Kit.Palette entry and its material (nil: the entry's own), welded
local function piece(
	ctx: Ctx,
	part: BasePart,
	name: string,
	size: Vector3,
	at: CFrame,
	entry: Swatch,
	material: Enum.Material?,
	class: string?
): BasePart
	local p = Instance.new(class or "Part") :: BasePart
	p.Name = name
	p.Size = size
	p.Material = material or entry[1] :: Enum.Material
	p.Color = entry[2] :: Color3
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

local function cloth(ctx: Ctx, part: BasePart, name: string, size: Vector3, at: CFrame, entry: Swatch)
	return piece(ctx, part, name, size, at, entry, ctx.cfg.Cloth)
end

-- a button on a front face at (x, y) of part's frame, z the face's front
local function button(
	ctx: Ctx,
	part: BasePart,
	name: string,
	x: number,
	y: number,
	z: number,
	across: number,
	entry: Swatch
)
	local depth = across * CONSTANTS.BUTTON_DEPTH
	-- a Cylinder's axis is its X: turned to the part's Z, so the disc faces out
	local at = CFrame.fromMatrix(Vector3.new(x, y, z - depth / 2), Vector3.zAxis, Vector3.yAxis)
	local b = piece(ctx, part, name, Vector3.new(depth, across, across), at, entry, nil) :: Part
	b.Shape = Enum.PartType.Cylinder
	return b
end

local function rigPart(model: Model, name: string): BasePart
	local p = model:FindFirstChild(name)
	assert(p and p:IsA("BasePart"), `Garments: the rig has no {name}`)
	return p
end

-- the apron on LowerTorso in colour entry: the panel (lengthFraction of the waist-to-knee drop, default APRON_LENGTH),
-- the tie round the sides and the back, the knot and its two ends
local function apron(ctx: Ctx, model: Model, entry: Swatch, lengthFraction: number?)
	local C = CONSTANTS
	local lower = rigPart(model, "LowerTorso")
	local leg = rigPart(model, "LeftUpperLeg")
	local s = lower.Size
	local off, thick = C.STANDOFF * s.Z, C.CLOTH * s.Z
	local top = s.Y / 2
	local knee = lower.CFrame:PointToObjectSpace(leg.CFrame * Vector3.new(0, -leg.Size.Y / 2, 0)).Y
	local drop = top - knee
	local length = (lengthFraction or C.APRON_LENGTH) * drop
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
local function strapBetween(
	ctx: Ctx,
	part: BasePart,
	name: string,
	a: Vector3,
	b: Vector3,
	normal: Vector3,
	width: number,
	thick: number,
	entry: Swatch
)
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

-- ---------------------------------------------------------------- the celebrity visits' garments (phase 6b2)
-- a round rod from a to b in part's frame (a Cylinder, its axis along the run), across wide, in entry (its own
-- material, or material)
local function rodBetween(
	ctx: Ctx,
	part: BasePart,
	name: string,
	a: Vector3,
	b: Vector3,
	across: number,
	entry: Swatch,
	material: Enum.Material?
)
	local run = b - a
	local up = if math.abs(run.Unit.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
	-- lookAt turns -Z to b; a quarter turn about Y brings the Cylinder's axis (X) onto it
	local at = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.pi / 2, 0)
	local p = piece(ctx, part, name, Vector3.new(run.Magnitude, across, across), at, entry, material) :: Part
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- a disc across wide and deep thick centred at `at` (part's frame), facing along normal (a unit vector)
local function disc(
	ctx: Ctx,
	part: BasePart,
	name: string,
	at: Vector3,
	normal: Vector3,
	across: number,
	deep: number,
	entry: Swatch,
	material: Enum.Material?
)
	return rodBetween(ctx, part, name, at - normal * deep / 2, at + normal * deep / 2, across, entry, material)
end

-- a triangle a, b, c in part's frame, thick deep, from two WedgeParts split at the foot of the longest side under the
-- opposite corner: each wedge a right triangle, its right angle (a WedgePart's bottom back edge) at the foot, its
-- bottom along the side and its back edge up to the corner
local function triangle(
	ctx: Ctx,
	part: BasePart,
	name: string,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	thick: number,
	entry: Swatch,
	material: Enum.Material?
)
	local ab, bc, ca = (b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude
	if bc >= ab and bc >= ca then
		a, b, c = b, c, a
	elseif ca >= ab and ca >= bc then
		a, b, c = c, a, b
	end
	local along = (b - a).Unit
	local foot = a + along * (c - a):Dot(along)
	local height = (c - foot).Magnitude
	if height < 1e-4 then
		return
	end
	local up = (c - foot).Unit
	for i, finish in { a, b } do
		local run = (finish - foot).Magnitude
		if run > 1e-4 then
			-- the wedge's Z from finish to foot (its tall back edge at the foot), Y up to c, X = Y x Z
			local back = (foot - finish).Unit
			local at = CFrame.fromMatrix((foot + finish) / 2 + up * height / 2, up:Cross(back), up)
			piece(ctx, part, `{name}{i}`, Vector3.new(thick, height, run), at, entry, material, "WedgePart")
		end
	end
end

-- the bodyguards' earpiece (48): a black bud in the right ear (on Head) and a clear tube from under it to the collar
-- at the back of the neck (on UpperTorso), its segments alternately off the straight run so it reads as a coil
local function earpiece(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.EarpieceFit
	local head = rigPart(model, "Head")
	local upper = rigPart(model, "UpperTorso")
	local h, u = head.Size, upper.Size
	local bud = fit.Bud * h.X
	local ear = Vector3.new(h.X / 2, fit.EarY * h.Y, 0)
	local b = piece(ctx, head, "Bud", Vector3.new(bud, bud, bud), CFrame.new(ear), cfg.Earpiece, nil) :: Part
	b.Shape = Enum.PartType.Ball
	-- the tube, in UpperTorso's frame (the rig at rest): from under the bud to the collar behind the neck
	local from = upper.CFrame:PointToObjectSpace(head.CFrame * (ear - Vector3.new(0, bud / 2, 0)))
	local to = Vector3.new(fit.CollarX * u.X, u.Y / 2, fit.CollarZ * u.Z)
	local run = to - from
	local side = run.Unit:Cross(Vector3.yAxis)
	side = if side.Magnitude < 1e-3 then Vector3.xAxis else side.Unit
	local wiggle = fit.Wiggle * h.X
	local last = from
	for k = 1, fit.Segments do
		local off = if k < fit.Segments then side * wiggle * (if k % 2 == 1 then 1 else -1) else Vector3.zero
		local nextPoint = from + run * (k / fit.Segments) + off
		rodBetween(ctx, upper, `Coil{k}`, last, nextPoint, fit.Coil * h.X, cfg.EarpieceCoil, nil)
		last = nextPoint
	end
end

-- the gamer's hoodie over the knit (56): the hood folded behind the neck, its rim round the neck, two white drawstrings
-- with metal tips down the chest, and the kangaroo pocket over the belly with its slanted openings; on UpperTorso
local function hood(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.HoodFit
	local upper = rigPart(model, "UpperTorso")
	local s = upper.Size
	local off, thick = fit.Standoff * s.Z, CONSTANTS.CLOTH * s.Z
	local top = s.Y / 2
	local back = s.Z / 2 + off
	local front = -(s.Z / 2 + off)
	-- the folded hood: hung from the collar down the back, its top leaning out
	local drop, bulk = fit.Drop * s.Y, fit.Bulk * s.Z
	cloth(ctx, upper, "Hood", Vector3.new(fit.Width * s.X, drop, bulk),
		CFrame.new(0, top, back) * CFrame.Angles(-fit.Lean, 0, 0) * CFrame.new(0, -drop / 2, bulk / 2), cfg.Hood)
	-- the rim round the neck: across the back, and each side round to the front
	local rim = fit.Rim * s.X
	local rimX = fit.RimX * s.X
	cloth(ctx, upper, "RimBack", Vector3.new(2 * rimX + rim, rim, rim), CFrame.new(0, top + rim / 2, back - rim / 2),
		cfg.Hood)
	local string = fit.String * s.X
	local hang = top - fit.StringDrop * s.Y
	local tipLen = 2 * fit.Aglet * string
	for _, sx in { -1, 1 } do
		local tag = if sx < 0 then "Left" else "Right"
		strapBetween(ctx, upper, "Rim" .. tag, Vector3.new(sx * rimX, top + rim / 2, back - rim),
			Vector3.new(sx * fit.StringX * s.X, top + rim / 2, front), Vector3.yAxis, rim, rim, cfg.Hood)
		-- a drawstring from the rim's front down the chest, its metal tip at the end
		local x = sx * fit.StringX * s.X
		local z = front - string / 2
		rodBetween(ctx, upper, "String" .. tag, Vector3.new(x, top, z), Vector3.new(x, hang + tipLen, z), string,
			cfg.HoodString, cfg.Cloth)
		rodBetween(ctx, upper, "Aglet" .. tag, Vector3.new(x, hang + tipLen, z), Vector3.new(x, hang, z),
			fit.Aglet * string, cfg.HoodAglet, nil)
	end
	-- the pocket: a panel over the belly, each side a triangle from the top edge out and down (the opening's slant)
	local pocketTop = -s.Y / 2 + fit.PocketTop * s.Y
	local bottom = -s.Y / 2
	local width = fit.PocketWidth * s.X
	local lip = fit.PocketLip * s.X
	local z = front - thick / 2
	cloth(ctx, upper, "Pocket", Vector3.new(width - 2 * lip, pocketTop - bottom, thick),
		CFrame.new(0, (pocketTop + bottom) / 2, z), cfg.Hood)
	for _, sx in { -1, 1 } do
		local inner, outer = sx * (width / 2 - lip), sx * width / 2
		triangle(ctx, upper, if sx < 0 then "PocketLeft" else "PocketRight", Vector3.new(inner, pocketTop, z),
			Vector3.new(inner, bottom, z), Vector3.new(outer, bottom, z), thick, cfg.Hood, cfg.Cloth)
	end
end

-- the gamer's over-ear headphones round the neck (56): a band behind the neck and over each shoulder, and on each
-- collarbone a cup facing out, its cushion behind it and a steel ring on its face; on UpperTorso
local function headphones(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.HeadphonesFit
	local upper = rigPart(model, "UpperTorso")
	local s = upper.Size
	local band = fit.Band * s.X
	local off = fit.Standoff * s.Z
	local y = -s.Y / 2 + fit.Collar * s.Y
	local neck = fit.NeckX * s.X
	local back = s.Z / 2 + off + band / 2
	strapBetween(ctx, upper, "BandBack", Vector3.new(-neck, y, back), Vector3.new(neck, y, back), Vector3.zAxis, band,
		band, cfg.Headphones)
	local cup = fit.Cup * s.X
	local cupDepth = fit.CupDepth * cup
	local cushionDepth = fit.CushionDepth * cup
	local cupY = -s.Y / 2 + fit.CupY * s.Y
	local chest = -(s.Z / 2 + off)
	for _, sx in { -1, 1 } do
		local tag = if sx < 0 then "Left" else "Right"
		local x = sx * fit.CupX * s.X
		local cupZ = chest - cushionDepth - cupDepth / 2
		-- the band's side over the shoulder, from the back down to the cup's top
		strapBetween(ctx, upper, "Band" .. tag, Vector3.new(sx * neck, y, back), Vector3.new(x, cupY + cup / 2, cupZ),
			Vector3.yAxis, band, band, cfg.Headphones)
		disc(ctx, upper, "Cushion" .. tag, Vector3.new(x, cupY, chest - cushionDepth / 2), -Vector3.zAxis,
			fit.Cushion * cup, cushionDepth, cfg.HeadphoneCushion, cfg.Cloth)
		disc(ctx, upper, "Cup" .. tag, Vector3.new(x, cupY, cupZ), -Vector3.zAxis, cup, cupDepth, cfg.Headphones, nil)
		local ringDepth = CONSTANTS.CLOTH * s.Z
		disc(ctx, upper, "Ring" .. tag, Vector3.new(x, cupY, cupZ - cupDepth / 2 - ringDepth / 2), -Vector3.zAxis,
			fit.Ring * cup, ringDepth, cfg.HeadphoneRing, nil)
	end
end

-- the racer's team jacket over the tank (56, 63): an open front of two panels with their zips (the tank showing
-- between), the sides and the back down to a short hem, a stand collar, a sleeve round each arm part, and white
-- stripes over each shoulder and down each sleeve's outside
local function teamJacket(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.TeamJacketFit
	local upper = rigPart(model, "UpperTorso")
	local lower = rigPart(model, "LowerTorso")
	local s = upper.Size
	local off, thick = fit.Standoff * s.Z, CONSTANTS.CLOTH * s.Z
	local top = s.Y / 2
	local bottom = -s.Y / 2 - fit.Drop * lower.Size.Y
	local height = top - bottom
	local midY = (top + bottom) / 2
	local half = s.X / 2 + off
	local front = -(s.Z / 2 + off + thick / 2)
	local backZ = s.Z / 2 + off + thick / 2
	local open = fit.Opening * s.X / 2
	local collar = fit.Collar * s.Y
	local cx = fit.CollarX * s.X
	local zip = fit.Zip * s.X
	for _, sx in { -1, 1 } do
		local tag = if sx < 0 then "Left" else "Right"
		local w = half - open
		cloth(ctx, upper, "Front" .. tag, Vector3.new(w, height, thick), CFrame.new(sx * (open + w / 2), midY, front),
			cfg.TeamJacket)
		piece(ctx, upper, "Zip" .. tag, Vector3.new(zip, height, thick),
			CFrame.new(sx * (open + zip / 2), midY, front - thick), cfg.TeamZip, nil)
		cloth(ctx, upper, "Side" .. tag, Vector3.new(thick, height, s.Z + 2 * off),
			CFrame.new(sx * (half + thick / 2), midY, 0), cfg.TeamJacket)
		-- the collar's side, from the back round to the front panel's edge
		strapBetween(ctx, upper, "Collar" .. tag, Vector3.new(sx * cx, top + collar / 2, backZ),
			Vector3.new(sx * open, top + collar / 2, front), Vector3.yAxis, thick, collar, cfg.TeamJacket)
		-- the stripe over the shoulder's top, from the collar out to the sleeve
		strapBetween(ctx, upper, "Stripe" .. tag, Vector3.new(sx * cx, top + thick / 2, 0),
			Vector3.new(sx * half, top + thick / 2, 0), Vector3.yAxis, fit.Stripe * s.X, thick, cfg.TeamStripe)
		-- the sleeves: a cloth box round each arm part, its stripe down the outside
		for _, partName in { tag .. "UpperArm", tag .. "LowerArm" } do
			local arm = model:FindFirstChild(partName)
			if arm and arm:IsA("BasePart") then
				local a = arm.Size
				local aoff = fit.Standoff * a.Z
				cloth(ctx, arm, "Sleeve" .. partName, a + Vector3.new(2 * aoff, 0, 2 * aoff), CFrame.identity,
					cfg.TeamJacket)
				cloth(ctx, arm, "Stripe" .. partName, Vector3.new(thick, a.Y, fit.Stripe * a.Z),
					CFrame.new(sx * (a.X / 2 + aoff + thick / 2), 0, 0), cfg.TeamStripe)
			end
		end
	end
	cloth(ctx, upper, "Back", Vector3.new(2 * half, height, thick), CFrame.new(0, midY, backZ), cfg.TeamJacket)
	cloth(ctx, upper, "CollarBack", Vector3.new(2 * cx, collar, thick), CFrame.new(0, top + collar / 2, backZ),
		cfg.TeamJacket)
end

-- HEXA's mask (56, 63): a hexagon over the face, six facets rising from its corners to a raised centre so it reads
-- faceted, and an edge round the corners in the edge colour; on Head
local function hexMask(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.HexMaskFit
	local head = rigPart(model, "Head")
	local h = head.Size
	local r = fit.Radius * h.X
	local plane = -(h.Z / 2 + fit.Standoff * h.Z)
	local cy = fit.Y * h.Y
	local apex = Vector3.new(0, cy, plane - fit.Rise * h.X)
	local thick = fit.Thick * h.X
	local corners = {}
	for k = 0, 5 do
		local t = 2 * math.pi * k / 6
		table.insert(corners, Vector3.new(r * math.cos(t), cy + r * math.sin(t), plane))
	end
	for k = 1, 6 do
		local a, b = corners[k], corners[k % 6 + 1]
		triangle(ctx, head, `Facet{k}_`, a, b, apex, thick, cfg.HexMask, nil)
		strapBetween(ctx, head, `Edge{k}`, a, b, -Vector3.zAxis, fit.Edge * h.X, thick, cfg.HexEdge)
	end
end

-- the manager's tablet (48): in the left hand, up along the forearm on the hand's outer side, its dark screen facing
-- out within a bezel; sizes of UpperTorso's width
local function tablet(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.TabletFit
	local hand = rigPart(model, "LeftHand")
	local w = rigPart(model, "UpperTorso").Size.X
	local width, height, thick = fit.Width * w, fit.Height * w, fit.Thick * w
	-- the left hand's outer side is -X
	local x = -(hand.Size.X / 2 + thick / 2)
	local y = height / 2 - fit.Grip * height
	piece(ctx, hand, "Case", Vector3.new(thick, height, width), CFrame.new(x, y, 0), cfg.Tablet, nil)
	local bezel = fit.Bezel * w
	piece(ctx, hand, "Screen", Vector3.new(thick / 2, height - 2 * bezel, width - 2 * bezel),
		CFrame.new(x - 3 * thick / 4, y, 0), cfg.TabletScreen, nil)
end

-- the stylist's garment bag (48): hung from the right shoulder down the back, leaning off it, a steel hanger hook over
-- its top, a zip down its middle, a fold across it, and its strap over the shoulder to the chest; on UpperTorso
local function garmentBag(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.GarmentBagFit
	local upper = rigPart(model, "UpperTorso")
	local s = upper.Size
	local width, length, bulk = fit.Width * s.X, fit.Length * s.Y, fit.Bulk * s.Z
	local x = fit.X * s.X
	local top = -s.Y / 2 + fit.Top * s.Y
	local back = s.Z / 2 + fit.Standoff * s.Z
	-- the bag's frame: at the middle of its top, leaning its hem out from the back
	local hang = CFrame.new(x, top, back + bulk / 2) * CFrame.Angles(-fit.Lean, 0, 0)
	cloth(ctx, upper, "Bag", Vector3.new(width, length, bulk), hang * CFrame.new(0, -length / 2, 0), cfg.GarmentBag)
	local zip = fit.Zip * s.X
	piece(ctx, upper, "Zip", Vector3.new(zip, length, zip), hang * CFrame.new(0, -length / 2, bulk / 2 + zip / 2),
		cfg.GarmentHook, nil)
	cloth(ctx, upper, "Fold", Vector3.new(width + zip, 2 * zip, bulk + zip), hang * CFrame.new(0, -fit.Fold * length, 0),
		cfg.GarmentBag)
	-- the hanger hook: a stem up from the bag's top, bent forward over the shoulder
	local hook = fit.Hook * s.X
	local stemTop = hang * Vector3.new(0, fit.HookRise * s.Y, 0)
	rodBetween(ctx, upper, "HookStem", hang.Position, stemTop, hook, cfg.GarmentHook, nil)
	rodBetween(ctx, upper, "Hook", stemTop, Vector3.new(x, stemTop.Y, s.Z / 2), hook, cfg.GarmentHook, nil)
	-- the strap: from the bag's top over the right shoulder down to the chest
	local strap = fit.Strap * s.X
	local sx = x + width / 4
	local over = Vector3.new(sx, s.Y / 2 + strap / 2, 0)
	strapBetween(ctx, upper, "StrapBack", hang * Vector3.new(width / 4, 0, -bulk / 2), over, Vector3.zAxis, strap,
		strap / 2, cfg.GarmentBag)
	strapBetween(ctx, upper, "StrapFront", over, Vector3.new(sx, 0, -(s.Z / 2 + strap / 2)), -Vector3.zAxis, strap,
		strap / 2, cfg.GarmentBag)
end

-- the photographer's camera (49): at the chest, the body with its lens barrel and glass facing out, the flash on top
-- and the neck strap up from its sides over the shoulders; on UpperTorso
local function camera(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.CameraFit
	local upper = rigPart(model, "UpperTorso")
	local s = upper.Size
	local w, h, d = fit.Width * s.X, fit.Height * s.Y, fit.Depth * s.Z
	local y = -s.Y / 2 + fit.Y * s.Y
	local z = -(s.Z / 2 + fit.Standoff * s.Z + d / 2)
	piece(ctx, upper, "Body", Vector3.new(w, h, d), CFrame.new(0, y, z), cfg.Camera, nil)
	local lens, lensLen = fit.Lens * s.X, fit.LensLength * s.Z
	local lx = fit.LensX * s.X
	local face = z - d / 2
	local glass = CONSTANTS.CLOTH * s.Z
	rodBetween(ctx, upper, "Lens", Vector3.new(lx, y, face), Vector3.new(lx, y, face - lensLen), lens, cfg.CameraLens,
		nil)
	disc(ctx, upper, "Glass", Vector3.new(lx, y, face - lensLen - glass / 2), -Vector3.zAxis,
		lens * (1 - 2 * CONSTANTS.STANDOFF), glass, cfg.CameraGlass, nil)
	local fw, fh = fit.FlashWidth * s.X, fit.FlashHeight * s.Y
	local fy = y + h / 2 + fh / 2
	piece(ctx, upper, "Flash", Vector3.new(fw, fh, d / 2), CFrame.new(-lx, fy, z), cfg.Camera, nil)
	piece(ctx, upper, "FlashFace", Vector3.new(fw * (1 - 2 * CONSTANTS.STANDOFF), fh * (1 - 2 * CONSTANTS.STANDOFF),
		glass), CFrame.new(-lx, fy, z - d / 4 - glass / 2), cfg.CameraFlash, nil)
	local strap = fit.Strap * s.X
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "Left" else "Right"
		local neck = Vector3.new(side * fit.StrapX * s.X, s.Y / 2 + strap / 2, 0)
		strapBetween(ctx, upper, "Strap" .. tag, Vector3.new(side * w / 2, y, z), neck, -Vector3.zAxis, strap, strap / 2,
			cfg.Camera)
		strapBetween(ctx, upper, "StrapBack" .. tag, neck, Vector3.new(0, s.Y / 2, s.Z / 2 + strap / 2), Vector3.yAxis,
			strap, strap / 2, cfg.Camera)
	end
end

-- a fan's lightstick (71): in the right hand, the handle in the fist and the glowing head in UNBROKEN's signal red
-- (cfg.Lightstick, Kit.Celeb's) beyond a steel collar, tilted forward of straight down, up when the arm is raised
local function lightstick(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.LightstickFit
	local hand = rigPart(model, "RightHand")
	local u = hand.Size.Y
	local dir = Vector3.new(0, -math.cos(fit.Tilt), -math.sin(fit.Tilt))
	local handleLen = fit.HandleLength * u
	local a = -dir * (handleLen / 2)
	local b = a + dir * handleLen
	local c = b + dir * fit.CapLength * u
	rodBetween(ctx, hand, "Handle", a, b, fit.Handle * u, cfg.LightstickHandle, nil)
	rodBetween(ctx, hand, "Cap", b, c, fit.Cap * u, cfg.LightstickCap, nil)
	rodBetween(ctx, hand, "Glow", c, c + dir * fit.HeadLength * u, fit.Head * u, cfg.Lightstick, nil)
end

-- the cart bartender's towel (decision 68): folded over the left shoulder on UpperTorso, a fall down the chest and a
-- shorter one down the back, and the fold over the shoulder's top joining them
local function towel(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.TowelFit
	local upper = rigPart(model, "UpperTorso")
	local s = upper.Size
	local off, thick = CONSTANTS.STANDOFF * s.Z, fit.Thick * CONSTANTS.CLOTH * s.Z
	local x, width, top = -fit.X * s.X, fit.Width * s.X, s.Y / 2
	local front, back = -(s.Z / 2 + off + thick / 2), s.Z / 2 + off + thick / 2
	-- each fall runs up to the fold's top, over the shoulder's standoff
	local crown = top + off + thick
	local fall, backFall = fit.Front * s.Y + off + thick, fit.Back * s.Y + off + thick
	cloth(ctx, upper, "TowelFront", Vector3.new(width, fall, thick), CFrame.new(x, crown - fall / 2, front), cfg.Towel)
	cloth(ctx, upper, "TowelBack", Vector3.new(width, backFall, thick), CFrame.new(x, crown - backFall / 2, back),
		cfg.Towel)
	cloth(ctx, upper, "TowelFold", Vector3.new(width, thick, back - front - thick),
		CFrame.new(x, crown - thick / 2, (front + back) / 2), cfg.Towel)
end

-- the cart bartender's headband (decision 68): a ring of flat cloth segments round Head across the forehead, each
-- tangent to a circle just past the head's widest point and long enough to meet its neighbours
local function headband(ctx: Ctx, model: Model)
	local cfg = ctx.cfg
	local fit = cfg.HeadbandFit
	local head = rigPart(model, "Head")
	local h = head.Size
	local thick = CONSTANTS.CLOTH * h.Z
	local r = fit.Radius * h.X / 2 + thick / 2
	local n = fit.Sides
	local len = 2 * (r + thick / 2) * math.tan(math.pi / n)
	local y, height = fit.Y * h.Y, fit.Height * h.Y
	for k = 1, n do
		local a = 2 * math.pi * (k - 1) / n
		cloth(ctx, head, `Band{k}`, Vector3.new(len, height, thick),
			CFrame.new(0, y, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -r), cfg.Headband)
	end
end

-- a light line's placement (one of cfg.LightLineFit's): the rig part it is welded to and its run's corners in order
-- (Points, each { X, Y, Z }); a closed line repeats its first corner last
type LineFit = { Part: string, Points: { { number } } }

-- a light line's corners in its part's frame: every value a fraction of the part's half-size from its centre (1 is a
-- face)
local function linePoints(fit: LineFit, half: Vector3): { Vector3 }
	local points: { Vector3 } = {}
	for _, p in fit.Points do
		table.insert(points, Vector3.new(p[1] * half.X, p[2] * half.Y, p[3] * half.Z))
	end
	return points
end

-- a light line (brief 58): one thin line of the user's cool white in cfg.LightLine (its entry's material, Neon), welded
-- to the rig part fit.Part names, a round rod per segment between its corners (linePoints), cfg.LightLineFit.Thick of
-- UpperTorso's width across, so every line has the one thickness whatever part it is on; no light object
local function lightLine(ctx: Ctx, model: Model, fit: LineFit)
	local cfg = ctx.cfg
	local part = rigPart(model, fit.Part)
	local across = cfg.LightLineFit.Thick * rigPart(model, "UpperTorso").Size.X
	local points = linePoints(fit, part.Size / 2)
	for k = 1, #points - 1 do
		rodBetween(ctx, part, `Line{k}`, points[k], points[k + 1], across, cfg.LightLine, nil)
	end
end

local DRESS = table.freeze({
	Apron = function(ctx: Ctx, model: Model)
		apron(ctx, model, ctx.cfg.Apron)
	end,
	-- the cart bartender's short apron (decision 68): the long apron's charcoal, cut at ShortApronFit.Length
	ShortApron = function(ctx: Ctx, model: Model)
		apron(ctx, model, ctx.cfg.Apron, ctx.cfg.ShortApronFit.Length)
	end,
	Towel = towel,
	Headband = headband,
	ChefFront = chefFront,
	Waistcoat = waistcoat,
	Harness = harness,
	Chain = chain,
	Earpiece = earpiece,
	Hood = hood,
	Headphones = headphones,
	TeamJacket = teamJacket,
	HexMask = hexMask,
	Tablet = tablet,
	GarmentBag = garmentBag,
	Camera = camera,
	Lightstick = lightstick,
	-- the light lines (brief 58): one builder, one line per kind, each kind its own placement in cfg.LightLineFit
	LightLineCap = function(ctx: Ctx, model: Model)
		lightLine(ctx, model, ctx.cfg.LightLineFit.Cap)
	end,
	LightLineSeam = function(ctx: Ctx, model: Model)
		lightLine(ctx, model, ctx.cfg.LightLineFit.Seam)
	end,
	LightLineShoulder = function(ctx: Ctx, model: Model)
		lightLine(ctx, model, ctx.cfg.LightLineFit.Shoulder)
	end,
	LightLineCuff = function(ctx: Ctx, model: Model)
		lightLine(ctx, model, ctx.cfg.LightLineFit.Cuff)
	end,
	LightLineShoulderSlim = function(ctx: Ctx, model: Model)
		lightLine(ctx, model, ctx.cfg.LightLineFit.ShoulderSlim)
	end,
	LightLineCuffSlim = function(ctx: Ctx, model: Model)
		lightLine(ctx, model, ctx.cfg.LightLineFit.CuffSlim)
	end,
})

local kinds = {}
for kind in DRESS do
	kinds[kind] = true
end
Garments.KINDS = table.freeze(kinds)

function Garments.dress(model: Model, worn: { string }?, cfg: any)
	if worn == nil then
		return
	end
	for _, kind in worn do
		local make = DRESS[kind]
		assert(make, `Garments: no garment {kind}`)
		local folder = Instance.new("Folder")
		folder.Name = "Garment_" .. kind
		make({ folder = folder, cfg = cfg }, model)
		folder.Parent = model
	end
end

return table.freeze(Garments)
