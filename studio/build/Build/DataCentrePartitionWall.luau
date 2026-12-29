--!strict
-- Edit-only folded skins and transfer steel. Station and signed face share
-- the portal frame. Only the plain opaque parts carry collision and shadows.
local N = require("./DataCentreNative")
local L = require("./DataCentrePartitionLayout")
local W = require("./DataCentrePartitionWallLayout")
local F = require("./DataCentreKitFrame")
local Union = require("./DataCentreUnion")
local K, P, SCALE = N.Kit, N.P, N.MetresPerStud
local IRON = K.Room.Finish.Fixing
local DETAIL = table.freeze({ decor = true, CastShadow = false })
local BOTH = table.freeze({ -1, 1 })
local SET = K.Detail.COPLANAR_SET * SCALE
local rect = W.rect
type Cut = L.Cut
type Stock = { [string]: BasePart }
type Site = { parent: Instance, run: L.Run, stock: Stock, bounds: Cut, cuts: { Cut } }

local function part(site: Site, name: string, r: Cut, d0: number, d1: number, finish: N.Finish, solid: boolean?)
	local u, v = L.uv(site.run, r.lo, d0)
	local a, b = L.uv(site.run, r.hi, d1)
	local p = N.box(site.parent, name, u, v, r.bottom, a, b, r.top, finish, if solid then nil else DETAIL)
	if not solid then
		p.CanQuery = false
	end
end

-- Pair the two faces of each removable cassette on one die. Only the
-- flat dimensions change along the run. Face spacing, gauge and the
-- exposed dark backing between the folds stay constant.
local function cassette(
	site: Site,
	name: string,
	r: Cut,
	inner: number,
	outer: number,
	finish: N.Finish,
	shift: number?
)
	local key = string.format("%s/%.6f/%.6f/%s", name, inner, outer, tostring(finish[2]))
	local die = site.stock[key]
	if not die then
		local pair: { BasePart } = {}
		for _, side in BOTH do
			local p = K.boxAt(
				nil,
				name,
				0,
				side * (inner + outer) / (2 * SCALE),
				0,
				W.Pitch / SCALE,
				(outer - inner) / SCALE,
				W.Pitch / SCALE,
				0,
				finish,
				DETAIL
			)
			p.CanQuery = false
			table.insert(pair, p)
		end
		die = Union.join(pair)
		site.stock[key] = die
	end
	local u, v = L.uv(site.run, (r.lo + r.hi) / 2, shift or 0)
	local piece = die:Clone()
	piece.Size = Vector3.new(r.hi - r.lo, r.top - r.bottom, 2 * outer) / SCALE
	-- The union may keep the first sheet as its pivot. Both sheets are
	-- centred in the resized axes, so retain the native depth offset.
	piece.CFrame = N.cf(u, v, (r.top + r.bottom) / 2, if site.run.alongU then 0 else 90) * die.CFrame
	piece.Parent = site.parent
end

-- One detached same-finish die per panel width, shared by both faces.
-- Keep the first operand's frame, including a union's shifted pivot.
local function press(site: Site, r: Cut, reeded: boolean)
	local w, h = r.hi - r.lo, r.top - r.bottom
	local name = if reeded then "Reeds" else "Louvres"
	local count = if reeded then W.Reeds else W.BladeCount
	local pitch = if reeded then W.Spacing else h / count
	local dx = if reeded then W.Reed else w - 2 * W.BladeEnd
	local dh = if reeded then h - 2 * W.ReedEnd else W.Blade
	local depth = if reeded then W.Emboss else W.BladeDepth
	if dx < W.Minimum or dh < W.Minimum or (if reeded then w < count * pitch else pitch < dh) then
		return -- cut panel only has room for the folded surround
	end
	local key = string.format("%s/%.6f/%.6f", name, w, h)
	local die = site.stock[key]
	if not die then
		local parts: { BasePart } = {}
		for i = 1, count do
			local shift = (i - (count + 1) / 2) * pitch
			local x, z = if reeded then shift else 0, if reeded then 0 else shift
			local bar = K.boxAt(
				nil,
				name,
				x / SCALE,
				0,
				z / SCALE,
				dx / SCALE,
				depth / SCALE,
				dh / SCALE,
				0,
				if reeded then P.Grate else P.Black,
				DETAIL
			)
			bar.CanQuery = false
			table.insert(parts, bar)
		end
		die = Union.join(parts)
		site.stock[key] = die
	end
	for _, face in BOTH do
		local u, v = L.uv(site.run, (r.lo + r.hi) / 2, face * (W.Face + depth / 2))
		local p = die:Clone()
		p.CFrame = N.cf(u, v, (r.bottom + r.top) / 2, if site.run.alongU then 0 else 90) * die.CFrame
		p.Parent = site.parent
	end
end

-- The pilaster seats directly on the core in a reserved strip. Keep
-- a shadow reveal on each edge of the removable steel cover.
local function panel(site: Site, r: Cut, bottom: number, feature: boolean)
	local dx = math.min(W.Joint, r.hi - r.lo - W.Minimum) / 2
	local dz = math.min(W.Reveal, r.top - r.bottom - W.Minimum) / 2
	local cover = rect(r.lo + dx, r.hi - dx, r.bottom + dz, r.top - dz)
	if dx <= 0 or dz <= 0 then
		return -- the cut falls entirely within the reveal
	end
	local iron = bottom == W.Kick or bottom == W.Panel
	cassette(site, "Panel", cover, W.Back, W.Face, if iron then IRON else P.Grate)
	if bottom == W.Louvre or (bottom == W.Panel and feature) then
		press(site, cover, bottom == W.Panel)
	end
end

local COURSES = table.freeze({ 0, W.Kick, W.Louvre, W.Belt, W.Panel, W.Crown, L.Top })
local function leaf(site: Site, lo: number, hi: number, feature: boolean, cuts: { Cut })
	if feature then
		local x = lo + W.Stile / 2
		local bar = rect(lo, lo + W.Stile, math.max(site.bounds.bottom, W.Kick), L.Top)
		for _, piece in W.outside(bar, cuts) do
			cassette(site, "Pilaster", piece, W.Back, W.Cap, P.Grate)
			if
				piece.lo <= x - W.Bead / 2
				and piece.hi >= x + W.Bead / 2
				and piece.top - piece.bottom > 2 * W.Reveal + W.Minimum
			then
				local bead = rect(x - W.Bead / 2, x + W.Bead / 2, piece.bottom + W.Reveal, piece.top - W.Reveal)
				cassette(site, "Bead", bead, W.Cap, W.Cap + W.Line, P.Brass)
			end
		end
		lo += W.Stile
	end
	for i = 1, #COURSES - 1 do
		local base, top = COURSES[i], COURSES[i + 1]
		if top <= math.max(site.bounds.bottom, W.Kick) then
			continue
		end
		local bay = rect(lo, hi, math.max(base, site.bounds.bottom), top)
		for _, piece in W.outside(bay, cuts) do
			panel(site, piece, base, feature)
		end
	end
end

-- Bronze markers, shoe, passive diffuser and folded cap from Hall.blend.
-- The section table carries centre height, total thickness and rise.
type Band = { z: number, thickness: number, rise: number, finish: N.Finish }
local BANDS: { Band } = table.freeze({
	{ z = 4.67, thickness = 0.28, rise = 0.075, finish = P.Brass },
	{ z = N.Plan.walkwayLevels.top - 0.048, thickness = 0.29, rise = 0.096, finish = P.Grate },
	{ z = L.Top - L.Drive + 0.031, thickness = 0.30, rise = 0.062, finish = P.Brass },
	{ z = 7.821, thickness = 0.306, rise = 0.018, finish = P.Glow },
	{ z = 7.95, thickness = 0.31, rise = 0.10, finish = P.Grate },
})
local function skins(site: Site)
	local bounds = site.bounds
	local cuts = table.clone(site.cuts)
	local function band(bottom: number, top: number, depth: number, finish: N.Finish)
		local strip = rect(bounds.lo, bounds.hi, bottom, top)
		for _, piece in W.outside(strip, site.cuts) do
			cassette(site, "Belt", piece, W.Back, depth, finish)
		end
		table.insert(cuts, strip)
	end
	for _, row in BANDS do
		local z, rise = row.z, row.rise
		if z > bounds.bottom then
			band(z - rise / 2, z + rise / 2, row.thickness / 2, row.finish)
		end
	end
	if site.run.alongU then
		band(bounds.bottom, bounds.bottom + W.BottomRail, L.HalfDepth, P.Grate)
	else
		band(0, W.Kick, L.HalfDepth, P.Grate)
	end
	local count = math.ceil((bounds.hi - bounds.lo) / W.Pitch)
	local pitch = (bounds.hi - bounds.lo) / count
	for i = 0, count - 1 do
		leaf(site, bounds.lo + i * pitch, bounds.lo + (i + 1) * pitch, i % W.Stride == 0, cuts)
	end
end

-- Standards land on the machine floor or the stepped rail over the rack skins.
local function post(site: Site, side: number)
	local e = if side < 0 then site.bounds.lo else site.bounds.hi
	local x = e - side * W.Post / 2
	local function span(center: number, bottom: number, top: number): Cut
		return rect(center - W.Post / 2, center + W.Post / 2, bottom, top)
	end
	local function upright(center: number, start: number, stop: number)
		local base = span(center, start, start + W.Foot)
		part(site, "Plinth", base, -W.Shoe / 2, W.Shoe / 2, P.Grate, true)
		for _, piece in W.outside(span(center, base.top, stop), site.cuts) do
			part(site, "Standard", piece, -W.Edge / 2, W.Edge / 2, IRON, true)
		end
	end
	if not site.run.alongU and math.sign(e) == side then
		local edge = if side < 0 then W.SouthReturn else W.NorthReturn
		local center = edge - side * W.Post / 2
		upright(center, 0, L.Soffit)
		table.insert(site.cuts, span(center, 0, L.Soffit))
		upright(x, L.Soffit, L.Top)
	elseif not site.run.alongU and side < 0 then
		-- The north standard lands on the N02 drive cap.
		upright(x, L.Soffit, L.Top)
	else
		upright(x, site.bounds.bottom, L.Top)
	end
	local band = span(x, W.BandHeight - W.BandRise / 2, W.BandHeight + W.BandRise / 2)
	local line = rect(x - W.Reed, x + W.Reed, W.MarkerHeight - W.MarkerRise / 2, W.MarkerHeight + W.MarkerRise / 2)
	for _, face in BOTH do
		for _, piece in W.outside(band, site.cuts) do
			part(site, "PostBand", piece, face * W.Edge / 2, face * W.Shoe / 2, P.Brass)
		end
		for _, piece in W.outside(line, site.cuts) do
			part(site, "Marker", piece, face * W.Edge / 2, face * (W.Edge / 2 + W.BladeDepth), P.Glow)
		end
	end
end

-- Two steel pins between each pair of shouldered sockets.
local function hanger(site: Site, x: number)
	local function joint(name: string, w: number, d: number, bottom: number, h: number, finish: N.Finish)
		part(site, name, rect(x - w / 2, x + w / 2, bottom, bottom + h), -d / 2, d / 2, finish)
	end
	local upper = W.Bottom - W.Collar
	joint("HangerSeat", W.Saddle, W.SaddleDepth, upper, W.Collar, P.Grate)
	joint("Cramp", W.CollarWidth, W.CollarDepth, upper - W.Collar, W.Collar, P.Brass)
	joint("Cramp", W.CollarWidth, W.CollarDepth, L.Top, W.Collar, P.Brass)
	local drop = rect(x - W.DropWidth / 2, x + W.DropWidth / 2, L.Top + W.Collar, upper - W.Collar)
	for _, face in BOTH do
		local y = face * W.DropOffset
		part(site, "TieRod", drop, y - W.DropDepth / 2, y + W.DropDepth / 2, IRON)
	end
end

local function transfer(site: Site, services: { Cut })
	local bounds = site.bounds
	local bottom, top = W.Bottom, W.Top
	local holes = {}
	for _, service in services do
		table.insert(holes, W.channel(service))
	end
	local web = rect(bounds.lo, bounds.hi, bottom + W.Flange, top - W.Flange)
	for _, piece in W.outside(web, holes) do
		part(site, "TransferWeb", piece, -W.Web / 2, W.Web / 2, P.Grate)
	end
	for _, z in { bottom, top - W.Flange } do
		part(site, "Flange", rect(bounds.lo, bounds.hi, z, z + W.Flange), -W.FlangeWidth / 2, W.FlangeWidth / 2, IRON)
	end
	for _, u in N.Plan.grid.U do
		if bounds.lo < u and u < bounds.hi then
			local head = rect(u - F.ChordWidth / 2, u + F.ChordWidth / 2, top, F.LowerChord - F.Chord / 2 + SET)
			part(site, "ChordBearing", head, -W.HeadWidth / 2, W.HeadWidth / 2, IRON)
		end
	end
	-- Brace the end standards back to the roof.
	for _, side in BOTH do
		local x = if side < 0 then bounds.lo + W.Saddle / 2 else bounds.hi - W.Saddle / 2
		hanger(site, x)
	end
	for _, station in W.Hangers do
		hanger(site, math.sign(bounds.lo) * station)
	end
end

-- Four square-drive heads on the accessible side. Keep their crowns
-- flush with the plinth at the edge of the six-stud rack aisle.
local function fixing(site: Site, skin: Cut)
	local w, h = skin.hi - skin.lo, skin.top - skin.bottom
	local key = string.format("Screw/%.6f/%.6f", w, h)
	local die = site.stock[key]
	local depth = W.LowSkirt - W.LowFace
	if not die then
		local heads: { BasePart } = {}
		for _, sx in BOTH do
			for _, sz in BOTH do
				local x, z = sx * (w / 2 - W.ScrewInset), sz * (h / 2 - W.ScrewInset)
				local p = K.boxAt(
					nil,
					"Screw",
					x / SCALE,
					0,
					z / SCALE,
					W.ScrewHead / SCALE,
					depth / SCALE,
					W.ScrewHead / SCALE,
					0,
					P.Stainless,
					DETAIL
				)
				p.CanQuery = false
				table.insert(heads, p)
			end
		end
		die = Union.join(heads)
		site.stock[key] = die
	end
	local d = L.HalfDepth - W.LowFace - depth / 2
	local p = die:Clone()
	p.CFrame = N.cf((skin.lo + skin.hi) / 2, d, (skin.bottom + skin.top) / 2) * die.CFrame
	p.Parent = site.parent
end

-- Flush shoe and narrow folded panels beneath the deep acoustic wall.
-- The bearing spans the offset at the head of each run. Door liners
-- replace the full assembly through the jambs and both parked leaves.
local function lower(site: Site, extent: Cut)
	local head = L.Soffit - W.BottomRail
	local d = L.HalfDepth
	for _, piece in W.outside(extent, site.cuts) do
		local a, b = piece.lo, piece.hi
		part(site, "StepRail", rect(a, b, head, L.Soffit), -d, d + W.LowSkirt, P.Grate, true)
		part(site, "Skirt", rect(a, b, 0, W.Kick), d - W.LowSkirt, d + W.LowSkirt, P.Grate, true)
		part(site, "Spine", rect(a, b, W.Kick, head), d - W.LowBack, d + W.LowBack, P.Black, true)
		local count = math.ceil((b - a) / W.Pitch)
		local pitch = (b - a) / count
		for i = 0, count - 1 do
			local start = a + i * pitch
			local skin = rect(start + W.Joint / 2, start + pitch - W.Joint / 2, W.Kick, head)
			cassette(site, "Lining", skin, W.LowBack, W.LowFace, IRON, d)
			fixing(site, skin)
		end
	end
end

-- Twin cheeks straddle the projecting rib. Each bears on the collector
-- above and reaches inboard over the top flange below. The recessed
-- lower closure stops short of the existing acoustic blades.
local function returnSeat(site: Site)
	local sign = math.sign(site.bounds.lo)
	local function reach(a: number, b: number, bottom: number, top: number): Cut
		return if sign > 0 then rect(a, b, bottom, top) else rect(-b, -a, bottom, top)
	end
	local endU = N.Plan.perimeter[3][1]
	local fork = reach(W.RibFace - F.Rim / 2, endU, W.Top, W.Bearing)
	for _, face in BOTH do
		part(site, "CollectorSeat", fork, face * (F.RibWidth / 2 + SET), face * W.HeadWidth / 2, IRON)
	end
	local back = math.min(W.HeaderFace, endU - F.BladeInset - F.BladeDepth / 2 - SET)
	local closure = reach(W.RibFace, back, F.SkirtTop, F.RibStart)
	for _, cap in W.outside(reach(W.RibFace, endU, L.Soffit, F.SkirtTop), site.cuts) do
		part(site, "Return", cap, -W.Back, W.Back, P.Grate, true)
	end
	part(site, "Closure", closure, -W.Back, W.Back, P.Grate, true)
	-- Box the transom against the perimeter skirt. Stop the removable
	-- cassette at its inner face, keeping both screw lines accessible.
	local d = L.HalfDepth
	local head = L.Soffit - W.BottomRail
	part(site, "StepRail", reach(W.HeaderFace, endU, head, L.Soffit), -d, d + W.LowSkirt, P.Grate, true)
	for _, cap in W.outside(reach(W.HeaderFace, endU, 0, head), site.cuts) do
		part(site, "EndShoe", cap, d - W.LowSkirt, d + W.LowSkirt, P.Grate, true)
	end
	lower(site, reach(math.min(math.abs(site.bounds.lo), math.abs(site.bounds.hi)), W.HeaderFace, 0, L.Soffit))
end

-- The southern drive carries one wide leaf. The truss bears entirely
-- on its head plate and braces the far jamb to the parked end.
local function truss(site: Site)
	local run = site.run
	local center = run.gates[1].station
	local a = center - L.pocket(run, -1)
	local b = center + L.HalfClear
	local crown = (a + b) / 2
	local top = L.Top + W.TrussRise
	local head = rect(crown - W.TrussFoot / 2, crown + W.TrussFoot / 2, top - W.TrussFoot / 2, top + W.TrussFoot / 2)
	part(site, "Ridge", head, -W.TrussWide / 2, W.TrussWide / 2, P.Grate)
	for _, station in { a, crown, b } do
		local shoe = rect(station - W.TrussFoot / 2, station + W.TrussFoot / 2, L.Top, L.Top + W.TrussPlate)
		part(site, "TrussSeat", shoe, -W.TrussWide / 2, W.TrussWide / 2, IRON)
		local u, v = L.uv(run, station, 0)
		local x, y = L.uv(run, crown + math.sign(station - crown) * W.TrussBar / 2, 0)
		N.segment(site.parent, "Truss", u, v, shoe.top, x, y, top, W.TrussBar, IRON, DETAIL).CanQuery = false
	end
end

local function build(parent: Instance, run: L.Run, services: { Cut }, stock: Stock)
	local bounds = W.bounds(run)
	local cuts = W.openings(run, services)
	local model, flush = K.chunk(run.name)
	local site: Site = { parent = model, run = run, stock = stock, bounds = bounds, cuts = cuts }
	for _, service in services do
		local slot = W.stay(run, service)
		if slot ~= nil then
			table.insert(cuts, slot)
			if run.alongU then
				-- The inclined stay enters from +V and reaches the centre
				-- line only above the wall. Keep the rear half of its seat.
				part(site, "StaySeat", slot, -W.Back, 0, P.Grate)
			end
		end
	end
	if run.alongU then
		transfer(site, services)
		returnSeat(site)
	elseif L.single(run) then
		truss(site)
	end
	for _, side in BOTH do
		post(site, side)
	end
	bounds.lo += W.Post
	bounds.hi -= W.Post
	for _, piece in W.outside(bounds, cuts) do
		part(site, "Core", piece, -W.Back, W.Back, P.Black, true)
	end
	skins(site)
	K.structural(site.parent)
	flush(parent)
end

return table.freeze({ build = build })
