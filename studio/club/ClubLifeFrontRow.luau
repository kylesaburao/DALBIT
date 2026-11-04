--!strict
-- The row of points at the lower service lift's front (ClubLifeExit): the club's dancers who come in appear on, and
-- those who leave wait on, one of a short row of points along the lift's door line, centred on the lift front, so no
-- two bodies stand on one spot. Pure Luau: no Roblox API, values passed in (count and step: Kit.ClubLife.LiftFront's),
-- so the offline test drives it (studio/club/tests/clublifefrontrow.luau).
--
--   ClubLifeFrontRow.axis(rect) -> { number }
--       -- the unit plan direction { x, y } along rect's ({ x0, y0, x1, y1 }) longer side: a door's line
--   ClubLifeFrontRow.offsets(count, step) -> { number }
--       -- count distances along that line from the lift front, step apart and centred on it, nearest the front first
--       -- (of two as near, the negative side's first): 0 first when count is odd
-- ModuleScript at ServerScriptService.DalbitClub.ClubLifeFrontRow. Mirror of studio/club/ClubLifeFrontRow.luau in the
-- project folder.
local ClubLifeFrontRow = {}

function ClubLifeFrontRow.axis(rect: { number }): { number }
	local dx, dy = rect[3] - rect[1], rect[4] - rect[2]
	if math.abs(dx) >= math.abs(dy) then
		return { if dx < 0 then -1 else 1, 0 }
	end
	return { 0, if dy < 0 then -1 else 1 }
end

function ClubLifeFrontRow.offsets(count: number, step: number): { number }
	local out: { number } = {}
	for k = 1, count do
		table.insert(out, (k - (count + 1) / 2) * step)
	end
	table.sort(out, function(a: number, b: number): boolean
		if math.abs(a) ~= math.abs(b) then
			return math.abs(a) < math.abs(b)
		end
		return a < b
	end)
	return out
end

return table.freeze(ClubLifeFrontRow)
