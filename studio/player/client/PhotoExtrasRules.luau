--!strict
-- Photo mode's extras, the pure part (brief 61 item 33; PhotoExtras draws it; README section 28): the FILTER row's six
-- looks, the FRAME row's four frames and the STAMP chip, for the PHOTO EXTRAS pass. Plain numbers and tables, no
-- Roblox API, so the offline test (studio/player/tests/photo_extras.luau) drives it.
--   PhotoExtrasRules.ordered(orders)             the ids of a Filters or Frames table (id to Order) by their Order
--   PhotoExtrasRules.holds(pass, staff)          whether the player may use the extras: the pass attribute or the
--                                                staff attribute is exactly true
--   PhotoExtrasRules.chipState(holder, lit)      a chip's state: Unavailable without the pass, else Lit when it is
--                                                the one in use, else Rest
--   PhotoExtrasRules.pick(current, id)           the id in use after a tap on `id`: nil when it was the lit one
--                                                (a tap on the lit one turns it off), else `id`
--   PhotoExtrasRules.priceText(format, robux)    the price's words, nil when there is no price
--   PhotoExtrasRules.effects(look, neutral)               a filter's effect values: its colour correction and, when it has
--                                                Bloom values, its bloom
--   PhotoExtrasRules.cornerInset(frame, g, aspect)  how far in from the screen's right and bottom edges (shares of
--                                                the width and the height) the frame's border reaches: the stamp's
--                                                corner, nil frame or none, 0
--   PhotoExtrasRules.frameParts(frame, g, aspect)      a frame's rectangles in shares of the screen, in draw order
--                                                (aspect: the screen's width over height)
-- Types: Look, Effects, Part, FrameGeometry.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PhotoExtrasRules. Mirror of
-- studio/player/client/PhotoExtrasRules.luau in the project folder.
local HudNames = require("./HudNames")
local PhotoNames = require("./PhotoNames")

local PhotoExtrasRules = {}

-- a filter's values as Kit.PhotoMode.Filters writes them (Tint a Color3, opaque here)
export type Look = {
	Order: number,
	Brightness: number?,
	Contrast: number?,
	Saturation: number?,
	Tint: any?,
	BloomIntensity: number?,
	BloomSize: number?,
	BloomThreshold: number?,
}
export type Correction = { Brightness: number, Contrast: number, Saturation: number, TintColor: any }
export type Bloom = { Intensity: number, Size: number, Threshold: number }
export type Effects = { correction: Correction, bloom: Bloom? }

-- ids of `entries` (each with an Order) from the lowest Order up; equal Orders by id, so it is stable
function PhotoExtrasRules.ordered(orders: { [string]: number }): { string }
	local ids: { string } = {}
	for id in orders do
		table.insert(ids, id)
	end
	table.sort(ids, function(a: string, b: string): boolean
		local oa, ob = orders[a], orders[b]
		if oa ~= ob then
			return oa < ob
		end
		return a < b
	end)
	return ids
end

function PhotoExtrasRules.holds(pass: any, staff: any): boolean
	return pass == true or staff == true
end

function PhotoExtrasRules.chipState(holder: boolean, lit: boolean): HudNames.State
	if not holder then
		return HudNames.State.Unavailable
	end
	return if lit then HudNames.State.Lit else HudNames.State.Rest
end

function PhotoExtrasRules.pick(current: string?, id: string): string?
	if current == id then
		return nil
	end
	return id
end

function PhotoExtrasRules.priceText(format: string, robux: any): string?
	if type(robux) ~= "number" then
		return nil
	end
	return string.format(format, robux)
end

-- a look's values; a value a look omits is no change (0, or Tint's `neutral`); a look without all three Bloom values has
-- no bloom
function PhotoExtrasRules.effects(look: Look, neutral: any): Effects
	local bloom: Bloom? = nil
	if look.BloomIntensity ~= nil and look.BloomSize ~= nil and look.BloomThreshold ~= nil then
		bloom = { Intensity = look.BloomIntensity, Size = look.BloomSize, Threshold = look.BloomThreshold }
	end
	return {
		correction = {
			Brightness = if look.Brightness ~= nil then look.Brightness else 0,
			Contrast = if look.Contrast ~= nil then look.Contrast else 0,
			Saturation = if look.Saturation ~= nil then look.Saturation else 0,
			TintColor = if look.Tint ~= nil then look.Tint else neutral,
		},
		bloom = bloom,
	}
end

-- the share of the screen's width and height a frame covers at the right and the bottom, which the stamp stays inside
function PhotoExtrasRules.cornerInset(frame: string?, g: FrameGeometry, aspect: number): (number, number)
	local F = PhotoNames.Frame
	if frame == F.Photocard then
		return g.FrameCardInset / aspect, g.FrameCardInset
	elseif frame == F.Filmstrip then
		return 0, g.FrameStrip
	elseif frame == F.Instant then
		return g.FrameInstantSide / aspect, g.FrameInstantBottom
	elseif frame == F.BlackBorder then
		return g.FrameBorder / aspect, g.FrameBorder
	end
	return 0, 0
end

-- the frames' numbers (Kit.PhotoMode's Frame* values)
export type FrameGeometry = {
	FrameCardInset: number,
	FrameStrip: number,
	FrameHoles: number,
	FrameHoleHeight: number,
	FrameHoleWidth: number,
	FrameHoleRadius: number,
	FrameInstantSide: number,
	FrameInstantBottom: number,
	FrameBorder: number,
}
-- One rectangle: x, y, w, h as shares of the screen; ink: its fill is the frame's ink (a strip, a hole's cut-out is the
-- paper) or paper; outline: no fill, only a line (the card's edge); round: its corners are round, `radius` the share of
-- its shorter side (0 is square). Rectangles are drawn in order, later over earlier.
export type Part = {
	x: number,
	y: number,
	w: number,
	h: number,
	fill: "Ink" | "Paper" | "Clear",
	outline: boolean,
	radius: number,
}

local function part(x: number, y: number, w: number, h: number, fill: "Ink" | "Paper" | "Clear"): Part
	return { x = x, y = y, w = w, h = h, fill = fill, outline = false, radius = 0 }
end

-- The screen's aspect (its width over height) turns a share of the height into a share of the width: the frames'
-- thicknesses are shares of the HEIGHT, so a frame is as thick on every side of the shot.
function PhotoExtrasRules.frameParts(frame: string, g: FrameGeometry, aspect: number): { Part }
	local F = PhotoNames.Frame
	local parts: { Part } = {}
	if frame == F.Photocard then
		local px, py = g.FrameCardInset / aspect, g.FrameCardInset
		local card = part(px, py, 1 - 2 * px, 1 - 2 * py, "Paper")
		card.outline = true
		card.radius = 1
		table.insert(parts, card)
	elseif frame == F.Filmstrip then
		local h = g.FrameStrip
		local holeH = h * g.FrameHoleHeight
		local step = 1 / g.FrameHoles
		table.insert(parts, part(0, 0, 1, h, "Ink"))
		table.insert(parts, part(0, 1 - h, 1, h, "Ink"))
		for i = 0, g.FrameHoles - 1 do
			local x = (i + 0.5) * step - g.FrameHoleWidth / 2
			for _, y in { (h - holeH) / 2, 1 - h + (h - holeH) / 2 } do
				local hole = part(x, y, g.FrameHoleWidth, holeH, "Paper")
				hole.radius = g.FrameHoleRadius
				table.insert(parts, hole)
			end
		end
	elseif frame == F.Instant then
		local side, bottom = g.FrameInstantSide, g.FrameInstantBottom
		local sx = side / aspect
		table.insert(parts, part(0, 0, 1, side, "Paper"))
		table.insert(parts, part(0, 1 - bottom, 1, bottom, "Paper"))
		table.insert(parts, part(0, side, sx, 1 - side - bottom, "Paper"))
		table.insert(parts, part(1 - sx, side, sx, 1 - side - bottom, "Paper"))
	elseif frame == F.BlackBorder then
		local b = g.FrameBorder
		local bx = b / aspect
		table.insert(parts, part(0, 0, 1, b, "Ink"))
		table.insert(parts, part(0, 1 - b, 1, b, "Ink"))
		table.insert(parts, part(0, b, bx, 1 - 2 * b, "Ink"))
		table.insert(parts, part(1 - bx, b, bx, 1 - 2 * b, "Ink"))
	end
	return parts
end

return table.freeze(PhotoExtrasRules)
