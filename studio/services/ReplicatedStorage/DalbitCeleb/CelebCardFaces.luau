--!strict
-- The photocards' design (phase 6b2 decisions 53, 58, 62, 65; the living photocards, docs/DIRECTOR-HANDOFF.md "Next
-- session's scope" answers 1, 4, 6): pure Luau with no Roblox API, so the server's card (CelebCard.model), the living
-- card on the clients (LivingCard) and the offline tests draw from one design. Each star's card keeps its style
-- (Kit.Celeb.CardStyles: frames, gradients and built-in fonts, no images, no Moonlight branding, no middle dot); the
-- front's picture is a glass screen (the node CelebNames.Node.Screen) where the clients show the star's 3D portrait.
--
--   CelebCardFaces.faces(starId, cfg) -> Faces   { front = { Node }, back = { Node } }, each face's shapes in painting
--                                    order. cfg is Kit.Celeb. A node: { class = "Frame" | "Text", name, pos = { x, y },
--                                    size = { w, h } (shares of the face), anchor = { x, y }?, rotation?, color?,
--                                    alpha? (transparency), corner? (a share of the shorter side), ring? = { color,
--                                    width (a share of the face's width) }, gradient? = { stops, rotation }, and for
--                                    text: text, font (an Enum.Font name), ink, align (Left, Center, Right) }
--   CelebCardFaces.screen(starId, cfg) -> Box   the front's screen box { x, y, w, h } in shares of the face, the same as
--                                    its Screen node's
--   CelebCardFaces.silhouette(box, color, aspect, alpha) -> { Node }   a head over shoulders in box, the card's picture
--                                    where no 3D portrait is there (a star whose template is missing); aspect is the
--                                    face's width over its height, so the head is round
--   CelebCardFaces.texts(faces) -> { string }   every word on a card's faces, in order
--   CelebCardFaces.grip(cfg, handDepth) -> Grip   the card in the hand (cfg.Card.grip) as moves from the fingers'
--                                    point in the hand's own axes (x right, y up the forearm, z back): { out (studs
--                                    along -z: half handDepth, half the card's thickness and grip.gap, so the card's
--                                    back clears the hand's front), tilt (radians about x, its top leaning toward +z),
--                                    down (studs along the turned card's -y to its centre, away from the arm) }, applied
--                                    in that order, so the tilt pivots at the pinch
--   CelebCardFaces.Margin            the type's inset from every edge, a share of the face's width
-- Values: Kit.Celeb.Card (size, portrait: the screen's usual box, grip), Kit.Celeb.CardStyles, Kit.Celeb.Living.screen
-- (the screen's glass and ring). Offline tests: studio/services/ServerScriptService/DalbitCeleb/tests/card.luau.
-- ModuleScript at ReplicatedStorage.DalbitCeleb.CelebCardFaces. Mirror of
-- studio/services/ReplicatedStorage/DalbitCeleb/CelebCardFaces.luau in the project folder.
local CelebNames = require("./CelebNames")

local CelebCardFaces = {}

export type Ring = { color: Color3, width: number }
export type Gradient = { stops: { Color3 }, rotation: number }
export type Node = {
	class: string,
	name: string,
	pos: { number },
	size: { number },
	anchor: { number }?,
	rotation: number?,
	color: Color3?,
	alpha: number?,
	corner: number?,
	ring: Ring?,
	gradient: Gradient?,
	text: string?,
	font: string?,
	ink: Color3?,
	align: string?,
}
export type Faces = { front: { Node }, back: { Node } }
export type Box = { x: number, y: number, w: number, h: number }
export type Grip = { out: number, tilt: number, down: number }

-- the node classes and text alignments (CelebCardPaint makes a Frame or a TextLabel; align is an Enum.TextXAlignment)
CelebCardFaces.Class = table.freeze({ Frame = "Frame", Text = "Text" })
CelebCardFaces.Align = table.freeze({ Left = "Left", Center = "Center", Right = "Right" })
-- the card styles' motifs (Kit.Celeb.CardStyles' motif)
CelebCardFaces.Motif = table.freeze({
	Slash = "Slash",
	Sprockets = "Sprockets",
	Holo = "Holo",
	Livery = "Livery",
	Hexagon = "Hexagon",
	Lookbook = "Lookbook",
	Washi = "Washi",
})
-- the shapes' names, which the offline tests and the living card find them by
CelebCardFaces.Shape = table.freeze({
	Stock = "Stock",
	Screen = CelebNames.Node.Screen,
	Name = "Name",
	Tag = "Tag",
	Signature = "Signature",
	Title = "Title",
})

local CLASS, ALIGN, MOTIF, SHAPE =
	CelebCardFaces.Class, CelebCardFaces.Align, CelebCardFaces.Motif, CelebCardFaces.Shape

type Extra = { [string]: any }

-- a node's shapes, all in shares of the face: x and y from the top left, w and h its size
local function rect(name: string, x: number, y: number, w: number, h: number, color: Color3?, extra: Extra?): Node
	local n: Node = { class = CLASS.Frame, name = name, pos = { x, y }, size = { w, h }, color = color }
	if extra ~= nil then
		for k, v in extra do
			(n :: Extra)[k] = v
		end
	end
	return n
end

local function text(name: string, box: Box, words: string, font: string, ink: Color3, extra: Extra?): Node
	local n: Node = {
		class = CLASS.Text,
		name = name,
		pos = { box.x, box.y },
		size = { box.w, box.h },
		text = words,
		font = font,
		ink = ink,
		align = ALIGN.Left,
	}
	if extra ~= nil then
		for k, v in extra do
			(n :: Extra)[k] = v
		end
	end
	return n
end

local function box(x: number, y: number, w: number, h: number): Box
	return { x = x, y = y, w = w, h = h }
end

function CelebCardFaces.silhouette(b: Box, color: Color3, aspect: number, alpha: number): { Node }
	local head = b.w * 0.42
	local headH = head * aspect
	local headY = b.y + b.h * 0.12
	return {
		rect("SilhouetteHead", b.x + (b.w - head) / 2, headY, head, headH, color, { corner = 0.5, alpha = alpha }),
		rect(
			"SilhouetteBody",
			b.x + b.w * 0.12,
			headY + headH * 1.06,
			b.w * 0.76,
			b.h - b.h * 0.12 - headH * 1.06,
			color,
			{ corner = 0.35, alpha = alpha }
		),
	}
end

-- a filled regular hexagon centred at (cx, cy), `across` wide flat to flat (a share of the face's width), its flats
-- top and foot: three rectangles, a side by the flat-to-flat, at 0, 60 and 120 degrees
local function hexagon(name: string, cx: number, cy: number, across: number, color: Color3, aspect: number): { Node }
	local side = across / math.sqrt(3)
	local out = {}
	for i, deg in { 0, 60, 120 } do
		table.insert(
			out,
			rect(name .. i, cx, cy, side, across * aspect, color, { anchor = { 0.5, 0.5 }, rotation = deg })
		)
	end
	return out
end

local function append(list: { Node }, items: { Node })
	for _, n in items do
		table.insert(list, n)
	end
end

-- the face's layout, shared by every style: the screen's box, the name, the small tag line and the signature. Every
-- line of type keeps MARGIN of the face's width from each side and the same distance (MARGIN * aspect of the height)
-- from its top and foot, and stands GAP clear of the next line or the motif's shapes; tests/card.luau checks both
local MARGIN = 0.08 -- the type's inset from the card's edges
CelebCardFaces.Margin = MARGIN
local GAP = 0.01 -- between a line of type and the next shape below it
local STRIP_H = 0.075 -- the film still's sprocket strips, top and foot: the deepest foot band of any style
local NAME_Y, NAME_H = 0.68, 0.085 -- GAP under the lowest screen ground
local TAG_H = 0.04
local TAG_Y = NAME_Y + NAME_H + GAP / 2 -- close under the name: its second line
-- the signature, across the bottom right in a quick hand: SIGN_W of the width, turned SIGN_TURN degrees, its turned
-- box filling the band from GAP under the tag to GAP over the film strip, MARGIN in from the right side (signBox)
local SIGN_W, SIGN_TURN = 0.4, -8
local SIGN_TOP, SIGN_FOOT = TAG_Y + TAG_H + GAP, 1 - STRIP_H - GAP
local BACK_TITLE_Y, BACK_TITLE_H, BACK_LINE_H, BACK_LINE_GAP = 0.36, 0.1, 0.045, 0.02
local SCREEN_Y = 0.16 -- the screen's usual top, under the wordmark's foil line
local MARK_H = 0.075 -- UNBROKEN's wordmark
local NUMBER_W, NUMBER_H = 0.4, 0.11 -- LENA KWON's car number
local STRIPE_X, STRIPE_W, PINSTRIPE_X, PINSTRIPE_W = 0.72, 0.12, 0.87, 0.025 -- the livery's stripes down the right
-- the six-sided mask: its flat-to-flat a share of the screen's usual width, and the inner hexagon's share of it
local HEX_ACROSS, HEX_INNER = 1.2, 0.9
local PAPER_Y, PAPER_H = 0.07, 0.6 -- ODA RYU's sketch paper
local PLATE_ROUND = 0.32 -- the inked dish seen from above at a slant: its height a share of its width
local SEAL = 0.15 -- the hanko's side, a share of the face's width

-- the signature's unturned box (shares of the face) whose box turned SIGN_TURN fills the band top..foot (shares of the
-- height), its turned box's left edge at `edge` (a share of the width), or its right edge when right
local function signBox(top: number, foot: number, edge: number, right: boolean, aspect: number): Box
	local c, s = math.cos(math.rad(SIGN_TURN)), math.abs(math.sin(math.rad(SIGN_TURN)))
	-- the turned box's height in shares of the face's height: the box's own height turned plus its width's rise
	local h = (foot - top - SIGN_W * aspect * s) / c
	local across = SIGN_W * c + h / aspect * s -- the turned box's width, in shares of the face's width
	local cx = if right then edge - across / 2 else edge + across / 2
	return box(cx - SIGN_W / 2, (top + foot) / 2 - h / 2, SIGN_W, h)
end

-- the face's width over its height
local function aspectOf(cfg: any): number
	return cfg.Card.size[1] / cfg.Card.size[2]
end

-- the signature's foot on ODA RYU's paper: half a margin over the paper's foot
local function washiSignFoot(aspect: number): number
	return PAPER_Y + PAPER_H - MARGIN / 2 * aspect
end

-- the largest box of the given width over height (in studs: `ratio`) centred in a hexagon of flat-to-flat `across` (a
-- share of the face's width, flats top and foot) at (cx, cy): its half-width at a height y off the centre is
-- side * (1 - |y| / across)
local function inHexagon(cx: number, cy: number, across: number, ratio: number, aspect: number): Box
	local side = across / math.sqrt(3)
	local h = 2 * side / (ratio + side / across) -- in shares of the face's width
	local w = ratio * h
	return box(cx - w / 2, cy - h * aspect / 2, w, h * aspect)
end

-- the screen's box for a style's motif
local function screenOf(style: any, cfg: any): Box
	local aspect = aspectOf(cfg)
	local pw, ph = cfg.Card.portrait[1], cfg.Card.portrait[2]
	local px = (1 - pw) / 2
	local motif = style.motif
	if motif == MOTIF.Sprockets then
		-- the still fills the film frame between the strips, GAP twice inside the still's own box
		local inset = 2 * GAP
		return box(
			MARGIN + inset,
			SCREEN_Y - 0.05 + inset * aspect,
			1 - 2 * MARGIN - 2 * inset,
			ph + 0.07 - 2 * inset * aspect
		)
	elseif motif == MOTIF.Livery then
		-- left of the stripe, GAP under the car's number
		local top = MARGIN * aspect + NUMBER_H + GAP
		return box(MARGIN, top, math.min(pw, STRIPE_X - GAP - MARGIN), SCREEN_Y + ph - top)
	elseif motif == MOTIF.Hexagon then
		local ratio = pw * cfg.Card.size[1] / (ph * cfg.Card.size[2])
		return inHexagon(0.5, SCREEN_Y + ph / 2, pw * HEX_ACROSS * HEX_INNER, ratio, aspect)
	elseif motif == MOTIF.Lookbook then
		-- a tall fashion print's frame
		return box(px + pw * 0.1, SCREEN_Y - 0.06, pw * 0.8, ph + 0.06)
	elseif motif == MOTIF.Washi then
		-- on the sketch paper, from half a margin under its top to GAP over the brush signature's band
		local top = PAPER_Y + MARGIN / 2 * aspect
		local signTop = washiSignFoot(aspect) - (SIGN_FOOT - SIGN_TOP)
		return box(px, top, pw, signTop - GAP - top)
	end
	return box(px, SCREEN_Y, pw, ph)
end

local function styleOf(starId: string, cfg: any): (any, any)
	local star = cfg.Stars[starId]
	assert(star ~= nil, "CelebCardFaces: no star " .. tostring(starId))
	local style = cfg.CardStyles[star.card]
	assert(style ~= nil, "CelebCardFaces: no card style " .. tostring(star.card))
	return star, style
end

function CelebCardFaces.screen(starId: string, cfg: any): Box
	local _, style = styleOf(starId, cfg)
	return screenOf(style, cfg)
end

-- the glass screen: the style's own stock behind the 3D portrait, a thin ring in its ink round it
local function screenNode(style: any, cfg: any): Node
	local s = screenOf(style, cfg)
	local L = cfg.Living.screen
	return rect(
		SHAPE.Screen,
		s.x,
		s.y,
		s.w,
		s.h,
		style.base,
		{ alpha = L.alpha, ring = { color = style.ink, width = L.ring } }
	)
end

-- the motif's shapes on both faces, the screen among them where the motif puts it; returns the front's name ink, the
-- signature's ink and its box when the motif moves them
type Motifed = { nameInk: Color3?, signInk: Color3?, sign: Box? }

local function slash(style: any, cfg: any, front: { Node }, back: { Node }): Motifed
	-- the signal-red slash across both faces; the wordmark over a violet foil line at the front's top
	local aspect = aspectOf(cfg)
	local top = MARGIN * aspect
	for _, face in { front, back } do
		table.insert(
			face,
			rect("Slash", 0.5, 0.62, 1.12, 0.07, style.accent, { anchor = { 0.5, 0.5 }, rotation = -22 })
		)
	end
	local F = style.fonts
	table.insert(front, text("Wordmark", box(MARGIN, top, 1 - 2 * MARGIN, MARK_H), style.wordmark, F.title, style.ink))
	table.insert(front, rect("Foil", MARGIN, top + MARK_H + GAP / 2, 0.46, 0.008, style.violet))
	table.insert(back, rect("Foil", 0.2, BACK_TITLE_Y + BACK_TITLE_H + 0.01, 0.6, 0.008, style.violet))
	table.insert(front, screenNode(style, cfg))
	return {}
end

local function sprockets(style: any, cfg: any, front: { Node }, back: { Node }): Motifed
	-- a frame of film: dark strips top and bottom punched with sprocket holes, the still in between
	local holes = 7
	for _, face in { front, back } do
		for _, y in { 0, 1 - STRIP_H } do
			table.insert(face, rect("Strip", 0, y, 1, STRIP_H, style.accent))
			for i = 1, holes do
				local w = 1 / (holes * 2)
				table.insert(
					face,
					rect("Hole", (i - 0.75) / holes, y + STRIP_H * 0.3, w, STRIP_H * 0.4, style.base, { corner = 0.25 })
				)
			end
		end
	end
	local ph = cfg.Card.portrait[2]
	table.insert(
		front,
		rect("Still", MARGIN, SCREEN_Y - 0.05, 1 - 2 * MARGIN, ph + 0.07, style.accent, { alpha = 0.15 })
	)
	table.insert(front, screenNode(style, cfg))
	return {}
end

local function holo(style: any, cfg: any, front: { Node }, back: { Node }): Motifed
	-- the holographic sheen over black stock, the screen clear over it, a thin white frame inside the edge
	local aspect = aspectOf(cfg)
	for _, face in { front, back } do
		table.insert(
			face,
			rect(
				"Sheen",
				0,
				0,
				1,
				1,
				style.sheen[1],
				{ alpha = style.sheenAlpha, gradient = { stops = style.sheen, rotation = 35 } }
			)
		)
	end
	table.insert(front, screenNode(style, cfg))
	for _, face in { front, back } do
		table.insert(
			face,
			rect(
				"Frame",
				0.04,
				0.04 * aspect,
				0.92,
				1 - 0.08 * aspect,
				style.ink,
				{ alpha = 1, ring = { color = style.ink, width = 0.008 } }
			)
		)
	end
	return {}
end

local function livery(style: any, cfg: any, front: { Node }, back: { Node }): Motifed
	-- the team's orange stripe and a white pinstripe down the right, the car's number at the top
	for _, face in { front, back } do
		table.insert(face, rect("Stripe", STRIPE_X, 0, STRIPE_W, 1, style.accent))
		table.insert(face, rect("Pinstripe", PINSTRIPE_X, 0, PINSTRIPE_W, 1, style.ink))
	end
	local top = MARGIN * aspectOf(cfg)
	table.insert(
		front,
		text("Number", box(MARGIN, top, NUMBER_W, NUMBER_H), style.number, style.fonts.title, style.accent)
	)
	table.insert(front, screenNode(style, cfg))
	return {}
end

local function hexagons(style: any, cfg: any, front: { Node }, back: { Node }): Motifed
	-- the six-sided mask: a red hexagon ring round the screen, a smaller one on the back
	local aspect = aspectOf(cfg)
	local pw, ph = cfg.Card.portrait[1], cfg.Card.portrait[2]
	local cx, cy, across = 0.5, SCREEN_Y + ph / 2, pw * HEX_ACROSS
	append(front, hexagon("HexRing", cx, cy, across, style.accent, aspect))
	append(front, hexagon("HexInner", cx, cy, across * HEX_INNER, style.base, aspect))
	table.insert(front, screenNode(style, cfg))
	append(back, hexagon("HexRing", 0.5, 0.2, 0.3, style.accent, aspect))
	append(back, hexagon("HexInner", 0.5, 0.2, 0.27, style.base, aspect))
	return {}
end

local function lookbook(style: any, cfg: any, front: { Node }, back: { Node }): Motifed
	-- thin charcoal rules over and under a tall frame, the type a fashion print's
	for _, face in { front, back } do
		table.insert(face, rect("RuleTop", MARGIN, 0.05, 1 - 2 * MARGIN, 0.004, style.accent))
		table.insert(face, rect("RuleFoot", MARGIN, 0.95, 1 - 2 * MARGIN, 0.004, style.accent))
	end
	table.insert(front, screenNode(style, cfg))
	return {}
end

local function washi(style: any, cfg: any, front: { Node }, back: { Node }): Motifed
	-- the sketch's paper on the charcoal washi: his screen on the paper over a hand-inked dish; the brush signature
	-- across the dish; the vermilion hanko in the corner
	local aspect = aspectOf(cfg)
	table.insert(front, rect("Paper", MARGIN, PAPER_Y, 1 - 2 * MARGIN, PAPER_H, style.accent))
	local s = screenOf(style, cfg)
	-- the dish under the screen, GAP clear of it and of the paper's foot
	local plateTop, plateFoot = s.y + s.h + GAP, PAPER_Y + PAPER_H - GAP
	local plateH = plateFoot - plateTop
	table.insert(
		front,
		rect(
			"Plate",
			0.5,
			(plateTop + plateFoot) / 2,
			plateH / (aspect * PLATE_ROUND),
			plateH,
			style.accent,
			{ anchor = { 0.5, 0.5 }, corner = 0.5, ring = { color = style.ink, width = 0.006 } }
		)
	)
	table.insert(front, screenNode(style, cfg))
	-- the signature on the paper, across the foot of the dish sketch: as large as the front's, half a margin in from
	-- the paper's left side and its foot
	local foot = washiSignFoot(aspect)
	local sign = signBox(foot - (SIGN_FOOT - SIGN_TOP), foot, MARGIN * 3 / 2, false, aspect)
	local sealY = 1 - MARGIN * aspect - SEAL * aspect
	for _, face in { front, back } do
		table.insert(face, rect("Seal", 1 - MARGIN - SEAL, sealY, SEAL, SEAL * aspect, style.seal, { corner = 0.08 }))
		table.insert(
			face,
			text(
				"SealMark",
				box(1 - MARGIN - SEAL, sealY, SEAL, SEAL * aspect),
				style.mark,
				style.fonts.title,
				style.base,
				{ align = ALIGN.Center }
			)
		)
	end
	return { nameInk = style.accent, signInk = style.ink, sign = sign }
end

local MOTIFS: { [string]: (any, any, { Node }, { Node }) -> Motifed } = {
	[MOTIF.Slash] = slash,
	[MOTIF.Sprockets] = sprockets,
	[MOTIF.Holo] = holo,
	[MOTIF.Livery] = livery,
	[MOTIF.Hexagon] = hexagons,
	[MOTIF.Lookbook] = lookbook,
	[MOTIF.Washi] = washi,
}

-- the back's title and its lines
local function backType(star: any, style: any, back: { Node })
	local F = style.fonts
	local ink = if style.motif == MOTIF.Washi then style.accent else style.ink
	local title = if style.wordmark ~= nil then style.wordmark else star.name
	local lines = table.clone(style.back)
	if star.role ~= nil then
		table.insert(lines, 1, star.name .. "  " .. star.role)
	end
	table.insert(
		back,
		text(
			SHAPE.Title,
			box(MARGIN, BACK_TITLE_Y, 1 - 2 * MARGIN, BACK_TITLE_H),
			title,
			F.title,
			ink,
			{ align = ALIGN.Center }
		)
	)
	local y = BACK_TITLE_Y + BACK_TITLE_H + BACK_LINE_GAP * 2
	for i, line in lines do
		table.insert(
			back,
			text("Line" .. i, box(MARGIN, y, 1 - 2 * MARGIN, BACK_LINE_H), line, F.body, ink, { align = ALIGN.Center })
		)
		y += BACK_LINE_H + BACK_LINE_GAP
	end
	return y
end

function CelebCardFaces.faces(starId: string, cfg: any): Faces
	local star, style = styleOf(starId, cfg)
	local motif = MOTIFS[style.motif]
	assert(motif ~= nil, "CelebCardFaces: no motif " .. tostring(style.motif))
	local aspect = aspectOf(cfg)
	local F = style.fonts
	local front: { Node } = { rect(SHAPE.Stock, 0, 0, 1, 1, style.base) }
	local back: { Node } = { rect(SHAPE.Stock, 0, 0, 1, 1, style.base) }
	local m = motif(style, cfg, front, back)
	local nameInk: Color3 = if m.nameInk ~= nil then m.nameInk else style.ink
	local signInk: Color3 = if m.signInk ~= nil then m.signInk else style.ink
	local sign = if m.sign ~= nil then m.sign else signBox(SIGN_TOP, SIGN_FOOT, 1 - MARGIN, true, aspect)
	local tag = if style.tag ~= nil then style.tag elseif star.role ~= nil then star.role else ""
	-- the type: the name, the tag line and the signature on the front; the title and its lines on the back
	table.insert(front, text(SHAPE.Name, box(MARGIN, NAME_Y, 1 - 2 * MARGIN, NAME_H), star.name, F.title, nameInk))
	table.insert(front, text(SHAPE.Tag, box(MARGIN, TAG_Y, 1 - 2 * MARGIN, TAG_H), tag, F.body, nameInk))
	table.insert(front, text(SHAPE.Signature, sign, star.sign, F.sign, signInk, { rotation = SIGN_TURN }))
	local y = backType(star, style, back)
	local group = if star.group ~= nil then cfg.Groups[star.group] else nil
	if group ~= nil then
		table.insert(
			back,
			text(
				"Fandom",
				box(MARGIN, y, 1 - 2 * MARGIN, BACK_LINE_H),
				group.name,
				F.body,
				style.ink,
				{ align = ALIGN.Center, alpha = 0.4 }
			)
		)
	end
	return { front = front, back = back }
end

function CelebCardFaces.texts(faces: Faces): { string }
	local out = {}
	for _, face in { faces.front, faces.back } do
		for _, n in face do
			if n.class == CLASS.Text and n.text ~= nil then
				table.insert(out, n.text)
			end
		end
	end
	return out
end

function CelebCardFaces.grip(cfg: any, handDepth: number): Grip
	local g = cfg.Card.grip
	return {
		out = handDepth / 2 + cfg.Card.thick / 2 + g.gap,
		tilt = math.rad(g.tilt),
		down = cfg.Card.size[2] * g.down,
	}
end

return table.freeze(CelebCardFaces)
