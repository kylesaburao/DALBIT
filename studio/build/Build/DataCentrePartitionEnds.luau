--!strict
-- The outermost racks span the partition line. Keep every bay whole.
-- Return each lower panel to the nearest cabinet joint, bridge over the
-- distribution rails and seat the straight upper screen against the liner.
local N = require("./DataCentreNative")
local L = require("./DataCentrePartitionLayout")
local W = require("./DataCentrePartitionWallLayout")
local F = require("./DataCentreKitFrame")
local R = require("./DataCentreKitRacks")
local A, P, K = N.Plan, N.P, N.Kit
local IRON = K.Room.Finish.Fixing
local TOP = A.heights.rows[2]
local SET = K.Detail.COPLANAR_SET * N.MetresPerStud
local BOTH = table.freeze({ -1, 1 })
local DETAIL = table.freeze({ decor = true, CastShadow = false })

-- Stations increase outwards at both ends.
type End = { parent: Model, side: number, line: number, seam: number, wall: number }
local function plate(e: End, name: string, u: number, x: number, r: L.Cut, finish: N.Finish, trim: boolean?)
	local p =
		N.box(e.parent, name, u, e.side * r.lo, r.bottom, x, e.side * r.hi, r.top, finish, if trim then DETAIL else nil)
	if trim then
		p.CanQuery = false
	end
end

-- Folded skins butt against the vertical ribs and the edges of each bronze belt.
local function panel(e: End, axis: number, r: L.Cut)
	plate(e, "Web", axis - W.Back, axis + W.Back, r, P.Black)
	local count = math.ceil((r.hi - r.lo) / W.Pitch)
	local pitch = (r.hi - r.lo) / count
	local courses = { 0, W.Kick, TOP, W.Louvre, W.Belt, W.Panel, W.Crown, L.Top }
	for _, side in BOTH do
		local back = axis + side * W.Back
		for i = 2, #courses do
			local a, b = math.max(r.bottom, courses[i - 1]), math.min(r.top, courses[i])
			if a == W.Belt or a == W.Crown then
				a += W.Line / 2
			end
			if b == W.Belt or b == W.Crown then
				b -= W.Line / 2
			end
			if b - a < W.Minimum then
				continue
			end
			if a == 0 or b == L.Top then
				plate(e, "Fold", back, axis + side * L.HalfDepth, W.rect(r.lo, r.hi, a, b), P.Grate, true)
			else
				local x = r.lo
				for j = 1, count do
					local y = if j == count then r.hi else r.lo + j * pitch - W.Joint / 2
					local leaf = W.rect(x, y, a, b)
					plate(e, "Leaf", back, axis + side * W.Face, leaf, if a == W.Louvre then P.Grate else IRON, true)
					if j < count then
						x = y + W.Joint
						plate(e, "Rib", back, axis + side * L.HalfDepth, W.rect(y, x, a, b), P.Grate, true)
					end
				end
			end
		end
		if r.top == L.Top then
			for _, z in { W.Belt, W.Crown } do
				local belt = W.rect(r.lo, r.hi, z - W.Line / 2, z + W.Line / 2)
				plate(e, "Bead", back, axis + side * L.HalfDepth, belt, P.Brass, true)
			end
		end
	end
end

-- Stop at each exposed transom. The acoustic blades terminate the recessed
-- return between skirt and header, with the lower steel bearing on the skirt.
local function liner(e: End, stop: number)
	local function seat(bottom: number, top: number, inset: number)
		local axis = if bottom >= L.Soffit then e.line else e.seam
		plate(e, "Seat", axis - W.Back, axis + W.Back, W.rect(stop, e.wall - inset, bottom, top), P.Grate)
	end
	local rail = F.TransomInset + F.TransomDepth / 2
	local low, middle, head = F.Transoms[1], F.Transoms[2], F.Transoms[3]
	seat(0, low[1], 0)
	seat(low[1], low[2], rail)
	seat(low[2], TOP, 0)
	seat(L.Soffit, middle[1], 0)
	seat(middle[1], middle[2], rail)
	seat(middle[2], F.SkirtTop, 0)
	seat(F.SkirtTop, F.SkirtTop + F.BaffleHeight, F.BladeInset + SET + F.BladeDepth / 2)
	seat(F.SkirtTop + F.BaffleHeight, head[1], 0)
	seat(head[1], head[2], rail)
	seat(head[2], L.Top, 0)
end

-- Offset the flashing a quarter-bay from the seam to miss the two-bay
-- hanger and roof breakouts. Slot the continuous carriers through it.
local function flashing(e: End, mid: number, x: number)
	local half = W.Line / 2
	local cuts: { L.Cut } = {}
	local function slot(lo: number, hi: number, a: number, b: number)
		local u, v = mid + e.side * lo, mid + e.side * hi
		table.insert(cuts, W.rect(math.min(u, v), math.max(u, v), a, b))
	end
	for _, side in BOTH do
		local y = side * R.Shoulder
		local reach = R.Rail / 2 + R.TracerWidth
		slot(y - reach, y + reach, TOP - R.Rail, TOP)
	end
	slot(R.MaintenanceV - R.End.Tongue, R.Depth / 2, R.MaintenanceH - R.Plate / 2, TOP)
	slot(R.Tray - R.Crown - W.Line, R.Depth / 2, R.LadderHeight - W.Line, R.LadderHeight + R.Rail)
	local extent = W.rect(mid - R.Depth / 2, mid + R.Depth / 2, R.Height, TOP)
	for _, piece in W.outside(extent, cuts) do
		plate(e, "Flashing", x - half, x + half, piece, P.Grate)
	end
	for _, side in BOTH do
		local y = mid + side * R.Depth / 2
		local start, stop = y, y + side * W.BottomRail
		local cap = W.rect(math.min(start, stop), math.max(start, stop), R.Height, TOP)
		plate(e, "Cheek", x - half, e.seam - W.Face, cap, IRON)
		-- Narrow gaskets clear the hinge barrels and cooling loop.
		local front = side == e.side
		local face = if front then R.Mains[2].y + R.End.Jacket else -R.Rear.Back
		local edge = mid + side * face
		local seal = W.rect(math.min(y, edge), math.max(y, edge), 0, R.Height)
		plate(e, "Seal", e.seam - half, e.seam + half, seal, P.Black)
	end
end

local function terminal(parent: Model, run: L.Run, side: number)
	local last = if side > 0 then run.hi else -run.lo
	local start = if side > 0 then W.NorthReturn else -W.SouthReturn
	local wall = if side > 0 then A.perimeter[5][2] else -A.perimeter[1][2]
	local stop = wall - W.Post
	for i, r in A.rows do
		if run.line <= r[1] or run.line >= r[3] or math.min(side * r[2], side * r[4]) < last then
			continue
		end
		local row = R.run(r, A.counts[i])
		local seam = row.start + math.round((run.line - row.start) / R.Pitch) * R.Pitch
		local mid = side * row.middle
		local e = { parent = parent, side = side, line = run.line, seam = seam, wall = wall }
		local turn = start + W.BottomRail
		plate(e, "Return", seam - L.HalfDepth, run.line + L.HalfDepth, W.rect(start, turn, 0, TOP), IRON)
		panel(e, seam, W.rect(turn, mid - R.Depth / 2, 0, TOP))
		panel(e, seam, W.rect(mid + R.Depth / 2, stop, 0, TOP))
		local flash = seam - R.Pitch / 4
		flashing(e, mid, flash)
		-- A continuous stepped saddle carries the offset upper standard.
		plate(e, "Saddle", flash - W.Line / 2, run.line + W.Shoe / 2, W.rect(start, wall, TOP, L.Soffit), P.Grate)
		panel(e, run.line, W.rect(last, stop, L.Soffit, L.Top))
		liner(e, stop)
		return
	end
	error("Missing outer rack crossing for " .. run.name)
end

local function build(parent: Instance)
	local model = N.model(parent, "Ends")
	for _, run in L.runs do
		if not run.alongU then
			terminal(model, run, math.sign(run.lo))
		end
	end
	K.structural(model)
end

return table.freeze({ build = build })
