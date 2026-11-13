--!strict
-- How far behind a seat its furniture reaches, where a server's stand at a table is measured from (LifeStaff.serverWant
-- stands Kit.Npc.ServeGap past it): the back of the whole chair, not of the Seat part alone, since a chair's back legs,
-- stiles and crest rail run back past the cushion that is its Seat; where that stand has no room for a body, the
-- Seat's own back face is tried next (reaches). Pure rules over flat boxes (world X and Z), so the offline tests drive
-- them, and backOf and reaches, the runtime glue, which read the seat's furniture and keep each seat's answer
-- (SeatMemo). Nothing runs at load, so the module loads offline; backOf and reaches alone use the Roblox API, and only
-- when called.
-- State: each seat's reach as backOf found it (kept below), owned by this module, as NpcApproach owns its floor points.
--
--   ServeSpot.Flat, ServeSpot.Box      -- types: a flat vector { x, z }; a part's flat box { x, z, axes }: its centre
--                                      -- and its three half-axes (each local axis times half the part's size along
--                                      -- it), flattened
--   ServeSpot.extent(box, u) -> number -- the box's half-width along flat unit u
--   ServeSpot.reach(seat, back, parts) -> number -- how far behind the seat's centre, along flat unit back, its
--                                      -- furniture reaches: the furthest back face of the parts whose span across the
--                                      -- seat (square to back) overlaps the seat's own, and never less than the seat's
--                                      -- own back face
--   ServeSpot.boxOf(part) -> Box       -- a part's flat box, from its CFrame and Size
--   ServeSpot.backOf(seat) -> number   -- reach for seat, behind its facing (its LookVector, flattened), over the
--                                      -- collidable parts of the Model it stands in (the seat alone when its parent
--                                      -- is no Model); kept per seat while its CFrame and Size hold (SeatMemo)
--   ServeSpot.reaches(seat) -> { number } -- the reaches to stand ServeGap past, in the order to try them: the chair's
--                                      -- back (backOf), then the Seat's own back face (half its depth) where that is
--                                      -- nearer, for a seat whose chair-back stand has no room for a body (a sofa
--                                      -- whose back stands near the glass)
-- Mirror of studio/npc/ServeSpot.luau in the project folder.
local SeatMemo = require("./SeatMemo")

local ServeSpot = {}

export type Flat = { x: number, z: number }
export type Box = { x: number, z: number, axes: { Flat } }

-- the classes backOf reads a seat's furniture by
local CLASS = table.freeze({ Model = "Model", BasePart = "BasePart" })

-- every seat's reach, as found (owner: this module); one answer per seat, kept under one key for SeatMemo's cfg slot
local kept = SeatMemo.new()
local KEEP = table.freeze({})
local KEY = "reach"

local function dot(a: Flat, b: Flat): number
	return a.x * b.x + a.z * b.z
end

function ServeSpot.extent(box: Box, u: Flat): number
	local e = 0
	for _, a in box.axes do
		e += math.abs(dot(a, u))
	end
	return e
end

function ServeSpot.reach(seat: Box, back: Flat, parts: { Box }): number
	local across = { x = -back.z, z = back.x }
	local half = ServeSpot.extent(seat, across)
	local best = ServeSpot.extent(seat, back)
	for _, p in parts do
		local d = { x = p.x - seat.x, z = p.z - seat.z }
		if math.abs(dot(d, across)) < half + ServeSpot.extent(p, across) then
			best = math.max(best, dot(d, back) + ServeSpot.extent(p, back))
		end
	end
	return best
end

function ServeSpot.boxOf(part: BasePart): Box
	local cf, h = part.CFrame, part.Size / 2
	local axes = {}
	for _, a in { cf.RightVector * h.X, cf.UpVector * h.Y, cf.LookVector * h.Z } do
		table.insert(axes, { x = a.X, z = a.Z })
	end
	return { x = cf.Position.X, z = cf.Position.Z, axes = axes }
end

function ServeSpot.backOf(seat: BasePart): number
	local value = SeatMemo.get(kept, seat, KEEP, KEY, function(): number
		local look = seat.CFrame.LookVector
		local len = math.sqrt(look.X * look.X + look.Z * look.Z)
		local box = ServeSpot.boxOf(seat)
		if len <= 0 then
			return seat.Size.Z / 2 -- a seat facing straight up or down has no back to reach along: its own depth
		end
		local parts: { Box } = {}
		local model = seat.Parent
		if model ~= nil and model:IsA(CLASS.Model) then
			for _, d in model:GetDescendants() do
				if d ~= seat and d:IsA(CLASS.BasePart) and (d :: BasePart).CanCollide then
					table.insert(parts, ServeSpot.boxOf(d :: BasePart))
				end
			end
		end
		return ServeSpot.reach(box, { x = -look.X / len, z = -look.Z / len }, parts)
	end)
	return value
end

function ServeSpot.reaches(seat: BasePart): { number }
	local back, own = ServeSpot.backOf(seat), seat.Size.Z / 2
	return if own < back then { back, own } else { back }
end

return table.freeze(ServeSpot)
