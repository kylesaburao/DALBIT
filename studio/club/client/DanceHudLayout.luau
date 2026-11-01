--!strict
-- The DANCE HUD's geometry (DanceHud): pure Luau on plain numbers, so DanceHudView and DanceHudSlider place the panel
-- with it and the offline test (studio/club/tests/dancehud.luau) drives it. Every value comes in from the caller
-- (Kit.ClubLife.Client's, as ReplicatedStorage.ClubLife publishes them).
--
--   DanceHudLayout.inBox(x, y, z, lo, hi) -> boolean    the point inside the box lo..hi (edges included)
--   DanceHudLayout.inClub(x, y, z, club) -> boolean     the point in the club: inside ClubMin..ClubMax and not inside
--                                                       the vestibule VestibuleMin..VestibuleMax
--   DanceHudLayout.point(x, y, z) -> Point              a box corner as plain numbers
--   DanceHudLayout.chipWidth(baseW, tabW, tabs, columns, rowGap, unit) -> number
--                                                       a dance chip's width: baseW (the widest name or priced name,
--                                                       MoonRules' chip sizing) or, when wider, the width that lets the
--                                                       tab row (tabs pills of tabW, RowGap apart) fit across the
--                                                       content, rounded up to the Unit
--   DanceHudLayout.contentWidth(chipW, columns, rowGap) -> number   MoveColumns chips RowGap apart
--   DanceHudLayout.tabWidth(contentW, tabs, rowGap) -> number       one tab pill across the content, RowGap apart
--   DanceHudLayout.scale(viewH, referenceH, minScale, maxScale) -> number   the UIScale by the viewport's height
--   DanceHudLayout.bodyHeight(screenH, margin, stroke, headH, contentH, panelPad) -> number
--                                                       how much of the body (its content and bottom padding) fits
--                                                       under the head inside the screen's margins and the panel's
--                                                       inset
--   DanceHudLayout.panelRise(screenH, margin, panelH, rise) -> number
--                                                       the panel's rise off the screen's middle: the disc's, kept so
--                                                       the panel stays ScreenMargin inside the top and bottom
--   DanceHudLayout.fraction(x, left, width) -> number   where x falls along a rail, 0..1
--   DanceHudLayout.valueAt(fraction, min, max, step?) -> number     a slider's value at a fraction, snapped to step
--                                                       within min..max (smooth with no step)
--   DanceHudLayout.fractionOf(value, min, max) -> number            a value's place along the rail
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudLayout. Mirror of studio/club/client/DanceHudLayout.luau in the
-- project folder.
local DanceHudLayout = {}

export type Point = { X: number, Y: number, Z: number }
export type ClubBox = { clubMin: Point, clubMax: Point, vestMin: Point, vestMax: Point }

function DanceHudLayout.inBox(x: number, y: number, z: number, lo: Point, hi: Point): boolean
	return x >= lo.X and x <= hi.X and y >= lo.Y and y <= hi.Y and z >= lo.Z and z <= hi.Z
end

function DanceHudLayout.inClub(x: number, y: number, z: number, club: ClubBox): boolean
	return DanceHudLayout.inBox(x, y, z, club.clubMin, club.clubMax)
		and not DanceHudLayout.inBox(x, y, z, club.vestMin, club.vestMax)
end

-- a point as plain numbers (a Vector3's X, Y and Z)
function DanceHudLayout.point(x: number, y: number, z: number): Point
	return { X = x, Y = y, Z = z }
end

function DanceHudLayout.chipWidth(
	baseW: number,
	tabW: number,
	tabs: number,
	columns: number,
	rowGap: number,
	unit: number
): number
	local tabRow = tabW * tabs + rowGap * (tabs - 1)
	return math.max(baseW, math.ceil((tabRow - rowGap * (columns - 1)) / columns / unit) * unit)
end

function DanceHudLayout.contentWidth(chipW: number, columns: number, rowGap: number): number
	return chipW * columns + rowGap * (columns - 1)
end

function DanceHudLayout.tabWidth(contentW: number, tabs: number, rowGap: number): number
	return (contentW - rowGap * (tabs - 1)) / tabs
end

function DanceHudLayout.scale(viewH: number, referenceH: number, minScale: number, maxScale: number): number
	return math.clamp(viewH / referenceH, minScale, maxScale)
end

function DanceHudLayout.bodyHeight(
	screenH: number,
	margin: number,
	stroke: number,
	headH: number,
	contentH: number,
	panelPad: number
): number
	local room = screenH - 2 * (margin + stroke)
	return math.max(0, math.min(contentH + panelPad, room - headH))
end

function DanceHudLayout.panelRise(screenH: number, margin: number, panelH: number, rise: number): number
	local reach = math.max(0, screenH / 2 - margin - panelH / 2) -- how far the panel's centre may stand off the middle
	return math.clamp(rise, -reach, reach)
end

function DanceHudLayout.fraction(x: number, left: number, width: number): number
	return math.clamp((x - left) / math.max(width, 1), 0, 1)
end

function DanceHudLayout.valueAt(fraction: number, min: number, max: number, step: number?): number
	if step ~= nil then
		return math.clamp(math.round(fraction * (max - min) / step) * step + min, min, max)
	end
	return fraction * (max - min) + min
end

function DanceHudLayout.fractionOf(value: number, min: number, max: number): number
	return (value - min) / (max - min)
end

return table.freeze(DanceHudLayout)
