--!strict
-- Suspended circulation and floors only. Rooms owns enclosures and cradle
-- rods, Frame the roof pickups. Native locates every member in upper GUST.
local N = require("./DataCentreNative")
local D = require("./DataCentreKitDecks")
local Layout = require("./DataCentreDeckLayout")
local Frame = require("./DataCentreKitFrame")
local Union = require("./DataCentreUnion")
local Rounded = require("./DataCentreRounded")
local S = require("./DataCentreKitSuspension")
local Circulation = require("./Circulation")
local A, P, K = N.Plan, N.P, N.Kit
local L = A.walkwayLevels
local TOP, BASE = L.top, L.lowest
local APRON, SHAFT = K.DataCentre.LocalApron, K.DataCentre.LocalShaft
local METRE = N.MetresPerStud
local WIDTH = A.landing[3] - A.landing[1]
local EDGE = (WIDTH - L.net) / 2
local SHOE_BASE = TOP - D.BoardDepth
local DECOR = table.freeze({ decor = true })
local Decks = {}
type Rect = Layout.Rect
type Edge = Layout.Edge
type Stock = { [string]: BasePart }

-- Batch one direction and finish at a time. Make the stock in local axes
-- close to the origin, keeping the CSG result's own pivot. At the diagonal
-- sill every piece has a different cut, so those batches are single-use.
local function lattice(parent: Instance, stock: Stock, r: Rect, top: number, diagonal: boolean, alongU: boolean)
	local u0, v0, u1, v1 = r[1], r[2], r[3], r[4]
	local lo, hi = if alongU then v0 else u0, if alongU then v1 else u1
	local span = if alongU then u1 - u0 else v1 - v0
	local first = math.ceil((lo + D.Bar / 2) / D.Pitch - 0.5)
	local last = math.floor((hi - D.Bar / 2) / D.Pitch - 0.5)
	local name, finish = if alongU then "Tie" else "Grate", if alongU then P.Stainless else P.Grate
	local depth = if alongU then D.TieDepth else D.BarDepth
	local head = if alongU then top - D.BarDepth else top
	for start = first, last, D.Batch do
		local count = math.min(D.Batch, last - start + 1)
		local cross = (start + 0.5) * D.Pitch
		local key = string.format("%s/%d/%.17g", name, count, span)
		local cached = if diagonal then nil else stock[key]
		local piece: BasePart
		if cached == nil then
			local parts: { BasePart } = {}
			for i = 0, count - 1 do
				local a, b = i * D.Pitch - D.Bar / 2, i * D.Pitch + D.Bar / 2
				local length = span
				if diagonal then
					local trim = if alongU then hi - (cross + b) else cross + a - lo
					length *= trim / (hi - lo)
				end
				local x0, y0 = if alongU then -length else a, if alongU then a else 0
				local x1, y1 = if alongU then 0 else b, if alongU then b else length
				local bar =
					K.box(nil, name, x0 / METRE, y0 / METRE, -depth / METRE, x1 / METRE, y1 / METRE, 0, finish, DECOR)
				bar.CanQuery = false
				table.insert(parts, bar)
			end
			piece = Union.join(parts)
			if not diagonal then
				stock[key] = piece
			end
		else
			piece = cached
		end
		local batch = if diagonal then piece else piece:Clone()
		local origin = if alongU then N.cf(u1, cross, head) else N.cf(cross, v0, head)
		batch.CFrame = origin * piece.CFrame
		batch.Parent = parent
	end
end

-- Weld transverse ribs and their four longitudinal sections as a frame.
-- Split long channels midway between stations, with each end bearing on
-- an outer rib. The narrower raised webs seat the ties on the rib crowns.
local function crossing(parent: Instance, stock: Stock, r: Rect, foot: number)
	local du, dv = r[3] - r[1], r[4] - r[2]
	local longU = du > dv
	local length, breadth = math.max(du, dv), math.min(du, dv)
	local edge = math.min(EDGE, breadth / 2)
	local bays = math.max(1, math.round(length / D.BearerPitch))
	local pitch = (length - D.BearerWidth) / bays
	local low = TOP - D.BearerDrop - D.BearerDepth / 2
	local high = low + D.BearerDepth
	local limit = D.Batch - 6 -- two channels, two seats, two end closures
	for first = 0, bays, limit do
		local last = math.min(first + limit - 1, bays)
		local from = if first == 0 then 0 else (first - 0.5) * pitch + D.BearerWidth / 2
		local to = if last == bays then length else (last + 0.5) * pitch + D.BearerWidth / 2
		local key = string.format("Ribs/%d/%d/%.17g/%.17g", first, last, length, breadth)
		local piece = stock[key]
		if not piece then
			local parts: { BasePart } = {}
			local function member(name: string, u: number, v: number, h: number, x: number, y: number, z: number)
				local p = K.box(
					nil,
					name,
					u / METRE,
					v / METRE,
					(h - BASE) / METRE,
					x / METRE,
					y / METRE,
					(z - BASE) / METRE,
					P.Grate,
					DECOR
				)
				p.CanQuery = false
				table.insert(parts, p)
			end
			for i = first, last do
				local u = i * pitch - from
				member("Ribs", u, 0, low, u + D.BearerWidth, breadth, high)
			end
			for _, v in { 0, breadth - edge } do
				local web = v + (edge - D.SeatWeb) / 2
				member("Channel", 0, v, BASE, to - from, v + edge, low)
				member("SeatWeb", 0, web, high, to - from, web + D.SeatWeb, foot)
			end
			-- End closures carry the same flush insert under the short returns.
			if breadth > 2 * edge + K.Detail.JOINT_TOL * METRE then
				if first == 0 then
					member("Closure", 0, edge, BASE, D.BearerWidth, breadth - edge, low)
				end
				if last == bays then
					member("Closure", to - from - D.BearerWidth, edge, BASE, to - from, breadth - edge, low)
				end
			end
			piece = Union.join(parts)
			stock[key] = piece
		end
		local batch = piece:Clone()
		local origin = if longU then N.cf(r[1] + from, r[2], BASE) else N.cf(r[3], r[2] + from, BASE, 90)
		batch.CFrame = origin * piece.CFrame
		batch.Parent = parent
	end
end

-- Open steel lattice in tower axes. Every bay, including the triangular
-- lobby return, carries flat bearing bars over stainless cross ties. The only
-- continuous surface is the invisible footing, independent of the metalwork.
local function grate(root: Instance, stock: Stock, r: Rect, top: number, diagonal: boolean, walk: boolean?)
	local parent = N.model(root, "Grating")
	local u0, v0, u1, v1 = r[1], r[2], r[3], r[4]
	local du, dv = u1 - u0, v1 - v0
	lattice(parent, stock, r, top, diagonal, true)
	lattice(parent, stock, r, top, diagonal, false)
	local foot = top - D.BarDepth - D.TieDepth
	if walk then
		crossing(parent, stock, r, foot)
		N.box(parent, "Footing", u0, v0, top - D.Bar, u1, v1, top, P.Invisible)
		return
	end
	local radius = EDGE / 2
	local z = foot - radius
	-- Side channels take the ends of the bearing bars back to the rods.
	local base = top - (TOP - BASE)
	for _, x in { u0, u1 - EDGE } do
		local endV = if diagonal then v0 + dv * (x - u0) / du else v1
		if endV > v0 then
			N.box(parent, "Channel", x, v0, base, x + EDGE, endV, foot - EDGE, P.Grate, DECOR)
			-- The stringers sit across the ends of the lower channel.
			-- A narrower raised web seats the rest of the grid between them.
			local inset = if diagonal then EDGE * math.sqrt(1 + (dv / du) ^ 2) else EDGE
			if endV - v0 > inset + EDGE + K.Detail.JOINT_TOL * METRE then
				local web = x + (EDGE - D.SeatWeb) / 2
				N.box(
					parent,
					"SeatWeb",
					web,
					v0 + EDGE,
					foot - EDGE,
					web + D.SeatWeb,
					endV - inset,
					foot,
					P.Stainless,
					DECOR
				)
			end
		end
	end
	if dv > 2 * EDGE then
		N.tube(parent, "Stringer", u0, v0 + radius, z, u1, v0 + radius, z, radius, P.Grate, DECOR)
	else
		N.tube(parent, "Stringer", u0, (v0 + v1) / 2, z, u1, (v0 + v1) / 2, z, radius, P.Grate, DECOR)
	end
	if diagonal then
		N.tube(parent, "Sill", u0, v0, z, u1, v1, z, radius, P.Grate, DECOR)
		local corner = Instance.new("WedgePart")
		corner.Name = "SillFooting"
		corner.Size = Vector3.new(D.Bar, dv, du) / METRE
		-- Wedge back (+Z) at +U, raised toward +V from the straight joint.
		corner.CFrame = N.cf((u0 + u1) / 2, (v0 + v1) / 2, top - D.Bar / 2, 90) * CFrame.Angles(0, 0, -math.pi / 2)
		K.finish(corner, P.Invisible)
		corner.Parent = parent
	else
		if dv > 2 * EDGE then
			N.tube(parent, "Stringer", u0, v1 - radius, z, u1, v1 - radius, z, radius, P.Grate, DECOR)
		end
		N.box(parent, "Footing", u0, v0, top - D.Bar, u1, v1, top, P.Invisible)
	end
end

-- One profile across flat and sloping runs. Each bend lands on a post.
-- Only the invisible backing and shoe carry collision.
local RAIL_HEIGHT = L.handrail - TOP
local function rails(parent: Instance, u: number, v: number, z: number, x: number, y: number, h: number)
	local length = math.sqrt((x - u) ^ 2 + (y - v) ^ 2 + (h - z) ^ 2)
	local bays = math.ceil(length / D.PostPitch)
	for i = 1, bays do
		local t = (i - 0.5) / bays
		local floor = z + t * (h - z)
		N.cylinder(
			parent,
			"Stanchion",
			u + t * (x - u),
			v + t * (y - v),
			floor,
			floor + RAIL_HEIGHT,
			D.LowRail / 2,
			P.Grate,
			DECOR
		)
	end
	for i, level in D.RailLevels do
		local radius = (if i == 1 then D.LowRail else D.Infill) / 2
		N.tube(parent, "Infill", u, v, z + level, x, y, h + level, radius, P.Stainless, DECOR)
	end
	N.tube(parent, "Handrail", u, v, z + RAIL_HEIGHT, x, y, h + RAIL_HEIGHT, EDGE / 2, P.Stainless, DECOR)
end

-- Only the exposed crossing beams have a continuous underside channel.
-- Cafe pans, shaft, landings and bridge returns have their own supports.
local function belongs(e: Edge, rects: { Rect }): boolean
	local i, j = if e.alongU then 1 else 2, if e.alongU then 2 else 1
	local face = if e.inward > 0 then j else j + 2
	for _, r in rects do
		if e.line == r[face] and e.lo >= r[i] and e.hi <= r[i + 2] then
			return true
		end
	end
	return false
end

local function edgeInsert(parent: Instance, e: Edge)
	local center = (e.lo + e.hi) / 2
	local line = e.line + e.inward * EDGE / 2
	local u, v = if e.alongU then center else line, if e.alongU then line else center
	local yaw = if e.alongU then 0 else 90
	local h = BASE - D.EdgeGlass / 2
	local insert = N.boxAt(parent, "EdgeInsert", u, v, h, e.hi - e.lo, D.EdgeInsert, D.EdgeGlass, yaw, P.Glow, DECOR)
	insert.CanQuery = false
end

local function guard(parent: Instance, e: Edge, firstPost: boolean, lastPost: boolean)
	local center = (e.lo + e.hi) / 2
	local line = e.line + e.inward * EDGE / 2
	local u, v = if e.alongU then center else line, if e.alongU then line else center
	local yaw = if e.alongU then 0 else 90
	local length = e.hi - e.lo
	-- Keep the shoe datum through the turns from steel into lounge floors.
	local bottom = SHOE_BASE
	local low, high = TOP + D.Ferrule, L.handrail + EDGE / 2
	N.boxAt(parent, "Shoe", u, v, (bottom + low) / 2, length, EDGE, low - bottom, yaw, P.Grate)
	N.boxAt(parent, "ShoeLip", u, v, low + D.ShoeLip / 2, length, EDGE, D.ShoeLip, yaw, P.Brass, DECOR)
	N.boxAt(parent, "Guard", u, v, (low + high) / 2, length, D.Infill, high - low, yaw, P.Invisible)
	local du, dv = if e.alongU then length / 2 else 0, if e.alongU then 0 else length / 2
	-- Stop lobby tubes on post centres. The straight southern bridge
	-- keeps its full-length rails flush with the landings.
	local v0, v1 = v - dv, v + dv
	local inset = if e.hi == A.room[2] then 0 else EDGE / 2
	if firstPost then
		N.cylinder(parent, "Terminal", u, v0 + EDGE / 2, low + D.ShoeLip, L.handrail, EDGE / 2, P.Grate, DECOR)
		v0 += inset
	end
	if lastPost then
		N.cylinder(parent, "Terminal", u, v1 - EDGE / 2, low + D.ShoeLip, L.handrail, EDGE / 2, P.Grate, DECOR)
		v1 -= inset
	end
	rails(parent, u - du, v0, TOP, u + du, v1, TOP)
end

-- Butt both guard runs against a common post at each turn. For an
-- inside corner the post occupies the return beyond the two edge ends.
local function perimeter(parent: Instance, edges: { Edge })
	for _, e in edges do
		local run = table.clone(e)
		local approach = not e.alongU and (e.hi == A.room[2] or e.lo == A.room[4])
		local firstPost, lastPost = approach, approach
		local strip = if belongs(e, A.walkwayDecks) then table.clone(e) else nil
		for _, other in edges do
			if e.alongU == other.alongU then
				continue
			end
			if e.line ~= other.lo and e.line ~= other.hi then
				continue
			end
			if other.line ~= e.lo and other.line ~= e.hi then
				continue
			end
			if other.line == e.lo then
				firstPost = false
			else
				lastPost = false
			end
			if strip and belongs(other, A.walkwayDecks) then
				-- The U strip runs through the turn, with V butted against it.
				local joint = other.line + other.inward * EDGE / 2
				local extra = if e.alongU then D.EdgeInsert / 2 else -D.EdgeInsert / 2
				if other.line == e.lo then
					strip.lo = joint - extra
				else
					strip.hi = joint + extra
				end
			end
			if e.alongU then
				N.boxAt(
					parent,
					"Corner",
					other.line + other.inward * EDGE / 2,
					e.line + e.inward * EDGE / 2,
					(SHOE_BASE + L.handrail) / 2,
					EDGE,
					EDGE,
					L.handrail - SHOE_BASE,
					0,
					P.Grate
				)
			end
			if other.line == e.lo and other.inward == 1 then
				run.lo += EDGE
			end
			if other.line == e.hi and other.inward == -1 then
				run.hi -= EDGE
			end
		end
		if run.hi > run.lo then
			guard(parent, run, firstPost, lastPost)
		end
		if strip and strip.hi > strip.lo then
			edgeInsert(parent, strip)
		end
	end
end

local function lockNuts(): BasePart
	local parts: { BasePart } = {}
	local half = D.Nut / (2 * METRE)
	for _, z in { -D.Shoulder, D.SpliceLength } do
		local part =
			K.box(nil, "LockNut", -half, -half, z / METRE, half, half, (z + D.Shoulder) / METRE, P.Brass, DECOR)
		part.CanQuery = false
		table.insert(parts, part)
	end
	return Union.join(parts)
end

local function pin(parent: Instance, u: number, v: number, nuts: BasePart)
	local step = L.handrail + D.Ferrule
	N.cylinder(parent, "LowerPin", u, v, BASE, step, D.PinRadius, P.Stainless, DECOR)
	N.cylinder(
		parent,
		"Suspension",
		u,
		v,
		step,
		A.heights.trusses[1] + Frame.PinSeat,
		D.UpperRadius,
		P.Stainless,
		DECOR
	)
	for _, z in { BASE, L.handrail } do
		N.cylinder(parent, "Socket", u, v, z, z + D.Ferrule, EDGE / 2, P.Brass, DECOR)
	end
	-- The wider upper shaft steps out above the top ferrule.
	local foot = L.handrail + D.Ferrule * 2
	local head = foot + D.SpliceLength
	N.boxAt(parent, "Adjuster", u, v, (foot + head) / 2, D.Sleeve, D.Sleeve, D.SpliceLength, 0, P.Grate, DECOR)
	local pair = nuts:Clone()
	pair.CFrame = N.cf(u, v, foot) * nuts.CFrame
	pair.Parent = parent
end

-- Set the rod inside its edge. Cafe corner pins are projected to the
-- nearest corner of the actual pan, including on the rotated cafe plans.
local function suspension(parent: Instance, edges: { Edge }, cafes: { Rect })
	local nuts = lockNuts()
	for _, point in A.walkwayPins do
		local u, v = point[1], point[2]
		if v == SHAFT[2] and u >= SHAFT[1] and u <= SHAFT[3] then
			continue
		end
		for _, r in cafes do
			for _, x in { r[1], r[3] } do
				for _, y in { r[2], r[4] } do
					if math.abs(u - x) < EDGE and math.abs(v - y) < EDGE then
						u = x + (if x == r[1] then EDGE else -EDGE) / 2
						v = y + (if y == r[2] then EDGE else -EDGE) / 2
					end
				end
			end
		end
		for _, e in edges do
			local s, t = if e.alongU then u else v, if e.alongU then v else u
			if s >= e.lo and s <= e.hi and t == e.line then
				if e.alongU then
					v += EDGE / 2 * e.inward
				else
					u += EDGE / 2 * e.inward
				end
			end
		end
		pin(parent, u, v, nuts)
	end
	for _, u in { APRON[1] + EDGE / 2, APRON[3] - EDGE / 2 } do
		pin(parent, u, APRON[4] - EDGE / 2, nuts)
	end
	nuts:Destroy()
end

-- Collection 03 in the upper axes. The crossing steel has continuous
-- lower flanges. The dark web seats into the bed above the bright flange.
local MID = A.gallery_origin[2]
local function joists(parent: Instance)
	local low = TOP - D.JoistFlangeDrop + D.JoistFlangeDepth / 2
	local high = TOP - D.JoistDrop + D.JoistWeb / 2
	for i = 1, D.JoistCount do
		local v = MID + (i - (D.JoistCount + 1) / 2) * D.JoistPitch
		N.boxAt(parent, "JoistWeb", 0, v, (low + high) / 2, D.JoistLength, D.JoistWeb, high - low, 0, P.Grate, DECOR)
		N.boxAt(
			parent,
			"JoistFlange",
			0,
			v,
			TOP - D.JoistFlangeDrop,
			D.JoistLength,
			D.JoistFlange,
			D.JoistFlangeDepth,
			0,
			P.Stainless,
			DECOR
		)
	end
end

-- The primaries bear directly on the hanger shoes. Their cap plates
-- continue past the web, with a bright pair of fasteners at the end ties.
local WEB_BOTTOM = TOP - D.FlangeDrop + D.FlangeDepth / 2
local WEB_TOP = TOP - D.PrimaryDrop + D.PrimaryDepth / 2
local WEB_CENTER = (WEB_BOTTOM + WEB_TOP) / 2
local function girder(parent: Instance, u: number, hangerV: number)
	local edge = u + math.sign(u) * D.PrimaryWidth / 2
	local face = edge + math.sign(u) * D.SplicePlate
	local h = WEB_CENTER
	-- Butt the web to the inner faces of the shafts. The continuous
	-- flange below it spans both shoes and their bearing plates.
	local length = 2 * math.abs(hangerV - MID) - S.ShaftDepth
	N.boxAt(parent, "Primary", u, MID, h, D.PrimaryWidth, length, WEB_TOP - WEB_BOTTOM, 0, P.Grate, DECOR)
	N.boxAt(
		parent,
		"Flange",
		u,
		MID,
		TOP - D.FlangeDrop,
		D.FlangeWidth,
		D.PrimaryLength,
		D.FlangeDepth,
		0,
		P.Stainless,
		DECOR
	)
	N.boxAt(
		parent,
		"SoffitDiffuser",
		u,
		MID,
		TOP - D.StripDrop,
		D.StripWidth,
		D.StripLength,
		D.StripDepth,
		0,
		P.Glow,
		DECOR
	)
	for _, side in { -1, 1 } do
		local v = MID + side * D.CrossOffset
		N.box(
			parent,
			"Gusset",
			edge,
			v - D.Bearing / 2,
			h - D.Bearing / 2,
			face,
			v + D.Bearing / 2,
			h + D.Bearing / 2,
			P.Stainless,
			DECOR
		)
		for _, s in { -1, 1 } do
			local y = v + s * D.Bearing / 4
			N.tube(
				parent,
				"TieBolt",
				face,
				y,
				h,
				face + math.sign(u) * D.SplicePlate,
				y,
				h,
				D.BoltRadius,
				P.Brass,
				DECOR
			)
		end
	end
end

local function underframe(parent: Instance)
	local width = 0
	for i, r in A.hangers do
		local u = (r[1] + r[3]) / 2
		if i <= 2 then
			girder(parent, u, (r[2] + r[4]) / 2)
			width += math.abs(u)
		end
		-- Close the seat between the underside of each primary flange
		-- and the top of the wider shoe supplied by the hanger assembly.
		local h = TOP - D.FlangeDrop - D.FlangeDepth / 2
		N.box(parent, "Saddle", r[1], r[2], A.heights.room[1], r[3], r[4], h, P.Fin, DECOR)
	end
	-- Centre each tie on the primary webs and seat it on its own flange.
	local bottom = TOP - D.CrossFlangeDrop + D.CrossFlangeDepth / 2
	local depth = 2 * (WEB_CENTER - bottom)
	for _, side in { -1, 1 } do
		local v = MID + side * D.CrossOffset
		N.boxAt(parent, "CrossHead", 0, v, WEB_CENTER, width - D.PrimaryWidth, D.CrossWidth, depth, 0, P.Grate, DECOR)
		N.boxAt(
			parent,
			"CrossFlange",
			0,
			v,
			TOP - D.CrossFlangeDrop,
			D.CrossSpan,
			D.CrossFlange,
			D.CrossFlangeDepth,
			0,
			P.Stainless,
			DECOR
		)
	end
	joists(parent)
end

-- Solid footing inside the glazing follows the elliptical corners in bands.
-- The central band carries both portals all the way to the open grate.
local function floorBacking(parent: Instance)
	local r = D.Oak
	local center = (r.width / 2 - r.radius) * S.Stretch
	local outer = r.length / 2
	local bottom = TOP - r.drop
	N.box(parent, "Operations", -center, A.room[2], bottom, center, A.room[4], TOP, P.Invisible)
	for _, side in { -1, 1 } do
		local previous = center
		for i = 1, D.FootCuts do
			local t = math.pi / 2 * i / D.FootCuts
			local u = center + math.sin(t) * r.radius * S.Stretch
			local v = outer - (1 - math.cos(t)) * r.radius
			N.box(parent, "PanFooting", side * previous, MID - v, bottom, side * u, MID + v, TOP, P.Invisible)
			previous = u
		end
		local endV = if side < 0 then A.room[2] else A.room[4]
		local edge = MID + side * outer
		N.box(parent, "PortalJoint", -WIDTH / 2, edge, bottom, WIDTH / 2, endV, TOP, P.Oak, DECOR)
	end
end

-- Sink round joint stock into the porcelain. Its chord at floor level
-- sets the clear joint width, including the gallery's stretch across U.
local function porcelain(parent: Instance)
	for _, j in D.stoneJoints() do
		local gap = j.gap
		local r = (gap * gap / 4 + D.InlayRise ^ 2) / (2 * D.InlayRise)
		local h = TOP + D.InlayRise - r
		local part = N.tube(parent, "StoneJoint", j.u, MID + j.v, h, j.a, MID + j.b, h, r, P.Grate, DECOR)
		part.CanQuery = false
	end
end

-- The three dark slots share the upper face of the metal insert.
local function drains(parent: Instance)
	local top = TOP + D.InlayRise
	for _, side in { -1, 1 } do
		local u = side * D.DrainU
		local function strip(name: string, a: number, b: number, lo: number, hi: number, finish: N.Finish)
			local p = N.box(parent, name, u + a, MID + lo, top - D.Stone.drop, u + b, MID + hi, top, finish, DECOR)
			p.CanQuery = false
		end
		local half, reach, endV = D.DrainWidth / 2, D.SlotLength / 2, D.DrainLength / 2
		local a = -half
		for i = -1, 1 do
			local x = i * D.SlotPitch - D.SlotWidth / 2
			strip("Drain", a, x, -endV, endV, P.Stainless)
			a = x + D.SlotWidth
			strip("AirSlot", x, a, -reach, reach, P.Grate)
			strip("DrainEnd", x, a, -endV, -reach, P.Stainless)
			strip("DrainEnd", x, a, reach, endV, P.Stainless)
		end
		strip("Drain", a, half, -endV, endV, P.Stainless)
	end
end

local function cradle(parent: Instance)
	underframe(parent)
	floorBacking(parent)
	local function layer(name: string, r: typeof(D.Bed), upper: number, finish: N.Finish)
		local slab = Rounded.slab(parent, name, TOP - r.drop, TOP - upper, r.length, r.width, r.radius, finish, DECOR)
		slab.CanQuery = false
	end
	layer("SoffitBed", D.Bed, D.Skirt.drop, P.Charcoal)
	layer("Skirt", D.Skirt, D.Sill.drop, P.Grate)
	layer("Rim", D.Sill, D.Reveal.drop, P.Stainless)
	layer("Reveal", D.Reveal, D.Oak.drop, P.Glow)
	layer("OakLip", D.Oak, D.Stone.drop, P.Oak)
	layer("Stone", D.Stone, 0, P.Stone)
	porcelain(parent)
	drains(parent)
	local name = K.Lifts.Floors[K.Lifts.Narae].en
	local plate = Circulation.sign(
		parent,
		"GalleryMark",
		"y",
		0,
		0,
		1,
		0,
		D.MarkWidth / METRE,
		table.concat(string.split(name, ""), " "),
		D.MarkHeight / METRE,
		{ plate = P.Invisible, color = P.Ceramic }
	)
	plate.CanQuery = false
	plate.CFrame = N.cf((D.Skirt.width * S.Stretch + K.Detail.SIGN_T * METRE) / 2, MID, TOP - D.MarkDrop)
end

-- The core face is the hypotenuse. The hanger slot stays open.
local function bridge(parent: Instance, stock: Stock)
	local points = A.northLanding
	local left, right = points[#points], points[#points - 1]
	local base = A.heights.bridges[1]
	grate(parent, stock, { points[1][1], points[1][2], points[2][1], points[3][2] }, TOP, false)
	grate(parent, stock, { points[5][1], points[5][2], points[6][1], points[4][2] }, TOP, false)
	grate(parent, stock, { left[1], points[3][2], right[1], left[2] }, TOP, false)
	grate(parent, stock, { left[1], left[2], right[1], right[2] }, TOP, true)
	for _, p in { left, right } do
		local inward = if p == left then 1 else -1
		local x = p[1] + inward * D.Bearing / 2
		N.boxAt(
			parent,
			"BridgeSeat",
			x,
			points[1][2] + D.Bearing / 2,
			(base + BASE) / 2,
			D.Bearing,
			D.Bearing,
			BASE - base,
			0,
			P.Grate,
			DECOR
		)
	end
	perimeter(parent, Layout.lobbyEdges(points))
end

-- Ribbed tread with a passive diffuser below the stainless nosing.
local function tread(parent: Instance, x: number, v: number, h: number, going: number, step: number, width: number)
	local depth = math.min(step, h)
	local sign = math.sign(going)
	local front = x + going / 2
	local lip = front - sign * D.Nosing
	local inset = front + sign * D.TreadInsert / 2
	local insert = N.boxAt(
		parent,
		"StepInsert",
		inset,
		v,
		h - D.TreadGlass / 2,
		D.TreadInsert,
		D.TreadWidth,
		D.TreadGlass,
		0,
		P.Glow,
		DECOR
	)
	insert.CanQuery = false
	N.boxAt(parent, "Tread", x, v, h - depth / 2, math.abs(going), width, depth, 0, P.Grate, DECOR)
	N.boxAt(parent, "Nosing", (front + lip) / 2, v, h + D.Tie / 2, D.Nosing, width, D.Tie, 0, P.Stainless, DECOR)
	for i = 1, D.RibCount do
		local rib = lip - sign * i * D.Nosing
		N.boxAt(parent, "Grip", rib, v, h + D.Rib / 2, D.Rib, width - 2 * D.Bearing, D.Rib, 0, P.Charcoal, DECOR)
	end
	for _, side in { -1, 1 } do
		local y = v + side * (width / 2 - D.Ferrule)
		N.boxAt(
			parent,
			"NosingTab",
			front + sign * (D.TreadInsert + D.Rib / 2),
			y,
			h - D.Tie / 2,
			D.Rib,
			D.Ferrule,
			D.Tie,
			0,
			P.Brass,
			DECOR
		)
	end
end

local function flight(parent: Instance, f: Layout.Flight)
	local run, rise = f.finish - f.start, f.top - f.bottom
	local length = math.sqrt(run * run + rise * rise)
	local width = A.stairs[4] - A.stairs[2]
	local v = (A.stairs[2] + A.stairs[4]) / 2
	local slope = CFrame.Angles(0, 0, -math.atan(rise / run))
	-- One ramp per flight through the nosings. Feet never hit a riser lip.
	local step = rise / f.steps
	local going = run / f.steps
	local center = (f.start + f.finish) / 2
	local height = (f.top + f.bottom - D.Nosing) / 2
	local ramp = N.boxAt(parent, "Slope", center, v, height, length, width, D.Nosing, 0, P.Invisible)
	ramp.CFrame = N.cf(center, v, height) * slope
	for i = 1, f.steps do
		local h = f.top - (i - 0.5) * step
		local x = f.start + (i - 0.5) * going
		tread(parent, x, v, h, going, step, width - 2 * EDGE)
	end
	for _, y in { A.stairs[2] + EDGE / 2, A.stairs[4] - EDGE / 2 } do
		N.tube(parent, "Waist", f.start, y, f.top - step, f.finish, y, f.bottom - step, EDGE / 2, P.Grate, DECOR)
	end
end

-- The newel closes the return at the promenade. Stop the backing on a
-- vertical face at both ends so that the rest meets the two slopes flush.
local function stairGuard(parent: Instance, upper: Layout.Flight, lower: Layout.Flight, v: number)
	local dir = math.sign(upper.finish - upper.start)
	local s = A.stairs
	local edge = if v < s[2] + EDGE then s[2] else s[4]
	local outer = edge
	for _, r in A.walkwayDecks do
		if r[4] == edge and r[3] == A.landing[3] then
			outer = r[2]
		end
	end
	local path = Layout.guardPath(upper, lower, D.Newel)
	for _, joint in path do
		local level = joint[2] + RAIL_HEIGHT - EDGE / 2 - D.Ferrule
		N.cylinder(parent, "BendPost", joint[1], v, joint[2], level, EDGE / 2, P.Grate, DECOR)
		N.cylinder(parent, "BendBand", joint[1], v, level, level + D.Shoulder, EDGE / 2, P.Brass, DECOR)
		N.cylinder(
			parent,
			"BendHead",
			joint[1],
			v,
			level + D.Shoulder,
			joint[2] + RAIL_HEIGHT,
			EDGE / 2,
			P.Grate,
			DECOR
		)
	end
	N.box(
		parent,
		"LandingPost",
		upper.start,
		outer,
		path[1][2] - D.Plate,
		upper.start + dir * D.Newel,
		v + math.sign(v - edge) * EDGE / 2,
		L.handrail,
		P.Stainless
	)

	local plumb = { abut = 0, across = K.Joint.UP }
	local ends = { start = plumb, finish = plumb }
	for i, p in path do
		if i == 1 then
			continue
		end
		local prev = path[i - 1]
		local slope = (p[2] - prev[2]) / (p[1] - prev[1])
		local cosine = 1 / math.sqrt(1 + slope * slope)
		local x, y = N.xyz(p[1], v, 0)
		local x1, y1 = N.xyz(prev[1], v, 0)
		rails(parent, prev[1], v, prev[2], p[1], v, p[2])
		-- A graphite lower grip keeps the pale rail legible against the
		-- stainless shuttle and terminates at the band on each bend post.
		local grip = RAIL_HEIGHT - EDGE / 2 - D.Ferrule + D.Shoulder / 2
		N.tube(parent, "GripShadow", prev[1], v, prev[2] + grip, p[1], v, p[2] + grip, D.LowRail / 2, P.Charcoal, DECOR)
		local high = RAIL_HEIGHT + EDGE / 2
		local backing = { { N.xyz(prev[1], v, prev[2] + high / 2) }, { N.xyz(p[1], v, p[2] + high / 2) } }
		K.run(
			parent,
			"StairGuard",
			backing,
			{ across = high * cosine / METRE, depth = D.Infill / METRE, normal = { y1 - y, x - x1, 0 } },
			P.Invisible,
			ends
		)
	end
end

local function stairs(parent: Instance, stock: Stock)
	local s = A.stairs
	local flights = Layout.flights(A.landing, s, TOP, K.Plan.STAIR_RISER * METRE, K.Plan.CLEAR_AISLE * METRE)
	for i, f in flights do
		flight(parent, f)
		if i % 2 == 0 then
			local x0, x1 = flights[i - 1].finish, f.start
			local lo, hi = math.min(x0, x1), math.max(x0, x1)
			grate(parent, stock, { lo, s[2], hi, s[4] }, f.top, false)
			for _, v in { s[2] + D.Bearing / 2, s[4] - D.Bearing / 2 } do
				local center = (lo + hi) / 2
				local head = f.top - D.BarDepth - D.TieDepth - EDGE
				local shoulder = head - D.Ferrule
				N.boxAt(
					parent,
					"Newel",
					center,
					v,
					(D.Ferrule + shoulder) / 2,
					D.Bearing,
					D.Bearing,
					shoulder - D.Ferrule,
					0,
					P.Grate
				)
				N.boxAt(
					parent,
					"RestBearing",
					center,
					v,
					head - D.Ferrule / 2,
					D.Bearing * 2,
					D.Bearing,
					D.Ferrule,
					0,
					P.Stainless,
					DECOR
				)
				N.boxAt(
					parent,
					"NewelFoot",
					center,
					v,
					D.Ferrule / 2,
					D.Bearing + 2 * D.SplicePlate,
					D.Bearing,
					D.Ferrule,
					0,
					P.Brass,
					DECOR
				)
			end
			for _, v in { s[2] + EDGE / 2, s[4] - EDGE / 2 } do
				stairGuard(parent, flights[i - 1], f, v)
			end
		end
	end
end

-- Make four small fields in lounge axes. Keep every plank whole through
-- the stagger. Only boards of one oak tone share a union.
local function oakBoards(width: number, depth: number): { BasePart }
	local pitch = depth / D.OakRows
	local half, joint = width / 2, D.BoardGap / 2
	local groups: { [number]: { BasePart } } = {}
	local templates: { BasePart } = {}
	for row = 0, D.OakRows - 1 do
		local y = row * pitch
		local start = -half
		local cut = start + D.Board * (1 + row % D.Stagger) / D.Stagger
		while start < half do
			local stop = math.min(half, cut)
			local tone = (row * D.OakStride + math.round(start * D.OakSample)) % D.OakTones
			local field = (if row >= D.OakRows / 2 then 2 else 0) + (if start + stop >= 0 then 1 else 0)
			local key = field * D.OakTones + tone
			local group = groups[key] or {}
			groups[key] = group
			local step = (tone - (D.OakTones - 1) / 2) * K.Detail.TILE_TONE
			local board = K.box(
				nil,
				"OakBoard",
				(start + joint) / METRE,
				(y + joint) / METRE,
				-D.BoardDepth / METRE,
				(stop - joint) / METRE,
				(y + pitch - joint) / METRE,
				0,
				P.Oak,
				{ decor = true, color = K.tone(P.Oak[2], step) }
			)
			board.CanQuery = false
			table.insert(group, board)
			if #group == D.Batch then
				table.insert(templates, Union.join(group))
				groups[key] = {}
			end
			start, cut = stop, cut + D.Board
		end
	end
	for _, group in groups do
		if #group > 0 then
			table.insert(templates, Union.join(group))
		end
	end
	return templates
end

-- The continuous structural floor carries walking collision. The exposed
-- steel and the oak finish above it follow the cafe's own plate axes.
local function loungeFloor(parent: Instance, r: Rect, i: number, floors: { [string]: { BasePart } })
	local cafe = A.cafes[i]
	local du, dv = r[3] - r[1], r[4] - r[2]
	local side = math.abs(cafe.yaw) == 90
	local width, depth = if side then dv else du, if side then du else dv
	local key = string.format("%.17g/%.17g", width, depth)
	local templates = floors[key]
	if not templates then
		templates = oakBoards(width, depth)
		floors[key] = templates
	end
	local pan = N.model(parent, "Pan" .. i)
	N.box(pan, "Floor", r[1], r[2], BASE, r[3], r[4], TOP, P.Invisible)
	local steel = N.box(pan, "FloorBed", r[1], r[2], BASE, r[3], r[4], TOP - D.BoardDepth, P.Grate, DECOR)
	steel.CanQuery = false
	local origin = N.cf(cafe.anchor[1], cafe.anchor[2], TOP, cafe.yaw)
	for _, template in templates do
		local piece = template:Clone()
		piece.CFrame = origin * template.CFrame
		piece.Parent = pan
	end
end

function Decks.build(parent: Instance)
	local stock: Stock = {}
	local floors: { [string]: { BasePart } } = {}
	local decks: { Rect } = table.clone(A.walkwayDecks)
	local cafes: { Rect } = {}
	for i, r in decks do
		grate(N.model(parent, "Walk" .. i), stock, r, TOP, false, true)
	end
	for i, cafe in A.cafes do
		local r = Layout.bounds(cafe.footprint)
		table.insert(cafes, r)
		table.insert(decks, r)
		loungeFloor(parent, r, i, floors)
	end
	for _, templates in floors do
		for _, template in templates do
			template:Destroy()
		end
	end
	for _, r in { APRON, A.bridges[2] } do
		table.insert(decks, r)
		grate(parent, stock, r, TOP, false)
	end
	-- Frame owns the glazed window guard. Subtract its actual opening
	-- from the steel perimeter, including the offset west outlook.
	local reserved: { Rect } = { A.landing, A.room, SHAFT }
	for i, w in A.windows do
		local span = Layout.bounds(w.opening)
		local anchor = A.cafes[i].anchor
		local axis = if span[3] - span[1] > span[4] - span[2] then 2 else 1
		span[axis], span[axis + 2] = anchor[axis], anchor[axis]
		table.insert(reserved, span)
	end
	local edges = Layout.edges(decks, reserved)
	local edgeModel = N.model(parent, "Perimeter")
	perimeter(edgeModel, edges)
	suspension(N.model(parent, "Hangers"), edges, cafes)
	grate(parent, stock, A.landing, TOP, false)
	stairs(N.model(parent, "Stairs"), stock)
	bridge(N.model(parent, "LobbyBridge"), stock)
	for _, template in stock do
		template:Destroy()
	end
	cradle(N.model(parent, "Cradle"))
	K.structural(parent)
end

return table.freeze(Decks)
