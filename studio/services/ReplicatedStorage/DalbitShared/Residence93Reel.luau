--!strict
-- Primary TV section in metres. Origin at the top of the exposed sheet,
-- +Y up, +Z behind the picture. The cassette encloses the entire moving
-- roll. Its sliding axle keeps the feed vertical as the wound radius changes.
local PITCH = 0.08 -- centres of the hinged aluminium battens
local ROWS = 36 -- courses across the exposed 16:9 picture
local HEIGHT = PITCH * ROWS
local LEADER = 0.012 -- film held between the slot and the parked bottom bar
local RAIL = 0.055
local FILM, BACK = 0.006, 0.014
local AXIS = 0.2 -- tangent above the slot
local CORE = 0.102 -- radius at the innermost hinge
local LAYER = FILM + BACK + 0.006 -- allow for the polygonal bend and knuckles
local HINGE = (FILM + BACK) / 2
local GUIDE = 0.03 -- roll-formed side channels
-- Keep at least one complete wrap fastened even at full extension.
-- One dark course carries the top of the picture below the feed lip.
local COUNT = ROWS + 1 + math.ceil((AXIS + 2 * math.pi * (CORE + LAYER)) / PITCH)
local LENGTH = COUNT * PITCH

local Reel = {
	width = HEIGHT * 16 / 9,
	height = HEIGHT,
	travel = HEIGHT + PITCH,
	film = FILM,
	back = BACK,
	pitch = PITCH,
	extrusion = -math.pi / 2, -- section's Y axis along the spindle
	count = COUNT,
	leader = LEADER,
	rail = RAIL,
	axis = AXIS,
	-- The last course bears directly on the hub at its midpoint.
	core = math.sqrt(CORE ^ 2 + PITCH * LAYER / (2 * math.pi)) - BACK / 2,
	casing = 0.54, -- overall drop below the ceiling
	guide = GUIDE,
	tongue = GUIDE / 3,
	name = table.freeze({
		unit = "CeilingOLED",
		mount = "MountingPlate",
		panel = "FlexibleOLED",
		power = "Power",
		movie = "CinemaKey",
		bar = "Ballast",
		left = "LeftGuide",
		right = "RightGuide",
		axle = "Spindle",
		link = "Batten",
	}),
}

-- Archimedean winding, measured along the batten centre line. The strip
-- area still on the reel determines the instantaneous outside radius.
function Reel.radius(drop: number): number
	return math.sqrt(CORE ^ 2 + (LENGTH - drop - AXIS) * LAYER / math.pi)
end

function Reel.spindle(radius: number): number
	return HINGE - radius
end

function Reel.link(index: number, drop: number, radius: number): (number, number, number)
	local y = (index - 0.5) * PITCH - drop
	if y <= AXIS then
		return y, HINGE, 0
	end
	local r = math.sqrt(radius ^ 2 - (y - AXIS) * LAYER / math.pi)
	local turn = (radius - r) * (2 * math.pi / LAYER)
	return AXIS + r * math.sin(turn), Reel.spindle(radius) + r * math.cos(turn), -turn
end

return table.freeze(Reel)
