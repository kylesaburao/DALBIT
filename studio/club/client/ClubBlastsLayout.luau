--!strict
-- ECLIPSE's blasts (README "ECLIPSE blasts"): where the CO2 nozzles and the confetti stand, in plan studs (x east,
-- y north, z above the lower floor). Pure Luau, values passed in, so the offline test (studio/club/tests/blasts.luau)
-- drives it; ClubBlasts maps the results to the world (Kit.world).
--   ClubBlastsLayout.nozzles(console, zFloor, co2) -> { Point }
--       the nozzles in front of the console's pit face (console = Plan.DJ_CLUB {x0, y0, x1, y1}, its west face x0
--       facing the pit): co2.Nozzles of them evenly from co2.EndInset in from each end, co2.FrontGap out from the
--       face toward the pit, co2.Height above zFloor (one nozzle stands at the face's middle), from the face's south
--       end (y0) to its north end (y1)
--   ClubBlastsLayout.nozzleId(prefix, i) -> string
--       the i-th nozzle's id (of nozzles' order): prefix then i; ClubBlasts names each nozzle's part by it
--   ClubBlastsLayout.nozzleIds(prefix, co2) -> { string }
--       every nozzle's id left to right as the pit sees them (facing the console's west face, north on the left: from
--       the last of nozzles to the first). This list is the jets' emitters RoomEvents steps over (its left_right and
--       mirrored sequences) and the ids ClubBlasts.co2Nozzles takes
--   ClubBlastsLayout.confetti(pit, zTop, zFloor, confetti) -> Box
--       the confetti's emit box over the pit (pit = Plan.DANCE {x0, y0, x1, y1}) less confetti.Inset each side,
--       confetti.Depth thick, its underside confetti.BelowRig under zTop (the rig's underside); life is the seconds a
--       piece falling at the fastest of confetti.Speed takes from there to zFloor (the pit floor), so every piece
--       vanishes at or above the floor
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubBlastsLayout. Mirror of studio/club/client/ClubBlastsLayout.luau in
-- the project folder.
local ClubBlastsLayout = {}

export type Rect = { number } -- x0, y0, x1, y1
export type Point = { x: number, y: number, z: number }
export type Box = { x: number, y: number, z: number, sizeX: number, sizeY: number, sizeZ: number, life: number }
export type Co2 = { Nozzles: number, EndInset: number, FrontGap: number, Height: number }
export type Confetti = { Inset: number, BelowRig: number, Depth: number, Speed: { number } }

function ClubBlastsLayout.nozzles(console: Rect, zFloor: number, co2: Co2): { Point }
	local x = console[1] - co2.FrontGap
	local y0, y1 = console[2] + co2.EndInset, console[4] - co2.EndInset
	local z = zFloor + co2.Height
	local out: { Point } = {}
	for i = 1, co2.Nozzles do
		local share = if co2.Nozzles > 1 then (i - 1) / (co2.Nozzles - 1) else 1 / 2
		table.insert(out, { x = x, y = y0 + (y1 - y0) * share, z = z })
	end
	return out
end

function ClubBlastsLayout.nozzleId(prefix: string, i: number): string
	return prefix .. i
end

function ClubBlastsLayout.nozzleIds(prefix: string, co2: Co2): { string }
	local out: { string } = {}
	for i = co2.Nozzles, 1, -1 do
		table.insert(out, ClubBlastsLayout.nozzleId(prefix, i))
	end
	return out
end

function ClubBlastsLayout.confetti(pit: Rect, zTop: number, zFloor: number, confetti: Confetti): Box
	local x0, y0 = pit[1] + confetti.Inset, pit[2] + confetti.Inset
	local x1, y1 = pit[3] - confetti.Inset, pit[4] - confetti.Inset
	local bottom = zTop - confetti.BelowRig
	return {
		x = (x0 + x1) / 2,
		y = (y0 + y1) / 2,
		z = bottom + confetti.Depth / 2,
		sizeX = x1 - x0,
		sizeY = y1 - y0,
		sizeZ = confetti.Depth,
		life = math.max(0, bottom - zFloor) / confetti.Speed[2],
	}
end

return table.freeze(ClubBlastsLayout)
