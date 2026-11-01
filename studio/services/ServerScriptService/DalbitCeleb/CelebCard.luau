-- The photocards (phase 6b2, docs/detail-notes/6b-design.md decisions 53, 58, 62, 65; ModuleScript
-- ServerScriptService.DalbitCeleb.CelebCard): one card per star, a thin Part whose two faces are SurfaceGuis drawn from
-- Kit.Celeb.CardStyles in frames, gradients and built-in fonts (no uploaded images, no Moonlight branding, no middle
-- dot). The art is plain shapes and type; a portrait is a simple silhouette (a head over shoulders).
--
--   CelebCard.faces(starId, cfg)  -- pure: { front = { node }, back = { node } }, each face's shapes in painting order.
--                                 -- cfg is Kit.Celeb. A node: { class = "Frame" | "Text", name, pos = { x, y },
--                                 -- size = { w, h } (shares of the face), anchor = { x, y }?, rotation?, color?,
--                                 -- alpha? (transparency), corner? (a share of the shorter side), ring? = { color,
--                                 -- width (a share of the face's width) }, gradient? = { stops, rotation }, and for
--                                 -- text: text, font (an Enum.Font name), ink, align ("Left", "Center", "Right") }
--   CelebCard.texts(faces)        -- pure: every word on a card's faces, in order
--   CelebCard.Margin              -- the type's inset from every edge, a share of the face's width
--   CelebCard.grip(cfg, handDepth) -- pure: the card in the hand (cfg.Card.grip) as moves from the fingers' point in
--                                 -- the hand's own axes (x right, y up the forearm, z back): { out (studs along -z:
--                                 -- half handDepth, the hand's size along z, half the card's thickness and grip.gap,
--                                 -- so the card's back clears the hand's front), tilt (radians about x, its top
--                                 -- leaning toward +z), down (studs along the turned card's -y to its centre, away
--                                 -- from the arm) }, applied in that order, so the tilt pivots at the pinch
--   CelebCard.model(starId, cfg)  -- the card in the place: a Model holding the Part "Card" with both SurfaceGuis,
--                                 -- its PrimaryPart the card, unanchored, weightless and with no collisions (the hand
--                                 -- that holds it welds it)
-- The offline tests (tests/card.luau) drive faces, texts and grip with the real Kit.Celeb.
local CelebCard = {}

-- a node's shapes, all in shares of the face: x and y from the top left, w and h its size
local function rect(name: string, x: number, y: number, w: number, h: number, color, extra)
	local n = { class = "Frame", name = name, pos = { x, y }, size = { w, h }, color = color }
	for k, v in extra or {} do
		n[k] = v
	end
	return n
end

local function text(name: string, x: number, y: number, w: number, h: number, words: string, font: string, ink,
	extra)
	local n = { class = "Text", name = name, pos = { x, y }, size = { w, h }, text = words, font = font, ink = ink,
		align = "Left" }
	for k, v in extra or {} do
		n[k] = v
	end
	return n
end

-- a silhouette in box (x, y, w, h): a round head over rounded shoulders; aspect is the face's width over its height,
-- so the head is round on the card
local function portrait(name: string, x: number, y: number, w: number, h: number, color, aspect: number, alpha)
	local head = w * 0.42
	local headH = head * aspect
	return {
		rect(name .. "Head", x + (w - head) / 2, y + h * 0.12, head, headH, color, { corner = 0.5, alpha = alpha }),
		rect(name .. "Body", x + w * 0.12, y + h * 0.12 + headH * 1.06, w * 0.76, h - h * 0.12 - headH * 1.06, color,
			{ corner = 0.35, alpha = alpha }),
	}
end

-- a filled regular hexagon centred at (cx, cy), `across` wide flat to flat (a share of the face's width): three
-- rectangles, a side by the flat-to-flat, at 0, 60 and 120 degrees
local function hexagon(name: string, cx: number, cy: number, across: number, color, aspect: number)
	local side = across / math.sqrt(3)
	local out = {}
	for i, deg in { 0, 60, 120 } do
		table.insert(out, rect(name .. i, cx, cy, side, across * aspect, color,
			{ anchor = { 0.5, 0.5 }, rotation = deg }))
	end
	return out
end

local function append(list, items)
	for _, n in items do
		table.insert(list, n)
	end
end

-- the face's layout, shared by every style: the portrait's box, the name, the small tag line and the signature. Every
-- line of type keeps MARGIN of the face's width from each side and the same distance (MARGIN * aspect of the height)
-- from its top and foot, and stands GAP clear of the next line or the motif's shapes; tests/card.luau checks both
local MARGIN = 0.08 -- the type's inset from the card's edges
CelebCard.Margin = MARGIN -- for the offline tests' margin check
local GAP = 0.01 -- between a line of type and the next shape below it
local STRIP_H = 0.075 -- the film still's sprocket strips, top and foot: the deepest foot band of any style
local NAME_Y, NAME_H = 0.68, 0.085 -- GAP under the lowest portrait ground (ODA RYU's paper)
local TAG_H = 0.04
local TAG_Y = NAME_Y + NAME_H + GAP / 2 -- close under the name: its second line
-- the signature, across the bottom right in a quick hand: SIGN_W of the width, turned SIGN_TURN degrees, its turned
-- box filling the band from GAP under the tag to GAP over the film strip, MARGIN in from the right side (signBox)
local SIGN_W, SIGN_TURN = 0.4, -8
local SIGN_TOP, SIGN_FOOT = TAG_Y + TAG_H + GAP, 1 - STRIP_H - GAP
local BACK_TITLE_Y, BACK_TITLE_H, BACK_LINE_H, BACK_LINE_GAP = 0.36, 0.1, 0.045, 0.02

-- the signature's unturned box (x, y, w, h, shares of the face) whose box turned SIGN_TURN fills the band top..foot
-- (shares of the height), its turned box's left edge at `edge` (a share of the width), or its right edge when right
local function signBox(top: number, foot: number, edge: number, right: boolean, aspect: number)
	local c, s = math.cos(math.rad(SIGN_TURN)), math.abs(math.sin(math.rad(SIGN_TURN)))
	-- the turned box's height in shares of the face's height: the box's own height turned plus its width's rise
	local h = (foot - top - SIGN_W * aspect * s) / c
	local across = SIGN_W * c + h / aspect * s -- the turned box's width, in shares of the face's width
	local cx = if right then edge - across / 2 else edge + across / 2
	return cx - SIGN_W / 2, (top + foot) / 2 - h / 2, SIGN_W, h
end

function CelebCard.faces(starId: string, cfg)
	local star = cfg.Stars[starId]
	assert(star, "CelebCard.faces: no star " .. tostring(starId))
	local style = cfg.CardStyles[star.card]
	assert(style, "CelebCard.faces: no card style " .. tostring(star.card))
	local aspect = cfg.Card.size[1] / cfg.Card.size[2]
	local F, ink, base, accent = style.fonts, style.ink, style.base, style.accent
	local pw, ph = cfg.Card.portrait[1], cfg.Card.portrait[2]
	local px, py = (1 - pw) / 2, 0.16
	local group = star.group and cfg.Groups[star.group]
	local tag = style.tag or star.role or ""
	local front, back = {}, {}
	local backTitle = if style.wordmark then style.wordmark else star.name
	local backLines = table.clone(style.back)
	if star.role then
		table.insert(backLines, 1, star.name .. "  " .. star.role)
	end
	table.insert(front, rect("Stock", 0, 0, 1, 1, base))
	table.insert(back, rect("Stock", 0, 0, 1, 1, base))
	local nameInk, signInk = ink, ink
	local top = MARGIN * aspect -- the type's inset from the face's top: MARGIN of its width
	local sx, sy, sw, sh = signBox(SIGN_TOP, SIGN_FOOT, 1 - MARGIN, true, aspect)
	local motif = style.motif
	if motif == "Slash" then
		-- the signal-red slash across both faces; the wordmark over a violet foil line at the front's top
		for _, face in { front, back } do
			table.insert(face, rect("Slash", 0.5, 0.62, 1.12, 0.07, accent, { anchor = { 0.5, 0.5 }, rotation = -22 }))
		end
		local markH = 0.075
		table.insert(front, text("Wordmark", MARGIN, top, 1 - 2 * MARGIN, markH, style.wordmark, F.title, ink))
		table.insert(front, rect("Foil", MARGIN, top + markH + GAP / 2, 0.46, 0.008, style.violet))
		table.insert(back, rect("Foil", 0.2, BACK_TITLE_Y + BACK_TITLE_H + 0.01, 0.6, 0.008, style.violet))
		append(front, portrait("Portrait", px, py, pw, ph, ink, aspect, 0.35))
	elseif motif == "Sprockets" then
		-- a frame of film: dark strips top and bottom punched with sprocket holes, the still in between
		local holes, stripH = 7, STRIP_H
		for _, face in { front, back } do
			for _, y in { 0, 1 - stripH } do
				table.insert(face, rect("Strip", 0, y, 1, stripH, accent))
				for i = 1, holes do
					local w = 1 / (holes * 2)
					table.insert(face, rect("Hole", (i - 0.75) / holes, y + stripH * 0.3, w, stripH * 0.4, base,
						{ corner = 0.25 }))
				end
			end
		end
		table.insert(front, rect("Still", MARGIN, py - 0.05, 1 - 2 * MARGIN, ph + 0.07, accent, { alpha = 0.15 }))
		append(front, portrait("Portrait", px, py, pw, ph, accent, aspect, 0.1))
	elseif motif == "Holo" then
		-- the portrait on black stock under the holographic sheen, a thin white frame inside the edge
		append(front, portrait("Portrait", px, py, pw, ph, ink, aspect, 0.55))
		for _, face in { front, back } do
			table.insert(face, rect("Sheen", 0, 0, 1, 1, style.sheen[1],
				{ alpha = style.sheenAlpha, gradient = { stops = style.sheen, rotation = 35 } }))
			table.insert(face, rect("Frame", 0.04, 0.04 * aspect, 0.92, 1 - 0.08 * aspect, ink,
				{ alpha = 1, ring = { color = ink, width = 0.008 } }))
		end
	elseif motif == "Livery" then
		-- the team's orange stripe and a white pinstripe down the right, the car's number at the top
		for _, face in { front, back } do
			table.insert(face, rect("Stripe", 0.72, 0, 0.12, 1, accent))
			table.insert(face, rect("Pinstripe", 0.87, 0, 0.025, 1, ink))
		end
		table.insert(front, text("Number", MARGIN, top, 0.4, 0.11, style.number, F.title, accent))
		append(front, portrait("Portrait", px - 0.06, py, pw, ph, ink, aspect, 0.3))
	elseif motif == "Hexagon" then
		-- the six-sided mask: a red hexagon ring round the portrait, a smaller one on the back
		local cx, cy, across = 0.5, py + ph / 2, pw * 1.05
		append(front, hexagon("HexRing", cx, cy, across, accent, aspect))
		append(front, hexagon("HexInner", cx, cy, across * 0.9, base, aspect))
		append(front, portrait("Portrait", px + pw * 0.15, py + ph * 0.12, pw * 0.7, ph * 0.76, ink, aspect, 0.4))
		append(back, hexagon("HexRing", 0.5, 0.2, 0.3, accent, aspect))
		append(back, hexagon("HexInner", 0.5, 0.2, 0.27, base, aspect))
	elseif motif == "Lookbook" then
		-- thin charcoal rules over and under a tall figure, the type a fashion print's
		for _, face in { front, back } do
			table.insert(face, rect("RuleTop", MARGIN, 0.05, 1 - 2 * MARGIN, 0.004, accent))
			table.insert(face, rect("RuleFoot", MARGIN, 0.95, 1 - 2 * MARGIN, 0.004, accent))
		end
		append(front, portrait("Portrait", px + pw * 0.18, py - 0.06, pw * 0.64, ph + 0.06, accent, aspect, 0))
	elseif motif == "Washi" then
		-- the sketch's paper on the charcoal washi: a plate inked under his portrait in chef whites (a toque over a
		-- white jacket, inked round); the brush signature on the paper; the vermilion hanko in the corner
		local paperY, paperH = 0.07, 0.6
		table.insert(front, rect("Paper", MARGIN, paperY, 1 - 2 * MARGIN, paperH, accent))
		local plate = 0.62
		table.insert(front, rect("Plate", 0.5, paperY + paperH * 0.78, plate, plate * aspect * 0.32, accent,
			{ anchor = { 0.5, 0.5 }, corner = 0.5, ring = { color = ink, width = 0.006 } }))
		local fig = portrait("Chef", px + pw * 0.15, paperY + 0.08, pw * 0.7, ph * 0.8, accent, aspect, 0)
		for _, n in fig do
			n.ring = { color = ink, width = 0.006 }
		end
		fig[1].color = ink -- the inked head
		append(front, fig)
		local toqueW = pw * 0.7 * 0.42
		table.insert(front, rect("Toque", 0.5, fig[1].pos[2] - toqueW * aspect * 0.15, toqueW * 1.1,
			toqueW * aspect * 0.7, accent, { anchor = { 0.5, 1 }, corner = 0.3, ring = { color = ink, width = 0.006 } }))
		nameInk = accent
		signInk = ink
		-- the signature on the paper, across the foot of the dish sketch: as large as the front's, half a margin in
		-- from the paper's left side and its foot
		local foot = paperY + paperH - MARGIN / 2 * aspect
		sx, sy, sw, sh = signBox(foot - (SIGN_FOOT - SIGN_TOP), foot, MARGIN * 3 / 2, false, aspect)
		local seal = 0.15
		for _, face in { front, back } do
			table.insert(face, rect("Seal", 1 - MARGIN - seal, 1 - MARGIN * aspect - seal * aspect, seal, seal * aspect,
				style.seal, { corner = 0.08 }))
			table.insert(face, text("SealMark", 1 - MARGIN - seal, 1 - MARGIN * aspect - seal * aspect, seal,
				seal * aspect, style.mark, F.title, base, { align = "Center" }))
		end
	else
		error("CelebCard.faces: no motif " .. tostring(motif))
	end
	-- the type: the name, the tag line and the signature on the front; the title and its lines on the back
	table.insert(front, text("Name", MARGIN, NAME_Y, 1 - 2 * MARGIN, NAME_H, star.name, F.title, nameInk))
	table.insert(front, text("Tag", MARGIN, TAG_Y, 1 - 2 * MARGIN, TAG_H, tag, F.body, nameInk))
	table.insert(front, text("Signature", sx, sy, sw, sh, star.sign, F.sign, signInk, { rotation = SIGN_TURN }))
	table.insert(back, text("Title", MARGIN, BACK_TITLE_Y, 1 - 2 * MARGIN, BACK_TITLE_H, backTitle, F.title,
		if motif == "Washi" then accent else ink, { align = "Center" }))
	local y = BACK_TITLE_Y + BACK_TITLE_H + BACK_LINE_GAP * 2
	for i, line in backLines do
		table.insert(back, text("Line" .. i, MARGIN, y, 1 - 2 * MARGIN, BACK_LINE_H, line, F.body,
			if motif == "Washi" then accent else ink, { align = "Center" }))
		y += BACK_LINE_H + BACK_LINE_GAP
	end
	if group then
		table.insert(back, text("Fandom", MARGIN, y, 1 - 2 * MARGIN, BACK_LINE_H, group.name, F.body, ink,
			{ align = "Center", alpha = 0.4 }))
	end
	return { front = front, back = back }
end

function CelebCard.texts(faces): { string }
	local out = {}
	for _, face in { faces.front, faces.back } do
		for _, n in face do
			if n.class == "Text" then
				table.insert(out, n.text)
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------- in the place
local function paint(parent: Instance, nodes, width: number)
	for i, n in nodes do
		local g
		if n.class == "Text" then
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Text = n.text
			t.Font = (Enum.Font :: any)[n.font]
			t.TextColor3 = n.ink
			t.TextTransparency = n.alpha or 0
			t.TextScaled = true
			t.TextXAlignment = (Enum.TextXAlignment :: any)[n.align]
			g = t
		else
			local f = Instance.new("Frame")
			f.BackgroundColor3 = n.color
			f.BackgroundTransparency = n.alpha or 0
			g = f
			if n.corner then
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(n.corner, 0)
				c.Parent = f
			end
			if n.gradient then
				local stops = {}
				for k, colour in n.gradient.stops do
					table.insert(stops, ColorSequenceKeypoint.new((k - 1) / (#n.gradient.stops - 1), colour))
				end
				local u = Instance.new("UIGradient")
				u.Color = ColorSequence.new(stops)
				u.Rotation = n.gradient.rotation
				u.Parent = f
			end
		end
		if n.ring then
			local s = Instance.new("UIStroke")
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Color = n.ring.color
			s.Thickness = n.ring.width * width
			s.Parent = g
		end
		g.Name = n.name
		g.BorderSizePixel = 0
		g.Position = UDim2.fromScale(n.pos[1], n.pos[2])
		g.Size = UDim2.fromScale(n.size[1], n.size[2])
		if n.anchor then
			g.AnchorPoint = Vector2.new(n.anchor[1], n.anchor[2])
		end
		g.Rotation = n.rotation or 0
		g.ZIndex = i
		g.Parent = parent
	end
end

export type Grip = { out: number, tilt: number, down: number }

function CelebCard.grip(cfg, handDepth: number): Grip
	local g = cfg.Card.grip
	return {
		out = handDepth / 2 + cfg.Card.thick / 2 + g.gap,
		tilt = math.rad(g.tilt),
		down = cfg.Card.size[2] * g.down,
	}
end

function CelebCard.model(starId: string, cfg): Model
	local faces = CelebCard.faces(starId, cfg)
	local star = cfg.Stars[starId]
	local K = cfg.Card
	local w, h = K.size[1], K.size[2]
	local model = Instance.new("Model")
	model.Name = "Card_" .. starId
	local card = Instance.new("Part")
	card.Name = "Card"
	card.Size = Vector3.new(w, h, K.thick)
	card.Color = cfg.CardStyles[star.card].base
	card.Material = Enum.Material.SmoothPlastic
	card.Anchored, card.Massless, card.CanCollide, card.CanTouch, card.CanQuery = false, true, false, false, false
	card.CastShadow = false
	card.Parent = model
	local canvas = Vector2.new(K.canvas, K.canvas * h / w)
	for face, nodes in { Front = faces.front, Back = faces.back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = face
		gui.Face = (Enum.NormalId :: any)[face]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = canvas
		gui.ClipsDescendants = true
		gui.Parent = card
		paint(gui, nodes, K.canvas)
	end
	model.PrimaryPart = card
	return model
end

return CelebCard
