--!strict
-- The VIP dance inlay's tile numbers from where the tiles are (brief 41 answer 27). Pure Luau, no Roblox API: the
-- caller passes the Plan values and a tile's position in the plate's terms (its world position taken into the plate
-- through the building frame: BuildingFrame.toPlate with Kit.Building).
--   InlayTiles.index(plan, x, y) -> number?
--     the Build's number for the tile whose centre is at plan (x, y): Club.vipDanceFloor makes Plan.VIP_DANCE_TILES'
--     grid of Plan.VIP_DANCE_TILE cells over Plan.CLUB_VIP_DANCE, plan x (its columns) outside and plan y (its rows)
--     inside, so the tile in column i and row j (from 0, from the rect's low corner) is number i * rows + j + 1, the
--     order EclipseRoom's inlay domain samples and RaveBus.vip lists. nil for a point outside the grid.
-- Test: studio/club/tests/inlaytiles.luau. ModuleScript at ReplicatedStorage.DalbitClub.InlayTiles. Mirror of
-- studio/club/client/InlayTiles.luau in the project folder.

-- the Plan values the grid reads
export type PlanInput = {
	CLUB_VIP_DANCE: { number },
	VIP_DANCE_TILE: number,
	VIP_DANCE_TILES: { number },
}

local InlayTiles = {}

function InlayTiles.index(plan: PlanInput, x: number, y: number): number?
	local rect, cell, tiles = plan.CLUB_VIP_DANCE, plan.VIP_DANCE_TILE, plan.VIP_DANCE_TILES
	local column = math.floor((x - rect[1]) / cell)
	local row = math.floor((y - rect[2]) / cell)
	if column < 0 or column >= tiles[1] or row < 0 or row >= tiles[2] then
		return nil
	end
	return column * tiles[2] + row + 1
end

return table.freeze(InlayTiles)
