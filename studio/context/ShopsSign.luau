--!strict
-- Lettering on a shop's signs and boards (Shops and its siblings): painted SurfaceGui text (lettering), and the lit
-- fascia and wordmark lettering laid out in the world-display spacing (docs/ops/rules.md; Kit.Profile.Display.Sign, in
-- Kit.Display's Unit, as LiftBuild's directories).
--
-- Contract:
--   Signs.lettering(part, face, lines, colour)        SurfaceGui text on a part's face: lines = { { text, share }, ... }
--   Signs.signLayout(W, H, shares, sp) -> boxes       the boxes of a sign's lines in px of its SurfaceGui, per line from the
--                                                     top { row, text }, so no text meets an edge or another text
--   Signs.signText(part, face, lines, colour, pps, lit) -> SurfaceGui   a sign's lines on a face laid out by signLayout
-- ModuleScript at ServerStorage.DalbitContext.ShopsSign. Mirror of studio/context/ShopsSign.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local P, D = Kit.Palette, Kit.Detail
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)

type Spec = Frames.Spec

local SIGN = Values.SIGN

-- ---------------------------------------------------------------- lettering
-- SurfaceGui text on a part's face: lines = {{text, share of the face's height}, ...} from the top inside the margin
-- (the district's sign values), each scaled to fit; painted, so the world's light falls on it.
local function lettering(part: BasePart, f: Enum.NormalId, lines: { { any } }, colour: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = f
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SIGN.pps
	gui.LightInfluence = 1
	local y = SIGN.pad
	for _, line in lines do
		local l = Instance.new("TextLabel")
		l.Position = UDim2.fromScale(SIGN.pad, y)
		l.Size = UDim2.fromScale(1 - 2 * SIGN.pad, line[2])
		l.BackgroundTransparency = P.Invisible.Transparency
		l.Text = line[1]
		l.Font = assert(Enum.Font:FromName(SIGN.font_painted), "Shops: no font " .. SIGN.font_painted)
		l.TextScaled = true
		l.TextColor3 = colour
		l.Parent = gui
		y += line[2]
	end
	gui.Parent = part
	return gui
end

-- The world-display spacing for a lettered sign (docs/ops/rules.md; Kit.Profile.Display.Sign, in Kit.Display's Unit,
-- as LiftBuild's directories): the boxes of its lines in px of its SurfaceGui, W x H. shares: each line's share of the
-- height the spacing leaves; sp: margin (inside the face's edge), pad (inside each line's box) and gap (between the
-- lines' boxes). Returns, per line from the top, { row = its box in the face, text = its text's box in the face } (a
-- box { x, y, w, h }), so no text meets an edge or another text.
local function signLayout(W: number, H: number, shares: { number }, sp: Spec)
	local total = 0
	for _, s in shares do
		total += s
	end
	local inner = W - 2 * sp.margin
	local lines = H - 2 * sp.margin - (#shares - 1) * sp.gap
	assert(
		inner > 2 * sp.pad and lines > 2 * sp.pad * #shares,
		"Shops.signLayout: no room for the text inside the spacing"
	)
	local out = {}
	local y = sp.margin
	for _, s in shares do
		local h = lines * s / total
		table.insert(out, {
			row = { x = sp.margin, y = y, w = inner, h = h },
			text = { x = sp.margin + sp.pad, y = y + sp.pad, w = inner - 2 * sp.pad, h = h - 2 * sp.pad },
		})
		y += h + sp.gap
	end
	return out
end

-- the size in studs of an unturned part's face f (Kit.box's: Size X along plan x, Y up, Z along plan y)
local function faceSize(part: BasePart, f: Enum.NormalId)
	local s = part.Size
	if f == Enum.NormalId.Left or f == Enum.NormalId.Right then
		return s.Z, s.Y
	end
	return s.X, s.Y
end

-- A sign's lines (lines = { { text, share }, ... } from the top) on face f of an unturned part, laid out by
-- Shops.signLayout at pps pixels per stud with Kit.Profile.Display.Sign's spacing, each line a row Frame with its text
-- in the house's sign type (SIGN_FONT) scaled to its box. lit: the sign lights itself (a light box), so the world's
-- light does not dim it. Returns the SurfaceGui.
local function signText(
	part: BasePart,
	f: Enum.NormalId,
	lines: { { any } },
	colour: Color3,
	pps: number,
	lit: boolean?
)
	local w, h = faceSize(part, f)
	local shares = {}
	for _, line in lines do
		table.insert(shares, line[2])
	end
	local boxes = signLayout(w * pps, h * pps, shares, Kit.Profile.Display.Sign)
	local gui = Instance.new("SurfaceGui")
	gui.Face = f
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = lit and 0 or 1
	for i, line in lines do
		local b = boxes[i]
		local row = Instance.new("Frame")
		row.Name = "Line" .. i
		row.BackgroundTransparency = P.Invisible.Transparency
		row.Position = UDim2.fromOffset(b.row.x, b.row.y)
		row.Size = UDim2.fromOffset(b.row.w, b.row.h)
		row.Parent = gui
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = P.Invisible.Transparency
		l.Position = UDim2.fromOffset(b.text.x - b.row.x, b.text.y - b.row.y)
		l.Size = UDim2.fromOffset(b.text.w, b.text.h)
		l.Text = line[1]
		l.Font = D.SIGN_FONT
		l.TextScaled = true
		l.TextColor3 = colour
		l.Parent = row
	end
	gui.Parent = part
	return gui
end

return table.freeze({
	lettering = lettering,
	signLayout = signLayout,
	signText = signText,
})
