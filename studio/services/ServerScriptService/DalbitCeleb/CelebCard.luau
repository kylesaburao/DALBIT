--!strict
-- The photocards in the place (phase 6b2, docs/detail-notes/6b-design.md decisions 53, 58, 62, 65; the living
-- photocards; ModuleScript ServerScriptService.DalbitCeleb.CelebCard): one card per star, a thin Part whose two faces are
-- SurfaceGuis painted from the card's design (ReplicatedStorage.DalbitCeleb.CelebCardFaces, painted by CelebCardPaint).
-- The front's picture is the glass screen (CelebNames.Node.Screen) where each client's held-card script puts the star's
-- living 3D portrait (LivingCard); with no client script the screen shows the style's stock under its ring.
--
--   CelebCard.faces(starId, cfg)    -- CelebCardFaces.faces: { front = { Node }, back = { Node } }
--   CelebCard.texts(faces)          -- CelebCardFaces.texts: every word on a card's faces, in order
--   CelebCard.Margin                -- CelebCardFaces.Margin: the type's inset from every edge
--   CelebCard.grip(cfg, handDepth)  -- CelebCardFaces.grip: the card in the hand as moves from the fingers' point
--   CelebCard.model(starId, cfg)    -- the card in the place: a Model holding the Part CelebNames.Inst.Card with both
--                                   -- SurfaceGuis (CelebNames.Face's Front and Back), its PrimaryPart the card,
--                                   -- unanchored, weightless and with no collisions (the hand that holds it welds it)
-- cfg is Kit.Celeb. The offline tests (tests/card.luau) drive the design through CelebCardFaces.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CelebCardFaces = require(ReplicatedStorage.DalbitCeleb.CelebCardFaces)
local CelebCardPaint = require(ReplicatedStorage.DalbitCeleb.CelebCardPaint)
local CelebNames = require(ReplicatedStorage.DalbitCeleb.CelebNames)

local CelebCard = {}

export type Grip = CelebCardFaces.Grip

CelebCard.faces = CelebCardFaces.faces
CelebCard.texts = CelebCardFaces.texts
CelebCard.Margin = CelebCardFaces.Margin
CelebCard.grip = CelebCardFaces.grip

local MODEL_PREFIX = "Card_" -- the Model's name before it is held: this and the star's id

function CelebCard.model(starId: string, cfg: any): Model
	local faces = CelebCardFaces.faces(starId, cfg)
	local star = cfg.Stars[starId]
	local K = cfg.Card
	local w: number, h: number = K.size[1], K.size[2]
	local model = Instance.new("Model")
	model.Name = MODEL_PREFIX .. starId
	local card = Instance.new("Part")
	card.Name = CelebNames.Inst.Card
	card.Size = Vector3.new(w, h, K.thick)
	card.Color = cfg.CardStyles[star.card].base
	card.Material = Enum.Material.SmoothPlastic
	card.Anchored, card.Massless, card.CanCollide, card.CanTouch, card.CanQuery = false, true, false, false, false
	card.CastShadow = false
	card.Parent = model
	local canvas = Vector2.new(K.canvas, K.canvas * h / w)
	for face, nodes in { [CelebNames.Face.Front] = faces.front, [CelebNames.Face.Back] = faces.back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = face
		gui.Face = CelebCardPaint.enum.NormalId[face]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = canvas
		gui.ClipsDescendants = true
		gui.Parent = card
		CelebCardPaint.paint(gui, nodes, K.canvas)
	end
	model.PrimaryPart = card
	return model
end

return CelebCard
